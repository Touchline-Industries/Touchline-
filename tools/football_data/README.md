# Empirical match-data calibration

## Initial source: StatsBomb Open Data
- Source: https://github.com/statsbomb/open-data
- License: CC BY 4.0; preserve attribution and re-check current terms before redistribution.
- Download the dataset separately; this tool is offline and does not fetch data.
- Expected layout: `<data-dir>/events/<match_id>.json`.

Run:
```bash
python3 tools/football_data/calibrate_statsbomb.py --data-dir /path/to/open-data/data --output data/match_reference/statsbomb_reference.json --min-matches 10
```

## Downloading a focused sample

List the competitions and seasons currently available in the open dataset:

```bash
python3 tools/football_data/download_statsbomb.py --list-competitions
```

Then download a selected competition/season. Use IDs printed by the listing; start
with a manageable sample (for example, 50 matches), then expand it:

```bash
python3 tools/football_data/download_statsbomb.py --competition-id 2 --season-id 27 --limit 50
python3 tools/football_data/calibrate_statsbomb.py --data-dir data/statsbomb_open_data --min-matches 10
```

The downloader requests only the selected match metadata and event files, pauses
between requests, and skips files already present unless `--overwrite` is used.
IDs above are examples only; check the live listing instead of assuming a season
is available.

## First measurements
Goals, shots, passes attempted/completed, long passes, tackles, interceptions,
pressures, fouls, recoveries, clearances, offsides, corners and duels per 90;
pass completion; and approximate possession share. The report keeps every
match row plus mean, median, minimum and maximum, so we can compare distributions.

## Limits
StatsBomb event data is not tracking data. It cannot establish continuous player
positions, off-ball runs, team shape, defensive-line height or time spent in the
box. The possession estimate attributes the interval between consecutive events
to the preceding possession team and caps gaps at 30 seconds. It is a consistency
signal, not an official statistic.

## Calibration protocol
1. Select a coherent competition/season sample.
2. Reserve a holdout set before tuning.
3. Compare distributions, not one average.
4. Change one subsystem at a time and state the expected metric effect.
5. Run deterministic multi-seed Touchline benchmarks and retain per-match output.
6. Investigate the football decision or movement causing a mismatch; do not force
   a statistic into range by blindly changing probabilities.
7. Re-check against the untouched holdout set.

This is an empirical reference pipeline, not a learned AI model and not proof
that the match engine is realistic.
