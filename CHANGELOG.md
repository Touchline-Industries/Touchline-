# Changelog

## 0.20.5.10
- Added: five-substitution match command with bench player profiles and slot-preserving replacements.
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
- Preserved: youth fixtures continue using the Academy match/result path.

## 0.20.5.8
- Added: centralized calibration for fatigue-adjusted player attribute influence.
- Added: tactical passing style and tempo influence on pass selection.
- Added: deterministic simulation performance profiler and regression tests.
