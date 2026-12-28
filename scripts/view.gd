extends Node2D
## Placeholder art: shapes baked into small textures so hundreds of enemies batch well.

const COLORS := [Color("8a8578"), Color("a8794f"), Color("7f9a5c")]
var sim
var tex := {}

func _ready() -> void:
	tex.disc = _bake(func(p): return p.length() - 0.94)
	tex.ring = _bake(func(p): return absf(p.length() - 0.93) - 0.035, 256)
	tex.dart = _bake(func(p): return maxf(p.x * 0.5 + absf(p.y) * 1.0 - 0.45, -p.x - 0.8))
	tex.gem = _bake(func(p): return absf(p.x) + absf(p.y) - 0.92)

func _bake(shape: Callable, size := 64) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / size * 2.0 - Vector2.ONE
			img.set_pixel(x, y, Color(1, 1, 1, clampf(0.5 - shape.call(p) * size * 0.5, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _process(_dt: float) -> void:
	queue_redraw()

func _stamp(t: String, p: Vector2, r: float, c: Color) -> void:
	draw_texture_rect(tex[t], Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, c)

func _draw() -> void:
	if sim == null:
		return
	var half := get_viewport_rect().size * 0.5
	var origin: Vector2 = half - sim.pos
	draw_set_transform(origin)
	var seen := Rect2(sim.pos - half, half * 2.0).grow(60.0)
	_ground(seen)
	if sim.boss:
		draw_arc(sim.boss_center, sim.BOSS_ARENA, 0, TAU, 96, Color("d9503f"), 8.0)
	for g in sim.telegraphs:
		if g.wait <= 0.0:
			_stamp("disc", g.pos, g.r, Color(0.85, 0.2, 0.15, 0.22))
			_stamp("disc", g.pos, g.r * (1.0 - g.t / g.life), Color(0.95, 0.3, 0.2, 0.4))
			_stamp("ring", g.pos, g.r * 1.06, Color("ff6a4d"))
	if sim.boss and sim.boss.mode == "wind":
		draw_line(sim.boss.pos, sim.boss.pos + sim.boss.dir * 550.0, Color(0.95, 0.3, 0.2, 0.35), 92.0)
	for s in sim.strikes:
		_stamp("ring", s.pos, s.r * (0.4 + 0.6 * s.t / s.life), Color("8fd3ff"))
	for o in sim.orbs:
		if seen.has_point(o.pos):
			_stamp("gem", o.pos, 6.0 + minf(o.xp, 8), Color("59c7e8"))
	for e in sim.enemies:
		if seen.has_point(e.pos):
			_stamp("disc", e.pos + Vector2(0, 7), sim.KINDS[e.kind].r, Color(0, 0, 0, 0.35))
	for e in sim.enemies:
		if seen.has_point(e.pos):
			_enemy(e)
	if sim.boss:
		_boss(sim.boss)
	_hero()
	for f in sim.fx:
		_effect(f)
	for s in sim.shots:
		_stamp("disc", s.pos, 10.0, Color("ff8a5c"))
		_stamp("disc", s.pos, 5.0, Color("fff0d8"))

func _ground(seen: Rect2) -> void:
	draw_rect(seen, Color("0d0e13"))
	var s := 120.0
	var a := (seen.position / s).floor()
	var b := (seen.end / s).ceil()
	for x in range(int(a.x), int(b.x)):
		for y in range(int(a.y), int(b.y)):
			var c := Vector2(x + 0.5, y + 0.5) * s
			if c.length() < sim.ARENA:
				var shade := (hash(Vector2i(x, y)) % 5) * 0.006
				draw_rect(Rect2(Vector2(x, y) * s, Vector2(s - 3, s - 3)), Color(0.095 + shade, 0.1 + shade, 0.125 + shade))

func _enemy(e) -> void:
	var r: float = sim.KINDS[e.kind].r
	var c: Color = Color.WHITE if e.flash > 0.0 else COLORS[e.kind]
	if e.kind == sim.RUNNER:
		draw_set_transform(get_viewport_rect().size * 0.5 - sim.pos + e.pos, (sim.pos - e.pos).angle())
		_stamp("dart", Vector2.ZERO, r * 1.4, c)
		draw_set_transform(get_viewport_rect().size * 0.5 - sim.pos)
	elif e.kind == sim.SPITTER:
		_stamp("gem", e.pos, r * 1.35, c)
		_stamp("disc", e.pos, 5.0, Color("ff8a5c"))
	else:
		_stamp("disc", e.pos, r, c)
		var look: Vector2 = (sim.pos - e.pos).normalized() * 6.0
		_stamp("disc", e.pos + look, 5.0, Color("2a2622"))

func _boss(b) -> void:
	var c := Color("9c3b34") if sim.enraged() else Color("6d5a7a")
	_stamp("disc", b.pos + Vector2(0, 14), b.r, Color(0, 0, 0, 0.4))
	_stamp("disc", b.pos, b.r, Color.WHITE if b.flash > 0.0 else c)
	_stamp("ring", b.pos, b.r * 1.15, Color("e0b060"))
	_stamp("gem", b.pos + b.dir * 18.0, 15.0, Color("ffcf70"))

func _hero() -> void:
	_stamp("disc", sim.pos + Vector2(0, 7), 17.0, Color(0, 0, 0, 0.4))
	var blink: bool = sim.invuln > 0.0 and int(sim.time * 20.0) % 2 == 0
	_stamp("disc", sim.pos, 17.0, Color("fff3d6") if blink else Color("e8b54a"))
	_stamp("gem", sim.pos + sim.facing * 15.0, 7.0, Color("fff3d6"))
	if sim.cyclone_t > 0.0:
		for i in 3:
			var a: float = sim.time * 14.0 + TAU * i / 3.0
			draw_arc(sim.pos, sim.reach() * 0.9, a, a + 1.3, 14, Color(1.0, 0.85, 0.5, 0.8), 9.0)

func _effect(f) -> void:
	var k: float = f.t / f.life
	var fade := 1.0 - k
	match f.kind:
		"slash":
			var from: float = f.ang - 1.15 + 1.2 * k
			draw_arc(sim.pos, f.r * 0.85, from, from + 1.1, 12, Color(1, 0.95, 0.8, fade), 14.0 * fade + 2.0)
		"wave":
			_stamp("ring", f.pos, f.r * k, Color(1, 0.82, 0.45, fade))
		"burst":
			_stamp("disc", f.pos, f.r * (0.6 + 0.4 * k), Color(0.55, 0.8, 1.0, 0.55 * fade))
			_stamp("ring", f.pos, f.r * (0.6 + 0.4 * k), Color(0.8, 0.95, 1.0, fade))
		"slam":
			_stamp("disc", f.pos, f.r, Color(1, 0.4, 0.25, 0.6 * fade))
		"pop":
			_stamp("ring", f.pos, f.r * (0.5 + k), Color(0.8, 0.78, 0.7, fade))
		"dash":
			_stamp("disc", f.pos, f.r * fade, Color(1, 0.85, 0.5, 0.5 * fade))
		"hurt":
			_stamp("ring", sim.pos, f.r * (0.6 + k), Color(1, 0.25, 0.2, fade))
