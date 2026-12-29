extends SceneTree
## Pictures of the props the game builds itself, and a short walk through every map. No checks, only for looking.

const Models = preload("res://scripts/models.gd")
const Bot = preload("res://tests/bot.gd")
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

func _run() -> void:
	for i in 4:
		await process_frame
	main.view.wild.at_once = true
	var part := OS.get_cmdline_user_args()
	if "sheet" in part:
		main.hud.visible = false
		var view = main.view
		var ids: Array = Models.GOTHIC.slice(13)
		main.map_id = "pit"
		main.start(1, 3)
		view.advance(1.0 / 60.0)
		for page in ceili(ids.size() / 15.0):
			view.props.clear()
			for i in ids.slice(page * 15, page * 15 + 15).size():
				var id: String = ids[page * 15 + i]
				var box: AABB = load(Models.DIR + "prop_%s.res" % id).get_aabb()
				var k := 2.4 / maxf(maxf(box.size.x, box.size.y), 1.0)
				view._put(id, view.focus + Vector3(-7.6 + 3.8 * (i % 5), 0, -4.5 + 4.2 * (i / 5)), 0.35, Vector3.ONE * k)
			view.advance(0.0)
			await _snap("30-props-%d" % (page + 1))
		quit()
		return
	for id in part:
		main.map_id = id
		main.hero = "oath"
		main.start(1, 11)
		var sim = main.sim
		for k in ([0.02, 0.35, 0.65] if not sim.duel else [0.0]):
			var n := 0
			# Straight to the place, then a short fight there.
			sim.pos = sim.land.on_route(k)
			while n < 60 * (3 if k < 0.1 else 5):
				sim.hp = sim.max_hp
				Bot.play(sim, 1.0 / 60.0)
				main.view.advance(1.0 / 60.0)
				n += 1
			await _snap("31-%s-%d" % [id, int(k * 100)])
			print("LOAD %-12s %.2f: %d triangles, %d draw calls, %d enemies" % [id, k, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), sim.enemies.size()])
	quit()
