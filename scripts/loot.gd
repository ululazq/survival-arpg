extends RefCounted
## Items with random modifiers. An item is a Dictionary: base, kind (0 common to 4 mythic), level, lines, and power for mythic ones.
## A line is [modifier, tier, value]. The modifiers are the bonuses of the passive tree plus a few of their own, see LABELS in tree.gd.

const Passives = preload("res://scripts/tree.gd")

## "force" makes the lines of legendary and mythic items stronger, so a good one can beat a unique item in plain numbers.
const KINDS := [
	{"name": "Common", "force": 1.0, "lines": 1, "weight": 60.0, "dust": 1, "again": 2},
	{"name": "Rare", "force": 1.0, "lines": 2, "weight": 27.0, "dust": 3, "again": 5},
	{"name": "Super Rare", "force": 1.0, "lines": 3, "weight": 9.5, "dust": 8, "again": 10},
	{"name": "Legendary", "force": 1.25, "lines": 4, "weight": 3.0, "dust": 20, "again": 20},
	{"name": "Mythic", "force": 1.5, "lines": 4, "weight": 0.5, "dust": 60, "again": 40},
]
const UNIQUE_AGAIN := 15 # dust for another random line on a unique item
const BAG := 120
## Map level that opens each tier of values.
const TIERS := [1, 4, 8, 12, 16]

## What an item is made of. "mods" are always on it. A weapon also decides the basic attack.
const BASES := {
	"blade": {"name": "Grave Blade", "slot": "weapon", "type": "sword", "mods": {"aspd": 0.03}},
	"headsman": {"name": "Headsman's Axe", "slot": "weapon", "type": "axe", "mods": {"phys": 0.05}},
	"wraps": {"name": "Knuckle Wraps", "slot": "weapon", "type": "fists", "mods": {"crit": 0.02}},
	"crossbow": {"name": "Hunting Crossbow", "slot": "weapon", "type": "bow", "mods": {"range": 0.05}},
	"ashstaff": {"name": "Ash Staff", "slot": "weapon", "type": "fire", "mods": {"skill": 0.05}},
	"ironhood": {"name": "Iron Hood", "slot": "helmet", "mods": {"hp": 0.04}},
	"bonemask": {"name": "Bone Mask", "slot": "helmet", "mods": {"crit": 0.02}},
	"cowl": {"name": "Vigil Cowl", "slot": "helmet", "mods": {"spirit": 5.0}},
	"mail": {"name": "Rusted Mail", "slot": "armor", "mods": {"armor": 0.03}},
	"shroud": {"name": "Linen Shroud", "slot": "armor", "mods": {"shield": 12.0}},
	"coat": {"name": "Leather Coat", "slot": "armor", "mods": {"dodge": 0.02}},
	"gauntlets": {"name": "Gauntlets", "slot": "gloves", "mods": {"phys": 0.04}},
	"bandages": {"name": "Bandages", "slot": "gloves", "mods": {"aspd": 0.03}},
	"silk": {"name": "Silk Gloves", "slot": "gloves", "mods": {"cdr": 0.03}},
	"chainbelt": {"name": "Chain Belt", "slot": "belt", "mods": {"hp": 0.04}},
	"rope": {"name": "Rope Belt", "slot": "belt", "mods": {"area": 0.03}},
	"vials": {"name": "Vial Belt", "slot": "belt", "mods": {"dur": 0.06}},
	"greaves": {"name": "Greaves", "slot": "shoes", "mods": {"armor": 0.02}},
	"boots": {"name": "Road Boots", "slot": "shoes", "mods": {"speed": 0.03}},
	"slippers": {"name": "Silent Slippers", "slot": "shoes", "mods": {"movecd": 0.06}},
	"chain": {"name": "Silver Chain", "slot": "necklace", "mods": {"dmg": 0.03}},
	"teeth": {"name": "Tooth Necklace", "slot": "necklace", "mods": {"critm": 0.08}},
	"candle": {"name": "Candle Locket", "slot": "necklace", "mods": {"aura": 0.04}},
	"bone": {"name": "Bone Earring", "slot": "earring", "mods": {"trigger": 0.05}},
	"stud": {"name": "Iron Stud", "slot": "earring", "mods": {"xp": 0.05}},
	"drop": {"name": "Glass Drop", "slot": "earring", "mods": {"skill": 0.04}},
	"band": {"name": "Iron Band", "slot": "ring", "mods": {"attack": 0.04}},
	"copper": {"name": "Copper Ring", "slot": "ring", "mods": {"burn": 0.05}},
	"gravering": {"name": "Grave Ring", "slot": "ring", "mods": {"minion": 0.05}},
}

