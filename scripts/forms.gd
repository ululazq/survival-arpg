extends RefCounted
## Changes of the main skills. At level 10 and again at level 20 a skill takes one of two forms, and the choice can be
## swapped at any time. A form is a name and numbers, sim.gd reads the numbers and text() turns them into sentences.

const AT := [10, 20]

## What "n" counts for each skill.
const THINGS := {"barrage": "arrow", "fireball": "ball of fire", "storm": "bolt", "meteor": "meteor", "star": "star", "nova": "burst", "quake": "shock",
	"chain": "jump", "snare": "snare", "blades": "sword", "flicker": "enemy struck at once", "throw": "axe", "orb": "orb", "lance": "beam", "rain": "sword",
	"spikes": "spike", "mines": "mine", "ball": "ball", "souls": "soul", "hammer": "hammer", "cloud": "cloud", "spear": "spear", "blizzard": "storm",
	"spark": "spark", "tempest": "strike", "caustic": "flask", "pods": "pod", "skeletons": "skeleton", "totem": "totem", "molten": "ember",
	"corpse": "grave", "stormbrand": "brand"}
const MANY := {"enemy struck at once": "enemies struck at once", "ball of fire": "balls of fire"}
const ELEMENTS := {"phys": "physical", "fire": "fire", "cold": "cold", "light": "lightning", "poison": "poison"}

