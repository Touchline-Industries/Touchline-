extends RefCounted
## Attribute- and context-weighted decision utility for on-ball choices.
const Endurance := preload("res://scripts/match/endurance.gd")

static func pass_utility(passer: Dictionary, receiver: Dictionary, forward_gain: float, distance: float, lane_clearance: float, arrival_time: float, passing_style: int, receiver_pressure: float = 99.0) -> float:
	var passing := Endurance.effective_rating(passer, "passing") / 100.0
	var vision := Endurance.effective_rating(passer, "vision") / 100.0
	var decisions := Endurance.effective_rating(passer, "decisions") / 100.0
	var teamwork := Endurance.effective_rating(passer, "teamwork") / 100.0
	var first_touch := Endurance.effective_rating(receiver, "first_touch") / 100.0
	var directness := float(clampi(passing_style, 1, 3) - 2)
	var technical_quality := passing * 0.30 + vision * 0.30 + decisions * 0.25 + teamwork * 0.15
	var score := technical_quality * 2.0
	# Reward measured progression without making long forward balls the
	# default. Short, safe outlets should remain attractive even when they
	# recycle possession rather than immediately gaining territory.
	score += forward_gain * (0.035 + directness * 0.014)
	score -= distance * (0.025 - directness * 0.003)
	score += minf(lane_clearance, 8.0) * 0.075
	score -= arrival_time * 0.15
	# A clear flight path can still deliver the receiver into immediate pressure.
	var arrival_pressure := 1.0 - clampf(receiver_pressure / 6.0, 0.0, 1.0)
	var pressure_resistance := Endurance.effective_rating(receiver, "first_touch") / 100.0
	score -= arrival_pressure * (0.48 - pressure_resistance * 0.18)
	# A receiver with poor first touch is less attractive when the pass is
	# difficult to control; open lanes soften that penalty.
	score -= (1.0 - first_touch) * clampf(1.5 - lane_clearance * 0.12, 0.0, 1.5)
	if forward_gain < -5.0:
		# Recycling is not inherently a bad decision: penalise needless retreat,
		# but let a nearby, unmarked teammate offer a genuine reset option.
		score -= 0.08 + maxf(0.0, directness) * 0.04
	var receiver_safety := clampf((receiver_pressure - 3.0) / 5.0, 0.0, 1.0)
	var short_pass_value := clampf((14.0 - distance) / 9.0, 0.0, 1.0)
	var recycle_value := 1.0 - clampf(forward_gain / 6.0, 0.0, 1.0)
	score += receiver_safety * short_pass_value * recycle_value * 0.45
	# Decisions and vision affect how reliably a player identifies the best
	# option, without overriding the actual spatial risk of the pass.
	score += (decisions + vision - 1.0) * 0.35
	return score

## A player should not pass merely because a teammate is reachable. The option
## must beat a context-sensitive quality threshold; otherwise they retain the
## ball and continue looking for a better action on subsequent ticks.
static func pass_threshold(passer: Dictionary, passing_style: int) -> float:
	var decisions := Endurance.effective_rating(passer, "decisions") / 100.0
	var vision := Endurance.effective_rating(passer, "vision") / 100.0
	var directness := float(clampi(passing_style, 1, 3) - 2)
	return 1.05 - (decisions * 0.18 + vision * 0.12) - directness * 0.08

static func should_pass(passer: Dictionary, best_pass_score: float, passing_style: int, carrier_pressure: float = 99.0) -> bool:
	# Under immediate pressure, a merely safe outlet can be preferable to
	# retaining the ball until the defender wins it. Skilled decision-makers
	# still set the baseline threshold; pressure only creates a modest urgency
	# discount, capped so it cannot justify an obviously poor pass.
	var urgency := 1.0 - clampf(carrier_pressure / 3.0, 0.0, 1.0)
	return best_pass_score >= pass_threshold(passer, passing_style) - urgency * 0.18


