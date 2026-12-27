#!/usr/bin/env python3
"""Run once, after `flutter create`, to let the app call a plain-http dev server."""
from pathlib import Path

root = Path(__file__).parent


def patch(name, marker, old, new):
    path = root / name
    if not path.exists():
        return
    text = path.read_text(encoding="utf-8")
    if marker in text:
        print(f"already set: {name} ({marker})")
    elif old in text:
        path.write_text(text.replace(old, new, 1), encoding="utf-8")
        print(f"updated:     {name} ({marker})")
    else:
        print(f"EDIT BY HAND: {name} (could not add {marker})")


manifest = "android/app/src/main/AndroidManifest.xml"
patch(manifest, "android.permission.INTERNET", "<application",
      '<uses-permission android:name="android.permission.INTERNET"/>\n    <application')
patch(manifest, "usesCleartextTraffic", "<application",
      '<application android:usesCleartextTraffic="true"')

patch("ios/Runner/Info.plist", "NSAppTransportSecurity", "<dict>",
      "<dict>\n\t<key>NSAppTransportSecurity</key>\n\t<dict>\n"
      "\t\t<key>NSAllowsLocalNetworking</key>\n\t\t<true/>\n\t</dict>")

for name in ("macos/Runner/DebugProfile.entitlements", "macos/Runner/Release.entitlements"):
    patch(name, "com.apple.security.network.client", "<dict>",
          "<dict>\n\t<key>com.apple.security.network.client</key>\n\t<true/>")
