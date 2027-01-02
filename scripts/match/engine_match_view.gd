extends VBoxContainer
## Live match presentation driven exclusively by MatchSim snapshots.
signal finished
signal sound(name: String)
const MatchSim := preload("res://scripts/match/match_sim.gd")
const MatchPitch := preload("res://scripts/match/match_pitch_view.gd")
const Exhibition := preload("res://scripts/exhibition.gd")
const MATCH_TICKS := 54000
const HALF_TICKS := 27000
const BASE_SIMULATION_TICKS_PER_REAL_SECOND := 180.0
var live: Dictionary = {}
var simulation
var pitch := MatchPitch.new()
var minute := 0
var speed_multiplier := 1.0
var _play_ticks := 0
var _accumulator := 0.0
var _half_time_wait := -1.0
var _completed := false
var _last_event := ""
var _last_sequence := 0
var _possession_ticks := [0, 0]
var _shots := [0, 0]
var _shots_on_target := [0, 0]
var _passes_attempted := [0, 0]
var _passes_completed := [0, 0]
var _tackles := [0, 0]
var _corners := [0, 0]
var _user_team := 0
var _tempo := 1
var _passing := 1
var _press := 1
var _width := 1
var _line := 1
var score := Label.new()
var clock := ProgressBar.new()
var feed := RichTextLabel.new()
var stats := Label.new()
var tactics_label := Label.new()
var off_option := OptionButton.new()
var on_option := OptionButton.new()
var sub_button := Button.new()
var _displayed_sub_count := 0
var _displayed_card_count := 0

func _font(path: String) -> Font:
	return load(path) as Font if ResourceLoader.exists(path) else ThemeDB.fallback_font

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_user_team = clampi(int(live.get("user_team", 0)), 0, 1)
	var sheets: Array = live.get("teams", [])
	var seed_value := int(live.get("seed", 1))
	simulation = MatchSim.new({"teams": sheets}, seed_value)
	if simulation.queue_command({"type": "set_phase", "phase": "first_half"}):
		pitch.set_snapshot(simulation.step())
		_play_ticks = 1
	var own_sheet: Dictionary = sheets[_user_team] if _user_team < sheets.size() and sheets[_user_team] is Dictionary else {}
	var tactic: Dictionary = own_sheet.get("tactic", {})
	_tempo = clampi(int(tactic.get("tempo", 1)), 1, 3)
	_passing = clampi(int(tactic.get("passing", 1)), 1, 3)
	_press = clampi(int(tactic.get("press", 1)), 1, 3)
	_width = clampi(int(tactic.get("width", 1)), 1, 3)
	_line = clampi(int(tactic.get("line", 1)), 1, 3)
	_build_ui()
	_refresh_substitution_options()
	_show()
	sound.emit("whistle")

func _build_ui() -> void:
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_theme_font_override("font", _font("res://assets/BarlowCondensed-Bold.ttf"))
	score.add_theme_font_size_override("font_size", 36)
	clock.max_value = 90
	clock.show_percentage = false
	clock.custom_minimum_size.y = 6
	feed.bbcode_enabled = true
	feed.scroll_following = true
	feed.custom_minimum_size = Vector2(245, 300)
	feed.add_theme_font_size_override("normal_font_size", 14)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tactics_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(pitch)
	middle.add_child(feed)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	var speed := Button.new()
	speed.text = "Speed x1"
	speed.pressed.connect(func():
		speed_multiplier = 4.0 if speed_multiplier < 2.0 else 1.0
		speed.text = "Speed x4" if speed_multiplier > 1.0 else "Speed x1")
	var tempo_button := Button.new()
	tempo_button.text = "Tempo: " + ["", "Slow", "Normal", "Fast"][_tempo]
	tempo_button.pressed.connect(func():
		_tempo = _tempo % 3 + 1
		_apply_tactics()
		tempo_button.text = "Tempo: " + ["", "Slow", "Normal", "Fast"][_tempo])
	var passing_button := Button.new()
	passing_button.text = "Passing: " + ["", "Short", "Mixed", "Direct"][_passing]
	passing_button.pressed.connect(func():
		_passing = _passing % 3 + 1
		_apply_tactics()
		passing_button.text = "Passing: " + ["", "Short", "Mixed", "Direct"][_passing])
	var press_button := Button.new()
	press_button.text = "Press: " + ["", "Low", "Medium", "High"][_press]
	press_button.pressed.connect(func():
		_press = _press % 3 + 1
		_apply_tactics()
		press_button.text = "Press: " + ["", "Low", "Medium", "High"][_press])
	var substitution_row := HBoxContainer.new()
	var off_label := Label.new()
	off_label.text = "Off:"
	var on_label := Label.new()
	on_label.text = "On:"
	off_option.custom_minimum_size.x = 190
	on_option.custom_minimum_size.x = 190
	sub_button.text = "Substitute"
	sub_button.pressed.connect(_make_substitution)
	substitution_row.alignment = BoxContainer.ALIGNMENT_CENTER
	substitution_row.add_child(off_label)
	substitution_row.add_child(off_option)
	substitution_row.add_child(on_label)
	substitution_row.add_child(on_option)
	substitution_row.add_child(sub_button)
	var skip := Button.new()
	skip.text = "Skip to full time"
	skip.pressed.connect(_fast_forward)
	var done := Button.new()
	done.text = "Continue"
	done.pressed.connect(func():
		if not _completed:
			_fast_forward()
		finished.emit())
	for button in [speed, tempo_button, passing_button, press_button, skip, done]:
		controls.add_child(button)
	for node in [score, clock, middle, stats, tactics_label, substitution_row, controls]:
		add_child(node)

