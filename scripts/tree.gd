extends RefCounted
## The passive tree every hero shares. Six sectors around a circle follow the TWRPG main stats:
## Hero 6 starts in the centre, inside the ring of minion nodes.
## 0 strength, 1 strength/agility, 2 agility, 3 agility/intelligence, 4 intelligence, 5 intelligence/strength.
## Node ids are "<sector><slot>", for example "3n". Slot s is a hero start and is always owned.

const LABELS := {
	"dmg": "damage", "attack": "attack damage", "skill": "spell damage", "phys": "physical damage", "fire": "fire damage",
	"cold": "cold damage", "light": "lightning damage", "poison": "poison damage", "bleed": "chance to cause bleeding", "aspd": "attack and main skill speed", "range": "attack and main skill range",
	"area": "area of effect", "hp": "max HP", "speed": "move speed", "cdr": "skill recharge speed", "crit": "critical chance",
	"critm": "critical damage", "armor": "less damage taken", "minion": "minion damage", "minion_life": "minion duration",
	"projspeed": "projectile speed", "trigger": "damage of triggered skills", "burn": "burning, bleeding and poison damage", "ignite": "chance to burn on hit",
	"shock": "chance to shock on hit", "frost": "chance to freeze on hit", "bossdmg": "damage to bosses", "dodge": "chance to dodge a hit",
	"pickup": "pickup range", "movecd": "movement skill recharge speed", "close": "damage to enemies near you", "dur": "skill duration", "xp": "experience",
	"aura": "aura strength", "hex": "hex strength", "cry": "shout strength", "rest": "trigger recharge speed", "find": "chance for enemies to drop items",
	"main": "main skill damage", "press": "damage of skills with a button", "basic": "basic attack damage", "wide": "damage of skills that hit an area",
	"mend": "healing from everything", "minion_speed": "minion attack speed", "with_sword": "damage while you hold a sword", "with_axe": "damage while you hold an axe",
	"with_fists": "damage while you fight with your fists", "with_bow": "damage while you hold a crossbow", "with_fire": "damage while you hold a staff",
	"pow_weapon": "strength of skills in the weapon", "pow_armor": "strength of skills in the armor", "pow_helmet": "strength of skills in the helmet",
	"pow_gloves": "strength of skills in the gloves", "pow_shoes": "strength of skills in the shoes",
}

const ICONS := {"area": "wider", "crit": "crits", "critm": "critd", "minion": "skeletons", "minion_life": "m_life", "minions": "swarm", "extra": "multi",
	"projspeed": "faster", "ignite": "ignite", "shock": "shock", "frost": "frost", "freeze": "nova", "poison": "toxin", "bleed": "openveins", "leech": "leech", "pierce": "pierce", "bossdmg": "m_boss", "dodge": "roll", "with_sword": "sword", "with_axe": "axe", "with_fists": "fists", "with_bow": "bow", "with_fire": "fire"}

