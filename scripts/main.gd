extends Node2D

const Data = preload("res://scripts/data.gd")
const Sim = preload("res://scripts/sim.gd")
const View = preload("res://scripts/view.gd")
const Hud = preload("res://scripts/hud.gd")
const SAVE := "user://save.cfg"
const MAX_LEVEL := 10

var sim
var view
var hud
var unlocked := 1
var hero := "knight"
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
			hero = "knight"
		owned = cfg.get_value("items", "owned", []).filter(func(id): return Data.UNIQUES.has(id))
		equipped = cfg.get_value("items", "equipped", []).filter(func(id): return id in owned)
	view = View.new()
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	hud.show_title()

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "hero", hero)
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
	sim = Sim.new(map_level, rng_seed, hero, equipped)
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

func state_changed() -> void:
	match sim.state:
		"levelup":
			hud.show_choices()
		"won":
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
			hud.show_end()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and hud:
		hud.pause()
