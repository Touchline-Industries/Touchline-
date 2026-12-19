extends RefCounted
## Attribute- and context-weighted decision utility for on-ball choices.
const Endurance := preload("res://scripts/match/endurance.gd")

static func pass_utility(passer: Dictionary, receiver: Dictionary, forward_gain: float, distance: float, lane_clearance: float, arrival_time: float, passing_style: int) -> float:
	var passing := Endurance.effective_rating(passer, "passing") / 100.0
	var vision := Endurance.effective_rating(passer, "vision") / 100.0
	var decisions := Endurance.effective_rating(passer, "decisions") / 100.0
	var teamwork := Endurance.effective_rating(passer, "teamwork") / 100.0
	var first_touch := Endurance.effective_rating(receiver, "first_touch") / 100.0
	var directness := float(clampi(passing_style, 1, 3) - 2)
	var technical_quality := passing * 0.30 + vision * 0.30 + decisions * 0.25 + teamwork * 0.15
	var score := technical_quality * 2.0
	score += forward_gain * (0.055 + directness * 0.018)
	score -= distance * (0.018 - directness * 0.004)
	score += minf(lane_clearance, 8.0) * 0.075
	score -= arrival_time * 0.15
	# A receiver with poor first touch is less attractive when the pass is
	# difficult to control; open lanes soften that penalty.
	score -= (1.0 - first_touch) * clampf(1.5 - lane_clearance * 0.12, 0.0, 1.5)
	if forward_gain < -5.0:
		score -= 1.0 + maxf(0.0, directness) * 0.25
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

static func should_pass(passer: Dictionary, best_pass_score: float, passing_style: int) -> bool:
	return best_pass_score >= pass_threshold(passer, passing_style)
