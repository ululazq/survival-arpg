extends Node2D

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Sim = preload("res://scripts/sim.gd")
const View = preload("res://scripts/view.gd")
const Hud = preload("res://scripts/hud.gd")
const Audio = preload("res://scripts/audio.gd")
const SAVE := "user://save.cfg"
const MAX_LEVEL := 10
const MAX_POINTS := 30

var sim
var view
var hud
var audio
var unlocked := 1
var hero := "monk"
var builds := {} # hero id -> {attack, skills, passives, tree}
var xp := 0      # shared by all heroes, gives points for the tree
var gained := 0
var owned: Array = []
var equipped: Array = []
var dropped := "" # unique won in the last run
var calm := false # "Less motion" setting
var autoplay := true # tests turn this off and step the sim themselves
var ending := 0.0 # seconds left to watch the last blow before the result screen

func _ready() -> void:
	get_tree().quit_on_go_back = false
	audio = Audio.new()
	add_child(audio)
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		unlocked = clampi(cfg.get_value("progress", "unlocked", 1), 1, MAX_LEVEL)
		hero = cfg.get_value("progress", "hero", hero)
		if not Data.HEROES.has(hero):
			hero = "monk"
		xp = cfg.get_value("progress", "xp", 0)
		builds = cfg.get_value("progress", "builds", {})
		owned = cfg.get_value("items", "owned", []).filter(func(id): return Data.UNIQUES.has(id))
		equipped = cfg.get_value("items", "equipped", []).filter(func(id): return id in owned)
		audio.sound_level = cfg.get_value("settings", "sound", 0.8)
		audio.music_level = cfg.get_value("settings", "music", 0.5)
		calm = cfg.get_value("settings", "calm", false)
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

## Repairs a saved build, so later updates may rename or remove skills and nodes safely.
func _checked(id: String, b: Dictionary) -> Dictionary:
	var h: Dictionary = Data.HEROES[id]
	var out := {"attack": b.get("attack", h.attack), "skills": b.get("skills", h.skills).duplicate(),
		"passives": b.get("passives", h.passives).duplicate(), "tree": b.get("tree", []).duplicate()}
	if not Data.ATTACKS.has(out.attack):
		out.attack = h.attack
	for part in [["skills", Data.SKILLS, 3], ["passives", Data.PASSIVES, 2]]:
		var list: Array = out[part[0]]
		if list.size() != part[2] or list.any(func(k): return not part[1].has(k) or list.count(k) > 1):
			out[part[0]] = h[part[0]].duplicate()
	if out.tree.any(func(n): return not Passives.nodes.has(n)) or out.tree.size() > points() or not Passives.valid(out.tree, h.sector):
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

## Slot 0 is the attack, 1 to 3 are skills, 4 and 5 are passive skills.
## Picking something that already sits in a sister slot swaps the two.
func equip(slot: int, id: String) -> void:
	var b := build()
	if slot == 0:
		b.attack = id
	else:
		var list: Array = b.skills if slot < 4 else b.passives
		var at := slot - 1 if slot < 4 else slot - 4
		var other := list.find(id)
		if other >= 0:
			list[other] = list[at]
		list[at] = id
	audio.play("equip")
	save()

func toggle(id: String) -> void:
	if id in equipped:
		equipped.erase(id)
	elif id in owned and equipped.size() < Data.MAX_EQUIPPED:
		equipped.append(id)
	audio.play("equip")
	save()

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "hero", hero)
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "builds", builds)
	cfg.set_value("items", "owned", owned)
	cfg.set_value("items", "equipped", equipped)
	cfg.set_value("settings", "sound", audio.sound_level)
	cfg.set_value("settings", "music", audio.music_level)
	cfg.set_value("settings", "calm", calm)
	cfg.save(SAVE)

func start(map_level: int, rng_seed := 0) -> void:
	sim = Sim.new(map_level, rng_seed, hero, build(), equipped)
	ending = 0.0
	save()
	view.show_sim(sim)
	hud.begin()
	audio.music("music_night")

func _process(dt: float) -> void:
	if sim == null:
		return
	for id in sim.sounds:
		audio.play(id)
	sim.sounds.clear()
	if not autoplay:
		return
	if ending > 0.0:
		ending -= dt
		if ending <= 0.0:
			hud.show_end()
		return
	var before: String = sim.state
	sim.step(minf(dt, 0.05), hud.move_vector())
	if sim.boss and audio.tune != "music_boss":
		audio.music("music_boss")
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
	dropped = ""
	if won:
		if sim.level_map == unlocked and unlocked < MAX_LEVEL:
			unlocked += 1
		var left: Array = Data.UNIQUES.keys().filter(func(id): return not id in owned)
		if not left.is_empty():
			dropped = left.pick_random()
			owned.append(dropped)
	save()
	audio.play("win" if won else "lose")
	audio.music("music_night")
	ending = 1.5

func _notification(what: int) -> void:
	if hud == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		hud.pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		hud.go_back()
