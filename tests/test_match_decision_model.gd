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

 
func test_pressing_instruction_and_work_rate_increase_press_preference() -> void:
	var average := {"defending": 55, "work_rate": 55, "decisions": 55, "positioning": 55, "teamwork": 55}
	var high_work_rate := {"defending": 55, "work_rate": 90, "decisions": 55, "positioning": 55, "teamwork": 55}
	var supported := DecisionModel.defensive_press_utility(average, 5.0, 3, 2)
	var unsupported := DecisionModel.defensive_press_utility(average, 5.0, 3, 0)
	var hard_worker := DecisionModel.defensive_press_utility(high_work_rate, 5.0, 3, 2)
	runner.check(supported > unsupported, "nearby teammates should make pressing more attractive by providing cover")
	runner.check(hard_worker > supported, "a player with higher work rate should be more willing to press")

func test_positioning_and_distance_favour_holding_shape() -> void:
	var poor_positioning := {"defending": 50, "work_rate": 50, "decisions": 50, "positioning": 40, "teamwork": 50}
	var strong_positioning := {"defending": 50, "work_rate": 50, "decisions": 80, "positioning": 90, "teamwork": 80}
	runner.check(not DecisionModel.should_press(poor_positioning, 16.0, 1, 0), "a distant defender without support should preserve the block")
	runner.check(DecisionModel.defensive_shape_utility(strong_positioning, 16.0, 1) > DecisionModel.defensive_shape_utility(poor_positioning, 16.0, 1), "positioning, decisions and teamwork should improve shape-preservation utility")

func test_supported_close_defender_can_commit_to_press() -> void:
	var defender := {"defending": 75, "work_rate": 80, "decisions": 75, "positioning": 60, "teamwork": 70}
	runner.check(DecisionModel.should_press(defender, 4.0, 3, 3), "a capable defender with nearby cover should engage a nearby ball carrier")

 
func test_marking_prioritises_central_dangerous_attackers() -> void:
	var defender := {"marking": 75, "positioning": 75, "decisions": 75}
	var central_forward := {"role": "Forward"}
	var wide_midfielder := {"role": "Midfielder"}
	var central_score := DecisionModel.marking_utility(defender, central_forward, 8.0, 12.0, 0.95)
	var wide_score := DecisionModel.marking_utility(defender, wide_midfielder, 8.0, 27.0, 0.15)
	runner.check(central_score > wide_score, "marking priority should favour a central attacker closer to goal")

func test_marking_distance_and_defender_attributes_matter() -> void:
	var capable := {"marking": 90, "positioning": 85, "decisions": 80}
	var inexperienced := {"marking": 35, "positioning": 40, "decisions": 45}
	var attacker := {"role": "Forward"}
	var capable_score := DecisionModel.marking_utility(capable, attacker, 7.0, 18.0, 0.7)
	var weak_score := DecisionModel.marking_utility(inexperienced, attacker, 7.0, 18.0, 0.7)
	var distant_score := DecisionModel.marking_utility(capable, attacker, 18.0, 18.0, 0.7)
	runner.check(capable_score > weak_score, "marking, positioning and decisions should improve marking quality")
	runner.check(capable_score > distant_score, "a defender should prefer an otherwise equal opponent who is closer")


func test_defensive_cover_prioritises_uncovered_threats() -> void:
	var defender := {"positioning": 80, "decisions": 80, "teamwork": 75}
	var uncovered := DecisionModel.defensive_cover_utility(defender, 12.0, 0.9, 0.0)
	var already_covered := DecisionModel.defensive_cover_utility(defender, 12.0, 0.9, 1.0)
	var low_threat := DecisionModel.defensive_cover_utility(defender, 12.0, 0.2, 0.0)
	runner.check(uncovered > already_covered, "defenders should prefer spaces not already covered by teammates")
	runner.check(uncovered > low_threat, "defenders should prioritise cover for more dangerous opponents")

func test_teamwork_and_positioning_improve_cover_decisions() -> void:
	var organised := {"positioning": 90, "decisions": 85, "teamwork": 90}
	var disorganised := {"positioning": 45, "decisions": 45, "teamwork": 40}
	var organised_score := DecisionModel.defensive_cover_utility(organised, 10.0, 0.8, 0.2)
	var disorganised_score := DecisionModel.defensive_cover_utility(disorganised, 10.0, 0.8, 0.2)
	runner.check(organised_score > disorganised_score, "positioning, decisions and teamwork should improve coordinated cover")


