extends Control
## What the player sees over the fight: life globe, boss bar, skill buttons, and what works without one.
## It only draws. Touch input lives in hud.gd.

const Data = preload("res://scripts/data.gd")
const Look = preload("res://scripts/look.gd")
const Trials = preload("res://scripts/trials.gd")
const IRON := Color("3a3d49")
const IRON_LIT := Color("6b6f7f")
const SOUL := Color("a9c9ee") # soul shield
const GLOBE := Vector2(104, 90)
const GLOBE_R := 58.0

var hud
var main
var clock := 0.0
var life := 1.0      # life shown by the pale layer, it trails the real value
var boss_life := 1.0
var ready_flash := [0.0, 0.0, 0.0]
var angry_t := 0.0
var was_angry := false
var boss_seen = null # several bosses can come in one run
const MAP_CELL := 4.6  # size of one cell on the small map
var map_picture: ImageTexture
var map_of = null
var map_seen := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func begin() -> void:
	life = 1.0
	boss_life = 1.0
	was_angry = false
	angry_t = 0.0

func _process(dt: float) -> void:
	queue_redraw()
	var sim = main.sim
	if sim == null:
		return
	clock += dt
	life = maxf(sim.hp / sim.max_hp, move_toward(life, sim.hp / sim.max_hp, dt * 0.45))
	if sim.boss != boss_seen:
		boss_seen = sim.boss
		boss_life = 1.0
		was_angry = false
		angry_t = 0.0
	if sim.boss:
		boss_life = maxf(sim.boss.hp / sim.boss.max_hp, move_toward(boss_life, sim.boss.hp / sim.boss.max_hp, dt * 0.25))
		if sim.enraged() and not was_angry:
			was_angry = true
			angry_t = 1.8
	angry_t = maxf(0.0, angry_t - dt)
	for i in sim.skills.size():
		var left: float = sim.cooldown[sim.skills[i]]
		ready_flash[i] = 0.35 if left > 0.0 else maxf(0.0, ready_flash[i] - dt)

func _text(at: Vector2, s: String, px: int, color := Look.BONE, width := 200.0, font: Font = Look.strong) -> void:
	var from := at - Vector2(width * 0.5, 0)
	draw_string_outline(font, from, s, HORIZONTAL_ALIGNMENT_CENTER, width, px, 6, Color(0.03, 0.03, 0.05, 0.9 * color.a))
	draw_string(font, from, s, HORIZONTAL_ALIGNMENT_CENTER, width, px, color)

func _draw() -> void:
	var sim = main.sim
	if sim == null:
		return
	main.view.draw_dark(self, size)
	_globe(sim)
	_sockets(sim)
	_experience(sim)
	if sim.boss:
		_boss(sim)
	else:
		_timer(sim)
		var chief = sim.chief()
		if chief:
			_chief(chief)
	_corner(sim)
	_blessings(sim)
	if sim.boss == null and not sim.duel:
		_map(sim)
	if hud.panel:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.04, 0.06, 0.84))
		return
	_banner(sim)
	for i in sim.skills.size():
		_button(sim, i)
	_main_button(sim)
	if hud.stick_id != -1:
		draw_circle(hud.stick_from, hud.STICK, Color(Look.BONE, 0.07))
		draw_arc(hud.stick_from, hud.STICK, 0, TAU, 40, Color(Look.BONE, 0.3), 2.0)
		var knob: Vector2 = hud.stick_from + hud.stick * hud.STICK
		draw_circle(knob, 32, Color(IRON, 0.85))
		draw_arc(knob, 30, 0, TAU, 32, Look.BONE, 2.5)

# --- shapes ------------------------------------------------------------------

