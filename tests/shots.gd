extends SceneTree
## Walks through every screen by pressing its real buttons, checks what each press does, and saves screenshots.

const Bot = preload("res://tests/bot.gd")
var main
var pressed := 0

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

func check(what: String, ok: bool) -> void:
	print("CLICK %s: %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		printerr("SCRIPT ERROR: UI check failed: ", what)

## Texts of a button and everything inside it.
func _says(b: Button) -> String:
	var out := b.text + b.tooltip_text
	for l in b.find_children("*", "Label", true, false):
		out += " " + l.text
	return out

func press(text: String) -> void:
	await process_frame
	for b in main.hud.panel.find_children("*", "Button", true, false):
		if (_says(b).contains(text) if text.length() > 1 else b.text == text) and not b.disabled:
			pressed += 1
			b.pressed.emit()
			await process_frame
			return
	check("find button '%s'" % text, false)

func key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev)
		await process_frame

func shows(text: String) -> bool:
	if main.hud.panel == null:
		return false
	return main.hud.panel.find_children("*", "Label", true, false).any(func(l): return l.text.contains(text))

## Every visible control must stay on the screen and be big enough to tap.
func fits(where: String) -> void:
	for i in 3:
		await process_frame
	var area := Rect2(Vector2.ZERO, main.hud.size).grow(1.0)
	for c in main.hud.panel.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree():
			continue
		var box: Rect2 = c.get_global_rect()
		if (c is Button or c is Label) and not area.encloses(box):
			check("%s: '%s' fits the screen %s" % [where, _says(c) if c is Button else c.text, box], false)
		if (c is Button or c is HSlider) and (box.size.x < 87.9 or box.size.y < 87.9):
			check("%s: '%s' is big enough to tap" % [where, _says(c) if c is Button else "slider"], false)
		if c is Button:
			for l in c.find_children("*", "Label", true, false):
				if not box.grow(1.0).encloses(l.get_global_rect()):
					check("%s: text '%s' stays inside its button" % [where, l.text], false)
	check(where + " layout", true)

func _until(done: Callable) -> void:
	var n := 0
	while not done.call() and n < 60 * 400:
		main.sim.hp = main.sim.max_hp
		Bot.play(main.sim, 1.0 / 60.0)
		main.view.advance(1.0 / 60.0)
		n += 1

