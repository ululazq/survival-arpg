extends Node2D
## Draws the sim with sprite sheets made by tools/render_sprites.gd, plus baked shapes for effects.

const Data = preload("res://scripts/data.gd")
const SPRITES := "res://assets/sprites/%s.png"
var sim
var tex := {}
var hero_tex: Texture2D
var monster_tex: Texture2D = load(SPRITES % "monsters")
var boss_tex: Texture2D = load(SPRITES % "boss")
var floor_tex: Texture2D = load(SPRITES % "floor")
var prop_tex: Texture2D = load(SPRITES % "props")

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

func show_sim(new_sim) -> void:
	sim = new_sim
	hero_tex = load(SPRITES % ("%s_%s" % [sim.hero_id, sim.attack_id]))

static func facing_row(v: Vector2) -> int:
	return posmod(roundi(v.angle() / (TAU / 8.0)), 8)

## px is the drawn cell size. lift is how far above the feet the cell centre sits, as a share of px.
func _sprite(t: Texture2D, cell: int, col: int, row: int, p: Vector2, px: float, c := Color.WHITE, lift := 0.135) -> void:
	draw_texture_rect_region(t, Rect2(p - Vector2(px * 0.5, px * (0.5 + lift)), Vector2(px, px)),
		Rect2(col * cell, row * cell, cell, cell), c)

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
	for z in sim.zones:
		_stamp("disc", z.pos, z.r, Color(0.35, 0.75, 0.45, 0.16))
		_stamp("ring", z.pos, z.r * (0.6 + 0.4 * fmod(z.t * 2.0, 1.0)), Color(0.5, 0.9, 0.55, 0.7))
	for s in sim.strikes:
		if s.life > 0.05:
			_stamp("ring", s.pos, s.r * (0.4 + 0.6 * s.t / s.life), Color("8fd3ff"))
	for o in sim.orbs:
		if seen.has_point(o.pos):
			_stamp("gem", o.pos, 6.0 + minf(o.xp, 8), Color("59c7e8"))
	var visible_enemies: Array = sim.enemies.filter(func(e): return seen.has_point(e.pos))
	visible_enemies.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for e in visible_enemies:
		_stamp("disc", e.pos, sim.KINDS[e.kind].r * 0.9, Color(0, 0, 0, 0.4))
		if e.lit:
			_stamp("disc", e.pos, sim.BOMB_R, Color(0.95, 0.3, 0.2, 0.25))
			_stamp("ring", e.pos, sim.BOMB_R * 1.06, Color("ff6a4d"))
	var hero_done := false
	for e in visible_enemies:
		if not hero_done and e.pos.y > sim.pos.y:
			hero_done = true
			_hero()
		_enemy(e)
	if sim.boss:
		if sim.boss.pos.y > sim.pos.y:
			_hero()
			_boss(sim.boss)
		else:
			_boss(sim.boss)
			_hero()
	elif not hero_done:
		_hero()
	for b in sim.bolts:
		if b.blast > 0.0:
			_stamp("disc", b.pos, 13.0 * b.size, Color(1.0, 0.5, 0.2, 0.45))
			_stamp("disc", b.pos, 7.0 * b.size, Color("ffe2a0"))
		else:
			draw_line(b.pos - b.v.normalized() * 22.0, b.pos, Color("d8f0c0"), 4.0)
	for f in sim.fx:
		_effect(f)
	for s in sim.shots:
		_stamp("disc", s.pos, 10.0, Color("ff8a5c"))
		_stamp("disc", s.pos, 5.0, Color("fff0d8"))

func _ground(seen: Rect2) -> void:
	draw_rect(seen, Color("0a0b10"))
	var s := 150.0
	var a := (seen.position / s).floor()
	var b := (seen.end / s).ceil()
	var props := []
	for x in range(int(a.x), int(b.x)):
		for y in range(int(a.y), int(b.y)):
			var c := Vector2(x + 0.5, y + 0.5) * s
			if c.length() < sim.ARENA + 40.0:
				var h := absi(hash(Vector2i(x, y)))
				# Dirt comes in patches, so sample it on a coarser grid.
				var dirt := absi(hash(Vector2i(floori(x / 3.0), floori(y / 3.0)))) % 3 == 0
				var kind := (2 if dirt else 0) + (1 if h % 7 == 0 else 0)
				draw_texture_rect_region(floor_tex, Rect2(Vector2(x, y) * s, Vector2(s, s)), Rect2(kind * 256, 0, 256, 256), Color(0.36, 0.37, 0.47))
				if h % 11 == 3:
					props.append([c + Vector2(h / 16 % 50 - 25, h / 1024 % 50 - 25), h / 64 % 8])
	for p in props:
		if sim.boss == null or p[0].distance_to(sim.boss_center) > sim.BOSS_ARENA:
			_sprite(prop_tex, 160, p[1], 0, p[0], 125.0, Color(0.5, 0.52, 0.62))

