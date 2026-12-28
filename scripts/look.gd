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
