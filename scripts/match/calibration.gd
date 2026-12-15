extends RefCounted
## Central, deterministic calibration helpers. Wall-clock profiling stays outside match state.
const Endurance := preload("res://scripts/match/endurance.gd")

static func effective_attribute(player: Dictionary, attribute: String) -> float:
	return Endurance.effective_rating(player, attribute)

static func shot_decision_chance(shooter: Dictionary) -> float:
	return clampf(0.035 + effective_attribute(shooter, "shooting") * 0.0003, 0.035, 0.065)

static func tackle_chance(defender: Dictionary) -> float:
	return clampf(effective_attribute(defender, "defending") / 180.0, 0.04, 0.48)

static func profile_steps(simulation: Object, step_count: int) -> Dictionary:
	var count := maxi(0, step_count)
	var started := Time.get_ticks_usec()
	for _i in count:
		simulation.step()
	var elapsed_usec := maxi(0, Time.get_ticks_usec() - started)
	var elapsed_ms := float(elapsed_usec) / 1000.0
	var simulated_seconds := float(count) * 0.1
	return {
		"ticks": count,
		"simulated_seconds": simulated_seconds,
		"wall_time_ms": elapsed_ms,
		"average_ms_per_tick": elapsed_ms / float(count) if count > 0 else 0.0,
		"simulation_seconds_per_real_second": simulated_seconds / (elapsed_ms / 1000.0) if elapsed_usec > 0 else 0.0
	}
