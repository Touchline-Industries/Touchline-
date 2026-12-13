# Roadmap

Statuses: **Planned**, **In progress**, **Implemented** (code is in the repo), **Verified** (play-tested on the target laptop, or covered by tests where marked). Nothing below is Verified by play test yet. Detailed work is tracked in [GitHub milestones](https://github.com/masMandourian/Touchline-/milestones), one per phase.

## Phase 0 — Repository foundation
| Item | Status |
|---|---|
| Project documentation and development rules | Implemented |
| Import the legacy Python/Panda3D project (`legacy/`, 0.11.3) | Implemented |
| Import club/player/league data (`data/`, 24 leagues) | Implemented |
| Legacy tests run (236 pass headless, without Panda3D) | Verified (CI) |
| CI for Godot tests, smoke run and legacy tests | Implemented |
| Licence chosen | Planned |

## Phase 1 — Godot foundation
| Item | Status |
|---|---|
| Godot project that loads | Verified (CI smoke run) |
| First-person movement and interaction | Implemented, needs play test |
| Textured office with lighting and footsteps | Implemented, needs play test |
| Laptop UI navigation | Implemented, needs play test |
| Full graphics settings (only a shadow toggle so far) | Planned |
| Packaged Windows build and installer | Implemented, needs a run on Windows |

## Phase 2 — Career loop
| Item | Status |
|---|---|
| Character creation (name only; age and country missing) | In progress |
| Three save slots and save/load | Implemented, save/load covered by tests |
| Versioned save data | Planned |
| Difficulty modes (Balanced, Challenging, Hardcore) | Planned |
| Daily tasks and role progression (kit staff → youth coach → scout → manager) | Implemented, covered by tests |
| Job applications with a phone call | Implemented, covered by tests |
| Interviews, offers and contracts for the manager | Planned |
| Inbox and day advancement | Implemented, needs play test |
| Calendar screen and calls beyond job offers | Planned |

## Phase 3 — Football operations
| Item | Status |
|---|---|
| Club/league/player data in the game (squads tab) | Implemented |
| Squad screens and player profiles | In progress |
| Youth academy: squad, training focus, scouting, trials, U18 league, loans, contracts, promotion | Implemented, core rules covered by tests |
| Senior training and coaching tasks | Planned |
| Scouting and recruitment for the first team | Planned |
| Transfers, wages, finances | Planned |
| Tactics: formation and mentality (youth and first team), hand-picked XI | Implemented, needs play test |

## Phase 4 — Match simulation
| Item | Status |
|---|---|
| Simplified league simulation, fixtures, tables, season rollover | Implemented, covered by tests |
| Live match view | Implemented, needs play test |
| Match engine specification | Planned |
| Player/team statistics | Planned |

## Phase 5 — Depth and polish
| Item | Status |
|---|---|
| Board expectations and club objectives | Planned |
| Staff relationships and club atmosphere | Planned |
| Animations, sound, accessibility, UI polish | In progress (sound effects added) |
| Performance profiling on the target laptop | Planned |
| Release packaging | In progress (NSIS installer) |

## Immediate next actions
1. Play-test 0.17.0 on the target laptop and file what breaks as issues.
2. Add a save-format version and test that 0.13–0.17 saves still load.
3. Finish character creation (age, country) and difficulty modes.
