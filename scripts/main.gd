extends Node2D

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Sim = preload("res://scripts/sim.gd")
const View = preload("res://scripts/view.gd")
const Hud = preload("res://scripts/hud.gd")
const Audio = preload("res://scripts/audio.gd")
const SAVE := "user://save.cfg"
const MAX_POINTS := 45

var sim
var view
var hud
var audio
var beaten := {} # map id -> highest level won there
var map_id := "graveyard"
var opened := "" # what the last win opened, as a sentence
var hero := "monk"
var builds := {} # hero id -> {weapon, main, supports, move, second, passives, tree}
var xp := 0      # shared by all heroes, gives points for the tree
var gained := 0
var owned: Array = []
var gear := {}  # place -> unique worn there
var ranks := {} # unique id -> rank, 1 when missing
var dropped: Array = [] # won in the last run: [unique id, rank]
var calm := false # "Less motion" setting
var looks := 2 # "Graphics" setting: 0 low, 1 medium, 2 high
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
		map_id = cfg.get_value("progress", "map", map_id)
		if not Data.MAPS.has(map_id) or open_level(map_id) == 0:
			map_id = "graveyard"
		hero = cfg.get_value("progress", "hero", hero)
		if not Data.HEROES.has(hero):
			hero = "monk"
		xp = cfg.get_value("progress", "xp", 0)
		builds = cfg.get_value("progress", "builds", {})
		owned = cfg.get_value("items", "owned", []).filter(func(id): return Data.UNIQUES.has(id))
		ranks = cfg.get_value("items", "ranks", {})
		gear = _checked_gear(cfg.get_value("items", "gear", cfg.get_value("items", "equipped", [])))
		audio.sound_level = cfg.get_value("settings", "sound", 0.8)
		audio.music_level = cfg.get_value("settings", "music", 0.6)
		calm = cfg.get_value("settings", "calm", false)
		hold_main = cfg.get_value("settings", "hold_main", false)
		looks = clampi(cfg.get_value("settings", "looks", looks), 0, 2)
	for id in Data.HEROES:
		builds[id] = _checked(id, builds.get(id, {}))
	view = View.new()
	view.main = self
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	hud.show_title()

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
		if id in owned and not out.has(Data.UNIQUES[id].slot):
			out[Data.UNIQUES[id].slot] = id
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
	# Each difficulty opens when the king falls on the last level of the one before.
	return clampi(done + 1, 1, maxi(done, mini(Data.MAX_LEVEL, 5 * (1 + int(beaten.get("throne", 0)) / 5))))

func worn() -> Array:
	return gear.values()

## The kind of basic attack: a unique weapon decides it, otherwise the build does.
func weapon_of(id: String) -> String:
	return Data.UNIQUES[gear.weapon].type if gear.has("weapon") else builds[id].weapon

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
				var known: bool = Data.SKILLS.has(k) and not k in used if row.is_empty() else Data.SUPPORTS.has(k) and not k in row
				row.append(k if known else "")
			while row.size() < Data.LINKS[place]:
				row.append("")
			used.append(row[0])
			out.links[place] = row
		out.lead = b.get("lead", "weapon")
		if not Data.LINKS.has(out.lead) or not Data.MAINS.has(out.links[out.lead][0]):
			# Without a main skill nothing works by itself, so the first one that can takes its place.
			var able: Array = Data.LINKS.keys().filter(func(p): return Data.MAINS.has(out.links[p][0]))
			if able.is_empty():
				out.links = h.links.duplicate(true)
			out.lead = able[0] if not able.is_empty() else h.lead
	var list: Array = b.get("passives", [])
	if list.size() == 2 and not list.any(func(k): return not Data.PASSIVES.has(k) or list.count(k) > 1):
		out.passives = list.duplicate()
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

## The link of a place as the run will see it: [skill, supports that are open].
func link(place: String) -> Array:
	return build().links[place].slice(0, sockets()[place])

## Whether a support changes anything in this socket.
func fits(place: String, at: int, id: String) -> bool:
	if place == "body" or at == 0:
		return true
	var row := link(place)
	row[at] = id
	return Data.works(id, row[0], row.slice(1), build().lead == place)

func trigger_of(place: String) -> String:
	var row := link(place)
	for i in range(1, row.size()):
		if row[i] != "" and Data.SUPPORTS[row[i]].has("trigger") and fits(place, i, row[i]):
			return row[i]
	return ""

## The auras of the hero's build with what each locks, as the run will see them. Each also names its place.
func candles() -> Array:
	var b := fighting_build()
	var sum := Sim.totals(b, worn(), ranks)
	var places: Array = Data.LINKS.keys().filter(func(p): return Data.AURAS.has(b.links[p][0]))
	var rows: Array = places.map(func(p): return [b.links[p][0], range(1, b.links[p].size()).filter(func(i): return b.links[p][i] != "" and fits(p, i, b.links[p][i])).map(func(i): return b.links[p][i])])
	var out: Array = Data.candles(rows, Data.body(Data.HEROES[hero].hp, sum.mods, sum.perks), sum.mods, sum.perks)
	for i in out.size():
		out[i].place = places[i]
	return out

