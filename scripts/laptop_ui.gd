extends CanvasLayer
signal closed
const Minigame := preload("res://scripts/minigame.gd")
const Career := preload("res://scripts/career.gd")
const Lineup := preload("res://scripts/lineup.gd")
const MatchView := preload("res://scripts/match_view.gd")
const EngineMatchView := preload("res://scripts/match/engine_match_view.gd")
const UI := preload("res://scripts/ui/ui_theme.gd")
const ExhibitionScreen := preload("res://scripts/ui/exhibition_screen.gd")
const PostMatchDashboard := preload("res://scripts/ui/post_match_dashboard.gd")

var career := Career.new()
var root := PanelContainer.new()
var body: VBoxContainer
var page_name := "Central"
var picked := 0
var audio := {}
var window: VBoxContainer
var title_bar := Label.new()
var clock := Label.new()
var _last_exhibition_live: Dictionary = {}

func _ready() -> void:
	layer = 3
	for n in ["click", "whistle", "goal", "soft_chime"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/%s.wav" % n)
		player.volume_db = -6
		add_child(player)
		audio[n] = player
	var theme := UI.build_theme()
	_shell(theme)
	visible = false
	_menu()

# Sleek laptop shell using the unified Touchline dark-obsidian + emerald theme.
func _shell(theme: Theme) -> void:
	var bezel := PanelContainer.new()
	bezel.theme = theme
	var frame := UI.box(UI.BG_BASE, 10, 10, 16, UI.BORDER_SUBTLE, 2)
	bezel.add_theme_stylebox_override("panel", frame)
	bezel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bezel)

	var wallpaper := TextureRect.new()
	wallpaper.texture = UI.backdrop_texture()
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode = TextureRect.STRETCH_SCALE
	bezel.add_child(wallpaper)

	var screen := VBoxContainer.new()
	screen.add_theme_constant_override("separation", 6)
	bezel.add_child(screen)

	window = VBoxContainer.new()
	window.size_flags_vertical = Control.SIZE_EXPAND_FILL
	window.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	window.add_theme_constant_override("separation", 0)
	screen.add_child(window)

	var top_bar := PanelContainer.new()
	var top_style := UI.box(UI.BG_ELEVATED, 14, 7, 10, UI.BORDER_SUBTLE, 1)
	top_style.corner_radius_bottom_left = 0
	top_style.corner_radius_bottom_right = 0
	top_bar.add_theme_stylebox_override("panel", top_style)
	window.add_child(top_bar)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 10)
	top_bar.add_child(bar_row)
	UI.pill(bar_row, "TOUCHLINE", UI.BG_CARD_HOVER, UI.ACCENT_BRIGHT, 11)
	title_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_bar.add_theme_color_override("font_color", Color(UI.TEXT_SECONDARY))
	title_bar.add_theme_font_size_override("font_size", 13)
	bar_row.add_child(title_bar)
	_button(bar_row, "Main Menu", func():
		window.visible = true
		_menu())
	_button(bar_row, "Shut Lid", close_laptop)

	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var root_style := UI.box(UI.BG_BASE, 18, 16, 10, UI.BORDER_SUBTLE, 1)
	root_style.corner_radius_top_left = 0
	root_style.corner_radius_top_right = 0
	root.add_theme_stylebox_override("panel", root_style)
	window.add_child(root)

	# Restrained status bar footer
	var status_bar := PanelContainer.new()
	status_bar.add_theme_stylebox_override("panel", UI.box(UI.BG_ELEVATED, 14, 6, 8, UI.BORDER_SUBTLE, 1))
	screen.add_child(status_bar)
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 10)
	status_bar.add_child(status_row)
	_button(status_row, "Career", func():
		window.visible = true
		if career.data:
			_go("Central"))
	_button(status_row, "Mail", func():
		window.visible = true
		if career.data:
			_go("Inbox"))
	_button(status_row, "Jobs", func():
		window.visible = true
		if career.data:
			_go("Jobs"))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(gap)
	clock.add_theme_color_override("font_color", Color(UI.TEXT_MUTED))
	clock.add_theme_font_size_override("font_size", 12)
	status_row.add_child(clock)