const SECTORS := [
	{"a": {"phys": 0.12}, "b": {"hp": 0.08}, "c": {"attack": 0.12}, "d": {"hp": 0.1}, "e": {"phys": 0.14},
		"n": ["Blood Harvest", {"killheal": 0.3, "phys": 0.15}], "k": ["pact", "Crimson Pact", "Skills recharge 65% faster, but each use costs 7% of max HP."],
		"g": {"attack": 0.08, "hp": 0.04}, "h": ["Reaver", {"attack": 0.2, "aspd": 0.06}]},
	{"a": {"aspd": 0.06}, "b": {"attack": 0.12}, "c": {"crit": 0.04}, "d": {"crit": 0.05}, "e": {"aspd": 0.07},
		"n": ["Duelist", {"critm": 0.5, "crit": 0.04}], "k": ["echoblade", "Echo Blade", "The strong use comes every 3rd time, but normal uses deal 20% less."],
		"g": {"aspd": 0.04, "crit": 0.02}, "h": ["Precision", {"crit": 0.08, "speed": 0.04}]},
	{"a": {"speed": 0.04}, "b": {"aspd": 0.07}, "c": {"dmg": 0.08}, "d": {"speed": 0.05}, "e": {"aspd": 0.08},
		"n": ["Flow", {"aspd": 0.12, "speed": 0.06}], "k": ["momentum", "Momentum", "Moving builds up to 60% more damage. Standing still deals 15% less."],
		"g": {"dmg": 0.05, "speed": 0.02}, "h": ["Viper Step", {"poison": 0.2, "speed": 0.08}]},
	{"a": {"range": 0.1}, "b": {"proj": 0.14}, "c": {"light": 0.14}, "d": {"proj": 0.16}, "e": {"light": 0.16},
		"n": ["Volley", {"extra": 1.0}], "k": ["overcharge", "Overcharge", "Lightning bonuses apply to all damage, and hits arc to one nearby enemy for 35%."],
		"g": {"range": 0.05, "dmg": 0.05}, "h": ["Prism", {"fire": 0.18, "cold": 0.18, "light": 0.18, "poison": 0.18}]},
	{"a": {"skill": 0.12}, "b": {"cdr": 0.07}, "c": {"fire": 0.14}, "d": {"skill": 0.14}, "e": {"fire": 0.16},
		"n": ["Arcane Mind", {"cdr": 0.12, "area": 0.1}], "k": ["spellbound", "Spellbound", "Spells deal 50% more damage, attacks deal 50% less."],
		"g": {"skill": 0.08, "cdr": 0.03}, "h": ["Frostbrand", {"cold": 0.25, "freeze": 1.0}]},
	{"a": {"hp": 0.08}, "b": {"cold": 0.14}, "c": {"armor": 0.04}, "d": {"area": 0.08}, "e": {"armor": 0.05},
		"n": ["Sanctuary", {"regen": 1.5, "hp": 0.06}], "k": ["unbroken", "Unbroken", "Deal 1% more damage for every 4 max HP, but move 15% slower."],
		"g": {"hp": 0.05, "area": 0.04}, "h": ["Colossus", {"hp": 0.15, "area": 0.1}]},
]

