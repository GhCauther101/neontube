"""Background video downloads with yt-dlp. Files are kept in ./downloads."""
import logging
import os
import re
import shutil
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from threading import Lock

from yt_dlp import YoutubeDL

log = logging.getLogger("neontube")

DOWNLOAD_DIR = Path(os.getenv("DOWNLOAD_DIR", Path(__file__).parent / "downloads"))
MAX_HEIGHT = int(os.getenv("MAX_HEIGHT", "720"))
MAX_SECONDS = int(os.getenv("MAX_SECONDS", str(2 * 60 * 60)))
MAX_BYTES = 1024**3  # per video or audio stream
MAX_PENDING = 5

_pool = ThreadPoolExecutor(max_workers=2)
_jobs: dict = {}  # video id -> {"state", "progress", "error"}
_lock = Lock()


class Busy(Exception):
    pass


def file_path(video_id: str) -> Path:
    return DOWNLOAD_DIR / f"{video_id}.mp4"


def status(video_id: str) -> dict:
    with _lock:
        job = dict(_jobs.get(video_id) or {})
    path = file_path(video_id)
    if job.get("state") not in ("queued", "downloading") and path.is_file():
        return {"state": "ready", "progress": 1.0, "error": None, "size": path.stat().st_size}
    if not job or job["state"] == "ready":  # "ready" but the file is gone
        job = {"state": "none", "progress": 0.0, "error": None}
    return {**job, "size": 0}


def start(video_id: str) -> dict:
    with _lock:
        state = _jobs.get(video_id, {}).get("state")
        if state not in ("queued", "downloading") and not file_path(video_id).is_file():
            pending = sum(j["state"] in ("queued", "downloading") for j in _jobs.values())
            if pending >= MAX_PENDING:
                raise Busy("Too many downloads in progress")
            _jobs[video_id] = {"state": "queued", "progress": 0.0, "error": None}
            _pool.submit(_run, video_id)
    return status(video_id)


def delete(video_id: str) -> None:
    with _lock:
        if _jobs.get(video_id, {}).get("state") in ("queued", "downloading"):
            raise Busy("This video is still downloading")
        _jobs.pop(video_id, None)
        file_path(video_id).unlink(missing_ok=True)


def _update(video_id: str, **values) -> None:
    with _lock:
        _jobs[video_id].update(values)


def options(work: Path, video_id: str, hook, match_filter) -> dict:
    h = f"[height<={MAX_HEIGHT}]"
    if shutil.which("ffmpeg"):
        # H.264 + AAC first, because every player (including web) can play it.
        fmt = f"bv*{h}[vcodec^=avc1]+ba[ext=m4a]/b{h}[ext=mp4]/bv*{h}+ba/b{h}"
    else:
        fmt = f"b{h}[ext=mp4]"  # single file only, usually 360p
    return {
        "format": fmt,
        "merge_output_format": "mp4",
        "outtmpl": str(work / f"{video_id}.%(ext)s"),
        "noplaylist": True,
        "max_filesize": MAX_BYTES,
        "match_filter": match_filter,
        "progress_hooks": [hook],
        "quiet": True,
        "noprogress": True,
        "no_color": True,
    }


def _run(video_id: str) -> None:
    work = DOWNLOAD_DIR / ".tmp" / video_id
    finished_parts = 0
    rejected = []

    def hook(d):
        nonlocal finished_parts
        if d["status"] == "finished":
            finished_parts += 1
        elif d["status"] == "downloading":
            total = d.get("total_bytes") or d.get("total_bytes_estimate")
            if total:
                part = min(d.get("downloaded_bytes", 0) / total, 1.0)
                # First part is the video (most of the bytes), then the audio.
                _update(video_id, progress=part * 0.9 if not finished_parts else 0.9 + part * 0.09)

    def match_filter(info, *, incomplete=False):
        reason = None
        if info.get("is_live"):
            reason = "Live streams can't be downloaded"
        elif (info.get("duration") or 0) > MAX_SECONDS:
            reason = "Video is longer than the server limit"
        if reason:
            rejected.append(reason)
        return reason

    try:
        _update(video_id, state="downloading")
        work.mkdir(parents=True, exist_ok=True)
        with YoutubeDL(options(work, video_id, hook, match_filter)) as ydl:
            ydl.download([f"https://www.youtube.com/watch?v={video_id}"])
        result = work / f"{video_id}.mp4"
        if not result.is_file():
            raise RuntimeError(rejected[0] if rejected else "No playable MP4 was produced (too large or unavailable)")
        result.replace(file_path(video_id))
        _update(video_id, state="ready", progress=1.0)
    except Exception as exc:
        log.exception("Download of %s failed", video_id)
        message = re.sub(r"^ERROR:\s*", "", str(exc))[:300]
        _update(video_id, state="error", error=message)
    finally:
        shutil.rmtree(work, ignore_errors=True)
