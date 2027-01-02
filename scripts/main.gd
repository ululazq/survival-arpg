extends Node2D

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Sim = preload("res://scripts/sim.gd")
const View = preload("res://scripts/view.gd")
const Hud = preload("res://scripts/hud.gd")
const Loot = preload("res://scripts/loot.gd")
const Audio = preload("res://scripts/audio.gd")
const Code = preload("res://scripts/code.gd")
const Atlas = preload("res://scripts/atlas.gd")
const SAVE := "user://save.cfg"
const Forms = preload("res://scripts/forms.gd")
const MAX_POINTS := 60
const PRESETS := 12
const NAME_LETTERS := 22

var sim
var view
var hud
var audio
var beaten := {} # map id -> highest level won there
var map_id := "graveyard"
var opened := "" # what the last win opened, as a sentence
var hero := "monk"
var builds := {} # hero id -> {weapon, main, supports, move, second, passives, tree}
var presets: Array = [] # saved builds: {name, hero, build, gear}
var xp := 0      # shared by all heroes, gives points for the tree
var gained := 0
var owned: Array = []
var gear := {}  # place -> what is worn there: the id of a unique item, or "#" and a number for one from the bag
var bag := {}   # id -> item with random modifiers, see loot.gd
var maps_bag := {} # id -> map item {map, level, kind, mods}
var active_map := "" # id in maps_bag loaded for the next run, "" for plain
var next_map := 1
var atlas_tree: Array = [] # bought stones of the Atlas map tree, see atlas.gd
var found_map := "" # id of a map item found in the last run
var extras := {} # unique id -> {level, lines}: its random modifiers
var dust := 0   # from broken items, pays for new modifiers
var embers := 0 # from winning maps, pays for refining modifier numbers
var auto_break := [false, false, false, false, false] # rarities that break as soon as a run ends
var next_item := 1
var skill_xp := {} # skill or support -> XP, shared by all heroes
var raised: Array = [] # what gained a level in the last run
var found: Array = []  # ids of the items from the last run
var found_dust := 0    # and the dust of those that broke at once
var dice := RandomNumberGenerator.new()
var ranks := {} # unique id -> rank, 1 when missing
var dropped: Array = [] # won in the last run: [unique id, rank]
var calm := false # "Less motion" setting
var looks := 2 # "Graphics" setting: 0 low, 1 medium, 2 high
var dressed := true # equipment shows on the hero
var hold_main := false # the main skill works only while its button is held
var leaving := false
var saving := true # tests of the menus turn this off
var autoplay := true # tests turn this off and step the sim themselves
var hold := 0.0 # the world stops for a blink on heavy blows
var since_hold := 9.0
var ending := 0.0 # seconds left to watch the last blow before the result screen

func _ready() -> void:
	get_tree().quit_on_go_back = false
	audio = Audio.new()
	add_child(audio)
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		beaten = cfg.get_value("progress", "beaten", {})
		if not cfg.has_section_key("progress", "beaten"):
			beaten = beaten_from(cfg.get_value("progress", "unlocked", 1))
		var saved := {"beaten": beaten}
		for part in PLACES:
			for key in PLACES[part]:
				if cfg.has_section_key(part, key):
					saved[key] = cfg.get_value(part, key)
		if not saved.has("gear"):
			saved.gear = cfg.get_value("items", "equipped", [])
		_take(saved)
		audio.sound_level = cfg.get_value("settings", "sound", 0.8)
		audio.music_level = cfg.get_value("settings", "music", 0.6)
		calm = cfg.get_value("settings", "calm", false)
		dressed = cfg.get_value("settings", "dressed", true)
		hold_main = cfg.get_value("settings", "hold_main", false)
		looks = clampi(cfg.get_value("settings", "looks", looks), 0, 2)
	dice.randomize()
	_complete()
	view = View.new()
	view.main = self
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	hud.show_title()

## Where the save file keeps each part of the progress. A progress code holds the same parts.
const PLACES := {"progress": ["beaten", "map", "hero", "xp", "builds", "skill_xp", "presets", "atlas_tree"], "items": ["owned", "ranks", "gear", "bag", "extras", "dust", "embers", "next", "auto_break", "maps_bag", "next_map"]}

