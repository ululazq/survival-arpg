extends SceneTree
## Bot runs for one hero: godot --headless --path . -s tests/smoke.gd -- <hero>

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Main = preload("res://scripts/main.gd")
const Sim = preload("res://scripts/sim.gd")
const Bot = preload("res://tests/bot.gd")

func _init() -> void:
	var hero: String = OS.get_cmdline_user_args()[0]
	var items: Array = Data.UNIQUES.keys()
	var bosses := 0
	var fails := 0
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(hero)
	for map_level in [1, 5]:
		for s in range(1, 7):
			# Odd seeds play the default build, even seeds a random one with two uniques.
			var free: bool = s % 2 == 0
			var gear: Array = [items[dice.randi() % 4], items[4 + dice.randi() % 5]] if free else []
			var h: Dictionary = Data.HEROES[hero]
			var b := {"attack": h.attack, "skills": h.skills.duplicate(), "tree": [], "passives": h.passives.duplicate()}
			if free:
				b.attack = Data.ATTACKS.keys()[dice.randi() % 5]
				var pool: Array = Data.SKILLS.keys()
				var auras: Array = Data.PASSIVES.keys()
				b.passives = [auras.pop_at(dice.randi() % auras.size()), auras[dice.randi() % (auras.size() - 1)]]
				b.skills = []
				for i in 3:
					b.skills.append(pool.pop_at(dice.randi() % pool.size()))
			while b.tree.size() < (3 if map_level == 1 else 14):
				var open: Array = Passives.nodes.keys().filter(func(id): return Passives.can_take(b.tree, h.sector, id))
				b.tree.append(open[dice.randi() % open.size()])
			if not Passives.valid(b.tree, h.sector):
				printerr("SCRIPT ERROR: broken tree ", b.tree)
			var sim = Sim.new(map_level, s, hero, b, gear)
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
			print("%-9s map %d %s %-4s t=%.0f hp=%.0f lv=%d kills=%d boss=%.0f%% peak=%d slowest=%.1fms" % [
				hero, map_level, ("free " if free else "base ") + b.attack + " " + "+".join(b.skills) + " " + "+".join(b.passives) + " " + "+".join(gear) + " " + "".join(Passives.keystones(b.tree)), sim.state, sim.time, sim.hp, sim.level, sim.kills,
				100.0 * sim.boss.hp / sim.boss.max_hp if sim.boss else -1.0, most, slow / 1000.0])
	if Main.points_for(499) != 0 or Main.points_for(500) != 1 or Main.points_for(1100) != 2 or Main.reward(100, true, 1) != 900:
		printerr("SCRIPT ERROR: XP or point maths changed")
	print("SMOKE " + hero + " reached_boss=%d unfinished=%d" % [bosses, fails])
	quit(0 if bosses > 0 and fails == 0 else 1)