## Lead a runner into space only when their movement and awareness support it.
## The lead is deliberately capped so the receiver still has a controllable pass.
static func pass_lead_distance(receiver: Dictionary, travel_time: float, attacking_direction: float) -> float:
	var velocity: Vector2 = receiver.get("velocity", Vector2.ZERO)
	var goalward_speed := maxf(0.0, velocity.x * attacking_direction)
	var off_ball := Endurance.effective_rating(receiver, "off_the_ball") / 100.0
	var pace := Endurance.effective_rating(receiver, "pace") / 100.0
	var decisions := Endurance.effective_rating(receiver, "decisions") / 100.0
	var run_quality := off_ball * 0.45 + pace * 0.25 + decisions * 0.30
	return clampf(goalward_speed * maxf(0.0, travel_time) * (0.18 + run_quality * 0.22), 0.0, 2.5)


## Team-level build-up choice: switch an overloaded flank, recycle safely
## when pressed, or favour vertical progression when the tactic permits it.
static func build_up_utility(forward_gain: float, lateral_gain: float, carrier_pressure: float, receiver_pressure: float, width_level: int, risk_level: int) -> float:
	var pressure := 1.0 - clampf(carrier_pressure / 7.0, 0.0, 1.0)
	var receiver_safety := clampf(receiver_pressure / 7.0, 0.0, 1.0)
	var switch_play := clampf(absf(lateral_gain) / 30.0, 0.0, 1.0) * float(clampi(width_level, 1, 3) - 1) * 0.10
	var recycle := 0.0
	if forward_gain < -1.0:
		recycle = pressure * receiver_safety * clampf(absf(forward_gain) / 14.0, 0.0, 1.0) * 0.28
	var vertical := clampf(forward_gain / 22.0, 0.0, 1.0) * float(clampi(risk_level, 1, 3) - 1) * 0.07
	return switch_play + recycle + vertical


## Defensive choices: pressure versus preserving the block.
## Support is the number of nearby teammates able to cover the pressing player's space.
static func defensive_press_utility(defender: Dictionary, distance_to_ball: float, press_level: int, nearby_support: int) -> float:
	var defending := Endurance.effective_rating(defender, "defending") / 100.0
	var work_rate := Endurance.effective_rating(defender, "work_rate") / 100.0
	var decisions := Endurance.effective_rating(defender, "decisions") / 100.0
	var support := clampf(float(nearby_support) / 3.0, 0.0, 1.0)
	return 0.40 + defending * 0.30 + work_rate * 0.25 + decisions * 0.05 + float(clampi(press_level, 1, 3) - 1) * 0.08 + support * 0.12 - maxf(0.0, distance_to_ball) * 0.025

static func defensive_shape_utility(defender: Dictionary, distance_to_ball: float, press_level: int) -> float:
	var positioning := Endurance.effective_rating(defender, "positioning") / 100.0
	var decisions := Endurance.effective_rating(defender, "decisions") / 100.0
	var teamwork := Endurance.effective_rating(defender, "teamwork") / 100.0
	return 0.25 + positioning * 0.30 + decisions * 0.15 + teamwork * 0.15 + float(3 - clampi(press_level, 1, 3)) * 0.06 + clampf(distance_to_ball / 20.0, 0.0, 1.0) * 0.10

static func should_press(defender: Dictionary, distance_to_ball: float, press_level: int, nearby_support: int) -> bool:
	return defensive_press_utility(defender, distance_to_ball, press_level, nearby_support) >= defensive_shape_utility(defender, distance_to_ball, press_level)

## Skilled carriers recognise approaching pressure and release before contact.
## Better awareness/composure buys an earlier read; this is not a fixed event-rate
## target and poor options can still be rejected by should_pass().
static func pressure_escape_distance(carrier: Dictionary) -> float:
	var decisions := Endurance.effective_rating(carrier, "decisions") / 100.0
	var composure := Endurance.effective_rating(carrier, "composure") / 100.0
	var anticipation := decisions * 0.65 + composure * 0.35
	# Treat this as imminent pressure, not merely a defender approaching.
	# Better readers still recognise it slightly earlier, but keep the release
	# window tight enough that ordinary build-up is not constantly interrupted.
	return clampf(2.2 + anticipation * 0.7, 2.2, 2.9)

 