## Everything the player has reached, without the settings of this phone.
func progress() -> Dictionary:
	return {"beaten": beaten, "map": map_id, "hero": hero, "xp": xp, "builds": builds, "skill_xp": skill_xp, "presets": presets, "atlas_tree": atlas_tree,
		"owned": owned, "ranks": ranks, "gear": gear, "bag": bag, "extras": extras, "dust": dust, "embers": embers, "next": next_item, "auto_break": auto_break, "maps_bag": maps_bag, "next_map": next_map}

## Takes over saved progress. What this version does not know is left out.
func _take(p: Dictionary) -> void:
	beaten = {}
	for id in p.get("beaten", {}):
		if Data.MAPS.has(id) and p.beaten[id] is int:
			beaten[id] = clampi(p.beaten[id], 0, Data.MAX_LEVEL)
	map_id = p.get("map", "graveyard")
	if not Data.MAPS.has(map_id) or open_level(map_id) == 0:
		map_id = "graveyard"
	hero = p.get("hero", "monk")
	if not Data.HEROES.has(hero):
		hero = "monk"
	xp = maxi(0, p.get("xp", 0))
	builds = p.get("builds", {}).duplicate(true)
	skill_xp = p.get("skill_xp", {}).duplicate()
	owned = p.get("owned", []).filter(func(id): return Data.UNIQUES.has(id))
	ranks = p.get("ranks", {}).duplicate()
	extras = p.get("extras", {}).duplicate(true)
	dust = maxi(0, p.get("dust", 0))
	embers = maxi(0, p.get("embers", 0))
	next_item = p.get("next", 1)
	bag = {}
	var saved: Dictionary = p.get("bag", {})
	for id in saved:
		if Loot.sound(saved[id]):
			bag[id] = saved[id].duplicate(true)
	var breaks: Array = p.get("auto_break", [])
	if breaks.size() == auto_break.size():
		auto_break = breaks.duplicate()
	gear = _checked_gear(p.get("gear", {}))
	presets = _sound_presets(p.get("presets", []))
	maps_bag = {}
	var saved_maps: Dictionary = p.get("maps_bag", {})
	for id in saved_maps:
		if Data.map_sound(saved_maps[id]):
			maps_bag[id] = saved_maps[id].duplicate(true)
	next_map = maxi(1, int(p.get("next_map", 1)))
	active_map = ""
	var saved_atlas: Array = p.get("atlas_tree", [])
	atlas_tree = saved_atlas.duplicate() if Atlas.valid(saved_atlas) else []

## Gives unique items their modifiers and repairs the build of every hero.
func _complete() -> void:
	for id in owned:
		_adorn(id)
	for id in Data.HEROES:
		builds[id] = _checked(id, builds.get(id, {}))
	for p in presets:
		p.build = _checked(p.hero, p.build)

## Replaces all progress with that of a code, see Code.read.
func load_progress(p: Dictionary) -> void:
	_take(p)
	_complete()
	dropped = []
	found = []
	raised = []
	save()

## Saves from before v0.8 kept the highest open level: first one number, later one per map.
static func beaten_from(unlocked) -> Dictionary:
	var out := {}
	var known: Dictionary = unlocked if unlocked is Dictionary else {"graveyard": unlocked}
	for id in known:
		if Data.MAPS.has(id) and known[id] > 1:
			out[id] = known[id] - 1
	return out

## Before v0.8 any two items could be worn. Each goes to its own place now, the first one stays if two want the same.
func _checked_gear(saved) -> Dictionary:
	var out := {}
	for id in (saved.values() if saved is Dictionary else saved):
		if (id in owned or bag.has(id)) and not out.has(slot_of(id)):
			out[slot_of(id)] = id
	return out

## Highest level that can be played on a map, 0 while it is closed.
func open_level(id: String) -> int:
	var place: Dictionary = Data.MAPS[id]
	var needs: Array = place.after.map(func(k): return beaten.get(k, 0))
	var done: int = beaten.get(id, 0)
	# A map that was won once stays open, even if a later version asks for more.
	if done == 0 and needs.any(func(n): return n < 1):
		return 0
	if id == "throne":
		# The king waits on a level only after all four bosses fell on it.
		return maxi(done, needs.min())
	return clampi(done + 1, 1, maxi(done, Data.MAX_LEVEL if beaten.get("throne", 0) >= Data.KING_LEVEL else Data.FREE_LEVEL))

## The unique items the hero wears.
func worn() -> Array:
	return gear.values().filter(func(id): return Data.UNIQUES.has(id))

## Everything worn that has random modifiers.
func worn_loot() -> Array:
	var out := []
	for id in gear.values():
		if bag.has(id):
			out.append(bag[id])
		elif extras.has(id):
			out.append(extras[id])
	return out