const JEWELS := ["necklace", "earring", "ring"]
const HARM := ["weapon", "gloves", "necklace", "earring", "ring"]
const WEAR := ["helmet", "armor", "belt", "shoes"]
const SOCKETED := ["weapon", "armor", "helmet", "gloves", "shoes"]
## "v" is the best value of each tier, 0 where a tier does not have it. "at" is where it can sit, empty for everywhere.
## "before" goes in front of the item's name, "after" behind it. "pow" and "lvl" get a piece of equipment with sockets when they are rolled.
const MODS := {
	"dmg": {"before": "Grim", "v": [0.03, 0.04, 0.05, 0.065, 0.08], "at": []},
	"hp": {"before": "Stout", "v": [0.03, 0.045, 0.06, 0.075, 0.09], "at": WEAR + JEWELS},
	"phys": {"before": "Iron", "v": [0.05, 0.075, 0.1, 0.125, 0.15], "at": HARM},
	"fire": {"before": "Smouldering", "v": [0.05, 0.075, 0.1, 0.125, 0.15], "at": HARM},
	"cold": {"before": "Frozen", "v": [0.05, 0.075, 0.1, 0.125, 0.15], "at": HARM},
	"light": {"before": "Crackling", "v": [0.05, 0.075, 0.1, 0.125, 0.15], "at": HARM},
	"poison": {"before": "Rotten", "v": [0.05, 0.075, 0.1, 0.125, 0.15], "at": HARM},
	"attack": {"before": "Honed", "v": [0.04, 0.06, 0.08, 0.1, 0.12], "at": HARM},
	"skill": {"before": "Whispering", "v": [0.04, 0.06, 0.08, 0.1, 0.12], "at": HARM + ["helmet"]},
	"proj": {"before": "Fletched", "v": [0.05, 0.075, 0.1, 0.125, 0.15], "at": ["weapon", "gloves", "belt"]},
	"minion": {"before": "Bonebound", "v": [0.05, 0.075, 0.1, 0.125, 0.15], "at": HARM + ["helmet"]},
	"shield": {"before": "Pale", "v": [6.0, 10.0, 14.0, 18.0, 24.0], "at": WEAR + JEWELS},
	"pow": {"before": "Practised", "v": [0.05, 0.08, 0.11, 0.14, 0.18], "at": []},
	"aspd": {"after": "of Haste", "v": [0.02, 0.03, 0.04, 0.055, 0.07], "at": ["weapon", "gloves", "ring"]},
	"crit": {"after": "of Omens", "v": [0.01, 0.015, 0.02, 0.03, 0.04], "at": HARM + ["helmet"]},
	"critm": {"after": "of Cruelty", "v": [0.06, 0.09, 0.12, 0.16, 0.2], "at": HARM},
	"cdr": {"after": "of the Hour", "v": [0.02, 0.03, 0.04, 0.05, 0.065], "at": ["helmet", "gloves", "belt"] + JEWELS},
	"area": {"after": "of the Field", "v": [0.02, 0.03, 0.04, 0.05, 0.065], "at": ["weapon", "helmet", "belt", "necklace"]},
	"armor": {"after": "of the Wall", "v": [0.01, 0.015, 0.02, 0.025, 0.03], "at": WEAR},
	"speed": {"after": "of the Road", "v": [0.02, 0.03, 0.04, 0.05, 0.06], "at": ["shoes"]},
	"movecd": {"after": "of Escape", "v": [0.05, 0.07, 0.09, 0.12, 0.15], "at": ["shoes", "belt"]},
	"dodge": {"after": "of Mist", "v": [0.01, 0.015, 0.02, 0.025, 0.03], "at": ["shoes", "armor", "earring"]},
	"regen": {"after": "of Mending", "v": [0.3, 0.5, 0.7, 0.9, 1.2], "at": ["armor", "belt", "ring"]},
	"burn": {"after": "of Decay", "v": [0.05, 0.075, 0.1, 0.13, 0.17], "at": HARM},
	"bossdmg": {"after": "of Kings", "v": [0.04, 0.06, 0.08, 0.1, 0.12], "at": ["weapon", "helmet", "necklace", "ring"]},
	"spirit": {"after": "of Vigils", "v": [3.0, 5.0, 7.0, 9.0, 12.0], "at": ["helmet", "armor", "necklace"]},
	"aura": {"after": "of Candles", "v": [0.03, 0.045, 0.06, 0.08, 0.1], "at": ["helmet", "necklace", "ring"]},
	"thrift": {"after": "of Thrift", "v": [0.02, 0.03, 0.04, 0.05, 0.06], "at": ["helmet", "necklace"]},
	"hex": {"after": "of Spite", "v": [0.04, 0.06, 0.08, 0.1, 0.13], "at": ["helmet", "earring", "ring"]},
	"cry": {"after": "of Thunder", "v": [0.04, 0.06, 0.08, 0.1, 0.13], "at": ["helmet", "necklace", "belt"]},
	"trigger": {"after": "of Chains", "v": [0.04, 0.06, 0.08, 0.1, 0.13], "at": ["armor", "gloves", "earring", "ring"]},
	"rest": {"after": "of Echoes", "v": [0.03, 0.045, 0.06, 0.08, 0.1], "at": ["armor", "gloves", "earring", "necklace"]},
	"dur": {"after": "of Patience", "v": [0.04, 0.06, 0.08, 0.1, 0.13], "at": ["belt", "helmet"]},
	"find": {"after": "of Greed", "v": [0.06, 0.09, 0.12, 0.16, 0.2], "at": ["shoes", "belt", "ring"]},
	"lvl": {"after": "of Mastery", "v": [0.0, 0.0, 1.0, 1.0, 2.0], "at": []},
}

