extends Node2D
## Draws the sim with sprite sheets made by tools/render_sprites.gd, plus particles and effects.
## Everything here is visual. Rules never read from this file.

const Data = preload("res://scripts/data.gd")
const SPRITES := "res://assets/sprites/%s.png"
const MAX_MOTES := 320
const FIRE := Color(1.0, 0.52, 0.18)
const COLD := Color(0.62, 0.9, 1.0)
const SPARK := Color(0.72, 0.84, 1.0)
const BONEDUST := Color(0.85, 0.8, 0.7)
# Sheet columns, see render_sprites.gd.
const MON_ATTACK := 8
const MON_DEATH := 14
const MON_RISE := 20
const HERO_RUN := 4
const HERO_ATTACK := 12
const HERO_DEATH := 20

var main
var sim
var tex := {}
var hero_tex: Texture2D
var monster_tex: Texture2D = load(SPRITES % "monsters")
var boss_tex: Texture2D = load(SPRITES % "boss")
var floor_tex: Texture2D = load(SPRITES % "floor")
var prop_tex: Texture2D = load(SPRITES % "props")
var motes: Array = [] # particles
var clock := 0.0      # keeps running after the run ends, so deaths play out
var end_age := 0.0
var shake := 0.0
var step_dust := 0.0
var origin := Vector2.ZERO

func _ready() -> void:
	tex.disc = _bake(func(p): return clampf(0.5 - (p.length() - 0.94) * 32.0, 0.0, 1.0))
	tex.ring = _bake(func(p): return clampf(0.5 - (absf(p.length() - 0.93) - 0.035) * 128.0, 0.0, 1.0), 256)
	tex.gem = _bake(func(p): return clampf(0.5 - (absf(p.x) + absf(p.y) - 0.92) * 32.0, 0.0, 1.0))
	tex.glow = _bake(func(p): return pow(clampf(1.0 - p.length(), 0.0, 1.0), 1.8), 128)
	tex.shade = _bake(func(p): return clampf((p.length() - 0.42) * 0.95, 0.0, 0.72), 128)
	tex.earth = _earth()
	tex.shard = _bake(func(p): return clampf(0.5 - (absf(p.y) * 3.2 + absf(p.x) - 0.92) * 32.0, 0.0, 1.0))

## Bare earth with a ragged, fading edge, so it blends into the stone floor.
func _earth() -> ImageTexture:
	var tile: Image = floor_tex.get_image().get_region(Rect2i(512, 0, 256, 256))
	tile.convert(Image.FORMAT_RGBA8)
	tile.resize(96, 96, Image.INTERPOLATE_LANCZOS)
	var img := Image.create(288, 288, false, Image.FORMAT_RGBA8)
	for i in 9:
		img.blit_rect(tile, Rect2i(0, 0, 96, 96), Vector2i(i % 3, i / 3) * 96)
	for y in 288:
		for x in 288:
			var p := Vector2(x - 143.5, y - 143.5) / 144.0
			var a := p.angle()
			var edge := 0.84 + 0.07 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 7.0) + 0.03 * sin(a * 13.0 + 2.0)
			var c := img.get_pixel(x, y)
			c.a = clampf((edge - p.length()) * 5.0, 0.0, 1.0)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _bake(alpha: Callable, size := 64) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, Color(1, 1, 1, alpha.call((Vector2(x, y) + Vector2(0.5, 0.5)) / size * 2.0 - Vector2.ONE)))
	return ImageTexture.create_from_image(img)

func show_sim(new_sim) -> void:
	sim = new_sim
	hero_tex = load(SPRITES % ("%s_%s" % [sim.hero_id, sim.attack_id]))
	motes.clear()
	shake = 0.0
	end_age = 0.0

func _calm() -> bool:
	return main != null and main.calm

func _process(dt: float) -> void:
	queue_redraw()
	if sim == null:
		return
	advance(dt)

