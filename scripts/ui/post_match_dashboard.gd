extends VBoxContainer
## Professional dark Football Match Analytics Dashboard.
## Displays scoreline centerpiece, comparative team stat bars, and match events.

signal action_triggered(action_name: String)

const UI := preload("res://scripts/ui/ui_theme.gd")

var stats: Dictionary = {}
var actions: Array = []

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build()
	UI.fade_in(self, 0.20)

func _build() -> void:
	var home_name := str(stats.get("home", "Home"))
	var away_name := str(stats.get("away", "Away"))
	var home_goals := int(stats.get("home_goals", 0))
	var away_goals := int(stats.get("away_goals", 0))
	var home_color := UI.club_color(home_name)
	var away_color := UI.club_color(away_name)
	# Avoid indistinguishable bars when two clubs hash close together.
	if absf(home_color.h - away_color.h) < 0.12:
		away_color = Color(UI.INFO)

	# 1. Scoreline centerpiece card
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", UI.accent_card_style(UI.BG_CARD, UI.ACCENT, "top", 3, 14, 18))
	add_child(hero)
	var hero_v := VBoxContainer.new()
	hero_v.add_theme_constant_override("separation", 6)
	hero.add_child(hero_v)

	var top_meta := HBoxContainer.new()
	top_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	top_meta.add_theme_constant_override("separation", 8)
	hero_v.add_child(top_meta)
	var mode_tag := "EXHIBITION  •  FULL TIME" if bool(stats.get("exhibition", false)) else "FULL TIME"
	UI.pill(top_meta, mode_tag, UI.BG_CARD_HOVER, UI.ACCENT_BRIGHT, 11)
	if bool(stats.get("exhibition", false)):
		UI.pill(top_meta, "SEED %d" % int(stats.get("seed", 1)), UI.BG_INPUT, UI.TEXT_SECONDARY, 11)

	var score_row := HBoxContainer.new()
	score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.add_theme_constant_override("separation", 20)
	hero_v.add_child(score_row)

	# Home identity
	var home_box := HBoxContainer.new()
	home_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_box.alignment = BoxContainer.ALIGNMENT_END
	home_box.add_theme_constant_override("separation", 12)
	score_row.add_child(home_box)
	var home_meta := VBoxContainer.new()
	home_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	home_box.add_child(home_meta)
	var hl := UI.label(home_meta, home_name.to_upper(), 24, UI.TEXT_PRIMARY, true)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var h_sub := str(stats.get("home_league", ""))
	if int(stats.get("home_rating", 0)) > 0:
		h_sub = ("%s  •  EA FC %d" % [h_sub, int(stats.get("home_rating", 0))]).strip_edges()
	var hsub_l := UI.label(home_meta, h_sub, 12, UI.TEXT_SECONDARY)
	hsub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	home_box.add_child(UI.crest(home_name, str(stats.get("home_badge", "")), 56))

	# Score digits
	var score_panel := PanelContainer.new()
	score_panel.add_theme_stylebox_override("panel", UI.box(UI.BG_INPUT, 24, 10, 12, UI.BORDER_STRONG, 1))
	score_row.add_child(score_panel)
	var score_lbl := UI.label(score_panel, "%d  –  %d" % [home_goals, away_goals], 42, UI.TEXT_PRIMARY, true)
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Away identity
	var away_box := HBoxContainer.new()
	away_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	away_box.add_theme_constant_override("separation", 12)
	score_row.add_child(away_box)
	away_box.add_child(UI.crest(away_name, str(stats.get("away_badge", "")), 56))
	var away_meta := VBoxContainer.new()
	away_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	away_box.add_child(away_meta)
	UI.label(away_meta, away_name.to_upper(), 24, UI.TEXT_PRIMARY, true)
	var a_sub := str(stats.get("away_league", ""))
	if int(stats.get("away_rating", 0)) > 0:
		a_sub = ("%s  •  EA FC %d" % [a_sub, int(stats.get("away_rating", 0))]).strip_edges()
	UI.label(away_meta, a_sub, 12, UI.TEXT_SECONDARY)

	# 2. Main split: Comparative stats dashboard | Match timeline & events
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	add_child(split)

	var stats_card := PanelContainer.new()
	stats_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_card.size_flags_stretch_ratio = 1.45
	stats_card.add_theme_stylebox_override("panel", UI.box(UI.BG_CARD, 18, 14, 12, UI.BORDER_SUBTLE, 1))
	split.add_child(stats_card)
	var stats_scroll := ScrollContainer.new()
	stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_card.add_child(stats_scroll)
	var stats_col := VBoxContainer.new()
	stats_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_col.add_theme_constant_override("separation", 10)
	stats_scroll.add_child(stats_col)
	UI.label(stats_col, "MATCH STATISTICS", 16, UI.ACCENT, true)

	var poss: Array = stats.get("possession_ticks", [0, 0])
	var poss_total := maxi(1, int(poss[0]) + int(poss[1]))
	var home_poss := roundi(float(poss[0]) / float(poss_total) * 100.0)
	var away_poss := 100 - home_poss
	var shots: Array = stats.get("shots", [0, 0])
	var sot: Array = stats.get("shots_on_target", [0, 0])
	var pass_att: Array = stats.get("passes_attempted", [0, 0])
	var pass_cmp: Array = stats.get("passes_completed", [0, 0])
	var h_pass_pct := roundi(float(pass_cmp[0]) / float(maxi(1, int(pass_att[0]))) * 100.0) if int(pass_att[0]) > 0 else 0
	var a_pass_pct := roundi(float(pass_cmp[1]) / float(maxi(1, int(pass_att[1]))) * 100.0) if int(pass_att[1]) > 0 else 0
	var tackles: Array = stats.get("tackles", [0, 0])
	var fouls: Array = stats.get("fouls", [0, 0])
	var corners: Array = stats.get("corners", [0, 0])
	var yc: Array = stats.get("yellow_cards", [0, 0])
	var rc: Array = stats.get("red_cards", [0, 0])

	_stat_row(stats_col, "Possession", "%d%%" % home_poss, "%d%%" % away_poss, float(home_poss), float(away_poss), home_color, away_color)
	_stat_row(stats_col, "Shots", str(shots[0]), str(shots[1]), float(shots[0]), float(shots[1]), home_color, away_color)
	_stat_row(stats_col, "Shots on Target", str(sot[0]), str(sot[1]), float(sot[0]), float(sot[1]), home_color, away_color)
	_stat_row(stats_col, "Passes Attempted", str(pass_att[0]), str(pass_att[1]), float(pass_att[0]), float(pass_att[1]), home_color, away_color)
	_stat_row(stats_col, "Passes Completed", str(pass_cmp[0]), str(pass_cmp[1]), float(pass_cmp[0]), float(pass_cmp[1]), home_color, away_color)
	_stat_row(stats_col, "Pass Accuracy", "%d%%" % h_pass_pct, "%d%%" % a_pass_pct, float(h_pass_pct), float(a_pass_pct), home_color, away_color)
	_stat_row(stats_col, "Tackles", str(tackles[0]), str(tackles[1]), float(tackles[0]), float(tackles[1]), home_color, away_color)
	_stat_row(stats_col, "Fouls", str(fouls[0]), str(fouls[1]), float(fouls[0]), float(fouls[1]), home_color, away_color)
	_stat_row(stats_col, "Corners", str(corners[0]), str(corners[1]), float(corners[0]), float(corners[1]), home_color, away_color)
	_stat_row(stats_col, "Yellow Cards", str(yc[0]), str(yc[1]), float(yc[0]), float(yc[1]), Color(UI.GOLD), Color(UI.GOLD))
	_stat_row(stats_col, "Red Cards", str(rc[0]), str(rc[1]), float(rc[0]), float(rc[1]), Color(UI.DANGER), Color(UI.DANGER))

	UI.label(stats_col, "Crest initials are placeholders, not official club badges. Ratings are EA FC 26 estimates. Assists are not yet tracked by the engine.", 11, UI.TEXT_MUTED)

	# Events / timeline card
	var events_card := PanelContainer.new()
	events_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	events_card.add_theme_stylebox_override("panel", UI.box(UI.BG_CARD, 16, 14, 12, UI.BORDER_SUBTLE, 1))
	split.add_child(events_card)
	var events_scroll := ScrollContainer.new()
	events_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	events_card.add_child(events_scroll)
	var events_col := VBoxContainer.new()
	events_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	events_col.add_theme_constant_override("separation", 8)
	events_scroll.add_child(events_col)
	UI.label(events_col, "MATCH EVENTS", 16, UI.ACCENT, true)

	var scorers: Array = stats.get("goal_scorers", [])
	UI.label(events_col, "GOALS", 11, UI.TEXT_MUTED, true)
	if scorers.is_empty():
		UI.label(events_col, "No goals scored.", 13, UI.TEXT_SECONDARY)
	else:
		for g in scorers:
			var side_name := home_name if int(g.get("team", 0)) == 0 else away_name
			_event_row(events_col, "%d'" % int(g.get("minute", 0)), "GOAL", "%s (%s)" % [str(g.get("name", "Player")), side_name], UI.ACCENT)

	var cards: Array = stats.get("cards", [])
	if not cards.is_empty():
		UI.label(events_col, "DISCIPLINE", 11, UI.TEXT_MUTED, true)
		for c in cards:
			var is_red := str(c.get("card", "")) == "red"
			var side_name := home_name if int(c.get("offender_team", 0)) == 0 else away_name
			_event_row(events_col, "%d'" % int(c.get("minute", 0)), "RED" if is_red else "YC", "%s (%s)" % [str(c.get("offender_name", "Player")), side_name], UI.DANGER if is_red else UI.GOLD)

	var subs: Array = stats.get("substitution_log", [])
	if not subs.is_empty():
		UI.label(events_col, "SUBSTITUTIONS", 11, UI.TEXT_MUTED, true)
		for s in subs:
			var side_name := home_name if int(s.get("team", 0)) == 0 else away_name
			_event_row(events_col, "%d'" % int(s.get("minute", 0)), "SUB", "%s on for %s (%s)" % [str(s.get("incoming_name", "Sub")), str(s.get("outgoing_name", "Player")), side_name], UI.INFO)

	# 3. Action footer
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 12)
	add_child(footer)
	var button_defs: Array = actions if not actions.is_empty() else [{"id": "continue", "label": "CONTINUE", "primary": true}]
	for def in button_defs:
		var btn := Button.new()
		btn.text = str(def.get("label", "Continue"))
		btn.custom_minimum_size = Vector2(180, 42)
		if bool(def.get("primary", false)):
			UI.style_primary_button(btn)
		var action_id := str(def.get("id", "continue"))
		btn.pressed.connect(func(): action_triggered.emit(action_id))
		UI.add_hover_lift(btn)
		footer.add_child(btn)

