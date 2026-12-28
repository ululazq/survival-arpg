extends RefCounted
## The passive tree every hero shares. Six sectors around a circle follow the TWRPG main stats:
## Hero 6 starts in the centre, inside the ring of minion nodes.
## 0 strength, 1 strength/agility, 2 agility, 3 agility/intelligence, 4 intelligence, 5 intelligence/strength.
## Node ids are "<sector><slot>", for example "3n". Slot s is a hero start and is always owned.

const LABELS := {
	"dmg": "damage", "attack": "attack damage", "skill": "skill damage", "phys": "physical damage", "fire": "fire damage",
	"cold": "cold damage", "light": "lightning damage", "aspd": "attack speed", "range": "attack range",
	"area": "area of effect", "hp": "max HP", "speed": "move speed", "cdr": "skill recharge speed", "crit": "critical chance",
	"critm": "critical damage", "armor": "less damage taken", "minion": "minion damage", "minion_life": "minion duration",
}

const SECTORS := [
	{"a": {"phys": 0.12}, "b": {"hp": 0.08}, "c": {"attack": 0.12}, "d": {"hp": 0.1}, "e": {"phys": 0.14},
		"n": ["Blood Harvest", {"killheal": 0.3, "phys": 0.15}], "k": ["pact", "Crimson Pact", "Skills recharge 65% faster, but each use costs 7% of max HP."],
		"g": {"attack": 0.08, "hp": 0.04}, "h": ["Reaver", {"attack": 0.2, "aspd": 0.06}]},
	{"a": {"aspd": 0.06}, "b": {"attack": 0.12}, "c": {"crit": 0.04}, "d": {"crit": 0.05}, "e": {"aspd": 0.07},
		"n": ["Duelist", {"critm": 0.5, "crit": 0.04}], "k": ["echoblade", "Echo Blade", "Special attacks come every 3rd hit, but normal attacks deal 20% less."],
		"g": {"aspd": 0.04, "crit": 0.02}, "h": ["Precision", {"crit": 0.08, "speed": 0.04}]},
	{"a": {"speed": 0.04}, "b": {"aspd": 0.07}, "c": {"dmg": 0.08}, "d": {"speed": 0.05}, "e": {"aspd": 0.08},
		"n": ["Flow", {"aspd": 0.12, "speed": 0.06}], "k": ["momentum", "Momentum", "Moving builds up to 60% more damage. Standing still deals 15% less."],
		"g": {"dmg": 0.05, "speed": 0.02}, "h": ["Wind Runner", {"speed": 0.08, "range": 0.1}]},
	{"a": {"range": 0.1}, "b": {"proj": 0.14}, "c": {"light": 0.14}, "d": {"proj": 0.16}, "e": {"light": 0.16},
		"n": ["Volley", {"extra": 1.0}], "k": ["overcharge", "Overcharge", "Lightning bonuses apply to all damage, and hits arc to one nearby enemy for 35%."],
		"g": {"range": 0.05, "dmg": 0.05}, "h": ["Prism", {"fire": 0.18, "cold": 0.18, "light": 0.18}]},
	{"a": {"skill": 0.12}, "b": {"cdr": 0.07}, "c": {"fire": 0.14}, "d": {"skill": 0.14}, "e": {"fire": 0.16},
		"n": ["Arcane Mind", {"cdr": 0.12, "area": 0.1}], "k": ["spellbound", "Spellbound", "Skills deal 50% more damage, attacks deal 50% less."],
		"g": {"skill": 0.08, "cdr": 0.03}, "h": ["Frostbrand", {"cold": 0.25, "freeze": 1.0}]},
	{"a": {"hp": 0.08}, "b": {"cold": 0.14}, "c": {"armor": 0.04}, "d": {"area": 0.08}, "e": {"armor": 0.05},
		"n": ["Sanctuary", {"regen": 1.5, "hp": 0.06}], "k": ["unbroken", "Unbroken", "Deal 1% more damage for every 4 max HP, but move 15% slower."],
		"g": {"hp": 0.05, "area": 0.04}, "h": ["Colossus", {"hp": 0.15, "area": 0.1}]},
]

const RING := [["", {"minion": 0.15}], ["Bone Legion", {"minions": 1.0}], ["", {"minion": 0.15}],
	["Soul Bond", {"minion": 0.15, "minion_life": 0.3}], ["", {"minion": 0.15}], ["Long Night", {"cdr": 0.06, "minion": 0.12}]]

