extends SceneTree
## Pictures of the graphics settings: the graveyard and the new effects, low beside high.

const Bot = preload("res://tests/bot.gd")
const FIGHTS := {
	"fireball": ["sage", {"weapon": "fire", "main": "fireball", "supports": ["multi", "wider", "ignite", "swift"], "move": "blink"}],
	"cleave": ["reaver", {"weapon": "axe", "main": "cleave", "supports": ["wider", "leech", "heavy", "crits"], "move": "leap"}],
	"flicker": ["dancer", {"weapon": "sword", "main": "flicker", "supports": ["echo", "wider", "swift", "crits"], "move": "dash"}],
	"orb": ["binder", {"main": "orb", "supports": ["multi", "frost", "swift", "wider"], "move": "blink"}],
	"tempest": ["sniper", {"main": "tempest", "supports": ["wider", "shock", "conduct", "swift"], "move": "roll"}],
}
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

func _step() -> void:
	main.sim.hp = main.sim.max_hp
	Bot.play(main.sim, 1.0 / 60.0)
	main.view.advance(1.0 / 60.0)

func _until(done: Callable, most := 60 * 90) -> void:
	var n := 0
	while not done.call() and n < most:
		_step()
		n += 1

func _run() -> void:
	for i in 4:
		await process_frame
	main.view.wild.at_once = true
	for how in [2, 1, 0]:
		main.looks = how
		main.view.apply_looks()
		var tag: String = ["low", "medium", "high"][how]
		main.hero = "binder"
		main.hud.show_title()
		await _snap("20-title-%s" % tag)
		if how == 1:
			continue
		for id in FIGHTS:
			main.hero = FIGHTS[id][0]
			main.builds[main.hero] = main._checked(main.hero, FIGHTS[id][1])
			main.map_id = "graveyard"
			main.start(1, 5)
			var sim = main.sim
			_until(func(): return sim.state == "run" and sim.time > 22.0 and sim.enemies.size() > 10 and sim.attack_age < 0.1)
			for shot in 3:
				for i in (8 if shot > 0 else 5):
					_step()
				await _snap("21-%s-%s-%d" % [id, tag, shot + 1])
	main.looks = 2
	main.view.apply_looks()
	main.hero = "oath"
	main.map_id = "graveyard"
	main.start(1, 11)
	# Each effect alone, at three ages.
	for age in [0.06, 0.16, 0.32]:
		main.start(1, 9)
		var stage = main.sim
		for i in 6:
			main.view.advance(1.0 / 60.0)
		for row in [["fire", Vector2(-330, -120), 150.0], ["frost", Vector2(-60, -190), 130.0], ["shock", Vector2(230, -140), 120.0], ["slash", Vector2(0, 0), 160.0], ["spin", Vector2(300, 120), 160.0], ["fire", Vector2(-330, 130), 80.0]]:
			stage._fx(row[0], row[1], row[2], 0.45, 0.6)
		for i in int(age * 60.0):
			main.view.advance(1.0 / 60.0)
			for f in stage.fx:
				f.t += 1.0 / 60.0
		await _snap("23-stage-%d" % int(age * 100))
	main.start(1, 11)
	for part in [0.02, 0.3, 0.6]:
		_until(func(): return main.sim.state == "run" and main.sim.land.progress(main.sim.pos) > part, 60 * 200)
		await _snap("22-graveyard-%d" % int(part * 100))
	_until(func(): return main.sim.boss != null and main.sim.boss.age > 3.0 and main.sim.telegraphs.size() > 0, 60 * 300)
	await _snap("22-graveyard-boss")
	quit()
