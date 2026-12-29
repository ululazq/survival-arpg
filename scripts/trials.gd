extends RefCounted
## The trials of the bosses. At certain points of his life a boss cannot be hurt until his trial is over.
## Whoever passes it finds him exposed for a moment, longer if nothing went wrong.
## The state lives in sim.trial, so tests and drawing read the same numbers as the rules.

const BLAST := 30.0
const BANDS := [0.0, 190.0, 360.0, 520.0]
const LANE := 130.0
const CHAIN := 165.0
const STAR := 58.0
## Each of these goes in rounds: a warning, then a blast that spares only one place.
const ROUNDS := ["sanctuary", "bands", "lanes", "memory"]

## Parts of the boss's life at which a trial begins.
static func gates(tier: int, bosses: int, last := false, extra := 0) -> Array:
	if last:
		return [0.66, 0.33] if tier < 2 and extra == 0 else [0.75, 0.5, 0.25]
	if bosses > 1:
		return [0.5] if tier < 2 and extra == 0 else [0.66, 0.33]
	var at := mini(3, tier + extra)
	return [[0.5], [0.7, 0.35], [0.75, 0.5, 0.25], [0.8, 0.55, 0.3]][at]

static func make(kind: String) -> Dictionary:
	return {"kind": kind, "t": 0.0, "wait": 1.0, "warn": 1.0, "pause": 0.0, "round": 0, "rounds": 0, "flash": 0.0, "fails": 0,
		"spots": [], "at": Vector2.ZERO, "goal": Vector2.ZERO, "r": 0.0, "angle": 0.0, "pick": 0, "order": [], "show": 0.0, "limit": 30.0, "left": 0, "watch": false, "from": Vector2.ZERO, "tick": 0.0}

## What the player has to do, in a few words.
static func hint(sim) -> String:
	var t: Dictionary = sim.trial
	match t.kind:
		"anchors":
			return "Break the %s, %d left" % [sim.boss.info.anchor[1], t.left]
		"sanctuary":
			return "Reach the light before the arena burns"
		"bands":
			return "Stand on the ring of light"
		"lanes":
			return "Only the lane of light is safe"
		"memory":
			return "Remember the order of the safe quarters" if t.show > 0.0 else "Safe quarter %d of %d" % [mini(t.round + 1, t.rounds), t.rounds]
		"flood":
			return "Stay in the clean air"
		"tether":
			return "Break the stake that holds your chain"
		"bells":
			return "Walk through the gaps"
		"mourners":
			return "Stop the mourners, each one heals %s" % ("her" if sim.boss.info.pronoun == "She" else "him")
		"stars":
			return "Step on every star before it falls"
		"still":
			return "Stand still" if t.watch else "Get ready to stand still"
	return ""

## How much of the trial is left, from 1 to 0.
static func left(sim) -> float:
	var t: Dictionary = sim.trial
	match t.kind:
		"sanctuary", "bands", "lanes", "memory", "stars", "still":
			return clampf(1.0 - float(t.round) / maxi(1, t.rounds), 0.0, 1.0)
		"mourners":
			return clampf(float(t.left) / maxi(1, t.rounds), 0.0, 1.0)
	return clampf(1.0 - t.t / t.limit, 0.0, 1.0)

