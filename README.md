# NeonTube

A FastAPI backend (`pytubefix` for lists and search, `yt-dlp` for downloads) and a neon-styled Flutter app.

## Features
- Search videos, and browse channels by @handle, link or channel id
- Channels and saved videos (bookmarks) are stored on the device
- Download a video to your server, then stream it in the app (open-source `media_kit` player)
- Custom window buttons on desktop

Only download videos you own or have permission to copy. YouTube's Terms of Service restrict
downloading and unofficial access.

## 1. Backend (Python 3.10+)

    cd backend
    python -m venv .venv
    source .venv/bin/activate        # Windows: .venv\Scripts\activate
    pip install -r requirements.txt
    pytest -q
    uvicorn main:app --port 8000

Also install **FFmpeg** (and make sure it is on PATH). Without it, only single-file formats
work, usually 360p. The Deno runtime yt-dlp needs is installed by `requirements.txt`.

Settings (environment variables): `DOWNLOAD_DIR` (default `backend/downloads`),
`MAX_HEIGHT` (720), `MAX_SECONDS` (7200). Files stay until you delete them.

API docs: http://localhost:8000/docs

To use a real phone on the same Wi-Fi, add `--host 0.0.0.0` and enter
`http://<your-computer-ip>:8000` in the app under **Server**. There is no login: anyone on that
network can then download to, watch and delete from your server. Don't expose it to the internet.

## 2. App

See `app/README.md`.

## API

| Endpoint | Purpose |
|---|---|
| `GET /api/search?q=&cursor=` | Search videos |
| `GET /api/channel?id=&cursor=` | Channel info and videos |
| `GET /api/videos/{id}` | Title and description |
| `POST /api/downloads/{id}` | Start a download (needs header `X-NeonTube`) |
| `GET /api/downloads/{id}` | State and progress |
| `GET /api/downloads/{id}/file` | Stream the MP4 (supports seeking); `?download=true` saves it |
| `DELETE /api/downloads/{id}` | Remove the file (needs header `X-NeonTube`) |

## Troubleshooting
- **Errors from search or download:** YouTube changes often. Run
  `pip install -U pytubefix "yt-dlp[default,deno]"` first.
- Cloud server IPs are blocked by YouTube more often than home connections.
