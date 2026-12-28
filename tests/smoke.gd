extends SceneTree
## Bot runs for one hero: godot --headless --path . -s tests/smoke.gd -- <hero>

const Data = preload("res://scripts/data.gd")
const Sim = preload("res://scripts/sim.gd")
const Bot = preload("res://tests/bot.gd")

func _init() -> void:
	var hero: String = OS.get_cmdline_user_args()[0]
	var items: Array = Data.UNIQUES.keys()
	var bosses := 0
	var fails := 0
	for map_level in [1, 3]:
		for s in range(1, 9):
			# Odd seeds play bare, even seeds walk through every unique in pairs.
			var gear: Array = [] if s % 2 == 1 else [items[s - 2], items[s - 1]]
			var sim = Sim.new(map_level, s, hero, gear)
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
			print("%-9s map %d %-18s %-4s t=%.0f hp=%.0f lv=%d kills=%d boss=%.0f%% peak=%d slowest=%.1fms" % [
				hero, map_level, "+".join(gear), sim.state, sim.time, sim.hp, sim.level, sim.kills,
				100.0 * sim.boss.hp / sim.boss.max_hp if sim.boss else -1.0, most, slow / 1000.0])
	print("SMOKE " + hero + " reached_boss=%d unfinished=%d" % [bosses, fails])
	quit(0 if bosses > 0 and fails == 0 else 1)
