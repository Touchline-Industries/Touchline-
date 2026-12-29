extends VBoxContainer
## Temporary Exhibition Match Mode UI.
## Lets users pick any two real clubs from Touchline's EA FC 26 database,
## inspect squads, tweak formation/tactics/seed, and launch repeatable matches
## without touching Career saves, standings, academy, or transfers.

signal kick_off(live_match: Dictionary)
signal back_requested

const Exhibition := preload("res://scripts/exhibition.gd")
const Academy := preload("res://scripts/academy.gd")
const Tactics := preload("res://scripts/tactics.gd")
const UI := preload("res://scripts/ui/ui_theme.gd")

var backend := Exhibition.new()
var home_club: Dictionary = {}
var away_club: Dictionary = {}
var home_formation := "4-3-3"
var away_formation := "4-3-3"
var home_tactic := {"width": 1, "line": 1, "press": 1, "tempo": 1, "passing": 1}
var away_tactic := {"width": 1, "line": 1, "press": 1, "tempo": 1, "passing": 1}
var active_side := 0 # 0 = home, 1 = away
var seed_input := LineEdit.new()
var search_input := LineEdit.new()
var league_select := OptionButton.new()
var club_list := ItemList.new()
var filtered_clubs: Array = []
var home_panel: PanelContainer
var away_panel: PanelContainer
var side_toggle_home: Button
var side_toggle_away: Button

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	backend.load_database()
	var featured := backend.featured_clubs()
	if home_club.is_empty() and featured.size() >= 1:
		home_club = featured[0]
	if away_club.is_empty() and featured.size() >= 2:
		away_club = featured[1]
	_build()
	UI.fade_in(self, 0.18)

