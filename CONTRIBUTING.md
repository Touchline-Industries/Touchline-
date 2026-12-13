# Contributing

Read [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md), [ROADMAP.md](ROADMAP.md) and the open [issues](https://github.com/masMandourian/Touchline-/issues) before changing anything. Inspect existing behaviour before rewriting it.

## Branches and pull requests

- **Never commit or upload straight to `main`.** Every change goes through a pull request.
- One branch per change, named `feat/…`, `fix/…`, `docs/…`, `data/…`, `test/…` or `chore/…` plus a short hyphenated topic, for example `feat/job-interviews`.
- One purpose per pull request. Do not mix a refactor with a feature, or a data import with code changes.
- Fill in the pull request template: why, which issue or roadmap item it serves, how it was tested, what was not tested.
- **Merge only when every CI check is green.** A check that is still running counts as red. Never skip, weaken or delete a failing test to get green; if a known problem has to be tolerated, that is a decision (see below) with an issue.
- Squash merge, then delete the branch.
- Images and audio (`.png`, `.jpg`, `.webp`, `.wav`, `.ogg`, `.mp3`) go through Git LFS (see `.gitattributes`). Add a new binary type to `.gitattributes` before committing it.
- Do not commit generated folders (`.godot/`, `build/`), secrets, personal data, save files or source zips.

## Commit and PR titles

Plain sentences, with an optional area prefix:

- `docs: establish project roadmap`
- `feat(career): add job application flow`
- `fix(academy): stop duplicate prospect names`
- `data: import Swiss league squads`

## Tests

- Run the checks listed under "Run the tests" in the [README](README.md) before opening a pull request. CI runs the same ones.
- Every behaviour change gets a test in `tests/test_*.gd`; every bug fix gets a test that would have caught it. Game logic belongs in scripts that can be tested without the 3D scene (like `career.gd` and `academy.gd`).
- Things CI cannot check (how it looks, feel, performance on the target laptop, the Windows installer) must be play-tested by hand. Say in the pull request what was play-tested and on which machine. A headless pass is not a play test.
- Report results truthfully: what ran, what passed, what failed, what was not run.

## Decisions

Any choice that changes direction, scope, data rules, tools or working rules is logged in [DECISIONS.md](DECISIONS.md) as `date | decision | why | who agreed`, in the same pull request that acts on it. A suggestion stays an issue labelled `decision` until it is agreed.

## Issues and milestones

- Bugs, planned features and open questions are GitHub issues, one topic per issue, grouped into milestones that follow the roadmap phases.
- Labels: `bug`, `feature`, `data`, `docs`, `tests`, `ci`, `decision`, `blocked`, `legacy`, `backlog`.
- Link the issue in the pull request (`Closes #12`).

## Versions and releases

See [VERSIONING.md](VERSIONING.md). Update `CHANGELOG.md` under `## Unreleased` in every pull request that changes the game.

## Definition of done

Implementation merged through a pull request with green CI, behaviour checked in the running game (or the gap written down), tests added, and the changelog, roadmap and decisions log updated where they apply.
