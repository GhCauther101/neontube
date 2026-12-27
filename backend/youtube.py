"""YouTube access through pytubefix (the maintained fork of pytube).

Pages are fetched with pytubefix and the video cards are read directly from the
returned JSON (one request per page). If YouTube changes its layout and nothing
is found, we fall back to pytubefix's own objects, which are slower (one request
per video) but maintained upstream.
"""
import base64
import json
import logging
import re
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import quote, unquote, urlparse

from pytubefix import Channel, Search, YouTube
from pytubefix.innertube import InnerTube

log = logging.getLogger("neontube")

YOUTUBE_HOSTS = {"youtube.com", "www.youtube.com", "m.youtube.com"}
FALLBACK_LIMIT = 20


def channel_url(value: str) -> str:
    """Turn '@handle', 'handle', a UC... id or a channel URL into a safe URL."""
    value = value.strip()
    if "youtube.com" in value:
        parsed = urlparse(value if "://" in value else f"https://{value}")
        if parsed.hostname not in YOUTUBE_HOSTS:
            raise ValueError("Only youtube.com channel links are supported")
        parts = [unquote(p) for p in parsed.path.split("/") if p]
        if parts and parts[0].startswith("@"):
            value = parts[0]
        elif len(parts) >= 2 and parts[0] in {"channel", "c", "user"}:
            return f"https://www.youtube.com/{parts[0]}/{quote(parts[1])}"
        else:
            raise ValueError("That link is not a channel link")
    if re.fullmatch(r"UC[\w-]{22}", value):
        return f"https://www.youtube.com/channel/{value}"
    handle = value.lstrip("@")
    if not re.fullmatch(r"[\w.\-·]{1,100}", handle):
        raise ValueError("Enter a channel @handle, channel id or channel link")
    return f"https://www.youtube.com/@{quote(handle)}"


def walk(node):
    """Yield every dict in a JSON tree, in document order."""
    stack = [node]
    while stack:
        item = stack.pop()
        if isinstance(item, dict):
            yield item
            stack.extend(reversed(list(item.values())))
        elif isinstance(item, list):
            stack.extend(reversed(item))


def _text(node) -> str:
    if not isinstance(node, dict):
        return ""
    if "content" in node:
        return str(node["content"])
    if "simpleText" in node:
        return node["simpleText"]
    return "".join(run.get("text", "") for run in node.get("runs", []))


def _video(video_id, title, author="", channel_id="", duration="", views="", published=""):
    return {
        "id": video_id,
        "title": title,
        "author": author,
        "channel_id": channel_id,
        "duration": duration,
        "views": views,
        "published": published,
        "thumbnail": f"https://i.ytimg.com/vi/{video_id}/hqdefault.jpg",
    }


def _from_renderer(r: dict):
    owner = r.get("ownerText") or r.get("shortBylineText") or {}
    channel_id = ""
    for node in walk(owner):
        if "browseId" in node:
            channel_id = node["browseId"]
            break
    return _video(
        r.get("videoId", ""),
        _text(r.get("title")),
        author=_text(owner),
        channel_id=channel_id,
        duration=_text(r.get("lengthText")),
        views=_text(r.get("shortViewCountText") or r.get("viewCountText")),
        published=_text(r.get("publishedTimeText")),
    )


def _from_lockup(lockup: dict):
    if lockup.get("contentType") != "LOCKUP_CONTENT_TYPE_VIDEO":
        return None
    meta = lockup.get("metadata", {}).get("lockupMetadataViewModel", {})
    parts = [
        _text(n["text"])
        for n in walk(meta.get("metadata", {}))
        if isinstance(n.get("text"), dict)
    ]
    duration = ""
    for node in walk(lockup.get("contentImage", {})):
        text = node.get("thumbnailBadgeViewModel", {}).get("text", "")
        if re.fullmatch(r"(\d+:)?\d{1,2}:\d{2}|LIVE", text):
            duration = text
            break
    return _video(
        lockup.get("contentId", ""),
        _text(meta.get("title")),
        duration=duration,
        views=next((p for p in parts if "view" in p or "watching" in p), ""),
        published=next((p for p in parts if "ago" in p), ""),
    )


