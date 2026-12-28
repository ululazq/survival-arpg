extends RefCounted
## Game rules only: no nodes, no drawing. Tests run this headless.

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")

const ARENA := 1500.0
const BOSS_ARENA := 520.0
const BOSS_TIME := 180.0
const MAX_ENEMIES := 220
const CELL := 48.0
const BOMB_R := 100.0

enum { HUSK, RUNNER, SPITTER, BRUTE, BOMBER }
const KINDS := [
	{"hp": 20.0, "speed": 78.0, "r": 17.0, "dmg": 9.0, "xp": 1},
	{"hp": 12.0, "speed": 138.0, "r": 13.0, "dmg": 6.0, "xp": 1},
	{"hp": 18.0, "speed": 70.0, "r": 16.0, "dmg": 8.0, "xp": 2},
	{"hp": 95.0, "speed": 58.0, "r": 24.0, "dmg": 17.0, "xp": 6},
	{"hp": 16.0, "speed": 118.0, "r": 16.0, "dmg": 20.0, "xp": 2},
]

class Enemy:
	var kind := 0
	var pos := Vector2.ZERO
	var push := Vector2.ZERO
	var hp := 1.0
	var shoot := 2.0 # spitter: time to next shot, bomber: fuse once lit
	var lit := false
	var frozen := 0.0
	var burn := 0.0 # damage per second
	var burn_t := 0.0
	var flash := 0.0

class Minion:
	var kind := "skeleton" # skeleton, golem, totem
	var pos := Vector2.ZERO
	var dir := Vector2.DOWN
	var t := 10.0
	var age := 0.0
	var next := 0.4       # seconds to the next attack
	var since := 9.0      # seconds since the last attack, for animation
	var moving := false

class Boss:
	var pos := Vector2.ZERO
	var hp := 1.0
	var max_hp := 1.0
	var r := 46.0
	var mode := "idle"
	var t := 1.5
	var dir := Vector2.RIGHT
	var pattern := 0
	var age := 0.0
	var burn := 0.0
	var burn_t := 0.0
	var flash := 0.0

var rng := RandomNumberGenerator.new()
var level_map := 1
var state := "run" # run, levelup, won, dead
var time := 0.0
var kills := 0

var pos := Vector2.ZERO
var facing := Vector2.RIGHT
var hero_id := "reaver"
var hero: Dictionary
var attack_id := "axe"
var atk: Dictionary
var skills: Array = []
var perks: Array = [] # equipped uniques and keystones
var mods := {}        # summed bonuses from the passive tree
var hp := 120.0
var max_hp := 120.0
var level := 1
var xp := 0
var ups := {}
var choices: Array = []
var invuln := 0.0
var attack_t := 0.0
var combo := 0
var aim_dir := Vector2.RIGHT
var attack_age := 9.0 # time since the last attack, for animation
var dash_t := 0.0
var dash_dir := Vector2.RIGHT
var cyclone_t := 0.0
var cyclone_tick := 0.0
var storm_t := 0.0
var storm_tick := 0.0
var rage_t := 0.0
var still_t := 0.0
var move_t := 0.0
var ward_t := 0.0
var ward_tick := 0.0
var blades_t := 0.0
var blades_tick := 0.0
var empowered := false
var palm := 0
var heal_acc := 0.0
var dash_kind := ""
var burn_tick := 0.0
var chaining := false
var passives: Array = []
var minions: Array = []
var trails: Array = [] # burning ground
var trail_drop := 0.0
var trail_tick := 0.0
var wisp_next := 0.0
var crown_next := 1.0
var stone_next := 0.0
var thirst := 5.0
var streak := 0
var streak_t := 0.0
var crit := false
var sounds: Array = [] # names for audio.gd to play and clear
var jolt := 0.0        # camera shake request, view.gd takes and clears it
var breath_used := false
var cooldown := {}

var enemies: Array = []
var boss: Boss = null
var boss_center := Vector2.ZERO
var shots: Array = []      # enemy projectiles
var orbs: Array = []
var telegraphs: Array = [] # delayed boss hits
var strikes: Array = []    # delayed hero hits
var bolts: Array = []      # hero projectiles
var zones: Array = []      # snares on the ground
var fx: Array = []         # visual only
var spawn_acc := 0.0
var grid := {}

