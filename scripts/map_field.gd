extends Control
## The map choice field: a zoomable, pannable radial road of maps (like the passive
## tree). Maps sit on depth rings from the Graveyard (depth = 1 + deepest prerequisite),
## spread far enough apart never to overlap; roads (Data.roads) are drawn between them.
## Real taps pick the nearest map (the field). There are NO buttons on the field: a
## zoomed/panned button would leave the screen and fail the fits check, so the UI test
## calls _pick(id) directly (as it does for the passive tree).

const Look = preload("res://scripts/look.gd")
const Data = preload("res://scripts/data.gd")

const STEP := 118.0        # world pixels per depth ring; >> ICON so rings never overlap
const ICON := 30.0
const PICK := 46.0
const ZOOM_MIN := 0.2
const ZOOM_MAX := 1.6

signal selected_map(id: String)

var main
var hud
var selected := ""

var zoom := 0.5
var middle := Vector2.ZERO   # world point shown in the centre
var fingers := {}
var travelled := 0.0

var _depth := {}
var _rings := {}
var _ring_idx := {}

func _ready() -> void:
	custom_minimum_size = Vector2(600, 600)
	focus_mode = FOCUS_ALL
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_layout()
	middle = Vector2.ZERO
	# Start zoomed so the whole road is visible, then the player pinches in to pick.
	zoom = clampf(290.0 / maxf(STEP, float(_max_depth()) * STEP), ZOOM_MIN, 0.55)

func _d(id: String) -> int:
	if _depth.has(id):
		return _depth[id]
	var after: Array = Data.MAPS[id].after
	var d := 0
	for a in after:
		d = maxi(d, _d(a) + 1)
	_depth[id] = d
	return d

func _max_depth() -> int:
	var m := 0
	for id in Data.MAPS:
		m = maxi(m, _d(id))
	return m

func _layout() -> void:
	_rings.clear()
	_ring_idx.clear()
	for id in Data.MAPS:
		var d := _d(id)
		if not _rings.has(d):
			_rings[d] = []
		_rings[d].append(id)
	var keys: Array = _rings.keys()
	keys.sort()
	for d in keys:
		var ring: Array = _rings[d]
		for i in ring.size():
			_ring_idx[ring[i]] = i

## World-space position of a map (before the zoom/pan transform).
func world(id: String) -> Vector2:
	var d: int = _d(id)
	var ring: Array = _rings[d]
	var idx: int = _ring_idx[id]
	var a: float = TAU * (float(idx) / float(maxi(1, ring.size()))) + d * 0.7
	return Vector2(sin(a), -cos(a)) * (float(d) * STEP)

## Screen-space position of a map (centre of the field + (world - middle) * zoom).
func at(id: String) -> Vector2:
	return size * 0.5 + (world(id) - middle) * zoom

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
	middle = middle.limit_length(float(_max_depth()) * STEP + 120.0)
	queue_redraw()

func _pick(id: String) -> void:
	if id == selected:
		return
	selected = id
	if main.audio:
		main.audio.play("tap")
	queue_redraw()
	selected_map.emit(id)

func _tap(p: Vector2) -> void:
	var best := ""
	var d := PICK
	for id in Data.MAPS:
		var dd: float = at(id).distance_to(p) - ICON * zoom * 0.5
		if dd < d:
			d = dd
			best = id
	if best != "":
		_pick(best)

func _gui_input(ev: InputEvent) -> void:
	# Touches also arrive as an emulated mouse, so one finger is read from the mouse
	# events and two from the touches (pinch to zoom).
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

func _draw() -> void:
	_layout()
	var taken: Dictionary = main.beaten
	var seen := Rect2(Vector2.ZERO, size).grow(70.0)
	# Roads first, so icons sit on top.
	for id in Data.MAPS:
		for from in Data.roads(id):
			if seen.has_point(at(from)) or seen.has_point(at(id)):
				var lit: bool = int(taken.get(from, 0)) > 0
				draw_line(at(from), at(id), Look.EDGE, 9.0 * zoom + 2.0)
				draw_line(at(from), at(id), Look.BONE if lit else Look.SEAM, (5.0 if lit else 3.0) * zoom + 0.5)
	for id in Data.MAPS:
		var p := at(id)
		if not seen.has_point(p):
			continue
		var top: int = main.open_level(id)
		var here: bool = id == selected
		var tint: Color = Look.CANDLE if here else (Look.BONE if top > 0 else Look.SEAM)
		var r := ICON * zoom
		draw_circle(p, r + 3.0 * zoom + 1.0, Look.EDGE)
		draw_texture_rect(hud._icon("p_" + id), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, tint)
		if here:
			draw_arc(p, r + 9.0 * zoom + 3.0, 0, TAU, 40, Look.BONE, 3.0)
		if zoom > 0.42:
			var from := p + Vector2(-110, r + 16.0)
			draw_string_outline(Look.title, from, Data.MAPS[id].name, HORIZONTAL_ALIGNMENT_CENTER, 220, 14, 4, Look.NIGHT)
			draw_string(Look.title, from, Data.MAPS[id].name, HORIZONTAL_ALIGNMENT_CENTER, 220, 14, Look.BONE)
