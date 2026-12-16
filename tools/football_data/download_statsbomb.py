#!/usr/bin/env python3
"""Download a selected StatsBomb Open Data competition/season event sample."""
from __future__ import annotations

import argparse
import json
import time
from pathlib import Path
from typing import Any
from urllib.request import Request, urlopen

BASE_URL = "https://raw.githubusercontent.com/statsbomb/open-data/master/data"
USER_AGENT = "Touchline-Research/1.0 (open-data calibration)"


def fetch_json(url: str, timeout: float = 30.0) -> Any:
    request = Request(url, headers={"User-Agent": USER_AGENT})
    with urlopen(request, timeout=timeout) as response:
        return json.loads(response.read().decode("utf-8"))


def list_competitions(base_url: str = BASE_URL) -> list[dict[str, Any]]:
    payload = fetch_json(f"{base_url}/competitions.json")
    if not isinstance(payload, list):
        raise ValueError("StatsBomb competitions endpoint did not return a list.")
    return payload


def download_season(
    data_dir: Path,
    competition_id: int,
    season_id: int,
    limit: int = 0,
    pause_seconds: float = 0.1,
    overwrite: bool = False,
    base_url: str = BASE_URL,
) -> int:
    if competition_id <= 0 or season_id <= 0:
        raise ValueError("Competition and season IDs must be positive integers.")
    if limit < 0 or pause_seconds < 0:
        raise ValueError("Limit and pause must be non-negative.")

    matches_url = f"{base_url}/matches/{competition_id}/{season_id}.json"
    matches = fetch_json(matches_url)
    if not isinstance(matches, list):
        raise ValueError("StatsBomb matches endpoint did not return a list.")
    if limit:
        matches = matches[:limit]

    events_dir = data_dir / "events"
    events_dir.mkdir(parents=True, exist_ok=True)
    metadata_dir = data_dir / "matches" / str(competition_id)
    metadata_dir.mkdir(parents=True, exist_ok=True)
    (metadata_dir / f"{season_id}.json").write_text(
        json.dumps(matches, indent=2) + "\n", encoding="utf-8"
    )

    downloaded = 0
    for match in matches:
        match_id = int(match["match_id"])
        destination = events_dir / f"{match_id}.json"
        if destination.exists() and not overwrite:
            continue
        events = fetch_json(f"{base_url}/events/{match_id}.json")
        if not isinstance(events, list):
            raise ValueError(f"Event payload for match {match_id} is not a list.")
        destination.write_text(json.dumps(events) + "\n", encoding="utf-8")
        downloaded += 1
        if pause_seconds:
            time.sleep(pause_seconds)
    return downloaded


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--list-competitions", action="store_true")
    parser.add_argument("--competition-id", type=int)
    parser.add_argument("--season-id", type=int)
    parser.add_argument("--data-dir", type=Path, default=Path("data/statsbomb_open_data"))
    parser.add_argument("--limit", type=int, default=0, help="Maximum matches to download; 0 means the full season.")
    parser.add_argument("--pause", type=float, default=0.1, help="Seconds between event downloads.")
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    if args.list_competitions:
        for row in list_competitions():
            print(f'{row.get("competition_id")} | {row.get("competition_name")} | '
                  f'{row.get("season_id")} | {row.get("season_name")}')
        return 0
    if args.competition_id is None or args.season_id is None:
        parser.error("--competition-id and --season-id are required unless --list-competitions is used.")
    count = download_season(
        args.data_dir, args.competition_id, args.season_id,
        limit=args.limit, pause_seconds=args.pause, overwrite=args.overwrite,
    )
    print(f"Downloaded {count} match event files into {args.data_dir / 'events'}.")
    print("Run calibrate_statsbomb.py against that same data directory.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
