extends Control
## Procedural 2D football pitch canvas rendered vertically (attacking upwards).
## Used as the backdrop for tactical lineup selection and formation presentation.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func _draw() -> void:
	var pad := Vector2(14.0, 14.0)
	var area := size - pad * 2.0
	if area.x <= 40.0 or area.y <= 40.0:
		return
	var outer := Rect2(Vector2.ZERO, size)
	draw_rect(outer, Color("0d1c16"))
	var pitch_rect := Rect2(pad, area)
	draw_rect(pitch_rect, Color("195838"))
	# Mowed turf stripes
	var stripes := 10
	var stripe_h := area.y / float(stripes)
	for i in stripes:
		if i % 2 == 0:
			draw_rect(Rect2(pad.x, pad.y + stripe_h * float(i), area.x, stripe_h + 0.5), Color(1, 1, 1, 0.045))
	# Crisp pitch markings
	var line := Color(0.92, 0.97, 0.94, 0.55)
	var soft := Color(0.92, 0.97, 0.94, 0.35)
	draw_rect(pitch_rect, line, false, 2.0)
	var mid_y := pad.y + area.y * 0.5
	var mid_x := pad.x + area.x * 0.5
	draw_line(Vector2(pad.x, mid_y), Vector2(pad.x + area.x, mid_y), line, 2.0)
	var circle_r := minf(area.x, area.y) * 0.145
	draw_arc(Vector2(mid_x, mid_y), circle_r, 0.0, TAU, 48, line, 2.0)
	draw_circle(Vector2(mid_x, mid_y), 3.5, line)
	# Penalty boxes (top attacking goal & bottom own goal)
	var box_w := area.x * 0.58
	var box_h := area.y * 0.165
	var six_w := area.x * 0.28
	var six_h := area.y * 0.062
	var goal_w := area.x * 0.13
	# Top box
	draw_rect(Rect2(mid_x - box_w * 0.5, pad.y, box_w, box_h), line, false, 2.0)
	draw_rect(Rect2(mid_x - six_w * 0.5, pad.y, six_w, six_h), soft, false, 1.5)
	draw_circle(Vector2(mid_x, pad.y + box_h * 0.68), 2.5, line)
	draw_rect(Rect2(mid_x - goal_w * 0.5, pad.y - 5.0, goal_w, 5.0), Color(0.95, 0.98, 0.96, 0.72), false, 2.0)
	# Bottom box
	draw_rect(Rect2(mid_x - box_w * 0.5, pad.y + area.y - box_h, box_w, box_h), line, false, 2.0)
	draw_rect(Rect2(mid_x - six_w * 0.5, pad.y + area.y - six_h, six_w, six_h), soft, false, 1.5)
	draw_circle(Vector2(mid_x, pad.y + area.y - box_h * 0.68), 2.5, line)
	draw_rect(Rect2(mid_x - goal_w * 0.5, pad.y + area.y, goal_w, 5.0), Color(0.95, 0.98, 0.96, 0.72), false, 2.0)
	# Corner arcs
	var cr := 10.0
	draw_arc(Vector2(pad.x, pad.y), cr, 0.0, PI * 0.5, 12, soft, 1.5)
	draw_arc(Vector2(pad.x + area.x, pad.y), cr, PI * 0.5, PI, 12, soft, 1.5)
	draw_arc(Vector2(pad.x, pad.y + area.y), cr, -PI * 0.5, 0.0, 12, soft, 1.5)
	draw_arc(Vector2(pad.x + area.x, pad.y + area.y), cr, PI, PI * 1.5, 12, soft, 1.5)
