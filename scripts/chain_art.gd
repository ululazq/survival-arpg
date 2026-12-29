extends Control
## A row of small sockets on a chain: what a piece of equipment holds beside its first skill.
## A filled socket shows its icon, a dim one does nothing now, an empty one is a hole, a closed one is only a dot.

const Look = preload("res://scripts/look.gd")
const STEP := 29.0

var sockets: Array = [] # [icon or null, works, open, is a skill]

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 26.0

func _draw() -> void:
	var y := size.y * 0.5
	var last := 0
	for i in sockets.size():
		if sockets[i][2]:
			last = i
	draw_line(Vector2(0, y), Vector2(13.0 + STEP * last, y), Look.EDGE, 7.0)
	draw_line(Vector2(0, y), Vector2(13.0 + STEP * last, y), Look.CHAIN, 3.0)
	for i in sockets.size():
		var c := Vector2(13.0 + STEP * i, y)
		if not sockets[i][2]:
			draw_circle(c, 3.5, Look.SEAM)
			continue
		if sockets[i][3]:
			# Another skill in the same piece keeps the eight sides it has everywhere.
			draw_colored_polygon(Look.outline("skill", c, 14.0), Look.CHAIN)
			draw_colored_polygon(Look.outline("skill", c, 11.5), Color("30333e"))
		else:
			draw_circle(c, 12.5, Look.CHAIN)
			draw_circle(c, 10.5, Color("0d0e12"))
		if sockets[i][0] != null:
			draw_texture_rect(sockets[i][0], Rect2(c - Vector2(8, 8), Vector2(16, 16)), false, Look.BONE if sockets[i][1] else Look.SEAM)