## What the hero looks like in it, see outfit.gd.
func outfit(kind: String) -> Dictionary:
	return View.Actor.Outfit.of(gear, bag, kind) if dressed else {}

func slot_of(id: String) -> String:
	return Data.UNIQUES[id].slot if Data.UNIQUES.has(id) else Loot.slot_of(bag[id])

## The kind of basic attack: the weapon worn decides it, otherwise the build does.
func weapon_of(id: String) -> String:
	if not gear.has("weapon"):
		return builds[id].weapon
	return Data.UNIQUES[gear.weapon].type if Data.UNIQUES.has(gear.weapon) else Loot.BASES[bag[gear.weapon].base].type

## The hardest map level that was won, for the values of new modifiers.
func best_level() -> int:
	return maxi(1, beaten.values().max() if not beaten.is_empty() else 1)

## A unique item has one random modifier, from rank 3 on two.
func _adorn(id: String) -> void:
	if not extras.has(id) or not Loot._known(extras[id].get("lines", [[]])):
		extras[id] = {"level": best_level(), "lines": []}
	while extras[id].lines.size() < (2 if rank(id) >= 3 else 1):
		extras[id].lines.append(Loot.line(dice, Data.UNIQUES[id].slot, best_level(), extras[id].lines.map(func(l): return l[0])))

## Dust for another roll of one line.
func again_cost(id: String) -> int:
	return Loot.KINDS[bag[id].kind].again if bag.has(id) else Loot.UNIQUE_AGAIN

## Pays dust and rolls one line of an item again. Items from the bag keep the level they were found on.
func roll_again(id: String, at: int) -> void:
	if dust < again_cost(id):
		return
	dust -= again_cost(id)
	if bag.has(id):
		Loot.again(dice, bag[id], slot_of(id), bag[id].level, at)
	else:
		Loot.again(dice, extras[id], slot_of(id), best_level(), at)
	audio.play("equip")
	save()

func break_item(id: String) -> void:
	if not bag.has(id):
		return
	if gear.get(slot_of(id), "") == id:
		gear.erase(slot_of(id))
	dust += roundi(Loot.KINDS[bag[id].kind].dust * (1.0 + float(atlas_mods().get("dust", 0.0))))
	bag.erase(id)

## Points earned for the Atlas map tree: one per map won at least once.
func atlas_points() -> int:
	return beaten.keys().filter(func(k): return beaten[k] > 0).size()

func atlas_mods() -> Dictionary:
	return Atlas.totals(atlas_tree)

func toggle_atlas(id: String) -> bool:
	if not Atlas.STONES.has(id):
		return false
	if id in atlas_tree:
		var without := atlas_tree.filter(func(k): return k != id)
		if Atlas.valid(without):
			atlas_tree = without
			if audio != null:
				audio.play("equip")
			save()
			return true
		return false
	if atlas_tree.size() >= atlas_points():
		return false
	var next := atlas_tree + [id]
	if Atlas.valid(next):
		atlas_tree = next
		if audio != null:
			audio.play("equip")
		save()
		return true
	return false

func clear_atlas() -> void:
	atlas_tree = []
	if audio != null:
		audio.play("equip")
	save()

func maps_for(place: String) -> Array:
	return maps_bag.keys().filter(func(id): return maps_bag[id].map == place)

func active_map_mods() -> Array:
	if maps_bag.has(active_map) and maps_bag[active_map].map == map_id:
		return maps_bag[active_map].mods
	return []

func pick_map_item(id: String) -> void:
	active_map = id if id == "" or (maps_bag.has(id) and maps_bag[id].map == map_id) else ""
	save()

func reroll_map(id: String) -> bool:
	if not maps_bag.has(id) or dust < Data.MAP_REROLL:
		return false
	dust -= Data.MAP_REROLL
	var old: Dictionary = maps_bag[id]
	maps_bag[id] = Data.roll_map(dice, old.map, old.level, old.kind)
	if audio != null:
		audio.play("equip")
	save()
	return true

func refine_map(id: String) -> bool:
	if not maps_bag.has(id) or embers < Data.MAP_REFINE:
		return false
	embers -= Data.MAP_REFINE
	maps_bag[id] = Data.refine_map(dice, maps_bag[id])
	if audio != null:
		audio.play("equip")
	save()
	return true