## Outer stones of each sector: w is a wheel beside the trunk with wn in its middle, o leads past the first keystone to on and q.
const OUTER := [
	{"w": [{"attack": 0.1}, {"hp": 0.06}, {"phys": 0.12}, {"close": 0.12}], "wn": ["Executioner", {"close": 0.25, "phys": 0.15}],
		"o": [{"hp": 0.08}, {"phys": 0.14}, {"bleed": 0.08}, {"leech": 0.1}], "on": ["Blood Drinker", {"leech": 0.3, "hp": 0.06}],
		"q": ["frenzied", "Blood Rage", "Deal 45% more damage at half HP or less, 10% less above it."],
		"v": [{"hp": 0.08}, {"cry": 0.15}], "vn": ["Gravel Throat", {"cry": 0.3, "hp": 0.06}],
		"y": ["bloodwax", "Blood Wax", "You have no spirit. All auras lock your HP instead."],
		"z": ["bargain", "Grave Bargain", "Take 25% less damage at half HP or less, 15% more above it."]},
	{"w": [{"crit": 0.03}, {"bossdmg": 0.1}, {"poison": 0.12}, {"critm": 0.15}], "wn": ["Giant Slayer", {"bossdmg": 0.25, "crit": 0.03}],
		"o": [{"crit": 0.04}, {"critm": 0.2}, {"bleed": 0.08}, {"trigger": 0.15}], "on": ["Deep Cuts", {"critm": 0.4, "burn": 0.2}],
		"q": ["assassin", "Assassin", "Critical hits deal 60% more damage, other hits deal 25% less."],
		"v": [{"aura": 0.08}, {"thrift": 0.08}], "vn": ["Quiet Vows", {"spirit": 15.0, "aura": 0.12}],
		"z": ["lonewick", "Lone Candle", "If only one aura or hex burns, it is twice as strong."]},
	{"w": [{"speed": 0.03}, {"pickup": 0.25}, {"movecd": 0.1}, {"dodge": 0.03}], "wn": ["Grave Robber", {"pickup": 0.5, "xp": 0.12, "poison": 0.1}],
		"o": [{"dodge": 0.03}, {"movecd": 0.12}, {"poison": 0.14}, {"aspd": 0.07}], "on": ["Smoke Step", {"dodge": 0.08, "movecd": 0.15}],
		"q": ["evade", "Ghost Form", "Dodge 30% of all hits, but max HP is 25% lower."],
		"v": [{"shield": 10.0}, {"dodge": 0.03}], "vn": ["Thin Air", {"shield": 20.0, "dodge": 0.05}],
		"z": ["palethirst", "Pale Thirst", "Whatever would heal you fills your soul shield instead."]},
	{"w": [{"proj": 0.12}, {"projspeed": 0.12}, {"shock": 0.05}, {"light": 0.12}], "wn": ["Arc Quiver", {"pierce": 1.0, "projspeed": 0.15}],
		"o": [{"projspeed": 0.15}, {"proj": 0.14}, {"shock": 0.06}, {"range": 0.1}], "on": ["Storm Caller", {"shock": 0.12, "light": 0.2}],
		"q": ["farshot", "Far Shot", "Hits deal up to 60% more damage to distant enemies, 20% less to near ones."],
		"v": [{"hex": 0.12}, {"spirit": 10.0}], "vn": ["Evil Tongue", {"hex": 0.25, "area": 0.06}],
		"z": ["hexer", "Hexer", "Hexes are 60% stronger, all other auras 30% weaker."]},
	{"w": [{"trigger": 0.15}, {"cdr": 0.05}, {"burn": 0.18}, {"ignite": 0.06}], "wn": ["Spark Mind", {"trigger": 0.3, "cdr": 0.06}],
		"o": [{"burn": 0.18}, {"skill": 0.12}, {"ignite": 0.08}, {"trigger": 0.15}], "on": ["Pyre", {"ignite": 0.2, "burn": 0.3}],
		"q": ["reaction", "Chain Reaction", "Triggers recharge twice as fast, but only movement skills still have a button."],
		"v": [{"shield": 12.0}, {"shield": 12.0}], "vn": ["Soul Vessel", {"shield": 35.0}],
		"z": ["hollow", "Hollow Vessel", "Your max HP is 1. Half of what it was becomes soul shield. Whatever costs or locks HP takes the shield instead, and foul water cannot hurt you."]},
	{"w": [{"area": 0.06}, {"dur": 0.1}, {"frost": 0.03}, {"cold": 0.12}], "wn": ["Long Winter", {"frost": 0.06, "dur": 0.2}],
		"o": [{"armor": 0.03}, {"hp": 0.08}, {"dur": 0.12}, {"frost": 0.03}], "on": ["Iron Vow", {"armor": 0.07, "regen": 1.5}],
		"q": ["ironwill", "Iron Will", "Take 30% less damage, but you never land critical hits."],
		"v": [{"spirit": 10.0}, {"shield": 12.0}], "vn": ["Long Procession", {"spirit": 25.0, "aura": 0.1}],
		"z": ["procession", "Procession", "Each burning aura adds 8% more damage, but you move 10% slower."]},
]

