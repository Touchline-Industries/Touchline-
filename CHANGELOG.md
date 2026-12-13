# Changelog

Newest first. Each pull request that changes the game adds a line under Unreleased (Added, Changed, Fixed or Removed). Version rules: [VERSIONING.md](VERSIONING.md).

## Unreleased
- Changed: source is unpacked in the repository (Godot game at the root, legacy Python game in `legacy/`); source zips removed from the tree.
- Added: Godot unit tests, main-scene smoke run, CI for Godot and legacy tests, version check.
- Added: `MAJOR.MINOR.PATCH.BUILD` versioning (`VERSION` file); the imported release is `0.17.0.0`.
- Changed: images and audio are stored with Git LFS.
- Changed: docs updated for Godot; branch/PR rules, dated decisions log, AGENTS.md, PR and issue templates.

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
