# Live match engine specification

Status: implemented in `scripts/pitch.gd`, integrated by `scripts/match_view.gd`. The engine is a lightweight 2D tactical visualisation, not a full physics-based football simulator.

## Match setup

- The pitch uses a 105 × 68 metre coordinate space.
- Each side has eleven players. Team sheets provide formation slots, names, role instructions, tactical settings and a learning/familiarity value.
- If a match has no team sheets, the pitch uses balanced 4-3-3 defaults so the visual simulation can still run.

## Player movement and shape

- Players blend their formation slot with a ball-relative position.
- The attacking and defending shapes respond to width, defensive line, pressing and player instructions.
- Individual instructions include balanced, stay back, get forward, overlap, cut inside, roam and press hard.
- Players make occasional forward runs, offer passing angles, close down nearby opponents and avoid crowding teammates.
- Player learning/familiarity controls how closely movement follows the tactical instruction.
- Movement now preserves more momentum through directional changes, with acceleration and turning response adjusted to reduce abrupt heading snaps.

## Possession and passing

- A player in possession carries the ball and periodically selects a teammate using forward progress, distance, available space, tactical passing directness and forward runs.
- A pass travels toward a predicted receiving point. The receiver moves toward that point while the ball travels.
- Opponents close to the ball can intercept it; close pressure on the carrier can cause a turnover.
- Possession transfers only when the receiver is physically within the 1.8 metre ball-control radius. Reaching the predicted pass endpoint alone is not enough. If the ball arrives first, it waits at that point while the receiver closes the remaining distance.

## Shots and restarts

- The career/league simulation determines the match score and goal events. The replay uses those events as the authoritative result.
- When a shot event is replayed, the pitch visualises the attacking move and sends the ball toward the goal with varied travel speed and player-familiarity-based miss spread. The opposing goalkeeper anticipates the shot line and shifts across the goal mouth. A goal restarts from the centre.
- A missed shot that travels beyond the goal-line boundary now produces a corner for the attacking side. A miss that stays within the goal-line boundary produces a goal kick for the defending side.
- Corner and goal-kick restarts animate the ball to the restart spot, move the designated taker toward it, pause briefly, and then return control to that player. The match commentary also announces the restart.
- Goal kicks are assigned to the defending goalkeeper; corners are assigned to the nearest eligible outfield player.

## Current limitations

- The 2D match is a tactical visualisation layered over the existing result simulation. It does not independently calculate the final score.
- Goalkeepers are represented as players, but there is no detailed keeper animation, shot selection model, xG, foul/offside adjudication or full referee system.
- Corner/goal-kick decisions currently use the visual shot endpoint as a simplified last-touch proxy; they are not the result of a full ball-touch or goalkeeper-save model.
- Match movement, interception balance, visual restarts, performance and readability still require play-testing on the target laptop. Headless tests do not verify the feel or appearance of the match.

## Regression covered

- A pass must not give possession to a receiver who is still distant just because the ball reached the pass's predicted endpoint.
- Restart setup awards corners to the attacking team and goal kicks to the defending goalkeeper.
