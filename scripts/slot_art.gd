extends Control
## The frame around a build icon. Its shape says what the slot does, and is the same in menus and during a run:
## square slab = weapon, large eight sides = main skill, round socket on a chain = support,
## eight sides = a skill you press, disc with four points = an aura that always burns, diamond = passive.

const Look = preload("res://scripts/look.gd")

var kind := "support"
var icon: Texture2D
var tint := Look.BONE
var rim := Look.SEAM
var chain_left := false  # part of the chain that joins supports to the main skill
var chain_right := false
var chain_up := false

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 3.0
	for part in [[chain_left, Vector2(-10.0, c.y)], [chain_right, Vector2(size.x + 10.0, c.y)], [chain_up, Vector2(c.x, -12.0)]]:
		if part[0]:
			draw_line(c, part[1], Look.EDGE, 11.0)
			draw_line(c, part[1], Look.CHAIN, 5.0)
	Look.frame(self, kind, c, r, rim)
	var half := r * (0.5 if kind == "passive" else 0.64)
	draw_texture_rect(icon, Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), false, tint)
