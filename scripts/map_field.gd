extends Control
## The map choice field: a zoomable, pannable radial tree of maps (like the passive
## tree). Each branch gets an angular wedge; children sit inside their parent's wedge,
## so tree edges never cross. Maps with multiple prerequisites (e.g. throne) draw all
## their roads, but the tree layout keeps most of them clean.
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
var _children := {}     # id -> Array of child ids (primary parent only)
var _angle := {}        # id -> float angle in radians
var _subtree := {}      # id -> int count of descendants + self

func _ready() -> void:
	custom_minimum_size = Vector2(600, 600)
	focus_mode = FOCUS_ALL
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_layout()
	middle = Vector2.ZERO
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
	_depth.clear()
	_children.clear()
	_angle.clear()
	_subtree.clear()
	for id in Data.MAPS:
		_children[id] = []
	# Build a spanning tree: each map's primary parent = first road.
	for id in Data.MAPS:
		var roads: Array = Data.roads(id)
		if roads.is_empty():
			continue
		_children[roads[0]].append(id)
	# Assign angular wedges from the root(s).
	var roots: Array = []
	for id in Data.MAPS:
		if _d(id) == 0:
			roots.append(id)
	if roots.size() == 1:
		_assign_wedge(roots[0], 0.0, TAU)
	else:
		var total := 0
		for r in roots:
			total += _count_subtree(r)
		var pos := 0.0
		for r in roots:
			var frac: float = float(_count_subtree(r)) / float(total)
			_assign_wedge(r, pos, pos + frac * TAU)
			pos += frac * TAU

func _count_subtree(id: String) -> int:
	if _subtree.has(id):
		return _subtree[id]
	var n := 1
	var kids: Array = _children[id]
	for c in kids:
		n += _count_subtree(c)
	_subtree[id] = n
	return n

func _assign_wedge(id: String, a_start: float, a_end: float) -> void:
	_angle[id] = (a_start + a_end) * 0.5
	var kids: Array = _children[id]
	if kids.is_empty():
		return
	# Sort by subtree size (largest first) so big branches sit beside each other.
	kids.sort_custom(func(a, b): return _count_subtree(a) > _count_subtree(b))
	var total := 0
	for c in kids:
		total += _count_subtree(c)
	var pos := a_start
	for c in kids:
		var frac: float = float(_count_subtree(c)) / float(total)
		var wedge := (a_end - a_start) * frac
		_assign_wedge(c, pos, pos + wedge)
		pos += wedge

## World-space position of a map (before the zoom/pan transform).
func world(id: String) -> Vector2:
	var d: int = _d(id)
	var a: float = _angle[id]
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
	# Draw only spanning-tree edges (parent -> child). The full road graph has
	# cross-branch connections (throne needs crypt+wood, sanctum needs 4 maps, etc.)
	# that would cross other branches. The prerequisite info stays in the detail panel.
	for parent in Data.MAPS:
		for child in _children[parent]:
			if seen.has_point(at(parent)) or seen.has_point(at(child)):
				var lit: bool = int(taken.get(parent, 0)) > 0
				draw_line(at(parent), at(child), Look.EDGE, 9.0 * zoom + 2.0)
				draw_line(at(parent), at(child), Look.BONE if lit else Look.SEAM, (5.0 if lit else 3.0) * zoom + 0.5)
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