## Spirit of the hero's build, for auras to lock.
func spirit() -> float:
	var sum := Sim.totals(fighting_build(), worn(), ranks)
	return Data.spirit(sum.mods, sum.perks)

## Places of the skills with a button, in the order of the buttons. Those past the third have none.
func pressed() -> Array:
	var all: Array = Data.LINKS.keys().filter(func(p): return p != build().lead and build().links[p][0] != "" and not Data.AURAS.has(build().links[p][0]) and trigger_of(p) == "")
	return all.filter(func(p): return build().links[p][0] in Data.MOVES) + all.filter(func(p): return not build().links[p][0] in Data.MOVES)

## Puts a skill or a support into a socket, "" empties it. What already sits elsewhere in the build changes places.
func equip(place: String, at: int, id: String) -> void:
	var b := build()
	if place == "body":
		if at == 0:
			# Picking a plain weapon puts a unique one away.
			b.weapon = id
			gear.erase("weapon")
		else:
			if b.passives[2 - at] == id:
				b.passives[2 - at] = b.passives[at - 1]
			b.passives[at - 1] = id
	elif at == 0:
		var before: String = b.links[place][0]
		for p in b.links:
			if p != place and id != "" and b.links[p][0] == id:
				b.links[p][0] = b.links[place][0]
		b.links[place][0] = id
		# The main skill must be one that can work by itself, so the title may move on with it.
		if not Data.MAINS.has(b.links[b.lead][0]):
			var able: Array = Data.LINKS.keys().filter(func(p): return Data.MAINS.has(b.links[p][0]))
			if able.is_empty():
				b.links[place][0] = before
				return
			b.lead = place if place in able else able[0]
	else:
		var row: Array = b.links[place]
		var other := row.find(id, 1)
		if id != "" and other >= 0:
			row[other] = row[at]
		row[at] = id
	audio.play("equip")
	save()

## Makes the skill of this piece of equipment the main one.
func lead_with(place: String) -> void:
	if Data.MAINS.has(build().links[place][0]):
		build().lead = place
	audio.play("equip")
	save()

## The build of the hero with only its open sockets.
func fighting_build() -> Dictionary:
	var out := build().duplicate(true)
	out.links = Data.opened(out.links, points())
	return out

func toggle(id: String) -> void:
	var place: String = Data.UNIQUES[id].slot
	if gear.get(place, "") == id:
		gear.erase(place)
	elif id in owned:
		gear[place] = id
	audio.play("equip")
	save()

func save() -> void:
	if not saving:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "beaten", beaten)
	cfg.set_value("progress", "map", map_id)
	cfg.set_value("progress", "hero", hero)
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "builds", builds)
	cfg.set_value("items", "owned", owned)
	cfg.set_value("items", "ranks", ranks)
	cfg.set_value("items", "gear", gear)
	cfg.set_value("settings", "sound", audio.sound_level)
	cfg.set_value("settings", "music", audio.music_level)
	cfg.set_value("settings", "calm", calm)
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
	sim = Sim.new(map_level, rng_seed, hero, fighting_build(), worn(), map_id, ranks)
	sim.main_on = not hold_main
	ending = 0.0
	save()
	view.show_sim(sim)
	hud.begin()
	audio.music("music_hunt" if map_id in ["abbey", "crypt", "pit", "gaol", "causeway", "forge", "night"] else "music_fight")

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
	gained = reward(sim.kills, won, sim.level_map)
	xp += gained
	dropped = []
	opened = ""
	if won:
		var before := {}
		var fresh := []
		for id in Data.MAPS:
			before[id] = open_level(id)
		beaten[sim.map_id] = maxi(beaten.get(sim.map_id, 0), sim.level_map)
		for id in Data.MAPS:
			if before[id] == 0 and open_level(id) > 0:
				fresh.append(Data.MAPS[id].name)
			elif id == "throne" and open_level(id) > before[id]:
				opened = "The king waits, level %d" % open_level(id)
		if not fresh.is_empty():
			opened = " and ".join(fresh) + (" is open" if fresh.size() == 1 else " are open")
		if sim.map_id == "throne" and sim.level_map % 5 == 0 and open_level("graveyard") > before.graveyard:
			opened = "%s is open" % Data.TIERS[Data.tier(sim.level_map + 1)].name
	# What was slain is kept even when the hero falls later. The throne always gives twice.
	for what in sim.trophies + (["boss"] if won and sim.map_id == "throne" else []):
		if randf() < {"mini": 0.35, "elite": 0.7, "boss": {"pit": 0.4, "night": 0.3}.get(sim.map_id, 1.0)}[what]:
			_drop_item(sim.map_id)
	save()
	audio.play("win" if won else "lose")
	audio.music("music_night")
	ending = 1.5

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
	dropped = dropped.filter(func(d): return d[0] != id)
	dropped.append([id, rank(id)])

func _notification(what: int) -> void:
	if hud == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		hud.pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		hud.go_back()