func _init(map_level := 1, rng_seed := 0, hero_name := "reaver", build := {}, equipped: Array = []) -> void:
	hero_id = hero_name
	hero = Data.HEROES[hero_id]
	attack_id = build.get("attack", hero.attack)
	atk = Data.ATTACKS[attack_id]
	skills = build.get("skills", hero.skills).duplicate()
	passives = build.get("passives", hero.passives).duplicate()
	mods = Passives.total(build.get("tree", []))
	perks = equipped + Passives.keystones(build.get("tree", [])) + passives
	max_hp = roundf(hero.hp * (1.0 + m("hp")) * (0.5 if has("glass") else 1.0))
	hp = max_hp
	for id in skills:
		cooldown[id] = 0.0
	level_map = map_level
	if rng_seed == 0:
		rng.randomize()
	else:
		rng.seed = rng_seed

func up(id: String) -> int:
	return ups.get(id, 0)

func has(id: String) -> bool:
	return id in perks

func m(key: String) -> float:
	return mods.get(key, 0.0)

## Damage of one hit. Tags pick which tree bonuses apply: attack, skill, phys, fire, cold, light, proj.
func power(mult: float, tags: Array) -> float:
	var inc: float = 0.2 * up("blade") + m("dmg")
	for t in tags:
		inc += m(t)
	if has("overcharge") and not "light" in tags:
		inc += m("light")
	var d := Data.BASE_DAMAGE * mult * (1.0 + inc)
	if "minion" in tags and hero_id == "binder":
		d *= 1.25
	if has("bonecrown") and "attack" in tags:
		d *= 0.6
	if has("hunter"):
		d *= 1.0 + 0.01 * mini(40, streak)
	if has("glass"):
		d *= 1.6
	if has("tempo"):
		d *= 0.8
	if has("still"):
		d *= 1.8 if still_t > 0.25 else 0.85
	if has("momentum"):
		d *= 0.85 + 0.75 * minf(1.0, move_t / 2.0)
	if has("spellbound"):
		d *= 0.5 if "attack" in tags else 1.5
	if has("unbroken"):
		d *= 1.0 + max_hp / 400.0
	if hero_id == "reaver":
		d *= 1.0 + 0.6 * (1.0 - hp / max_hp)
	return d

func reach() -> float:
	return atk.range * (1.0 + 0.15 * up("reach") + m("range"))

func area() -> float:
	return 1.0 + m("area")

func attack_time() -> float:
	var speed := 1.0 + 0.12 * up("hands") + m("aspd")
	if hero_id == "reaver":
		speed += 0.3 * (1.0 - hp / max_hp)
	return atk.rate / speed / (1.7 if rage_t > 0.0 else 1.0) / (1.4 if has("tempo") else 1.0)

func sfx(id: String) -> void:
	if sounds.size() < 24:
		sounds.append(id)

func crit_chance() -> float:
	return 0.05 + m("crit")

func wave_hits() -> int:
	return maxi(2, (3 if has("echoblade") else 5) - up("echo"))

func xp_need() -> int:
	return 5 + level * 4

func max_cooldown(id: String) -> float:
	var cd: float = Data.SKILLS[id].cd / (1.0 + 0.12 * up("focus") + m("cdr"))
	if has("debt"):
		cd *= 0.5 if id == skills[0] else 1.25
	if has("pact"):
		cd *= 0.6
	return cd

func hp_scale() -> float:
	return (1.0 + time / 110.0) * pow(1.42, level_map - 1)

func dmg_scale() -> float:
	# Long duels must end: after 100 seconds the boss hits 3% harder every second.
	var rush := maxf(0.0, boss.age - 100.0) * 0.03 if boss else 0.0
	return pow(1.22, level_map - 1) * (1.0 + rush)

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
	_passives(dt)
	_minions(dt)
	_enemies(dt)
	_boss(dt)
	_bolts(dt)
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
	rage_t = maxf(0.0, rage_t - dt)
	still_t += dt
	move_t = maxf(0.0, move_t - dt * 2.0)
	hp = minf(max_hp, hp + m("regen") * dt)
	if move.length() > 0.1:
		facing = move.normalized()
		still_t = 0.0
		move_t = minf(2.0, move_t + dt * 3.0)
	if dash_t > 0.0:
		dash_t -= dt
		pos += dash_dir * 950.0 * dt
		if dash_t <= 0.0 and dash_kind == "dash" and up("ghost") > 0:
			strikes.append(_strike(pos, 0.01, 130.0, 2.0, 160.0, "fire"))
		if dash_t <= 0.0 and dash_kind == "leap":
			strikes.append(_strike(pos, 0.01, 145.0, 5.0 if up("crush") > 0 else 2.5, 200.0))
	else:
		pos += move.limit_length(1.0) * hero.speed * (1.0 + 0.08 * up("boots") + m("speed")) * (0.85 if has("unbroken") else 1.0) * dt
	if boss:
		pos = boss_center + (pos - boss_center).limit_length(BOSS_ARENA - 18.0)
	else:
		pos = pos.limit_length(ARENA - 18.0)

