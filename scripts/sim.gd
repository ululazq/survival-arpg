extends RefCounted
## Game rules only: no nodes, no drawing. Tests run this headless.

const ARENA := 1500.0
const BOSS_ARENA := 520.0
const BOSS_TIME := 180.0
const MAX_ENEMIES := 220
const CELL := 48.0

enum { HUSK, RUNNER, SPITTER }
const KINDS := [
	{"hp": 20.0, "speed": 78.0, "r": 17.0, "dmg": 9.0, "xp": 1},
	{"hp": 12.0, "speed": 138.0, "r": 13.0, "dmg": 6.0, "xp": 1},
	{"hp": 18.0, "speed": 70.0, "r": 16.0, "dmg": 8.0, "xp": 2},
]

const UPGRADES := {
	"blade": {"name": "Heavy Blade", "text": "+20% damage", "max": 6},
	"hands": {"name": "Quick Hands", "text": "+12% attack speed", "max": 6},
	"reach": {"name": "Long Reach", "text": "+15% attack and Cyclone range", "max": 4},
	"echo": {"name": "Echoing Steel", "text": "Shockwave needs 1 fewer hit", "max": 3},
	"star": {"name": "Twin Stars", "text": "Starfall strikes a second time", "max": 1},
	"ghost": {"name": "Burning Step", "text": "Dash explodes where it ends", "max": 1},
	"drag": {"name": "Undertow", "text": "Cyclone pulls enemies in", "max": 1},
	"blood": {"name": "Blood Price", "text": "Heal 1 HP every 4 kills", "max": 3},
	"vital": {"name": "Iron Heart", "text": "+25 max HP, heal 40", "max": 5},
	"boots": {"name": "Light Boots", "text": "+8% move speed", "max": 4},
	"focus": {"name": "Clear Mind", "text": "Skills recharge 12% faster", "max": 5},
	"magnet": {"name": "Soul Magnet", "text": "+50% pickup range", "max": 3},
}

class Enemy:
	var kind := 0
	var pos := Vector2.ZERO
	var push := Vector2.ZERO
	var hp := 1.0
	var shoot := 2.0
	var flash := 0.0

class Boss:
	var pos := Vector2.ZERO
	var hp := 1.0
	var max_hp := 1.0
	var r := 46.0
	var mode := "idle"
	var t := 1.5
	var dir := Vector2.RIGHT
	var pattern := 0
	var flash := 0.0

var rng := RandomNumberGenerator.new()
var level_map := 1
var state := "run" # run, levelup, won, dead
var time := 0.0
var kills := 0

var pos := Vector2.ZERO
var facing := Vector2.RIGHT
var hp := 120.0
var max_hp := 120.0
var level := 1
var xp := 0
var ups := {}
var choices: Array = []
var invuln := 0.0
var attack_t := 0.0
var combo := 0
var dash_t := 0.0
var dash_dir := Vector2.RIGHT
var cyclone_t := 0.0
var cyclone_tick := 0.0
var cooldown := {"dash": 0.0, "cyclone": 0.0, "star": 0.0}
const COOLDOWNS := {"dash": 3.0, "cyclone": 9.0, "star": 7.0}

var enemies: Array = []
var boss: Boss = null
var boss_center := Vector2.ZERO
var shots: Array = []      # enemy projectiles
var orbs: Array = []
var telegraphs: Array = [] # delayed boss hits
var strikes: Array = []    # delayed Starfall hits
var fx: Array = []         # visual only
var spawn_acc := 0.0
var grid := {}

func _init(map_level := 1, rng_seed := 0) -> void:
	level_map = map_level
	if rng_seed == 0:
		rng.randomize()
	else:
		rng.seed = rng_seed

func up(id: String) -> int:
	return ups.get(id, 0)

func damage() -> float:
	return 14.0 * (1.0 + 0.2 * up("blade"))

func reach() -> float:
	return 130.0 * (1.0 + 0.15 * up("reach"))

func wave_hits() -> int:
	return 5 - up("echo")

func xp_need() -> int:
	return 5 + level * 4

func max_cooldown(id: String) -> float:
	return COOLDOWNS[id] / (1.0 + 0.12 * up("focus"))

func hp_scale() -> float:
	return (1.0 + time / 150.0) * pow(1.35, level_map - 1)

func dmg_scale() -> float:
	return pow(1.2, level_map - 1)