func break_map(id: String) -> void:
	if not maps_bag.has(id):
		return
	if active_map == id:
		active_map = ""
	dust += roundi(Loot.KINDS[maps_bag[id].kind].dust * (1.0 + float(atlas_mods().get("dust", 0.0))))
	maps_bag.erase(id)
	if audio != null:
		audio.play("equip")
	save()

func _keep_map(from_place: String, level: int) -> String:
	if maps_bag.size() >= Data.MAX_MAPS_BAG:
		dust += 2
		return ""
	var open := Data.MAPS.keys().filter(func(k): return open_level(k) > 0)
	var target: String = from_place if open.is_empty() or dice.randf() < 0.5 else open[dice.randi() % open.size()]
	var cap_lvl := open_level(target)
	var lvl := clampi(level, 1, maxi(1, cap_lvl))
	var kind := Loot.pick_kind(dice, lvl, 0.3)
	var id := "m%d" % next_map
	next_map += 1
	maps_bag[id] = Data.roll_map(dice, target, lvl, kind)
	return id

## Items of one rarity that nobody wears and no saved build needs.
func loose(kind: int) -> Array:
	return bag.keys().filter(func(id): return bag[id].kind == kind and not id in gear.values() and presets_with(id).is_empty())

func break_all(kind: int) -> void:
	for id in loose(kind):
		break_item(id)
	audio.play("equip")
	save()

## Puts what a run found into the bag. A full bag, or a rarity that breaks at once, gives dust.
func _keep(items: Array) -> void:
	found = []
	found_dust = 0
	for item in items:
		if auto_break[item.kind] or bag.size() >= Loot.BAG:
			found_dust += Loot.KINDS[item.kind].dust
			continue
		var id := "#%d" % next_item
		next_item += 1
		bag[id] = item
		found.append(id)
	dust += found_dust

# --- skill levels ---------------------------------------------------------------

## XP from one level to the next.
static func level_cost(n: int) -> int:
	return 300 * n

static func level_for(total: int) -> int:
	var n := 1
	while n < Data.TOP_LEVEL and total >= level_cost(n):
		total -= level_cost(n)
		n += 1
	return n

func skill_level(id: String) -> int:
	return level_for(skill_xp.get(id, 0))

func skill_levels() -> Dictionary:
	var out := {}
	for id in skill_xp:
		out[id] = skill_level(id)
	return out

## Everything in an open socket learns from a run, whoever wears it. What lags behind learns up to six times as fast.
func train(amount: int) -> void:
	var levels := skill_levels()
	var best: int = maxi(1, levels.values().max() if not levels.is_empty() else 1)
	raised = []
	for place in Data.LINKS:
		for id in link(place):
			if id == "" or id in raised:
				continue
			var had := skill_level(id)
			skill_xp[id] = skill_xp.get(id, 0) + roundi(amount * clampf(1.0 + 0.5 * (best - had - 1), 1.0, 6.0))
			if skill_level(id) > had:
				raised.append(id)

## A part of the build as Data.candles wants it.
func _row(part: Dictionary, mods: Dictionary, levels: Dictionary) -> Array:
	return [part.id, part.supports, Data.growth(part.id, part.place, part.supports, levels, mods), Data.support_level("lamplight", levels, mods)]

func rank(id: String) -> int:
	return ranks.get(id, 1)

## Repairs a saved build, so later updates may rename or remove skills and nodes safely.
## Builds from before v0.5 had an attack and three skills: they become main, movement and second skill.
## Before v0.7 a weapon could be the main skill: it becomes the weapon, and the main skill closest to it takes its place.
const FROM_WEAPON := {"sword": "cleave", "axe": "cleave", "fists": "palm", "bow": "barrage", "fire": "fireball"}
func _checked(id: String, b: Dictionary) -> Dictionary:
	var h: Dictionary = Data.HEROES[id].build
	var out: Dictionary = h.duplicate(true)
	b = b.duplicate(true)
	# Builds from before v0.11 have a main skill, not five links.
	if not b.is_empty() and not b.has("links"):
		_from_old(b, h)
	if b.has("links"):
		if Data.WEAPONS.has(b.get("weapon", "")):
			out.weapon = b.weapon
		var used := []
		for place in Data.LINKS:
			var row: Array = []
			for k in b.links.get(place, []).slice(0, Data.LINKS[place]):
				var known: bool = (Data.SKILLS.has(k) and not k in used) or (Data.SUPPORTS.has(k) and not k in row)
				row.append(k if known else "")
				used.append(k)
			while row.size() < Data.LINKS[place]:
				row.append("")
			out.links[place] = row
		out.lead = b.get("lead", "weapon")
		# Without a main skill nothing works by itself.
		if Data.leading(out) == "":
			out.links = h.links.duplicate(true)
	out.lead = Data.leading(out)
	var list: Array = b.get("passives", [])
	if list.size() == 2 and not list.any(func(k): return not Data.PASSIVES.has(k) or list.count(k) > 1):
		out.passives = list.duplicate()
	out.forms = {}
	var picked = b.get("forms", {})
	if picked is Dictionary:
		for skill in picked:
			if Forms.ALL.has(skill):
				out.forms[skill] = Forms.picks(picked[skill])
	out.tree = b.get("tree", []).duplicate()
	var sector: int = Data.HEROES[id].sector
	if out.tree.any(func(n): return not Passives.nodes.has(n)) or out.tree.size() > points() or not Passives.valid(out.tree, sector):
		out.tree = []
	return out