func _octagon(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 8:
		out.append(c + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r)
	return out

## Cut iron plate with a lit upper edge.
func _plate(c: Vector2, r: float, rim: Color) -> void:
	draw_colored_polygon(_octagon(c + Vector2(0, 5), r + 3.0), Look.EDGE)
	draw_colored_polygon(_octagon(c, r + 2.0), rim)
	draw_colored_polygon(_octagon(c, r - 3.0), Color(0.1, 0.105, 0.13, 0.96))

func _icon(id: String, c: Vector2, half: float, tint: Color) -> void:
	draw_texture_rect(hud._icon(id), Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), false, tint)

## The part of a circle below a waving surface. k is how full it is.
func _liquid(c: Vector2, r: float, k: float, tint: Color, wave: float) -> void:
	k = clampf(k, 0.0, 1.0)
	if k <= 0.01:
		return
	if k >= 0.995:
		draw_circle(c, r, tint)
		return
	var top := r - 2.0 * r * k
	var half := acos(clampf(top / r, -1.0, 1.0)) # angle from straight down to the edge of the surface
	var pts := PackedVector2Array()
	for i in 25:
		var a := PI * 0.5 - half + 2.0 * half * i / 24.0
		pts.append(c + Vector2.from_angle(a) * r)
	var from := pts[24]
	var to := pts[0]
	for i in range(1, 10):
		var p := from.lerp(to, i / 10.0)
		pts.append(p + Vector2(0, sin(clock * 3.0 + i * 0.9) * wave * sin(PI * i / 10.0) * minf(1.0, k * 6.0)))
	draw_colored_polygon(pts, tint)

## Iron over the upper part of the globe. part is how much of its height it covers.
func _lid(part: float) -> void:
	var r := GLOBE_R - 1.0
	var y := -r + 2.0 * r * clampf(part, 0.0, 1.0)
	var half := acos(clampf(-y / r, -1.0, 1.0)) # angle from straight up to the edge
	var pts := PackedVector2Array()
	for i in 25:
		pts.append(GLOBE + Vector2.from_angle(-PI * 0.5 - half + 2.0 * half * i / 24.0) * r)
	draw_colored_polygon(pts, Color("2a2c35"))
	draw_line(pts[0], pts[24], IRON_LIT, 3.0)

func _globe(sim) -> void:
	var k: float = sim.hp / sim.max_hp
	draw_circle(GLOBE + Vector2(0, 5), GLOBE_R + 11.0, Look.EDGE)
	draw_circle(GLOBE, GLOBE_R + 9.0, IRON)
	draw_arc(GLOBE, GLOBE_R + 7.0, PI * 1.05, PI * 1.95, 32, IRON_LIT, 3.0)
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i
		var out := Vector2.from_angle(a)
		var side := out.orthogonal() * 9.0
		var base := GLOBE + out * (GLOBE_R + 5.0)
		draw_colored_polygon(PackedVector2Array([base - side, base + out * 19.0, base + side]), IRON_LIT)
	draw_circle(GLOBE, GLOBE_R, Color("1a0d0e"))
	var wave := 0.0 if main.calm else 2.5
	_liquid(GLOBE, GLOBE_R - 1.0, life, Color("e8b7a0"), wave)
	var beat := 0.0 if not sim.danger() or main.calm else 0.25 * (0.5 + 0.5 * sin(clock * 9.0))
	_liquid(GLOBE, GLOBE_R - 1.0, k, Color("a3231f").lightened(beat), wave)
	var hollow: bool = sim.has("hollow")
	var whole: float = maxf(1.0, sim.max_shield)
	if hollow:
		# Nothing is left of the blood, so the soul shield fills the globe.
		draw_circle(GLOBE, GLOBE_R, Color("0d1118"))
		_liquid(GLOBE, GLOBE_R - 1.0, sim.shield / whole, SOUL.darkened(0.45).lightened(beat), wave)
	# What the auras lock is covered by iron from the top.
	var locked: float = sim.soul_lock / whole if hollow else sim.hp_lock
	if locked > 0.0:
		_lid(locked)
	draw_arc(GLOBE, GLOBE_R - 9.0, PI * 1.12, PI * 1.5, 16, Color(1, 1, 1, 0.22), 6.0)
	if hollow:
		_text(GLOBE + Vector2(0, 11), str(ceili(sim.shield)), 36, Look.BONE, 110)
	else:
		_text(GLOBE + Vector2(0, 11), str(ceili(sim.hp)), 36, Look.BONE, 110)
		if sim.max_shield > 0.0:
			# The soul shield runs around the globe and takes hits first.
			draw_arc(GLOBE, GLOBE_R + 4.0, -PI / 2, PI * 1.5, 48, Color("151a24"), 8.0)
			draw_arc(GLOBE, GLOBE_R + 4.0, -PI / 2, -PI / 2 + TAU * clampf(sim.shield / whole, 0.0, 1.0), 48, SOUL, 6.0)
			_text(GLOBE + Vector2(0, 34), "+%d" % ceili(sim.shield), 21, SOUL, 90)
	var plate := Rect2(GLOBE.x - 38, GLOBE.y + GLOBE_R + 2, 76, 30)
	draw_rect(plate.grow(2.0), Look.EDGE)
	draw_rect(plate, IRON)
	_text(Vector2(GLOBE.x, plate.end.y - 7), "Lv %d" % sim.level, 21, Look.BONE, 76)

