# Match engine architecture

The replacement engine is being developed separately from the existing event-led match presentation. It is deterministic, renderer-independent and advances in fixed 100 ms ticks. It does not yet replace the match shown to players.

## Simulation contract
- Construct with `MatchSim.new(setup, seed)`.
- Advance with `step()`; each call advances 0.1 simulation seconds.
- Queue commands with `queue_command(command)`; accepted commands apply on the next tick.
- Read deep-copy state with `snapshot()` and totals with `result()`.
- Simulation randomness comes only from its seeded RNG.

## Implemented
- Setup/profiles: 22 normalized players from team sheets.
- Movement: pace-based acceleration, formation movement, carrying and loose-ball friction.
- Possession: pass selection, predicted receiving, interceptions and loose-ball recovery.
- Team brain: tactical shape, support, pressing, marking and offside-position detection.
- Finishing: shots, skill/distance/angle quality, goalkeeper influence, goals, rebounds and tackles.
- State: score, latest match event, restart countdown, fouls and cards.
- Match laws: throw-ins, corners, goal kicks, free kicks and kickoffs; staged restarts enforce the 9.15 m exclusion radius.
- Discipline: seeded close-contact foul decisions and yellow/red card outcomes.
- Endurance: stamina drain, fatigue-adjusted pace/finishing and halftime recovery.

## Remaining work
6. Remaining match laws and endurance: penalty-area decisions, penalty kicks, composure, substitutions and calibration of foul/card frequency.
7. Calibration: tactical sensitivity, player attribute influence, balance and performance profiling.
8. Presentation and career integration: snapshot-driven match viewer, commentary, live tactical changes, match reports and retirement of pre-generated score events.

The existing `scripts/pitch.gd` and `scripts/match_view.gd` are intentionally unchanged until the replacement viewer is ready.