## Gives an old build its links: the main skill goes into the weapon, the second skill into the armor, movement into the shoes.
func _from_old(b: Dictionary, h: Dictionary) -> void:
	var old: Array = b.get("skills", [])
	var main: String = b.get("main", b.get("attack", h.links.weapon[0]))
	b.weapon = b.get("weapon", main if Data.WEAPONS.has(main) else h.weapon)
	main = FROM_WEAPON.get(main, main)
	b.main = main if Data.MAINS.has(main) else h.links.weapon[0]
	var move: Array = ([b.move] if b.has("move") else old).filter(func(k): return k in Data.MOVES)
	b.move = move[0] if not move.is_empty() else h.links.shoes[0]
	var second: Array = ([b.second] if b.has("second") else old).filter(func(k): return Data.SKILLS.has(k) and not k in Data.MOVES and k != b.main)
	b.second = second[0] if not second.is_empty() else h.links.armor[0]
	b.supports = b.get("supports", h.links.weapon.slice(1)).filter(func(k): return Data.SUPPORTS.has(k))
	b.links = Data.linked(b, h.links)
	# The two empty pieces get what this hero starts with.
	for place in ["helmet", "gloves"]:
		if not h.links[place][0] in [b.main, b.move, b.second]:
			b.links[place] = h.links[place].duplicate()
	b.lead = "weapon"

func build() -> Dictionary:
	return builds[hero]

## Each point costs 100 XP more than the last. A won run gives roughly 1800 XP.
static func point_cost(n: int) -> int:
	return 500 + 100 * n

static func points_for(total: int) -> int:
	var n := 0
	while n < MAX_POINTS and total >= point_cost(n):
		total -= point_cost(n)
		n += 1
	return n

static func reward(kills: int, won: bool, map_level: int) -> int:
	return roundi((kills + (800 if won else 0)) * (1.0 + 0.15 * (map_level - 1)))

func points() -> int:
	return points_for(xp)

func points_left() -> int:
	return points() - build().tree.size()

func toggle_node(id: String) -> void:
	var sector: int = Data.HEROES[hero].sector
	var taken: Array = build().tree
	if id in taken:
		if Passives.can_refund(taken, sector, id):
			taken.erase(id)
			audio.play("tap")
	elif points_left() > 0 and Passives.can_take(taken, sector, id):
		taken.append(id)
		audio.play("equip")
	save()

## How many sockets are open in each piece of equipment.
func sockets() -> Dictionary:
	return Data.sockets(points())

## What sits in a socket. The place "body" holds the weapon and the two passive skills.
func socket(place: String, at: int) -> String:
	var b := build()
	if place == "body":
		return weapon_of(hero) if at == 0 else b.passives[at - 1]
	return b.links[place][at]

## The open sockets of a place, as the run will see them.
func link(place: String) -> Array:
	return build().links[place].slice(0, sockets()[place])

## The skills a support would change in this socket.
func helped(place: String, at: int, id: String) -> Array:
	var row := link(place)
	if at < row.size():
		row[at] = id
	return Data.read(row, build().lead).filter(func(part): return id in part.supports).map(func(part): return part.id)

## Whether a piece does anything in this socket. Skills always do.
func fits(place: String, at: int, id: String) -> bool:
	return place == "body" or Data.SKILLS.has(id) or not helped(place, at, id).is_empty()

## All skills in open sockets, in the order of the equipment, each with its place.
func parts() -> Array:
	var out := []
	for p in Data.LINKS:
		for part in Data.read(link(p), build().lead):
			part.place = p
			out.append(part)
	return out

