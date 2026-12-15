# Roadmap

## Match engine rebuild
| Phase | Scope | Status |
|---|---|---|
| 1 | Deterministic 22-player setup, profiles, fixed-step state | Merged; CI verified |
| 2 | Movement, carrying and ball control | Merged; CI verified |
| 3 | Passing, reception, interceptions and loose balls | Merged; CI verified |
| 4 | Tactical shapes, support runs, pressing, marking and offside-position detection | Merged; CI verified |
| 5 | Shooting, goalkeeper outcomes, rebounds and tackles | Merged; CI verified |
| 6 | Restarts, fouls/cards, fatigue and halftime recovery | Merged; CI verified |
| 7 | Tactical calibration, attribute influence, balance and performance profiling | Merged in 0.20.5.8; CI verified |
| 8 | Snapshot-driven viewer, commentary, live tactics and career integration | In progress; first-team user fixtures connected in 0.20.5.9 |

Phase 8 currently routes first-team user fixtures for Kit Staff and Manager careers through the deterministic engine. Match results are recorded in the league table only after the engine match is completed. If the user advances without opening the match, the same seeded simulation is resolved automatically. Youth fixtures retain their existing Academy result/presentation path for now.

Remaining Phase 8 work includes match reports and commentary polish, live tactical controls beyond tempo/passing/press, full offside infringement restarts, penalties, substitutions/bench integration, and further balancing/performance review.

## Other game systems
Career progression, youth academy, league/player data and existing UI remain in place. Broader board, staff, transfer and finance features remain on the project backlog.

## Version history
- 0.20.5.2–0.20.5.7: deterministic match engine foundation through match laws and endurance.
- 0.20.5.8: attribute calibration, tactical passing style and simulation performance profiling.
- 0.20.5.9: first-team engine match viewer and career result integration.