static func step(sim, dt: float) -> void:
	var t: Dictionary = sim.trial
	if t.t == 0.0:
		_begin(sim, t)
	t.t += dt
	t.flash = maxf(0.0, t.flash - dt)
	if t.kind in ROUNDS:
		_rounds(sim, t, dt)
		return
	match t.kind:
		"anchors":
			t.left = sim.enemies.filter(func(e): return e.prop != "" and e.hp > 0.0).size()
			t.wait -= dt
			if t.wait <= 0.0:
				t.wait = maxf(1.1, 1.9 - 0.25 * sim.tier)
				_slam(sim, 88.0, 0.95)
			if t.left == 0:
				_end(sim)
			elif t.t > t.limit:
				# Too slow: they burst, which hurts, and the fight goes on.
				_clear(sim)
				_fail(sim, t, BLAST)
				_end(sim)
		"tether":
			t.left = sim.enemies.filter(func(e): return e.prop != "" and e.hp > 0.0).size()
			t.wait -= dt
			if t.wait <= 0.0:
				t.wait = 1.35 - 0.12 * sim.tier
				_slam(sim, 74.0, 0.85)
			if t.left == 0 or t.t > t.limit:
				if t.left > 0:
					t.fails += 1
					_clear(sim)
				_end(sim)
		"flood":
			t.wait -= dt
			if t.at.distance_to(t.goal) < 12.0:
				t.goal = _spot(sim, t.at, 160.0, 420.0, 170.0)
			if t.t > 2.0:
				t.at = t.at.move_toward(t.goal, (78.0 + 9.0 * sim.tier) * dt)
				t.r = maxf(122.0, t.r - 4.0 * dt)
				t.tick -= dt
				if t.tick <= 0.0 and sim.pos.distance_to(t.at) > t.r + 8.0:
					t.tick = 0.5
					_fail(sim, t, 9.0)
			if sim.tier > 0 and t.wait <= 0.0:
				t.wait = 2.6
				_slam(sim, 62.0, 1.0)
			if t.t > t.limit:
				_end(sim)
		"bells":
			if sim.waves.is_empty():
				_end(sim)
		"mourners":
			t.wait -= dt
			if t.wait <= 0.0 and t.round < t.rounds:
				t.round += 1
				t.wait = 0.85
				var e = sim._enemy(sim.HUSK, sim.boss_center + Vector2.from_angle(t.angle + t.round * 2.4) * (sim.BOSS_ARENA - 40.0))
				e.mourns = true
				e.hp = sim.boss.max_hp * 0.011
				e.max_hp = e.hp
			t.left = t.rounds - t.round + sim.enemies.filter(func(e): return e.mourns and e.hp > 0.0).size()
			if t.left == 0:
				_end(sim)
		"stars":
			t.wait -= dt
			for s in t.spots:
				if not s[1] and sim.pos.distance_to(s[0]) < STAR:
					s[1] = true
					sim._fx("heal", s[0], STAR, 0.4)
					sim.sfx("pickup")
			var missed: int = t.spots.filter(func(s): return not s[1]).size()
			if missed == 0 or t.wait <= 0.0:
				if missed > 0:
					for s in t.spots:
						if not s[1]:
							sim._fx("fire", s[0], 170.0, 0.45)
					sim.sfx("boom")
					_fail(sim, t, 17.0 * missed)
				t.round += 1
				if t.round >= t.rounds:
					_end(sim)
				else:
					_stars(sim, t)
		"still":
			_still(sim, t, dt)

static func _begin(sim, t: Dictionary) -> void:
	var boss = sim.boss
	var tier: int = sim.tier
	_clear(sim)
	sim.enemies.clear()
	for list in [sim.telegraphs, sim.waves, sim.walls, sim.shots, sim.pools, sim.later]:
		list.clear()
	sim._fx("burst", boss.pos, 90.0, 0.4)
	boss.pos = sim.boss_center
	boss.mode = "trial"
	boss.last = ""
	sim._fx("wave", boss.pos, 340.0, 0.7)
	sim.sfx("bell")
	sim.jolt = maxf(sim.jolt, 7.0)
	t.angle = sim.rng.randf() * TAU
	match t.kind:
		"anchors":
			t.limit = 24.0
			t.wait = 2.0
			var n: int = mini(5, 3 + tier)
			t.left = n
			for i in n:
				_object(sim, boss.info.anchor[0], sim.boss_center + Vector2.from_angle(t.angle + TAU * i / n) * 300.0, 0.045)
		"tether":
			t.limit = 14.0
			t.wait = 1.4
			t.at = sim.boss_center + (sim.pos - sim.boss_center).limit_length(sim.BOSS_ARENA - 150.0)
			_object(sim, "post_skull", t.at, 0.09 + 0.02 * tier)
			t.left = 1
		"flood":
			t.limit = 13.0
			t.r = 150.0
			t.wait = 3.5
			t.at = _spot(sim, sim.pos, 0.0, 200.0, 170.0)
			t.goal = t.at
		"bells":
			t.rounds = 5 + tier
			t.limit = 5.8 + 1.2 * t.rounds
			var gap: float = (sim.pos - boss.pos).angle() + sim.rng.randf_range(-0.6, 0.6)
			for i in t.rounds:
				sim.waves.append({"pos": boss.pos, "r": boss.r, "wait": 1.0 + 1.2 * i, "v": 215.0, "gap": gap, "half": 0.4, "dmg": 17.0})
				gap += sim.rng.randf_range(0.5, 1.0) * (1.0 if sim.rng.randf() < 0.5 else -1.0)
		"mourners":
			t.rounds = 8 + 2 * tier
			t.left = t.rounds
			t.wait = 0.8
		"stars":
			t.rounds = 3
			_stars(sim, t)
		"still":
			t.rounds = 3 + mini(tier, 2)
			_dance(sim, t)
		_:
			t.rounds = {"sanctuary": 3, "bands": 5, "lanes": 5, "memory": 3}[t.kind] + mini(tier, 2)
			if t.kind == "memory":
				var last := -1
				for i in t.rounds:
					var next: int = sim.rng.randi_range(0, 3)
					if next == last:
						next = (next + 1 + sim.rng.randi_range(0, 2)) % 4
					t.order.append(next)
					last = next
				t.show = 0.8 + 0.8 * t.rounds
			_round(sim, t)

