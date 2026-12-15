extends CanvasLayer
signal closed
const Minigame := preload("res://scripts/minigame.gd")
const Career := preload("res://scripts/career.gd")
const Lineup := preload("res://scripts/lineup.gd")
const MatchView := preload("res://scripts/match_view.gd")
const EngineMatchView := preload("res://scripts/match/engine_match_view.gd")
var career := Career.new()
var root := PanelContainer.new()
var body: VBoxContainer
var page_name := "Central"
var picked := 0
var audio := {}
var window: VBoxContainer
var title_bar := Label.new()
var clock := Label.new()

func _ready() -> void:
	layer = 3
	for n in ["click", "whistle", "goal", "soft_chime"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/%s.wav" % n)
		player.volume_db = -6
		add_child(player)
		audio[n] = player
	var theme := Theme.new()
	theme.default_font = _font("res://assets/Barlow-Medium.ttf")
	theme.default_font_size = 15
	theme.set_stylebox("panel", "PanelContainer", _style("1a0f2e", 18))
	for state in [["normal", "2e1c4d"], ["hover", "402a68"], ["pressed", "55388a"], ["disabled", "22143c"]]:
		theme.set_stylebox(state[0], "Button", _style(state[1], 10))
		theme.set_stylebox(state[0], "OptionButton", _style(state[1], 10))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_stylebox("normal", "LineEdit", _style("2e1c4d", 12))
	theme.set_stylebox("panel", "Tree", _style("22143c", 10))
	theme.set_stylebox("panel", "ItemList", _style("22143c", 10))
	for part in ["title_button_normal", "title_button_hover", "title_button_pressed"]:
		theme.set_stylebox(part, "Tree", _style("2e1c4d", 6))
	theme.set_constant("v_separation", "Tree", 9)
	theme.set_stylebox("background", "ProgressBar", _style("2e1c4d", 2))
	theme.set_stylebox("fill", "ProgressBar", _style("5ef2d6", 2))
	_computer(theme)
	visible = false
	_menu()

# The laptop: bezel, wallpaper, desktop icons, an app window and a taskbar.
func _computer(theme: Theme) -> void:
	var bezel := PanelContainer.new()
	bezel.theme = theme
	var frame := _style("08070c", 14)
	frame.set_corner_radius_all(22)
	frame.set_border_width_all(2)
	frame.border_color = Color("3a3448")
	bezel.add_theme_stylebox_override("panel", frame)
	bezel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bezel)
	var paper := Gradient.new()
	paper.colors = PackedColorArray([Color("2a1157"), Color("7a2fb5"), Color("1a8c93")])
	paper.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = paper
	texture.fill_to = Vector2(1, 1)
	var wallpaper := TextureRect.new()
	wallpaper.texture = texture
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bezel.add_child(wallpaper)
	var screen := VBoxContainer.new()
	screen.add_theme_constant_override("separation", 0)
	bezel.add_child(screen)
	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 9)
	screen.add_child(margin)
	var desk := HBoxContainer.new()
	desk.add_theme_constant_override("separation", 10)
	margin.add_child(desk)
	var icons := VBoxContainer.new()
	icons.add_theme_constant_override("separation", 14)
	desk.add_child(icons)
	for app in [["⌂", "Career", "Central"], ["✉", "Mail", "Inbox"], ["★", "Jobs", "Jobs"]]:
		var icon := _button(icons, "%s\n%s" % [app[0], app[1]], func():
			window.visible = true
			if career.data:
				_go(app[2]))
		icon.custom_minimum_size = Vector2(72, 72)
	window = VBoxContainer.new()
	window.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	window.add_theme_constant_override("separation", 0)
	desk.add_child(window)
	var bar := PanelContainer.new()
	var top := _style("4b2a85", 6)
	top.corner_radius_bottom_left = 0
	top.corner_radius_bottom_right = 0
	bar.add_theme_stylebox_override("panel", top)
	window.add_child(bar)
	var bar_row := HBoxContainer.new()
	bar.add_child(bar_row)
	title_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_row.add_child(title_bar)
	_button(bar_row, " — ", func(): window.visible = false)
	_button(bar_row, " ✕ ", close_laptop)
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	window.add_child(root)
	var taskbar := PanelContainer.new()
	taskbar.add_theme_stylebox_override("panel", _style("140a26", 5))
	screen.add_child(taskbar)
	var tasks := HBoxContainer.new()
	taskbar.add_child(tasks)
	_button(tasks, "⏻ Shut lid", close_laptop)
	_button(tasks, "Touchline Manager", func(): window.visible = not window.visible)
	_button(tasks, "Main menu", func():
		window.visible = true
		_menu())
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tasks.add_child(gap)
	tasks.add_child(clock)