func _process(_delta: float) -> void:
	var now := Time.get_time_dict_from_system()
	var ver := str(ProjectSettings.get_setting("application/config/version", ""))
	clock.text = "v%s   •   %02d:%02d" % [ver, now.hour, now.minute]
	title_bar.text = page_name if career.data else "Welcome"

func play(n: String) -> void:
	if audio.has(n):
		audio[n].play()

func _clear() -> void:
	if body:
		root.remove_child(body)
		body.queue_free()
	body = VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)
	UI.fade_in(body, 0.16)

func _button(parent: Node, text: String, action: Callable, enabled := true) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = not enabled
	button.pressed.connect(func(): play("click"))
	button.pressed.connect(action)
	UI.add_hover_lift(button)
	parent.add_child(button)
	return button

func _column(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	scroll.add_child(column)
	return column

func _kpi_card(parent: Node, kicker: String, value: String, accent_hex: String = UI.ACCENT) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.accent_card_style(UI.BG_CARD, accent_hex, "top", 3, 12, 14))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	card.add_child(col)
	UI.label(col, kicker.to_upper(), 11, UI.TEXT_MUTED, true)
	UI.label(col, value, 26, UI.TEXT_PRIMARY, true)
	return card

func _tile(parent: Node, kicker: String, title: String, action: Callable, main := false, enabled := true, accent_hex: String = UI.ACCENT) -> Button:
	var tile := _button(parent, kicker + "\n" + title, action, enabled)
	tile.custom_minimum_size = Vector2(0, 122 if main else 88)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_stretch_ratio = 1.45 if main else 1.0
	tile.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile.add_theme_font_override("font", UI.display_font())
	tile.add_theme_font_size_override("font_size", 24 if main else 19)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var bg := UI.BG_CARD
		if state == "hover" or state == "pressed":
			bg = UI.BG_CARD_HOVER
		elif state == "disabled":
			bg = UI.BG_INPUT
		var look := UI.accent_card_style(bg, accent_hex, "left", 5, 12, 16)
		if main and state != "disabled":
			look = UI.box(UI.ACCENT if state == "normal" else UI.ACCENT_BRIGHT, 18, 16, 12)
		tile.add_theme_stylebox_override(state, look)
	if main and enabled:
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			tile.add_theme_color_override(key, Color(UI.ACCENT_DARK))
	return tile