func step(dt: float, move: Vector2) -> void:
	if state != "run":
		return
	time += dt
	_player(dt, move)
	if boss == null:
		if time >= BOSS_TIME:
			_start_boss()
		else:
			_spawn(dt)
	_build_grid()
	_attack(dt)
	_skills(dt)
	_enemies(dt)
	_boss(dt)
	_shots(dt)
	_telegraphs(dt)
	_orbs(dt)
	for f in fx:
		f.t += dt
	fx = fx.filter(func(f): return f.t < f.life)
	if hp <= 0.0:
		state = "dead"
	elif state == "run" and xp >= xp_need():
		_level_up()

func _player(dt: float, move: Vector2) -> void:
	invuln = maxf(0.0, invuln - dt)
	for k in cooldown:
		cooldown[k] = maxf(0.0, cooldown[k] - dt)
	if move.length() > 0.1:
		facing = move.normalized()
	if dash_t > 0.0:
		dash_t -= dt
		pos += dash_dir * 950.0 * dt
		if dash_t <= 0.0 and up("ghost") > 0:
			_area(pos, 130.0, damage() * 2.0, 160.0)
			_fx("burst", pos, 130.0, 0.35)
	else:
		pos += move.limit_length(1.0) * 205.0 * (1.0 + 0.08 * up("boots")) * dt
	if boss:
		pos = boss_center + (pos - boss_center).limit_length(BOSS_ARENA - 18.0)
	else:
		pos = pos.limit_length(ARENA - 18.0)

func use(id: String) -> bool:
	if state != "run" or cooldown[id] > 0.0:
		return false
	match id:
		"dash":
			dash_dir = facing
			dash_t = 0.18
			invuln = maxf(invuln, 0.32)
			_fx("dash", pos, 24.0, 0.3)
		"cyclone":
			cyclone_t = 3.0
			cyclone_tick = 0.0
		"star":
			var target = _best_cluster(380.0)
			if target == null:
				return false
			for i in 1 + up("star"):
				strikes.append({"pos": target, "t": 0.35 + 0.45 * i, "life": 0.35 + 0.45 * i, "r": 150.0})
	cooldown[id] = max_cooldown(id)
	return true

func _best_cluster(dist: float):
	if boss and boss.pos.distance_to(pos) < dist + boss.r:
		return boss.pos
	var best = null
	var score := 0
	for i in range(0, enemies.size(), maxi(1, enemies.size() / 24)):
		var e: Enemy = enemies[i]
		if e.pos.distance_to(pos) > dist:
			continue
		var n := _near(e.pos, 150.0).size()
		if n > score:
			score = n
			best = e.pos
	return best

func _nearest():
	var best = null
	var d := reach()
	for e in _near(pos, d + 20.0):
		var dd: float = e.pos.distance_to(pos) - KINDS[e.kind].r
		if dd < d:
			d = dd
			best = e.pos
	if boss and boss.pos.distance_to(pos) - boss.r < d:
		best = boss.pos
	return best

func _attack(dt: float) -> void:
	attack_t -= dt
	if attack_t > 0.0:
		return
	var target = _nearest()
	if target == null:
		return
	attack_t = 0.55 / (1.0 + 0.12 * up("hands"))
	var aim: Vector2 = (target - pos).normalized()
	var rr := reach()
	for e in _near(pos, rr + 20.0):
		var to: Vector2 = e.pos - pos
		if to.length() < rr + KINDS[e.kind].r and absf(aim.angle_to(to)) < 1.15:
			_hurt(e, damage(), to.normalized() * 90.0)
	if boss and boss.pos.distance_to(pos) < rr + boss.r:
		_hurt_boss(damage())
	_fx("slash", pos, rr, 0.16, aim.angle())
	combo += 1
	if combo >= wave_hits():
		combo = 0
		_area(pos, rr * 1.6, damage() * 1.5, 220.0)
		_fx("wave", pos, rr * 1.6, 0.35)

func _skills(dt: float) -> void:
	if cyclone_t > 0.0:
		cyclone_t -= dt
		cyclone_tick -= dt
		if cyclone_tick <= 0.0:
			cyclone_tick += 0.25
			_area(pos, reach(), damage() * 0.6, -110.0 if up("drag") > 0 else 30.0)
	for s in strikes:
		s.t -= dt
		if s.t <= 0.0:
			_area(s.pos, s.r, damage() * 4.0, 120.0)
			_fx("burst", s.pos, s.r, 0.4)
	strikes = strikes.filter(func(s): return s.t > 0.0)

