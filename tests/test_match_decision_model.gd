extends RefCounted
const DecisionModel := preload("res://scripts/match/decision_model.gd")
var runner

func test_vision_and_decisions_improve_pass_choice_utility() -> void:
	var receiver := {"first_touch": 70}
	var average := {"passing": 70, "vision": 50, "decisions": 50, "teamwork": 50}
	var elite := {"passing": 70, "vision": 90, "decisions": 90, "teamwork": 50}
	var average_score := DecisionModel.pass_utility(average, receiver, 8.0, 18.0, 5.0, 0.8, 2)
	var elite_score := DecisionModel.pass_utility(elite, receiver, 8.0, 18.0, 5.0, 0.8, 2)
	runner.check(elite_score > average_score, "vision and decisions should improve a player's evaluation of a viable pass")

func test_unsafe_lane_reduces_pass_utility() -> void:
	var passer := {"passing": 75, "vision": 75, "decisions": 75, "teamwork": 70}
	var receiver := {"first_touch": 75}
	var clear_score := DecisionModel.pass_utility(passer, receiver, 6.0, 16.0, 7.0, 0.8, 2)
	var crowded_score := DecisionModel.pass_utility(passer, receiver, 6.0, 16.0, 0.5, 0.8, 2)
	runner.check(clear_score > crowded_score, "a pass through a crowded lane must be less attractive than the same pass through a clear lane")

func test_receiver_first_touch_matters_more_for_tight_lanes() -> void:
	var passer := {"passing": 70, "vision": 70, "decisions": 70, "teamwork": 70}
	var poor_receiver := {"first_touch": 35}
	var secure_receiver := {"first_touch": 90}
	var poor_tight := DecisionModel.pass_utility(passer, poor_receiver, 5.0, 14.0, 0.5, 0.7, 2)
	var secure_tight := DecisionModel.pass_utility(passer, secure_receiver, 5.0, 14.0, 0.5, 0.7, 2)
	var poor_open := DecisionModel.pass_utility(passer, poor_receiver, 5.0, 14.0, 8.0, 0.7, 2)
	var secure_open := DecisionModel.pass_utility(passer, secure_receiver, 5.0, 14.0, 8.0, 0.7, 2)
	runner.check(secure_tight > poor_tight, "first touch should influence difficult receptions")
	runner.check((secure_tight - poor_tight) > (secure_open - poor_open), "first touch should matter more when the passing lane is pressured")

func test_carrier_rejects_weak_pass_options() -> void:
	var average := {"decisions": 55, "vision": 55}
	runner.check(not DecisionModel.should_pass(average, 0.55, 2), "a player should retain possession when the best available pass is poor")

func test_elite_decision_making_accepts_more_marginal_passes() -> void:
	var average := {"decisions": 50, "vision": 50}
	var elite := {"decisions": 90, "vision": 90}
	runner.check(DecisionModel.pass_threshold(elite, 2) < DecisionModel.pass_threshold(average, 2), "better decisions and vision should lower the pass commitment threshold")
	runner.check(DecisionModel.should_pass(elite, 0.95, 2), "an elite decision-maker should recognise a reasonable passing option")