func _build() -> void:
	# Header bar
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	add_child(header)
	var back_btn := Button.new()
	back_btn.text = "← Main Menu"
	back_btn.pressed.connect(func(): back_requested.emit())
	header.add_child(back_btn)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)
	UI.label(title_box, "EXHIBITION MATCH", 26, UI.TEXT_PRIMARY, true)
	UI.label(title_box, "Real EA FC 26 club database (%d clubs) • Isolated from Career saves" % backend.clubs().size(), 12, UI.TEXT_SECONDARY)
	UI.pill(header, "TEMP TEST MODE", UI.BG_CARD_HOVER, UI.GOLD, 11)

	# Featured quick-pick row
	var featured := backend.featured_clubs()
	if not featured.is_empty():
		var feat_row := HFlowContainer.new()
		feat_row.add_theme_constant_override("h_separation", 6)
		feat_row.add_theme_constant_override("v_separation", 6)
		add_child(feat_row)
		for club in featured:
			var chip := Button.new()
			chip.text = str(club.get("name", ""))
			chip.add_theme_font_size_override("font_size", 11)
			chip.pressed.connect(func(): _assign_club(club))
			feat_row.add_child(chip)

	var missing := backend.missing_featured_clubs()
	if not missing.is_empty():
		UI.label(self, "Missing featured clubs in data: " + ", ".join(missing), 11, UI.DANGER)

	# Main 3-column layout: Home | Browser | Away
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	add_child(split)

	home_panel = PanelContainer.new()
	home_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_panel.add_theme_stylebox_override("panel", UI.accent_card_style(UI.BG_CARD, UI.ACCENT, "top", 3, 12, 14))
	split.add_child(home_panel)

	var browser := PanelContainer.new()
	browser.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	browser.size_flags_stretch_ratio = 1.15
	browser.add_theme_stylebox_override("panel", UI.box(UI.BG_ELEVATED, 12, 12, 12, UI.BORDER_SUBTLE, 1))
	split.add_child(browser)
	var b_col := VBoxContainer.new()
	b_col.add_theme_constant_override("separation", 8)
	browser.add_child(b_col)

	var toggle_row := HBoxContainer.new()
	toggle_row.add_theme_constant_override("separation", 6)
	b_col.add_child(toggle_row)
	side_toggle_home = Button.new()
	side_toggle_home.text = "Assigning: HOME"
	side_toggle_home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_toggle_home.pressed.connect(func(): active_side = 0; _update_side_buttons())
	toggle_row.add_child(side_toggle_home)
	side_toggle_away = Button.new()
	side_toggle_away.text = "Assigning: AWAY"
	side_toggle_away.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_toggle_away.pressed.connect(func(): active_side = 1; _update_side_buttons())
	toggle_row.add_child(side_toggle_away)

	league_select.clear()
	league_select.add_item("All Leagues")
	for lg in backend.leagues():
		league_select.add_item(str(lg))
	league_select.item_selected.connect(func(_i): _refresh_list())
	b_col.add_child(league_select)

	search_input.placeholder_text = "Search club, league or country..."
	search_input.text_changed.connect(func(_t): _refresh_list())
	b_col.add_child(search_input)

	club_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	club_list.item_selected.connect(func(i):
		if i >= 0 and i < filtered_clubs.size():
			_assign_club(filtered_clubs[i]))
	b_col.add_child(club_list)

	away_panel = PanelContainer.new()
	away_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_panel.add_theme_stylebox_override("panel", UI.accent_card_style(UI.BG_CARD, UI.INFO, "top", 3, 12, 14))
	split.add_child(away_panel)

	# Bottom testing / seed / kick off bar
	var footer := PanelContainer.new()
	footer.add_theme_stylebox_override("panel", UI.box(UI.BG_CARD, 16, 10, 10, UI.BORDER_SUBTLE, 1))
	add_child(footer)
	var f_row := HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 10)
	footer.add_child(f_row)
	UI.label(f_row, "TEST SEED", 12, UI.TEXT_MUTED, true)
	seed_input.text = str(int(Time.get_unix_time_from_system()) % 90000 + 1000)
	seed_input.custom_minimum_size.x = 110
	f_row.add_child(seed_input)
	var rand_btn := Button.new()
	rand_btn.text = "Randomize"
	rand_btn.pressed.connect(func(): seed_input.text = str(randi_range(1, 999999)))
	f_row.add_child(rand_btn)

	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_row.add_child(gap)

	var start_btn := Button.new()
	start_btn.text = "KICK OFF  ▶"
	start_btn.custom_minimum_size = Vector2(210, 42)
	UI.style_primary_button(start_btn)
	start_btn.pressed.connect(_start_match)
	UI.add_hover_lift(start_btn)
	f_row.add_child(start_btn)

	_update_side_buttons()
	_refresh_list()
	_render_club_cards()

func _update_side_buttons() -> void:
	if active_side == 0:
		UI.style_primary_button(side_toggle_home, 6)
		side_toggle_away.remove_theme_stylebox_override("normal")
		side_toggle_away.remove_theme_color_override("font_color")
	else:
		UI.style_primary_button(side_toggle_away, 6)
		side_toggle_home.remove_theme_stylebox_override("normal")
		side_toggle_home.remove_theme_color_override("font_color")

func _refresh_list() -> void:
	club_list.clear()
	var lg := league_select.get_item_text(league_select.selected) if league_select.selected >= 0 else "All Leagues"
	filtered_clubs = backend.filter_clubs(lg, search_input.text)
	for c in filtered_clubs:
		club_list.add_item("%s  •  %d  (%s)" % [str(c.get("name", "")), int(c.get("club_rating", 0)), str(c.get("league", ""))])

func _assign_club(club: Dictionary) -> void:
	if active_side == 0:
		home_club = club
	else:
		away_club = club
	_render_club_cards()

func _render_club_cards() -> void:
	_fill_side(home_panel, home_club, 0)
	_fill_side(away_panel, away_club, 1)