func _area(c: Vector2, r: float, dmg: float, push: float) -> void:
	for e in _near(c, r + 20.0):
		if e.pos.distance_to(c) < r + KINDS[e.kind].r:
			_hurt(e, dmg, (e.pos - c).normalized() * push)
	if boss and boss.pos.distance_to(c) < r + boss.r:
		_hurt_boss(dmg)

func _hurt(e: Enemy, dmg: float, push: Vector2) -> void:
	if e.hp <= 0.0:
		return
	e.hp -= dmg
	e.push = push
	e.flash = 0.1
	if e.hp <= 0.0:
		kills += 1
		if up("blood") > 0 and kills % 4 == 0:
			hp = minf(max_hp, hp + up("blood"))
		orbs.append({"pos": e.pos, "xp": KINDS[e.kind].xp, "pull": false})
		_fx("pop", e.pos, KINDS[e.kind].r * 1.6, 0.25)

func _hurt_boss(dmg: float) -> void:
	boss.hp -= dmg
	boss.flash = 0.08
	if boss.hp <= 0.0:
		state = "won"

func hurt_player(dmg: float) -> void:
	if invuln > 0.0:
		return
	hp = maxf(0.0, hp - dmg * dmg_scale())
	invuln = 0.4
	_fx("hurt", pos, 40.0, 0.25)

func _spawn(dt: float) -> void:
	spawn_acc += dt * (1.8 + time / 22.0)
	while spawn_acc >= 1.0:
		spawn_acc -= 1.0
		if enemies.size() >= MAX_ENEMIES:
			continue
		var e := Enemy.new()
		var roll := rng.randf()
		if time > 60.0 and roll < 0.14:
			e.kind = SPITTER
		elif time > 25.0 and roll < 0.38:
			e.kind = RUNNER
		e.pos = pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(760.0, 860.0)
		if e.pos.length() > ARENA:
			e.pos = pos - (e.pos - pos)
		e.pos = e.pos.limit_length(ARENA)
		e.hp = KINDS[e.kind].hp * hp_scale()
		e.shoot = rng.randf_range(1.0, 2.6)
		enemies.append(e)

func _build_grid() -> void:
	grid.clear()
	for e in enemies:
		var c := Vector2i((e.pos / CELL).floor())
		if grid.has(c):
			grid[c].append(e)
		else:
			grid[c] = [e]