## What works without a finger, in one row at the foot of the screen between the thumbs: each trigger with the
## skills it casts, the auras, and a passive that has to recover. The whole build is on the pause screen.
func _sockets(sim) -> void:
	var stones: Array = sim.passives.filter(func(id): return id == "stone")
	var n: int = sim.auras.size() + stones.size()
	for c in sim.chains:
		n += c.links.size() + 1
	if n == 0:
		return
	# Between the stick and the buttons. A very full build makes the row smaller instead of wider.
	var left := 330.0
	var room: float = size.x - 370.0 - left
	var groups: int = sim.chains.size() + int(not sim.auras.is_empty()) + int(not stones.is_empty())
	var k := minf(1.0, room / (n * 48.0 + (groups - 1) * 16.0))
	var x := left + (room - (n * 48.0 + (groups - 1) * 16.0) * k) * 0.5 + 24.0 * k
	var y := size.y - 48.0
	for chain in sim.chains:
		var last: float = x + chain.links.size() * 48.0 * k
		draw_line(Vector2(x, y), Vector2(last, y), Look.EDGE, 11.0 * k)
		draw_line(Vector2(x, y), Vector2(last, y), IRON_LIT, 4.0 * k)
		# The rim of the trigger fills up again after the chain ran.
		var part: float = 0.0 if chain.step >= 0 else clampf(1.0 - chain.wait / sim.chain_time(chain), 0.0, 1.0)
		var c := Vector2(x, y)
		draw_circle(c + Vector2(0, 3), 21.0 * k, Look.EDGE)
		draw_circle(c, 19.5 * k, Color("17181e"))
		_icon(chain.trigger, c, 12.5 * k, Look.BONE if part >= 1.0 else Color(1, 1, 1, 0.45))
		draw_arc(c, 19.0 * k, 0, TAU, 28, IRON_LIT, 2.5)
		draw_arc(c, 19.0 * k, -PI / 2, -PI / 2 + TAU * part, 28, Look.CANDLE, 3.0)
		for i in chain.links.size():
			x += 48.0 * k
			# The skill that was cast last while the chain runs is lit.
			var now: bool = chain.step == i + 1 or (chain.step < 0 and i == chain.links.size() - 1 and chain.wait > sim.chain_time(chain) - 0.15)
			Look.frame(self, "skill", Vector2(x, y), 21.0 * k, Look.CANDLE if now else IRON_LIT)
			_icon(chain.links[i].id, Vector2(x, y), 13.0 * k, Look.BONE if part >= 1.0 or now else Color(1, 1, 1, 0.45))
		x += 64.0 * k
	# One that found too little life to lock stays dark.
	for a in sim.auras:
		Look.frame(self, "aura", Vector2(x, y), 20.0 * k, Look.CANDLE if a.lit else IRON_LIT)
		_icon(a.id, Vector2(x, y), 11.5 * k, Look.BONE if a.lit else Color(1, 1, 1, 0.25))
		x += 48.0 * k
	if not sim.auras.is_empty():
		x += 16.0 * k
	for id in stones:
		Look.frame(self, "passive", Vector2(x, y), 23.0 * k, IRON_LIT)
		_icon(id, Vector2(x, y), 11.0 * k, Color(1, 1, 1, 0.3) if sim.stone_next > 0.0 else Look.BONE)

