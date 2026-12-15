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
| 8 | Snapshot-driven viewer, commentary, live tactics and career integration | Implemented in 0.20.5.11; CI and Windows build verified |

All eight phases of Claude's match-engine rebuild plan are implemented.

## Career integration
- First-team user fixtures for Kit Staff and Manager careers use the deterministic engine.
- Youth Coach and Scout U18 fixtures use youth-specific profiles, team tactics and Academy result handoff.
- Live viewer supports tempo, passing style, pressing and up to five substitutions per team.
- Goal scorers, cards, fouls and substitution events appear in the match commentary.
- Career and Academy standings/player development update from the completed engine result.
- Unwatched fixtures are resolved headlessly using the same seed, without per-tick snapshot allocations.
- Small club squads receive generated reserve profiles only when source roster data does not provide a usable bench.

## Verification
- 79 automated checks passed with 0 failed checks.
- Main-scene headless smoke test passed.
- Windows game export, NSIS installer build and artifact upload passed.
- Existing data warning: Real Sociedad B has fewer than 11 players (tracked in issue #1).

The next milestone is full-match user evaluation. Further balancing should be based on observed matches rather than speculative tuning.

## Other game systems
Career progression, youth academy, league/player data and existing UI remain in place. Broader board, staff, transfer and finance features remain on the project backlog.

## Version history
- 0.20.5.2–0.20.5.7: deterministic match engine foundation through match laws and endurance.
- 0.20.5.8: attribute calibration, tactical passing style and performance profiling.
- 0.20.5.9: first-team engine viewer and career result integration.
- 0.20.5.10: penalties, composure and substitutions/bench integration.
- 0.20.5.11: youth engine career integration and final Phase 8 wiring.
