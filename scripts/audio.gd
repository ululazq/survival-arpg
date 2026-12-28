extends Node
## Plays sounds by name. Repeats of one sound are spaced out so a crowd does not turn into noise,
## a limiter keeps big fights from clipping, and the music ducks under heavy blows.

const DIR := "res://assets/sounds/%s.ogg"
const NAMES := ["swing1", "swing2", "axe", "punch", "bow", "hit1", "hit2", "crit", "bone1", "bone2", "bone3", "ice", "dash", "slam", "quake", "bell", "cast", "blast",
	"hurt", "tap", "open", "equip", "loot", "block", "fire", "boom", "zap", "star", "blink", "ward", "rage", "raise", "pickup", "level", "win", "lose"]
const VOLUME := {"swing1": -10.0, "swing2": -11.0, "axe": -7.0, "punch": -8.0, "bow": -6.0, "hit1": -8.0, "hit2": -10.0, "crit": -5.0, "bone1": -6.0, "bone2": -5.0,
	"bone3": -6.0, "pickup": -19.0, "fire": -12.0, "blast": -12.0, "zap": -12.0, "cast": -11.0, "tap": -4.0, "boom": -3.0, "bell": 0.0, "hurt": -4.0, "slam": -1.0,
	"quake": -2.0, "star": -4.0, "ice": -1.0, "block": 0.0, "level": -5.0, "win": -2.0, "lose": -2.0, "open": 0.0, "loot": 0.0}
const GAP := {"pickup": 70, "hit1": 70, "hit2": 65, "crit": 90, "fire": 90, "blast": 80, "zap": 90, "boom": 90, "ice": 120, "swing2": 110, "raise": 200, "quake": 150, "cast": 120}
const HEAVY := ["boom", "slam", "quake", "star", "bell", "hurt"]
const TUNES := {"music_night": -4.0, "music_fight": -4.0, "music_hunt": -3.5, "music_boss": -4.0, "music_king": -4.0}

var streams := {}
var last := {}
var voices: Array = []
var turn := 0
var tunes := {}
var tune := ""
var duck := 0.0
var sound_level := 0.8
var music_level := 0.6

func _ready() -> void:
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -0.8
	limit.pre_gain_db = 2.0
	AudioServer.add_bus_effect(0, limit)
	for id in NAMES:
		streams[id] = load(DIR % id)
	for i in 20:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	for id in TUNES:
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
	if id in HEAVY:
		duck = 5.0
	# Take a free voice first, so a long boom is not cut off by footfalls of small hits.
	for i in voices.size():
		turn = (turn + 1) % voices.size()
		if not voices[turn].playing:
			break
	var v: AudioStreamPlayer = voices[turn]
	v.stream = streams[id]
	v.volume_db = VOLUME.get(id, -8.0) + linear_to_db(sound_level)
	v.pitch_scale = 1.0 if id in ["level", "win", "lose", "bell"] else randf_range(0.9, 1.1)
	v.play()

func music(id: String) -> void:
	tune = id
	if not tunes[id].playing:
		tunes[id].play()

func _process(dt: float) -> void:
	duck = move_toward(duck, 0.0, dt * 14.0)
	for id in tunes:
		var p: AudioStreamPlayer = tunes[id]
		if id == tune:
			var goal: float = linear_to_db(maxf(0.001, music_level)) + TUNES[id]
			# Fight music comes in at once, and ducking has to be instant as well.
			p.volume_db = move_toward(p.volume_db, goal, dt * 160.0) if p.volume_db < goal - 8.0 else goal - duck
		else:
			p.volume_db = move_toward(p.volume_db, -60.0, dt * 45.0)
			if p.playing and p.volume_db <= -59.0:
				p.stop()