func use(id: String) -> bool:
	if state != "run" or cooldown.get(id, 1.0) > 0.0:
		return false
	var cost := max_hp * 0.07 if has("pact") else 0.0
	if hp <= cost:
		return false
	match id:
		"dash", "roll", "leap":
			dash_kind = id
			dash_dir = facing
			dash_t = 0.26 if id == "leap" else 0.18
			invuln = maxf(invuln, dash_t + 0.14)
			_fx("dash", pos, 24.0, 0.3)
		"blink":
			_fx("burst", pos, 40.0, 0.3)
			pos += facing * 200.0
			invuln = maxf(invuln, 0.35)
			_fx("burst", pos, 60.0, 0.3)
		"cyclone":
			cyclone_t = 3.0
			cyclone_tick = 0.0
		"storm":
			storm_t = 2.5
			storm_tick = 0.0
		"skeletons":
			for i in 4 + int(m("minions")) + up("legion") + (3 if has("bonecrown") else 0) + (1 if hero_id == "binder" else 0):
				_raise("skeleton", pos + Vector2.from_angle(TAU * i / 5.0 + 0.4) * (55.0 + 12.0 * (i / 5)), 14.0)
		"golem":
			minions = minions.filter(func(g): return g.kind != "golem")
			_raise("golem", pos + facing * 70.0, 20.0)
		"totem":
			minions = minions.filter(func(g): return g.kind != "totem")
			for i in 1 + up("pair"):
				_raise("totem", pos + facing.rotated(1.2 * i) * 60.0, 9.0)
		"blades":
			blades_t = 6.0
			blades_tick = 0.0
		"ward":
			ward_t = 4.0
			ward_tick = 0.0
		"chain":
			if not _chain_lightning():
				return false
		"rage":
			rage_t = 4.0 + 2.0 * up("fury")
			_fx("wave", pos, 160.0, 0.4)
		"nova":
			var s := _strike(pos, 0.01, 220.0, 2.0, 0.0, "cold")
			s.freeze = 3.0 + m("freeze")
			strikes.append(s)
		"quake":
			for i in 1 + up("after"):
				var s := _strike(pos, 0.2 + 0.6 * i, 230.0, 3.5, 60.0)
				s.freeze = 0.8
				strikes.append(s)
		"star", "meteor", "snare":
			var target = _best_cluster(380.0)
			if target == null:
				return false
			if id == "star":
				for i in 1 + up("twin"):
					strikes.append(_strike(target, 0.35 + 0.45 * i, 150.0, 4.0, 120.0, "light"))
			elif id == "meteor":
				strikes.append(_strike(target, 0.8, 190.0, 7.0, 160.0, "fire"))
				for i in 2 * up("rain"):
					var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(90.0, 210.0)
					strikes.append(_strike(target + off, 1.0 + 0.2 * i, 110.0, 3.0, 80.0, "fire"))
			else:
				zones.append({"pos": target, "t": 2.2, "r": 170.0 * area(), "tick": 0.0})
	sfx({"dash": "dash", "roll": "dash", "leap": "dash", "blink": "blink", "cyclone": "axe", "blades": "equip", "storm": "bow", "snare": "swing2", "ward": "ward",
		"rage": "rage", "chain": "zap", "skeletons": "raise", "golem": "raise", "totem": "raise", "meteor": "fire", "star": "blink"}.get(id, "swing1"))
	hp -= cost
	empowered = hero_id == "dancer"
	cooldown[id] = max_cooldown(id)
	return true

func _chain_lightning() -> bool:
	if boss:
		if boss.pos.distance_to(pos) > 460.0:
			return false
		_fx("zap", boss.pos, 0.0, 0.25)
		_hurt_boss(power(6.0 + up("fork"), ["skill", "light"]), true)
		return true
	var at := pos
	var done := []
	for i in 6 + 2 * up("fork"):
		var best: Enemy = null
		var d := 420.0 if i == 0 else 230.0
		for e in _near(at, d):
			if e.hp > 0.0 and not e in done and e.pos.distance_to(at) < d:
				d = e.pos.distance_to(at)
				best = e
		if best == null:
			break
		done.append(best)
		fx.append({"kind": "arc", "pos": best.pos, "from": at, "r": 0.0, "t": 0.0, "life": 0.25, "ang": 0.0})
		at = best.pos
		_hurt(best, power(3.2, ["skill", "light"]), Vector2.ZERO, true)
	return not done.is_empty()