func _experience(sim) -> void:
	var y := size.y - 11.0
	draw_rect(Rect2(0, y - 3, size.x, 14), Look.EDGE)
	draw_rect(Rect2(0, y, size.x * clampf(float(sim.xp) / sim.xp_need(), 0, 1), 8), Color("5f9fb5"))
	for i in range(1, 10):
		draw_rect(Rect2(size.x * i / 10.0 - 1, y, 2, 8), Look.EDGE)

func _timer(sim) -> void:
	# A gravestone: arched top, flat foot.
	var c := Vector2(size.x * 0.5, 0)
	for layer in [[6.0, Look.EDGE], [2.0, IRON_LIT], [0.0, Look.STONE]]:
		var g: float = layer[0]
		var pts := PackedVector2Array([c + Vector2(-66 - g, -4), c + Vector2(66 + g, -4)])
		for i in 13:
			pts.append(c + Vector2(cos(PI * i / 12.0) * (66 + g), 44 + sin(PI * i / 12.0) * (24 + g)))
		draw_colored_polygon(pts, layer[1])
	if sim.duel:
		# No countdown on these maps, only how many bosses are left.
		var all: int = Data.MAPS[sim.map_id].bosses.size()
		_text(c + Vector2(0, 42), "%d of %d" % [mini(sim.fallen + 1, all), all] if all > 1 else "Duel", 32, Look.BONE, 130, Look.title)
	else:
		_text(c + Vector2(0, 40), hud._clock(sim.time), 36, Look.BONE, 130, Look.title)
	# What has to be done next, since the boss waits behind two seals.
	var next := "Level %d" % sim.level_map
	if not sim.duel:
		next = ["Go to the boss", "1 seal left", "2 seals left"][sim.seals]
	_text(c + Vector2(0, 61), next, 17, Look.CANDLE if not sim.duel and sim.seals == 0 else Look.BONE, 130, Look.body)

## The part of the map around the hero that was already seen. Seals and the boss are marked from the start.
func _map(sim) -> void:
	var land = sim.land
	if sim != map_of or land.seen_n != map_seen:
		map_of = sim
		map_seen = land.seen_n
		var data := PackedByteArray()
		data.resize(land.w * land.h * 4)
		for n in land.w * land.h:
			if land.seen[n] == 1 and land.open[n] == 1:
				data[n * 4] = 150
				data[n * 4 + 1] = 148
				data[n * 4 + 2] = 160
				data[n * 4 + 3] = 255
		map_picture = ImageTexture.create_from_image(Image.create_from_data(land.w, land.h, false, Image.FORMAT_RGBA8, data))
	var box := Rect2(size.x - 210, 92, 182, 132)
	draw_rect(box, Color(Look.NIGHT, 0.82))
	var here: Vector2 = (sim.pos - land.base) / land.CELL
	var span := box.size / MAP_CELL
	# Cut to the part that exists, so nothing is stretched at the border.
	var from := (here - span * 0.5).max(Vector2.ZERO)
	var to := (here + span * 0.5).min(Vector2(land.w, land.h))
	if to.x > from.x and to.y > from.y:
		draw_texture_rect_region(map_picture, Rect2(box.get_center() + (from - here) * MAP_CELL, (to - from) * MAP_CELL), Rect2(from, to - from))
	for p in sim.prizes:
		if not p.used and land.seen[land.index(p.pos)] == 1:
			var c: Vector2 = box.get_center() + (p.pos - sim.pos) / land.CELL * MAP_CELL
			if box.grow(-5).has_point(c):
				draw_circle(c, 5.0, Look.EDGE)
				draw_circle(c, 3.5, Look.CANDLE)
	for g in sim.guards:
		if not g[2]:
			_pin(box, (g[0] - sim.pos) / land.CELL * MAP_CELL, 6.0, Color("e0644f"))
	var chief = sim.chief()
	if chief:
		_pin(box, (chief.pos - sim.pos) / land.CELL * MAP_CELL, 6.0, Color("e0644f"))
	_pin(box, (land.goal - sim.pos) / land.CELL * MAP_CELL, 9.0, Color("e0644f") if sim.seals > 0 else Look.CANDLE)
	draw_circle(box.get_center(), 5.5, Look.EDGE)
	draw_circle(box.get_center(), 4.0, Look.BONE)
	draw_rect(box, IRON_LIT, false, 2.0)