func advance(dt: float) -> void:
	var over: bool = sim.state in ["won", "dead"]
	if sim.state == "levelup" or (main and not main.is_processing()):
		return
	clock += dt
	if over:
		end_age += dt
		for f in sim.fx:
			f.t += dt
		sim.fx = sim.fx.filter(func(f): return f.t < f.life)
		if sim.state == "won" and end_age < 1.0:
			burst(sim.boss.pos + Vector2(randf_range(-40, 40), randf_range(-50, 10)), 2, FIRE, 190.0, 0.7, 7.0)
	shake = maxf(shake - dt * 26.0, sim.jolt)
	sim.jolt = 0.0
	for f in sim.fx:
		if not f.has("seen"):
			f.seen = true
			_started(f)
	for b in sim.bolts:
		if b.blast > 0.0:
			mote(b.pos, -b.v * 0.12 + Vector2(randf_range(-30, 30), randf_range(-30, 30)), 0.35, 6.0 * b.size, FIRE)
	for s in sim.strikes:
		if s.life >= 0.3 and s.tags[1] in ["fire", "light"]:
			mote(fall_spot(s), Vector2(randf_range(-20, 20), -60), 0.4, 9.0, FIRE if s.tags[1] == "fire" else SPARK)
	for p in sim.trails:
		if randf() < dt * 7.0:
			mote(p.pos + Vector2(randf_range(-16, 16), 0), Vector2(0, -45), 0.5, 7.0, FIRE)
	if not over:
		step_dust -= dt
		if sim.still_t < 0.05 and step_dust <= 0.0:
			step_dust = 0.17
			mote(sim.pos + Vector2(randf_range(-6, 6), 4), Vector2(randf_range(-12, 12), -14), 0.4, 6.0, Color(0.5, 0.5, 0.55, 0.45))
		if sim.dash_t > 0.0:
			mote(sim.pos + Vector2(0, -20), Vector2.ZERO, 0.25, 15.0, Color(1.0, 0.85, 0.6, 0.35))
	for m in motes:
		m.t += dt
		m.pos += m.v * dt
		m.v *= 1.0 - 2.5 * dt
		m.v.y += m.fall * dt
	motes = motes.filter(func(m): return m.t < m.life)

func mote(p: Vector2, v: Vector2, life: float, r: float, c: Color, shape := "glow", fall := 0.0) -> void:
	if motes.size() < (MAX_MOTES / 3 if _calm() else MAX_MOTES):
		motes.append({"pos": p, "v": v, "t": 0.0, "life": life, "r": r, "c": c, "shape": shape, "fall": fall, "spin": randf() * TAU})

func burst(p: Vector2, n: int, c: Color, speed: float, life: float, r: float, shape := "glow", fall := 0.0) -> void:
	for i in n:
		mote(p, Vector2.from_angle(randf() * TAU) * speed * randf_range(0.3, 1.0), life * randf_range(0.6, 1.0), r * randf_range(0.6, 1.2), c, shape, fall)

## Particles thrown once, when an effect begins.
func _started(f: Dictionary) -> void:
	match f.kind:
		"fire":
			burst(f.pos, 9 if f.r < 100.0 else 20, FIRE, f.r * 2.6, 0.5, 13.0)
		"frost":
			burst(f.pos, 18, COLD, f.r * 2.4, 0.55, 9.0, "shard")
		"shock":
			burst(f.pos, 14, SPARK, f.r * 2.8, 0.35, 8.0, "shard")
		"burst", "slam":
			burst(f.pos, 10, Color(0.62, 0.6, 0.62, 0.8), f.r * 1.9, 0.5, 9.0, "disc", 260.0)
		"die":
			burst(f.pos + Vector2(0, -18), 5, BONEDUST, 170.0, 0.45, 6.0, "shard", 420.0)
		"hurt":
			burst(f.pos + Vector2(0, -20), 7, Color(0.8, 0.15, 0.12), 190.0, 0.4, 6.0, "disc", 420.0)
		"block":
			burst(f.pos + Vector2(0, -20), 9, BONEDUST, 220.0, 0.35, 7.0, "shard")

func fall_spot(s: Dictionary) -> Vector2:
	return s.pos + Vector2(170, -520) * (s.t / s.life)

static func facing_row(v: Vector2) -> int:
	return posmod(roundi(v.angle() / (TAU / 8.0)), 8)