def parse_videos(data) -> list:
    videos, seen = [], set()
    for node in walk(data):
        video = None
        if "videoRenderer" in node:
            video = _from_renderer(node["videoRenderer"])
        elif "gridVideoRenderer" in node:
            video = _from_renderer(node["gridVideoRenderer"])
        elif "lockupViewModel" in node:
            video = _from_lockup(node["lockupViewModel"])
        if video and video["id"] and video["title"] and video["id"] not in seen:
            seen.add(video["id"])
            videos.append(video)
    return videos


def parse_continuation(data):
    """Token for the next page (ignores the tokens used by sort/filter chips)."""
    for node in walk(data):
        holder = node.get("continuationItemRenderer") or node.get("continuationItemViewModel")
        if holder:
            for child in walk(holder):
                token = child.get("continuationCommand", {}).get("token")
                if token:
                    return token
    return None


def encode_cursor(token, visitor=None):
    if not token:
        return None
    return base64.urlsafe_b64encode(json.dumps([token, visitor]).encode()).decode()


def decode_cursor(cursor: str):
    try:
        token, visitor = json.loads(base64.urlsafe_b64decode(cursor.encode()))
    except Exception as exc:
        raise ValueError("Invalid cursor") from exc
    return token, visitor


def _hydrate(yt: YouTube):
    try:
        length = yt.length or 0
        minutes, seconds = divmod(length, 60)
        return _video(
            yt.video_id,
            yt.title,
            author=yt.author,
            channel_id=yt.channel_id or "",
            duration=f"{minutes}:{seconds:02d}" if length else "",
            views=f"{yt.views:,} views",
        )
    except Exception as exc:  # private, age-gated, removed...
        log.warning("Skipping %s: %s", yt.video_id, exc)
        return None


def _hydrate_all(objects) -> list:
    with ThreadPoolExecutor(max_workers=5) as pool:
        return [v for v in pool.map(_hydrate, objects) if v]


def search(query: str, cursor: str | None = None) -> dict:
    token = decode_cursor(cursor)[0] if cursor else None
    data = InnerTube(client="WEB").search(query, continuation=token)
    videos = parse_videos(data)
    if not videos and not cursor:
        videos = _hydrate_all(Search(query).videos[:FALLBACK_LIMIT])
    return {"videos": videos, "next": encode_cursor(parse_continuation(data))}


def channel_videos(value: str, cursor: str | None = None) -> dict:
    if cursor:
        token, visitor = decode_cursor(cursor)
        data = InnerTube(client="WEB").browse(continuation=token, visitor_data=visitor)
        return {
            "channel": None,
            "videos": parse_videos(data),
            "next": encode_cursor(parse_continuation(data), visitor),
        }

    channel = Channel(channel_url(value))
    data = channel.initial_data  # the channel's /videos tab
    meta = data["metadata"]["channelMetadataRenderer"]
    avatars = meta.get("avatar", {}).get("thumbnails", [])
    info = {
        "id": meta["externalId"],
        "name": meta["title"],
        "avatar": avatars[-1]["url"] if avatars else "",
    }
    visitor = next((n["visitorData"] for n in walk(data) if "visitorData" in n), None)
    videos = parse_videos(data)
    if not videos:
        videos = _hydrate_all(list(channel.videos[:FALLBACK_LIMIT]))
    for video in videos:
        video["author"] = video["author"] or info["name"]
        video["channel_id"] = video["channel_id"] or info["id"]
    return {
        "channel": info,
        "videos": videos,
        "next": encode_cursor(parse_continuation(data), visitor),
    }


def video_details(video_id: str) -> dict:
    yt = YouTube(f"https://www.youtube.com/watch?v={video_id}")
    return {"id": video_id, "title": yt.title, "description": yt.description or ""}