## Ends the trial. The boss stands exposed, longer if the hero made no mistake.
static func _end(sim) -> void:
	var t: Dictionary = sim.trial
	sim.trial = {}
	sim.boss.mode = "stun"
	sim.boss.t = 4.5 if t.fails == 0 else 2.8
	sim.boss.since = 0.0
	sim.telegraphs.clear()
	sim._fx("wave", sim.boss.pos, 260.0, 0.6)
	sim.sfx("quake")

static func _fail(sim, t: Dictionary, dmg: float) -> void:
	if sim.invuln <= 0.0:
		t.fails += 1
		sim.hurt_player(dmg)

static func _slam(sim, r: float, sec: float) -> void:
	sim.telegraphs.append({"pos": sim.pos, "follow": true, "r": r, "wait": 0.0, "t": sec, "life": sec, "dmg": 18.0})

static func _clear(sim) -> void:
	for e in sim.enemies:
		if e.hp > 0.0:
			sim._die(e)
			e.hp = 0.0

static func _object(sim, prop: String, at: Vector2, part: float) -> void:
	var e = sim._enemy(sim.HUSK, at)
	e.pos = at
	e.prop = prop
	e.r = 26.0
	e.hp = sim.boss.max_hp * part
	e.max_hp = e.hp

## A place in the arena, between two distances from another one and away from the edge.
static func _spot(sim, from: Vector2, near: float, far: float, edge: float) -> Vector2:
	var best: Vector2 = sim.boss_center
	for i in 20:
		var p: Vector2 = from + Vector2.from_angle(sim.rng.randf() * TAU) * sim.rng.randf_range(near, far)
		var out: float = p.distance_to(sim.boss_center)
		if out < sim.BOSS_ARENA - edge and out > 90.0:
			return p
	return best + (from - best).limit_length(sim.BOSS_ARENA - edge)

# --- rounds of a warning and a blast -----------------------------------------

static func _round(sim, t: Dictionary) -> void:
	var hard: float = 0.12 * sim.tier
	match t.kind:
		"sanctuary":
			t.warn = 2.7 - hard
			t.r = 92.0 - 5.0 * sim.tier
			t.spots = [_spot(sim, sim.pos, 150.0, 340.0, 110.0)]
			if sim.tier == 0:
				t.spots.append(_spot(sim, sim.pos, 150.0, 340.0, 110.0))
		"bands":
			t.warn = 2.0 - hard
			t.pick = (t.pick + sim.rng.randi_range(1, 2)) % 3
		"lanes":
			t.warn = 1.9 - hard
			t.angle += PI * 0.5 + sim.rng.randf_range(-0.3, 0.3)
			var jump: int = sim.rng.randi_range(1, 2) * (1 if sim.rng.randf() < 0.5 else -1)
			var here := lane_of(sim, sim.pos)
			t.pick = here + jump if here + jump in range(1, 7) else clampi(here - jump, 1, 6)
		"memory":
			t.warn = 1.9 - hard
			t.pick = t.order[t.round]
	t.wait = t.warn

static func _rounds(sim, t: Dictionary, dt: float) -> void:
	if t.show > 0.0:
		t.show -= dt
		return
	if t.pause > 0.0:
		t.pause -= dt
		if t.pause <= 0.0:
			t.round += 1
			if t.round >= t.rounds:
				_end(sim)
			else:
				_round(sim, t)
		return
	t.wait -= dt
	if t.wait <= 0.0:
		t.flash = 0.45
		t.pause = 0.45
		sim.jolt = maxf(sim.jolt, 7.0)
		sim.sfx("boom" if t.kind != "lanes" else "bow")
		if not safe(sim, sim.pos):
			_fail(sim, t, BLAST)

