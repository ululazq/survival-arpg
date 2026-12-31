extends RefCounted
## The Atlas map tree: stones bought with points earned from winning maps for the first time.
## Each stone has a grid spot (col, row in 0..4), an icon from assets/icons, a name, text and mods.

const START := "root"

const STONES := {
	"root": {"name": "Atlas Gate", "at": Vector2(2, 2), "icon": "compass", "notable": true,
		"mods": {"find": 0.05}, "text": "+5% unique find chance on every map."},
	# Top-left: The Hunt (monsters & elites)
	"h1": {"name": "Crowded Roads", "at": Vector2(1, 1), "icon": "bloodburst", "notable": false,
		"mods": {"spawn": 0.15}, "text": "15% more monsters appear on maps."},
	"h2": {"name": "Marked Blood", "at": Vector2(1, 0), "icon": "rage", "notable": false,
		"mods": {"elite": 0.30}, "text": "Elites appear 30% more often."},
	"h3": {"name": "Iron Spoils", "at": Vector2(0, 1), "icon": "sack", "notable": false,
		"mods": {"elite_find": 0.25}, "text": "Elites are 25% more likely to drop an item."},
	"h4": {"name": "Blood Bounty", "at": Vector2(0, 0), "icon": "bonecrown", "notable": true,
		"mods": {"chief_find": 0.25, "chief_hp": 0.20}, "text": "Minibosses give 25% more unique chance, but have 20% more HP."},
	# Top-right: The Relic (loot & map items)
	"l1": {"name": "Curious Eye", "at": Vector2(3, 1), "icon": "eye", "notable": false,
		"mods": {"find": 0.15}, "text": "+15% unique find chance."},
	"l2": {"name": "Fine Work", "at": Vector2(3, 0), "icon": "sparks", "notable": false,
		"mods": {"shift": 0.15}, "text": "Dropped items lean rarer."},
	"l3": {"name": "Wayfarer", "at": Vector2(4, 1), "icon": "p_graveyard", "notable": false,
		"mods": {"map_extra": 0.25}, "text": "25% chance for a second map item on win."},
	"l4": {"name": "Cartographer's Seal", "at": Vector2(4, 0), "icon": "keys", "notable": true,
		"mods": {"mod_bonus": 0.25}, "text": "Map modifiers grant 25% more find bonus."},
	# Bottom-left: The Vault (shrines, dust & XP)
	"s1": {"name": "Old Lore", "at": Vector2(1, 3), "icon": "hourglass", "notable": false,
		"mods": {"xp": 0.20}, "text": "+20% XP gained from runs."},
	"s2": {"name": "Long Candles", "at": Vector2(1, 4), "icon": "lantern", "notable": false,
		"mods": {"shrine": 0.50}, "text": "Shrines last 50% longer."},
	"s3": {"name": "Practised Hand", "at": Vector2(0, 3), "icon": "star", "notable": false,
		"mods": {"skill_xp": 0.20}, "text": "+20% skill XP gained after runs."},
	"s4": {"name": "Dust Seeker", "at": Vector2(0, 4), "icon": "censer", "notable": true,
		"mods": {"dust": 0.40}, "text": "Breaking items or maps gives 40% more dust."},
	# Bottom-right: The Throne (bosses & trials)
	"b1": {"name": "Challenger", "at": Vector2(3, 3), "icon": "sword", "notable": false,
		"mods": {"bossdmg": 0.08}, "text": "+8% damage to bosses."},
	"b2": {"name": "Open Guard", "at": Vector2(3, 4), "icon": "ward", "notable": false,
		"mods": {"stun_dmg": 0.15}, "text": "Bosses take 15% more damage while stunned."},
	"b3": {"name": "King's Tribute", "at": Vector2(4, 3), "icon": "signet", "notable": false,
		"mods": {"boss_find": 0.20}, "text": "+20% unique find chance from bosses."},
	"b4": {"name": "Double Crown", "at": Vector2(4, 4), "icon": "crown", "notable": true,
		"mods": {"xp": 0.20, "boss_shift": 0.30, "boss_hurt": 0.15}, "text": "+20% XP and rarer boss drops, but bosses deal 15% more damage."},
	# Cardinal branches fill the cross between the four corners. Each pairs a small stone with a notable.
	"c1": {"name": "Keen Eye", "at": Vector2(2, 1), "icon": "blink", "notable": false,
		"mods": {"find": 0.10}, "text": "+10% unique find chance on every map."},
	"c2": {"name": "The Collector", "at": Vector2(2, 0), "icon": "chalice", "notable": true,
		"mods": {"find": 0.10, "dust": 0.20}, "text": "+10% unique find chance and 20% more dust from breaking."},
	"c3": {"name": "Restless Dead", "at": Vector2(2, 3), "icon": "breath", "notable": false,
		"mods": {"spawn": 0.10}, "text": "10% more monsters appear on maps."},
	"c4": {"name": "The Horde", "at": Vector2(2, 4), "icon": "banner", "notable": true,
		"mods": {"spawn": 0.15, "elite": 0.15}, "text": "15% more monsters appear and elites appear 15% more often."},
	"c5": {"name": "Quick Study", "at": Vector2(1, 2), "icon": "cantor", "notable": false,
		"mods": {"skill_xp": 0.12}, "text": "+12% skill XP gained after runs."},
	"c6": {"name": "The Scholar", "at": Vector2(0, 2), "icon": "brand", "notable": true,
		"mods": {"xp": 0.15, "skill_xp": 0.15}, "text": "+15% XP and 15% more skill XP."},
	"c7": {"name": "Sure Strike", "at": Vector2(3, 2), "icon": "axe", "notable": false,
		"mods": {"bossdmg": 0.05}, "text": "+5% damage to bosses."},
	"c8": {"name": "The King's Bane", "at": Vector2(4, 2), "icon": "bough", "notable": true,
		"mods": {"bossdmg": 0.08, "stun_dmg": 0.15}, "text": "+8% damage to bosses, and bosses take 15% more damage while stunned."},
}

