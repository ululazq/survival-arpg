extends Control
## Draws the passive tree and handles taps. The first tap shows a node, the second takes or refunds it.

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const SQUASH := Vector2(0.9, 0.6) # the tree is a circle, the screen is wide

signal changed
var main
var picked := ""

func _ready() -> void:
	custom_minimum_size = Vector2(980, 640)

func at(id: String) -> Vector2:
	return size * 0.5 + Passives.nodes[id].pos * SQUASH

func radius(id: String) -> float:
	return {"small": 13.0, "notable": 19.0, "keystone": 25.0, "start": 17.0}[Passives.nodes[id].kind]

func _gui_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	var best := ""
	var d := 40.0
	for id in Passives.nodes:
		var dd: float = at(id).distance_to(ev.position)
		if dd < d:
			d = dd
			best = id
	if best == "":
		return
	if best == picked:
		main.toggle_node(best)
	picked = best
	changed.emit()
	queue_redraw()

func _draw() -> void:
	var taken: Array = main.build().tree
	var start: String = Passives.start_of(Data.HEROES[main.hero].sector)
	var owned := func(id): return id in taken or id == start
	for id in Passives.nodes:
		for o in Passives.nodes[id].links:
			if id < o:
				var on: bool = owned.call(id) and owned.call(o)
				draw_line(at(id), at(o), Color("e8b54a") if on else Color("3c3f50"), 4.0 if on else 2.0)
	for id in Passives.nodes:
		var n: Dictionary = Passives.nodes[id]
		var hue := Color.from_hsv(fmod(int(id[0]) / 6.0 + 0.01, 1.0), 0.45, 0.8)
		var r := radius(id)
		var on: bool = owned.call(id)
		var open: bool = main.points_left() > 0 and Passives.can_take(taken, Data.HEROES[main.hero].sector, id)
		draw_circle(at(id), r, hue if on else hue.darkened(0.7))
		draw_arc(at(id), r, 0, TAU, 28, Color("f2d9a0") if on else (hue if open else Color("55586a")), 3.0)
		if n.kind == "keystone":
			draw_arc(at(id), r + 5.0, 0, TAU, 28, hue.darkened(0.2), 2.0)
		if id == picked:
			draw_arc(at(id), r + 9.0, 0, TAU, 32, Color.WHITE, 3.0)