func _apply_tactics() -> void:
	var tactics := {"tempo": _tempo, "passing": _passing, "press": _press, "width": _width, "line": _line}
	simulation.queue_command({"type": "set_tactics", "team": _user_team, "tactics": tactics})
	tactics_label.text = "Your instructions updated"

func _tick_once(fast := false) -> void:
	if _completed:
		return
	var current_phase := str(simulation.snapshot().get("phase", "kickoff"))
	if current_phase == "half_time":
		var halftime_snapshot: Dictionary = simulation.step()
		_half_time_wait = -1.0
		if not fast:
			pitch.set_snapshot(halftime_snapshot)
			feed.append_text("[color=#fff0a6]The teams return for the second half.[/color]\n")
		return
	if _play_ticks == HALF_TICKS and current_phase == "first_half":
		simulation.queue_command({"type": "set_phase", "phase": "half_time"})
		var halftime_snapshot: Dictionary = simulation.step()
		_half_time_wait = 2.0 if not fast else 0.0
		if not fast:
			feed.append_text("[color=#fff0a6]Half time — the teams head to the dressing rooms.[/color]\n")
			pitch.set_snapshot(halftime_snapshot)
		return
	if _play_ticks >= MATCH_TICKS:
		simulation.queue_command({"type": "set_phase", "phase": "full_time"})
		simulation.step()
		_completed = true
		if not fast:
			feed.append_text("[color=#fff0a6]Full time.[/color]\n")
			sound.emit("whistle")
			_show()
		return
	var before: Dictionary = simulation.snapshot()
	var previous_team := int(before.get("possession_team", -1))
	var previous_ball: Dictionary = before.get("ball", {})
	var was_pass := previous_ball.has("pass")
	var snapshot: Dictionary = simulation.step()
	_play_ticks += 1
	var team := int(snapshot.get("possession_team", -1))
	if team in [0, 1]:
		_possession_ticks[team] += 1
	var current_ball: Dictionary = snapshot.get("ball", {})
	var is_pass := current_ball.has("pass")
	if not was_pass and is_pass:
		var pass_team := int(current_ball.get("pass", {}).get("team", previous_team))
		if pass_team in [0, 1]:
			_passes_attempted[pass_team] += 1
	if was_pass and not is_pass:
		var prev_pass_team := int(previous_ball.get("pass", {}).get("team", -1))
		if prev_pass_team in [0, 1] and team == prev_pass_team:
			_passes_completed[prev_pass_team] += 1
	var tick_events: Array = snapshot.get("events_this_tick", [])
	for ev in tick_events:
		var seq := int(ev.get("sequence", 0))
		if seq <= _last_sequence:
			continue
		_last_sequence = seq
		var ev_type := str(ev.get("type", ""))
		if ev_type.is_empty():
			continue
		var shot_team := previous_team if previous_team in [0, 1] else int(before.get("restart_team", -1))
		if ev_type in ["goal", "save", "miss"] and shot_team in [0, 1]:
			if ev_type == "goal":
				var scorers: Array = snapshot.get("goal_scorers", [])
				if not scorers.is_empty():
					shot_team = int(scorers[scorers.size() - 1].get("team", shot_team))
			_shots[shot_team] += 1
			if ev_type in ["goal", "save"]:
				_shots_on_target[shot_team] += 1
		elif ev_type == "tackle":
			var defender_team := (1 - previous_team) if previous_team in [0, 1] else -1
			if defender_team in [0, 1]:
				_tackles[defender_team] += 1
		elif ev_type == "corner":
			var corner_team := int(snapshot.get("restart_team", -1))
			if corner_team in [0, 1]:
				_corners[corner_team] += 1
		_comment_event(ev_type, snapshot, previous_team, not fast)
	_last_event = str(snapshot.get("last_event", ""))
	if not fast:
		pitch.set_snapshot(snapshot)
		_show()