## Marking priority balances opponent threat, proximity and defender suitability.
static func marking_utility(defender: Dictionary, opponent: Dictionary, distance: float, opponent_goal_distance: float, centrality: float) -> float:
	var marking := Endurance.effective_rating(defender, "marking") / 100.0
	var positioning := Endurance.effective_rating(defender, "positioning") / 100.0
	var decisions := Endurance.effective_rating(defender, "decisions") / 100.0
	var threat := clampf((35.0 - opponent_goal_distance) / 30.0, 0.0, 1.0)
	var central_threat := clampf(centrality, 0.0, 1.0)
	var role := str(opponent.get("role", "")).to_lower()
	var attacking_role_bonus := 0.12 if ("forward" in role or "wing" in role or "attack" in role) else 0.0
	return marking * 0.25 + positioning * 0.25 + decisions * 0.15 + threat * 0.20 + central_threat * 0.15 + attacking_role_bonus - maxf(0.0, distance) * 0.025


## A defender should cover space that is dangerous but not already protected.
static func defensive_cover_utility(defender: Dictionary, distance_to_goal_lane: float, opponent_threat: float, teammate_coverage: float) -> float:
	var positioning := Endurance.effective_rating(defender, "positioning") / 100.0
	var decisions := Endurance.effective_rating(defender, "decisions") / 100.0
	var teamwork := Endurance.effective_rating(defender, "teamwork") / 100.0
	var uncovered := 1.0 - clampf(teammate_coverage, 0.0, 1.0)
	return positioning * 0.30 + decisions * 0.25 + teamwork * 0.20 + clampf(opponent_threat, 0.0, 1.0) * 0.25 + uncovered * 0.20 - maxf(0.0, distance_to_goal_lane) * 0.025 - clampf(teammate_coverage, 0.0, 1.0) * 0.15


## Immediate reaction after losing possession. Effective ratings include fatigue.
static func counterpress_utility(player: Dictionary, distance_to_ball: float, press_level: int) -> float:
	var work_rate := Endurance.effective_rating(player, "work_rate") / 100.0
	var decisions := Endurance.effective_rating(player, "decisions") / 100.0
	var aggression := Endurance.effective_rating(player, "aggression") / 100.0
	var urgency := 1.0 - clampf(distance_to_ball / 24.0, 0.0, 1.0)
	return work_rate * 0.35 + decisions * 0.20 + aggression * 0.15 + urgency * 0.30 + float(clampi(press_level, 1, 3) - 1) * 0.08

static func recovery_utility(player: Dictionary, distance_to_own_goal: float) -> float:
	var positioning := Endurance.effective_rating(player, "positioning") / 100.0
	var teamwork := Endurance.effective_rating(player, "teamwork") / 100.0
	var work_rate := Endurance.effective_rating(player, "work_rate") / 100.0
	return positioning * 0.40 + teamwork * 0.30 + work_rate * 0.20 + clampf(distance_to_own_goal / 50.0, 0.0, 1.0) * 0.10


## Forward support during a turnover: reward off-ball movement, pace and awareness.
static func attacking_transition_utility(player: Dictionary, distance_to_ball: float, forward_space: float, teamwork: float) -> float:
	var off_ball := Endurance.effective_rating(player, "off_the_ball") / 100.0
	var decisions := Endurance.effective_rating(player, "decisions") / 100.0
	var pace := Endurance.effective_rating(player, "pace") / 100.0
	var work_rate := Endurance.effective_rating(player, "work_rate") / 100.0
	var support_quality := Endurance.effective_rating(player, "teamwork") / 100.0
	return off_ball * 0.30 + decisions * 0.20 + pace * 0.20 + work_rate * 0.10 + support_quality * 0.20 + clampf(forward_space / 30.0, 0.0, 1.0) * 0.20 + clampf(teamwork, 0.0, 1.0) * 0.10 - maxf(0.0, distance_to_ball) * 0.012


