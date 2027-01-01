extends Control
## The Atlas map tree: a radial field of carved stones, drawn from Atlas.STONES.
## Real taps pick the nearest stone (the field); flat 88px Buttons on top (added by
## hud.gd, mouse_filter IGNORE) are the UI test's targets and the size check.
## Positions come from Atlas.STONES[id].at = Vector2(ring, angle), 0 = up, clockwise.

const Look = preload("res://scripts/look.gd")
const Atlas = preload("res://scripts/atlas.gd")

const STEP := 84.0
const MID := Vector2(300, 300)
const RADIUS := {"small": 22.0, "notable": 34.0, "start": 26.0}
const PICK := 48.0

signal chosen(id: String)

var main
var hud
var picked := "root"

func _ready() -> void:
	custom_minimum_size = Vector2(600, 600)
	focus_mode = FOCUS_ALL
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND

func spot(id: String) -> Vector2:
	var st: Dictionary = Atlas.STONES[id]
	var a := deg_to_rad(st.at.y)
	return MID + Vector2(sin(a), -cos(a)) * (st.at.x * STEP)

func _radius(id: String) -> float:
	if Atlas.STONES[id].notable:
		return RADIUS["notable"]
	if id == Atlas.START:
		return RADIUS["start"]
	return RADIUS["small"]

func _available(id: String) -> bool:
	if id in main.atlas_tree:
		return false
	if main.atlas_points() - main.atlas_tree.size() <= 0:
		return false
	return Atlas.valid(main.atlas_tree + [id])

func _tap(p: Vector2) -> void:
	var best := ""
	var d := PICK
	for id in Atlas.STONES:
		var dd: float = spot(id).distance_to(p) - _radius(id) * 0.5
		if dd < d:
			d = dd
			best = id
	if best == "":
		return
	picked = best
	queue_redraw()
	if main.audio:
		main.audio.play("tap")
	chosen.emit(best)

func _draw() -> void:
	var taken: Array = main.atlas_tree
	for e in Atlas.EDGES:
		var a: bool = e[0] in taken
		var b: bool = e[1] in taken
		var col := Look.CANDLE if a and b else (Look.BONE if a or b else Look.SEAM)
		draw_line(spot(e[0]), spot(e[1]), Look.EDGE, 12.0)
		draw_line(spot(e[0]), spot(e[1]), col, 5.0 if a and b else 3.0)
	for id in Atlas.STONES:
		var p := spot(id)
		var r := _radius(id)
		var on: bool = id in taken
		var open: bool = _available(id)
		var face := Look.CANDLE if on else (Look.STONE_LIT if open else Look.STONE)
		if Atlas.STONES[id].notable:
			var pts := PackedVector2Array()
			var rim := PackedVector2Array()
			for i in 8:
				var d := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
				pts.append(p + d * r)
				rim.append(p + d * (r + 3.0))
			draw_colored_polygon(rim, Look.EDGE)
			draw_colored_polygon(pts, face)
		else:
			draw_circle(p, r + 3.0, Look.EDGE)
			draw_circle(p, r, face)
		var icon: String = Atlas.STONES[id].icon
		if icon != "":
			var half := r * 0.62
			var tint := Color("2a1c06") if on else (Look.BONE if open else Color("8a877f"))
			draw_texture_rect(hud._icon(icon), Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0), false, tint)
		else:
			draw_circle(p, r * 0.35, Look.NIGHT if on else Look.SEAM)
		if id == picked:
			draw_arc(p, r + 11.0, 0, TAU, 40, Look.BONE, 3.0)
		var from := p + Vector2(-120, r + 20)
		draw_string_outline(Look.title, from, Atlas.STONES[id].name, HORIZONTAL_ALIGNMENT_CENTER, 240, 14, 4, Look.NIGHT)
		draw_string(Look.title, from, Atlas.STONES[id].name, HORIZONTAL_ALIGNMENT_CENTER, 240, 14, Look.BONE)

func _gui_input(ev: InputEvent) -> void:
	# Touches arrive as an emulated mouse, so one path covers both.
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		_tap(ev.position)