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
		a.setup(row[i][0], row[i][1], 0.02, row[i][2] if row[i].size() > 2 else {})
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
	# Everything that can be worn: first each piece by itself on heroes of different build, then whole outfits.
	var outfit = main.view.Actor.Outfit
	var stand := func(a): a.step(0.4, false, false, false)
	var who := ["reaver", "dancer", "sage", "crier", "witch", "monk", "oath"]
	for place in outfit.PLACES + ["weapon"]:
		var ids: Array = main.Data.UNIQUES.keys().filter(func(id): return main.Data.UNIQUES[id].slot == place)
		var rows: Array = ids.map(func(id): return [{place: id}, {}, main.Data.UNIQUES[id].get("type", "sword")])
		var bases: Array = main.Loot.BASES.keys().filter(func(id): return main.Loot.BASES[id].slot == place)
		for i in bases.size():
			rows.append([{place: "#1"}, {"#1": {"base": bases[i], "kind": i % 5}}, main.Loot.BASES[bases[i]].get("type", "sword")])
		for page in ceili(rows.size() / 7.0):
			var row := []
			for i in range(page * 7, mini(rows.size(), page * 7 + 7)):
				row.append([who[i % 7], rows[i][2], outfit.of(rows[i][0], rows[i][1], rows[i][2])])
			await _line_up(row, "32-%s-%d" % [place, page], stand)
	var whole := []
	for i in 7:
		var gear := {}
		for place in outfit.PLACES + ["weapon"]:
			var ids: Array = main.Data.UNIQUES.keys().filter(func(id): return main.Data.UNIQUES[id].slot == place)
			gear[place] = ids[(i * 3 + 1) % ids.size()]
		whole.append([who[i], main.Data.UNIQUES[gear.weapon].type, outfit.of(gear, {}, "")])
	await _line_up(whole, "33-dressed-stand", stand)
	await _line_up(whole, "33-dressed-run", func(a):
		for i in 20:
			a.step(0.031, true, false, false))
	await _line_up(whole, "33-dressed-back", func(a):
		a.rotation.y += PI
		a.step(0.4, false, false, false))
	var bagged := []
	for i in 5:
		var bag := {}
		var gear := {}
		for place in outfit.PLACES + ["weapon"]:
			var fit: Array = main.Loot.BASES.keys().filter(func(id): return main.Loot.BASES[id].slot == place)
			bag["#" + place] = {"base": fit[i % fit.size()], "kind": i}
			gear[place] = "#" + place
		var kind: String = main.Loot.BASES[bag["#weapon"].base].type
		bagged.append([who[i], kind, outfit.of(gear, bag, kind)])
	await _line_up(bagged, "33-rarities", stand)
	quit()