func match_stats() -> Dictionary:
	var base := Exhibition.empty_stats(live)
	base["possession_ticks"] = _possession_ticks.duplicate()
	base["shots"] = _shots.duplicate()
	base["shots_on_target"] = _shots_on_target.duplicate()
	base["passes_attempted"] = _passes_attempted.duplicate()
	base["passes_completed"] = _passes_completed.duplicate()
	base["tackles"] = _tackles.duplicate()
	base["corners"] = _corners.duplicate()
	return Exhibition.finalize_stats(base, simulation.snapshot(), simulation.result())

func _comment_event(event: String, snapshot: Dictionary, previous_team: int, play_sound := true) -> void:
	var team := previous_team if previous_team in [0, 1] else int(snapshot.get("restart_team", 0))
	if event == "goal":
		var goal_list: Array = snapshot.get("goal_scorers", [])
		if not goal_list.is_empty():
			team = int(goal_list[goal_list.size() - 1].get("team", team))
	elif event == "save" and previous_team < 0:
		team = int(snapshot.get("possession_team", team))
	elif event == "miss" and previous_team < 0:
		team = 1 - int(snapshot.get("restart_team", team))
	var name: String = str(live.get("home", "Home")) if team == 0 else str(live.get("away", "Away"))
	var clock_minute := mini(90, int(float(_play_ticks) / 600.0))
	match event:
		"goal":
			var scorers: Array = snapshot.get("goal_scorers", [])
			var scorer_name := str(scorers[scorers.size() - 1].get("name", "A player")) if not scorers.is_empty() else "A player"
			feed.append_text("[color=#5ef2d6]%d' GOAL! %s scores for %s![/color]\n" % [clock_minute, scorer_name, name])
			if play_sound:
				sound.emit("goal")
		"save":
			feed.append_text("%d' A good save keeps %s out.\n" % [clock_minute, name])
		"miss":
			feed.append_text("%d' %s shoot wide.\n" % [clock_minute, name])
		"tackle":
			feed.append_text("%d' A strong challenge wins the ball.\n" % clock_minute)
		"foul":
			feed.append_text("[color=#fff0a6]%d' Free kick — foul committed.[/color]\n" % clock_minute)
		"offside":
			feed.append_text("[color=#fff0a6]%d' Offside — indirect free kick awarded.[/color]\n" % clock_minute)
		"penalty":
			feed.append_text("[color=#fff0a6]%d' PENALTY! A spot kick has been awarded.[/color]\n" % clock_minute)
		"substitution":
			feed.append_text("%d' Substitution made.\n" % clock_minute)
		"throw_in", "corner", "goal_kick":
			feed.append_text("%d' %s for %s.\n" % [clock_minute, event.replace("_", " ").capitalize(), name])
		_:
			pass