func _raise(kind: String, at: Vector2, life: float) -> void:
	var g := Minion.new()
	g.kind = kind
	g.pos = at
	g.t = life * (1.0 + m("minion_life"))
	g.next = 0.7 + rng.randf() * 0.3
	minions.append(g)

func _minions(dt: float) -> void:
	for g in minions:
		g.t -= dt
		g.age += dt
		g.next -= dt
		g.since += dt
		g.moving = false
		if g.age < 0.6:
			continue
		if g.pos.distance_to(pos) > 650.0:
			g.pos = pos - facing * 50.0
		var sight := 420.0 if g.kind == "totem" else 260.0
		var goal = null
		var gap := 16.0
		if boss:
			goal = boss.pos
			gap = boss.r
		else:
			var d := sight
			for e in _near(g.pos, sight if g.kind == "totem" else 150.0):
				if e.hp > 0.0 and e.pos.distance_to(g.pos) < d:
					d = e.pos.distance_to(g.pos)
					goal = e.pos
					gap = KINDS[e.kind].r
		if g.kind == "totem":
			if goal != null and g.next <= 0.0 and g.pos.distance_to(goal) < sight + gap:
				g.next = 0.7
				g.since = 0.0
				var v: Vector2 = (goal - g.pos).normalized()
				_bolt(g.pos + Vector2(0, -20), v * 430.0, power(1.3, ["minion", "fire"]), 1.0, 480.0, 62.0 * area(), 0, true)
				sfx("fire")
			continue
		var big: bool = g.kind == "golem"
		var hit: float = 44.0 if big else 26.0
		var walk: Vector2 = pos + (g.pos - pos).limit_length(110.0)
		if goal != null:
			walk = goal
		var to: Vector2 = walk - g.pos
		if goal != null and to.length() < hit + gap:
			g.dir = to
			if g.next <= 0.0:
				g.next = 1.2 if big else 0.75
				g.since = 0.0
				var tags := ["minion", "phys"]
				if big:
					_area(g.pos, 92.0 * area(), power(2.8 * (1.0 + 0.5 * up("titan")), tags), 170.0)
					_fx("slam", g.pos, 92.0 * area(), 0.3)
					sfx("quake")
				else:
					_area(goal, 24.0, power(0.85, tags), 40.0)
		elif to.length() > 6.0:
			g.moving = true
			g.dir = to
			g.pos += to.limit_length(1.0) * (125.0 if big else 215.0) * dt
		for o in minions:
			if o != g and o.kind != "totem" and o.pos.distance_squared_to(g.pos) < 600.0:
				g.pos += (g.pos - o.pos + Vector2(0.1, 0.0)).normalized() * 50.0 * dt
	minions = minions.filter(func(g): return g.t > 0.0)

func _passives(dt: float) -> void:
	thirst = minf(5.0, thirst + 5.0 * dt)
	stone_next = maxf(0.0, stone_next - dt)
	streak_t -= dt
	if streak_t <= 0.0:
		streak = 0
	if has("trail"):
		trail_drop -= dt
		if move_t > 0.2 and trail_drop <= 0.0:
			trail_drop = 0.16
			trails.append({"pos": pos, "t": 2.4})
		trail_tick -= dt
		if trail_tick <= 0.0:
			trail_tick = 0.4
			for i in range(0, trails.size(), 2):
				_area(trails[i].pos, 40.0 * area(), power(0.45, ["fire"]), 0.0)
		for p in trails:
			p.t -= dt
		trails = trails.filter(func(p): return p.t > 0.0)
	if has("wisp"):
		wisp_next -= dt
		if wisp_next <= 0.0:
			var goal = _closest(400.0)
			if goal != null:
				wisp_next = 0.85
				var from := wisp_spot()
				_bolt(from, (goal - from).normalized() * 600.0, power(1.2, ["minion", "light"]), 0.8, 460.0, 0.0, 1, true)
	if has("crown"):
		crown_next -= dt
		if crown_next <= 0.0:
			crown_next = 2.5
			if boss:
				_fx("zap", boss.pos, 0.0, 0.25)
				_hurt_boss(power(3.5, ["light"]))
				sfx("zap")
			else:
				var near := _near(pos, 340.0)
				for i in mini(3, near.size()):
					var e: Enemy = near[rng.randi_range(0, near.size() - 1)]
					_fx("zap", e.pos, 0.0, 0.25)
					_hurt(e, power(2.2, ["light"]), Vector2.ZERO)
				if not near.is_empty():
					sfx("zap")

