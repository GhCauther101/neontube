import logging
import time
from threading import Lock

from fastapi import Depends, FastAPI, Header, HTTPException, Path, Query
from fastapi.responses import FileResponse
from fastapi.middleware.cors import CORSMiddleware

import downloads
import youtube

log = logging.getLogger("neontube")

app = FastAPI(title="NeonTube API", version="1.0.0")
# Only web pages served from this computer (Flutter web in development) may call
# the API from a browser. Native apps are not affected by CORS.
app.add_middleware(
    CORSMiddleware,
    allow_origin_regex=r"https?://(localhost|127\.0\.0\.1)(:\d+)?",
    allow_methods=["GET", "POST", "DELETE"],
    allow_headers=["X-NeonTube"],
)

CACHE_SECONDS = 300
CACHE_MAX = 256
_cache: dict = {}
_lock = Lock()


def cached(key, producer):
    now = time.monotonic()
    with _lock:
        hit = _cache.get(key)
        if hit and now - hit[0] < CACHE_SECONDS:
            return hit[1]
    try:
        value = producer()
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc
    except Exception as exc:
        log.exception("YouTube request failed")
        raise HTTPException(502, f"YouTube request failed: {type(exc).__name__}") from exc
    # Don't cache empty results: they are usually a temporary failure.
    if value.get("videos", True):
        with _lock:
            if len(_cache) >= CACHE_MAX:
                _cache.pop(next(iter(_cache)))
            _cache[key] = (now, value)
    return value


@app.get("/api/health")
def health():
    return {"status": "ok"}


@app.get("/api/search")
def search(q: str = Query(min_length=1, max_length=200), cursor: str | None = None):
    q = q.strip()
    if not q:
        raise HTTPException(400, "Search text is empty")
    return cached(("search", q, cursor), lambda: youtube.search(q, cursor))


@app.get("/api/channel")
def channel(id: str = Query(min_length=1, max_length=300), cursor: str | None = None):
    return cached(("channel", id, cursor), lambda: youtube.channel_videos(id, cursor))


@app.get("/api/videos/{video_id}")
def video(video_id: str = Path(pattern=r"^[\w-]{11}$")):
    return cached(("video", video_id), lambda: youtube.video_details(video_id))


VideoId = Path(pattern=r"^[\w-]{11}$")


def app_only(x_neontube: str | None = Header(None)):
    """A custom header forces a CORS preflight, so other websites can't trigger these."""
    if x_neontube is None:
        raise HTTPException(403, "Missing X-NeonTube header")


@app.post("/api/downloads/{video_id}", status_code=202, dependencies=[Depends(app_only)])
def start_download(video_id: str = VideoId):
    try:
        return downloads.start(video_id)
    except downloads.Busy as exc:
        raise HTTPException(429, str(exc)) from exc


@app.get("/api/downloads/{video_id}")
def download_status(video_id: str = VideoId):
    return downloads.status(video_id)


@app.get("/api/downloads/{video_id}/file")
def download_file(video_id: str = VideoId, download: bool = False):
    """Streams the file. Range requests work, so the player can seek."""
    if downloads.status(video_id)["state"] != "ready":
        raise HTTPException(404, "Video is not downloaded yet")
    return FileResponse(
        downloads.file_path(video_id),
        media_type="video/mp4",
        filename=f"{video_id}.mp4",
        content_disposition_type="attachment" if download else "inline",
    )


@app.delete("/api/downloads/{video_id}", dependencies=[Depends(app_only)])
def delete_download(video_id: str = VideoId):
    try:
        downloads.delete(video_id)
    except downloads.Busy as exc:
        raise HTTPException(409, str(exc)) from exc
    return downloads.status(video_id)
