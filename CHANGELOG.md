# Changelog

Newest first. Each pull request that changes the game adds a line under Unreleased (Added, Changed, Fixed or Removed). Version rules: [VERSIONING.md](VERSIONING.md).

## Unreleased
- Added: Phase 3 possession model with pressure-aware pass selection, receiver arrival-time estimates, moving pass trajectories, interception lanes and loose-ball recovery.
- Added: regression tests for pass selection, completed and missed receptions, interceptions and deterministic possession sequences.
- Added: Phase 2 deterministic player locomotion, ball-carrier dribbling, formation-relative support positioning, free-ball friction and field-boundary handling.
- Added: headless regression tests for active movement, ball attachment, speed limits, field bounds and seeded movement determinism.
- Added: Phase 1 match-engine foundation with normalized 22-player setups, player profiles, isolated ball/state models, seeded simulation instances, fixed 100 ms ticks and validated phase commands.
- Added: deterministic headless tests for match setup, fixed-step timing, command handling and full-time state.
- Fixed: goal kicks now use a protected dead-ball phase. Opponents are kept outside the penalty area, cannot press or contest the ball, and are released only after the goalkeeper kicks to a teammate (with a five-second setup timeout).
- Added: regression coverage for goal-kick exclusion zones, dead-ball protection and 1,000 deterministic restart scenarios.
- Changed: expanded ball-relative off-ball movement and increased the frequency of purposeful attacking runs so players shift and support possession more actively.
- Fixed: random commentary no longer invents corner kicks; a corner is now awarded only when the goalkeeper saves an on-target shot behind the goal, while an attacker-driven miss results in a goal kick.
- Added: robotic learning is stored as a persistent player attribute and shown on the team sheet; tactical instructions are more clearly surfaced as Tactics & XI.
- Changed: minigames allow one additional mistake and provide 15% more time during active play.
- Changed: match players preserve more momentum through turns, reducing abrupt directional changes.
- Changed: shots now vary in travel speed and miss spread; opposing goalkeepers anticipate the shot line, and restart events appear in match commentary.
- Added: visible corner and goal-kick restart sequences; corners go to the attacking side and goal kicks to the defending goalkeeper, with the ball moving to the restart spot.
- Added: regression tests for corner and goal-kick restart setup.
- Changed: reduced key interface dimensions and typography by approximately 10–15% in major hub elements.
- Added: subtle page fade-ins, button hover feedback and dashboard card entrance fades.
- Added: integrated the uploaded 0.20.5 Godot gameplay scripts into the root project, including live 2D match simulation, tactical team sheets and pre-match minigames; existing assets, league data and legacy project remain in place.
- Fixed: a pass no longer grants possession merely because the ball reaches its predicted endpoint. The receiver must actually be within the 1.8 m control radius, preventing the ball from snapping to a distant player.
- Added: regression tests for pass-reception control distance.
- Changed: UI text uses the bundled Barlow fonts when present and falls back to Godot's built-in font when those optional font files are absent.
- Changed: synchronized source version metadata to 0.20.5.1. This is a source update only; no Windows installer was exported.
- Added: player-focused Windows installation instructions, separate from developer setup.
- Changed: NSIS installer script version synchronized with the current project version, 0.20.4.7.
- Changed: README and roadmap links now point to the Touchline-Industries repository.
- Changed: roadmap next actions now refer to testing the current source and latest available Windows installer.
- Changed: source is unpacked in the repository (Godot game at the root, legacy Python game in `legacy/`); source zips removed from the tree.
- Added: Godot unit tests, main-scene smoke run, CI for Godot and legacy tests, version check.
- Added: `MAJOR.MINOR.PATCH.BUILD` versioning (`VERSION` file); the imported release was `0.17.0.0`.
- Changed: images and audio are stored with Git LFS.
- Changed: docs updated for Godot; branch/PR rules, dated decisions log, AGENTS.md, PR and issue templates.

**Packaging note:** This change updates the NSIS script only. It does not export the game, compile a new installer, test the installer on Windows, or publish a release.

## 0.20.4 (BUILD 7) — 2026-12-13
- The minigame is now a challenge before every match instead of a daily task.

## 0.20.3 (BUILD 6) — 2026-12-13
- Minigames change the game instead of giving reputation. Reputation comes from breakouts, advice that works and upsets. Sackings can open jobs.

## 0.20.2 (BUILD 5) — 2026-12-13
- 20 minigames, five per job.

## 0.20.1 (BUILD 4) — 2026-12-13
- Daily tasks are now four minigames, one per job.

## 0.20.0 (BUILD 3) — 2026-12-13
- Computer desktop around the game UI, purple and mint colour scheme.

## 0.19.0 (BUILD 2) — 2026-12-13
- Tile hub UI, create-career menu, job centre with acceptance chances, unemployed start.

## 0.18.0 (BUILD 1) — 2026-12-13
- 2D match view with players and ball, redesigned laptop UI, new crowd cheer. Barlow fonts (OFL).

## 0.17.0
- New laptop UI, sound effects, job applications with a phone call, hand-built lineups, live match view.

## 0.16.0
- Youth lineup and tactics, development plans, injuries, match reports, loans, contracts, first-team promotion, player histories.

## 0.15.0
- Youth academy: training focus, scouting, trials, U18 league.
- Seasons roll over.

## 0.14.0 (no source zip was uploaded for this version)
- Dark candlelit retro art style with pixel and dither filter.

## 0.13.0
- Textured office using legacy assets, new lighting, footsteps.
- Career creation, 3 save slots, daily tasks, role progression, simplified league simulation, mentality.

## 0.12.0
- Squads tab reading the legacy league data.
- Windows installer.

## Before 0.12.0 — Godot prototype
- Switched engine to Godot 4.5.
- Added first-person office, laptop UI and placeholder job board.

## Before 0.12.0 — Repository foundation
- Added project context, roadmap, decisions and known-issues tracking. (Migration, career-system and database notes under `Documentation/` were linked but never uploaded; the links are removed.)
- Established a rule against claiming implementation or verification without repository evidence.

## Historical notes (Unreal period)
- Legacy game was developed in Python/Panda3D.
- League and player database work was completed in league-by-league updates.
- Unreal migration target selected: UE 5.5.4, stylized visuals, full game scope.
- Unreal reported: `The game module 'TouchlineUE5' could not be found. Please ensure that this module exists and that it is compiled.`
- The last legacy Python/Panda3D version is 0.11.3, now in `legacy/` with its own CHANGELOG.
