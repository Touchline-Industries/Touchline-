# Roadmap

## Match engine rebuild
| Phase | Scope | Status |
|---|---|---|
| 1 | Deterministic 22-player setup, profiles, fixed-step state | Merged; CI verified |
| 2 | Movement, carrying and ball control | Merged; CI verified |
| 3 | Possession, passing, reception and interceptions | Merged; CI verified |
| 4 | Tactical shapes, support runs, pressing, marking and offside-position detection | Merged; CI verified |
| 5 | Shooting, goalkeeper outcomes, rebounds and tackles | Merged; CI verified |
| 6 | Restarts, fouls/cards, penalties, substitutions, composure, fatigue and halftime recovery | Merged in 0.20.5.10; CI verified |
| 7 | Tactical calibration, attribute influence, balance and performance profiling | Merged in 0.20.5.8; CI verified |
| 8 | Snapshot-driven viewer, commentary, live tactics and career integration | First-team and youth user fixtures connected in 0.20.5.11; validation pending |

First-team user fixtures for Kit Staff and Manager careers use the deterministic engine. Youth Coach and Scout U18 fixtures now use the same engine with youth-specific player profiles, club tactics, bench players and Academy result/report handoff. Career and Academy standings are updated from the engine result; skipped fixtures are resolved headlessly using the same seed.

Remaining work: final match report/commentary polish, broader statistical calibration, and integration/performance review across long career simulations.

## Other game systems
Career progression, youth academy, league/player data and existing UI remain in place. Broader board, staff, transfer and finance features remain on the project backlog.

## Version history
- 0.20.5.2–0.20.5.7: deterministic match engine foundation through match laws and endurance.
- 0.20.5.8: attribute calibration, tactical passing style and performance profiling.
- 0.20.5.9: first-team engine viewer and career result integration.
- 0.20.5.10: penalties, composure and substitutions/bench integration.
- 0.20.5.11: youth team engine profiles and Academy result integration.