func _enemy(e) -> void:
	var c := Color(0.92, 0.9, 0.95)
	if e.frozen > 0.0:
		c = Color(0.5, 0.85, 1.6)
	elif e.lit:
		c = Color(2.2, 0.7, 0.4) if int(e.shoot * 16.0) % 2 == 0 else Color(1.4, 0.5, 0.3)
	elif e.kind == sim.BOMBER:
		c = Color(1.5, 0.62, 0.42)
	elif e.burn_t > 0.0:
		c = Color(1.35, 0.8, 0.6)
	if e.flash > 0.0:
		c = Color(1.7, 1.65, 1.6)
	var to: Vector2 = sim.pos - e.pos
	var t: float = 0.0 if e.frozen > 0.0 else sim.time
	var col := int(t * 11.0 + e.get_instance_id() % 97) % 8
	if e.kind == sim.SPITTER and e.shoot > 2.35:
		col = 8 + clampi(int((2.8 - e.shoot) / 0.45 * 6.0), 0, 5)
	elif to.length() < 58.0 and e.kind != sim.BOMBER and e.frozen <= 0.0:
		col = 8 + int(t * 10.0) % 6
	var sheet: int = 0 if e.kind == sim.BOMBER else e.kind
	_sprite(monster_tex, 96, col, sheet * 8 + facing_row(to), e.pos, 140.0 if e.kind == sim.BRUTE else 96.0, c)

func _boss(b) -> void:
	_stamp("disc", b.pos, b.r, Color(0, 0, 0, 0.45))
	_stamp("ring", b.pos, b.r * 1.3, Color(0.9, 0.3, 0.2, 0.7) if sim.enraged() else Color(0.65, 0.45, 0.9, 0.6))
	var c := Color(1.5, 0.75, 0.65) if sim.enraged() else Color(0.95, 0.85, 1.15)
	if b.flash > 0.0:
		c = Color(1.5, 1.4, 1.5)
	var col := int(sim.time * 8.0) % 8
	if b.mode == "wind":
		col = 9
	elif b.mode == "charge":
		col = 12
	elif sim.telegraphs.any(func(g): return g.wait <= 0.0):
		col = 8 + int(sim.time * 7.0) % 6
	_sprite(boss_tex, 224, col, facing_row(b.dir), b.pos, 290.0, c, 0.11)

func _hero() -> void:
	_stamp("disc", sim.pos, 17.0, Color(0, 0, 0, 0.45))
	_stamp("ring", sim.pos, 23.0, Color(1.0, 0.45, 0.3, 0.9) if sim.rage_t > 0.0 else Color(0.95, 0.78, 0.4, 0.75))
	var c := Color.WHITE
	if sim.rage_t > 0.0:
		c = Color(1.5, 0.8, 0.7)
	if sim.invuln > 0.0 and int(sim.time * 20.0) % 2 == 0:
		c = Color(1.7, 1.7, 1.7)
	var look: Vector2 = sim.facing
	var col := 4 + int(sim.time * 13.0) % 8
	var swing: float = minf(0.4, sim.attack_time())
	if sim.cyclone_t > 0.0:
		look = Vector2.from_angle(sim.time * 22.0)
		col = 15
	elif sim.attack_age < swing:
		look = sim.aim_dir
		col = 12 + clampi(int(sim.attack_age / swing * 6.0), 0, 5)
	elif sim.still_t > 0.05:
		col = int(sim.time * 4.0) % 4
	_sprite(hero_tex, 128, col, facing_row(look), sim.pos, 118.0, c)
	if sim.ward_t > 0.0:
		_stamp("disc", sim.pos, 125.0 * sim.area(), Color(0.6, 0.9, 1.0, 0.12))
		_stamp("ring", sim.pos, 125.0 * sim.area() * (0.9 + 0.1 * sin(sim.time * 9.0)), Color(0.75, 0.95, 1.0, 0.6))
	if sim.blades_t > 0.0:
		for p in sim.blade_spots():
			var out: Vector2 = (p - sim.pos).normalized().orthogonal() * 30.0
			draw_line(p - out, p + out, Color(0.75, 0.8, 1.0, 0.9), 7.0)
			draw_line(p - out, p + out, Color.WHITE, 2.5)
	if sim.cyclone_t > 0.0:
		for i in 3:
			var a: float = sim.time * 14.0 + TAU * i / 3.0
			draw_arc(sim.pos, 135.0 * sim.area() * 0.9, a, a + 1.3, 14, Color(1.0, 0.85, 0.5, 0.55), 7.0)

func _effect(f) -> void:
	var k: float = f.t / f.life
	var fade := 1.0 - k
	match f.kind:
		"slash":
			var from: float = f.ang - 1.15 + 1.2 * k
			draw_arc(sim.pos, f.r * 0.85, from, from + 1.1, 12, Color(1, 0.95, 0.8, fade), 14.0 * fade + 2.0)
		"spin":
			var a: float = f.ang + TAU * k
			draw_arc(sim.pos, f.r * 0.85, a, a + 3.4, 24, Color(1, 0.8, 0.6, fade), 12.0 * fade + 2.0)
		"fire":
			_stamp("disc", f.pos, f.r * (0.5 + 0.5 * k), Color(1.0, 0.45, 0.15, 0.55 * fade))
			_stamp("disc", f.pos, f.r * 0.5 * fade, Color(1.0, 0.9, 0.6, 0.8 * fade))
		"frost":
			_stamp("disc", f.pos, f.r * (0.5 + 0.5 * k), Color(0.6, 0.9, 1.0, 0.45 * fade))
			_stamp("ring", f.pos, f.r * (0.5 + 0.5 * k), Color(0.9, 1.0, 1.0, fade))
		"arc":
			var mid: Vector2 = (f.from + f.pos) * 0.5 + (f.pos - f.from).orthogonal() * 0.18
			draw_polyline([f.from, mid, f.pos], Color(0.7, 0.85, 1.0, fade), 5.0)
		"zap":
			var top: Vector2 = f.pos + Vector2(18, -170)
			var mid: Vector2 = f.pos + Vector2(-14, -80)
			draw_polyline([top, mid, f.pos + Vector2(12, -72), f.pos], Color(0.75, 0.85, 1.0, fade), 5.0)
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
