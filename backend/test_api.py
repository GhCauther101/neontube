"""Offline tests with hand-made samples of YouTube's JSON (no network)."""
import pytest
from fastapi.testclient import TestClient

import main
import youtube

client = TestClient(main.app)

SEARCH_PAGE = {
    "contents": [
        {"videoRenderer": {
            "videoId": "abcdefghijk",
            "title": {"runs": [{"text": "Neon city"}]},
            "ownerText": {"runs": [{"text": "Synth", "navigationEndpoint": {"browseEndpoint": {"browseId": "UC1"}}}]},
            "lengthText": {"simpleText": "3:21"},
        }},
        {"continuationItemRenderer": {"continuationEndpoint": {"continuationCommand": {"token": "PAGE2"}}}},
    ]
}

CHANNEL_PAGE = {
    "metadata": {"channelMetadataRenderer": {"externalId": "UC9", "title": "Lab", "avatar": {"thumbnails": [{"url": "a.jpg"}]}}},
    "items": [{"richItemRenderer": {"content": {"lockupViewModel": {
        "contentType": "LOCKUP_CONTENT_TYPE_VIDEO",
        "contentId": "lmnopqrstuv",
        "metadata": {"lockupMetadataViewModel": {
            "title": {"content": "Robot"},
            "metadata": {"contentMetadataViewModel": {"metadataRows": [{"metadataParts": [
                {"text": {"content": "1K views"}}, {"text": {"content": "2 days ago"}}]}]}},
        }},
        "contentImage": {"x": {"thumbnailBadgeViewModel": {"text": "10:05"}}},
    }}}}],
}


@pytest.fixture(autouse=True)
def clear_cache():
    main._cache.clear()


def test_search(monkeypatch):
    class FakeTube:
        def __init__(self, **_): pass
        def search(self, q, continuation=None): return SEARCH_PAGE

    monkeypatch.setattr(youtube, "InnerTube", FakeTube)
    body = client.get("/api/search", params={"q": "neon"}).json()
    video = body["videos"][0]
    assert (video["title"], video["author"], video["channel_id"], video["duration"]) == ("Neon city", "Synth", "UC1", "3:21")
    assert youtube.decode_cursor(body["next"])[0] == "PAGE2"


def test_channel(monkeypatch):
    class FakeChannel:
        def __init__(self, url):
            assert url == "https://www.youtube.com/@lab"
            self.initial_data = CHANNEL_PAGE

    monkeypatch.setattr(youtube, "Channel", FakeChannel)
    body = client.get("/api/channel", params={"id": "@lab"}).json()
    assert body["channel"]["name"] == "Lab"
    video = body["videos"][0]
    assert (video["duration"], video["views"], video["published"], video["author"]) == ("10:05", "1K views", "2 days ago", "Lab")


@pytest.mark.parametrize("value,expected", [
    ("lab", "https://www.youtube.com/@lab"),
    ("https://youtube.com/@lab/videos", "https://www.youtube.com/@lab"),
    ("UC" + "a" * 22, "https://www.youtube.com/channel/UC" + "a" * 22),
    ("youtube.com/c/Lab", "https://www.youtube.com/c/Lab"),
])
def test_channel_url(value, expected):
    assert youtube.channel_url(value) == expected


@pytest.mark.parametrize("value", ["https://evil.com/youtube.com/@a", "a/b", "https://youtube.com/watch?v=x"])
def test_bad_channel(value):
    assert client.get("/api/channel", params={"id": value}).status_code == 400


def test_validation():
    assert client.get("/api/search", params={"q": "   "}).status_code == 400
    assert client.get("/api/videos/nope").status_code == 422