func test_counterpress_utility_rewards_close_high_work_rate_players() -> void:
	var average := {"work_rate": 55, "decisions": 55, "aggression": 55}
	var elite := {"work_rate": 90, "decisions": 85, "aggression": 80}
	var close_score := DecisionModel.counterpress_utility(elite, 4.0, 3)
	var distant_score := DecisionModel.counterpress_utility(elite, 22.0, 3)
	var average_score := DecisionModel.counterpress_utility(average, 4.0, 3)
	runner.check(close_score > distant_score, "nearby players should be more likely to counterpress immediately")
	runner.check(close_score > average_score, "work rate, decisions and aggression should improve counterpress decisions")

func test_fatigue_reduces_counterpress_urgency() -> void:
	var fresh := {"work_rate": 85, "decisions": 75, "aggression": 70, "stamina_current": 100}
	var tired := {"work_rate": 85, "decisions": 75, "aggression": 70, "stamina_current": 10}
	runner.check(DecisionModel.counterpress_utility(fresh, 8.0, 2) > DecisionModel.counterpress_utility(tired, 8.0, 2), "fatigue should reduce a player's willingness to counterpress")

func test_recovery_utility_rewards_positioning_and_teamwork() -> void:
	var organised := {"positioning": 90, "teamwork": 90, "work_rate": 80}
	var disorganised := {"positioning": 40, "teamwork": 40, "work_rate": 45}
	runner.check(DecisionModel.recovery_utility(organised, 20.0) > DecisionModel.recovery_utility(disorganised, 20.0), "positioning and teamwork should improve defensive recovery decisions")


func test_attacking_transition_prefers_forward_runners() -> void:
	var smart_runner := {"off_the_ball": 90, "decisions": 85, "pace": 88, "work_rate": 80, "teamwork": 85}
	var static_player := {"off_the_ball": 40, "decisions": 45, "pace": 45, "work_rate": 50, "teamwork": 45}
	var smart_score := DecisionModel.attacking_transition_utility(smart_runner, 12.0, 25.0, 0.7)
	var static_score := DecisionModel.attacking_transition_utility(static_player, 12.0, 25.0, 0.7)
	runner.check(smart_score > static_score, "off-ball movement, decisions and pace should improve transition-run selection")

func test_attacking_transition_prefers_players_with_forward_space() -> void:
	var runner_profile := {"off_the_ball": 70, "decisions": 70, "pace": 70, "work_rate": 70, "teamwork": 70}
	var open_lane := DecisionModel.attacking_transition_utility(runner_profile, 10.0, 28.0, 0.5)
	var blocked_lane := DecisionModel.attacking_transition_utility(runner_profile, 10.0, 2.0, 0.5)
	runner.check(open_lane > blocked_lane, "players with more forward space should be preferred for counterattacking runs")


func test_attacking_support_assigns_distinct_roles() -> void:
	var fullback := {"role": "Fullback", "off_the_ball": 80, "decisions": 75, "pace": 82, "stamina_current": 90}
	var midfielder := {"role": "Central Midfielder", "off_the_ball": 80, "decisions": 80, "pace": 70, "stamina_current": 90}
	var outlet := {"role": "Central Midfielder", "off_the_ball": 45, "decisions": 35, "pace": 55, "stamina_current": 90}
	runner.check(DecisionModel.attacking_support_role(fullback, 12.0, 34.0, 30.0, 0) == "overlap", "a fit wide defender should offer an overlapping run")
	runner.check(DecisionModel.attacking_support_role(midfielder, 34.0, 34.0, 30.0, 0) == "underlap", "a central midfielder should attack the inside channel")
	runner.check(DecisionModel.attacking_support_role(outlet, 34.0, 34.0, 30.0, 2) == "outlet", "a lower-priority support player should preserve a safe passing outlet")

func test_fatigued_support_player_holds_or_offers_outlet() -> void:
	var tired_winger := {"role": "Winger", "off_the_ball": 90, "decisions": 80, "pace": 90, "stamina_current": 20}
	var role := DecisionModel.attacking_support_role(tired_winger, 10.0, 34.0, 25.0, 0)
	runner.check(role != "overlap" and role != "underlap" and role != "runner", "a heavily fatigued player should avoid an ambitious forward support run")

