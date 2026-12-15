# Roadmap

## Match engine rebuild
| Phase | Scope | Status |
|---|---|---|
| 1 | Deterministic 22-player setup, profiles, fixed-step state | Implemented; CI verified |
| 2 | Movement, carrying and ball control | Implemented; CI verified |
| 3 | Passing, reception, interceptions and loose balls | Implemented; CI verified |
| 4 | Tactical shapes, support runs, pressing, marking and offside-position detection | Implemented; CI verified |
| 5 | Shooting, goalkeeper outcomes, rebounds and tackles | Implemented in 0.20.5.6; CI verified |
| 6 | Restarts, fouls/cards, fatigue and halftime recovery | Implemented in 0.20.5.7; CI pending |
| 7 | Tactical calibration, attribute influence, balance and performance profiling | Planned |
| 8 | Snapshot-driven viewer, commentary, live tactics and career integration | Planned |

The new simulation remains separate from the current event-led match viewer until it can produce complete matches and the replacement presentation is ready. No user testing is requested before Phase 8 integration.

## Other game systems
Career progression, youth academy, league/player data and existing UI remain in place. Broader board, staff, transfer and finance features remain on the project backlog.

## Version history
- 0.20.5.2: deterministic match-engine foundation.
- 0.20.5.3: movement and ball control.
- 0.20.5.4: possession, passing and interceptions.
- 0.20.5.5: tactical intelligence.
- 0.20.5.6: shooting, keeper outcomes, rebounds, tackles and score state.
- 0.20.5.7: restart laws, exclusion zones, fouls/cards and stamina/endurance.
