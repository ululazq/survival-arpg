extends Control
## Draws the passive tree as a field of stones. The first tap shows a node, the second takes or refunds it.

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Look = preload("res://scripts/look.gd")
const SQUASH := Vector2(0.9, 0.585) # the tree is a circle, the screen is wide

signal changed
var main
var picked := ""

func _ready() -> void:
	custom_minimum_size = Vector2(900, 660)
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND

func at(id: String) -> Vector2:
	return size * 0.5 - Vector2(0, 12) + Passives.nodes[id].pos * SQUASH

func radius(id: String) -> float:
	return {"small": 13.0, "notable": 19.0, "keystone": 26.0, "start": 17.0}[Passives.nodes[id].kind]

func _pick(id: String) -> void:
	if id == picked:
		main.toggle_node(id)
	else:
		main.audio.play("tap")
	picked = id
	changed.emit()
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var best := ""
		var d := 42.0
		for id in Passives.nodes:
			var dd: float = at(id).distance_to(ev.position)
			if dd < d:
				d = dd
				best = id
		if best != "":
			_pick(best)
	elif ev is InputEventKey and ev.pressed:
		var way := Vector2(float(ev.is_action("ui_right")) - float(ev.is_action("ui_left")), float(ev.is_action("ui_down")) - float(ev.is_action("ui_up")))
		if way != Vector2.ZERO:
			_walk(way)
			accept_event()
		elif ev.is_action("ui_accept") and picked != "":
			_pick(picked)
			accept_event()

## Arrow keys move to the nearest stone in that direction.
func _walk(way: Vector2) -> void:
	if picked == "":
		_pick(Passives.start_of(Data.HEROES[main.hero].sector))
		return
	var best := ""
	var score := INF
	for id in Passives.nodes:
		var to: Vector2 = at(id) - at(picked)
		var along := to.dot(way)
		if along > 4.0:
			var s := to.length() + 2.0 * absf(to.dot(way.orthogonal()))
			if s < score:
				score = s
				best = id
	if best != "":
		_pick(best)

func _draw() -> void:
	var taken: Array = main.build().tree
	var sector: int = Data.HEROES[main.hero].sector
	var start: String = Passives.start_of(sector)
	var owned := func(id): return id in taken or id == start
	for id in Passives.nodes:
		for o in Passives.nodes[id].links:
			if id < o:
				var on: bool = owned.call(id) and owned.call(o)
				draw_line(at(id), at(o), Look.CANDLE if on else Look.SEAM, 5.0 if on else 2.0)
	for id in Passives.nodes:
		var n: Dictionary = Passives.nodes[id]
		var r := radius(id)
		var p := at(id)
		var on: bool = owned.call(id)
		var open: bool = main.points_left() > 0 and Passives.can_take(taken, sector, id)
		var face := Look.CANDLE if on else (Look.STONE_LIT if open else Look.STONE)
		var seam := Look.BONE if on or open else Look.SEAM
		draw_circle(p + Vector2(0, 4), r + 1.0, Look.EDGE)
		if n.kind == "keystone":
			# Keystones are upright gravestones, so they stand out by shape and not only by size.
			var box := Rect2(p - Vector2(r * 0.8, r * 0.3), Vector2(r * 1.6, r * 1.3))
			draw_circle(p - Vector2(0, r * 0.3), r * 0.8 + 2.5, seam)
			draw_rect(box.grow(2.5), seam)
			draw_circle(p - Vector2(0, r * 0.3), r * 0.8, face)
			draw_rect(box, face)
			draw_string(Look.title, p + Vector2(-90, r + 22), n.name, HORIZONTAL_ALIGNMENT_CENTER, 180, 20, Look.BONE)
		else:
			draw_circle(p, r, face)
			draw_arc(p, r, 0, TAU, 28, seam, 3.0 if n.kind == "notable" or on or open else 1.5)
			if n.kind == "start":
				draw_circle(p, 6.0, Look.NIGHT if on else Look.SEAM)
		if id == picked:
			draw_arc(p, r + 9.0, 0, TAU, 32, Look.BONE, 3.0)