## The special line of a mythic item. The rules are in sim.gd and elements.gd.
const POWERS := {
	"y_share": "Half of each elemental bonus also counts for all other elements.",
	"y_blood": "Skills with a button deal 40% more damage, but cost 3% of your HP.",
	"y_spark": "Critical hits send a spark to another enemy, up to 5 per second.",
	"y_reap": "Enemies left below 15% HP die, minibosses below 5%, bosses below 4%.",
	"y_stride": "Your movement skill also casts one of your skills with a button, each in turn.",
	"y_rot": "Burning, bleeding and poison are 60% stronger, hits deal 10% less.",
	"y_rise": "Slain elites and minibosses fight for you as golems for 15 seconds.",
	"y_tide": "Each kill widens your areas by 1%, up to 40%. Lost after 3 seconds without a kill.",
	"y_bare": "10% more damage for each place on your body that wears nothing.",
}

## Highest tier a map level can give, from 0.
static func best_tier(level: int) -> int:
	var out := 0
	for i in TIERS.size():
		if level >= TIERS[i]:
			out = i
	return out

static func pick_kind(rng: RandomNumberGenerator, level: int, shift: float) -> int:
	var luck := 1.0 + 0.06 * (level - 1) + shift
	var weights := []
	var sum := 0.0
	for i in KINDS.size():
		weights.append(KINDS[i].weight * pow(luck, 0.8 * i))
		sum += weights[i]
	var roll := rng.randf() * sum
	for i in KINDS.size():
		roll -= weights[i]
		if roll < 0.0:
			return i
	return 0

