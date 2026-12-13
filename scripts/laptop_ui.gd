extends CanvasLayer
signal closed
const Career := preload("res://scripts/career.gd")
const Lineup := preload("res://scripts/lineup.gd")
const MatchView := preload("res://scripts/match_view.gd")
var career := Career.new()
var root := PanelContainer.new()
var body: VBoxContainer
var page_name := "Home"
var picked := 0
var audio := {}

func _ready() -> void:
	layer = 3
	for n in ["click", "whistle", "goal", "soft_chime"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/%s.wav" % n)
		player.volume_db = -6
		add_child(player)
		audio[n] = player
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_stylebox("panel", "PanelContainer", _style("0e141b", 20))
	for state in [["normal", "1d2833"], ["hover", "2a3947"], ["pressed", "1f8f57"], ["disabled", "141b22"]]:
		theme.set_stylebox(state[0], "Button", _style(state[1], 10))
		theme.set_stylebox(state[0], "OptionButton", _style(state[1], 10))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_stylebox("normal", "LineEdit", _style("1d2833", 10))
	theme.set_stylebox("panel", "Tree", _style("141c25", 8))
	theme.set_stylebox("panel", "ItemList", _style("141c25", 8))
	theme.set_stylebox("background", "ProgressBar", _style("1d2833", 4))
	theme.set_stylebox("fill", "ProgressBar", _style("1f8f57", 4))
	root.theme = theme
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 30)
	add_child(root)
	visible = false
	_menu()

func play(n: String) -> void:
	audio[n].play()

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
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

func _label(parent: Node, text: String, size := 16, color := "e8eef4") -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(color))
	parent.add_child(label)

func _button(parent: Node, text: String, action: Callable, enabled := true) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = not enabled
	button.pressed.connect(func(): play("click"))
	button.pressed.connect(action)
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
	card.add_theme_stylebox_override("panel", _style("17212b", 14))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var column := VBoxContainer.new()
	card.add_child(column)
	_label(column, title, 13, "8ea0b2")
	_label(column, value, 22)

func _menu() -> void:
	_clear()
	_label(body, "TOUCHLINE", 40, "3ddc84")
	var form := _column(body)
	var manager := LineEdit.new()
	manager.placeholder_text = "Your name"
	form.add_child(manager)
	var leagues := OptionButton.new()
	var clubs := OptionButton.new()
	var files := Career.league_files()
	for f in files:
		leagues.add_item(f.trim_suffix(".json").trim_suffix("_eafc26").capitalize())
	var fill := func(i: int) -> void:
		clubs.clear()
		for c in Career.load_clubs(files[i]):
			clubs.add_item(c.name)
	leagues.item_selected.connect(fill)
	fill.call(0)
	form.add_child(leagues)
	form.add_child(clubs)
	for n in range(1, 4):
		var row := HBoxContainer.new()
		form.add_child(row)
		var used := FileAccess.file_exists(Career.path(n))
		_button(row, "Continue slot %d" % n, func():
			if career.load_slot(n):
				page_name = "Home"
				_desk(), used)
		var armed := [not used]
		var start := _button(row, "New career in slot %d" % n, func(): pass)
		start.pressed.connect(func():
			if not armed[0]:
				armed[0] = true
				start.text = "Click again to overwrite slot %d" % n
				return
			var who := manager.text.strip_edges()
			career.start(n, who if who else "Manager", files[leagues.selected], clubs.selected)
			page_name = "Home"
			_desk())
	_button(body, "Close laptop (Esc)", close_laptop)

func _go(n: String) -> void:
	page_name = n
	_desk()

