# Touchline

Touchline is a football career-management game. You start in a lower-level club job (kit staff, youth coach, scout), build reputation and progress toward first-team management.

## Status

The current source version is **0.20.5.1** (see [VERSIONING.md](VERSIONING.md)). The project is built with Godot 4.5 and uses the Compatibility renderer. The game includes a career hub, a computer-style management interface, job progression, youth football systems, pre-match challenges and a live 2D match simulation. See the [roadmap](ROADMAP.md) for implementation and verification status.

## Play Touchline on Windows

**You do not need Godot, Git or Git LFS to play an already-built installer.**

1. Open the [Touchline GitHub Releases page](https://github.com/Touchline-Industries/Touchline-/releases/latest).
2. Download the Windows installer (`Touchline-Setup-*.exe`) attached to the latest release. Do not download the repository's source-code ZIP files.
3. Run the installer. If Windows asks you to confirm, check that you downloaded it from the Touchline repository's Releases page before continuing.
4. Finish setup and launch **Touchline** from the desktop shortcut or Windows Start menu.

If the latest release has no Windows installer attached, a packaged installer has not been published there yet. The source version number alone does not mean a matching Windows installer has been built or released.

## Develop the game from source

These steps are for contributors, not ordinary players.

1. Install [Git](https://git-scm.com/) and [Git LFS](https://git-lfs.com/).
2. Run `git lfs install` once.
3. Clone the repository and check out the branch you want to work on.
4. Install [Godot 4.5](https://godotengine.org/download) (standard build).
5. Open `project.godot` in Godot and press **F5**.

Controls: WASD move, mouse look, E to use the laptop, F1 toggles shadows, Esc frees the mouse.

To create a Windows installer, export the **Windows** preset (writes `build/Touchline.exe`), then compile `installer/touchline.nsi` with NSIS. This builds an installer from the source currently checked out; it does not publish a GitHub release.

## Run the tests

```sh
godot --headless --import                              # first time only
godot --headless --script res://tests/run_tests.gd     # Godot unit tests
tools/ci/godot_smoke.sh "$(command -v godot)"          # open the main scene for 300 frames
python3 tools/ci/check_version.py                      # version numbers agree
cd legacy && python3 -m pytest -q                      # legacy Python tests
```

CI runs these checks on pull requests ([.github/workflows/ci.yml](.github/workflows/ci.yml)).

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
- [Live match engine specification](MATCH_ENGINE.md)
- [Changelog](CHANGELOG.md)
- [Decisions log](DECISIONS.md)
- [Contributing](CONTRIBUTING.md): branches, pull requests, tests, decisions, issues
- [Versioning and releases](VERSIONING.md)
- [Agent instructions](AGENTS.md): for AI coding assistants
- Bugs and planned work: [GitHub issues](https://github.com/Touchline-Industries/Touchline-/issues) and [milestones](https://github.com/Touchline-Industries/Touchline-/milestones)

## Rule

A feature is complete only when its implementation is in the repository and has been checked. Plans, mockups, placeholders and untested code are not verified features.