## A diamond on the small map. Too far away, it stays at the border and shows the direction.
func _pin(box: Rect2, off: Vector2, r: float, tint: Color) -> void:
	var half := box.size * 0.5 - Vector2(r + 3.0, r + 3.0)
	var k := maxf(absf(off.x) / half.x, absf(off.y) / half.y)
	var c := box.get_center() + (off / k if k > 1.0 else off)
	for layer in [[r + 2.5, Look.EDGE], [r, tint]]:
		var g: float = layer[0]
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -g), c + Vector2(g, 0), c + Vector2(0, g), c + Vector2(-g, 0)]), layer[1])

## Shrines and shouts that still work, with the seconds or uses they have left.
func _blessings(sim) -> void:
	var y := 56.0
	for row in [[sim.might_t, "Might"], [sim.haste_t, "Haste"], [sim.war_t, "War"], [sim.iron_t, "Iron"], [float(sim.dread_n), "Dread"]]:
		if row[0] > 0.0:
			draw_rect(Rect2(196, y - 20, 112, 27), Color(Look.NIGHT, 0.82))
			_text(Vector2(252, y), "%s %d" % [row[1], ceili(row[0])], 20, Look.CANDLE, 108)
			y += 31.0
	# Powers taken from elites stand beside them, four in a column.
	var i := 0
	for id in sim.lent:
		var at := Vector2(382 + 124 * (i / 4), 56 + 31 * (i % 4))
		draw_rect(Rect2(at.x - 59, at.y - 20, 118, 27), Color(Look.NIGHT, 0.82))
		_text(at, "%s %d" % [Data.ELITES[id].name, ceili(sim.lent[id])], 20, Color("e2c4ff"), 114)
		i += 1

## Life of the miniboss, smaller than the bar of a boss and below the clock.
func _chief(e) -> void:
	var w := 270.0
	var r := Rect2(size.x * 0.5 - w * 0.5, 112, w, 12)
	draw_rect(Rect2(r.position.x - 8, 78, w + 16, 54 if e.elite == "" else 74), Color(Look.NIGHT, 0.82))
	if e.elite != "":
		_text(Vector2(size.x * 0.5, 146), main.view.powers_of(e), 18, Color("e2c4ff"), w)
	_text(Vector2(size.x * 0.5, 102), e.chief[1], 23, Look.BONE, w, Look.title)
	draw_rect(r.grow(2.0), IRON)
	draw_rect(r, Color("1a0d0e"))
	draw_rect(Rect2(r.position, Vector2(w * clampf(e.hp / e.max_hp, 0.0, 1.0), r.size.y)), Color("a3231f"))

