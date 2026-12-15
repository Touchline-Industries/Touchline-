# Match engine architecture

The replacement engine is deterministic, renderer-independent and advances in fixed 100 ms ticks. The live match renderer reads snapshots and never makes football decisions.

## Simulation contract
- Construct with `MatchSim.new(setup, seed)`.
- Advance with `step()`; each call advances 0.1 simulation seconds.
- Use `step(false)` for headless progression without allocating a deep-copy snapshot.
- Queue commands with `queue_command(command)`; accepted commands apply on the next tick.
- Read deep-copy state with `snapshot()` and totals with `result()`.
- Simulation randomness comes only from its seeded RNG.

## Implemented engine systems
- Setup/profiles: senior and youth player profiles, player attributes, fitness and bench profiles.
- Movement: pace-based acceleration, formation movement, carrying and loose-ball friction.
- Possession: pass selection, predicted receiving, interceptions and loose-ball recovery.
- Team brain: tactical shape, support, pressing, marking and offside-position detection.
- Finishing: shots, shooting/composure influence, goalkeeper outcomes, goals, rebounds and tackles.
- Match laws: throw-ins, corners, goal kicks, free kicks, kickoffs, exclusion zones, seeded fouls/cards and penalty decisions/kicks.
- Endurance: stamina drain, fatigue-adjusted skills/movement and halftime recovery.
- Substitutions: up to five queued substitutions per team; bench profiles inherit the outgoing player's tactical slot.
- Calibration: player ratings, tempo, passing style, fatigue and performance profiling.

## Career integration
- First-team user fixtures for Kit Staff and Manager careers use the new engine.
- Youth Coach and Scout U18 fixtures use youth-specific profiles and Academy result handoff.
- Career and Academy standings update from completed engine scores; unresolved fixtures are deterministically simulated if the user advances without watching.
- Live viewer supports tempo, passing, pressing and substitutions.

## Remaining review
Final match report/commentary polish, broader statistical calibration and performance review across full-season career simulations.