func _run() -> void:
	var data = main.Data
	await fits("title")
	check("HUD fills the screen", main.hud.size == main.hud.get_viewport_rect().size)
	await press("Gravebinder")
	check("hero button picks the hero", main.hero == "binder" and shows("Gravebinder"))
	await _snap("1-title")
	var before: Control = root.gui_get_focus_owner()
	await key(KEY_TAB)
	check("Tab moves the focus", root.gui_get_focus_owner() != null and root.gui_get_focus_owner() != before)
	for b in main.hud.panel.find_children("*", "Button", true, false):
		if b.text == "Items":
			b.grab_focus()
	await key(KEY_ENTER)
	check("Enter presses the focused button", shows("No items yet"))
	await key(KEY_ESCAPE)
	check("Escape goes back", shows("Gravebinder") and not shows("No items yet"))
	main.build().skills = ["chain", "blades", "nova"]
	main.hud.show_title()
	await fits("title with long names")
	main.build().skills = ["skeletons", "golem", "blink"]
	main.hud.show_title()
	await press("Items")
	check("Items opens with an empty message", shows("No items yet"))
	await press("Back")
	await press("Settings")
	await fits("settings")
	var sliders: Array = main.hud.panel.find_children("*", "HSlider", true, false)
	sliders[0].value = 0.3
	check("sound slider changes the volume", is_equal_approx(main.audio.sound_level, 0.3))
	sliders[1].value = 0.0
	check("music slider changes the volume", is_equal_approx(main.audio.music_level, 0.0))
	await press("Off")
	check("less motion turns on", main.calm)
	await _snap("2-settings")
	await press("On")
	check("less motion turns off", not main.calm)
	main.hud.go_back()
	check("back button leaves settings", shows("Gravebinder"))
	main.xp = 15000
	main.unlocked = 3
	main.owned = data.UNIQUES.keys()
	await press("Raise Dead")
	await fits("skills")
	await press("Meteor")
	check("picking a skill equips it", main.build().skills[0] == "meteor")
	await _snap("3-skills")
	await press("Raise Dead")
	await press("Passive 1")
	await press("Storm Crown")
	check("picking a passive equips it", main.build().passives[0] == "crown")
	await fits("passives")
	await _snap("3b-passives")
	await press("Passive 1")
	await press("Open Grave")
	await press("Attack")
	await press("Fists")
	check("picking an attack equips it", main.build().attack == "fists")
	await press("Fire Staff")
	await press("Back")
	await press("Tree")
	await fits("tree")
	var tree: Control = main.hud.panel.find_children("*", "Control", true, false).filter(func(c): return c.has_method("_pick"))[0]
	for id in ["1m", "3m", "4m", "4g", "4a", "4c"]:
		tree._pick(id)
		await press("Take")
	check("Take spends points", main.build().tree.size() == 6)
	await press("Refund")
	check("Refund returns a point", main.build().tree.size() == 5)
	await press("Take")
	await _snap("4-tree")
	await press("Refund all")
	check("Refund all clears the tree", main.build().tree.is_empty())
	await press("Back")
	await press("Items")
	await fits("items")
	await press("Bone Crown")
	await press("Grave Lantern")
	check("items can be worn", main.equipped == ["bonecrown", "lantern"])
	await _snap("5-items")
	await press("Back")
	await press("+")
	check("+ raises the map level", main.hud.map_level == main.unlocked or main.hud.map_level == 2)
	for i in main.hud.map_level - 1:
		await press("-")
	check("- lowers the map level", main.hud.map_level == 1)
	await press("Enter the graveyard")
	check("the run starts", main.sim != null and main.hud.panel == null)
	main.hud.pause()
	await fits("pause")
	check("pause stops the game", not main.is_processing())
	await press("Keep fighting")
	check("resume continues", main.is_processing() and main.hud.panel == null)
	var ready_id: String = main.sim.skills[2]
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	tap.position = main.hud.size + main.hud.SLOTS[2].at
	main.hud._input(tap)
	check("touching a skill button casts it", main.sim.cooldown[ready_id] > 0.0)
	var sim = main.sim
	_until(func(): return sim.state == "levelup")
	main.state_changed()
	await create_timer(0.5).timeout
	await fits("level up")
	await _snap("6-levelup")
	await press("of ")
	check("a card is taken", sim.state == "run" and sim.ups.size() == 1)
	_until(func(): return sim.time > 120.0 and sim.state == "run" and sim.minions.size() > 5 and sim.minions.any(func(g): return g.kind == "golem" and g.age > 2.0))
	await _snap("7-minions")
	_until(func(): return sim.boss != null and sim.state == "run" and sim.telegraphs.any(func(g): return g.wait <= 0.0 and g.t < 0.4))
	await _snap("8-boss")
	_until(func(): return sim.state == "won")
	var xp: int = main.xp
	main.owned = ["bonecrown", "lantern"]
	main.state_changed()
	check("a win gives XP and an item", main.xp > xp and main.owned.size() == 3)
	for i in 25:
		main.view.advance(1.0 / 60.0)
	await _snap("9-bossdeath")
	main.hud.show_end()
	await fits("result")
	await _snap("10-end")
	await press("Change build")
	check("result leads back to the build", main.sim == null and shows("Gravebinder"))
	# Effects of builds far from each hero's own theme.
	for combo in [["monk", "fists", ["roll", "ward", "chain"], ["echoing", "crown"], 0.05], ["oath", "sword", ["blink", "star", "meteor"], ["trail", "stone"], 0.35],
		["reaver", "axe", ["leap", "nova", "cyclone"], ["thirst", "hunter"], 0.12], ["sage", "bow", ["totem", "blades", "quake"], ["wisp", "chill"], 0.3]]:
		main.hero = combo[0]
		main.builds[combo[0]] = {"attack": combo[1], "skills": combo[2], "passives": combo[3], "tree": []}
		main.start(1, 5)
		var other = main.sim
		var watch: String = combo[2][1] if combo[0] in ["reaver", "sage"] else combo[2][2]
		var shown_after: float = combo[4]
		_until(func(): return other.time > 95.0 and other.state == "run" and other.enemies.size() > 25 and is_equal_approx(other.cooldown[watch], 0.0) == false and other.max_cooldown(watch) - other.cooldown[watch] < shown_after + 0.02 and other.max_cooldown(watch) - other.cooldown[watch] >= shown_after - 0.02)
		await _snap("11-" + combo[0])
	print("CLICK total buttons pressed: ", pressed)
	quit()
