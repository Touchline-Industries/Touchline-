# Changelog

## 0.20.5.9
- Added: snapshot-driven 2D match renderer with live players and ball.
- Added: match clock, score, commentary, possession and shot statistics driven by simulation snapshots.
- Added: live tempo, passing-style and pressing commands.
- Changed: first-team user fixtures in Kit Staff and Manager careers now use the deterministic engine.
- Changed: league standings and match rewards now use the engine's completed score; skipped fixtures resolve deterministically in the background.
- Preserved: youth fixtures continue using the Academy match/result path while their squad integration is prepared.

## 0.20.5.8
- Added: centralized calibration for fatigue-adjusted player attribute influence.
- Added: tactical passing style and tempo influence on pass selection.
- Added: deterministic simulation performance profiler and regression tests.

## 0.20.5.7
- Added: throw-ins, corners, goal kicks, free kicks and kickoffs with restart state and exclusion radius.
- Added: seeded foul decisions and disciplinary cards.
- Added: stamina drain, fatigue-adjusted movement/finishing and halftime recovery.
