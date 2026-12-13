extends VBoxContainer
## Minute-by-minute match replay with commentary and stats.
signal finished
signal sound(name: String)
var live: Dictionary
var minute := 0
var speed := 0.65
const Pitch := preload("res://scripts/pitch.gd")
var pitch := Pitch.new()
var pending := []
var wait := 0.0
var goals := [0, 0]
var shots := [0, 0]
var events := {}
var score := Label.new()
var clock := ProgressBar.new()
var feed := RichTextLabel.new()
var stats := Label.new()
var momentum := ProgressBar.new()

func _font(path: String) -> Font:
	return load(path) as Font if ResourceLoader.exists(path) else ThemeDB.fallback_font

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	for label in [score, stats]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_theme_font_override("font", _font("res://assets/BarlowCondensed-Bold.ttf"))
	score.add_theme_font_size_override("font_size", 38)
	clock.max_value = 90
	clock.show_percentage = false
	clock.custom_minimum_size.y = 6
	feed.bbcode_enabled = true
	feed.scroll_following = true
	feed.custom_minimum_size.x = 290
	feed.add_theme_font_size_override("normal_font_size", 15)
	pitch.setup(live.get("teams", []))
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 14)
	middle.add_child(pitch)
	middle.add_child(feed)
	pitch.shot_done.connect(_reveal)
	pitch.restart_started.connect(_restart_commentary)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var fast := Button.new()
	fast.text = "Speed x1"
	fast.pressed.connect(func():
		speed = 0.16 if speed > 0.2 else 0.65
		pitch.pace = 2.5 if speed < 0.2 else 1.0
		fast.text = "Speed x4" if speed < 0.2 else "Speed x1")
	var skip := Button.new()
	skip.text = "Skip to full time"
	skip.pressed.connect(func():
		pitch.shooting = -1.0
		_reveal()
		while minute < 90:
			_step(true))
	var done := Button.new()
	done.text = "Continue"
	done.pressed.connect(func(): finished.emit())
	for button in [fast, skip, done]:
		row.add_child(button)
	for node in [score, clock, middle, stats, row]:
		add_child(node)
	# Goals are fixed by the result; other moments add colour.
	for e in live.events:
		events[int(e[0])] = e
	var names := [live.home, live.away]
	for m in range(2, 90):
		if not events.has(m) and randf() < 0.22:
			var side := randi() % 2
			var kind: int = [0, 0, 0, 1, 1, 1, 2, 2, 3].pick_random()
			events[m] = [m, side, ["%s shoot just wide.", "Great save! %s are denied.", "Corner to %s.", "Yellow card for a %s player."][kind] % names[side], kind < 2]
	sound.emit("whistle")
	_show()

func _restart_commentary(kind: String, team: int) -> void:
	var team_name: String = live.home if team == 0 else live.away
	feed.append_text("[color=#fff0a6]%s — %s[/color]\\n" % [team_name, kind])

func _show() -> void:
	score.text = "%s   %d - %d   %s   |   %d'" % [live.home, goals[0], goals[1], live.away, minute]
	clock.value = minute
	stats.text = "Shots  %d - %d          Possession  %d%% - %d%%" % [shots[0], shots[1], live.possession, 100 - int(live.possession)]

func _step(silent := false) -> void:
	minute += 1
	if events.has(minute):
		pending = events[minute]
		var shot: bool = pending.size() == 3 or pending[3]
		if shot and not silent:
			pitch.shoot(int(pending[1]), pending.size() == 3)
		else:
			_reveal(silent)
	if minute == 45:
		feed.append_text("Half time\n")
	_show()
	if minute == 90 and pending.is_empty():
		_full_time()

# Score and commentary appear when the ball arrives.
func _reveal(silent := false) -> void:
	if pending.is_empty():
		return
	var e := pending
	pending = []
	var goal: bool = e.size() == 3
	if goal:
		goals[int(e[1])] += 1
		if not silent:
			sound.emit("goal")
	if goal or e[3]:
		shots[int(e[1])] += 1
	feed.append_text("%s%d'  %s%s\n" % ["[color=#5ef2d6]" if goal else "", e[0], e[2], "[/color]" if goal else ""])
	_show()
	if minute == 90:
		_full_time()

func _full_time() -> void:
	feed.append_text("Full time\n")
	sound.emit("whistle")
	set_process(false)

func _process(delta: float) -> void:
	if minute >= 90 or not pending.is_empty():
		return
	wait -= delta
	if wait <= 0:
		wait = speed
		_step()