func test_dribbling_utility_rewards_skill_and_forward_space() -> void:
	var skilled := {"dribbling": 90, "agility": 88, "balance": 85, "decisions": 82, "pace": 80}
	var limited := {"dribbling": 40, "agility": 45, "balance": 45, "decisions": 45, "pace": 50}
	var skilled_score := DecisionModel.dribble_utility(skilled, 8.0, 22.0, 2, 2)
	var limited_score := DecisionModel.dribble_utility(limited, 8.0, 22.0, 2, 2)
	runner.check(skilled_score > limited_score, "technical and athletic ability should improve the decision to carry the ball")
	var open_space := DecisionModel.dribble_utility(skilled, 8.0, 25.0, 2, 2)
	var blocked_space := DecisionModel.dribble_utility(skilled, 8.0, 2.0, 2, 2)
	runner.check(open_space > blocked_space, "open forward space should make carrying more attractive")

func test_dribbling_becomes_less_attractive_under_close_pressure() -> void:
	var carrier := {"dribbling": 85, "agility": 85, "balance": 80, "decisions": 80, "pace": 80}
	var space_to_carry := DecisionModel.dribble_utility(carrier, 10.0, 20.0, 2, 2)
	var defender_on_carrier := DecisionModel.dribble_utility(carrier, 1.5, 20.0, 2, 2)
	runner.check(space_to_carry > defender_on_carrier, "close defensive pressure should discourage a risky dribble")

func test_goalkeeper_steps_out_with_advanced_defensive_line() -> void:
	var keeper := {"positioning": 75, "decisions": 75, "pace": 65}
	var conservative := DecisionModel.goalkeeper_depth(keeper, 45.0, 1)
	var high_line := DecisionModel.goalkeeper_depth(keeper, 45.0, 3)
	runner.check(high_line > conservative, "a higher defensive line should encourage the goalkeeper to hold a more advanced starting position")
	var deep_ball := DecisionModel.goalkeeper_depth(keeper, 8.0, 1)
	runner.check(deep_ball < conservative, "the goalkeeper should protect the goal rather than sweep when the ball is close")

func test_goalkeeper_attributes_improve_lateral_tracking() -> void:
	var aware_keeper := {"positioning": 90, "decisions": 90}
	var weak_keeper := {"positioning": 40, "decisions": 40}
	var ball_y := 55.0
	var aware_target := DecisionModel.goalkeeper_lateral_tracking(aware_keeper, ball_y)
	var weak_target := DecisionModel.goalkeeper_lateral_tracking(weak_keeper, ball_y)
	runner.check(absf(aware_target - ball_y) < absf(weak_target - ball_y), "better positioning and decisions should improve lateral alignment with the ball")
	var touchline_target := DecisionModel.goalkeeper_lateral_tracking(aware_keeper, 66.0)
	runner.check(touchline_target >= 30.2 and touchline_target <= 37.8, "goalkeeper lateral tracking must remain anchored inside the goal frame even on touchline balls")

func test_settled_support_uses_width_and_player_role() -> void:
	var fullback := {"role": "Fullback", "off_the_ball": 82, "decisions": 75, "vision": 65, "stamina_current": 90}
	var central_midfielder := {"role": "Central Midfielder", "off_the_ball": 78, "decisions": 80, "vision": 82, "stamina_current": 90}
	runner.check(DecisionModel.settled_support_role(fullback, 12.0, 34.0, 30.0, 3, 0, 0.2) == "overlap", "a wide fullback should stretch the pitch with an overlap")
	runner.check(DecisionModel.settled_support_role(central_midfielder, 34.0, 34.0, 30.0, 2, 0, 0.2) == "underlap", "a central midfielder should attack an inside channel when space is available")

func test_settled_support_preserves_outlet_under_pressure_and_fatigue() -> void:
	var midfielder := {"role": "Central Midfielder", "off_the_ball": 85, "decisions": 80, "vision": 85, "stamina_current": 90}
	var pressured := DecisionModel.settled_support_role(midfielder, 34.0, 34.0, 22.0, 2, 1, 0.95)
	var tired := {"role": "Winger", "off_the_ball": 90, "decisions": 80, "vision": 75, "stamina_current": 15}
	var tired_role := DecisionModel.settled_support_role(tired, 10.0, 34.0, 22.0, 3, 0, 0.2)
	runner.check(pressured == "outlet", "under pressure, a capable midfielder should remain a passing outlet")
	runner.check(tired_role == "hold", "a heavily fatigued player should hold rather than repeatedly make ambitious runs")

