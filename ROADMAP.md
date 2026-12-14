# Roadmap

Statuses: **Planned**, **In progress**, **Implemented** (code is in the repo), **Verified** (play-tested on the target laptop, or covered by tests where marked). Nothing below is Verified by play test yet. Detailed work is tracked in [GitHub milestones](https://github.com/Touchline-Industries/Touchline-/milestones), one per phase.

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
| Live match view with moving players and ball | Implemented, needs play test |
| Momentum-aware movement and turning | Implemented, needs play test |
| Animated corner and goal-kick restart setup | Implemented, covered by setup tests; needs play test |
| Protected goal-kick dead-ball phase and opponent exclusion | Implemented, covered by regression tests; needs play test |
| Match engine specification ([MATCH_ENGINE.md](MATCH_ENGINE.md)) | Implemented |
| Player/team statistics | Planned |

## Phase 5 — Depth and polish
| Item | Status |
|---|---|
| Board expectations and club objectives | Planned |
| Staff relationships and club atmosphere | Planned |
| Animations, sound, accessibility, UI polish | In progress (screen transitions, button hover feedback and card fades added) |
| Performance profiling on the target laptop | Planned |
| Release packaging | In progress (NSIS installer) |

## Immediate next actions
1. Rework the live match engine beyond its current event-led replay: continuous possession phases, purposeful passing lanes, pressing, defensive shape, shot selection and live score events. The current match timeline still contains pre-generated events and is not yet a full autonomous football simulation.
2. Play-test tactical adherence, robotic learning, keeper saves, corners and goal kicks on Windows; tune the match engine from observed behaviour.
3. Tune the minigames and overall match pacing after the next Windows play-test.
1. Finish and verify 0.20.6: tune match movement and shooting, play-test visible corner and goal-kick restarts, review UI animations and reduced interface scale, then test the Windows build.
2. Add a save-format version and test compatibility with existing saves before changing save data structures.
3. Finish character creation (age, country) and difficulty modes.

## Version history
- Prototype: engine moved from Unreal to Godot; first office, laptop and job board.
- 0.12.0: Windows installer; squads from the legacy data.
- 0.13.0: textured office; careers, save slots, simple league.
- 0.14.0: dark candlelit retro style.
- 0.15.0: youth academy, scouting, U18 league, seasons roll over.
- 0.16.0: youth tactics, development, injuries, reports, loans, contracts, promotion.
- 0.17.0: job phone call, own lineups, live match view, sounds.
- 0.18.0: 2D match pitch, UI redesign, new crowd cheer.
- 0.19.0: tile menus, job centre with acceptance chances, unemployed start.
- 0.20.0: computer desktop UI, purple and mint.
- 0.20.1: four minigames.
- 0.20.2: twenty minigames.
- 0.20.3: minigames affect the game; reputation from big moments.
- 0.20.4: challenge before every match.
- 0.20.5.0: live 2D match simulation with player movement, passing, runs, interceptions, shots and tactical instructions.
- 0.20.5.1: fix pass reception so reaching a predicted pass endpoint does not transfer possession while the receiver is still away from the ball.

## Next up
- 0.20.6: improve match movement and shooting, add visible corner and goal-kick restarts, add subtle UI animations and reduce the overall UI scale; then test and tune the Windows build.