## The far end of each sector. p follows its element to a keystone, x a way to play to another one, u is the wheel of a weapon.
## t joins them, so a path runs all the way around the outside.
const FAR := [
	{"p": [{"phys": 0.14}, {"bleed": 0.1}, {"burn": 0.18}], "pn": ["Open Vein", {"bleed": 0.2, "phys": 0.15}],
		"pk": ["redtide", "Red Tide", "Bleeding is twice as strong, but your burning and poison are half as strong."],
		"x": [{"basic": 0.2}, {"close": 0.12}, {"basic": 0.2}], "xn": ["Grave Brawler", {"basic": 0.4, "aspd": 0.06}],
		"xk": ["redhands", "Red Hands", "Your basic attack deals 150% more damage, your main skill 25% less."],
		"u": [{"with_axe": 0.12}, {"with_axe": 0.12}, {"area": 0.06}], "un": ["Woodcutter of Men", {"with_axe": 0.25, "critm": 0.2}],
		"t": [{"main": 0.08}, {"hp": 0.06}, {"armor": 0.02}]},
	{"p": [{"critm": 0.2}, {"crit": 0.03}, {"critm": 0.2}], "pn": ["The Glazier", {"crit": 0.06, "critm": 0.3}],
		"pk": ["glassedge", "Glass Edge", "Critical hits deal 100% more of their normal damage, but you take 20% more."],
		"x": [{"press": 0.14}, {"cdr": 0.05}, {"press": 0.14}], "xn": ["Quick Hands", {"press": 0.25, "cdr": 0.08}],
		"xk": ["handcraft", "By Hand", "Skills with a button deal 60% more damage, your main skill 25% less."],
		"u": [{"with_sword": 0.12}, {"with_sword": 0.12}, {"aspd": 0.06}], "un": ["Fencing Master", {"with_sword": 0.25, "aspd": 0.06}],
		"t": [{"main": 0.08}, {"dmg": 0.05}, {"crit": 0.02}]},
	{"p": [{"poison": 0.14}, {"burn": 0.18}, {"poison": 0.14}], "pn": ["Black Vial", {"poison": 0.25, "burn": 0.2}],
		"pk": ["plaguebearer", "Plague Bearer", "Your poison is 80% stronger, but hits deal 25% less damage."],
		"x": [{"speed": 0.03}, {"mend": 0.15}, {"speed": 0.03}], "xn": ["The Long Road", {"speed": 0.06, "regen": 1.0}],
		"xk": ["windrunner", "Wind Runner", "Bonuses to your move speed also raise your damage, twice as much. Your max HP is 15% lower."],
		"u": [{"with_fists": 0.12}, {"with_fists": 0.12}, {"dodge": 0.03}], "un": ["Bare Knuckles", {"with_fists": 0.25, "crit": 0.05}],
		"t": [{"main": 0.08}, {"speed": 0.02}, {"mend": 0.1}]},
	{"p": [{"light": 0.14}, {"shock": 0.05}, {"light": 0.14}], "pn": ["Thunderhead", {"light": 0.25, "shock": 0.08}],
		"pk": ["stormheart", "Storm Heart", "Lightning hits deal between 30% and 230% of their damage, all other hits 15% less."],
		"x": [{"proj": 0.14}, {"projspeed": 0.12}, {"proj": 0.14}], "xn": ["Sharpshooter", {"proj": 0.25, "critm": 0.2}],
		"xk": ["onearrow", "One Arrow", "You fire a single projectile at a time. Each one given up makes it 45% stronger."],
		"u": [{"with_bow": 0.12}, {"with_bow": 0.12}, {"range": 0.06}], "un": ["Fletcher", {"with_bow": 0.25, "range": 0.1}],
		"t": [{"main": 0.08}, {"dmg": 0.05}, {"range": 0.05}]},
	{"p": [{"fire": 0.14}, {"ignite": 0.08}, {"fire": 0.14}], "pn": ["The Kiln", {"fire": 0.25, "burn": 0.2}],
		"pk": ["pyreheart", "Pyre Heart", "Enemies that die burning explode for 20% of their max HP, but hits deal 15% less damage."],
		"x": [{"trigger": 0.15}, {"rest": 0.08}, {"trigger": 0.15}], "xn": ["Restless Mind", {"trigger": 0.3, "rest": 0.1}],
		"xk": ["bloodspark", "Blood Spark", "Triggered skills deal 50% more damage, but each costs 2 HP."],
		"u": [{"with_fire": 0.12}, {"with_fire": 0.12}, {"skill": 0.1}], "un": ["Ash Scholar", {"with_fire": 0.25, "skill": 0.15}],
		"t": [{"main": 0.08}, {"shield": 10.0}, {"cdr": 0.03}]},
	{"p": [{"cold": 0.14}, {"frost": 0.03}, {"cold": 0.14}], "pn": ["Black Ice", {"cold": 0.25, "frost": 0.05}],
		"pk": ["coldblood", "Cold Blood", "Slowed and frozen enemies take 35% more damage from you, all others 10% less."],
		"x": [{"minion": 0.15}, {"minion_speed": 0.08}, {"minion_life": 0.2}], "xn": ["Diggers' Guild", {"minion": 0.25, "minion_speed": 0.12}],
		"xk": ["bonelord", "Bone Lord", "Minions deal 70% more damage, everything else 40% less."],
		"u": [{"wide": 0.12}, {"cry": 0.12}, {"wide": 0.12}], "un": ["Broad Hands", {"wide": 0.25, "area": 0.08}],
		"t": [{"main": 0.08}, {"hp": 0.06}, {"minion_speed": 0.06}]},
]

