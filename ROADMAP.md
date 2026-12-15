# Roadmap

## Match engine rebuild
| Phase | Scope | Status |
|---|---|---|
| 1 | Deterministic 22-player setup, profiles, fixed-step state | Merged; CI verified |
| 2 | Movement, carrying and ball control | Merged; CI verified |
| 3 | Possession, passing, reception and interceptions | Merged; CI verified |
| 4 | Tactical shapes, support runs, pressing, marking and offside-position detection | Merged; CI verified |
| 5 | Shooting, goalkeeper outcomes, rebounds and tackles | Merged; CI verified |
| 6 | Restarts, fouls/cards, penalties, substitutions, composure, fatigue and halftime recovery | Implemented in 0.20.5.10; validation pending |
| 7 | Tactical calibration, attribute influence, balance and performance profiling | Merged in 0.20.5.8; CI verified |
| 8 | Snapshot-driven viewer, commentary, live tactics and career integration | First-team user fixtures integrated in 0.20.5.9 |

First-team user fixtures for Kit Staff and Manager careers use the deterministic engine. Career standings are updated from the engine result; skipped fixtures are resolved headlessly using the same seed. Youth fixtures still use the Academy result/presentation path and remain to be migrated.

Phase 6 completion adds five-substitution support, bench profiles, composure-based finishing/penalties, penalty-area foul decisions and seeded penalty outcomes. The match viewer exposes manual substitution controls.

Remaining overall work: youth-specific engine profiles/result handoff, additional match report/commentary polish, broader statistical calibration and final integration review.

## Other game systems
Career progression, youth academy, league/player data and existing UI remain in place. Broader board, staff, transfer and finance features remain on the project backlog.

## Version history
- 0.20.5.2–0.20.5.7: deterministic match engine foundation through match laws and endurance.
- 0.20.5.8: attribute calibration, tactical passing style and performance profiling.
- 0.20.5.9: first-team engine viewer and career result integration.
- 0.20.5.10: penalties, composure and substitutions/bench integration.