func test_runner_threat_rewards_goalward_movement() -> void:
	var moving_runner := {"team": 1, "position": Vector2(60.0, 34.0), "velocity": Vector2(-5.0, 0.0), "pace": 85, "off_the_ball": 85}
	var static_attacker := {"team": 1, "position": Vector2(60.0, 34.0), "velocity": Vector2.ZERO, "pace": 85, "off_the_ball": 85}
	var running_threat := DecisionModel.runner_threat_utility(moving_runner, 20.0, 0.8)
	var static_threat := DecisionModel.runner_threat_utility(static_attacker, 20.0, 0.8)
	runner.check(running_threat > static_threat, "defenders should prioritise an attacker making a goalward run")

func test_runner_prediction_leads_moving_attacker() -> void:
	var attacker := {"position": Vector2(60.0, 30.0), "velocity": Vector2(-4.0, 2.0)}
	var predicted := DecisionModel.predict_runner_position(attacker, 0.5)
	runner.check(predicted.distance_to(Vector2(58.0, 31.0)) < 0.01, "marking should anticipate the attacker's movement rather than chase their previous location")

func test_receiver_pressure_reduces_pass_utility_at_arrival() -> void:
	var passer := {"passing": 80, "vision": 80, "decisions": 80, "teamwork": 75}
	var receiver := {"first_touch": 75}
	var safe_arrival := DecisionModel.pass_utility(passer, receiver, 8.0, 18.0, 6.0, 0.7, 2, 8.0)
	var pressured_arrival := DecisionModel.pass_utility(passer, receiver, 8.0, 18.0, 6.0, 0.7, 2, 1.0)
	runner.check(safe_arrival > pressured_arrival, "a pass should be less attractive when its receiver will be tightly marked on arrival")

func test_first_touch_reduces_arrival_pressure_penalty() -> void:
	var passer := {"passing": 75, "vision": 75, "decisions": 75, "teamwork": 75}
	var poor_touch := {"first_touch": 35}
	var secure_touch := {"first_touch": 90}
	var poor_score := DecisionModel.pass_utility(passer, poor_touch, 6.0, 16.0, 5.0, 0.8, 2, 1.0)
	var secure_score := DecisionModel.pass_utility(passer, secure_touch, 6.0, 16.0, 5.0, 0.8, 2, 1.0)
	runner.check(secure_score > poor_score, "players with better first touch should be more capable of receiving under pressure")

func test_build_up_rewards_switches_with_width_instruction() -> void:
	var narrow_switch := DecisionModel.build_up_utility(3.0, 25.0, 9.0, 8.0, 1, 2)
	var wide_switch := DecisionModel.build_up_utility(3.0, 25.0, 9.0, 8.0, 3, 2)
	runner.check(wide_switch > narrow_switch, "wide tactics should make switching play more attractive")

func test_build_up_recycles_when_carrier_is_pressed_and_receiver_is_safe() -> void:
	var safe_recycle := DecisionModel.build_up_utility(-8.0, 3.0, 1.0, 9.0, 2, 2)
	var risky_recycle := DecisionModel.build_up_utility(-8.0, 3.0, 1.0, 1.0, 2, 2)
	var unpressured_recycle := DecisionModel.build_up_utility(-8.0, 3.0, 9.0, 9.0, 2, 2)
	runner.check(safe_recycle > risky_recycle, "recycling should favour a receiver who is safe from pressure")
	runner.check(safe_recycle > unpressured_recycle, "recycling should be most attractive when the carrier is under pressure")

func test_build_up_vertical_risk_follows_team_instruction() -> void:
	var cautious := DecisionModel.build_up_utility(18.0, 2.0, 8.0, 8.0, 2, 1)
	var aggressive := DecisionModel.build_up_utility(18.0, 2.0, 8.0, 8.0, 2, 3)
	runner.check(aggressive > cautious, "higher risk tactics should favour forward progression")