# slot: [distance from the centre, angle offset in degrees]
const SLOTS := {"s": [130, 0], "a": [215, 0], "b": [292, -15], "c": [292, 15], "n": [365, 0], "d": [440, -11], "e": [440, 11],
	"k": [515, 0], "g": [215, 30], "h": [375, 30], "m": [78, 30]}

static var nodes := _build()

static func _build() -> Dictionary:
	var out := {}
	for i in 6:
		for slot in SLOTS:
			var id := "%d%s" % [i, slot]
			var at: Vector2 = Vector2.from_angle(deg_to_rad(-90 + 60 * i + SLOTS[slot][1])) * SLOTS[slot][0]
			var node := {"pos": at, "links": [], "mods": {}, "name": "", "kind": "small"}
			var d = SECTORS[i].get(slot)
			match slot:
				"s":
					node.kind = "start"
				"m":
					node.kind = "notable" if RING[i][0] != "" else "small"
					node.name = RING[i][0]
					node.mods = RING[i][1]
				"n", "h":
					node.kind = "notable"
					node.name = d[0]
					node.mods = d[1]
				"k":
					node.kind = "keystone"
					node.name = d[1]
					node.key = d[0]
					node.text = d[2]
				_:
					node.mods = d
			if not node.has("text"):
				node.text = describe(node.mods)
			out[id] = node
	out["6s"] = {"pos": Vector2.ZERO, "links": [], "mods": {}, "name": "", "kind": "start", "text": ""}
	for i in 6:
		var j := (i + 1) % 6
		_link(out, "6s", "%dm" % i)
		_link(out, "%dm" % i, "%dm" % j)
		_link(out, "%dm" % i, "%dg" % i)
		for pair in [["s", "a"], ["a", "b"], ["a", "c"], ["b", "n"], ["c", "n"], ["n", "d"], ["n", "e"], ["d", "k"], ["e", "k"], ["a", "g"], ["c", "h"]]:
			_link(out, "%d%s" % [i, pair[0]], "%d%s" % [i, pair[1]])
		_link(out, "%dg" % i, "%da" % j)
		_link(out, "%dh" % i, "%db" % j)
	return out

static func _link(out: Dictionary, a: String, b: String) -> void:
	out[a].links.append(b)
	out[b].links.append(a)

static func describe(mods: Dictionary) -> String:
	var lines := []
	for k in mods:
		match k:
			"killheal": lines.append("Heal 3 HP every 10 kills")
			"regen": lines.append("Regenerate %.1f HP per second" % mods[k])
			"extra": lines.append("+1 projectile for projectile attacks and Bolt Storm")
			"minions": lines.append("Raise Dead brings 1 more skeleton")
			"freeze": lines.append("Frost Nova freezes 1 second longer")
			"proj": lines.append("+%d%% projectile damage" % roundi(mods[k] * 100))
			"armor": lines.append("%d%% less damage taken" % roundi(mods[k] * 100))
			_: lines.append("+%d%% %s" % [roundi(mods[k] * 100), LABELS[k]])
	return "\n".join(lines)

static func start_of(sector: int) -> String:
	return "%ds" % sector

static func total(taken: Array) -> Dictionary:
	var out := {}
	for id in taken:
		for k in nodes[id].mods:
			out[k] = out.get(k, 0.0) + nodes[id].mods[k]
	return out

static func keystones(taken: Array) -> Array:
	return taken.filter(func(id): return nodes[id].kind == "keystone").map(func(id): return nodes[id].key)

static func can_take(taken: Array, sector: int, id: String) -> bool:
	if id in taken or nodes[id].kind == "start":
		return false
	return nodes[id].links.any(func(o): return o in taken or o == start_of(sector))

## A node may be refunded only if everything else stays connected to the start.
static func can_refund(taken: Array, sector: int, id: String) -> bool:
	return id in taken and valid(taken.filter(func(o): return o != id), sector)

static func valid(taken: Array, sector: int) -> bool:
	var seen := [start_of(sector)]
	var i := 0
	while i < seen.size():
		for o in nodes[seen[i]].links:
			if o in taken and not o in seen:
				seen.append(o)
		i += 1
	return seen.size() == taken.size() + 1