const RING := [["", {"minion": 0.15}], ["Bone Legion", {"minions": 1.0}], ["", {"minion": 0.15}],
	["Soul Bond", {"minion": 0.15, "minion_life": 0.3}], ["", {"minion": 0.15}], ["Long Night", {"cdr": 0.06, "minion": 0.12}]]

# slot: [distance from the centre, angle offset in degrees]
const SLOTS := {"s": [130, 0], "a": [215, 0], "b": [292, -15], "c": [292, 15], "n": [365, 0], "d": [440, -11], "e": [440, 11],
	"k": [515, 0], "g": [215, 30], "h": [375, 30], "m": [78, 30],
	"w1": [447, 30], "w2": [510, 23.5], "w3": [573, 30], "w4": [510, 36.5], "wn": [510, 30],
	"o1": [528, -14], "o2": [528, 14], "o3": [600, -7], "o4": [600, 7], "on": [665, 0], "q": [755, 0],
	"v1": [640, 24], "v2": [640, 36], "vn": [705, 30], "z": [790, 30], "y": [730, 40],
	"p1": [740, -9], "p2": [815, -6], "p3": [815, -12], "pn": [890, -9], "pk": [975, -9],
	"x1": [740, 9], "x2": [815, 6], "x3": [815, 12], "xn": [890, 9], "xk": [975, 9],
	"u1": [782, 21], "u2": [858, 22], "u3": [885, 30], "un": [960, 30],
	"t1": [905, 0], "t2": [925, 19.5], "t3": [925, 40.5]}
const SPREAD := 1.35

static var nodes := _build()

