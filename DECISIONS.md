# Decisions log

Every decision that changes the game's direction, scope, data rules, tools or working rules gets a row here, newest first, in the same pull request that acts on it. A recommendation is not a decision until the people named in "Who agreed" have agreed; until then, open an issue labelled `decision` and mark the idea **(suggest)**.

Format: `date | decision | why | who agreed`. Use `YYYY-MM-DD`. If the exact date is unknown, give the range the repository history supports.

| Date | Decision | Why | Who agreed |
|---|---|---|---|
| 2026-12-13 | Goal kicks use a protected dead-ball phase: opponents stay outside the penalty area until the keeper kicks, with a five-second maximum setup delay. | Prevents immediate keeper dispossession and enforces the restart exclusion zone. | Project owner (approved match-engine rebuild plan) |
| 2026-12-13 | Images and audio are stored with Git LFS (`.gitattributes`). Files already in history stay as they were. League JSON is not in LFS. | Assets change often; normal git would grow with every change. | Shadow |
| 2026-12-13 | Short squads in the league data (fewer than 11 players) are tracked as an issue; the data test warns instead of failing. | Keeps CI green while the data source question is open. | Shadow |
| 2026-12-13 | Versions use `MAJOR.MINOR.PATCH.BUILD`; rules in VERSIONING.md. | One unique number per exported build. | Shadow |
| 2026-12-13 | Work goes through branches and pull requests with green CI; rules in CONTRIBUTING.md. Open work is tracked as GitHub issues and milestones. | All earlier changes were uploads straight to `main`. | Shadow |
| 2026-12-13 | Source lives unpacked in the repo: the Godot game at the root, the Python/Panda3D game under `legacy/`. Source zips are no longer committed. | Zips cannot be reviewed, diffed or tested. | Shadow |
| 2026-12-13 | The licence for the repository is still open (issue in the backlog). The EA SPORTS FC 26 data stays in the repo for now and will be reviewed later. | Repository is public; needs the owner's check. | Shadow |
| 2026-12-08 to 2026-12-12 | Main engine is Godot 4.5 with the Compatibility renderer, replacing Unreal Engine 5.5.4. | Performance on Intel UHD integrated graphics; the UE5 project would not build (`TouchlineUE5` module not found). | Project owner (recorded in the 0.12.0 docs) |
| before 2026-12-08 | Visual direction: stylized 3D. Scope: full career-management game. | | Project owner |
| before 2026-12-08 | Optimize for Intel UHD integrated graphics; scalable settings and efficient assets. | Developer laptop is the target machine. | Project owner |
| before 2026-12-08 | Use real clubs and players where reliable data is available. EA FC ratings are never called official Football Manager ratings. Placeholders are never called official club logos. | Data honesty. | Project owner |
| before 2026-12-08 | Three save slots. Difficulty modes Balanced, Challenging, Hardcore. Career starts in lower-level jobs; first-team manager roles need progression. Avoid excessive popups. | Game design. | Project owner |
| before 2026-12-08 | Keep the Python/Panda3D game as a legacy reference and never overwrite the only copy of a working version. Never claim tests or builds passed unless they were run. | Protect working code and keep claims honest. | Project owner |