func wisp_spot() -> Vector2:
	return pos + Vector2(cos(time * 1.7) * 40.0, -46.0 + sin(time * 2.3) * 9.0)

func _closest(dist: float):
	if boss:
		return boss.pos if boss.pos.distance_to(pos) < dist + boss.r else null
	var best = null
	var d := dist
	for e in _near(pos, dist):
		if e.hp > 0.0 and e.pos.distance_to(pos) < d:
			d = e.pos.distance_to(pos)
			best = e.pos
	return best

func _strike(at: Vector2, wait: float, r: float, mult: float, push: float, element := "phys") -> Dictionary:
	return {"pos": at, "t": wait, "life": wait, "r": r * area(), "tags": ["skill", element], "mult": mult, "push": push, "freeze": 0.0}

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
	attack_t = attack_time()
	var aim: Vector2 = (target - pos).normalized()
	var rr := reach()
	aim_dir = aim
	attack_age = 0.0
	var mult: float = atk.mult * (3.0 if empowered else 1.0) * (0.8 if has("echoblade") else 1.0)
	empowered = false
	if atk.arc > 0.0:
		for e in _near(pos, rr + 20.0):
			var to: Vector2 = e.pos - pos
			if to.length() < rr + KINDS[e.kind].r and absf(aim.angle_to(to)) < atk.arc:
				_hurt(e, power(mult, atk.tags), to.normalized() * 90.0)
		if boss and boss.pos.distance_to(pos) < rr + boss.r:
			_hurt_boss(power(mult, atk.tags))
		_fx("spin" if atk.arc > PI else "slash", pos, rr, 0.18, aim.angle())
	else:
		_volley(aim, 1 + up("split") + int(m("extra")), 0.13, mult, 1.0, attack_id == "fire", atk.tags)
	if has("echoing") and rng.randf() < 0.2:
		attack_t = 0.07
	sfx({"sword": "swing1", "axe": "axe", "fists": "punch", "bow": "bow", "fire": "fire"}[attack_id])
	combo += 1
	if combo >= wave_hits():
		combo = 0
		for i in (2 if has("oath") else 1):
			_special(aim, i)
	if hero_id == "monk":
		palm += 1
		if palm >= 10 or rng.randf() < 0.15:
			palm = 0
			_area(target, 85.0 * area(), power(2.6, ["attack", "phys"]), 140.0)
			_fx("burst", target, 85.0 * area(), 0.25)
	if has("coil") and rng.randf() < 0.25:
		var near := _near(pos, 300.0)
		for i in mini(3, near.size()):
			var e: Enemy = near[rng.randi_range(0, near.size() - 1)]
			_fx("zap", e.pos, 0.0, 0.2)
			_hurt(e, power(1.5, ["light"]), Vector2.ZERO)
		if boss:
			_fx("zap", boss.pos, 0.0, 0.2)
			_hurt_boss(power(1.5, ["light"]))

func _special(aim: Vector2, nth: int) -> void:
	match attack_id:
		"fire":
			_volley(aim.rotated(0.35 * nth), 1, 0.0, atk.mult * 2.5, 1.9, true, atk.tags)
		"bow":
			_volley(aim.rotated(PI * nth), 7, 0.16, atk.mult, 1.0, false, atk.tags)
		_:
			var r := reach() * (1.6 + 0.5 * nth) * area()
			_area(pos, r, power(atk.mult * 1.5, atk.tags), 220.0)
			_fx("wave", pos, r, 0.35)

## Fires n projectiles in a fan. Fire bolts explode, the others can pierce.
func _volley(aim: Vector2, n: int, spread: float, mult: float, size: float, fiery: bool, tags: Array) -> void:
	for i in n:
		var v := aim.rotated((i - (n - 1) * 0.5) * spread) * (430.0 if fiery else 680.0)
		_bolt(pos + aim * 16.0, v, power(mult, tags), size, maxf(reach(), 330.0) * 1.25,
			74.0 * size * (area() + 0.3 * up("wide")) if fiery else 0.0, up("pierce"), "skill" in tags)

func _bolt(from: Vector2, v: Vector2, dmg: float, size: float, dist: float, blast: float, pierce: int, skill: bool) -> void:
	bolts.append({"pos": from, "v": v, "dmg": dmg, "skill": skill, "size": size, "t": dist / v.length(),
		"pierce": pierce, "hit": [], "blast": blast})