func _menu() -> void:
	page_name = "Main Menu"
	_clear()
	# Hero banner — FIFA Career Mode–inspired cinematic layout
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", UI.accent_card_style(UI.BG_CARD, UI.ACCENT, "left", 5, 14, 24))
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.size_flags_stretch_ratio = 1.05
	body.add_child(hero)
	var hero_v := VBoxContainer.new()
	hero_v.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_v.add_theme_constant_override("separation", 8)
	hero.add_child(hero_v)
	var tag_row := HBoxContainer.new()
	tag_row.add_theme_constant_override("separation", 8)
	hero_v.add_child(tag_row)
	UI.pill(tag_row, "FOOTBALL CAREER MANAGEMENT", UI.BG_INPUT, UI.ACCENT_BRIGHT, 11)
	UI.pill(tag_row, "EA FC 26 SNAPSHOT", UI.BG_INPUT, UI.TEXT_SECONDARY, 11)
	UI.label(hero_v, "TOUCHLINE", 58, UI.TEXT_PRIMARY, true)
	UI.label(hero_v, "From the kit room to the dugout. Build your reputation, shape your squad, and win on matchday.", 15, UI.TEXT_SECONDARY)

	# Manager name & primary actions
	var action_grid := HBoxContainer.new()
	action_grid.add_theme_constant_override("separation", 12)
	body.add_child(action_grid)

	# New career panel
	var new_card := PanelContainer.new()
	new_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_card.size_flags_stretch_ratio = 1.25
	new_card.add_theme_stylebox_override("panel", UI.box(UI.BG_CARD, 16, 14, 12, UI.BORDER_SUBTLE, 1))
	action_grid.add_child(new_card)
	var new_col := VBoxContainer.new()
	new_col.add_theme_constant_override("separation", 8)
	new_card.add_child(new_col)
	UI.label(new_col, "NEW CAREER", 12, UI.ACCENT, true)
	var manager := LineEdit.new()
	manager.placeholder_text = "Enter your manager name..."
	new_col.add_child(manager)

	var free := 0
	var saves := []
	for n in range(1, 4):
		if FileAccess.file_exists(Career.path(n)):
			saves.append(n)
		elif free == 0:
			free = n
	var slot := free if free else 1
	var armed := [free > 0]
	var create_btn := Button.new()
	create_btn.text = "CREATE YOUR CAREER  ▶"
	create_btn.custom_minimum_size.y = 44
	UI.style_primary_button(create_btn)
	create_btn.pressed.connect(func():
		play("click")
		if not armed[0]:
			armed[0] = true
			create_btn.text = "ALL SLOTS FULL — CLICK TO REPLACE SLOT 1"
			return
		var who := manager.text.strip_edges()
		career.start(slot, who if not who.is_empty() else "Manager")
		page_name = "Central"
		_desk())
	UI.add_hover_lift(create_btn)
	new_col.add_child(create_btn)

	# Temporary Exhibition Match tile (isolated from Career saves)
	_tile(action_grid, "TEMP TEST MODE  •  EXHIBITION", "PLAY QUICK MATCH\nAny two real clubs • Repeatable seeds", _open_exhibition, false, true, UI.GOLD)

	# Continue career slots
	if not saves.is_empty():
		var cont_row := HBoxContainer.new()
		cont_row.add_theme_constant_override("separation", 10)
		body.add_child(cont_row)
		for n in saves:
			_tile(cont_row, "CONTINUE CAREER", "Save Slot %d" % n, func():
				if career.load_slot(n):
					page_name = "Central"
					_desk())

func _open_exhibition() -> void:
	page_name = "Exhibition Match"
	_clear()
	var screen := ExhibitionScreen.new()
	screen.back_requested.connect(_menu)
	screen.kick_off.connect(func(live_match: Dictionary):
		_last_exhibition_live = live_match
		_launch_exhibition_match(live_match), CONNECT_DEFERRED)
	body.add_child(screen)

func _launch_exhibition_match(live_match: Dictionary) -> void:
	page_name = "Exhibition — Live Match"
	_clear()
	var view := EngineMatchView.new()
	view.live = live_match
	view.sound.connect(play)
	var on_done := func() -> void:
		var match_data: Dictionary = view.match_stats()
		_show_exhibition_dashboard(match_data)
	view.finished.connect(on_done, CONNECT_DEFERRED)
	body.add_child(view)

func _show_exhibition_dashboard(match_data: Dictionary) -> void:
	page_name = "Exhibition — Full Time"
	_clear()
	var dash := PostMatchDashboard.new()
	dash.stats = match_data
	dash.actions = [
		{"id": "rematch", "label": "PLAY REMATCH", "primary": true},
		{"id": "clubs", "label": "PICK NEW CLUBS", "primary": false},
		{"id": "menu", "label": "MAIN MENU", "primary": false}
	]
	dash.action_triggered.connect(func(action_id: String):
		play("click")
		if action_id == "rematch":
			var replay := _last_exhibition_live.duplicate(true)
			replay["seed"] = int(replay.get("seed", 1)) + 1
			_last_exhibition_live = replay
			_launch_exhibition_match(replay)
		elif action_id == "clubs":
			_open_exhibition()
		else:
			_menu(), CONNECT_DEFERRED)
	body.add_child(dash)

func _go(n: String) -> void:
	page_name = n
	_desk()