## px is the drawn cell size. lift is how far above the feet the cell centre sits, as a share of px.
func _sprite(t: Texture2D, cell: int, col: int, row: int, p: Vector2, px: float, c := Color.WHITE, lift := 0.135, squash := 1.0) -> void:
	var box := Vector2(px * (2.0 - squash), px * squash)
	var feet := p + Vector2(0, px * (0.5 - lift))
	draw_texture_rect_region(t, Rect2(feet - Vector2(box.x * 0.5, box.y), box), Rect2(col * cell, row * cell, cell, cell), c)

func _stamp(t: String, p: Vector2, r: float, c: Color) -> void:
	draw_texture_rect(tex[t], Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, c)

func _flat(t: String, p: Vector2, r: float, c: Color) -> void:
	draw_texture_rect(tex[t], Rect2(p - Vector2(r, r * 0.55), Vector2(r, r * 0.55) * 2.0), false, c)

## Night closes in at the screen edges. The hud calls this below its own drawing.
func draw_dark(on: Control, area: Vector2) -> void:
	on.draw_texture_rect(tex.shade, Rect2(-area * 0.12, area * 1.24), false, Color(0.02, 0.02, 0.05))
	if sim.hp < sim.max_hp * 0.3 and sim.state == "run":
		on.draw_texture_rect(tex.shade, Rect2(-area * 0.12, area * 1.24), false, Color(0.6, 0.05, 0.04, 0.55))

func _draw() -> void:
	if sim == null:
		return
	var half := get_viewport_rect().size * 0.5
	origin = half - sim.pos
	if shake > 0.0 and not _calm():
		origin += Vector2(sin(clock * 91.0), cos(clock * 77.0)) * shake
	draw_set_transform(origin)
	var seen := Rect2(sim.pos - half, half * 2.0).grow(70.0)
	_ground(seen)
	_floor_effects()
	for o in sim.orbs:
		if seen.has_point(o.pos):
			var r: float = 6.0 + minf(o.xp, 8)
			_stamp("glow", o.pos, r * 2.2, Color(0.3, 0.75, 0.95, 0.3))
			_stamp("gem", o.pos + Vector2(0, sin(clock * 4.0 + o.pos.x) * 2.0), r, Color("59c7e8"))
	_actors(seen)
	_air_effects()

func _ground(seen: Rect2) -> void:
	draw_rect(seen, Color("08090d"))
	var s := 150.0
	var a := (seen.position / s).floor()
	var b := (seen.end / s).ceil()
	var props := []
	for x in range(int(a.x), int(b.x)):
		for y in range(int(a.y), int(b.y)):
			var c := Vector2(x + 0.5, y + 0.5) * s
			if c.length() < sim.ARENA + 40.0:
				var h := absi(hash(Vector2i(x, y)))
				var kind := 1 if h % 17 == 0 else 0
				draw_texture_rect_region(floor_tex, Rect2(Vector2(x, y) * s, Vector2(s, s)), Rect2(kind * 256, 0, 256, 256), Color(0.32, 0.33, 0.44))
				if h % 9 == 3:
					props.append([c + Vector2(h / 16 % 50 - 25, h / 1024 % 50 - 25), h / 64 % 10])
	for x in range(floori(a.x / 4.0) - 1, ceili(b.x / 4.0) + 1):
		for y in range(floori(a.y / 4.0) - 1, ceili(b.y / 4.0) + 1):
			var h := absi(hash(Vector2i(x, y + 900)))
			var p := Vector2(x + 0.5, y + 0.5) * s * 4.0 + Vector2(h / 16 % 200 - 100, h / 4096 % 200 - 100)
			if h % 2 == 0 and p.length() < sim.ARENA - 260.0:
				_stamp("earth", p, 220.0 + h / 64 % 90, Color(0.32, 0.33, 0.44))
	var flicker := 1.0 if _calm() else 0.9 + 0.1 * sin(clock * 7.0) * sin(clock * 3.1)
	_flat("glow", sim.pos, 330.0, Color(1.0, 0.68, 0.32, 0.2 * flicker))
	for p in props:
		if sim.boss == null or p[0].distance_to(sim.boss_center) > sim.BOSS_ARENA:
			var lit: bool = p[1] >= 7
			if lit:
				_flat("glow", p[0], 170.0, Color(1.0, 0.62, 0.25, 0.3 * (flicker if int(p[0].x) % 2 == 0 else 1.0)))
			_sprite(prop_tex, 160, p[1], 0, p[0], 125.0, Color(0.95, 0.82, 0.7) if lit else Color(0.5, 0.52, 0.62))

