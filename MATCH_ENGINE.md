# Match engine architecture

## Rebuild status

The new engine is being introduced alongside the existing event-led match presentation. Phases 1–3 establish a deterministic simulation core with player locomotion, close ball control, possession, passing and interceptions; it does not yet replace the current match shown to players.

## Simulation contract

- Construct with `MatchSim.new(setup, seed)`.
- Advance only through `step()`; every call advances exactly 0.1 simulation seconds.
- Queue external commands through `queue_command(command)`; accepted commands apply at the next simulation tick.
- Read state through `snapshot()`; callers receive deep copies and must not mutate simulation state.
- Read completion through `result()`.
- The simulation owns its seeded `RandomNumberGenerator`; no global random calls are permitted in new match-engine modules.
- Simulation modules are `RefCounted` and must not depend on scene nodes, rendering, wall-clock frame delta or UI state.

## Phase 1 — Foundation

Implemented in `scripts/match/`:

- `match_setup.gd`: converts existing team sheets into 22 normalized players on a 105 × 68 metre pitch.
- `player_profile.gd`: normalizes player ratings, with safe defaults where source data has not yet been mapped.
- `ball.gd`: isolated ball state and deterministic linear advancement.
- `match_state.gd`: mutable state plus immutable-by-copy snapshots.
- `match_sim.gd`: seeded simulation instance, fixed 100 ms ticks, phase command validation and result contract.

Phase 1 deliberately contains no autonomous football decisions yet. The existing match view remains unchanged while the engine is built and tested in layers.

## Phase 2 — Movement and ball control

Implemented in `scripts/match/movement.gd`:

- Pace-derived speed caps and acceleration-limited movement on a 105 × 68 metre pitch.
- Formation-relative support positioning that shifts with the ball's location.
- Goalkeeper home positioning with a limited lateral response to the ball.
- Ball-carrier dribbling with a stable close-control offset and movement-linked ball velocity.
- Free-ball linear movement with deterministic rolling friction and out-of-field detection.
- Movement runs only during first-half and second-half play; stoppages leave the simulation frozen.

This phase intentionally does not add passing, tackles, possession changes or shooting.

## Phase 3 — Possession and passing

Implemented in `scripts/match/possession.gd`:

- Pressure-aware passing decisions after sustained possession or close defensive pressure.
- Teammate selection using forward progress, distance, passer passing rating, defensive lane clearance and receiver arrival-time estimates.
- Ball flight represented as a timed trajectory with predicted receiver position.
- Opponents can intercept by occupying the flight lane; completed passes require the receiver to be within the control radius.
- Incomplete passes become loose balls and nearby players can recover them.
- Possession and pass flight are deterministic and run on the fixed simulation tick.

This phase does not yet implement tactical team shapes, shooting, tackling or set pieces.

## Next phases

1. **Possession:** passing lanes, receiver arrival times, interceptions, loose balls and turnovers.
3. **Team intelligence:** formations in and out of possession, support runs, pressing, marking, offside and tactical instructions.
4. **Finishing and defending:** shot selection, goalkeeper positioning/saves, rebounds, tackles, fouls and cards.
5. **Match laws and endurance:** throw-ins, corners, goal kicks, free kicks, penalties, fatigue, composure and substitutions.
6. **Calibration:** tactical sensitivity, attribute influence, match balance and performance profiling.
7. **Presentation and career integration:** snapshots to the match viewer, key moments, commentary, live tactical changes and replacing pre-generated score events.

## Legacy match presentation

The current `scripts/pitch.gd` and `scripts/match_view.gd` remain the legacy event-led presentation. They are not the authority for the new simulation and will be retired only after the new viewer is ready and verified.
