# Instructions for AI coding agents

This file is for AI assistants (Claude, Codex, Copilot and others) working in this repository. People should read [CONTRIBUTING.md](CONTRIBUTING.md); everything there applies to agents too.

## Read first
1. [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md): the vision, and the data and honesty rules.
2. [CONTRIBUTING.md](CONTRIBUTING.md): branches, pull requests, tests, decisions, issues.
3. [ROADMAP.md](ROADMAP.md) and the open GitHub issues, so you do not redo or contradict settled work.
4. [DECISIONS.md](DECISIONS.md) before proposing anything that changes direction.

## Project facts
- Engine: **Godot 4.5**, Compatibility renderer, GDScript. Not Unreal (that was dropped).
- Game logic: `scripts/career.gd` (career, saves, league simulation) and `scripts/academy.gd` (youth academy). UI: `scripts/laptop_ui.gd`, `scripts/lineup.gd`, `scripts/match_view.gd`. Scene building: `scripts/main.gd`.
- `legacy/` is the old Python/Panda3D game (0.11.3). Read it for reference; do not change it unless asked.
- `data/*.json` is an EA SPORTS FC 26 snapshot. Do not edit, add or remove player data unless asked.
- Images and audio are in Git LFS. If `assets/*.png` are tiny text files, run `git lfs pull`.
- Target machine: Intel UHD integrated graphics. Avoid heavy rendering features.

## Rules
- Never commit to `main`. Work on a branch and open a pull request with the template filled in.
- Only commit, push, merge, tag or release when the person you work for asks.
- Run the checks in the README "Run the tests" section before pushing, and report exactly what ran and what passed or failed.
- Add or update tests in `tests/` for every behaviour change. Never skip, weaken or delete a failing test to get green.
- Say plainly what was not tested. A headless run is not a play test, and you cannot play-test the 3D game.
- Never claim a feature, build, test result, club, player or count that is not in the repository.
- Label EA FC ratings as EA FC ratings or estimates, never as official Football Manager ratings. Initials are not official club badges.
- Log agreed decisions in DECISIONS.md; mark your own recommendations **(suggest)**.
- Keep the version numbers in step (VERSIONING.md) and add a line to CHANGELOG.md under Unreleased.
