# Match engine architecture

## Rebuild status

The new engine is being introduced alongside the existing event-led match presentation. Phases 1–4 now establish a deterministic simulation core with locomotion, possession, passing, interceptions, team shapes, support runs, pressing, marking and offside-position detection. It does not yet replace the current match shown to players.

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

## Phase 2 — Movement and ball control

Implemented in `scripts/match/movement.gd`:
- Pace-derived speed caps and acceleration-limited movement on a 105 × 68 metre pitch.
- Formation-relative support positioning and goalkeeper home positioning.
- Ball-carrier dribbling, movement-linked ball velocity, free-ball friction and field-boundary detection.
- Movement runs only during first-half and second-half play; stoppages leave the simulation frozen.

## Phase 3 — Possession and passing

Implemented in `scripts/match/possession.gd`:
- Pressure-aware passing decisions and teammate selection using forward progress, distance, passing rating, defensive lane clearance and receiver arrival time.
- Timed ball trajectories, interceptions, control-radius reception and loose-ball recovery.
- Deterministic possession and pass flight on the fixed simulation tick.

## Phase 4 — Tactical team intelligence

Implemented in `scripts/match/team_brain.gd`:
- Formation-aware in-possession and out-of-possession shapes, with tactical width and defensive-line instructions affecting target positions.
- Three nearest teammates become support runners when their team has possession, creating forward and lateral passing options.
- The nearest two to four outfield defenders press according to the team's press instruction rather than sending the whole team toward the ball.
- Remaining defenders receive goal-side marking targets against nearby opponents, with one-to-one assignments where possible.
- Offside-position detection compares attackers with the ball and second-last outfield defender in both attack directions. The detected team, player indices and lines are included in snapshots.
- Movement follows the team-brain targets while retaining pace-based speed limits and acceleration.

Offside is currently detected and exposed as state; the whistle/restart is added with the match-laws phase. Tactical calculations are deterministic and do not use random numbers.

## Remaining phases

5. **Finishing and defending:** shot selection, goalkeeper positioning/saves, rebounds, tackles, fouls and cards.
6. **Match laws and endurance:** throw-ins, corners, goal kicks, free kicks, penalties, fatigue, composure and substitutions.
7. **Calibration:** tactical sensitivity, attribute influence, match balance and performance profiling.
8. **Presentation and career integration:** snapshots to the match viewer, key moments, commentary, live tactical changes and replacing pre-generated score events.

## Legacy match presentation

The current `scripts/pitch.gd` and `scripts/match_view.gd` remain the legacy event-led presentation. They are not the authority for the new simulation and will be retired only after the new viewer is ready and verified.