func _process(_delta: float) -> void:
	var now := Time.get_time_dict_from_system()
	clock.text = "%02d:%02d   " % [now.hour, now.minute]
	title_bar.text = "  Touchline Manager  —  " + (page_name if career.data else "Welcome")

func play(n: String) -> void:
	audio[n].play()

func _font(path: String) -> Font:
	return load(path) as Font if ResourceLoader.exists(path) else ThemeDB.fallback_font

func _style(color: String, pad: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(pad)
	return box

func _clear() -> void:
	if body:
		root.remove_child(body)
		body.queue_free()
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	root.add_child(body)
	body.modulate.a = 0.0
	create_tween().tween_property(body, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _label(parent: Node, text: String, size := 16, color := "e8eef4") -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(color))
	if size >= 22:
		label.add_theme_font_override("font", _font("res://assets/BarlowCondensed-Bold.ttf"))
	parent.add_child(label)

func _button(parent: Node, text: String, action: Callable, enabled := true) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = not enabled
	button.pressed.connect(func(): play("click"))
	button.pressed.connect(action)
	button.mouse_entered.connect(func(): create_tween().tween_property(button, "modulate", Color(1.08, 1.08, 1.08, 1.0), 0.10))
	button.mouse_exited.connect(func(): create_tween().tween_property(button, "modulate", Color.WHITE, 0.12))
	parent.add_child(button)
	return button

func _column(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroll.add_child(column)
	return column

func _card(parent: Node, title: String, value: String) -> void:
	var card := PanelContainer.new()
	var look := _style("28184a", 14)
	look.border_width_top = 3
	look.border_color = Color("5ef2d6")
	card.add_theme_stylebox_override("panel", look)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	card.modulate.a = 0.0
	card.create_tween().tween_property(card, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var column := VBoxContainer.new()
	card.add_child(column)
	_label(column, title, 13, "8ea0b2")
	_label(column, value, 36)

func _menu() -> void:
	_clear()
	_label(body, "TOUCHLINE", 70, "5ef2d6")
	_label(body, "FROM THE KIT ROOM TO THE DUGOUT", 21, "b7a3dd")
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(space)
	var manager := LineEdit.new()
	manager.placeholder_text = "Your name"
	body.add_child(manager)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	var free := 0
	for n in range(1, 4):
		if FileAccess.file_exists(Career.path(n)):
			_tile(row, "CONTINUE", "Career %d" % n, func():
				if career.load_slot(n):
					page_name = "Central"
					_desk())
		elif not free:
			free = n
	var slot := free if free else 1
	var armed := [free > 0]
	var create := _tile(row, "NEW", "CREATE YOUR CAREER", func(): pass, true)
	create.pressed.connect(func():
		if not armed[0]:
			armed[0] = true
			create.text = "ALL SLOTS FULL\nClick again to replace career 1"
			return
		var who := manager.text.strip_edges()
		career.start(slot, who if who else "Manager")
		page_name = "Central"
		_desk())

# Large hub tile, lime when it is the main action.
func _tile(parent: Node, kicker: String, title: String, action: Callable, main := false, enabled := true) -> Button:
	var tile := _button(parent, kicker + "\n" + title, action, enabled)
	tile.custom_minimum_size = Vector2(0, 150 if main else 108)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_stretch_ratio = 1.8 if main else 1.0
	tile.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile.add_theme_font_override("font", _font("res://assets/BarlowCondensed-Bold.ttf"))
	tile.add_theme_font_size_override("font_size", 30 if main else 23)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var look := _style({"normal": "28184a", "hover": "432b72", "pressed": "432b72", "disabled": "1d1133"}[state], 19)
		look.border_width_left = 6
		look.border_color = Color("5ef2d6")
		if main and state != "disabled":
			look.bg_color = Color("5ef2d6") if state == "normal" else Color("a6fbec")
		tile.add_theme_stylebox_override(state, look)
	if main:
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			tile.add_theme_color_override(key, Color("1a0f2e"))
	return tile

func _go(n: String) -> void:
	page_name = n
	_desk()

func _desk() -> void:
	_clear()
	var d: Dictionary = career.data
	var hired := int(d.club) >= 0
	var club: Dictionary = career.clubs[int(d.club)] if hired else {"name": "Free Agent", "players": []}
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	body.add_child(header)
	var badge := Label.new()
	var words: Array = Array(club.name.split(" "))
	words.sort_custom(func(a, b): return a.length() > b.length())
	badge.text = words[0].left(3).to_upper() if hired else "YOU"
	badge.custom_minimum_size = Vector2(58, 58)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var crest := _style(Color.from_hsv(fposmod(club.name.hash() / 997.0, 1.0), .65, .6).to_html(false), 4)
	crest.set_corner_radius_all(32)
	badge.add_theme_stylebox_override("normal", crest)
	badge.add_theme_font_override("font", _font("res://assets/BarlowCondensed-Bold.ttf"))
	badge.add_theme_font_size_override("font_size", 24)
	header.add_child(badge)
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_label(title, club.name.to_upper(), 27)
	_label(title, "%s  •  %s" % [d.name, career.role()], 15, "b7a3dd")
	var date := Label.new()
	date.text = "SEASON %d  •  DAY %d" % [d.season, d.day]
	header.add_child(date)
	var nav := HFlowContainer.new()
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
		item.add_theme_font_override("font", _font("res://assets/BarlowCondensed-Bold.ttf"))
		item.add_theme_font_size_override("font_size", 19)
		var tab := _style("1a0f2e", 8)
		tab.set_corner_radius_all(0)
		tab.border_width_bottom = 4
		tab.border_color = Color("5ef2d6") if n == page_name else Color("2e1c4d")
		item.add_theme_stylebox_override("normal", tab)
		if n != page_name:
			item.add_theme_color_override("font_color", Color("b7a3dd"))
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
			top.add_theme_constant_override("separation", 14)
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
				# Read the current career state after advancing. Do not rely on the
				# dictionary captured when the Central page was first drawn.
				var live_match: Dictionary = career.data.get("live", {})
				if not live_match.is_empty():
					_match()
				else:
					_desk())
			if d.insight:
				_tile(page, "THE MANAGER WANTS YOUR VIEW", "Answer before match day", _insight, true)
			var middle := HBoxContainer.new()
			middle.add_theme_constant_override("separation", 14)
			page.add_child(middle)
			_tile(middle, "REPUTATION", "%d / 100" % d.rep, _go.bind("Jobs"))
			if hired:
				_tile(middle, "LEAGUE", "Position %d" % (career.standings().find(int(d.club)) + 1), _go.bind("League"))
				_tile(middle, "PRE-MATCH CHALLENGE", "Done" if d.worked and (day + 1) % 7 == 0 else "Day %d" % (((day + 1) / 7 + 1) * 7 - 1), func(): pass, false, false)
			var waiting: String = "Phone ringing" if d.call else ("Waiting on " + d.application.name if d.application else "%d vacancies" % d.jobs.size())
			_tile(page, "JOB CENTRE", waiting, _go.bind("Jobs"))
			_tile(page, "LATEST MESSAGE", d.inbox[0], _go.bind("Inbox")).add_theme_font_size_override("font_size", 20)
		"Jobs":
			_label(page, "One application at a time. Replies take two days. New vacancies every week.", 15, "b7a3dd")
			for job in d.jobs:
				var need: int = Career.ROLES[int(job.role)][1]
				var note := "Needs %d reputation" % need if d.rep < need else "%d%% chance" % career.chance(job)
				_tile(page, "%s  •  club rating %d  •  %s" % [job.file.trim_suffix(".json").trim_suffix("_eafc26").capitalize(), job.rating, note], "%s  —  %s" % [Career.ROLES[int(job.role)][0], job.name], func(): career.apply(job); _desk(), false, d.rep >= need and not d.application).custom_minimum_size.y = 84
		"Inbox":
			for message in d.inbox:
				_label(page, message)
		"Squad":
			_table(page, ["Player", "Pos", "Age", "OVR"], club.players.map(func(p): return [p.name, p.position, "-" if p.get("age") == null else int(p.age), int(p.overall)]))
		"League":
			_table(page, ["Club", "P", "W", "D", "L", "GD", "Pts"], career.standings().map(func(i):
				var t: Dictionary = d.table[i]
				return [career.clubs[i].name, int(t.p), int(t.w), int(t.d), int(t.l), int(t.gf - t.ga), int(t.pts)]))
		"Lineup":
			_label(page, "TEAM SHEET & TACTICS", 24, "5ef2d6")
			_label(page, "Set your formation, team instructions and each player's role. Robotic Learning determines how reliably they follow your orders.", 14, "b7a3dd")
			var senior := career.role() == "Manager"
			var store: Dictionary = d if senior else y
			var squad: Array = club.players if senior else y.players.filter(A.available).map(func(p): return {"name": p.name, "position": p.pos, "overall": p.ability})
			var forms: Array = A.FORMATIONS.keys()
			var row := HBoxContainer.new()
			page.add_child(row)
			_button(row, "Formation " + store.formation, func(): store.formation = forms[(forms.find(store.formation) + 1) % 3]; store.slots = Career.Tactics.slots(store.formation); done.call())
			var mentality: Dictionary = d if senior else y
			_button(row, Career.MENTALITY[int(mentality.mentality)], func(): mentality.mentality = (int(mentality.mentality) + 1) % 3; done.call())
			if not senior:
				_button(row, A.STYLES[int(y.style)] + " style", func(): y.style = (int(y.style) + 1) % 3; done.call())
			_button(row, "Clear", func(): store.xi.fill(""); done.call())
			var picked_label := Label.new()
			picked_label.text = "%d / 11 picked" % (11 - store.xi.count(""))
			row.add_child(picked_label)
			var board := Lineup.new()
			board.setup(store, squad)
			board.custom_minimum_size.y = 288
			board.changed.connect(func():
				A.sync(y)
				done.call(), CONNECT_DEFERRED)
			page.add_child(board)
		"Academy":
			var row := HBoxContainer.new()
			page.add_child(row)
			var training := Label.new()
			training.text = "Training:"
			row.add_child(training)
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
			_label(page, "Contract %d season(s)  •  Fitness %d  •  Apps %d  •  Goals %d" % [p.contract, p.fitness, p.apps, p.goals])
			_button(page, "Development plan: " + A.PLANS[int(p.plan)], func(): p.plan = (int(p.plan) + 1) % 3; done.call())
			_button(page, "Extend contract one season (£500)", func(): y.budget -= 500; p.contract += 1; A.note(p, day, "Extended contract"); done.call(), y.budget >= 500 and p.contract < 3)
			_button(page, "Send on loan for 8 weeks", func(): p.loan = 56; A.note(p, day, "Sent on loan"); done.call(), A.available(p) and p.age >= 16)
			_button(page, "Promote to first team (age 16+, ability 55+)", func(): career.promote_youth(p); _desk(), A.available(p) and p.age >= 16 and p.ability >= 55)
			_label(page, "History\n" + "\n".join(p.history))
		"Scouting":
			_label(page, "Budget £%d  •  Reports out %d/2  •  On trial %d" % [y.budget, y.scouting.size(), y.trials.size()])
			for i in 3:
				var r: Array = A.REGIONS[i]
				_button(page, "%s scouting  £%d, %d days" % r, func(): A.scout(y, day, i); done.call(), y.scouting.size() < 2 and y.budget >= r[1])
			for i in y.found.size():
				var p: Dictionary = y.found[i]
				_button(page, "Trial %s, %s, age %d, ability %d (£350)" % [p.name, p.pos, p.age, p.ability], func(): A.trial(y, day, i); done.call(), y.budget >= 350 and y.players.size() + y.trials.size() < A.CAP)
		"Reports":
			for report in y.reports:
				_label(page, "\n".join(report) + "\n")
		"U18 League":
			var order := range(8)
			order.sort_custom(func(a, b): return y.table[a].pts * 1000 + y.table[a].gd > y.table[b].pts * 1000 + y.table[b].gd)
			_table(page, ["Club", "P", "GD", "Pts"], order.map(func(i): return [career.youth_team(i), int(y.table[i].p), int(y.table[i].gd), int(y.table[i].pts)]))
func _insight() -> void:
	_clear()
	var ask: Dictionary = career.data.insight
	_label(body, "THE MANAGER'S OFFICE", 22, "5ef2d6")
	_label(body, ask.text, 28)
	for i in ask.options.size():
		_button(body, ask.options[i], func(): career.Events.answer(career, i); _desk())
	_button(body, "Not now", _desk)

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
			career.complete_live_match(int(result.get("home_goals", 0)), int(result.get("away_goals", 0)), result.get("goal_scorers", []), result.get("substitution_log", []))
			_desk()
		view.finished.connect(on_finished, CONNECT_DEFERRED)
		body.add_child(view)
	else:
		var view := MatchView.new()
		view.live = career.data.live
		view.sound.connect(play)
		view.finished.connect(_desk, CONNECT_DEFERRED)
		body.add_child(view)

func phone_call() -> void:
	visible = true
	window.visible = true
	_clear()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	var job: Dictionary = career.data.application
	_label(body, "INCOMING CALL  •  %s" % job.name, 22, "5ef2d6")
	_label(body, "\"%s? We read your application, and we would like you as our new %s.\"" % [career.data.name, Career.ROLES[int(job.role)][0]], 30)
	_button(body, "\"Thank you. I accept.\"", func(): career.accept_job(); play("soft_chime"); page_name = "Central"; _desk())
	_button(body, "\"Sorry, I have to decline.\"", func(): career.decline_job(); page_name = "Central"; _desk())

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
				item.set_custom_bg_color(i, Color("1f4f55"))
	page.add_child(tree)

func close_laptop() -> void:
	visible = false
	closed.emit()