func _bolts(dt: float) -> void:
	for b in bolts:
		b.pos += b.v * dt
		b.t -= dt
		var stop := false
		if boss and not boss in b.hit and b.pos.distance_to(boss.pos) < boss.r + 8.0:
			stop = true
			if b.blast <= 0.0:
				_hurt_boss(b.dmg, b.skill)
		elif boss == null:
			for e in _near(b.pos, 30.0):
				if e.hp > 0.0 and not e in b.hit and e.pos.distance_to(b.pos) < KINDS[e.kind].r + 9.0 * b.size:
					if b.blast > 0.0:
						stop = true
						break
					_hurt(e, b.dmg, b.v.normalized() * 60.0, b.skill)
					b.hit.append(e)
					if b.hit.size() > b.pierce:
						stop = true
						break
		if stop:
			b.t = 0.0
			if b.blast > 0.0:
				_area(b.pos, b.blast, b.dmg, 70.0, 0.0, b.skill)
				sfx("boom" if b.size > 1.5 else "hit1")
				_fx("fire", b.pos, b.blast, 0.3)
	bolts = bolts.filter(func(b): return b.t > 0.0)

func _skills(dt: float) -> void:
	attack_age += dt
	if cyclone_t > 0.0:
		cyclone_t -= dt
		cyclone_tick -= dt
		if cyclone_tick <= 0.0:
			cyclone_tick += 0.25
			_area(pos, 135.0 * area(), power(0.6, ["skill", "phys"]), -110.0 if up("drag") > 0 else 30.0, 0.0, true)
	if ward_t > 0.0:
		ward_t -= dt
		ward_tick -= dt
		if ward_tick <= 0.0:
			ward_tick += 0.4
			_area(pos, 125.0 * area(), power(0.5, ["skill", "cold"]), 260.0, 0.0, true)
	if blades_t > 0.0:
		blades_t -= dt
		blades_tick -= dt
		if blades_tick <= 0.0:
			blades_tick += 0.2
			for p in blade_spots():
				_area(p, 46.0 * area(), power(0.75, ["skill", "phys"]), 50.0, 0.0, true)
	if storm_t > 0.0:
		storm_t -= dt
		storm_tick -= dt
		if storm_tick <= 0.0:
			storm_tick += 0.11
			for i in 3:
				_volley(Vector2.from_angle(storm_t * 5.0 + TAU * i / 3.0), 1 + int(m("extra")), 0.2, 0.7, 1.0, false, ["skill", "phys", "proj"])
	var due := strikes.filter(func(s): return s.t <= dt)
	strikes = strikes.filter(func(s): return s.t > dt)
	for s in strikes:
		s.t -= dt
	for s in due:
		_area(s.pos, s.r, power(s.mult, s.tags), s.push, s.freeze, true)
		_fx({"fire": "fire", "cold": "frost", "light": "shock"}.get(s.tags[1], "burst"), s.pos, s.r, 0.45)
		sfx({"fire": "boom", "cold": "ice", "light": "star" if s.life > 0.2 else "zap"}.get(s.tags[1], "quake"))
		jolt = maxf(jolt, minf(9.0, s.mult * 1.4))
	for z in zones:
		z.t -= dt
		z.tick -= dt
		if z.tick <= 0.0:
			z.tick += 0.3
			_area(z.pos, z.r, power(0.55, ["skill", "phys"]), -150.0, 0.0, true)
		if z.t <= 0.0 and up("barbs") > 0:
			strikes.append(_strike(z.pos, 0.01, z.r, 5.0, 150.0))
	zones = zones.filter(func(z): return z.t > 0.0)

func blade_spots() -> Array:
	var out := []
	var n := 3 + up("more")
	for i in n:
		out.append(pos + Vector2.from_angle(time * 5.0 + TAU * i / n) * 112.0 * area())
	return out

func _area(c: Vector2, r: float, dmg: float, push: float, freeze := 0.0, skill := false) -> void:
	for e in _near(c, r + 20.0):
		if e.pos.distance_to(c) < r + KINDS[e.kind].r:
			_hurt(e, dmg, (e.pos - c).normalized() * push, skill)
			e.frozen = maxf(e.frozen, freeze)
	if boss and boss.pos.distance_to(c) < r + boss.r:
		_hurt_boss(dmg, skill)

## Bonuses that depend on the target or on luck, shared by monsters and the boss.
func _final(dmg: float, at: Vector2) -> float:
	if hero_id == "sniper":
		dmg *= 1.0 + 0.6 * clampf((at.distance_to(pos) - 80.0) / 300.0, 0.0, 1.0)
	crit = rng.randf() < crit_chance()
	if crit:
		dmg *= 1.6 + m("critm")
	return dmg