func _floor_effects() -> void:
	for p in sim.trails:
		_flat("glow", p.pos, 46.0, Color(1.0, 0.4, 0.1, 0.4 * minf(1.0, p.t)))
	if sim.has("chill"):
		_flat("glow", sim.pos, 240.0, Color(0.45, 0.75, 1.0, 0.16))
	if sim.boss:
		draw_arc(sim.boss_center, sim.BOSS_ARENA, 0, TAU, 96, Color("d9503f"), 8.0)
		for i in 24:
			var at: Vector2 = sim.boss_center + Vector2.from_angle(TAU * i / 24.0) * sim.BOSS_ARENA
			_stamp("glow", at + Vector2(0, -8), 24.0 + 4.0 * sin(clock * 9.0 + i * 2.0), Color(1.0, 0.35, 0.15, 0.55))
	for g in sim.telegraphs:
		if g.wait <= 0.0 and sim.state != "won":
			_stamp("disc", g.pos, g.r, Color(0.85, 0.2, 0.15, 0.22))
			_stamp("disc", g.pos, g.r * (1.0 - g.t / g.life), Color(0.95, 0.3, 0.2, 0.4))
			_stamp("ring", g.pos, g.r * 1.06, Color("ff6a4d"))
	if sim.boss and sim.boss.mode == "wind":
		draw_line(sim.boss.pos, sim.boss.pos + sim.boss.dir * 550.0, Color(0.95, 0.3, 0.2, 0.35), 92.0)
	for z in sim.zones:
		_stamp("disc", z.pos, z.r, Color(0.35, 0.75, 0.45, 0.14))
		for i in 3:
			_stamp("ring", z.pos, z.r * fmod(z.t * 0.9 + i / 3.0, 1.0), Color(0.5, 0.9, 0.55, 0.5))
	for s in sim.strikes:
		if s.life > 0.15:
			var c: Color = {"fire": FIRE, "cold": COLD, "light": SPARK}.get(s.tags[1], BONEDUST)
			_stamp("ring", s.pos, s.r, Color(c, 0.35))
			_stamp("ring", s.pos, s.r * (s.t / s.life), Color(c, 0.8))

func _actors(seen: Rect2) -> void:
	var list := []
	for e in sim.enemies:
		if seen.has_point(e.pos):
			list.append([e.pos.y, 0, e])
			_flat("disc", e.pos, sim.KINDS[e.kind].r * 0.95, Color(0, 0, 0, 0.42))
			if e.lit:
				_stamp("disc", e.pos, sim.BOMB_R, Color(0.95, 0.3, 0.2, 0.25))
				_stamp("ring", e.pos, sim.BOMB_R * 1.06, Color("ff6a4d"))
	for f in sim.fx:
		if f.kind == "die":
			list.append([f.pos.y - 6.0, 1, f])
	for g in sim.minions:
		_flat("disc", g.pos, 26.0 if g.kind == "golem" else 15.0, Color(0, 0, 0, 0.42))
		_flat("ring", g.pos, 34.0 if g.kind == "golem" else 20.0, Color(0.35, 0.95, 0.75, 0.6))
		list.append([g.pos.y, 2, g])
	if sim.boss:
		list.append([sim.boss.pos.y, 3, sim.boss])
	list.append([sim.pos.y, 4, null])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for it in list:
		match it[1]:
			0: _enemy(it[2])
			1: _corpse(it[2])
			2: _minion(it[2])
			3: _boss(it[2])
			4: _hero()

