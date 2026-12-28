extends Node
## Plays sounds by name. Repeats of one sound are spaced out so a crowd does not turn into noise.

const DIR := "res://assets/sounds/%s.ogg"
const NAMES := ["swing1", "swing2", "axe", "punch", "bow", "hit1", "hit2", "bone1", "bone2", "bone3", "ice", "dash", "slam", "quake", "bell",
	"hurt", "tap", "open", "equip", "loot", "block", "fire", "boom", "zap", "star", "blink", "ward", "rage", "raise", "pickup", "level", "win", "lose"]
const VOLUME := {"swing1": -11.0, "swing2": -11.0, "axe": -10.0, "punch": -11.0, "bow": -11.0, "hit1": -13.0, "hit2": -16.0, "bone1": -11.0, "bone2": -11.0,
	"bone3": -11.0, "pickup": -20.0, "fire": -13.0, "tap": -6.0, "boom": -7.0, "bell": -2.0, "hurt": -4.0, "slam": -5.0}
const GAP := {"pickup": 70, "hit1": 60, "hit2": 70, "fire": 90, "zap": 90, "boom": 80, "ice": 120}

var streams := {}
var last := {}
var voices: Array = []
var turn := 0
var tunes := {}
var tune := ""
var sound_level := 0.8
var music_level := 0.5

func _ready() -> void:
	for id in NAMES:
		streams[id] = load(DIR % id)
	for i in 16:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	for id in ["music_night", "music_boss"]:
		var p := AudioStreamPlayer.new()
		p.stream = load(DIR % id)
		p.stream.loop = true
		p.volume_db = -60.0
		add_child(p)
		tunes[id] = p

func play(id: String) -> void:
	var now := Time.get_ticks_msec()
	if sound_level <= 0.0 or now - last.get(id, -999) < GAP.get(id, 45):
		return
	last[id] = now
	var v: AudioStreamPlayer = voices[turn]
	turn = (turn + 1) % voices.size()
	v.stream = streams[id]
	v.volume_db = VOLUME.get(id, -8.0) + linear_to_db(sound_level)
	v.pitch_scale = 1.0 if id in ["level", "win", "lose", "bell"] else randf_range(0.92, 1.08)
	v.play()

func music(id: String) -> void:
	tune = id
	if not tunes[id].playing:
		tunes[id].play()

func _process(dt: float) -> void:
	for id in tunes:
		var p: AudioStreamPlayer = tunes[id]
		var goal := linear_to_db(maxf(0.001, music_level)) - 6.0 if id == tune else -60.0
		p.volume_db = move_toward(p.volume_db, goal, dt * 40.0)
		if id != tune and p.playing and p.volume_db <= -59.0:
			p.stop()