func _hurt(e: Enemy, dmg: float, push: Vector2, skill := false, plain := false) -> void:
	if e.hp <= 0.0:
		return
	if e.frozen > 0.0 and up("shatter") > 0:
		dmg *= 1.6
	if not plain:
		dmg = _final(dmg, e.pos)
		if skill and hero_id == "sage":
			e.burn = maxf(e.burn if e.burn_t > 0.0 else 0.0, dmg * 0.2)
			e.burn_t = 3.0
		if not skill:
			if has("venom"):
				e.burn = maxf(e.burn if e.burn_t > 0.0 else 0.0, dmg * 0.2)
				e.burn_t = 3.0
			if has("thirst") and thirst >= 0.5:
				thirst -= 0.5
				hp = minf(max_hp, hp + 0.5)
		if crit or dmg >= 60.0:
			_number(e.pos, dmg, crit)
		if has("overcharge") and not chaining:
			for o in _near(e.pos, 130.0):
				if o != e and o.hp > 0.0:
					chaining = true
					_hurt(o, dmg * 0.35, Vector2.ZERO, false, true)
					chaining = false
					break
	e.hp -= dmg
	e.push = push * (0.3 if e.kind == BRUTE else 1.0)
	e.flash = 0.1
	if e.hp <= 0.0:
		kills += 1
		if up("blood") > 0 and kills % 4 == 0:
			hp = minf(max_hp, hp + up("blood"))
		heal_acc += m("killheal")
		if heal_acc >= 1.0:
			hp = minf(max_hp, hp + floorf(heal_acc))
			heal_acc -= floorf(heal_acc)
		if has("lantern") and rng.randf() < 0.2:
			strikes.append(_strike(e.pos, 0.12, 95.0, 2.0, 80.0, "fire"))
		orbs.append({"pos": e.pos, "xp": KINDS[e.kind].xp, "pull": false})
		streak += 1
		streak_t = 3.0
		if has("grave") and rng.randf() < 0.12 and minions.size() < 10:
			_raise("skeleton", e.pos, 10.0)
		_die(e)
	elif not plain:
		sfx("hit2")

func _die(e: Enemy) -> void:
	fx.append({"kind": "die", "pos": e.pos, "r": KINDS[e.kind].r, "t": 0.0, "life": 0.75, "ang": (pos - e.pos).angle(), "who": e.kind, "push": e.push})
	sfx("bone%d" % rng.randi_range(1, 3))

func _number(at: Vector2, dmg: float, big: bool) -> void:
	fx.append({"kind": "num", "pos": at + Vector2(rng.randf_range(-10, 10), -40), "r": 0.0, "t": 0.0, "life": 0.6, "ang": 0.0, "text": str(roundi(dmg)), "big": big})

func _hurt_boss(dmg: float, skill := false, plain := false) -> void:
	if not plain:
		dmg = _final(dmg, boss.pos)
		if skill and hero_id == "sage":
			boss.burn = maxf(boss.burn if boss.burn_t > 0.0 else 0.0, dmg * 0.2)
			boss.burn_t = 3.0
		if not skill:
			if has("venom"):
				boss.burn = maxf(boss.burn if boss.burn_t > 0.0 else 0.0, dmg * 0.2)
				boss.burn_t = 3.0
			if has("thirst") and thirst >= 0.5:
				thirst -= 0.5
				hp = minf(max_hp, hp + 0.5)
		if dmg > 12.0:
			_number(boss.pos + Vector2(rng.randf_range(-30, 30), -60), dmg, crit)
	boss.hp -= dmg
	boss.flash = 0.08
	if boss.hp <= 0.0:
		state = "won"

