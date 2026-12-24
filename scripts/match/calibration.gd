extends RefCounted
## Central deterministic calibration. Timing/profiling data never enters match state.
const Endurance := preload("res://scripts/match/endurance.gd")
## First-pass rate ratios from the 30-match Touchline benchmark vs 50-match StatsBomb EPL reference.
const PASS_RATE_RATIO := 1.0435702231
const SHOT_RATE_RATIO := 1.1586038961
const TACKLE_RATE_RATIO := 0.7669069463
static func effective_attribute(player: Dictionary, attribute: String) -> float:
	return Endurance.effective_rating(player, attribute)
## Shared locomotion speed model used by both movement and pass-arrival prediction.
## Keeping these calculations identical prevents selecting passes receivers cannot reach.
static func player_speed(player: Dictionary, carrying_ball: bool = false) -> float:
	var pace := clampf(float(player.get("pace", 50)), 1.0, 99.0)
	var stamina := clampf(float(player.get("stamina_current", player.get("stamina", 65))), 0.0, 100.0)
	var fatigue_factor := 0.65 + stamina * 0.0035
	var base_speed := lerpf(2.4, 5.0, pace / 99.0) if carrying_ball else lerpf(3.2, 7.0, pace / 99.0)
	return base_speed * fatigue_factor
static func pass_delay_seconds(tempo: int) -> float:
	match clampi(tempo, 1, 3):
		1: return 8.3 / PASS_RATE_RATIO
		3: return 6.5 / PASS_RATE_RATIO
		_: return 7.4 / PASS_RATE_RATIO
static func pass_range(passing_style: int) -> float:
	match clampi(passing_style, 1, 3):
		1: return 25.0
		3: return 39.0
		_: return 32.0
static func pass_score(forward_gain: float, distance: float, lane_clearance: float, arrival_time: float, passer: Dictionary, passing_style: int) -> float:
	var passing := effective_attribute(passer, "passing")
	var directness := float(clampi(passing_style, 1, 3) - 2)
	var score := passing * 0.025 + forward_gain * (0.055 + directness * 0.018)
	score -= distance * (0.018 - directness * 0.004)
	score += minf(lane_clearance, 8.0) * 0.075 - arrival_time * 0.15
	if forward_gain < -5.0:
		score -= 1.0 + maxf(0.0, directness) * 0.25
	return score
static func shot_decision_chance(shooter: Dictionary, distance_to_goal: float = 18.0, angle_quality: float = 0.7, pressure_distance: float = 8.0, support_options: int = 2) -> float:
	## Per 0.1-second simulation tick, not per second. Shot selection is
	## contextual: central close-range chances are preferred, while a crowded
	## shooting lane or a viable passing outlet makes shooting less attractive.
	var shooting := effective_attribute(shooter, "shooting") / 100.0
	var composure := effective_attribute(shooter, "composure") / 100.0
	var decisions := effective_attribute(shooter, "decisions") / 100.0
	var proximity := clampf((30.0 - distance_to_goal) / 25.0, 0.0, 1.0)
	var pressure := 1.0 - clampf(pressure_distance / 7.0, 0.0, 1.0)
	var outlet_penalty := clampf(float(support_options) / 4.0, 0.0, 1.0)
	var context_factor := 0.42 + proximity * 0.55 + clampf(angle_quality, 0.0, 1.0) * 0.32
	context_factor += pressure * (0.12 + (1.0 - decisions) * 0.08)
	context_factor -= outlet_penalty * (0.12 + decisions * 0.10)
	context_factor += (shooting + composure - 1.0) * 0.10
	return clampf((0.0011 + effective_attribute(shooter, "shooting") * 0.0000275) * context_factor, 0.0005, 0.0075) * SHOT_RATE_RATIO

static func shot_goal_chance(shooter: Dictionary, keeper: Dictionary, angle_quality: float, distance_quality: float, keeper_reach: float) -> float:
	## Calibrated against the 50-match StatsBomb EPL reference: 2.13 goals
	## from 23.79 shots per match (about 8.9% conversion). This is a
	## population-level baseline; player attributes and shot context still vary it.
	var composure_factor := clampf(0.85 + effective_attribute(shooter, "composure") * 0.003, 0.85, 1.15)
	var shot_quality := clampf(effective_attribute(shooter, "shooting") / 100.0 * angle_quality * distance_quality * composure_factor, 0.05, 0.88)
	var keeper_quality := clampf(effective_attribute(keeper, "keeping") / 100.0, 0.1, 0.95)
	return clampf(shot_quality * (1.0 - keeper_quality * 0.62 * keeper_reach) * 0.60, 0.004, 0.22)
static func tackle_chance(defender: Dictionary) -> float:
	## Finishing.advance checks this every 0.1 seconds while in contact.
	## Scale it as a per-tick hazard rather than a per-challenge probability.
	return clampf(effective_attribute(defender, "defending") / 14000.0, 0.001, 0.008) * TACKLE_RATE_RATIO
static func profile_steps(simulation: Object, step_count: int) -> Dictionary:
	var count := maxi(0, step_count)
	var started := Time.get_ticks_usec()
	for _i in count:
		simulation.step()
	var elapsed_usec := maxi(0, Time.get_ticks_usec() - started)
	var elapsed_ms := float(elapsed_usec) / 1000.0
	var simulated_seconds := float(count) * 0.1
	return {"ticks": count, "simulated_seconds": simulated_seconds, "wall_time_ms": elapsed_ms, "average_ms_per_tick": elapsed_ms / float(count) if count > 0 else 0.0, "simulation_seconds_per_real_second": simulated_seconds / (elapsed_ms / 1000.0) if elapsed_usec > 0 else 0.0}