const ALL := {
	"cleave": [[["Wide Arc", {"area": 0.25}], ["Heavy Fall", {"dmg": 0.35, "speed": -0.1}]],
		[["Red Harvest", {"bleed": 0.6, "exec": 0.12}], ["Cleaving Wind", {"wave": 0.6}]]],
	"palm": [[["Open Hand", {"all": 1.0}], ["Closed Fist", {"crit": 0.12, "critm": 0.3}]],
		[["Thunderclap", {"shock": 0.25, "arc": 0.2}], ["Hundred Palms", {"speed": 0.3}]]],
	"barrage": [[["Broad Fan", {"n": 2.0, "dmg": -0.15}], ["Long Draw", {"dmg": 0.15, "far": 0.25}]],
		[["Barbed Heads", {"pierce": 2.0, "bleed": 0.3}], ["Splinters", {"fork": 1.0, "crit": 0.06}]]],
	"fireball": [[["Great Ball", {"big": 0.35, "area": 0.12}], ["Twin Flames", {"n": 1.0, "dmg": -0.3}]],
		[["Wildfire", {"burn": 0.6, "burst": 0.15}], ["Falling Ash", {"embers": 2.0}]]],
	"meteor": [[["Meteor Shower", {"n": 1.0, "dmg": -0.3}], ["Heavy Stone", {"dmg": 0.35, "speed": -0.1}]],
		[["Scorched Earth", {"burn": 0.7, "area": 0.15}], ["Frozen Comet", {"turn": "cold", "freeze": 0.2, "dmg": 0.1}]]],
	"star": [[["Twin Star", {"n": 1.0, "dmg": -0.3}], ["Bright Star", {"area": 0.25, "crit": 0.06}]],
		[["Supernova", {"nth": 1.4}], ["Black Star", {"pull": 1.0, "dmg": 0.25}]]],
	"nova": [[["Second Frost", {"n": 1.0, "dmg": -0.3}], ["Wide Winter", {"area": 0.25}]],
		[["Shattering Cold", {"crit": 0.15, "critm": 0.4}], ["Grave Chill", {"freeze": 0.2, "dmg": 0.15}]]],
	"quake": [[["Aftershock", {"n": 1.0, "dmg": -0.3}], ["Epicentre", {"near": 0.3}]],
		[["Sinkhole", {"pull": 1.0, "dmg": 0.25}], ["Burning Fissure", {"turn": "fire", "burn": 0.5}]]],
	"chain": [[["Long Chain", {"n": 3.0}], ["Short Circuit", {"near": 0.35}]],
		[["Overload", {"burst": 0.25, "shock": 0.2}], ["Frozen Lightning", {"turn": "cold", "freeze": 0.15, "dmg": 0.15}]]],
	"storm": [[["Dense Storm", {"n": 2.0}], ["Heavy Bolts", {"dmg": 0.3}]],
		[["Bouncing Bolts", {"jumps": 1.0, "dmg": 0.05}], ["Coffin Nails", {"pierce": 2.0, "bleed": 0.25}]]],
	"cyclone": [[["Drawing Wind", {"pull": 1.0, "dmg": 0.15}], ["Long Blades", {"area": 0.25}]],
		[["Blood Wind", {"bleed": 0.4, "drink": 0.3}], ["Razor Storm", {"speed": 0.3}]]],
	"blades": [[["More Swords", {"n": 2.0}], ["Great Swords", {"area": 0.2, "dmg": 0.12}]],
		[["Swords of Frost", {"turn": "cold", "freeze": 0.1, "dmg": 0.15}], ["Dance of Knives", {"crit": 0.12, "speed": 0.15}]]],
	"snare": [[["Two Snares", {"n": 1.0, "dmg": -0.25}], ["Tight Knot", {"dmg": 0.3}]],
		[["Barbed Rope", {"bleed": 0.5, "slow": 1.0, "dmg": 0.1}], ["Long Hold", {"long": 0.5}]]],
	"flicker": [[["Twin Step", {"n": 1.0, "dmg": -0.25}], ["Sure Step", {"dmg": 0.15, "boss": 0.2}]],
		[["Executioner's Step", {"exec": 0.18, "opener": 0.35}], ["Thunder Step", {"turn": "light", "shock": 0.25, "arc": 0.2}]]],
	"throw": [[["Two Axes", {"n": 1.0, "dmg": -0.3}], ["Great Axe", {"big": 0.4, "dmg": 0.2}]],
		[["Red Edge", {"bleed": 0.6, "critm": 0.4}], ["Seeking Axe", {"seek": 1.0, "dmg": 0.15}]]],
	"orb": [[["Twin Orbs", {"n": 1.0, "dmg": -0.35}], ["Heavy Orb", {"big": 0.3, "dmg": 0.25}]],
		[["Deep Freeze", {"freeze": 0.2, "dmg": 0.1}], ["Storm Orb", {"turn": "light", "shock": 0.25, "dmg": 0.1}]]],
	"lance": [[["Split Beam", {"n": 1.0, "dmg": -0.2}], ["Wide Beam", {"area": 0.35}]],
		[["Blinding Light", {"crit": 0.18, "critm": 0.3}], ["Long Burn", {"burn": 1.0}]]],
	"rain": [[["Downpour", {"n": 1.0}], ["Giant Swords", {"area": 0.2, "dmg": 0.15}]],
		[["Nailed Down", {"freeze": 0.15, "slow": 1.0, "dmg": 0.1}], ["Steel Hail", {"speed": 0.28}]]],
	"spikes": [[["Long Row", {"n": 3.0}], ["Thick Bone", {"area": 0.25, "dmg": 0.12}]],
		[["Marrow", {"bleed": 0.5, "wither": 1.0}], ["Frozen Spikes", {"turn": "cold", "freeze": 0.2, "dmg": 0.1}]]],
	"flame": [[["Long Breath", {"area": 0.3}], ["White Heat", {"dmg": 0.25}]],
		[["Burning Lungs", {"burn": 1.0}], ["Breath of Frost", {"turn": "cold", "freeze": 0.08, "dmg": 0.2}]]],
	"mines": [[["Cluster", {"n": 1.0, "dmg": -0.35}], ["Deep Charge", {"area": 0.2, "dmg": 0.2}]],
		[["Shrapnel", {"bleed": 0.6, "crit": 0.12}], ["Chain Blast", {"burst": 0.35}]]],
	"ball": [[["Twin Balls", {"n": 1.0, "dmg": -0.35}], ["Heavy Ball", {"big": 0.3, "dmg": 0.25}]],
		[["Grounding", {"shock": 0.35, "dmg": 0.1}], ["Ember Ball", {"turn": "fire", "burn": 0.6}]]],
	"souls": [[["Choir of Souls", {"n": 1.0}], ["Old Souls", {"dmg": 0.3}]],
		[["Restless Souls", {"jumps": 1.0, "dmg": 0.1}], ["Hungry Souls", {"drink": 0.4, "exec": 0.15}]]],
	"hammer": [[["Two Hammers", {"n": 1.0, "dmg": -0.3}], ["Great Hammer", {"big": 0.4, "dmg": 0.2}]],
		[["Stunning Blow", {"freeze": 0.18, "dmg": 0.1}], ["Thunder Hammer", {"turn": "light", "shock": 0.2, "arc": 0.2}]]],
	"cloud": [[["Two Clouds", {"n": 1.0, "dmg": -0.3}], ["Thick Air", {"dmg": 0.3}]],
		[["Long Plague", {"long": 0.6}], ["Choking Air", {"wither": 1.0, "slow": 1.0}]]],
	"spear": [[["Twin Spears", {"n": 1.0, "dmg": -0.3}], ["Long Throw", {"dmg": 0.15, "far": 0.3}]],
		[["Needle of Ice", {"crit": 0.18, "critm": 0.4}], ["Homecoming", {"back": 1.0}]]],
	"blizzard": [[["Two Storms", {"n": 1.0, "dmg": -0.3}], ["Biting Cold", {"dmg": 0.3}]],
		[["White Night", {"area": 0.3, "slow": 1.0}], ["Ice Storm", {"freeze": 0.08, "long": 0.35}]]],
	"spark": [[["More Sparks", {"n": 1.0}], ["Bright Sparks", {"dmg": 0.3}]],
		[["Live Wire", {"arc": 0.25}], ["Cold Sparks", {"turn": "cold", "freeze": 0.1, "dmg": 0.2}]]],
	"tempest": [[["More Thunder", {"n": 1.0}], ["Thunderhead", {"dmg": 0.2, "area": 0.12}]],
		[["Conductor", {"arc": 0.25, "shock": 0.2}], ["Black Storm", {"crit": 0.15, "critm": 0.4}]]],
	"viper": [[["Coiled Strike", {"all": 1.0}], ["Long Fangs", {"toxin": 0.35}]],
		[["Nest of Snakes", {"leave": 1.0}], ["Hollow Fang", {"crit": 0.15, "boss": 0.25}]]],
	"caustic": [[["Two Flasks", {"n": 1.0, "dmg": -0.3}], ["Big Flask", {"big": 0.35, "area": 0.12}]],
		[["Strong Brew", {"toxin": 0.45}], ["Volatile Brew", {"turn": "fire", "burst": 0.25}]]],
	"pods": [[["Full Brood", {"n": 1.0}], ["Swollen Pods", {"area": 0.25, "dmg": 0.1}]],
		[["Black Rot", {"toxin": 0.45}], ["Frost Pods", {"turn": "cold", "freeze": 0.2, "dmg": 0.15}]]],
	"rend": [[["Wild Cuts", {"all": 1.0}], ["Deep Cuts", {"rot": 0.5, "dmg": 0.1}]],
		[["Red Mist", {"burst": 0.25, "drink": 0.3}], ["Rending Wind", {"wave": 0.6}]]],
	"skeletons": [[["Wider Graves", {"n": 2.0}], ["Old Soldiers", {"dmg": 0.35}]],
		[["Restless Dead", {"pace": 0.35}], ["Cursed Bones", {"toxin": 0.45, "slow": 1.0}]]],
	"totem": [[["Two Totems", {"n": 1.0, "dmg": -0.35}], ["Great Totem", {"dmg": 0.2, "big": 0.3}]],
		[["Fire Keeper", {"pace": 0.35}], ["Bonfire", {"burn": 0.8, "burst": 0.15}]]],
	"molten": [[["More Embers", {"n": 1.0}], ["Hot Iron", {"dmg": 0.25}]],
		[["Open Forge", {"all": 1.0, "area": 0.12}], ["White Fire", {"burn": 0.8, "crit": 0.08}]]],
	"corpse": [[["More Graves", {"n": 2.0}], ["Deep Graves", {"area": 0.2, "dmg": 0.15}]],
		[["Plague Pit", {"toxin": 0.45}], ["Grave to Grave", {"burst": 0.35}]]],
	"stormbrand": [[["More Brands", {"n": 1.0, "dmg": -0.3}], ["Deep Brand", {"dmg": 0.3}]],
		[["Long Brand", {"long": 0.5, "shock": 0.2}], ["Witch's Brand", {"wither": 1.0, "boss": 0.25}]]],
}

