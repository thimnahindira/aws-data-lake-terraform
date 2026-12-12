import json
from datetime import date
from pathlib import Path

import pytest

from ingestion import handler

FIXTURE = json.loads((Path(__file__).parent / "fixtures" / "open_meteo_sao_paulo.json").read_text())


class FakeS3:
    def __init__(self):
        self.objects = {}

    def put_object(self, Bucket, Key, Body, ContentType):  # noqa: N803 (API do boto3)
        self.objects[(Bucket, Key)] = json.loads(Body)


def test_ingest_writes_one_file_per_city():
    s3 = FakeS3()
    calls = []

    def fake_fetch(url):
        calls.append(url)
        return json.loads(json.dumps(FIXTURE))

    result = handler.ingest(date(2026, 12, 1), "raw-bucket", s3, fetch=fake_fetch)

    assert result["files"] == len(handler.CITIES) == len(s3.objects)
    key = ("raw-bucket", "open_meteo/dt=2026-12-01/city=sao_paulo.json")
    assert s3.objects[key]["_ingestion"]["city"] == "sao_paulo"
    assert all("start_date=2026-12-01" in url for url in calls)


def test_validate_payload_rejects_changed_format():
    broken = json.loads(json.dumps(FIXTURE))
    broken["hourly"]["precipitation"] = broken["hourly"]["precipitation"][:-1]
    with pytest.raises(ValueError, match="precipitation"):
        handler.validate_payload(broken)
    with pytest.raises(ValueError, match="hourly"):
        handler.validate_payload({"latitude": 1})


def test_fetch_retries_then_succeeds(monkeypatch):
    attempts = []

    class Response:
        def __enter__(self):
            return self

        def __exit__(self, *args):
            return False

        def read(self):
            return b'{"ok": true}'

    def flaky(url, timeout):
        attempts.append(url)
        if len(attempts) < 3:
            raise OSError("timeout")
        return Response()

    monkeypatch.setattr(handler.urllib.request, "urlopen", flaky)
    monkeypatch.setattr(handler.time, "sleep", lambda s: None)
    assert handler.fetch_json("http://x") == {"ok": True}
    assert len(attempts) == 3
