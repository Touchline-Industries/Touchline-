extends VBoxContainer
## Minute-by-minute match replay with commentary and stats.
signal finished
signal sound(name: String)
var live: Dictionary
var minute := 0
var speed := 0.3
var wait := 0.0
var goals := [0, 0]
var shots := [0, 0]
var events := {}
var score := Label.new()
var clock := ProgressBar.new()
var feed := RichTextLabel.new()
var stats := Label.new()
var momentum := ProgressBar.new()

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	for label in [score, stats]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_theme_font_size_override("font_size", 30)
	clock.max_value = 90
	clock.show_percentage = false
	momentum.show_percentage = false
	momentum.value = 50
	feed.size_flags_vertical = SIZE_EXPAND_FILL
	feed.scroll_following = true
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var fast := Button.new()
	fast.text = "Speed x1"
	fast.pressed.connect(func():
		speed = 0.08 if speed > 0.1 else 0.3
		fast.text = "Speed x4" if speed < 0.1 else "Speed x1")
	var skip := Button.new()
	skip.text = "Skip to full time"
	skip.pressed.connect(func():
		while minute < 90:
			_step(true))
	var done := Button.new()
	done.text = "Continue"
	done.pressed.connect(func(): finished.emit())
	for button in [fast, skip, done]:
		row.add_child(button)
	var caption := Label.new()
	caption.text = "Attacking momentum"
	for node in [score, clock, caption, momentum, stats, feed, row]:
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

func _show() -> void:
	score.text = "%s   %d - %d   %s\n%d'" % [live.home, goals[0], goals[1], live.away, minute]
	clock.value = minute
	stats.text = "Shots %d - %d     Possession %d%% - %d%%" % [shots[0], shots[1], live.possession, 100 - int(live.possession)]

func _step(silent := false) -> void:
	minute += 1
	momentum.value = clampf(momentum.value + randf_range(-9, 9) + (live.possession - 50) * 0.08 - (momentum.value - 50) * 0.08, 5, 95)
	if events.has(minute):
		var e: Array = events[minute]
		var goal: bool = e.size() == 3
		if goal:
			goals[int(e[1])] += 1
			momentum.value = 90 if int(e[1]) == 0 else 10
			if not silent:
				sound.emit("goal")
		if goal or e[3]:
			shots[int(e[1])] += 1
		feed.append_text("%s%d'  %s%s\n" % ["[color=#5ee08a][b]" if goal else "", minute, e[2], "[/b][/color]" if goal else ""])
	if minute == 45:
		feed.append_text("Half time\n")
	if minute == 90:
		feed.append_text("Full time\n")
		sound.emit("whistle")
	_show()

func _ready_to_step() -> bool:
	return minute < 90

func _process(delta: float) -> void:
	feed.bbcode_enabled = true
	wait -= delta
	if wait <= 0 and _ready_to_step():
		wait = speed
		_step()
