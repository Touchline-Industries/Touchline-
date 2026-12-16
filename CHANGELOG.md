# Changelog

## Unreleased
- Added: offline StatsBomb Open Data importer that produces per-match and distribution-level reference metrics for match-engine calibration.
- Added: methodology and limitations documentation, including explicit distinction between event data and tracking data.
- Added: automated unit tests for event counting, pass completion, aggregate ranges and approximate possession timing.

# Changelog

## 0.20.5.11
- Changed: Youth Coach and Scout U18 fixtures now run through the deterministic match engine.
- Added: youth-specific player profiles derived from ability, position and fitness, plus youth benches.
- Added: Academy style and mentality influence on youth match tactics.
- Changed: Academy standings, appearances, goals, fitness, injuries and reports update from completed engine results.
- Added: actual engine goal scorers are recorded in Academy reports and live commentary.
- Added: deterministic headless resolution for skipped youth fixtures.
- Improved: small senior squads receive reserve bench profiles when roster data is incomplete.

## 0.20.5.10
- Added: five-substitution match command with bench profiles and slot-preserving replacements.
- Added: match-view substitution selectors and substitution count.
- Added: penalty-area detection, penalty spot staging, goalkeeper positioning and seeded penalty outcomes.
- Improved: composure now influences open-play finishing and penalty conversion.
- Improved: restart staging positions the taker at the ball and keeps players outside the penalty area/arc for spot kicks.

## 0.20.5.9
- Added: snapshot-driven 2D match renderer with live players and ball.
- Added: match clock, score, commentary, possession and shot statistics.
- Added: live tempo, passing-style and pressing commands.
- Changed: first-team user fixtures for Kit Staff and Manager careers use the deterministic engine.
- Changed: league standings and rewards use the engine's completed score; skipped fixtures resolve deterministically.
