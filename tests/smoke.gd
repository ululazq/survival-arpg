extends SceneTree

const Sim = preload("res://scripts/sim.gd")
const Bot = preload("res://tests/bot.gd")

func _init() -> void:
	var bosses := 0
	var fails := 0
	for map_level in [1, 3]:
		for s in range(1, 7):
			var sim = Sim.new(map_level, s)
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
			print("map %d seed %d: %s t=%.0f hp=%.0f lv=%d kills=%d boss=%.0f%% peak=%d slowest=%.1fms" % [
				map_level, s, sim.state, sim.time, sim.hp, sim.level, sim.kills,
				100.0 * sim.boss.hp / sim.boss.max_hp if sim.boss else -1.0, most, slow / 1000.0])
	print("SMOKE reached_boss=%d unfinished=%d" % [bosses, fails])
	quit(0 if bosses > 0 and fails == 0 else 1)
