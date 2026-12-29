extends SceneTree
## Pictures of every map: its ground plan, the road, a miniboss and each new boss. Usage: -s tests/maps.gd -- <map> <map> ...

const Bot = preload("res://tests/bot.gd")
const Trials = preload("res://scripts/trials.gd")
var main

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	main = load("res://main.tscn").instantiate()
	main.autoplay = false
	root.add_child(main)
	_run()

func _snap(shot: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s.png" % shot)
	print("SHOT ", shot)
	if shot.begins_with("map-"):
		print("LOAD %-24s %7d triangles, %3d draw calls, %3d enemies" % [shot, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), main.sim.enemies.size()])

func check(what: String, ok: bool) -> void:
	print("CLICK %s: %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		printerr("SCRIPT ERROR: UI check failed: ", what)

func _until(done: Callable) -> void:
	var n := 0
	while not done.call() and main.sim.state in ["run", "levelup"] and n < 60 * 300:
		main.sim.hp = main.sim.max_hp
		Bot.play(main.sim, 1.0 / 60.0)
		main.view.advance(1.0 / 60.0)
		n += 1

## The whole plan from above: the way, obstacles, minibosses, chests and the boss.
func _plan(land, sim, shot: String) -> void:
	var img := Image.create(land.w * 8, land.h * 8, false, Image.FORMAT_RGB8)
	for n in land.w * land.h:
		if land.open[n] == 1:
			img.fill_rect(Rect2i(n % land.w * 8, n / land.w * 8, 8, 8), Color(0.35, 0.36, 0.42))
	for n in land.route:
		img.fill_rect(Rect2i(n % land.w * 8 + 3, n / land.w * 8 + 3, 2, 2), Color(0.95, 0.75, 0.4))
	var dot := func(p: Vector2, r: int, c: Color) -> void:
		img.fill_rect(Rect2i(Vector2i((p - land.base) / land.CELL * 8.0) - Vector2i(r, r), Vector2i(r, r) * 2), c)
	for s in land.solids:
		dot.call(s[0], maxi(1, int(s[1] / 10.0)), Color(1.0, 0.6, 0.2) if s[2] == "lamp" else Color(0.1, 0.1, 0.12))
	for p in sim.prizes:
		dot.call(p.pos, 6, Color(0.3, 0.9, 0.7))
	for g in sim.guards:
		dot.call(g[0], 7, Color(0.8, 0.3, 0.9))
	dot.call(Vector2.ZERO, 7, Color.WHITE)
	dot.call(land.goal, 10, Color(0.9, 0.2, 0.15))
	img.save_png("res://shots/%s.png" % shot)

func _run() -> void:
	for i in 4:
		await process_frame
	main.view.wild.at_once = true
	var heroes := ["reaver", "dancer", "monk", "sniper", "sage", "oath", "binder"]
	for id in OS.get_cmdline_user_args():
		main.map_id = id
		main.hero = heroes[main.Data.MAPS.keys().find(id) % 7]
		main.start(1, 11)
		var sim = main.sim
		if not sim.duel:
			for s in [11, 12]:
				var other = main.Sim.new(1, s, main.hero, {}, [], id)
				_plan(other.land, other, "plan-%s-%d" % [id, s])
			_until(func(): return sim.time > 1.0)
			await _snap("map-%s-1" % id)
			_until(func(): return sim.boss != null or sim.state == "run" and sim.land.progress(sim.pos) > 0.3 and sim.enemies.size() > 8 and sim.chief() == null)
			await _snap("map-%s-2" % id)
			_until(func(): return sim.boss != null or sim.state == "run" and sim.chief() != null and sim.chief().pos.distance_to(sim.pos) < 240.0)
			check("%s: a miniboss holds a seal" % id, sim.chief() != null and sim.seals > 0)
			await _snap("map-%s-3-guard" % id)
			_until(func(): return sim.boss != null or sim.state == "run" and sim.land.progress(sim.pos) > 0.6 and sim.enemies.size() > 8 and sim.chief() == null)
			await _snap("map-%s-4" % id)
		_until(func(): return sim.boss != null and sim.boss.age > 2.6)
		check("%s: the boss is reached" % id, sim.boss != null)
		if sim.boss == null:
			continue
		sim.boss.max_hp *= 12.0
		sim.boss.hp = sim.boss.max_hp
		for move in sim.boss.info.moves:
			if move in ["spiral", "walls", "quakes", "rain", "pools", "hounds"]:
				_until(func(): return sim.state == "run" and sim.boss.last == move and sim.boss.since > 0.9)
				check("%s: %s is used" % [id, move], sim.boss != null and sim.boss.last == move)
				await _snap("boss-%s-%s" % [sim.boss.id, move])
		# Normal life again, but no trial that comes by itself.
		sim.boss.max_hp /= 12.0
		sim.boss.tried = 9
		for kind in sim.boss.info.trials:
			sim.boss.hp = sim.boss.max_hp
			_until(func(): return sim.state == "run" and sim.trial.is_empty() and sim.boss.mode == "idle")
			sim.trial = Trials.make(kind)
			# A strong hero can break the stake before the picture is taken, so it is tougher until then.
			var stakes := []
			if kind == "tether":
				_until(func(): return sim.trial.is_empty() or sim.trial.t > 0.0)
				stakes = sim.enemies.filter(func(e): return e.prop != "")
				for e in stakes:
					e.hp *= 20.0
			# Just before the first blast, or in the middle of what has no blast.
			_until(func(): return sim.trial.is_empty() or sim.state == "run" and (sim.trial.t > 1.2 and sim.trial.show <= 0.0 and sim.trial.wait < 0.5 if kind in Trials.ROUNDS else sim.trial.t > (0.9 if kind in ["stars", "tether", "anchors"] else 3.6)))
			check("%s: trial %s runs" % [id, kind], sim.trial.get("kind", "") == kind)
			await _snap("trial-%s-%s" % [sim.boss.id, kind])
			for e in stakes:
				print("TETHER %s: %.1f stakes of damage in %.1f s" % [id, 20.0 - e.hp / e.max_hp, sim.trial.get("t", 0.0)])
				e.hp = minf(e.hp, e.max_hp)
			_until(func(): return sim.trial.is_empty())
			check("%s: trial %s ends" % [id, kind], sim.trial.is_empty())
		await _snap("trial-%s-over" % sim.boss.id)
	quit()