func _enemy(e) -> void:
	var c := Color(0.92, 0.9, 0.95)
	if e.frozen > 0.0:
		c = Color(0.5, 0.85, 1.6)
	elif e.lit:
		c = Color(2.2, 0.7, 0.4) if int(e.shoot * 16.0) % 2 == 0 else Color(1.4, 0.5, 0.3)
	elif e.kind == sim.BOMBER:
		c = Color(1.5, 0.62, 0.42)
	elif e.burn_t > 0.0:
		c = Color(0.8, 1.25, 0.6) if sim.has("venom") else Color(1.35, 0.8, 0.6)
	var squash := 1.0
	if e.flash > 0.0:
		c = Color(1.7, 1.65, 1.6)
		squash = 0.88
	var to: Vector2 = sim.pos - e.pos
	var t: float = 0.0 if e.frozen > 0.0 else clock
	var col := int(t * 11.0 + e.get_instance_id() % 97) % 8
	if e.kind == sim.SPITTER and e.shoot > 2.35:
		col = MON_ATTACK + clampi(int((2.8 - e.shoot) / 0.45 * 6.0), 0, 5)
	elif to.length() < 58.0 and e.kind != sim.BOMBER and e.frozen <= 0.0:
		col = MON_ATTACK + int(t * 10.0) % 6
	var sheet: int = 0 if e.kind == sim.BOMBER else e.kind
	_sprite(monster_tex, 96, col, sheet * 8 + facing_row(to), e.pos, 140.0 if e.kind == sim.BRUTE else 96.0, c, 0.135, squash)
	if e.shock_t > 0.0 and int(clock * 9.0 + e.pos.x) % 3 == 0:
		var from: Vector2 = e.pos + Vector2(randf_range(-14, 14), -44)
		draw_line(from, e.pos + Vector2(randf_range(-14, 14), -14), Color(0.75, 0.87, 1.0, 0.9), 2.5)
	if e.frozen > 0.0:
		_stamp("shard", e.pos + Vector2(0, -24), 26.0, Color(0.8, 0.95, 1.0, 0.5))

func _corpse(f: Dictionary) -> void:
	var k: float = f.t / f.life
	var sheet: int = 0 if f.who == sim.BOMBER else f.who
	var slide: Vector2 = f.push * 0.12 * (1.0 - (1.0 - k) * (1.0 - k))
	_sprite(monster_tex, 96, MON_DEATH + mini(5, int(k * 9.0)), sheet * 8 + facing_row(Vector2.from_angle(f.ang)), f.pos + slide,
		140.0 if f.who == sim.BRUTE else 96.0, Color(0.75, 0.72, 0.76, clampf(2.6 - 2.6 * k, 0.0, 1.0)))

func _minion(g) -> void:
	var fade := clampf(g.t * 1.5, 0.0, 1.0)
	if g.kind == "totem":
		_sprite(prop_tex, 160, 4, 0, g.pos, 130.0 * minf(1.0, g.age * 3.0), Color(1.2, 0.8, 0.6, fade))
		var hot := 1.0 if g.since > 0.2 else 1.7
		_stamp("glow", g.pos + Vector2(0, -52), 34.0 * hot, Color(1.0, 0.5, 0.15, 0.75 * fade))
		return
	var big: bool = g.kind == "golem"
	var col := int(clock * (7.0 if big else 11.0) + g.get_instance_id() % 97) % 8 if g.moving else 0
	if g.age < 0.6:
		col = MON_RISE + mini(5, int(g.age * 10.0))
	elif g.since < 0.4:
		col = MON_ATTACK + mini(5, int(g.since * 15.0))
	var c := Color(0.75, 1.0, 0.85, fade) if big else Color(0.6, 1.3, 1.05, fade)
	_sprite(monster_tex, 96, col, (24 if big else 0) + facing_row(g.dir), g.pos, 190.0 if big else 92.0, c)

func _boss(b) -> void:
	_flat("disc", b.pos, b.r * 1.1, Color(0, 0, 0, 0.45))
	var row := facing_row(b.dir)
	if sim.state == "won":
		_sprite(boss_tex, 200, 14 + mini(5, int(end_age * 6.0)), row, b.pos, 366.0, Color(1.2, 0.8, 0.7, clampf(3.0 - end_age * 2.0, 0.0, 1.0)), 0.087)
		return
	_flat("ring", b.pos, b.r * 1.5, Color(0.9, 0.3, 0.2, 0.7) if sim.enraged() else Color(0.65, 0.45, 0.9, 0.6))
	var c := Color(1.5, 0.75, 0.65) if sim.enraged() else Color(0.95, 0.85, 1.15)
	if b.flash > 0.0:
		c = Color(1.5, 1.4, 1.5)
	var col := int(clock * 8.0) % 8
	if b.mode == "wind":
		col = 9
	elif b.mode == "charge":
		col = 12
	elif sim.telegraphs.any(func(g): return g.wait <= 0.0):
		col = 8 + int(clock * 7.0) % 6
	_sprite(boss_tex, 200, col, row, b.pos, 366.0, c, 0.087)

