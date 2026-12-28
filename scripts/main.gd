extends Node2D

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Sim = preload("res://scripts/sim.gd")
const View = preload("res://scripts/view.gd")
const Hud = preload("res://scripts/hud.gd")
const SAVE := "user://save.cfg"
const MAX_LEVEL := 10
const MAX_POINTS := 30

var sim
var view
var hud
var unlocked := 1
var hero := "monk"
var builds := {} # hero id -> {attack, skills, tree}
var xp := 0      # shared by all heroes, gives passive points
var gained := 0
var owned: Array = []
var equipped: Array = []
var dropped := "" # unique won in the last run
var autoplay := true # tests turn this off and step the sim themselves

func _ready() -> void:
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
	for id in Data.HEROES:
		builds[id] = _checked(id, builds.get(id, {}))
	view = View.new()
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
	var out := {"attack": b.get("attack", h.attack), "skills": b.get("skills", h.skills).duplicate(), "tree": b.get("tree", []).duplicate()}
	if not Data.ATTACKS.has(out.attack):
		out.attack = h.attack
	if out.skills.size() != 3 or out.skills.any(func(k): return not Data.SKILLS.has(k) or out.skills.count(k) > 1):
		out.skills = h.skills.duplicate()
	if out.tree.any(func(n): return not Passives.nodes.has(n)) or out.tree.size() > points() or not Passives.valid(out.tree, h.sector):
		out.tree = []
	return out

func build() -> Dictionary:
	return builds[hero]

## Each point costs 100 XP more than the last. A won run gives roughly 1800 XP.
static func point_cost(n: int) -> int:
	return 500 + 100 * n

func points() -> int:
	var n := 0
	var left := xp
	while n < MAX_POINTS and left >= point_cost(n):
		left -= point_cost(n)
		n += 1
	return n

func points_left() -> int:
	return points() - build().tree.size()

func toggle_node(id: String) -> void:
	var sector: int = Data.HEROES[hero].sector
	var taken: Array = build().tree
	if id in taken:
		if Passives.can_refund(taken, sector, id):
			taken.erase(id)
	elif points_left() > 0 and Passives.can_take(taken, sector, id):
		taken.append(id)
	save()

## Slot 0 is the attack, 1 to 3 are skills. Picking a skill that is already in use swaps the two.
func equip(slot: int, id: String) -> void:
	var b := build()
	if slot == 0:
		b.attack = id
	else:
		var other: int = b.skills.find(id)
		if other >= 0:
			b.skills[other] = b.skills[slot - 1]
		b.skills[slot - 1] = id
	save()

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "hero", hero)
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "builds", builds)
	cfg.set_value("items", "owned", owned)
	cfg.set_value("items", "equipped", equipped)
	cfg.save(SAVE)

func toggle(id: String) -> void:
	if id in equipped:
		equipped.erase(id)
	elif id in owned and equipped.size() < Data.MAX_EQUIPPED:
		equipped.append(id)
	save()

func start(map_level: int, rng_seed := 0) -> void:
	sim = Sim.new(map_level, rng_seed, hero, build(), equipped)
	save()
	view.show_sim(sim)
	hud.begin()

func _process(dt: float) -> void:
	if sim == null or not autoplay:
		return
	var before: String = sim.state
	sim.step(minf(dt, 0.05), hud.move_vector())
	if sim.state != before:
		state_changed()

func _earn() -> void:
	gained = roundi((sim.kills + (800 if sim.state == "won" else 0)) * (1.0 + 0.15 * (sim.level_map - 1)))
	xp += gained
	save()

func state_changed() -> void:
	match sim.state:
		"levelup":
			hud.show_choices()
		"won":
			_earn()
			if sim.level_map == unlocked and unlocked < MAX_LEVEL:
				unlocked += 1
			var left: Array = Data.UNIQUES.keys().filter(func(id): return not id in owned)
			dropped = ""
			if not left.is_empty():
				dropped = left.pick_random()
				owned.append(dropped)
			save()
			hud.show_end()
		"dead":
			_earn()
			hud.show_end()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and hud:
		hud.pause()
