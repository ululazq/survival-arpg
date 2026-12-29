extends Control
## The passive tree: a field of carved stones that can be dragged and zoomed.
## The first tap shows a stone, the second takes or refunds it.

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Look = preload("res://scripts/look.gd")
const RADIUS := {"small": 22.0, "notable": 34.0, "keystone": 46.0, "start": 28.0}
const ZOOM_MIN := 0.25
const ZOOM_MAX := 1.5

signal changed
var main
var hud
var picked := ""
var zoom := 0.85
var middle := Vector2.ZERO # tree position shown in the centre
var fingers := {}
var travelled := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(600, 600)
	focus_mode = FOCUS_ALL
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	middle = Passives.nodes[Passives.start_of(Data.HEROES[main.hero].sector)].pos

func at(id: String) -> Vector2:
	return size * 0.5 + (Passives.nodes[id].pos - middle) * zoom

func set_zoom(z: float, around := Vector2.INF) -> void:
	var p := size * 0.5 if around == Vector2.INF else around
	var held := middle + (p - size * 0.5) / zoom
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	middle = held - (p - size * 0.5) / zoom
	_keep_inside()

func show_all() -> void:
	middle = Vector2.ZERO
	zoom = ZOOM_MIN
	queue_redraw()

func _keep_inside() -> void:
	middle = middle.limit_length(1350.0)
	queue_redraw()

func _pick(id: String) -> void:
	if id == picked:
		main.toggle_node(id)
	else:
		main.audio.play("tap")
	picked = id
	changed.emit()
	queue_redraw()

func _tap(p: Vector2) -> void:
	var best := ""
	var d := 48.0
	for id in Passives.nodes:
		var dd: float = at(id).distance_to(p) - RADIUS[Passives.nodes[id].kind] * zoom * 0.5
		if dd < d:
			d = dd
			best = id
	if best != "":
		_pick(best)

func _gui_input(ev: InputEvent) -> void:
	# Touches also arrive as an emulated mouse, so one finger is read from the mouse events and two from the touches.
	if ev is InputEventScreenTouch:
		if ev.pressed:
			fingers[ev.index] = ev.position
		else:
			fingers.erase(ev.index)
	elif ev is InputEventScreenDrag:
		if fingers.size() == 2 and fingers.has(ev.index):
			var other: Vector2 = fingers[fingers.keys().filter(func(k): return k != ev.index)[0]]
			var before: float = maxf(20.0, fingers[ev.index].distance_to(other))
			set_zoom(zoom * ev.position.distance_to(other) / before, (ev.position + other) * 0.5)
			travelled = 99.0
		fingers[ev.index] = ev.position
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			set_zoom(zoom * 1.12, ev.position)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			set_zoom(zoom / 1.12, ev.position)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				travelled = 0.0
			elif travelled < 14.0:
				_tap(ev.position)
	elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		travelled += ev.relative.length()
		if fingers.size() < 2 and travelled >= 14.0:
			middle -= ev.relative / zoom
			_keep_inside()
	elif ev is InputEventKey and ev.pressed:
		var way := Vector2(float(ev.is_action("ui_right")) - float(ev.is_action("ui_left")), float(ev.is_action("ui_down")) - float(ev.is_action("ui_up")))
		if way != Vector2.ZERO:
			_walk(way)
			accept_event()
		elif ev.is_action("ui_accept") and picked != "":
			_pick(picked)
			accept_event()

## Arrow keys move to the nearest stone in that direction and keep it in view.
func _walk(way: Vector2) -> void:
	var best := ""
	if picked == "":
		best = Passives.start_of(Data.HEROES[main.hero].sector)
	else:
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
		middle = Passives.nodes[best].pos
		_keep_inside()

func _stone(p: Vector2, r: float, kind: String, face: Color, seam: Color, seam_px: float) -> void:
	match kind:
		"keystone":
			# Keystones are upright gravestones, so they stand out by shape and not only by size.
			for layer in [[seam_px, seam], [0.0, face]]:
				var g: float = layer[0]
				draw_circle(p - Vector2(0, r * 0.25), r * 0.8 + g, layer[1])
				draw_rect(Rect2(p - Vector2(r * 0.8, r * 0.25), Vector2(r * 1.6, r * 1.2)).grow(g), layer[1])
		"notable":
			var pts := PackedVector2Array()
			var rim := PackedVector2Array()
			for i in 8:
				var d := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
				pts.append(p + d * r)
				rim.append(p + d * (r + seam_px))
			draw_colored_polygon(rim, seam)
			draw_colored_polygon(pts, face)
		_:
			draw_circle(p, r + seam_px, seam)
			draw_circle(p, r, face)

func _draw() -> void:
	var taken: Array = main.build().tree
	var sector: int = Data.HEROES[main.hero].sector
	var start: String = Passives.start_of(sector)
	var owned := func(id): return id in taken or id == start
	var seen := Rect2(Vector2.ZERO, size).grow(70.0)
	for id in Passives.nodes:
		for o in Passives.nodes[id].links:
			if id < o and (seen.has_point(at(id)) or seen.has_point(at(o))):
				var on: bool = owned.call(id) and owned.call(o)
				draw_line(at(id), at(o), Look.EDGE, 9.0 * zoom + 2.0)
				draw_line(at(id), at(o), Look.CANDLE if on else Look.SEAM, (6.0 if on else 3.0) * zoom + 0.5)
	var points: int = main.points_left()
	for id in Passives.nodes:
		var p := at(id)
		if not seen.has_point(p):
			continue
		var n: Dictionary = Passives.nodes[id]
		var r: float = RADIUS[n.kind] * zoom
		var on: bool = owned.call(id)
		var open: bool = points > 0 and Passives.can_take(taken, sector, id)
		var face := Look.CANDLE if on else (Look.STONE_LIT if open else Look.STONE)
		_stone(p + Vector2(0, 5 * zoom), r + 1.0, n.kind, Look.EDGE, Look.EDGE, 1.0)
		_stone(p, r, n.kind, face, Look.BONE if on or open else Look.SEAM, 3.0 * zoom + 0.5 if on or open else 2.0 * zoom)
		var art := Passives.icon(id)
		if art != "":
			var half := r * (0.62 if n.kind != "keystone" else 0.55)
			draw_texture_rect(hud._icon(art), Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0), false,
				Color("2a1c06") if on else (Look.BONE if open else Color("8a877f")))
		else:
			draw_circle(p, r * 0.35, Look.NIGHT if on else Look.SEAM)
		if n.name != "" and zoom > 0.6:
			var px := 17 if n.kind == "notable" else 21
			var from := p + Vector2(-110, r + (16 if n.kind == "notable" else 24))
			draw_string_outline(Look.title, from, n.name, HORIZONTAL_ALIGNMENT_CENTER, 220, px, 6, Look.NIGHT)
			draw_string(Look.title, from, n.name, HORIZONTAL_ALIGNMENT_CENTER, 220, px, Look.BONE)
		if id == picked:
			draw_arc(p, r + 11.0 * zoom + 3.0, 0, TAU, 40, Look.BONE, 3.0)
