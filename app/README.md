# NeonTube (Flutter app)

Search videos, browse channels, and keep channels and saved videos on the device.
On a video page, "Download to server" fetches the video with yt-dlp; "Play" then streams it
from the backend with the open-source media_kit player.

## Run (Flutter 3.35+)

    flutter create . --project-name neontube --platforms=windows,linux,macos,android,ios,web
    python setup_platforms.py
    flutter pub get
    flutter run

## Server
The app needs the NeonTube FastAPI backend running (port 8000).
Default address: `http://10.0.2.2:8000` on the Android emulator, `http://localhost:8000` elsewhere.
Change it with the sliders icon in the app.

## Packages
`http`, `shared_preferences`, `url_launcher` (official Dart and Flutter team packages, maintained
by Google, no Google Play services needed) `window_manager` (third party, by leanflutter) and `media_kit` (open source, third party).

Linux needs libmpv first: `sudo apt install libmpv-dev mpv`

## Desktop window
On Windows, Linux and macOS the system title bar is replaced by a custom one with minimize,
maximize and close buttons. Drag it to move the window; double-click it to maximize.
After adding the package, stop the app and run it again (hot reload is not enough).
