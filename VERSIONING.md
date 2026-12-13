# Versioning and releases

## Version format: `MAJOR.MINOR.PATCH.BUILD`

| Part | Bump when | Example |
|---|---|---|
| MAJOR | Saves or data from the previous major can no longer be loaded, or the game is reworked (for example 1.0 at first full release). | `1.0.0.x` |
| MINOR | A release adds features or systems (new screens, new career steps, new leagues). | `0.18.0.x` |
| PATCH | A release only fixes bugs or data, with no new features. | `0.17.1.x` |
| BUILD | Every exported build (test build or release). It goes up by one each time and **never resets**, so each build has a unique number. | `0.17.0.0` → `0.17.0.1` → `0.18.0.2` |

- The current version lives in the `VERSION` file. `project.godot` (`config/version`) and `installer/touchline.nsi` (`!define VERSION`) must match it; CI checks this with `tools/ci/check_version.py`.
- `0.17.0.0` is the imported 0.17.0 release. No build numbers were kept before it, so its build is 0.
- Work in progress between releases keeps the last released version in `VERSION` and records its changes under `## Unreleased` in `CHANGELOG.md`.
- Save files will carry their own save-format version, separate from the game version (not done yet; tracked as an issue).

## Cutting a release

1. Agree which pull requests are in. Merge them only with CI green.
2. Bump MAJOR, MINOR or PATCH as above and add 1 to BUILD, in `VERSION`, `project.godot` and `installer/touchline.nsi`.
3. Move `## Unreleased` in `CHANGELOG.md` under `## X.Y.Z (BUILD N) — YYYY-MM-DD`.
4. Check: CI green, the Windows export runs on the target laptop, a save from the previous release still loads.
5. Tag `vMAJOR.MINOR.PATCH.BUILD` on `main` and publish a GitHub release. Its notes say what changed, how it was tested, and what was **not** tested or claimed. Attach the installer, not source zips (GitHub makes those).
6. Only tag or publish when the project owner says go.

A test build that is not a release only bumps BUILD, and is not tagged.

The legacy Python game in `legacy/` keeps its own historical version (0.11.3) and is not bumped.
