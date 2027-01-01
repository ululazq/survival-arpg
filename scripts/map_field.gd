extends Control
## The map choice field: a radial layout of maps (icons on a ring by depth from the
## Graveyard) with the roads (Data.roads) drawn between them. Real taps pick the
## nearest map (the field); flat 88px Buttons on top (added by hud.gd, IGNORE) are
## the UI test's targets and the size check. Depth = 1 + deepest prerequisite, so
## the tree grows outward and maps with several prerequisites sit outside all of them.

const Look = preload("res://scripts/look.gd")
const Data = preload("res://scripts/data.gd")

const MID := Vector2(302, 302)
const MAX_RADIUS := 250.0
const PICK := 46.0
const ICON := 30.0

signal selected_map(id: String)

var main
var hud
var selected := ""

var _depth := {}

func _ready() -> void:
	custom_minimum_size = Vector2(MAX_RADIUS * 2.0 + 104.0, MAX_RADIUS * 2.0 + 104.0)
	focus_mode = FOCUS_ALL
	clip_contents = false
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_layout()

func _d(id: String) -> int:
	if _depth.has(id):
		return _depth[id]
	var after: Array = Data.MAPS[id].after
	var d := 0
	for a in after:
		d = maxi(d, _d(a) + 1)
	_depth[id] = d
	return d

func spot(id: String) -> Vector2:
	var d := _d(id)
	var ring: Array = _rings[d]
	var idx: int = _ring_idx[id]
	var a: float = TAU * (float(idx) / float(maxi(1, ring.size()))) + d * 0.7
	return MID + Vector2(sin(a), -cos(a)) * (d * (MAX_RADIUS / float(maxi(1, _max_depth()))))

func _max_depth() -> int:
	var m := 0
	for id in Data.MAPS:
		m = maxi(m, _d(id))
	return m

var _rings := {}
var _ring_idx := {}

func _layout() -> void:
	_rings.clear()
	_ring_idx.clear()
	for id in Data.MAPS:
		var d := _d(id)
		if not _rings.has(d):
			_rings[d] = []
		_rings[d].append(id)
	var keys := _rings.keys()
	keys.sort()
	for d in keys:
		var ring: Array = _rings[d]
		for i in ring.size():
			_ring_idx[ring[i]] = i

func _draw() -> void:
	_layout()
	var taken: Dictionary = main.beaten
	for id in Data.MAPS:
		for from in Data.roads(id):
			var lit: bool = int(taken.get(from, 0)) > 0
			draw_line(spot(from), spot(id), Look.EDGE, 12.0)
			draw_line(spot(from), spot(id), Look.BONE if lit else Look.SEAM, 5.0 if lit else 3.0)
	for id in Data.MAPS:
		var p := spot(id)
		var top: int = main.open_level(id)
		var here: bool = id == selected
		var tint: Color = Look.CANDLE if here else (Look.BONE if top > 0 else Look.SEAM)
		draw_arc(p, ICON + 7.0, 0, TAU, 32, Look.EDGE, 5.0)
		draw_texture_rect(hud._icon("p_" + id), Rect2(p - Vector2(ICON, ICON), Vector2(ICON, ICON) * 2.0), false, tint)
		if here:
			draw_arc(p, ICON + 15.0, 0, TAU, 40, Look.BONE, 3.0)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		var best := ""
		var d := PICK
		for id in Data.MAPS:
			var dd: float = spot(id).distance_to(ev.position) - ICON * 0.5
			if dd < d:
				d = dd
				best = id
		if best != "":
			selected_map.emit(best)