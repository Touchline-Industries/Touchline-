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
- Setup/profiles: 22 players built from team sheets, player attributes and bench profiles.
- Movement: pace-based acceleration, formation movement, carrying and loose-ball friction.
- Possession: pass selection, predicted receiving, interceptions and loose-ball recovery.
- Team brain: tactical shape, support, pressing, marking and offside-position detection.
- Finishing: shots, shooting/composure influence, goalkeeper outcomes, goals, rebounds and tackles.
- Match laws: throw-ins, corners, goal kicks, free kicks, kickoffs, exclusion zones, seeded fouls/cards and penalty decisions/kicks.
- Endurance: stamina drain, fatigue-adjusted skills/movement and halftime recovery.
- Substitutions: up to five queued substitutions per team; bench profiles inherit the outgoing player's tactical slot.
- Calibration: player ratings, tempo, passing style, fatigue and performance profiling.

## Phase 8 integration
- `engine_match_view.gd` advances the simulation and displays the clock, score, event feed and statistics.
- `match_pitch_view.gd` renders snapshots only.
- Live tactical and substitution commands are queued into the simulation and applied at the next tick.
- First-team user fixtures for Kit Staff and Manager careers use the new engine.
- Career standings are updated from the completed engine result; unresolved fixtures are deterministically simulated if the user advances without watching.
- Youth fixtures remain on the Academy path until youth-specific profiles and result handoff are migrated.

## Remaining integration work
Youth fixtures, more detailed match reports/commentary, broader statistical calibration and final integration review.
