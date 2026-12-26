# Changelog

## Unreleased
- Improved: match-engine CI now runs the 50-match Premier League reference extraction; benchmark reports pass-decision triggers, pass distances and uncontrolled outcomes.
- Improved: match AI now evaluates shot quality, defensive pressure and passing outlets before shooting; build-up choices respond to width/risk instructions, and goalkeepers can sweep for reachable loose balls or opponent passes. Forward passes can also lead fast, goalward runners into space.
- Added: offline StatsBomb Open Data importer with per-match metrics and per-90 reference distributions.
- Added: calibration methodology, source attribution and event-data limitations documentation.
- Added: automated tests for event counting, pass completion, per-90 aggregation and approximate possession timing.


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