static func lane_of(sim, p: Vector2) -> int:
	return clampi(int(((p - sim.boss_center).dot(Vector2.from_angle(sim.trial.angle)) + sim.BOSS_ARENA) / LANE), 0, 7)

static func quarter_of(sim, p: Vector2) -> int:
	return int(fposmod((p - sim.boss_center).angle(), TAU) / (PI * 0.5)) % 4

## Would the next blast spare someone who stands here?
static func safe(sim, p: Vector2) -> bool:
	var t: Dictionary = sim.trial
	match t.kind:
		"sanctuary":
			return t.spots.any(func(s): return p.distance_to(s) < t.r)
		"bands":
			var out: float = p.distance_to(sim.boss_center)
			return out >= BANDS[t.pick] - 6.0 and out <= BANDS[t.pick + 1] + 6.0
		"lanes":
			return lane_of(sim, p) == t.pick
		"memory":
			return quarter_of(sim, p) == t.pick
	return true

# --- single trials -----------------------------------------------------------

static func _stars(sim, t: Dictionary) -> void:
	var n: int = 2 if sim.tier == 0 else 3
	t.warn = 3.4 if n == 2 else 4.4
	t.wait = t.warn
	t.spots = []
	var from: Vector2 = sim.pos
	for i in n:
		from = _spot(sim, from, 170.0, 300.0, 70.0)
		t.spots.append([from, false])

## The hero is driven around first, then watched.
static func _dance(sim, t: Dictionary) -> void:
	t.watch = false
	t.warn = 2.3
	t.wait = t.warn
	for i in 3:
		sim.telegraphs.append({"pos": sim.pos, "follow": true, "r": 84.0, "wait": 0.35 * i, "t": 0.8, "life": 0.8, "dmg": 16.0})

static func _still(sim, t: Dictionary, dt: float) -> void:
	t.wait -= dt
	if not t.watch:
		if t.wait <= 0.0:
			t.watch = true
			t.warn = 1.3
			t.wait = t.warn
			t.tick = 0.4 # time to let go of the stick
			sim.sfx("ward")
		return
	if t.tick > 0.0:
		t.tick -= dt
		t.from = sim.pos
	elif t.tick > -1.0 and sim.pos.distance_to(t.from) > 9.0:
		t.tick = -2.0
		t.flash = 0.45
		sim._fx("zap", sim.pos, 0.0, 0.3)
		sim.sfx("zap")
		_fail(sim, t, BLAST)
	if t.wait <= 0.0:
		t.round += 1
		if t.round >= t.rounds:
			_end(sim)
		else:
			_dance(sim, t)

## Where a careful player goes now, or Vector2.INF if any place will do. The test bots follow it.
static func refuge(sim) -> Vector2:
	var t: Dictionary = sim.trial
	var c: Vector2 = sim.boss_center
	var off: Vector2 = sim.pos - c
	match t.kind:
		"sanctuary":
			if t.spots.is_empty():
				return Vector2.INF
			var a: Vector2 = t.spots[0]
			var b: Vector2 = t.spots[-1]
			return a if a.distance_to(sim.pos) < b.distance_to(sim.pos) else b
		"bands":
			var mid: float = maxf(110.0, (BANDS[t.pick] + BANDS[t.pick + 1]) * 0.5)
			return c + (off.normalized() if off.length() > 1.0 else Vector2.RIGHT) * mid
		"lanes":
			var n := Vector2.from_angle(t.angle)
			return sim.pos + n * ((t.pick + 0.5) * LANE - sim.BOSS_ARENA - off.dot(n))
		"memory":
			if t.show > 0.0:
				return c + (off.normalized() if off.length() > 1.0 else Vector2.RIGHT) * 100.0
			return c + Vector2.from_angle((t.pick + 0.5) * PI * 0.5) * 110.0
		"flood":
			return t.at
		"stars":
			for s in t.spots:
				if not s[1]:
					return s[0]
		"anchors", "tether", "mourners":
			var best := Vector2.INF
			for e in sim.enemies:
				if e.hp > 0.0 and (best == Vector2.INF or e.pos.distance_to(sim.pos) < best.distance_to(sim.pos)):
					best = e.pos
			if best != Vector2.INF:
				return best + (sim.pos - best).limit_length(95.0)
	return Vector2.INF