func _desk() -> void:
	_clear()
	var d: Dictionary = career.data
	var hired := int(d.club) >= 0
	var club: Dictionary = career.clubs[int(d.club)] if hired else {"name": "Free Agent", "players": []}

	# Club identity header
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", UI.box(UI.BG_CARD, 16, 10, 12, UI.BORDER_SUBTLE, 1))
	body.add_child(header)
	var h_row := HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 12)
	header.add_child(h_row)
	h_row.add_child(UI.crest(str(club.name), str(club.get("badge_text", "")), 48))
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_constant_override("separation", 1)
	h_row.add_child(title)
	UI.label(title, str(club.name).to_upper(), 23, UI.TEXT_PRIMARY, true)
	UI.label(title, "%s  •  %s" % [d.name, career.role()], 12, UI.TEXT_SECONDARY)
	UI.pill(h_row, "SEASON %d  •  DAY %d" % [d.season, d.day], UI.BG_INPUT, UI.ACCENT_BRIGHT, 11)

	# Modern horizontal tab navigation
	var nav := HFlowContainer.new()
	nav.add_theme_constant_override("h_separation", 4)
	nav.add_theme_constant_override("v_separation", 4)
	body.add_child(nav)
	var names := ["Central", "Jobs", "Inbox"]
	if hired:
		names += ["Squad", "League"]
	if int(d.role) >= 1:
		names += ["Lineup", "Academy", "Player", "Scouting", "Reports", "U18 League"]
	if not page_name in names:
		page_name = "Central"
	for n in names:
		var nav_text: String = "TACTICS & XI" if n == "Lineup" else n.to_upper()
		var item := _button(nav, nav_text, _go.bind(n))
		item.add_theme_font_override("font", UI.display_font())
		item.add_theme_font_size_override("font_size", 14)
		var active: bool = (n == page_name)
		var tab := UI.box(UI.BG_CARD if active else UI.BG_BASE, 12, 7, 6)
		tab.corner_radius_bottom_left = 0
		tab.corner_radius_bottom_right = 0
		tab.border_width_bottom = 3
		tab.border_color = Color(UI.ACCENT if active else UI.BORDER_SUBTLE)
		item.add_theme_stylebox_override("normal", tab)
		item.add_theme_color_override("font_color", Color(UI.TEXT_PRIMARY if active else UI.TEXT_SECONDARY))

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(split)
	var page := _column(split)
	var y: Dictionary = d.youth
	var A := Career.Academy
	var day := int(d.day)
	var done := func(): career.save(); _desk()

	match page_name:
		"Central":
			var blocked := hired and career.needs_lineup()
			var rival := "FIND A JOB"
			if hired:
				rival = "SEASON COMPLETE"
				for game in career.fixtures(int(d.round)):
					if int(d.club) in game and int(d.round) < career.season_rounds():
						rival = "%s  v  %s" % [career.clubs[game[0]].name, career.clubs[game[1]].name]
			var top := HBoxContainer.new()
			top.add_theme_constant_override("separation", 12)
			page.add_child(top)
			_tile(top, "NEXT MATCH" if hired else "YOUR FIRST STEP", rival, _go.bind("League" if hired else "Jobs"), true)
			_tile(top, "DAY %d" % day, "PICK YOUR XI" if blocked else ("PRE-MATCH CHALLENGE  ▶" if career.needs_challenge() else "ADVANCE  ▶"), func():
				if blocked:
					page_name = "Lineup"
					_desk()
					return
				if career.needs_challenge():
					_minigame()
					return
				career.advance()
				var live_match: Dictionary = career.data.get("live", {})
				if not live_match.is_empty():
					_match()
				else:
					_desk())
			if d.insight:
				_tile(page, "THE MANAGER WANTS YOUR VIEW", "Answer before match day", _insight, false, true, UI.GOLD)
			var kpi_row := HBoxContainer.new()
			kpi_row.add_theme_constant_override("separation", 12)
			page.add_child(kpi_row)
			_kpi_card(kpi_row, "Reputation", "%d / 100" % d.rep, UI.ACCENT)
			if hired:
				_kpi_card(kpi_row, "League Position", "#%d" % (career.standings().find(int(d.club)) + 1), UI.GOLD)
				_kpi_card(kpi_row, "Challenge", "Done" if d.worked and (day + 1) % 7 == 0 else "Day %d" % (((day + 1) / 7 + 1) * 7 - 1), UI.INFO)
			var waiting: String = "Phone ringing" if d.call else ("Waiting on " + d.application.name if d.application else "%d vacancies available" % d.jobs.size())
			var bottom := HBoxContainer.new()
			bottom.add_theme_constant_override("separation", 12)
			page.add_child(bottom)
			_tile(bottom, "JOB CENTRE", waiting, _go.bind("Jobs"))
			_tile(bottom, "LATEST MESSAGE", str(d.inbox[0]), _go.bind("Inbox"), false, true, UI.INFO)
		"Jobs":
			UI.label(page, "One application at a time. Replies take two days. New vacancies every week.", 13, UI.TEXT_SECONDARY)
			for job in d.jobs:
				var need: int = Career.ROLES[int(job.role)][1]
				var note := "Needs %d reputation" % need if d.rep < need else "%d%% chance" % career.chance(job)
				_tile(page, "%s  •  EA FC %d  •  %s" % [job.file.trim_suffix(".json").trim_suffix("_eafc26").capitalize(), job.rating, note], "%s  —  %s" % [Career.ROLES[int(job.role)][0], job.name], func(): career.apply(job); _desk(), false, d.rep >= need and not d.application).custom_minimum_size.y = 74
		"Inbox":
			for message in d.inbox:
				var msg_card := PanelContainer.new()
				msg_card.add_theme_stylebox_override("panel", UI.box(UI.BG_CARD, 14, 10, 10, UI.BORDER_SUBTLE, 1))
				page.add_child(msg_card)
				UI.label(msg_card, str(message), 13, UI.TEXT_PRIMARY)
		"Squad":
			_table(page, ["Player", "Pos", "Age", "EA FC OVR"], club.players.map(func(p): return [p.name, p.position, "-" if p.get("age") == null else int(p.age), int(p.overall)]))
		"League":
			_table(page, ["Club", "P", "W", "D", "L", "GD", "Pts"], career.standings().map(func(i):
				var t: Dictionary = d.table[i]
				return [career.clubs[i].name, int(t.p), int(t.w), int(t.d), int(t.l), int(t.gf - t.ga), int(t.pts)]))
		"Lineup":
			var lhead := HBoxContainer.new()
			lhead.add_theme_constant_override("separation", 10)
			page.add_child(lhead)
			UI.label(lhead, "TEAM SHEET & TACTICS", 20, UI.ACCENT, true)
			var senior := career.role() == "Manager"
			var store: Dictionary = d if senior else y
			var squad: Array = club.players if senior else y.players.filter(A.available).map(func(p): return {"name": p.name, "position": p.pos, "overall": p.ability})
			var forms: Array = A.FORMATIONS.keys()
			var picked_label := UI.pill(lhead, "%d / 11" % (11 - store.xi.count("")), UI.BG_CARD_HOVER, UI.ACCENT_BRIGHT, 11)
			picked_label.size_flags_horizontal = Control.SIZE_SHRINK_END
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			page.add_child(row)
			_button(row, "Formation: " + store.formation, func(): store.formation = forms[(forms.find(store.formation) + 1) % 3]; store.slots = Career.Tactics.slots(store.formation); done.call())
			var mentality: Dictionary = d if senior else y
			_button(row, "Mentality: " + Career.MENTALITY[int(mentality.mentality)], func(): mentality.mentality = (int(mentality.mentality) + 1) % 3; done.call())
			if not senior:
				_button(row, "Style: " + A.STYLES[int(y.style)], func(): y.style = (int(y.style) + 1) % 3; done.call())
			_button(row, "Clear XI", func(): store.xi.fill(""); done.call())
			var board := Lineup.new()
			board.setup(store, squad, UI.club_color(str(club.name)))
			board.custom_minimum_size.y = 330
			board.changed.connect(func():
				A.sync(y)
				done.call(), CONNECT_DEFERRED)
			page.add_child(board)
		"Academy":
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			page.add_child(row)
			UI.label(row, "TRAINING FOCUS", 12, UI.TEXT_MUTED, true)
			for i in 3:
				_button(row, A.FOCUS[i], func(): y.focus = i; done.call(), int(y.focus) != i)
			_table(page, ["Player", "Pos", "Age", "Ability", "Potential", "Fitness", "Status"], y.players.map(func(p):
				var status := "Injured %dd" % p.injury if p.injury > 0 else ("Loan %dd" % p.loan if p.loan > 0 else ("Starting" if p.start else "Bench"))
				return [p.name, p.pos, int(p.age), int(p.ability), "%d-%d" % [p.potential - 3, p.potential + 3], int(p.fitness), status]))
		"Player":
			picked = clampi(picked, 0, y.players.size() - 1)
			var choose := OptionButton.new()
			for p in y.players:
				choose.add_item("%s (%s, %d)" % [p.name, p.pos, p.ability])
			choose.selected = picked
			choose.item_selected.connect(func(i): picked = i; _desk(), CONNECT_DEFERRED)
			page.add_child(choose)
			var p: Dictionary = y.players[picked]
			var p_card := PanelContainer.new()
			p_card.add_theme_stylebox_override("panel", UI.accent_card_style(UI.BG_CARD, UI.ACCENT, "top", 3, 12, 16))
			page.add_child(p_card)
			var p_col := VBoxContainer.new()
			p_col.add_theme_constant_override("separation", 8)
			p_card.add_child(p_col)
			UI.label(p_col, "%s  •  %s  •  Ability %d" % [p.name, p.pos, p.ability], 20, UI.TEXT_PRIMARY, true)
			UI.label(p_col, "Contract %d season(s)  •  Fitness %d  •  Apps %d  •  Goals %d" % [p.contract, p.fitness, p.apps, p.goals], 13, UI.TEXT_SECONDARY)
			var acts := HFlowContainer.new()
			acts.add_theme_constant_override("h_separation", 8)
			p_col.add_child(acts)
			_button(acts, "Plan: " + A.PLANS[int(p.plan)], func(): p.plan = (int(p.plan) + 1) % 3; done.call())
			_button(acts, "Extend Contract (£500)", func(): y.budget -= 500; p.contract += 1; A.note(p, day, "Extended contract"); done.call(), y.budget >= 500 and p.contract < 3)
			_button(acts, "Loan (8 weeks)", func(): p.loan = 56; A.note(p, day, "Sent on loan"); done.call(), A.available(p) and p.age >= 16)
			_button(acts, "Promote to First Team", func(): career.promote_youth(p); _desk(), A.available(p) and p.age >= 16 and p.ability >= 55)
			UI.label(p_col, "HISTORY\n" + "\n".join(p.history), 12, UI.TEXT_SECONDARY)
		"Scouting":
			UI.label(page, "Budget £%d  •  Reports out %d/2  •  On trial %d" % [y.budget, y.scouting.size(), y.trials.size()], 13, UI.TEXT_SECONDARY)
			for i in 3:
				var r: Array = A.REGIONS[i]
				_button(page, "%s scouting  —  £%d, %d days" % r, func(): A.scout(y, day, i); done.call(), y.scouting.size() < 2 and y.budget >= r[1])
			for i in y.found.size():
				var p: Dictionary = y.found[i]
				_button(page, "Trial %s, %s, age %d, ability %d (£350)" % [p.name, p.pos, p.age, p.ability], func(): A.trial(y, day, i); done.call(), y.budget >= 350 and y.players.size() + y.trials.size() < A.CAP)
		"Reports":
			for report in y.reports:
				var rcard := PanelContainer.new()
				rcard.add_theme_stylebox_override("panel", UI.box(UI.BG_CARD, 14, 10, 10, UI.BORDER_SUBTLE, 1))
				page.add_child(rcard)
				UI.label(rcard, "\n".join(report), 13, UI.TEXT_PRIMARY)
		"U18 League":
			var order := range(8)
			order.sort_custom(func(a, b): return y.table[a].pts * 1000 + y.table[a].gd > y.table[b].pts * 1000 + y.table[b].gd)
			_table(page, ["Club", "P", "GD", "Pts"], order.map(func(i): return [career.youth_team(i), int(y.table[i].p), int(y.table[i].gd), int(y.table[i].pts)]))