## A random line for a piece of equipment that has none of the modifiers in "taken".
static func line(rng: RandomNumberGenerator, slot: String, level: int, taken: Array) -> Array:
	var top := best_tier(level)
	var pool := []
	for id in MODS:
		if (MODS[id].at.is_empty() or slot in MODS[id].at) and MODS[id].v[top] > 0.0 and not taken.any(func(k): return family(k) == id):
			pool.append(id)
	var id: String = pool[rng.randi() % pool.size()]
	var t := rng.randi_range(0, top)
	while MODS[id].v[t] <= 0.0:
		t += 1
	var best: float = MODS[id].v[t]
	var value := best * rng.randf_range(0.8, 1.0)
	if id == "lvl":
		value = best
	elif id in ["shield", "spirit"]:
		value = maxf(1.0, roundf(value))
	else:
		value = maxf(0.01, snappedf(value, 0.1 if id == "regen" else 0.01))
	if id in ["pow", "lvl"]:
		# A piece with sockets always speaks of its own.
		id += "_" + (slot if slot in SOCKETED else SOCKETED[rng.randi() % SOCKETED.size()])
	return [id, t, value]

## The entry of MODS a modifier came from.
static func family(mod: String) -> String:
	return mod.get_slice("_", 0)

static func roll(rng: RandomNumberGenerator, level: int, shift := 0.0, kind := -1, slot := "") -> Dictionary:
	if kind < 0:
		kind = pick_kind(rng, level, shift)
	var places := {}
	for id in BASES:
		places[BASES[id].slot] = places.get(BASES[id].slot, []) + [id]
	if slot == "":
		slot = places.keys()[rng.randi() % places.size()]
	var out := {"base": places[slot][rng.randi() % places[slot].size()], "kind": kind, "level": level, "lines": []}
	for i in KINDS[kind].lines:
		out.lines.append(line(rng, slot, level, out.lines.map(func(l): return l[0])))
	if kind == 4:
		out.power = POWERS.keys()[rng.randi() % POWERS.size()]
	return out

## Rolls one line again. at = the number of lines means the mythic power.
static func again(rng: RandomNumberGenerator, item: Dictionary, slot: String, level: int, at: int) -> void:
	if at >= item.lines.size():
		var others := POWERS.keys().filter(func(id): return id != item.power)
		item.power = others[rng.randi() % others.size()]
		return
	item.lines[at] = line(rng, slot, level, item.lines.map(func(l): return l[0]))

static func slot_of(item: Dictionary) -> String:
	return BASES[item.base].slot

static func name_of(item: Dictionary) -> String:
	var before := ""
	var after := ""
	for l in item.lines:
		var row: Dictionary = MODS[family(l[0])]
		if before == "" and row.has("before"):
			before = row.before + " "
		if after == "" and row.has("after"):
			after = " " + row.after
	return before + BASES[item.base].name + after

## All plain bonuses of an item. The random lines of a unique item come without a base.
static func mods(item: Dictionary) -> Dictionary:
	var out: Dictionary = BASES[item.base].mods.duplicate() if item.has("base") else {}
	for l in item.lines:
		out[l[0]] = out.get(l[0], 0.0) + worth(l, item.kind if item.has("base") else 0)
	return out

## What a line gives on an item of this rarity. Whole levels stay whole.
static func worth(l: Array, kind := 0) -> float:
	return l[2] * (1.0 if family(l[0]) == "lvl" else KINDS[kind].force)

static func line_text(l: Array, kind := 0) -> String:
	return Passives.describe({l[0]: worth(l, kind)})

## Whether a saved item can still be read, so later versions may change the lists above.
static func sound(item) -> bool:
	return item is Dictionary and BASES.has(item.get("base", "")) and item.get("kind", -1) in range(KINDS.size()) and item.has("level") \
		and item.get("lines") is Array and _known(item.lines) and (item.kind < 4 or POWERS.has(item.get("power", "")))

static func _known(lines: Array) -> bool:
	return lines.all(func(l): return l is Array and l.size() == 3 and MODS.has(family(str(l[0]))))
