"""Download endpoints with a fake yt-dlp (no network)."""
import time
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

import downloads
import main

client = TestClient(main.app)
APP = {"X-NeonTube": "1"}
URL = "/api/downloads/abcdefghijk"


class FakeDL:
    info = {"duration": 10}

    def __init__(self, opts):
        self.opts = opts

    def __enter__(self):
        return self

    def __exit__(self, *_):
        return False

    def download(self, urls):
        if self.opts["match_filter"](self.info):
            return
        Path(self.opts["outtmpl"].replace("%(ext)s", "mp4")).write_bytes(b"0123456789")


@pytest.fixture(autouse=True)
def isolated(tmp_path, monkeypatch):
    monkeypatch.setattr(downloads, "DOWNLOAD_DIR", tmp_path)
    monkeypatch.setattr(downloads, "YoutubeDL", FakeDL)
    downloads._jobs.clear()


def wait():
    for _ in range(100):
        body = client.get(URL).json()
        if body["state"] in ("ready", "error"):
            return body
        time.sleep(0.02)
    raise AssertionError("job did not finish")


def test_download_stream_delete():
    assert client.get(URL).json()["state"] == "none"
    assert client.get(URL + "/file").status_code == 404
    assert client.post(URL, headers=APP).status_code == 202
    assert wait()["size"] == 10
    part = client.get(URL + "/file", headers={"Range": "bytes=2-5"})
    assert (part.status_code, part.content) == (206, b"2345")
    assert client.get(URL + "/file?download=true").headers["content-disposition"].startswith("attachment")
    assert client.delete(URL, headers=APP).json()["state"] == "none"


def test_too_long(monkeypatch):
    monkeypatch.setattr(FakeDL, "info", {"duration": downloads.MAX_SECONDS + 1})
    client.post(URL, headers=APP)
    body = wait()
    assert body["state"] == "error" and "longer" in body["error"]


def test_other_websites_cannot_download():
    assert client.post(URL).status_code == 403
    preflight = client.options(URL, headers={"Origin": "https://evil.example", "Access-Control-Request-Method": "POST",
                                             "Access-Control-Request-Headers": "x-neontube"})
    assert preflight.status_code == 400
    assert client.post("/api/downloads/..%2Fetc", headers=APP).status_code in (404, 422)


def test_real_ytdlp_accepts_options(tmp_path):
    from yt_dlp import YoutubeDL
    with YoutubeDL(downloads.options(tmp_path, "abcdefghijk", lambda d: None, lambda *a, **k: None)) as ydl:
        ydl.build_format_selector(ydl.params["format"])
