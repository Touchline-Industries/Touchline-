import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from download_statsbomb import download_season, list_competitions


class FakeResponse:
    def __init__(self, payload):
        self.payload = json.dumps(payload).encode("utf-8")

    def __enter__(self):
        return self

    def __exit__(self, *_args):
        return False

    def read(self):
        return self.payload


class StatsBombDownloaderTests(unittest.TestCase):
    def test_list_competitions_reads_metadata(self):
        with patch("download_statsbomb.urlopen", return_value=FakeResponse([{"competition_id": 2}])):
            self.assertEqual(list_competitions("https://example.test"), [{"competition_id": 2}])

    def test_download_season_writes_events_and_match_metadata(self):
        payloads = {
            "https://example.test/matches/2/44.json": [{"match_id": 123, "home_team": {"home_team_name": "A"}}],
            "https://example.test/events/123.json": [{"type": {"name": "Pass"}}],
        }

        def fake_urlopen(request, timeout=30.0):
            return FakeResponse(payloads[request.full_url])

        with tempfile.TemporaryDirectory() as temp, patch("download_statsbomb.urlopen", side_effect=fake_urlopen):
            count = download_season(Path(temp), 2, 44, pause_seconds=0, base_url="https://example.test")
            self.assertEqual(count, 1)
            event_file = Path(temp) / "events" / "123.json"
            self.assertEqual(json.loads(event_file.read_text()), [{"type": {"name": "Pass"}}])
            self.assertTrue((Path(temp) / "matches" / "2" / "44.json").exists())

    def test_existing_event_is_skipped_without_overwrite(self):
        with tempfile.TemporaryDirectory() as temp:
            events = Path(temp) / "events"
            events.mkdir()
            (events / "123.json").write_text("[]")
            with patch("download_statsbomb.urlopen", return_value=FakeResponse([{"match_id": 123}])) as mocked:
                count = download_season(
                    Path(temp), 2, 44, pause_seconds=0,
                    base_url="https://example.test"
                )
                self.assertEqual(count, 0)
                mocked.assert_called_once()


if __name__ == "__main__":
    unittest.main()
