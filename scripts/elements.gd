extends RefCounted
## What each element does besides its damage. All functions work on a run (sim.gd).
## Burning and bleeding keep only their strongest wound. Poison adds up: it is a pool that drains.

const NAMES := {"phys": "Physical", "fire": "Fire", "cold": "Cold", "light": "Lightning", "poison": "Poison"}
const EFFECT := {
	"phys": "Physical hits sometimes make enemies bleed, critical ones always.",
	"fire": "Fire hits always burn.",
	"cold": "Cold hits slow enemies and sometimes freeze them.",
	"light": "Lightning hits sometimes shock. Shocked enemies take 25% more damage.",
	"poison": "Every poison hit adds to the poison already there.",
}
## Supports that turn a skill into another element.
const RITES := {"rite_fire": "fire", "rite_cold": "cold", "rite_light": "light", "rite_poison": "poison", "rite_phys": "phys"}
const WEAK := 1.25
const STRONG := 0.8

## The element among the tags of a skill, "" if it has none.
static func of(tags: Array) -> String:
	for t in tags:
		if NAMES.has(t):
			return t
	return ""

static func about(info: Dictionary) -> String:
	return "Weak to %s, resists %s" % [NAMES[info.weak].to_lower(), NAMES[info.strong].to_lower()]

## The first rite that changes anything wins.
static func turned(own: String, supports: Array) -> String:
	for id in supports:
		if RITES.has(id) and RITES[id] != own:
			return RITES[id]
	return ""

## A direct hit with the element sim.el.
static func touch(sim, t, dmg: float) -> void:
	if sim.has("omens"):
		t.marks = (t.marks if t.marks_t > 0.0 else 0) | (1 << NAMES.keys().find(sim.el))
		t.marks_t = 4.0
	match sim.el:
		"fire":
			burn(sim, t, dmg * 0.08)
		"cold":
			t.chill_t = 2.0
			if t != sim.boss and sim.rng.randf() < 0.08 + 0.07 * sim.lit.get("v_cold", 0.0):
				t.frozen = maxf(t.frozen, 0.8)
		"light":
			if sim.rng.randf() < 0.15 + 0.1 * sim.lit.get("v_light", 0.0):
				t.shock_t = 3.0
		"poison":
			poison(sim, t, dmg * 0.3 * (1.0 + 0.25 * sim.lit.get("v_poison", 0.0)))
		"phys":
			if sim.crit or sim.rng.randf() < 0.12 + 0.12 * sim.lit.get("v_phys", 0.0):
				bleed(sim, t, dmg * 0.2)

## How many different elements hit it lately.
static func omens(t) -> int:
	var n := 0
	if t.marks_t > 0.0:
		for i in NAMES.size():
			n += (t.marks >> i) & 1
	return n

static func _more(sim) -> float:
	return (1.0 + sim.m("burn") + 0.28 * sim.lit.get("v_rot", 0.0)) * (1.6 if sim.has("y_rot") else 1.0) * (1.8 if sim.by_main and sim.sup("agony") else 1.0) * (1.0 + sim.f("rot"))

static func burn(sim, t, dps: float) -> void:
	t.burn = maxf(t.burn if t.burn_t > 0.0 else 0.0, dps * _more(sim) * (1.0 + 0.25 * sim.lit.get("v_fire", 0.0)) * (0.5 if sim.has("redtide") else 1.0))
	t.burn_t = 3.0

static func bleed(sim, t, dps: float) -> void:
	t.bleed = maxf(t.bleed if t.bleed_t > 0.0 else 0.0, dps * _more(sim) * (1.6 if sim.by_main and sim.sup("openveins") else 1.0) * (2.0 if sim.has("redtide") else 1.0))
	t.bleed_t = 3.0

static func poison(sim, t, amount: float) -> void:
	t.venom += amount * _more(sim) * (1.4 if sim.by_main and sim.sup("quickvenom") else 1.0) * (0.5 if sim.has("redtide") else 1.0) * (1.8 if sim.has("plaguebearer") else 1.0)

static func iced(sim, t) -> bool:
	return t.chill_t > 0.0 or (t != sim.boss and t.frozen > 0.0)

## Damage of all wounds during half a second.
static func rot(sim, t) -> float:
	var sum := 0.0
	if t.burn_t > 0.0:
		t.burn_t -= 0.5
		sum += t.burn * 0.5
	if t.bleed_t > 0.0:
		t.bleed_t -= 0.5
		sum += t.bleed * 0.5
	if t.venom > 0.0:
		var part: float = minf(t.venom, maxf(0.5, t.venom * (0.44 if sim.any_sup("quickvenom") else 0.22)))
		t.venom -= part
		sum += part
	return sum

## A monster dies. What it still carried may go on to the others.
## New hits are only queued here, because this runs in the middle of another hit.
static func falls(sim, e) -> void:
	if sim.has("censer") or sim.any_sup("spread"):
		var left := 3
		for o in sim._near(e.pos, 150.0):
			if left > 0 and o != e and o.hp > 0.0 and o.pos.distance_to(e.pos) < 150.0:
				left -= 1
				if e.burn_t > 0.0:
					o.burn = maxf(o.burn if o.burn_t > 0.0 else 0.0, e.burn)
					o.burn_t = 3.0
				if e.bleed_t > 0.0:
					o.bleed = maxf(o.bleed if o.bleed_t > 0.0 else 0.0, e.bleed)
					o.bleed_t = 3.0
				o.venom += e.venom * 0.5
	# A miniboss has far more life than his crowd, so his blast is capped.
	var blast: float = minf(e.max_hp, 60.0 * sim.hp_scale())
	if e.bleed_t > 0.0:
		if sim.any_sup("bloodburst"):
			_burst(sim, e.pos, 105.0, blast * 0.2, "phys", "gore")
		if sim.has("bloodscent"):
			sim.heal(1.0)
	if e.burn_t > 0.0 and sim.has("pyreheart"):
		_burst(sim, e.pos, 105.0, blast * 0.2, "fire", "")
	if e.frozen > 0.0 and sim.has("glacier"):
		_burst(sim, e.pos, 115.0, blast * 0.25, "cold", "")
	if e.shock_t > 0.0 and sim.has("conductor"):
		var jumps := 2
		for o in sim._near(e.pos, 220.0):
			if jumps > 0 and o != e and o.hp > 0.0 and o.pos.distance_to(e.pos) < 220.0:
				jumps -= 1
				sim.fx.append({"kind": "arc", "pos": o.pos, "from": e.pos, "r": 0.0, "t": 0.0, "life": 0.25, "ang": 0.0})
				sim.strikes.append(sim._strike(o.pos, 0.05, 40.0, 1.3, 20.0, "light"))

static func _burst(sim, at: Vector2, r: float, dmg: float, element: String, look: String) -> void:
	# Enough at once is enough, also for the phone.
	if sim.strikes.size() > 40:
		return
	var s: Dictionary = sim._strike(at, 0.08, r, 0.0, 60.0, element)
	s.flat = dmg
	s.look = look
	sim.strikes.append(s)
