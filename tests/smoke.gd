extends SceneTree
## Bot runs for one hero: godot --headless --path . -s tests/smoke.gd -- <hero> <map>

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Main = preload("res://scripts/main.gd")
const Sim = preload("res://scripts/sim.gd")
const Bot = preload("res://tests/bot.gd")

var dice := RandomNumberGenerator.new()

func _any(list: Array):
	return list[dice.randi() % list.size()]

func _some(list: Array, n: int) -> Array:
	var out := []
	for i in n:
		out.append(list.pop_at(dice.randi() % list.size()))
	return out

func _init() -> void:
	var hero: String = OS.get_cmdline_user_args()[0]
	var place: String = OS.get_cmdline_user_args()[1]
	var items: Array = Data.UNIQUES.keys()
	var bosses := 0
	var fails := 0
	dice.seed = hash(hero)
	for map_level in [1, 5]:
		for s in range(1, 9):
			# Odd seeds play the default build, even seeds a random one with two uniques.
			var free: bool = s % 2 == 0
			var gear: Array = _some(items.duplicate(), 2) if free else []
			var h: Dictionary = Data.HEROES[hero]
			var b: Dictionary = h.build.duplicate(true)
			b.tree = []
			if free:
				b.weapon = _any(Data.WEAPONS.keys())
				b.main = _any(Data.mains().keys())
				b.move = _any(Data.MOVES)
				b.second = _any(Data.seconds(b.main).keys())
				b.passives = _some(Data.PASSIVES.keys(), 2)
				# Like a person, pick supports that work with the main skill.
				b.supports = _some(Data.SUPPORTS.keys().filter(func(id): return Data.works(id, b.main, [])), 4)
			while b.tree.size() < (3 if map_level == 1 else 14):
				var open: Array = Passives.nodes.keys().filter(func(id): return Passives.can_take(b.tree, h.sector, id))
				b.tree.append(open[dice.randi() % open.size()])
			if not Passives.valid(b.tree, h.sector):
				printerr("SCRIPT ERROR: broken tree ", b.tree)
			var sim = Sim.new(map_level, s, hero, b, gear, place)
			var most := 0
			var slow := 0
			var steps := 0
			while sim.state in ["run", "levelup"] and steps < 60 * 420:
				var t0 := Time.get_ticks_usec()
				Bot.play(sim, 1.0 / 60.0)
				slow = maxi(slow, Time.get_ticks_usec() - t0)
				most = maxi(most, sim.enemies.size())
				steps += 1
			bosses += int(sim.boss != null)
			fails += int(not sim.state in ["won", "dead"])
			print("%-13s map %d %s %-4s t=%.0f hp=%.0f lv=%d kills=%d boss=%.0f%% peak=%d slowest=%.1fms" % [
				hero + ("@abbey" if place == "abbey" else ""), map_level, ("free " if free else "base ") + b.weapon + "/" + b.main + " [" + "+".join(b.supports) + "] " + b.move + "+" + b.second + " " + "+".join(b.passives) + " " + "+".join(gear) + " " + "".join(Passives.keystones(b.tree)), sim.state, sim.time, sim.hp, sim.level, sim.kills,
				100.0 * sim.boss.hp / sim.boss.max_hp if sim.boss else -1.0, most, slow / 1000.0])
	if Main.points_for(499) != 0 or Main.points_for(500) != 1 or Main.points_for(1100) != 2 or Main.reward(100, true, 1) != 900:
		printerr("SCRIPT ERROR: XP or point maths changed")
	if hero == "reaver" and place == "graveyard":
		_check_old_builds()
	print("SMOKE " + hero + " reached_boss=%d unfinished=%d" % [bosses, fails])
	quit(0 if bosses > 0 and fails == 0 else 1)

## Builds saved by v0.4 must load with their skills kept, and every support must be usable by some main skill.
func _check_old_builds() -> void:
	var m = Main.new()
	var b: Dictionary = m._checked("sniper", {"attack": "bow", "skills": ["roll", "storm", "snare"], "passives": ["venom", "wisp"], "tree": []})
	if b.weapon != "bow" or b.main != "barrage" or b.move != "roll" or b.second != "storm" or b.passives != ["venom", "wisp"] or b.supports.size() != 4:
		printerr("SCRIPT ERROR: old build not converted ", b)
	b = m._checked("sage", {"attack": "gone", "skills": ["meteor", "nova", "star"], "main": "meteor", "second": "meteor"})
	if b.main != "meteor" or b.second == "meteor" or not b.move in Data.MOVES:
		printerr("SCRIPT ERROR: broken build not repaired ", b)
	m.free()
	for id in Data.SUPPORTS:
		if not Data.mains().keys().any(func(k): return Data.works(id, k, [])):
			printerr("SCRIPT ERROR: support fits nothing: ", id)
	if not Data.works("faster", "cleave", ["spirit"]) or Data.works("faster", "cleave", []):
		printerr("SCRIPT ERROR: Spirit Blade should open projectile supports")
	# Every item must be found on exactly one map.
	for id in Data.UNIQUES:
		if Data.MAPS.values().filter(func(p): return id in p.drops).size() != 1:
			printerr("SCRIPT ERROR: item without one home: ", id)
	b = m._checked("oath", {"main": "axe", "supports": ["spirit", "heavy", "frost", "onhurt"], "move": "dash", "second": "ward", "passives": ["stone", "crown"], "tree": []})
	if b.weapon != "axe" or b.main != "cleave" or b.supports[0] != "spirit":
		printerr("SCRIPT ERROR: v0.6 build not converted ", b)
	for id in Passives.nodes:
		if Passives.nodes[id].kind != "start" and not ResourceLoader.exists("res://assets/icons/%s.svg" % Passives.icon(id)):
			printerr("SCRIPT ERROR: no icon for node ", id)
	# Each trigger has to cast the second skill during a run.
	for t in Data.SUPPORTS.keys().filter(func(id): return Data.SUPPORTS[id].has("trigger")):
		var sim = Sim.new(1, 3, "reaver", {"main": "cleave", "supports": [t, "heavy", "swift", "crits"], "move": "dash", "second": "nova", "tree": []}, [])
		var casts := 0
		for i in 60 * 90:
			if sim.state == "levelup":
				sim.pick(0)
			var before: float = sim.trigger_t
			if t == "onmove":
				sim.use("dash")
			sim.hp = sim.max_hp
			sim.sounds.clear()
			sim.step(1.0 / 60.0, Vector2.from_angle(i / 200.0))
			casts += int(sim.trigger_t > before)
		print("TRIGGER %s cast %d times in 90 s" % [t, casts])
		if casts == 0:
			printerr("SCRIPT ERROR: trigger never fired: ", t)
