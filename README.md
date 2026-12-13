# Touchline

Touchline is a football career-management game. You start in a lower-level club job (kit staff, youth coach, scout), build reputation and progress toward first-team management.

## Status

Version **0.17.0.0** (see [VERSIONING.md](VERSIONING.md)). A Godot 4.5 prototype: a first-person office, a laptop UI, three save slots, daily tasks and role progression, job applications with a phone call, a youth academy with U18 league, hand-picked lineups, a simplified league simulation and a live match view. Most of it has not been play-tested on the target laptop yet; the [roadmap](ROADMAP.md) says what is implemented and what is verified.

## Run the game

1. Install [Git LFS](https://git-lfs.com) and run `git lfs install` once before cloning: images and audio are stored with LFS. Without it the assets are small pointer files and the game shows no textures or sound.
2. Install [Godot 4.5](https://godotengine.org/download) (standard build).
3. Open `project.godot` in Godot and press **F5**.

Controls: WASD move, mouse look, E to use the laptop, F1 toggles shadows, Esc frees the mouse.

To build the Windows installer: export with the **Windows** preset (writes `build/Touchline.exe`), then compile `installer/touchline.nsi` with NSIS.

## Run the tests

```sh
godot --headless --import                              # first time only
godot --headless --script res://tests/run_tests.gd     # Godot unit tests
tools/ci/godot_smoke.sh "$(command -v godot)"          # open the main scene for 300 frames
python3 tools/ci/check_version.py                      # version numbers agree
cd legacy && python3 -m pytest -q                      # legacy Python tests
```

CI runs all of these on every pull request ([.github/workflows/ci.yml](.github/workflows/ci.yml)).

## Repository layout

| Path | What it is |
|---|---|
| `project.godot`, `scenes/`, `scripts/`, `assets/` | The Godot game |
| `data/` | League, club and player data (EA SPORTS FC 26 snapshot; see the data notes in [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md)) |
| `tests/` | Godot unit tests and the headless test runner |
| `installer/` | NSIS script for the Windows installer |
| `tools/ci/` | Scripts CI runs |
| `legacy/` | The Python/Panda3D game, version 0.11.3, kept as a reference. Godot ignores it (`.gdignore`). Its README heading still says 0.8.9; its CHANGELOG is the source for the version. |

Older source zips (Godot 0.12.0–0.16.0) were uploaded before the source was unpacked; they remain in git history (commits `bb28c71` and `3763232`). There was no 0.14.0 zip.

## Documents

- [Project context](PROJECT_CONTEXT.md): vision, rules for data and claims, performance target
- [Roadmap](ROADMAP.md)
- [Changelog](CHANGELOG.md)
- [Decisions log](DECISIONS.md)
- [Contributing](CONTRIBUTING.md): branches, pull requests, tests, decisions, issues
- [Versioning and releases](VERSIONING.md)
- [Agent instructions](AGENTS.md): for AI coding assistants
- Bugs and planned work: [GitHub issues](https://github.com/masMandourian/Touchline-/issues) and [milestones](https://github.com/masMandourian/Touchline-/milestones)

## Rule

A feature is complete only when its implementation is in the repository and has been checked. Plans, mockups, placeholders and untested code are not verified features.
