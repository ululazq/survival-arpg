extends Node2D

const Sim = preload("res://scripts/sim.gd")
const View = preload("res://scripts/view.gd")
const Hud = preload("res://scripts/hud.gd")
const SAVE := "user://save.cfg"
const MAX_LEVEL := 10

var sim
var view
var hud
var unlocked := 1
var autoplay := true # tests turn this off and step the sim themselves

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		unlocked = clampi(cfg.get_value("progress", "unlocked", 1), 1, MAX_LEVEL)
	view = View.new()
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	hud.show_title()

func start(map_level: int, rng_seed := 0) -> void:
	sim = Sim.new(map_level, rng_seed)
	view.sim = sim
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
				var cfg := ConfigFile.new()
				cfg.set_value("progress", "unlocked", unlocked)
				cfg.save(SAVE)
			hud.show_end()
		"dead":
			hud.show_end()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and hud:
		hud.pause()