func _hero() -> void:
	_flat("disc", sim.pos, 18.0, Color(0, 0, 0, 0.45))
	var look: Vector2 = sim.facing
	if sim.state == "dead":
		_sprite(hero_tex, 128, HERO_DEATH + mini(5, int(end_age * 7.0)), facing_row(look), sim.pos, 118.0)
		return
	_flat("ring", sim.pos, 24.0, Color(1.0, 0.45, 0.3, 0.9) if sim.rage_t > 0.0 else Color(0.95, 0.78, 0.4, 0.75))
	var c := Color.WHITE
	if sim.rage_t > 0.0:
		c = Color(1.5, 0.8, 0.7)
	if sim.invuln > 0.0 and int(clock * 20.0) % 2 == 0:
		c = Color(1.5, 1.5, 1.5)
	var col := HERO_RUN + int(clock * 13.0) % 8
	var swing: float = minf(0.4, sim.attack_time())
	if sim.cyclone_t > 0.0:
		look = Vector2.from_angle(clock * 22.0)
		col = HERO_ATTACK + 4
	elif sim.attack_age < swing:
		look = sim.aim_dir
		col = HERO_ATTACK + clampi(int(sim.attack_age / swing * 8.0), 0, 7)
	elif sim.still_t > 0.05:
		col = int(clock * 4.0) % 4
	var hop := 0.0
	if sim.dash_t > 0.0 and sim.dash_kind == "leap":
		hop = sin(sim.dash_t / 0.26 * PI) * 46.0
	_sprite(hero_tex, 128, col, facing_row(look), sim.pos - Vector2(0, hop), 118.0, c)
	if sim.has("stone") and sim.stone_next <= 0.0:
		_stamp("ring", sim.pos + Vector2(0, -22), 36.0, Color(0.85, 0.82, 0.75, 0.45))
	if sim.empowered:
		_stamp("glow", sim.pos + sim.facing * 18.0 + Vector2(0, -24), 26.0, Color(1.0, 0.85, 0.5, 0.7))