func hurt_player(dmg: float) -> void:
	if invuln > 0.0:
		return
	if has("stone") and stone_next <= 0.0:
		stone_next = 8.0
		invuln = 0.5
		_fx("block", pos, 36.0, 0.35)
		sfx("block")
		return
	sfx("hurt")
	jolt = maxf(jolt, 7.0)
	hp = maxf(0.0, hp - dmg * dmg_scale() * (0.6 if rage_t > 0.0 else 1.0)
		* (0.4 if ward_t > 0.0 else 1.0) * (0.8 if hero_id == "oath" else 1.0) * (1.0 - minf(0.6, m("armor"))))
	if hero_id == "oath":
		strikes.append(_strike(pos, 0.01, 140.0, 2.5, 220.0))
	invuln = 0.4
	if hp <= 0.0 and has("breath") and not breath_used:
		breath_used = true
		hp = max_hp * 0.4
		invuln = 1.5
		strikes.append(_strike(pos, 0.01, 280.0, 6.0, 300.0))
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
		elif time > 70.0 and roll < 0.46:
			e.kind = BOMBER
		elif time > 90.0 and roll < 0.52:
			e.kind = BRUTE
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
	burn_tick += dt
	var burning := burn_tick >= 0.5
	if burning:
		burn_tick -= 0.5
		if boss and boss.burn_t > 0.0:
			boss.burn_t -= 0.5
			_hurt_boss(boss.burn * 0.5, false, true)
	var lures := minions.filter(func(g): return g.kind == "golem")
	for e in enemies:
		if e.hp <= 0.0:
			continue
		if burning and e.burn_t > 0.0:
			e.burn_t -= 0.5
			_hurt(e, e.burn * 0.5, Vector2.ZERO, false, true)
			if e.hp <= 0.0:
				continue
		e.flash -= dt
		if e.frozen > 0.0:
			e.frozen -= dt
			continue
		var k: Dictionary = KINDS[e.kind]
		var to: Vector2 = pos - e.pos
		var d := to.length()
		var dir := to / maxf(d, 0.01)
		for g in lures:
			if g.pos.distance_squared_to(e.pos) < 52900.0:
				dir = (g.pos - e.pos).normalized()
				if g.pos.distance_squared_to(e.pos) < 1900.0:
					dir = Vector2.ZERO
		if e.kind == SPITTER:
			e.shoot -= dt
			if e.shoot <= 0.0 and d < 460.0:
				e.shoot = 2.8
				_shoot(e.pos, dir * 190.0, k.dmg)
			if d < 300.0:
				dir = -dir * 0.6
			elif d < 360.0:
				dir = Vector2.ZERO
		elif e.kind == BOMBER:
			if e.lit:
				dir = Vector2.ZERO
				e.shoot -= dt
				if e.shoot <= 0.0:
					e.hp = 0.0
					_fx("fire", e.pos, BOMB_R, 0.4)
					sfx("boom")
					jolt = maxf(jolt, 5.0)
					if d < BOMB_R + 10.0:
						hurt_player(k.dmg)
					continue
			elif d < 75.0:
				e.lit = true
				e.shoot = 0.75
		var v: Vector2 = dir * k.speed * (0.65 if d < 200.0 and has("chill") else 1.0)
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
		if d < k.r + 16.0 and e.kind != BOMBER:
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
				sfx("pickup")
				o.xp = 0
	orbs = orbs.filter(func(o): return o.xp > 0)
	# Merge the oldest orb into the newest so the list stays short on weak phones.
	while orbs.size() > 260:
		var old = orbs.pop_front()
		orbs[-1].xp += old.xp

func _level_up() -> void:
	xp -= xp_need()
	level += 1
	var pool: Array = Data.SHARED_UPS.duplicate()
	for piece in [attack_id] + skills + passives:
		for id in Data.BUILD_UPS.get(piece, []):
			if not id in pool:
				pool.append(id)
	pool = pool.filter(func(id): return up(id) < Data.UPGRADES[id].max)
	choices.clear()
	while choices.size() < 3 and not pool.is_empty():
		choices.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	if not choices.is_empty():
		state = "levelup"
		sfx("level")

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
		_die(e)
	enemies.clear()
	grid.clear()
	shots.clear()
	for o in orbs:
		o.pull = true
	boss_center = pos.limit_length(ARENA - BOSS_ARENA)
	sounds.clear()
	sfx("bell")
	jolt = 8.0
	boss = Boss.new()
	boss.pos = boss_center + Vector2(0, -260)
	boss.max_hp = 6000.0 * pow(1.3, level_map - 1)
	boss.hp = boss.max_hp
	hp = minf(max_hp, hp + max_hp * 0.3)
	_fx("wave", boss.pos, 300.0, 0.8)

func enraged() -> bool:
	return boss != null and (boss.hp < boss.max_hp * 0.4 or boss.age > 100.0)

func _boss(dt: float) -> void:
	if boss == null or state != "run":
		return
	boss.flash -= dt
	boss.age += dt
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
				sfx("axe")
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
			sfx("slam")
			jolt = maxf(jolt, 6.0)
			if g.pos.distance_to(pos) < g.r + 10.0:
				hurt_player(g.dmg)
	telegraphs = telegraphs.filter(func(g): return g.t > 0.0)

func _fx(kind: String, p: Vector2, r: float, life: float, ang := 0.0) -> void:
	fx.append({"kind": kind, "pos": p, "r": r, "t": 0.0, "life": life, "ang": ang})