func test_goalkeeper_sweeps_when_reaching_ball_before_attacker() -> void:
	var proactive_keeper := {"pace": 85, "decisions": 85, "positioning": 85, "stamina": 90, "stamina_current": 100}
	var should_claim := DecisionModel.goalkeeper_should_sweep(proactive_keeper, 7.0, 14.0, 16.0, 2)
	var should_hold := DecisionModel.goalkeeper_should_sweep(proactive_keeper, 12.0, 5.0, 16.0, 2)
	runner.check(should_claim, "a capable goalkeeper should sweep when clearly favoured to reach a dangerous loose ball first")
	runner.check(not should_hold, "a goalkeeper should hold position when the attacker is likely to reach the ball first")

func test_goalkeeper_does_not_sweep_for_distant_low_danger_ball() -> void:
	var proactive_keeper := {"pace": 90, "decisions": 90, "positioning": 90, "stamina": 90, "stamina_current": 100}
	var sweep := DecisionModel.goalkeeper_should_sweep(proactive_keeper, 24.0, 28.0, 45.0, 3)
	runner.check(not sweep, "even an athletic goalkeeper should not abandon the goal for a distant ball")

func test_pass_leads_fast_goalward_runners() -> void:
	var runner_profile := {"velocity": Vector2(5.0, 0.0), "off_the_ball": 85, "pace": 88, "decisions": 80}
	var static_profile := {"velocity": Vector2.ZERO, "off_the_ball": 85, "pace": 88, "decisions": 80}
	var runner_lead := DecisionModel.pass_lead_distance(runner_profile, 1.2, 1.0)
	var static_lead := DecisionModel.pass_lead_distance(static_profile, 1.2, 1.0)
	runner.check(runner_lead > static_lead, "passes should lead players already making a fast forward run")

func test_pass_lead_respects_attacking_direction_and_is_capped() -> void:
	var runner_profile := {"velocity": Vector2(8.0, 0.0), "off_the_ball": 95, "pace": 95, "decisions": 90}
	var wrong_way_lead := DecisionModel.pass_lead_distance(runner_profile, 1.0, -1.0)
	var capped_lead := DecisionModel.pass_lead_distance(runner_profile, 5.0, 1.0)
	runner.check(is_equal_approx(wrong_way_lead, 0.0), "the pass lead should not send a runner away from the attacking direction")
	runner.check(capped_lead <= 2.5, "the lead distance should remain controllable rather than overhit the pass")


func test_better_awareness_and_composure_recognise_pressure_earlier() -> void:
	var inexperienced := {"decisions": 30, "composure": 35}
	var composed := {"decisions": 90, "composure": 90}
	var inexperienced_distance := DecisionModel.pressure_escape_distance(inexperienced)
	var composed_distance := DecisionModel.pressure_escape_distance(composed)
	runner.check(composed_distance > inexperienced_distance, "players with better awareness and composure should recognise approaching pressure sooner")
	runner.check(inexperienced_distance >= 2.2 and composed_distance <= 2.9, "pressure escape should be reserved for imminent pressure")

func test_safe_short_recycle_can_outscore_a_long_forward_ball() -> void:
	var passer := {"passing": 75, "vision": 75, "decisions": 75, "teamwork": 75}
	var receiver := {"first_touch": 80}
	var safe_recycle := DecisionModel.pass_utility(passer, receiver, -3.0, 8.0, 7.0, 0.6, 2, 9.0)
	var long_forward := DecisionModel.pass_utility(passer, receiver, 17.0, 27.0, 7.0, 1.8, 2, 9.0)
	runner.check(safe_recycle > long_forward, "a nearby unmarked outlet should sometimes beat a speculative long forward pass")

func test_unsafe_short_recycle_does_not_get_safety_bonus() -> void:
	var passer := {"passing": 75, "vision": 75, "decisions": 75, "teamwork": 75}
	var receiver := {"first_touch": 80}
	var safe_recycle := DecisionModel.pass_utility(passer, receiver, -3.0, 8.0, 7.0, 0.6, 2, 9.0)
	var marked_recycle := DecisionModel.pass_utility(passer, receiver, -3.0, 8.0, 7.0, 0.6, 2, 1.0)
	runner.check(safe_recycle > marked_recycle, "recycling should be rewarded only when the receiver is actually available")