func _boss(sim) -> void:
	var w := 440.0
	var r := Rect2(size.x * 0.5 - w * 0.5, 50, w, 20)
	for side in [-1.0, 1.0]:
		var x: float = r.get_center().x + side * w * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(x, 42), Vector2(x + side * 24, 60), Vector2(x, 78)]), IRON_LIT)
	draw_rect(r.grow(7.0), Look.EDGE)
	draw_rect(r.grow(4.0), IRON)
	draw_rect(r, Color("1a0d0e"))
	draw_rect(Rect2(r.position, Vector2(w * boss_life, r.size.y)), Color("e8b7a0"))
	var k: float = clampf(sim.boss.hp / sim.boss.max_hp, 0.0, 1.0)
	var tried: bool = not sim.trial.is_empty() and sim.trial.t > 0.0
	draw_rect(Rect2(r.position, Vector2(w * k, r.size.y)), IRON_LIT if tried else (Color("d9432f") if sim.enraged() else Color("a3231f")))
	draw_rect(Rect2(r.position, Vector2(w * k, 5)), Color(1, 1, 1, 0.16))
	# A short notch marks where his next trial begins.
	if not tried and sim.next_gate() > 0.0:
		draw_rect(Rect2(r.position.x + w * sim.next_gate() - 2.5, r.position.y - 2, 5, r.size.y + 4), Look.EDGE)
		draw_rect(Rect2(r.position.x + w * sim.next_gate() - 1.5, r.position.y, 3, r.size.y), Look.CANDLE)
	if tried:
		_order(Trials.hint(sim), Trials.left(sim))
	elif sim.boss.mode == "stun":
		_order("Exposed: %s takes more damage" % sim.boss.info.pronoun.to_lower(), sim.boss.t / 4.5)
	# The notch marks where the boss becomes enraged.
	draw_rect(Rect2(r.position.x + w * sim.rage_at() - 1.5, r.position.y - 4, 3, r.size.y + 8), Look.BONE)
	draw_rect(Rect2(size.x * 0.5 - 124, 6, 248, 37), Color(Look.NIGHT, 0.82))
	_text(Vector2(size.x * 0.5, 36), sim.boss.info.name, 32, Look.BONE, 400, Look.title)

## What a trial asks for, and how much of it is left.
func _order(what: String, part: float) -> void:
	var box := Rect2(size.x * 0.5 - 230, 86, 460, 46)
	draw_rect(box, Color(Look.NIGHT, 0.88))
	_text(Vector2(size.x * 0.5, 114), what, 25, Look.BONE, 450)
	draw_rect(Rect2(box.position.x, box.end.y - 5, box.size.x * clampf(part, 0.0, 1.0), 5), Look.CANDLE)

func _corner(sim) -> void:
	# Dark enough to keep the text readable with a white explosion behind it.
	var streak: bool = sim.streak >= 20 and sim.boss == null
	draw_rect(Rect2(size.x - 210, 14, 182, 68), Color(Look.NIGHT, 0.82))
	if streak:
		draw_rect(Rect2(size.x - 210, 234, 182, 92), Color(Look.NIGHT, 0.82))
	draw_rect(Rect2(size.x - 72, 26, 9, 32), Look.BONE)
	draw_rect(Rect2(size.x - 54, 26, 9, 32), Look.BONE)
	_icon("onkill", Vector2(size.x - 190, 40), 14.0, Look.ASH)
	_text(Vector2(size.x - 138, 48), str(sim.kills), 24, Look.BONE, 80)
	_text(Vector2(size.x - 150, 74), "%d fps" % Engine.get_frames_per_second(), 16, Look.ASH, 90, Look.body)
	if streak:
		var at := Vector2(size.x - 120, 284)
		_text(at, str(sim.streak), 46 + int(8.0 * maxf(0.0, sim.streak_t - 2.8) / 0.2), Look.CANDLE, 160, Look.title)
		_text(at + Vector2(0, 24), "kills in a row", 18, Look.BONE, 160, Look.body)
		draw_rect(Rect2(at.x - 45, at.y + 32, 90.0 * sim.streak_t / 3.0, 3), Look.CANDLE)