func _desk() -> void:
	_clear()
	var d: Dictionary = career.data
	var club: Dictionary = career.clubs[int(d.club)]
	_label(body, club.name, 26)
	_label(body, "%s  •  %s  •  Season %d, day %d" % [d.name, career.role(), d.season, d.day], 14, "8ea0b2")
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	body.add_child(split)
	var nav := VBoxContainer.new()
	nav.custom_minimum_size.x = 150
	split.add_child(nav)
	var names := ["Home", "Inbox", "Squad", "League", "Career"]
	if int(d.role) >= 1:
		names += ["Lineup", "Academy", "Player", "Scouting", "Reports", "U18 League"]
	if career.role() == "Manager" and not "Lineup" in names:
		names.append("Lineup")
	for n in names:
		var item := _button(nav, n, _go.bind(n), n != page_name)
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if n == page_name:
			item.add_theme_stylebox_override("disabled", _style("1f8f57", 10))
			item.add_theme_color_override("font_disabled_color", Color.WHITE)
	var page := _column(split)
	var y: Dictionary = d.youth
	var A := Career.Academy
	var day := int(d.day)
	var done := func(): career.save(); _desk()
	match page_name:
		"Home":
			var cards := HBoxContainer.new()
			page.add_child(cards)
			_card(cards, "REPUTATION", "%d / 100" % d.rep)
			_card(cards, "LEAGUE POSITION", "%d" % (career.standings().find(int(d.club)) + 1))
			_card(cards, "NEXT MATCH DAY", "Day %d" % ((day / 7 + 1) * 7))
			var task: String = Career.TASKS[career.role()]
			_button(page, "Task done for today" if d.worked else task + "  (+3 reputation)", func(): career.work(); play("soft_chime"); _desk(), not d.worked)
			var blocked := career.needs_lineup()
			_button(page, "Pick your XI before match day" if blocked else "Continue to next day  ▶", func():
				career.advance()
				if d.live:
					_match()
				else:
					_desk(), not blocked)
			_label(page, d.inbox[0], 14, "8ea0b2")
		"Inbox":
			for message in d.inbox:
				_label(page, message)
		"Squad":
			_table(page, ["Player", "Pos", "Age", "OVR"], club.players.map(func(p): return [p.name, p.position, "-" if p.get("age") == null else int(p.age), int(p.overall)]))
		"League":
			_table(page, ["Club", "P", "W", "D", "L", "GD", "Pts"], career.standings().map(func(i):
				var t: Dictionary = d.table[i]
				return [career.clubs[i].name, int(t.p), int(t.w), int(t.d), int(t.l), int(t.gf - t.ga), int(t.pts)]))
		"Career":
			for i in Career.ROLES.size():
				_label(page, "%s  •  reputation %d%s" % [Career.ROLES[i][0], Career.ROLES[i][1], "  (you)" if i == int(d.role) else ""])
			var waiting: bool = d.application or d.call
			_button(page, "Waiting for their call" if waiting else "Apply for the next job", func(): career.apply(); _desk(), career.can_apply() and not waiting)
		"Lineup":
			var senior := career.role() == "Manager"
			var store: Dictionary = d if senior else y
			var squad: Array = club.players if senior else y.players.filter(A.available).map(func(p): return {"name": p.name, "position": p.pos, "overall": p.ability})
			var forms: Array = A.FORMATIONS.keys()
			var row := HBoxContainer.new()
			page.add_child(row)
			_button(row, "Formation " + store.formation, func(): store.formation = forms[(forms.find(store.formation) + 1) % 3]; done.call())
			var mentality: Dictionary = d if senior else y
			_button(row, Career.MENTALITY[int(mentality.mentality)], func(): mentality.mentality = (int(mentality.mentality) + 1) % 3; done.call())
			if not senior:
				_button(row, A.STYLES[int(y.style)] + " style", func(): y.style = (int(y.style) + 1) % 3; done.call())
			_button(row, "Clear", func(): store.xi.fill(""); done.call())
			var picked_label := Label.new()
			picked_label.text = "%d / 11 picked" % (11 - store.xi.count(""))
			row.add_child(picked_label)
			var board := Lineup.new()
			board.setup(store.formation, store.xi, squad)
			board.custom_minimum_size.y = 390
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
	var bottom := HBoxContainer.new()
	body.add_child(bottom)
	_button(bottom, "Main menu", _menu)
	_button(bottom, "Close laptop (Esc)", close_laptop)

func _match() -> void:
	_clear()
	var view := MatchView.new()
	view.live = career.data.live
	view.sound.connect(play)
	view.finished.connect(_desk, CONNECT_DEFERRED)
	body.add_child(view)

func phone_call() -> void:
	visible = true
	_clear()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	var next: String = Career.ROLES[int(career.data.role) + 1][0]
	_label(body, "Incoming call: club secretary", 14, "8ea0b2")
	_label(body, "\"%s? Good news. We read your application, and the job is yours. We would like you as our new %s.\"" % [career.data.name, next], 24)
	_button(body, "\"Thank you. I accept.\"", func(): career.accept_job(); play("soft_chime"); page_name = "Home"; _desk())

func _table(page: VBoxContainer, titles: Array, rows: Array) -> void:
	var tree := Tree.new()
	tree.columns = titles.size()
	tree.hide_root = true
	tree.column_titles_visible = true
	tree.custom_minimum_size.y = 430
	for i in titles.size():
		tree.set_column_title(i, titles[i])
		tree.set_column_expand_ratio(i, 4 if i == 0 else 1)
	var top := tree.create_item()
	for values in rows:
		var item := tree.create_item(top)
		for i in values.size():
			item.set_text(i, str(values[i]))
	page.add_child(tree)

func close_laptop() -> void:
	visible = false
	closed.emit()