static func _build() -> Dictionary:
	var out := {}
	for i in 6:
		for slot in SLOTS:
			var id := "%d%s" % [i, slot]
			var at: Vector2 = Vector2.from_angle(deg_to_rad(-90 + 60 * i + SLOTS[slot][1])) * SLOTS[slot][0] * SPREAD
			var node := {"pos": at, "links": [], "mods": {}, "name": "", "kind": "small"}
			var d = SECTORS[i].get(slot, OUTER[i].get(slot, FAR[i].get(slot)))
			if slot == "y" and d == null:
				continue # only the first sector has this one
			if slot[0] in ["w", "o", "v"] and slot[1] != "n":
				d = OUTER[i][slot[0]][int(slot[1]) - 1]
			elif slot.length() == 2 and slot[1] in ["1", "2", "3"]:
				d = FAR[i][slot[0]][int(slot[1]) - 1]
			match slot:
				"s":
					node.kind = "start"
				"m":
					node.kind = "notable" if RING[i][0] != "" else "small"
					node.name = RING[i][0]
					node.mods = RING[i][1]
				"n", "h", "wn", "on", "vn", "pn", "xn", "un":
					node.kind = "notable"
					node.name = d[0]
					node.mods = d[1]
				"k", "q", "z", "y", "pk", "xk":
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
		for pair in [["s", "a"], ["a", "b"], ["a", "c"], ["b", "n"], ["c", "n"], ["n", "d"], ["n", "e"], ["d", "k"], ["e", "k"], ["a", "g"], ["c", "h"],
			["h", "w1"], ["w1", "w2"], ["w1", "w4"], ["w2", "w3"], ["w4", "w3"], ["w3", "wn"],
			["d", "o1"], ["e", "o2"], ["o1", "o3"], ["o2", "o4"], ["o3", "on"], ["o4", "on"], ["on", "q"],
			["w3", "v1"], ["w3", "v2"], ["v1", "vn"], ["v2", "vn"], ["vn", "z"],
			["on", "p1"], ["p1", "p2"], ["p1", "p3"], ["p2", "pn"], ["p3", "pn"], ["pn", "pk"],
			["on", "x1"], ["x1", "x2"], ["x1", "x3"], ["x2", "xn"], ["x3", "xn"], ["xn", "xk"],
			["vn", "u1"], ["u1", "u2"], ["u2", "u3"], ["u2", "un"], ["u3", "un"],
			["pn", "t1"], ["t1", "xn"], ["xn", "t2"], ["t2", "un"], ["un", "t3"]]:
			_link(out, "%d%s" % [i, pair[0]], "%d%s" % [i, pair[1]])
		if out.has("%dy" % i):
			_link(out, "%dv2" % i, "%dy" % i)
		_link(out, "%dg" % i, "%da" % j)
		_link(out, "%dh" % i, "%db" % j)
		_link(out, "%dt3" % i, "%dpn" % j)
	return out

static func _link(out: Dictionary, a: String, b: String) -> void:
	out[a].links.append(b)
	out[b].links.append(a)

static func describe(mods: Dictionary) -> String:
	var lines := []
	for k in mods:
		if k.begins_with("lvl_"):
			lines.append("+%d level%s for all %s" % [mods[k], "" if mods[k] < 2 else "s", "supports" if k == "lvl_sup" else "skills in the " + k.trim_prefix("lvl_")])
			continue
		match k:
			"killheal": lines.append("Heal 3 HP every 10 kills")
			"regen": lines.append("Regenerate %.1f HP per second" % mods[k])
			"extra": lines.append("+1 projectile for projectile skills")
			"minions": lines.append("%d more skeleton%s" % [mods[k], "" if mods[k] < 2 else "s"])
			"leech": lines.append("Main skill hits heal %.1f HP" % mods[k])
			"pierce": lines.append("Projectiles pass through 1 more enemy")
			"freeze": lines.append("Frost Nova freezes 1 second longer")
			"proj": lines.append("+%d%% projectile damage" % roundi(mods[k] * 100))
			"shield": lines.append("+%d soul shield" % roundi(mods[k]))
			"spirit": lines.append("+%d spirit for auras" % roundi(mods[k]))
			"thrift": lines.append("Auras lock %d%% less" % roundi(mods[k] * 100))
			"armor": lines.append("%d%% less damage taken" % roundi(mods[k] * 100))
			_: lines.append("%+d%% %s" % [roundi(mods[k] * 100), LABELS[k]])
	return "\n".join(lines)

## Icon file for a stone: keystones have their own, the rest show their first bonus.
static func icon(id: String) -> String:
	var n: Dictionary = nodes[id]
	if n.kind == "keystone":
		return "k_" + n.key
	if n.mods.is_empty():
		return ""
	var key: String = n.mods.keys()[0]
	return ICONS.get(key, "m_" + key)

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
