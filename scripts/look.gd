extends RefCounted
## Colours, fonts and shapes from DESIGN.md.

const NIGHT := Color("111218")
const STONE := Color("23252d")
const STONE_LIT := Color("30333e")
const EDGE := Color("0a0b0f")
const SEAM := Color("4a4d5a")
const BONE := Color("e9dfc8")
const ASH := Color("b3ad9f")
const CANDLE := Color("eda63a")
const BLOOD := Color("c4453a")

static var body: Font = _font("res://assets/fonts/Grenze.ttf", 500)
static var strong: Font = _font("res://assets/fonts/Grenze.ttf", 700)
static var title: Font = _font("res://assets/fonts/GrenzeGotisch.ttf", 600)

static func _font(path: String, weight: int) -> Font:
	var f := FontVariation.new()
	f.base_font = load(path)
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f

## A cut stone slab: flat face, thin seam, thick lower edge. Pressed slabs sink.
static func slab(face: Color, seam: Color, drop := 5, seam_px := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = face
	s.border_color = seam
	s.set_border_width_all(seam_px)
	s.border_width_bottom = drop
	s.set_corner_radius_all(2)
	s.set_content_margin_all(12)
	return s

const CHAIN := Color("6b6f7f")
## Rarities of items: common, rare, super rare, legendary, mythic. Always beside the word and the nails, never alone.
const GRADES := [Color("b3ad9f"), Color("8fb0c9"), Color("b79ad6"), Color("7cc4a8"), Color("dd93a0")]

## Outline of a slot. The shape tells weapon, skill, support and passive apart.
static func outline(kind: String, c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	match kind:
		"weapon":
			var h := r * 0.88
			out.append_array([c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), c + Vector2(-h, h)])
		"passive":
			out.append_array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		"gear":
			# A small gravestone: arched top, flat foot.
			var w := r * 0.84
			out.append_array([c + Vector2(w, r * 0.9), c + Vector2(-w, r * 0.9)])
			for i in 11:
				var a := PI + PI * i / 10.0
				out.append(c + Vector2(cos(a) * w, -r * 0.25 + sin(a) * r * 0.7))
		"map":
			# A coffin lid: wide shoulders, narrow foot.
			for p in [Vector2(-0.5, -1.0), Vector2(0.5, -1.0), Vector2(0.92, -0.4), Vector2(0.52, 1.0), Vector2(-0.52, 1.0), Vector2(-0.92, -0.4)]:
				out.append(c + p * r)
		"aura":
			# A disc with four points, like the ring of the life globe, because an aura locks part of it.
			for i in 32:
				out.append(c + Vector2.from_angle(TAU * i / 32.0) * r * (1.12 if i % 8 == 0 else 0.9))
		"support":
			for i in 28:
				out.append(c + Vector2.from_angle(TAU * i / 28.0) * r * 0.92)
		_:
			for i in 8:
				out.append(c + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r)
	return out

## Draws a slot: a thick lower edge, a rim and a dark face. Skills are raised iron plates, supports are holes in the stone.
static func frame(on: CanvasItem, kind: String, c: Vector2, r: float, rim: Color) -> void:
	on.draw_colored_polygon(outline(kind, c + Vector2(0, 3), r + 2.0), EDGE)
	on.draw_colored_polygon(outline(kind, c, r), rim)
	if kind == "main":
		on.draw_colored_polygon(outline(kind, c, r - 3.0), EDGE)
		on.draw_colored_polygon(outline(kind, c, r - 5.0), rim.darkened(0.45))
		on.draw_colored_polygon(outline(kind, c, r - 7.0), Color("1a1b21"))
	else:
		on.draw_colored_polygon(outline(kind, c, r - 3.0), {"support": Color("0d0e12"), "weapon": Color("2b2724"), "passive": Color("1c1e27")}.get(kind, Color("30333e")))

## A button without a slab, for sockets that sit in a stone of their own.
static func bare(b: Button) -> void:
	for state in ["normal", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", slab(Color(1, 1, 1, 0.07), Color(0, 0, 0, 0), 0, 0))
	b.add_theme_stylebox_override("pressed", slab(Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), 0, 0))

## A field to write in: sunk into the stone instead of raised like a button.
static func dress_field(f: LineEdit) -> void:
	f.add_theme_stylebox_override("normal", slab(Color("0d0e12"), CHAIN, 1))
	f.add_theme_stylebox_override("focus", slab(Color("0d0e12"), BONE, 3, 3))
	f.add_theme_font_override("font", strong)
	f.add_theme_font_size_override("font_size", 30)
	f.add_theme_color_override("font_color", BONE)
	f.add_theme_color_override("caret_color", CANDLE)
	f.add_theme_color_override("selection_color", Color("8a5a17"))

static func dress(b: Button, main := false, chosen := false) -> void:
	var face := CANDLE if main else (Color("3d3423") if chosen else STONE)
	var seam := Color("8a5a17") if main else (CANDLE if chosen else EDGE)
	var px := 2 if chosen else 1
	b.add_theme_stylebox_override("normal", slab(face, seam, 5, px))
	b.add_theme_stylebox_override("hover", slab(face.lightened(0.1), seam, 5, px))
	b.add_theme_stylebox_override("pressed", slab(face.darkened(0.2), seam, 1, px))
	b.add_theme_stylebox_override("disabled", slab(Color("191b21"), EDGE, 2))
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = BONE
	ring.set_border_width_all(3)
	ring.set_expand_margin_all(4)
	b.add_theme_stylebox_override("focus", ring)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Color("1b1408") if main else BONE)
	b.add_theme_color_override("font_disabled_color", Color("8d897e"))
	b.add_theme_font_override("font", strong)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