func _stat_row(parent: Node, label_text: String, left_text: String, right_text: String, left_val: float, right_val: float, left_col: Color, right_col: Color) -> void:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 4)
	parent.add_child(wrap)
	var header := HBoxContainer.new()
	wrap.add_child(header)
	var ll := UI.label(header, left_text, 14, UI.TEXT_PRIMARY, true)
	ll.custom_minimum_size.x = 58
	var mid := UI.label(header, label_text.to_upper(), 12, UI.TEXT_SECONDARY, true)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rl := UI.label(header, right_text, 14, UI.TEXT_PRIMARY, true)
	rl.custom_minimum_size.x = 58
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var bar_bg := HBoxContainer.new()
	bar_bg.add_theme_constant_override("separation", 4)
	bar_bg.custom_minimum_size.y = 7
	wrap.add_child(bar_bg)
	var total := maxf(1.0, left_val + right_val)
	var left_share := left_val / total if left_val + right_val > 0.0 else 0.5
	var right_share := 1.0 - left_share
	var lbar := ColorRect.new()
	lbar.color = left_col
	lbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbar.size_flags_stretch_ratio = maxf(0.05, left_share)
	bar_bg.add_child(lbar)
	var rbar := ColorRect.new()
	rbar.color = right_col
	rbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rbar.size_flags_stretch_ratio = maxf(0.05, right_share)
	bar_bg.add_child(rbar)

func _event_row(parent: Node, minute_text: String, tag: String, detail: String, color_hex: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var min_l := UI.label(row, minute_text, 12, UI.TEXT_MUTED, true)
	min_l.custom_minimum_size.x = 30
	UI.pill(row, tag, UI.BG_INPUT, color_hex, 10)
	var desc := UI.label(row, detail, 13, UI.TEXT_PRIMARY)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