func trigger_of(skill: String) -> String:
	for part in parts():
		if part.id == skill:
			return part.trigger
	return ""

## The auras of the hero's build with what each locks, as the run will see them.
func candles() -> Array:
	var sum := Sim.totals(fighting_build(), worn(), ranks, worn_loot(), hero)
	var levels := skill_levels()
	return Data.candles(parts().map(func(part): return _row(part, sum.mods, levels)), Data.body(Data.HEROES[hero].hp, sum.mods, sum.perks), sum.mods, sum.perks)

## All plain bonuses of the hero as he stands: tree, items and trait.
func bonuses() -> Dictionary:
	return Sim.totals(fighting_build(), worn(), ranks, worn_loot(), hero).mods

## Spirit of the hero's build, for auras to lock.
func spirit() -> float:
	var sum := Sim.totals(fighting_build(), worn(), ranks, worn_loot(), hero)
	return Data.spirit(sum.mods, sum.perks)

## The skills that want a button, in the order of the buttons. Those past the third get none.
func pressed() -> Array:
	var all: Array = parts().filter(func(part): return not part.lead and part.trigger == "" and not Data.AURAS.has(part.id)).map(func(part): return part.id)
	return all.filter(func(id): return id in Data.MOVES) + all.filter(func(id): return not id in Data.MOVES)

## Puts a skill or a support into a socket, "" empties it. What already sits elsewhere changes places:
## a skill anywhere in the build, a support in the same piece.
func equip(place: String, at: int, id: String) -> void:
	var b := build()
	if place == "body":
		if at == 0:
			# Picking a plain weapon puts the one from the items away.
			b.weapon = id
			gear.erase("weapon")
		else:
			if b.passives[2 - at] == id:
				b.passives[2 - at] = b.passives[at - 1]
			b.passives[at - 1] = id
	else:
		var before: Dictionary = b.links.duplicate(true)
		var old: String = b.links[place][at]
		for p in (Data.LINKS.keys() if Data.SKILLS.has(id) else ([place] if id != "" else [])):
			var other: int = b.links[p].find(id)
			if other >= 0:
				# The other piece may hold the same support already.
				b.links[p][other] = "" if p != place and old in b.links[p] else old
		b.links[place][at] = id
		# If the main skill left, the new one takes over, or the first that can work by itself.
		if old == b.lead and not Data.LINKS.keys().any(func(p): return old in b.links[p]):
			b.lead = id if Data.MAINS.has(id) else Data.leading(b)
			if b.lead == "":
				b.links = before
				b.lead = old
				return
	audio.play("equip")
	save()

## The forms chosen for a skill, and another choice at one of the two steps. Costs nothing.
func forms(id: String) -> Array:
	return Forms.picks(build().forms.get(id))

func take_form(id: String, step: int, which: int) -> void:
	var now := forms(id)
	now[step] = which
	build().forms[id] = now
	audio.play("equip")
	save()

## Makes a skill of the build the main one.
func lead_with(id: String) -> void:
	if Data.MAINS.has(id):
		build().lead = id
	audio.play("equip")
	save()

# --- saved builds ---------------------------------------------------------------

## Keeps what can be used of saved builds, whatever the save or code holds. Items that are gone stay named, see missing().
func _sound_presets(saved) -> Array:
	var out := []
	if not saved is Array:
		return out
	for p in saved:
		if out.size() < PRESETS and p is Dictionary and Data.HEROES.has(p.get("hero")) and p.get("name") is String and p.get("build") is Dictionary and p.get("gear") is Dictionary:
			var wears := {}
			for place in Data.GEAR:
				if p.gear.get(place) is String:
					wears[place] = p.gear[place]
			out.append({"name": p.name.left(NAME_LETTERS), "hero": p.hero, "build": p.build.duplicate(true), "gear": wears})
	return out

## Saves the hero, his build and what is worn. In the place of another one it keeps the name. Gives its place, or -1 when all are taken.
func save_preset(at := -1) -> int:
	if at < 0 and presets.size() >= PRESETS:
		return -1
	var p := {"name": presets[at].name if at >= 0 else _free_name(), "hero": hero, "build": build().duplicate(true), "gear": gear.duplicate()}
	if at < 0:
		presets.append(p)
		at = presets.size() - 1
	else:
		presets[at] = p
	save()
	return at