## Select a distinct support job during a fast attack. A team needs a runner,
## a width option and a safety outlet rather than three identical forward runs.
static func attacking_support_role(player: Dictionary, home_y: float, center_y: float, forward_space: float, rank: int) -> String:
	var role := str(player.get("role", "")).to_lower()
	var off_ball := Endurance.effective_rating(player, "off_the_ball") / 100.0
	var decisions := Endurance.effective_rating(player, "decisions") / 100.0
	var pace := Endurance.effective_rating(player, "pace") / 100.0
	var stamina := float(player.get("stamina_current", 100.0)) / 100.0
	var wide_role := ("wing" in role or "wide" in role or "back" in role or "full" in role)
	var central_role := ("mid" in role or "center" in role or "central" in role)
	var wide_lane := absf(home_y - center_y) >= 10.0
	# The highest-ranked runner attacks space. A wide player is more likely to
	# overlap; a central player is more likely to underlap. Fatigue and poor
	# decisions temper the ambition and preserve a reliable outlet.
	if rank == 0 and stamina > 0.35 and forward_space > 8.0 and off_ball + pace + decisions > 1.75:
		if wide_role and wide_lane:
			return "overlap"
		if central_role:
			return "underlap"
		return "runner"
	if rank == 1 and wide_role and wide_lane and stamina > 0.25:
		return "overlap"
	if rank == 1 and central_role and off_ball > 0.55 and stamina > 0.4:
		return "underlap"
	if rank >= 2 or stamina <= 0.35 or decisions < 0.4:
		return "outlet"
	return "hold"


## Carrying is a choice, not the default whenever a pass is unavailable.
## Space, close pressure, technical ability and tactical risk all contribute.
static func dribble_utility(player: Dictionary, nearest_opponent_distance: float, forward_space: float, support_options: int, risk_level: int) -> float:
	var dribbling := Endurance.effective_rating(player, "dribbling") / 100.0
	var agility := Endurance.effective_rating(player, "agility") / 100.0
	var balance := Endurance.effective_rating(player, "balance") / 100.0
	var decisions := Endurance.effective_rating(player, "decisions") / 100.0
	var pace := Endurance.effective_rating(player, "pace") / 100.0
	var pressure := 1.0 - clampf(nearest_opponent_distance / 12.0, 0.0, 1.0)
	var space := clampf(forward_space / 24.0, 0.0, 1.0)
	var support := clampf(float(support_options) / 3.0, 0.0, 1.0)
	return dribbling * 0.28 + agility * 0.18 + balance * 0.12 + decisions * 0.16 + pace * 0.10 + space * 0.22 - pressure * 0.30 + support * 0.08 + float(clampi(risk_level, 1, 3) - 2) * 0.06

static func should_dribble(player: Dictionary, nearest_opponent_distance: float, forward_space: float, support_options: int, risk_level: int) -> bool:
	return dribble_utility(player, nearest_opponent_distance, forward_space, support_options, risk_level) >= 0.48


## Goalkeeper starting depth adapts to the ball and the defensive line.
static func goalkeeper_depth(keeper: Dictionary, ball_distance_from_goal: float, line_level: int) -> float:
	var positioning := Endurance.effective_rating(keeper, "positioning") / 100.0
	var decisions := Endurance.effective_rating(keeper, "decisions") / 100.0
	var pace := Endurance.effective_rating(keeper, "pace") / 100.0
	var line_push := float(clampi(line_level, 1, 3) - 1) * 0.9
	var distance_factor := clampf(ball_distance_from_goal / 70.0, 0.0, 1.0)
	var judgement := positioning * 0.45 + decisions * 0.35 + pace * 0.20
	return clampf(1.5 + distance_factor * (2.0 + judgement * 4.0) + line_push, 1.5, 8.0)

static func goalkeeper_lateral_tracking(keeper: Dictionary, ball_y: float) -> float:
	var positioning := Endurance.effective_rating(keeper, "positioning") / 100.0
	var decisions := Endurance.effective_rating(keeper, "decisions") / 100.0
	var tracking := clampf(0.45 + positioning * 0.30 + decisions * 0.25, 0.45, 1.0)
	# Keep the goalkeeper anchored inside the goal frame (posts at 30.34m and 37.66m)
	# while shading toward the ball's angle. Lerp from center toward the clamped
	# goal-frame anchor so positioning/decisions still differentiate lateral coverage.
	var ideal_y := clampf(lerpf(34.0, ball_y, 0.25), 30.2, 37.8)
	return lerpf(34.0, ideal_y, tracking)


