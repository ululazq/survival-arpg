extends SceneTree
## Saves screenshots of each screen: godot --path . -s tests/shots.gd

const Bot = preload("res://tests/bot.gd")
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

func _until(done: Callable) -> void:
	var n := 0
	while not done.call() and n < 60 * 400:
		main.sim.hp = main.sim.max_hp
		Bot.play(main.sim, 1.0 / 60.0)
		n += 1

func _run() -> void:
	await _snap("1-title")
	var want: Vector2 = main.hud.get_viewport_rect().size
	if main.hud.size != want or main.hud.panel.size != want:
		printerr("SCRIPT ERROR: HUD is %s, screen is %s" % [main.hud.size, want])
	main.owned = ["glass", "coil", "oath", "still", "lantern"]
	main.equipped = ["coil", "lantern"]
	main.hud.show_items()
	await _snap("1b-items")
	main.start(1, 3)
	var sim = main.sim
	_until(func(): return sim.state == "levelup")
	main.state_changed()
	for i in 30:
		await process_frame
	await _snap("2-levelup")
	main.hud.begin()
	_until(func(): return sim.time > 140.0 and sim.cyclone_t > 1.0 and sim.state == "run")
	await _snap("3-horde")
	_until(func(): return sim.boss != null and sim.telegraphs.any(func(g): return g.wait <= 0.0 and g.t < 0.4))
	await _snap("4-boss")
	_until(func(): return sim.state == "won")
	main.dropped = "breath"
	main.hud.show_end()
	await _snap("5-end")
	for id in ["mage", "ranger", "berserker"]:
		main.hero = id
		main.start(1, 5)
		var other = main.sim
		_until(func(): return other.time > 130.0 and other.state == "run" and other.attack_age < 0.12 and other.cooldown[other.hero.skills[2]] > 7.0)
		await _snap("6-" + id)
	quit()