## The numbers of the forms a skill has at a level. picks holds 0 or 1 for each of the two steps.
static func numbers(id: String, level: int, picks: Array) -> Dictionary:
	var out := {}
	if ALL.has(id):
		for i in AT.size():
			if level >= AT[i]:
				var form: Dictionary = ALL[id][i][picks[i]][1]
				for k in form:
					out[k] = form[k] if k == "turn" else out.get(k, 0.0) + form[k]
	return out

## A saved choice, or the first form of each step.
static func picks(saved) -> Array:
	if saved is Array and saved.size() == AT.size() and saved.all(func(p): return p is int and p in [0, 1]):
		return saved.duplicate()
	return [0, 0]

static func text(id: String, form: Dictionary) -> String:
	var out := []
	for k in form:
		var x = form[k]
		var p: int = roundi(absf(x) * 100) if x is float else 0
		match k:
			"dmg": out.append("%d%% %s damage" % [p, "more" if x > 0.0 else "less"])
			"speed": out.append("works %d%% %s" % [p, "faster" if x > 0.0 else "slower"])
			"area": out.append("%d%% larger area" % p)
			"n":
				var what: String = THINGS[id]
				out.append("%d more %s" % [x, what if x < 2.0 else MANY.get(what, what + "s")])
			"pierce": out.append("passes through %d more enemies" % x)
			"crit": out.append("+%d%% critical chance" % p)
			"critm": out.append("+%d%% critical damage" % p)
			"burn": out.append("hits burn for %d%% of their damage over 3 seconds" % p)
			"toxin": out.append("hits add %d%% of their damage as poison" % p)
			"freeze": out.append("hits have a %d%% chance to freeze for 1 second" % p)
			"shock": out.append("hits have a %d%% chance to shock" % p)
			"bleed": out.append("hits have a %d%% chance to cause bleeding" % p)
			"rot": out.append("its burning, bleeding and poison are %d%% stronger" % p)
			"slow": out.append("enemies hit move 45% slower for 2 seconds")
			"wither": out.append("each hit makes the enemy take 2% more damage from everything, up to 24%")
			"pull": out.append("pulls enemies in instead of throwing them back")
			"far": out.append("up to %d%% more damage the farther the enemy is" % p)
			"near": out.append("%d%% more damage to enemies near you" % p)
			"boss": out.append("%d%% more damage to bosses and minibosses" % p)
			"opener": out.append("%d%% more damage to enemies that are still unhurt" % p)
			"exec": out.append("kills enemies left below %d%% HP, but no minibosses or bosses" % p)
			"arc": out.append("hits have a %d%% chance to arc to another enemy for 60%%" % p)
			"burst": out.append("enemies slain by it have a %d%% chance to explode" % p)
			"turn": out.append("deals %s damage and keeps the bonuses of its old element, unless a rite changes it" % ELEMENTS[x])
			"nth": out.append("every 4th use deals %d%% more damage" % p)
			"wave": out.append("each swing also throws a piercing blade at %d%% power" % p)
			"embers": out.append("%d burning embers burst around the enemy at 40%% power" % x)
			"leave": out.append("every 4th use leaves a plague cloud behind")
			"drink": out.append("each hit heals %.1f HP, up to 6 per second" % x)
			"big": out.append("projectiles are %d%% larger" % p)
			"fork": out.append("projectiles split in two at their first hit")
			"jumps": out.append("projectiles jump to 1 more enemy")
			"back": out.append("projectiles turn round at the end and fly back")
			"seek": out.append("projectiles turn toward enemies")
			"long": out.append("stays %d%% longer" % p)
			"pace": out.append("minions attack %d%% faster" % p)
			"all": out.append("hits all around you")
			_: push_error("SCRIPT ERROR: form without a text: " + k)
	var line := ", ".join(out)
	return line[0].to_upper() + line.substr(1) + "."