func _fill_side(panel: PanelContainer, club: Dictionary, side: int) -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var tag := "HOME" if side == 0 else "AWAY"
	var accent := UI.ACCENT if side == 0 else UI.INFO
	UI.pill(col, tag, UI.BG_INPUT, accent, 10)
	if club.is_empty():
		UI.label(col, "Select a club from the list.", 14, UI.TEXT_SECONDARY)
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	head.add_child(UI.crest(str(club.get("name", "")), str(club.get("badge_text", "")), 48))
	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(meta)
	UI.label(meta, str(club.get("name", "")).to_upper(), 20, UI.TEXT_PRIMARY, true)
	UI.label(meta, "%s  •  %s" % [str(club.get("league", "")), str(club.get("country", ""))], 12, UI.TEXT_SECONDARY)

	var summary := Exhibition.squad_summary(club)
	var kpi_row := HBoxContainer.new()
	kpi_row.add_theme_constant_override("separation", 8)
	col.add_child(kpi_row)
	UI.pill(kpi_row, "EA FC %d" % int(summary.club_rating), UI.BG_INPUT, UI.rating_color(int(summary.club_rating)), 12)
	UI.pill(kpi_row, "%d PLAYERS" % int(summary.count), UI.BG_INPUT, UI.TEXT_SECONDARY, 11)
	var cnt: Dictionary = summary.counts
	UI.label(col, "GK %d  •  DEF %d  •  MID %d  •  FWD %d" % [cnt.GK, cnt.DEF, cnt.MID, cnt.FWD], 12, UI.TEXT_MUTED)

	# Formation & quick tactics
	var forms: Array = Academy.FORMATIONS.keys()
	var current_form := home_formation if side == 0 else away_formation
	var tactic: Dictionary = home_tactic if side == 0 else away_tactic
	var ctrl_grid := GridContainer.new()
	ctrl_grid.columns = 2
	ctrl_grid.add_theme_constant_override("h_separation", 6)
	ctrl_grid.add_theme_constant_override("v_separation", 6)
	col.add_child(ctrl_grid)
	var fbtn := Button.new()
	fbtn.text = "Formation: " + current_form
	fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fbtn.add_theme_font_size_override("font_size", 12)
	fbtn.pressed.connect(func():
		var next := str(forms[(forms.find(current_form) + 1) % forms.size()])
		if side == 0:
			home_formation = next
		else:
			away_formation = next
		_render_club_cards())
	ctrl_grid.add_child(fbtn)
	for key in ["tempo", "passing", "press"]:
		var tbtn := Button.new()
		tbtn.text = "%s: %s" % [key.capitalize(), Tactics.TEAM[key][int(tactic.get(key, 1))]]
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.add_theme_font_size_override("font_size", 12)
		tbtn.pressed.connect(func():
			tactic[key] = (int(tactic.get(key, 1)) + 1) % 3
			_render_club_cards())
		ctrl_grid.add_child(tbtn)

	UI.label(col, "TOP PLAYERS (EA FC OVR)", 11, UI.TEXT_MUTED, true)
	for p in summary.top_players:
		var prow := HBoxContainer.new()
		prow.add_theme_constant_override("separation", 6)
		col.add_child(prow)
		var ovr := int(p.get("overall", 50))
		UI.pill(prow, str(ovr), UI.BG_INPUT, UI.rating_color(ovr), 11)
		var pl := UI.label(prow, "%s  (%s)" % [str(p.get("name", "")), str(p.get("position", ""))], 12, UI.TEXT_PRIMARY)
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _start_match() -> void:
	if home_club.is_empty() or away_club.is_empty():
		return
	var parsed_seed := int(seed_input.text.strip_edges())
	if parsed_seed <= 0:
		parsed_seed = 1001
	var live := Exhibition.build_live_match(home_club, away_club, parsed_seed, {
		"home_formation": home_formation,
		"away_formation": away_formation,
		"home_tactic": home_tactic,
		"away_tactic": away_tactic
	})
	kick_off.emit(live)