func _insight() -> void:
	_clear()
	var ask: Dictionary = career.data.insight
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.accent_card_style(UI.BG_CARD, UI.GOLD, "left", 5, 14, 24))
	body.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	UI.pill(col, "THE MANAGER'S OFFICE", UI.BG_INPUT, UI.GOLD, 11)
	UI.label(col, ask.text, 24, UI.TEXT_PRIMARY, true)
	for i in ask.options.size():
		_button(col, ask.options[i], func(): career.Events.answer(career, i); _desk())
	_button(col, "Not now", _desk)

func _minigame() -> void:
	if not career.work():
		return
	_clear()
	var game := Minigame.new()
	game.id = Minigame.pick(career.role(), career.data.get("last_game", ""))
	career.data.last_game = game.id
	career.save()
	game.sound.connect(play)
	game.finished.connect(func(amount):
		career.Events.task(career, amount)
		_desk(), CONNECT_DEFERRED)
	body.add_child(game)

func _match() -> void:
	_clear()
	if bool(career.data.live.get("engine_match", false)):
		var view := EngineMatchView.new()
		view.live = career.data.live
		view.sound.connect(play)
		var on_finished := func() -> void:
			var result: Dictionary = view.simulation.result()
			var match_data: Dictionary = view.match_stats()
			career.complete_live_match(int(result.get("home_goals", 0)), int(result.get("away_goals", 0)), result.get("goal_scorers", []), result.get("substitution_log", []))
			_show_career_dashboard(match_data)
		view.finished.connect(on_finished, CONNECT_DEFERRED)
		body.add_child(view)
	else:
		var view := MatchView.new()
		view.live = career.data.live
		view.sound.connect(play)
		view.finished.connect(_desk, CONNECT_DEFERRED)
		body.add_child(view)