## A curved blade shape: thick at the front, thin at the tail.
func _crescent(c: Vector2, r: float, tail: float, head: float, width: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var n := 14
	for i in n + 1:
		pts.append(c + Vector2.from_angle(lerpf(tail, head, float(i) / n)) * r)
		cols.append(Color(col, col.a * i / n))
	for i in range(n, -1, -1):
		pts.append(c + Vector2.from_angle(lerpf(tail, head, float(i) / n)) * (r - 0.5 - width * sin(PI * 0.9 * i / n + 0.05)))
		cols.append(Color(col, col.a * 0.25 * i / n))
	draw_polygon(pts, cols)

func _bolt_line(from: Vector2, to: Vector2, fade: float) -> void:
	var pts := PackedVector2Array([from])
	var n := maxi(3, int(from.distance_to(to) / 28.0))
	var side := (to - from).normalized().orthogonal()
	for i in range(1, n):
		pts.append(from.lerp(to, float(i) / n) + side * randf_range(-13.0, 13.0))
	pts.append(to)
	draw_polyline(pts, Color(0.45, 0.6, 1.0, 0.4 * fade), 11.0)
	draw_polyline(pts, Color(0.93, 0.96, 1.0, fade), 3.0)

func _air_effects() -> void:
	var chest: Vector2 = sim.pos + Vector2(0, -20)
	for m in motes:
		var k: float = m.t / m.life
		var c := Color(m.c, m.c.a * (1.0 - k))
		if m.shape == "shard":
			draw_set_transform(origin + m.pos, m.v.angle())
			_stamp("shard", Vector2.ZERO, m.r * 1.4, c)
			draw_set_transform(origin)
		else:
			_stamp(m.shape, m.pos, m.r * (1.0 - 0.5 * k), c)
	for b in sim.bolts:
		if b.blast > 0.0:
			_stamp("glow", b.pos, 30.0 * b.size, Color(1.0, 0.45, 0.15, 0.7))
			_stamp("disc", b.pos, 7.0 * b.size, Color("ffe9b8"))
		elif b.main and sim.atk.arc > 0.0:
			# Spirit Blade: a flying cut.
			var turn: float = b.v.angle()
			_crescent(b.pos - b.v.normalized() * 24.0, 30.0 * b.size, turn - 1.1, turn + 0.2, 13.0 * b.size, Color(0.75, 0.9, 1.0, 0.9))
			_crescent(b.pos - b.v.normalized() * 24.0, 30.0 * b.size, turn + 1.1, turn - 0.2, 13.0 * b.size, Color(0.75, 0.9, 1.0, 0.9))
		else:
			# The tail grows with speed, so fast and slow projectiles look different.
			var back: Vector2 = b.pos - b.v * 0.05
			draw_line(back, b.pos, Color(0.85, 0.95, 0.8, 0.35), 8.0 * b.size)
			draw_line(back.lerp(b.pos, 0.4), b.pos, Color("f4fbe6"), 3.5 * b.size)
			_stamp("shard", b.pos, 8.0 * b.size, Color("f4fbe6"))
	if sim.ward_t > 0.0:
		var r: float = 125.0 * sim.area()
		_stamp("glow", sim.pos, r * 1.2, Color(0.5, 0.8, 1.0, 0.22))
		for i in 4:
			var a := clock * 3.4 + TAU * i / 4.0
			_crescent(sim.pos, r * (0.82 + 0.05 * i), a, a + 1.5, 13.0, Color(0.8, 0.95, 1.0, 0.7))
	if sim.blades_t > 0.0:
		for p in sim.blade_spots():
			var a: float = (p - sim.pos).angle()
			_crescent(sim.pos, (p - sim.pos).length() + 14.0, a - 0.75, a, 20.0, Color(0.7, 0.8, 1.0, 0.45))
			draw_set_transform(origin + p, a + PI / 2)
			_stamp("shard", Vector2.ZERO, 34.0, Color(0.92, 0.95, 1.0))
			draw_set_transform(origin)
	if sim.cyclone_t > 0.0:
		for i in 3:
			var a: float = clock * 15.0 + TAU * i / 3.0
			_crescent(chest, 128.0 * sim.area(sim.main_id == "cyclone") - i * 18.0, a, a + 2.2, 26.0, Color(1.0, 0.9, 0.7, 0.75))
	if sim.has("wisp") and sim.state != "dead":
		var w: Vector2 = sim.wisp_spot()
		_stamp("glow", w, 24.0, Color(0.5, 0.95, 0.9, 0.8))
		_stamp("disc", w, 5.0, Color.WHITE)
	for s in sim.strikes:
		if s.life >= 0.3 and s.tags[1] in ["fire", "light"]:
			var c: Color = FIRE if s.tags[1] == "fire" else SPARK
			var size: float = s.r * 0.22
			_stamp("glow", fall_spot(s), size * 2.4, Color(c, 0.8))
			_stamp("disc", fall_spot(s), size * 0.75, Color("fff1cf") if s.tags[1] == "fire" else Color.WHITE)
	for f in sim.fx:
		_effect(f, chest)
	for s in sim.shots:
		_stamp("glow", s.pos, 22.0, Color(1.0, 0.35, 0.2, 0.65))
		_stamp("disc", s.pos, 9.0, Color("ff7a4a"))
		_stamp("disc", s.pos, 4.5, Color("fff0d8"))
	for f in sim.fx:
		if f.kind == "num" and not _calm():
			_damage_number(f)

func _damage_number(f: Dictionary) -> void:
	var k: float = f.t / f.life
	var at: Vector2 = f.pos - Vector2(40, 34.0 * (1.0 - (1.0 - k) * (1.0 - k)))
	var px := 26 if f.big else 19
	var fade := clampf(2.5 - 2.5 * k, 0.0, 1.0)
	draw_string_outline(main.hud.Look.strong, at, f.text, HORIZONTAL_ALIGNMENT_CENTER, 80, px, 5, Color(0.05, 0.04, 0.05, fade))
	draw_string(main.hud.Look.strong, at, f.text, HORIZONTAL_ALIGNMENT_CENTER, 80, px, Color(1.0, 0.75, 0.3, fade) if f.big else Color(0.93, 0.9, 0.83, fade))

func _effect(f: Dictionary, chest: Vector2) -> void:
	var k: float = f.t / f.life
	var fade := 1.0 - k
	var grow: float = f.r * (0.45 + 0.55 * (1.0 - fade * fade))
	match f.kind:
		"slash":
			# Swings alternate sides, so a chain of attacks reads as a rhythm.
			var side := -1.0 if sim.combo % 2 == 0 else 1.0
			var head: float = f.ang + side * lerpf(-1.2, 1.2, minf(1.0, k * 1.7))
			_crescent(chest, f.r * 0.92, head - side * 1.5, head, f.r * 0.34, Color(1, 0.96, 0.85, fade))
		"spin":
			var head: float = f.ang + TAU * k
			_crescent(chest, f.r * 0.95, head - 3.0, head, f.r * 0.32, Color(1, 0.82, 0.62, fade))
		"wave":
			_stamp("ring", f.pos, grow, Color(1, 0.82, 0.45, fade))
			_stamp("glow", f.pos, grow, Color(1, 0.7, 0.35, 0.3 * fade))
		"fire":
			_stamp("glow", f.pos, grow * 1.5, Color(1.0, 0.4, 0.1, 0.8 * fade))
			_stamp("glow", f.pos, grow * 0.8, Color(1.0, 0.9, 0.6, fade * fade))
			_stamp("ring", f.pos, grow, Color(1.0, 0.6, 0.25, 0.6 * fade))
		"frost":
			_stamp("glow", f.pos, grow * 1.3, Color(0.5, 0.85, 1.0, 0.7 * fade))
			for i in 12:
				draw_set_transform(origin + f.pos, TAU * i / 12.0)
				_stamp("shard", Vector2(grow * 0.72, 0), f.r * 0.27, Color(0.85, 0.97, 1.0, fade))
			draw_set_transform(origin)
		"shock":
			_stamp("glow", f.pos, grow * 1.3, Color(0.55, 0.7, 1.0, 0.8 * fade))
			for i in 5:
				_bolt_line(f.pos, f.pos + Vector2.from_angle(TAU * i / 5.0 + f.pos.x) * grow, fade)
		"burst":
			_stamp("glow", f.pos, grow * 1.2, Color(0.9, 0.85, 0.75, 0.5 * fade))
			_stamp("ring", f.pos, grow, Color(0.95, 0.9, 0.8, fade))
			for i in 7:
				var a: float = TAU * i / 7.0 + f.pos.y
				draw_line(f.pos + Vector2.from_angle(a) * grow * 0.25, f.pos + Vector2.from_angle(a + 0.12) * grow * 0.9, Color(0.05, 0.05, 0.07, 0.75 * fade), 5.0 * fade + 1.0)
		"slam":
			_stamp("disc", f.pos, f.r, Color(1, 0.4, 0.25, 0.5 * fade))
			_stamp("ring", f.pos, f.r * (1.0 + 0.25 * k), Color(1, 0.7, 0.5, fade))
		"zap":
			_bolt_line(f.pos + Vector2(26, -330), f.pos, fade)
			_stamp("glow", f.pos, 44.0, Color(0.6, 0.75, 1.0, fade))
		"arc":
			_bolt_line(f.from + Vector2(0, -20), f.pos + Vector2(0, -20), fade)
		"cast":
			# A trigger fired: a candle-coloured rune ring snaps shut on the hero.
			_stamp("ring", sim.pos + Vector2(0, -20), f.r * (1.5 - k), Color(1.0, 0.75, 0.35, fade))
			for i in 4:
				_stamp("shard", sim.pos + Vector2(0, -20) + Vector2.from_angle(TAU * i / 4.0 + k * 2.0) * f.r * (1.5 - k), 9.0, Color(1.0, 0.85, 0.5, fade))
		"dash":
			_flat("ring", f.pos, 20.0 + 40.0 * k, Color(1, 0.85, 0.6, 0.6 * fade))
		"block":
			_stamp("ring", sim.pos + Vector2(0, -22), f.r * (1.0 + 0.6 * k), Color(0.95, 0.92, 0.85, fade))
		"hurt":
			_stamp("ring", sim.pos, f.r * (0.6 + k), Color(1, 0.25, 0.2, fade))