func _banner(sim) -> void:
	if sim.news_t > 0.0 and (sim.boss == null or sim.boss.age > 2.4) and sim.state == "run":
		var a := minf(1.0, sim.news_t * 2.0)
		draw_rect(Rect2(size.x * 0.5 - 260, size.y * 0.27 - 40, 520, 58), Color(Look.NIGHT, 0.78 * a))
		_text(Vector2(size.x * 0.5, size.y * 0.27), sim.news, 38, Color(Look.BONE, a), 520, Look.title)
		return
	if sim.boss == null:
		return
	var age: float = sim.boss.age
	if age < 2.4:
		var a := clampf(minf(age * 4.0, (2.4 - age) * 2.0), 0.0, 1.0)
		var y := size.y * 0.3
		draw_rect(Rect2(0, y - 62, size.x, 96), Color(Look.NIGHT, 0.78 * a))
		_text(Vector2(size.x * 0.5, y - 8), sim.boss.info.name + " rises", 60, Color(Look.BONE, a), 900, Look.title)
		_text(Vector2(size.x * 0.5, y + 24), Data.Elements.about(sim.boss.info), 26, Color(Look.BONE, a), 600)
	elif angry_t > 0.0 and sim.state == "run":
		var a := minf(1.0, angry_t * 2.0)
		draw_rect(Rect2(size.x * 0.5 - 180, size.y * 0.27 - 46, 360, 66), Color(Look.NIGHT, 0.78 * a))
		_text(Vector2(size.x * 0.5, size.y * 0.27), sim.boss.info.pronoun + " is enraged", 46, Color("ff8a66", a), 700, Look.title)

## The main skill: lit while it works, struck through while it rests. The word says what it does now.
func _main_button(sim) -> void:
	var r: float = hud.MAIN_SLOT.r
	var c: Vector2 = size + hud.MAIN_SLOT.at
	var on: bool = sim.main_on
	_plate(c, r, Look.CANDLE if on else IRON_LIT)
	_icon(sim.main_id, c - Vector2(0, 9), r * 0.46, Look.BONE if on else Color(1, 1, 1, 0.35))
	if not on:
		draw_line(c + Vector2(-24, 14), c + Vector2(24, -32), Look.EDGE, 9.0)
		draw_line(c + Vector2(-24, 14), c + Vector2(24, -32), Look.BONE, 4.0)
	_text(c + Vector2(0, 38), "Hold" if main.hold_main and not on else ("On" if on else "Off"), 22, Look.CANDLE if on else Look.BONE, r * 2)

func _button(sim, i: int) -> void:
	var id: String = sim.skills[i]
	var r: float = hud.SLOTS[i].r
	var c: Vector2 = size + hud.SLOTS[i].at
	var locked: bool = not id in Data.MOVES and sim.has("reaction")
	var left: float = sim.cooldown[id]
	var ready := left <= 0.0 and not locked
	_plate(c, r, Look.CANDLE if ready else IRON_LIT)
	_icon(id, c, r * 0.55, Look.BONE if ready else Color(1, 1, 1, 0.28))
	if left > 0.0:
		# The dark wedge shrinks as the skill recharges.
		var k: float = minf(0.985, left / sim.max_cooldown(id))
		var pts := PackedVector2Array([c])
		for n in 25:
			pts.append(c + Vector2.from_angle(-PI / 2 - TAU * k * n / 24.0) * (r - 5.0))
		if k > 0.02:
			draw_colored_polygon(pts, Color(0.02, 0.02, 0.04, 0.6))
		_text(c + Vector2(0, 12), "%.1f" % left, 34, Look.BONE, r * 2)
	elif ready_flash[i] > 0.0:
		var pts := _octagon(c, r + 16.0 * (1.0 - ready_flash[i] / 0.35))
		pts.append(pts[0])
		draw_polyline(pts, Color(Look.CANDLE, ready_flash[i] / 0.35), 4.0)
