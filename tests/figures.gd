extends SceneTree
## Pictures of every hero from near, standing, running and striking, and of the bosses and the horde.

var main

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	main = load("res://main.tscn").instantiate()
	main.autoplay = false
	main.saving = false
	root.add_child(main)
	_run()

func _snap(shot: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/%s.png" % shot)
	print("SHOT ", shot)

func _line_up(row: Array, shot: String, pose: Callable) -> void:
	var made := []
	for i in row.size():
		var a = main.view.Actor.new()
		main.view.add_child(a)
		a.setup(row[i][0], row[i][1])
		a.scale = Vector3.ONE * 0.95
		a.position = Vector3((i - (row.size() - 1) / 2.0) * (1.2 if row.size() > 6 else 1.7) + (0.0 if row.size() > 6 else 2.0), 0, 0.6)
		a.rotation.y = 0.35 if i < row.size() / 2 else -0.35
		pose.call(a)
		made.append(a)
	await _snap(shot)
	for a in made:
		a.free()

func _run() -> void:
	for i in 4:
		await process_frame
	var hold := {"reaver": "axe", "dancer": "sword", "monk": "fists", "sniper": "bow", "sage": "fire", "oath": "sword", "binder": "fire",
		"witch": "fire", "crow": "sword", "alchemist": "fire", "anchorite": "axe", "crier": "axe"}
	main.hud.show_title()
	await _snap("30-title")
	main.hud.show_heroes()
	await _snap("30-heroes")
	main.hud.hide()
	main.view.hero_node.visible = false
	var all := hold.keys().map(func(id): return [id, hold[id]])
	for page in 2:
		var heroes: Array = all.slice(0, 7) if page == 0 else all.slice(7)
		await _line_up(heroes, "31-heroes-stand-%d" % page, func(a): a.step(0.4, false, false, false))
		await _line_up(heroes, "31-heroes-run-%d" % page, func(a):
			for i in 20:
				a.step(0.031, true, false, false))
		await _line_up(heroes, "31-heroes-strike-%d" % page, func(a):
			a.act(a.clip("2H_Melee_Attack_Chop", 0.2, 0.75), 0.6)
			for i in 9:
				a.step(0.03, false, false, false))
		await _line_up(heroes, "31-heroes-back-%d" % page, func(a):
			a.rotation.y += PI
			a.step(0.4, false, false, false))
	await _line_up(["plague", "penitent", "cantor", "flagellant", "brute"].map(func(id): return [id, "hatchet"]), "31-enemies", func(a): a.step(0.4, false, false, false))
	await _line_up(main.view.Models.DEAD.map(func(id): return [id, "hatchet"]), "31-dead", func(a): a.step(0.4, false, false, false))
	quit()