func _near(c: Vector2, r: float) -> Array:
	var out := []
	var a := Vector2i(((c - Vector2(r, r)) / CELL).floor())
	var b := Vector2i(((c + Vector2(r, r)) / CELL).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var cell = grid.get(Vector2i(x, y))
			if cell != null:
				out.append_array(cell)
	return out

func _enemies(dt: float) -> void:
	for e in enemies:
		if e.hp <= 0.0:
			continue
		var k: Dictionary = KINDS[e.kind]
		var to: Vector2 = pos - e.pos
		var d := to.length()
		var dir := to / maxf(d, 0.01)
		if e.kind == SPITTER:
			e.shoot -= dt
			if e.shoot <= 0.0 and d < 460.0:
				e.shoot = 2.8
				_shoot(e.pos, dir * 190.0, k.dmg)
			if d < 300.0:
				dir = -dir * 0.6
			elif d < 360.0:
				dir = Vector2.ZERO
		var v: Vector2 = dir * k.speed
		var cell = grid.get(Vector2i((e.pos / CELL).floor()))
		if cell != null:
			for i in mini(cell.size(), 6):
				var o: Enemy = cell[i]
				if o != e:
					var away: Vector2 = e.pos - o.pos
					var l := away.length()
					if l < k.r * 2.0:
						v += (away / l if l > 0.1 else Vector2.from_angle(rng.randf() * TAU)) * 60.0
		e.pos += (v + e.push) * dt
		e.push = e.push.move_toward(Vector2.ZERO, 600.0 * dt)
		e.flash -= dt
		if d < k.r + 16.0:
			hurt_player(k.dmg)
	enemies = enemies.filter(func(e): return e.hp > 0.0)

func _shoot(from: Vector2, v: Vector2, dmg: float) -> void:
	shots.append({"pos": from, "v": v, "dmg": dmg, "t": 5.0})

func _shots(dt: float) -> void:
	for s in shots:
		s.pos += s.v * dt
		s.t -= dt
		if s.pos.distance_to(pos) < 22.0 and invuln <= 0.0:
			hurt_player(s.dmg)
			s.t = 0.0
		if boss and s.pos.distance_to(boss_center) > BOSS_ARENA:
			s.t = 0.0
	shots = shots.filter(func(s): return s.t > 0.0)

func _orbs(dt: float) -> void:
	var pick := 85.0 * (1.0 + 0.5 * up("magnet"))
	for o in orbs:
		var d: float = o.pos.distance_to(pos)
		if d < pick:
			o.pull = true
		if o.pull:
			o.pos = o.pos.move_toward(pos, 520.0 * dt)
			if d < 20.0:
				xp += o.xp
				o.xp = 0
	orbs = orbs.filter(func(o): return o.xp > 0)
	# Merge the oldest orb into the newest so the list stays short on weak phones.
	while orbs.size() > 260:
		var old = orbs.pop_front()
		orbs[-1].xp += old.xp

func _level_up() -> void:
	xp -= xp_need()
	level += 1
	var pool := UPGRADES.keys().filter(func(id): return up(id) < UPGRADES[id].max)
	choices.clear()
	while choices.size() < 3 and not pool.is_empty():
		choices.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	if not choices.is_empty():
		state = "levelup"

func pick(i: int) -> void:
	if state != "levelup" or i < 0 or i >= choices.size():
		return
	var id: String = choices[i]
	ups[id] = up(id) + 1
	if id == "vital":
		max_hp += 25.0
		hp = minf(max_hp, hp + 40.0)
	invuln = maxf(invuln, 0.6)
	state = "run"

func _start_boss() -> void:
	for e in enemies:
		_fx("pop", e.pos, 24.0, 0.4)
	enemies.clear()
	grid.clear()
	shots.clear()
	for o in orbs:
		o.pull = true
	boss_center = pos.limit_length(ARENA - BOSS_ARENA)
	boss = Boss.new()
	boss.pos = boss_center + Vector2(0, -260)
	boss.max_hp = 3000.0 * pow(1.35, level_map - 1)
	boss.hp = boss.max_hp
	hp = minf(max_hp, hp + max_hp * 0.3)
	_fx("wave", boss.pos, 300.0, 0.8)

func enraged() -> bool:
	return boss != null and boss.hp < boss.max_hp * 0.4

func _boss(dt: float) -> void:
	if boss == null or state != "run":
		return
	boss.flash -= dt
	boss.t -= dt
	var to := pos - boss.pos
	match boss.mode:
		"idle":
			boss.dir = to.normalized()
			if to.length() > 90.0:
				boss.pos += boss.dir * 85.0 * dt
			if boss.t <= 0.0:
				_boss_pattern()
		"wind":
			if boss.t <= 0.0:
				boss.mode = "charge"
				boss.t = 0.55
		"charge":
			boss.pos += boss.dir * 1000.0 * dt
			var from := boss.pos - boss_center
			if from.length() > BOSS_ARENA - boss.r:
				boss.pos = boss_center + from.limit_length(BOSS_ARENA - boss.r)
				boss.t = 0.0
			if boss.t <= 0.0:
				boss.mode = "idle"
				boss.t = 0.9 if enraged() else 1.5
	if boss.pos.distance_to(pos) < boss.r + 14.0:
		hurt_player(26.0 if boss.mode == "charge" else 14.0)

func _boss_pattern() -> void:
	var angry := enraged()
	var p := boss.pattern % 3
	boss.pattern += 1
	boss.t = 1.7 if angry else 2.5
	if p == 0:
		for i in (5 if angry else 3):
			telegraphs.append({"pos": pos, "follow": true, "r": 105.0, "wait": 0.45 * i, "t": 0.85, "life": 0.85, "dmg": 24.0})
		boss.t += 1.2
	elif p == 1:
		boss.mode = "wind"
		boss.dir = (pos - boss.pos).normalized()
		boss.t = 0.55 if angry else 0.8
	else:
		var n := 22 if angry else 16
		var gap := rng.randi_range(0, n - 1)
		for i in n:
			if (i - gap + n) % n > 2:
				_shoot(boss.pos, Vector2.from_angle(TAU * i / n) * 210.0, 12.0)

func _telegraphs(dt: float) -> void:
	for g in telegraphs:
		if g.wait > 0.0:
			g.wait -= dt
			g.pos = pos
			continue
		g.t -= dt
		if g.t <= 0.0:
			_fx("slam", g.pos, g.r, 0.35)
			if g.pos.distance_to(pos) < g.r + 10.0:
				hurt_player(g.dmg)
	telegraphs = telegraphs.filter(func(g): return g.t > 0.0)

func _fx(kind: String, p: Vector2, r: float, life: float, ang := 0.0) -> void:
	fx.append({"kind": kind, "pos": p, "r": r, "t": 0.0, "life": life, "ang": ang})