func _show_career_dashboard(match_data: Dictionary) -> void:
	page_name = "Full Time"
	_clear()
	var dash := PostMatchDashboard.new()
	dash.stats = match_data
	dash.actions = [{"id": "continue", "label": "CONTINUE CAREER  ▶", "primary": true}]
	dash.action_triggered.connect(func(_id): play("click"); _desk(), CONNECT_DEFERRED)
	body.add_child(dash)

func phone_call() -> void:
	visible = true
	window.visible = true
	_clear()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	var job: Dictionary = career.data.application
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.accent_card_style(UI.BG_CARD, UI.ACCENT, "top", 4, 14, 24))
	body.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	UI.pill(col, "INCOMING CALL  •  %s" % job.name, UI.BG_INPUT, UI.ACCENT_BRIGHT, 11)
	UI.label(col, "\"%s? We read your application, and we would like you as our new %s.\"" % [career.data.name, Career.ROLES[int(job.role)][0]], 26, UI.TEXT_PRIMARY, true)
	var accept := _button(col, "\"Thank you. I accept.\"", func(): career.accept_job(); play("soft_chime"); page_name = "Central"; _desk())
	UI.style_primary_button(accept)
	_button(col, "\"Sorry, I have to decline.\"", func(): career.decline_job(); page_name = "Central"; _desk())

func _table(page: VBoxContainer, titles: Array, rows: Array) -> void:
	var tree := Tree.new()
	tree.columns = titles.size()
	tree.hide_root = true
	tree.column_titles_visible = true
	tree.custom_minimum_size.y = 390
	for i in titles.size():
		tree.set_column_title(i, titles[i])
		tree.set_column_expand_ratio(i, 4 if i == 0 else 1)
	var top := tree.create_item()
	for values in rows:
		var item := tree.create_item(top)
		for i in values.size():
			item.set_text(i, str(values[i]))
			if i:
				item.set_text_alignment(i, HORIZONTAL_ALIGNMENT_CENTER)
			if career.data and int(career.data.club) >= 0 and str(values[0]).begins_with(career.clubs[int(career.data.club)].name):
				item.set_custom_bg_color(i, Color("143a31"))
	page.add_child(tree)

func close_laptop() -> void:
	visible = false
	closed.emit()