func _show() -> void:
	var state: Dictionary = simulation.snapshot()
	var minute := mini(90, int(float(_play_ticks) / 600.0))
	var substitutions: Dictionary = state.get("substitutions", {0: 0, 1: 0})
	var current_subs := int(substitutions.get(_user_team, 0))
	if current_subs != _displayed_sub_count:
		_displayed_sub_count = current_subs
		_refresh_substitution_options()
		var sub_log: Array = state.get("substitution_log", [])
		if not sub_log.is_empty():
			var last_sub: Dictionary = sub_log[sub_log.size() - 1]
			feed.append_text("%d' Substitution: %s on for %s. (%d/5 used)\n" % [int(last_sub.get("minute", minute)), str(last_sub.get("incoming_name", "Substitute")), str(last_sub.get("outgoing_name", "Player")), current_subs])
		else:
			feed.append_text("%d' Substitution made. (%d/5 used)\n" % [mini(90, int(float(_play_ticks) / 600.0)), current_subs])
	var cards: Array = state.get("cards", [])
	while _displayed_card_count < cards.size():
		var card: Dictionary = cards[_displayed_card_count]
		var offender_name := str(card.get("offender_name", "Player"))
		var offender_team := int(card.get("offender_team", 1))
		var card_name := "Red card" if str(card.get("card", "")) == "red" else "Yellow card"
		var card_minute := int(card.get("minute", minute))
		feed.append_text("[color=#fff0a6]%d' %s — %s (%s)[/color]\n" % [card_minute, card_name, offender_name, str(live.get("home", "Home")) if offender_team == 0 else str(live.get("away", "Away"))])
		_displayed_card_count += 1
	var result: Dictionary = simulation.result()
	var home_goals := int(result.get("home_goals", 0))
	var away_goals := int(result.get("away_goals", 0))
	minute = mini(90, int(float(_play_ticks) / 600.0))
	score.text = "%s   %d - %d   %s   |   %d'" % [str(live.get("home", "Home")), home_goals, away_goals, str(live.get("away", "Away")), minute]
	clock.value = minute
	var total := maxi(1, _possession_ticks[0] + _possession_ticks[1])
	var home_possession := roundi(float(_possession_ticks[0]) / float(total) * 100.0)
	var fouls: Dictionary = state.get("fouls", {0: 0, 1: 0})
	stats.text = "Shots %d-%d    Fouls %d-%d    Possession %d%%-%d%%" % [_shots[0], _shots[1], int(fouls.get(0, 0)), int(fouls.get(1, 0)), home_possession, 100 - home_possession]
	tactics_label.text = "Live instructions apply to %s" % str(live.get("home", "Home") if _user_team == 0 else live.get("away", "Away"))


func _refresh_substitution_options() -> void:
	if simulation == null:
		return
	var state: Dictionary = simulation.snapshot()
	off_option.clear()
	on_option.clear()
	var players: Array = state.get("players", [])
	for shirt in 11:
		var index := _user_team * 11 + shirt
		if index >= players.size():
			continue
		var player: Dictionary = players[index]
		var stamina := float(player.get("stamina_current", 100.0))
		off_option.add_item("%d. %s (%.0f%%)" % [int(player.get("shirt", shirt + 1)), str(player.get("name", "Player")), stamina])
	var benches: Array = state.get("bench", [[], []])
	var own_bench: Array = benches[_user_team] if _user_team < benches.size() else []
	for player in own_bench:
		on_option.add_item("%s" % str(player.get("name", "Substitute")))
	if off_option.item_count > 0:
		off_option.select(0)
	if on_option.item_count > 0:
		on_option.select(0)
	var substitutions: Dictionary = state.get("substitutions", {0: 0, 1: 0})
	_displayed_sub_count = int(substitutions.get(_user_team, 0))
	sub_button.text = "Substitute (%d/5)" % _displayed_sub_count
	sub_button.disabled = on_option.item_count == 0 or _displayed_sub_count >= 5

func _make_substitution() -> void:
	if off_option.selected < 0 or on_option.selected < 0:
		return
	var state: Dictionary = simulation.snapshot()
	var players: Array = state.get("players", [])
	var active_index := _user_team * 11 + off_option.selected
	if active_index < 0 or active_index >= players.size():
		return
	var outgoing: Dictionary = players[active_index]
	var command := {"type": "substitute", "team": _user_team, "off_shirt": int(outgoing.get("shirt", off_option.selected + 1)), "bench_index": on_option.selected}
	if simulation.queue_command(command):
		sub_button.disabled = true
		tactics_label.text = "Substitution queued — it applies on the next simulation tick."

func _fast_forward() -> void:
	if _completed:
		return
	while not _completed:
		_tick_once(true)
	pitch.set_snapshot(simulation.snapshot())
	_show()
	feed.append_text("[color=#fff0a6]Full time.[/color]\n")
	sound.emit("whistle")

func _process(delta: float) -> void:
	if _completed:
		return
	if _half_time_wait >= 0.0:
		_half_time_wait -= delta
		if _half_time_wait <= 0.0:
			_tick_once()
		return
	_accumulator += delta * BASE_SIMULATION_TICKS_PER_REAL_SECOND * speed_multiplier
	var steps := 0
	while _accumulator >= 1.0 and steps < 60 and not _completed:
		_tick_once()
		_accumulator -= 1.0
		steps += 1
		if _half_time_wait >= 0.0:
			break
	# Smooth the rendered pitch between fixed simulation snapshots.
	pitch.set_interpolation(_accumulator)