const EDGES := [
	["root", "h1"], ["h1", "h2"], ["h1", "h3"], ["h2", "h4"], ["h3", "h4"],
	["root", "l1"], ["l1", "l2"], ["l1", "l3"], ["l2", "l4"], ["l3", "l4"],
	["root", "s1"], ["s1", "s2"], ["s1", "s3"], ["s2", "s4"], ["s3", "s4"],
	["root", "b1"], ["b1", "b2"], ["b1", "b3"], ["b2", "b4"], ["b3", "b4"],
	["root", "c1"], ["c1", "c2"],
	["root", "c3"], ["c3", "c4"],
	["root", "c5"], ["c5", "c6"],
	["root", "c7"], ["c7", "c8"],
]

static func neighbors(id: String) -> Array:
	var out := []
	for e in EDGES:
		if e[0] == id:
			out.append(e[1])
		elif e[1] == id:
			out.append(e[0])
	return out

## Whether a set of stones forms one connected piece starting at Atlas Gate.
static func valid(picked: Array) -> bool:
	if picked.is_empty():
		return true
	if not START in picked:
		return false
	for id in picked:
		if not STONES.has(id) or picked.count(id) > 1:
			return false
	var seen := [START]
	var stack := [START]
	while not stack.is_empty():
		var cur: String = stack.pop_back()
		for nxt in neighbors(cur):
			if nxt in picked and not nxt in seen:
				seen.append(nxt)
				stack.append(nxt)
	return seen.size() == picked.size()

static func totals(picked: Array) -> Dictionary:
	var out := {}
	for id in picked:
		if not STONES.has(id):
			continue
		var mods: Dictionary = STONES[id].mods
		for k in mods:
			out[k] = out.get(k, 0.0) + mods[k]
	return out
