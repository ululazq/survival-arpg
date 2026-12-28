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
var hold_main := false # the main skill works only while its button is held
var leaving := false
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
	var old: Array = b.get("skills", [])
	var out: Dictionary = h.duplicate(true)
	out.main = b.get("main", b.get("attack", h.main))
	out.weapon = b.get("weapon", out.main if Data.WEAPONS.has(out.main) else h.weapon)
	if not Data.WEAPONS.has(out.weapon):
		out.weapon = h.weapon
	out.main = FROM_WEAPON.get(out.main, out.main)
	if not Data.mains().has(out.main):
		out.main = h.main
	for part in [["move", Data.moves()], ["second", Data.seconds(out.main)]]:
		var known: Array = old.filter(func(k): return part[1].has(k))
		var pick: String = b.get(part[0], known[0] if not known.is_empty() else h[part[0]])
		out[part[0]] = pick if part[1].has(pick) else (h[part[0]] if part[1].has(h[part[0]]) else part[1].keys()[0])
	for part in [["supports", Data.SUPPORTS, 4], ["passives", Data.PASSIVES, 2]]:
		var list: Array = b.get(part[0], [])
		if list.size() == part[2] and not list.any(func(k): return not part[1].has(k) or list.count(k) > 1):
			out[part[0]] = list.duplicate()
	out.tree = b.get("tree", []).duplicate()
	var sector: int = Data.HEROES[id].sector
	if out.tree.any(func(n): return not Passives.nodes.has(n)) or out.tree.size() > points() or not Passives.valid(out.tree, sector):
		out.tree = []
	return out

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

## Slots: 0 main skill, 1 to 4 supports, 5 movement, 6 second skill, 7 and 8 passive skills, 9 weapon.
## Picking something that already sits in a sister slot swaps the two.
func equip(slot: int, id: String) -> void:
	var b := build()
	match slot:
		0:
			if b.second == id:
				b.second = b.main if Data.seconds(id).has(b.main) else Data.seconds(id).keys()[0]
			b.main = id
		5:
			b.move = id
		6:
			b.second = id
		9:
			# Picking a plain weapon puts a unique one away.
			b.weapon = id
			gear.erase("weapon")
		_:
			var list: Array = b.supports if slot < 5 else b.passives
			var at := slot - 1 if slot < 5 else slot - 7
			var other := list.find(id)
			if other >= 0:
				list[other] = list[at]
			list[at] = id
	audio.play("equip")
	save()

func toggle(id: String) -> void:
	var place: String = Data.UNIQUES[id].slot
	if gear.get(place, "") == id:
		gear.erase(place)
	elif id in owned:
		gear[place] = id
	audio.play("equip")
	save()

func save() -> void:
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
	cfg.save(SAVE)

## The quit button. Android keeps a game in memory, so it has to end itself.
func leave() -> void:
	save()
	leaving = true
	if autoplay:
		get_tree().quit()

func start(map_level: int, rng_seed := 0) -> void:
	sim = Sim.new(map_level, rng_seed, hero, build(), worn(), map_id, ranks)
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