## The main skill names a build until the player does. A number tells builds with the same one apart.
func _free_name() -> String:
	var first: String = Data.SKILLS[build().lead].name
	var out := first
	var n := 2
	while presets.any(func(p): return p.name == out):
		out = "%s %d" % [first, n]
		n += 1
	return out

func rename_preset(at: int, text: String) -> void:
	text = text.strip_edges().left(NAME_LETTERS)
	if text != "":
		presets[at].name = text
		save()

func delete_preset(at: int) -> void:
	presets.remove_at(at)
	save()

## Places whose saved item is gone, because it was broken.
func missing(at: int) -> Array:
	return presets[at].gear.keys().filter(func(place): return not _has_item(presets[at].gear[place], place))

func _has_item(id: String, place: String) -> bool:
	return (id in owned or bag.has(id)) and slot_of(id) == place

## Takes a saved build. Where its item is gone, the hero keeps what is worn there now.
func use_preset(at: int) -> void:
	var p: Dictionary = presets[at]
	hero = p.hero
	builds[hero] = _checked(hero, p.build)
	var next := {}
	for place in p.gear:
		if _has_item(p.gear[place], place):
			next[place] = p.gear[place]
		elif gear.has(place):
			next[place] = gear[place]
	gear = next
	save()

## Whether the hero plays exactly this one now.
func in_use(at: int) -> bool:
	var p: Dictionary = presets[at]
	if p.hero != hero or p.build != build() or gear.keys().any(func(place): return not p.gear.has(place)):
		return false
	return p.gear.keys().all(func(place): return gear.get(place, "") == p.gear[place] or not _has_item(p.gear[place], place))

## Whether taking a saved build replaces one that is kept nowhere else.
func would_lose(at: int) -> bool:
	var id: String = presets[at].hero
	return builds[id] != _checked(id, {}) and not presets.any(func(p): return p.hero == id and p.build == builds[id])

## Names of the saved builds that need an item.
func presets_with(id: String) -> Array:
	return presets.filter(func(p): return id in p.gear.values()).map(func(p): return p.name)

## The build of the hero with only its open sockets.
func fighting_build() -> Dictionary:
	var out := build().duplicate(true)
	out.links = Data.opened(out.links, points())
	return out

func toggle(id: String) -> void:
	var place := slot_of(id)
	if gear.get(place, "") == id:
		gear.erase(place)
	elif id in owned or bag.has(id):
		gear[place] = id
	audio.play("equip")
	save()

func save() -> void:
	if not saving:
		return
	var cfg := ConfigFile.new()
	var all := progress()
	for part in PLACES:
		for key in PLACES[part]:
			cfg.set_value(part, key, all[key])
	cfg.set_value("settings", "sound", audio.sound_level)
	cfg.set_value("settings", "music", audio.music_level)
	cfg.set_value("settings", "calm", calm)
	cfg.set_value("settings", "dressed", dressed)
	cfg.set_value("settings", "hold_main", hold_main)
	cfg.set_value("settings", "looks", looks)
	cfg.save(SAVE)

## The quit button. Android keeps a game in memory, so it has to end itself.
func leave() -> void:
	save()
	leaving = true
	if autoplay:
		get_tree().quit()

func start(map_level: int, rng_seed := 0) -> void:
	var m_mods := active_map_mods()
	var lvl := int(maps_bag[active_map].level) if not m_mods.is_empty() and maps_bag.has(active_map) else map_level
	sim = Sim.new(lvl, rng_seed, hero, fighting_build(), worn(), map_id, ranks, worn_loot(), skill_levels(), m_mods, atlas_mods())
	sim.main_on = not hold_main
	ending = 0.0
	save()
	view.show_sim(sim)
	hud.begin()
	audio.music("music_hunt" if map_id in ["abbey", "crypt", "pit", "gaol", "causeway", "forge", "night", "bastion", "belfry", "sanctum", "fen", "cinder", "maw", "eclipse"] else "music_fight")

func _process(dt: float) -> void:
	if sim == null:
		return
	for id in sim.sounds:
		audio.play(id)
	if "hurt" in sim.sounds and not calm:
		Input.vibrate_handheld(35)
	sim.sounds.clear()
	if not autoplay:
		return
	if ending > 0.0:
		ending -= dt
		if ending <= 0.0:
			hud.show_end()
		return
	since_hold += dt
	if hold > 0.0:
		hold -= dt
		return
	var before: String = sim.state
	sim.step(minf(dt, 0.05), hud.move_vector())
	if sim.jolt >= 5.5 and not calm and since_hold > 0.4:
		hold = 0.045
		since_hold = 0.0
	var anthem := "music_king" if map_id == "throne" else "music_boss"
	if sim.boss and audio.tune != anthem:
		audio.music(anthem)
	if sim.state != before:
		state_changed()