## A goalkeeper sweeps only when the ball is reachable before the attacker.
## The decision weighs the keeper's pace and judgement against the race and
## how close the danger is to the goal; it does not blindly chase every ball.
static func goalkeeper_should_sweep(keeper: Dictionary, keeper_distance: float, attacker_distance: float, ball_distance_from_goal: float, line_level: int) -> bool:
	var pace := Endurance.effective_rating(keeper, "pace") / 100.0
	var decisions := Endurance.effective_rating(keeper, "decisions") / 100.0
	var positioning := Endurance.effective_rating(keeper, "positioning") / 100.0
	var race_advantage := clampf((attacker_distance - keeper_distance + 2.0) / 10.0, 0.0, 1.0)
	var danger := 1.0 - clampf(ball_distance_from_goal / 28.0, 0.0, 1.0)
	var line_support := float(clampi(line_level, 1, 3) - 1) / 2.0
	var utility := race_advantage * 0.55 + danger * 0.15 + pace * 0.12 + decisions * 0.10 + positioning * 0.05 + line_support * 0.03
	return utility >= 0.56 and keeper_distance <= 20.0 and attacker_distance <= 18.0


## Settled-possession movement balances penetration, width and defensive security.
static func settled_support_role(player: Dictionary, home_y: float, center_y: float, forward_space: float, width_level: int, rank: int, pressure: float) -> String:
	var role := str(player.get("role", "")).to_lower()
	var off_ball := Endurance.effective_rating(player, "off_the_ball") / 100.0
	var decisions := Endurance.effective_rating(player, "decisions") / 100.0
	var vision := Endurance.effective_rating(player, "vision") / 100.0
	var stamina := clampf(float(player.get("stamina_current", 100.0)) / 100.0, 0.0, 1.0)
	var wide_role := "wing" in role or "wide" in role or "back" in role or "full" in role
	var central_role := "mid" in role or "center" in role or "central" in role
	var wide_lane := absf(home_y - center_y) >= 9.0
	var urgency := clampf(pressure, 0.0, 1.0)
	if rank >= 2:
		return "outlet"
	if stamina < 0.30 or decisions < 0.35:
		return "hold"
	if rank == 0 and forward_space > 9.0 and off_ball > 0.58 and stamina > 0.45:
		if wide_role and wide_lane and width_level >= 2:
			return "overlap"
		if central_role and urgency < 0.8:
			return "underlap"
		if off_ball > 0.78 and urgency < 0.55:
			return "runner"
	if rank == 1 and wide_role and wide_lane and width_level >= 2 and stamina > 0.4:
		return "overlap"
	if rank == 1 and central_role and vision > 0.62 and decisions > 0.58:
		return "outlet"
	return "hold"


## Track forward runs instead of marking only the attacker's current location.
static func runner_threat_utility(opponent: Dictionary, distance_to_goal: float, centrality: float) -> float:
	var velocity: Vector2 = opponent.get("velocity", Vector2.ZERO)
	var team := int(opponent.get("team", 0))
	var goalward_speed := maxf(0.0, -velocity.x if team == 1 else velocity.x)
	var pace := Endurance.effective_rating(opponent, "pace") / 100.0
	var off_ball := Endurance.effective_rating(opponent, "off_the_ball") / 100.0
	var depth_threat := clampf((38.0 - distance_to_goal) / 34.0, 0.0, 1.0)
	return depth_threat * 0.45 + clampf(centrality, 0.0, 1.0) * 0.20 + clampf(goalward_speed / 6.5, 0.0, 1.0) * 0.20 + pace * 0.08 + off_ball * 0.07

static func predict_runner_position(opponent: Dictionary, lead_seconds: float = 0.65) -> Vector2:
	var position: Vector2 = opponent.get("position", Vector2.ZERO)
	var velocity: Vector2 = opponent.get("velocity", Vector2.ZERO)
	return position + velocity * clampf(lead_seconds, 0.0, 1.2)
