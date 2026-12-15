# Roadmap

## Match engine rebuild
| Phase | Scope | Status |
|---|---|---|
| 1 | Deterministic 22-player setup, profiles, fixed-step state | Implemented; CI verified |
| 2 | Movement, carrying and ball control | Implemented; CI verified |
| 3 | Passing, reception, interceptions and loose balls | Implemented; CI verified |
| 4 | Tactical shapes, support runs, pressing, marking and offside-position detection | Implemented; CI verified |
| 5 | Shooting, goalkeeper outcomes, rebounds and tackles | Implemented; CI verified |
| 6 | Restarts, fouls/cards, fatigue and halftime recovery | Implemented; CI verified |
| 7 | Tactical calibration, attribute influence, balance and performance profiling | Implemented in 0.20.5.8; CI pending |
| 8 | Snapshot-driven viewer, commentary, live tactics and career integration | Planned |

The replacement simulation remains separate from the live match viewer. User evaluation remains deferred until Phase 8 integration.

## Other game systems
Career progression, youth academy, league/player data and existing UI remain in place. Broader board, staff, transfer and finance features remain on the project backlog.

## Version history
- 0.20.5.2–0.20.5.7: deterministic match engine foundation through match laws and endurance.
- 0.20.5.8: attribute calibration and simulation performance profiling.