func state_changed() -> void:
	if sim.state == "levelup":
		hud.show_choices()
		return
	if not sim.state in ["won", "dead"]:
		return
	var won: bool = sim.state == "won"
	var am := atlas_mods()
	gained = roundi(reward(sim.kills, won, sim.level_map) * (1.0 + am.get("xp", 0.0)))
	# The sockets that were open during the run learn, not those the new XP opens.
	train(roundi(gained * (1.0 + am.get("skill_xp", 0.0))))
	xp += gained
	_keep(sim.haul)
	dropped = []
	found_map = ""
	opened = ""
	var find_bonus := Data.map_find(sim.map_mods, am)
	if active_map != "" and maps_bag.has(active_map):
		var mi_rolls: Array = maps_bag[active_map].get("rolls", [])
		if not mi_rolls.is_empty():
			find_bonus = Data.map_find_rolls(sim.map_mods, mi_rolls, am)
	if active_map != "" and maps_bag.has(active_map) and maps_bag[active_map].map == sim.map_id:
		maps_bag.erase(active_map)
		active_map = ""
	var first: bool = won and beaten.get(sim.map_id, 0) == 0
	if won:
		found_map = _keep_map(sim.map_id, sim.level_map)
		embers += 1
		if randf() < am.get("map_extra", 0.0):
			_keep_map(sim.map_id, sim.level_map)
		var before := {}
		var fresh := []
		for id in Data.MAPS:
			before[id] = open_level(id)
		var kings: int = beaten.get("throne", 0)
		beaten[sim.map_id] = maxi(beaten.get(sim.map_id, 0), sim.level_map)
		for id in Data.MAPS:
			if before[id] == 0 and open_level(id) > 0:
				fresh.append(Data.MAPS[id].name)
			elif id == "throne" and open_level(id) > before[id]:
				opened = "The king waits, level %d" % open_level(id)
		if not fresh.is_empty():
			opened = " and ".join(fresh) + (" is open" if fresh.size() == 1 else " are open")
		if sim.map_id == "throne" and sim.level_map >= Data.KING_LEVEL and kings < Data.KING_LEVEL:
			opened = "Levels above %d are open everywhere" % Data.FREE_LEVEL
	elif not sim.trophies.is_empty() and randf() < Data.MAP_DROP_LOSS:
		found_map = _keep_map(sim.map_id, sim.level_map)
	# What was slain is kept even when the hero falls later. The throne always gives twice.
	if first:
		_drop_item(sim.map_id)
	for what in sim.trophies + (["boss"] if won and sim.map_id == "throne" else []):
		if randf() < find_chance(what, sim.map_id, sim.level_map, find_bonus, am):
			_drop_item(sim.map_id)
	save()
	audio.play("win" if won else "lose")
	audio.music("music_night")
	ending = 1.5

## How likely something slain leaves a unique item.
static func find_chance(what: String, place: String, level: int, bonus := 0.0, atlas := {}) -> float:
	var row: bool = what == "boss" and Data.MAPS[place].bosses.size() > 1
	var extra: float = bonus + atlas.get("find", 0.0)
	if what == "boss":
		extra += atlas.get("boss_find", 0.0)
	elif what in ["mini", "elite"]:
		extra += atlas.get("chief_find", 0.0)
	return (Data.FINDS_ROW if row else Data.FINDS[what]) * (1.0 + 0.02 * (level - 1)) * (1.0 + extra)

## New items come first. Found again, an item gains a rank.
func _drop_item(from: String) -> void:
	var drops: Array = Data.MAPS[from].drops
	var fresh := drops.filter(func(id): return not id in owned)
	var old := drops.filter(func(id): return id in owned and rank(id) < Data.MAX_RANK)
	var pool := fresh if not fresh.is_empty() and (old.is_empty() or randf() < 0.75) else old
	if pool.is_empty():
		return
	var id: String = pool.pick_random()
	if id in owned:
		ranks[id] = rank(id) + 1
	else:
		owned.append(id)
	_adorn(id)
	dropped = dropped.filter(func(d): return d[0] != id)
	dropped.append([id, rank(id)])

func _notification(what: int) -> void:
	if hud == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		hud.pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		hud.go_back()
