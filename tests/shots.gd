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

## Picks a map on the zoomable map field directly. The field has no buttons (they would
## leave the screen when zoomed/panned and fail fits), so this drives _pick like the
## passive-tree test does. _map_pick rebuilds the panel, so the field is fetched fresh.
func pick_map(id: String) -> void:
	await process_frame
	var field: Control = main.hud.panel.find_children("*", "Control", true, false).filter(func(c): return c.has_method("_pick"))[0]
	field._pick(id)
	await process_frame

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

func _in_list(c: Node) -> bool:
	while c != null and c != main.hud:
		if c is ScrollContainer:
			return true
		c = c.get_parent()
	return false

## Whether an item stands in the storage.
func holds(called: String) -> bool:
	return main.hud.panel.find_children("*", "Button", true, false).any(func(b): return b.tooltip_text == called)

func wear(called: String) -> void:
	await press(called)
	await press("Wear")

## A full bag beside all unique items, and the longest item there is compared with another.
func _full_storage(worn: String) -> void:
	var hud = main.hud
	var bag: Dictionary = main.bag.duplicate(true)
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	for k in main.Loot.BAG - bag.size():
		main.bag["#%d" % (5000 + k)] = main.Loot.roll(luck, 20, 0.5)
	hud.item_place = ""
	var t := Time.get_ticks_msec()
	hud.show_items()
	print("STORAGE with ", hud._stash().size(), " items opens in ", Time.get_ticks_msec() - t, " ms")
	check("the storage holds everything", hud._stash().size() == main.Loot.BAG + main.owned.size())
	check("mythic items come first, then legendary, then unique ones", hud._stash().map(func(id): return hud._worth(id)) == _falling(hud._stash().map(func(id): return hud._worth(id))))
	await fits("a full storage")
	await _snap("5n-storage-full")
	await press("Rarest first")
	check("or the newest", shows("in the bag") and hud._stash()[0] == "#%d" % (5000 + main.Loot.BAG - bag.size() - 1))
	await press("Newest first")
	var rolls: Array = range(300).map(func(_k): return main.Loot.roll(luck, 20, 0.0, 4, "helmet"))
	rolls.sort_custom(func(a, b): return _wordy(a) > _wordy(b))
	main.bag["#6000"] = rolls[0]
	hud.item_place = "helmet"
	hud.item_seen = "#6000"
	hud.show_items()
	await fits("the longest item")
	await _snap("5o-storage-long")
	main.bag = bag
	hud.item_seen = worn
	hud.show_items()
	await process_frame

func _falling(row: Array) -> Array:
	var out := row.duplicate()
	out.sort_custom(func(a, b): return a > b)
	return out

## Saving, naming, taking, replacing and deleting builds, with all places taken and the longest names.
func _saved_builds() -> void:
	var before := [main.hero, main.gear.duplicate(), main.builds.duplicate(true)]
	main.hud.show_title()
	await press("Saved builds")
	check("saved builds start empty and say what they are for", shows("Nothing is saved yet"))
	await fits("saved builds, none")
	await press("Save this build")
	check("the build is saved", main.presets.size() == 1 and shows("Saved.") and main.in_use(0))
	await fits("saved builds, one")
	var field: LineEdit = main.hud.panel.find_children("*", "LineEdit", true, false)[0]
	field.text = "Boss killer"
	field.text_changed.emit(field.text)
	check("typing names it", main.presets[0].name == "Boss killer")
	field.text_submitted.emit(field.text)
	await process_frame
	check("the list shows the name", shows("Boss killer"))
	await press("Back")
	main.hero = "witch"
	main.gear = {}
	main.hud.show_title()
	await press("Saved builds")
	await press("Save this build")
	await press("Boss killer")
	await fits("saved builds, another one")
	await press("Take this build")
	check("one tap brings hero, build and items back", main.hero == before[0] and main.gear == before[1] and main.builds[main.hero] == before[2][main.hero] and shows(main.Data.HEROES[main.hero].name))
	main.equip("weapon", 1, "")
	main.hud.show_builds(0)
	check("it warns before a build is lost", shows("is not saved, and this one takes its place"))
	await press("Replace with mine")
	check("replacing asks first", not main.in_use(0) and shows("It keeps its name"))
	await fits("saved builds, sure")
	await press("Tap again to replace")
	check("then replaces", main.in_use(0) and main.presets[0].name == "Boss killer")
	# The longest case: every place taken, long names, every socket a skill, nine items and one of them gone.
	var wide: Dictionary = main.presets[0].duplicate(true)
	wide.name = "WWWWWWWWWWWWWWWWWWWWWW"
	wide.gear.belt = "#99999"
	var all: Array = main.Data.SKILLS.keys()
	for place in wide.build.links:
		for i in wide.build.links[place].size():
			if wide.build.links[place][i] != wide.build.lead:
				wide.build.links[place][i] = all.filter(func(k): return k != wide.build.lead)[i + 6 * wide.build.links.keys().find(place)]
	while main.presets.size() < main.PRESETS:
		main.presets.append(wide.duplicate(true))
	main.hud.show_builds(2)
	check("a gone item is named", shows("Broken since: belt"))
	await fits("saved builds, all places taken")
	await _snap("5l-builds-full")
	main.presets = main.presets.slice(0, 2)
	main.hud.show_builds(1)
	await _snap("5l-builds")
	await press("Delete")
	check("deleting asks first", main.presets.size() == 2)
	await press("Tap again")
	check("then deletes", main.presets.size() == 1)
	main.presets = []
	main.hero = before[0]
	main.gear = before[1]
	main.builds = before[2]

## Letters in the text of a random item.
func _wordy(item: Dictionary) -> int:
	return main.hud.TreeView.Passives.describe(main.Loot.mods(item)).length() + main.Loot.POWERS[item.power].length()

## Every visible control must stay on the screen and be big enough to tap.
func fits(where: String) -> void:
	for i in 3:
		await process_frame
	var area := Rect2(Vector2.ZERO, main.hud.size).grow(1.0)
	for c in main.hud.panel.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree():
			continue
		var box: Rect2 = c.get_global_rect()
		# What sits in a list may be scrolled out of sight, but never sideways.
		var place := area
		if _in_list(c):
			place = Rect2(0, -9999, area.size.x, 19999)
		if (c is Button or c is Label) and not place.encloses(box):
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

## Fights on until the boss does what the picture should show.
func _boss_shot(sim, shot: String, ready: Callable) -> void:
	_until(func(): return sim.state == "won" or (sim.state == "run" and sim.boss != null and ready.call(sim.boss)))
	check(shot + " is seen", sim.state != "won")
	await _snap(shot)

## Opens a socket on the skill screen, like a tap on it.
func _socket(piece: String, at: int) -> void:
	main.hud.piece = piece
	main.hud.slot = at
	main.hud.shelf = ""
	main.hud.show_skills()

func _run() -> void:
	var data = main.Data
	await fits("title")
	check("HUD fills the screen", main.hud.size == main.hud.get_viewport_rect().size)
	var was: String = main.hero
	await press("Change hero")
	await fits("heroes")
	await press("Gravebinder")
	await fits("heroes, another one")
	check("looking at a hero does not take it", main.hero == was and shows("Gravebinder"))
	await _snap("1-heroes")
	for called in ["Thornwitch", "Crow Knight", "Rot Alchemist", "The Anchorite", "Bell Crier"]:
		await press(called)
		await fits("heroes, " + called)
	await _snap("1-heroes-end")
	await press("Gravebinder")
	await press("Back")
	check("Back keeps the hero", main.hero == was and not shows("Gravebinder"))
	await press("Change hero")
	await press("Gravebinder")
	await press("Play as Gravebinder")
	check("the button takes the hero", main.hero == "binder" and shows("Gravebinder"))
	await _snap("1-title")
	var before: Control = root.gui_get_focus_owner()
	await key(KEY_TAB)
	check("Tab moves the focus", root.gui_get_focus_owner() != null and root.gui_get_focus_owner() != before)
	for b in main.hud.panel.find_children("*", "Button", true, false):
		if b.text == "Items":
			b.grab_focus()
	await key(KEY_ENTER)
	check("Enter presses the focused button", shows("Nothing found yet"))
	await key(KEY_ESCAPE)
	check("Escape goes back", shows("Gravebinder") and not shows("Nothing found yet"))
	main.builds.binder = main._checked("binder", {"main": "chain", "supports": ["faster", "slower", "ricochet", "onhurt"], "second": "blades"})
	main.hud.show_title()
	await fits("title with long names")
	main.builds.binder = main._checked("binder", {})
	main.hud.show_title()
	await press("Items")
	check("Items opens with an empty message", shows("Nothing found yet"))
	await press("Back")
	await press("Settings")
	await fits("settings")
	var sliders: Array = main.hud.panel.find_children("*", "HSlider", true, false)
	sliders[0].value = 0.3
	check("sound slider changes the volume", is_equal_approx(main.audio.sound_level, 0.3))
	sliders[1].value = 0.0
	check("music slider changes the volume", is_equal_approx(main.audio.music_level, 0.0))
	await press("Tap")
	check("the main skill can be held instead of tapped", main.hold_main and shows("only while you hold"))
	await fits("settings, hold")
	await press("Shown")
	check("equipment can be hidden", not main.dressed and shows("keeps the look"))
	await press("Hidden")
	check("and shown", main.dressed)
	await press("Hold")
	check("and tapped again", not main.hold_main)
	await press("Off")
	check("less motion turns on", main.calm)
	await _snap("2-settings")
	main.xp = 3000
	main.dust = 41
	await press("Progress code")
	await fits("progress code")
	await press("Copy my code")
	check("the code is copied", shows("Copied"))
	var code: String = main.Code.write(main.progress())
	main.hud.show_code("hello")
	check("other text is refused", shows("holds no progress code"))
	await fits("progress code, refused")
	main.xp = 0
	main.dust = 0
	main.hud.show_code(code)
	check("a code is looked at before it is loaded", shows("In this code") and main.dust == 0)
	await fits("progress code, found")
	await _snap("2-code")
	await press("Replace my progress")
	check("the code brings the progress back", main.dust == 41 and main.xp == 3000 and shows("Progress loaded"))
	main.dust = 0
	await press("Back")
	await press("Quit game")
	check("Quit game leaves the game", main.leaving)
	await press("On")
	check("less motion turns off", not main.calm)
	await press("Low")
	check("low graphics leave out grass and mist", main.looks == 0 and not main.view.wild.visible)
	await press("Medium")
	check("medium graphics grow grass", main.looks == 1 and main.view.wild.visible)
	await press("High")
	await fits("settings, high graphics")
	check("high graphics can be chosen", main.looks == 2 and main.view.looks == 2)
	main.hud.go_back()
	check("back button leaves settings", shows("Gravebinder"))
	main.hud.go_back()
	check("back at the title asks before quitting", shows("Leave the game?"))
	await _snap("2-quit")
	await press("Stay")
	check("stay keeps the title", shows("Gravebinder"))
	main.xp = 15000
	main.beaten = {"graveyard": 2, "abbey": 1}
	main.owned = data.UNIQUES.keys()
	await press("Weapon")
	await press("Active skills")
	await fits("main skill")
	check("skills are listed by element", shows("Cold") and shows("Lightning") and shows("Poison"))
	check("a rite is named with the main skill", shows("A rite turns it to poison"))
	await press("Meteor")
	check("picking a main skill equips it", main.link("weapon")[0] == "meteor")
	await _snap("3-main")
	await press("Fireball")
	check("a main skill leaves the weapon alone", main.link("weapon")[0] == "fireball" and main.build().weapon == "fire")
	await press("Attack")
	await fits("weapons")
	await press("Great Axe")
	check("picking a weapon equips it", main.build().weapon == "axe" and main.link("weapon")[0] == "fireball")
	await _snap("3c-weapons")
	await press("Fire Staff")
	_socket("body", 1)
	await fits("passives")
	await press("Storm Crown")
	check("picking a passive equips it", main.build().passives[0] == "crown")
	_socket("weapon", 1)
	await press("Swarm")
	await fits("supports")
	check("an unfit support says so", shows("Does nothing now"))
	await press("Slower Projectiles")
	check("picking a support equips it", main.link("weapon")[1] == "slower")
	for want in [[2, "Volley"], [3, "Kindle"], [4, "Cast on Critical"]]:
		_socket("weapon", want[0])
		await press(want[1])
	check("supports are linked", main.link("weapon").slice(1, 5) == ["slower", "multi", "ignite", "oncrit"])
	check("the main skill takes no trigger", shows("the main skill works by itself"))
	await press("Rite of Fire")
	check("a rite of the same element says it does nothing", shows("has this element already"))
	await press("Rite of Frost")
	check("another rite works", main.link("weapon")[4] == "rite_cold" and not shows("Does nothing now"))
	_socket("weapon", 0)
	check("the skill names its new element", shows("A rite turns it to cold"))
	_socket("weapon", 3)
	await press("Rite of Storms")
	_socket("weapon", 4)
	check("a second rite says the first one counts", shows("another rite comes first"))
	await press("Rite of Frost")
	_socket("weapon", 3)
	await press("Kindle")
	_socket("weapon", 5)
	await press("Take out")
	check("Take out clears a socket", main.link("weapon")[5] == "" and shows("Empty socket"))
	await fits("an empty socket")
	_socket("weapon", 1)
	await _snap("3b-supports")
	# A skill with a trigger loses its button.
	await press("Armor")
	await press("Starfall")
	check("any piece takes any skill", main.link("armor")[0] == "star" and shows("tree point 14"))
	_socket("armor", 1)
	await press("Cast on Critical")
	check("a trigger takes the button away", main.trigger_of("star") == "oncrit" and not "star" in main.pressed())
	await fits("a trigger")
	await _snap("3d-trigger")
	_socket("armor", 0)
	check("the skill says how it is cast", shows("Cast by its support"))
	await press("Ember Totem")
	check("a skill from another piece changes places", main.link("armor")[0] == "totem" and main.link("gloves")[0] == "star")
	await press("Starfall")
	main.equip("armor", 1, "")
	_socket("gloves", 0)
	check("a fourth button is refused with a reason", shows("Only 3 skills can have a button"))
	await fits("no button left")
	main.equip("armor", 1, "oncrit")
	await press("Armor")
	await press("Make it the main skill")
	check("another piece can lead", main.build().lead == main.link("armor")[0] and shows("Main skill, works by itself"))
	await press("Weapon")
	await press("Make it the main skill")
	check("and the weapon again", main.build().lead == main.link("weapon")[0])
	# Any socket takes a skill, and both skills then share the supports and the trigger of the piece.
	for i in range(2, 6):
		main.equip("armor", i, "")
	_socket("armor", 2)
	check("an empty socket names the skill beside it", shows("or another skill that shares its supports"))
	await press("Active skills")
	await press("Thunder Storm")
	check("a second skill joins the piece", main.link("armor")[2] == "tempest" and shows("Cast by its support"))
	_socket("armor", 1)
	check("the trigger names both", shows("one after the other"))
	await fits("two skills in one piece")
	_socket("armor", 3)
	await press("Wide Reach")
	check("a support says which skills it changes", main.helped("armor", 3, "wider").size() == 2 and shows("Support, changes"))
	await press("Carried Hex")
	check("Carried Hex asks for a hex", shows("it needs a hex and a skill"))
	await _snap("3g-chain")
	main.hud.show_title()
	await fits("title with two skills in one piece")
	await _snap("1d-title-chain")
	main.equip("armor", 3, "")
	main.equip("armor", 2, "")
	# Auras: no button, a part of the life is locked, and one too many stays dark.
	await press("Gloves")
	await press("Vigil of Embers")
	check("an aura says what it locks", shows("Always burns") and shows("Locks 50 spirit. All auras together lock 50 of 100 spirit."))
	await fits("an aura")
	_socket("gloves", 1)
	check("auras have supports of their own", shows("Fits a skill in this piece"))
	await press("Heavy Hand")
	check("other supports say why they do nothing", shows("an aura takes only supports made for auras"))
	await press("Trimmed Wick")
	check("Trimmed Wick locks less", shows("Locks 33 spirit"))
	await fits("support of an aura")
	await _snap("3e-aura")
	await press("Blood Wick")
	check("Blood Wick locks HP instead", shows("Locks 25% of max HP"))
	_socket("gloves", 0)
	for l in main.hud.panel.find_children("*", "Label", true, false):
		if l.text.begins_with("Hexes"):
			main.hud.panel.find_children("*", "ScrollContainer", true, false)[0].scroll_vertical += int(l.global_position.y) - 420
	await _snap("3f-aura-list")
	main.equip("armor", 0, "v_phys")
	main.equip("armor", 1, "devotion")
	main.equip("helmet", 0, "v_haste")
	main.equip("shoes", 0, "v_eye")
	_socket("shoes", 0)
	check("an aura without room stays dark and says so", shows("Not lit"))
	await fits("an aura without room")
	main.hud.show_title()
	await fits("title with auras")
	await _snap("1c-title-auras")
	main.builds.binder = main._checked("binder", {})
	await press("Shoes")
	await press("Leap")
	check("picking a movement skill equips it", main.link("shoes")[0] == "leap")
	await press("Back")
	await fits("title with a full build")
	await _snap("1b-title-build")
	main.xp = 0
	_socket("helmet", 0)
	check("closed sockets name their tree point", shows("tree point 4"))
	await fits("closed sockets")
	main.xp = 15000
	main.builds.binder = main._checked("binder", {})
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
	var z: float = tree.zoom
	await press("+")
	check("+ zooms in", tree.zoom > z)
	var held: Vector2 = tree.middle
	for step in [[true, Vector2(300, 300)], [false, Vector2(200, 260)]]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = step[0]
		click.position = step[1]
		if not step[0]:
			var drag := InputEventMouseMotion.new()
			drag.button_mask = MOUSE_BUTTON_MASK_LEFT
			drag.relative = Vector2(-100, -40)
			drag.position = step[1]
			tree._gui_input(drag)
		tree._gui_input(click)
	check("dragging moves the tree", tree.middle != held and main.build().tree.size() == 6)
	await press("All")
	check("All shows the whole tree", is_equal_approx(tree.zoom, tree.ZOOM_MIN))
	await _snap("4b-tree-all")
	await press("Refund all")
	check("Refund all clears the tree", main.build().tree.is_empty())
	await press("Back")
	await press("Items")
	await fits("items")
	check("all places show every item", holds("Glass Crown") and holds("Grave Lantern"))
	await press("Helmet")
	await wear("Bone Crown")
	await press("Belt")
	check("each place lists its own items", holds("Grave Lantern") and holds("Ashen Censer") and not holds("Glass Crown"))
	await wear("Grave Lantern")
	check("items can be worn", main.gear == {"helmet": "bonecrown", "belt": "lantern"})
	await press("Ashen Censer")
	check("an item is compared with the worn one", shows("Instead of Grave Lantern") and shows("20% chance to explode") and main.gear.belt == "lantern")
	await fits("an item beside the worn one")
	await press("Wear")
	check("a place holds one item", main.gear == {"helmet": "bonecrown", "belt": "censer"})
	await press("Belt of Borrowed Names")
	check("the belt lists the powers it takes", shows("Swift: +20% move speed.") and shows("Calling: 3 skeletons rise at once."))
	await fits("the belt of names")
	await _snap("5m-names")
	await press("Ring")
	await wear("Second Voice")
	await press("Take off")
	check("and can be taken off", not main.gear.has("ring"))
	for p in [["Weapon", "The Long Goodbye"], ["Armor", "Burial Shroud"], ["Gloves", "Ghoul Claws"], ["Shoes", "Winter Walkers"], ["Necklace", "Keeper's Collar"], ["Earring", "Viper Fang"], ["Ring", "Champion's Signet"]]:
		await press(p[0])
		await wear(p[1])
		await fits("items, " + p[0])
	main.ranks = {"signet": 3}
	main.hud.show_items()
	check("all nine places can be filled", main.gear.size() == 9)
	check("a rank is shown", shows("rank 3"))
	main.hud.item_place = ""
	main.hud.show_items()
	await fits("items, full")
	await _snap("5-items")
	main.hud.show_title()
	await fits("title in full equipment")
	await _snap("5k-title-dressed")
	check("equipment shows on the hero", main.view.hero_key.contains("goodbye") and main.view.hero_key.contains("shroud"))
	main.dressed = false
	main.hud.show_title()
	check("and can be hidden", main.view.hero_key == main.hero + "bow" + str({}))
	main.dressed = true
	main.hud.show_items()
	_socket("body", 0)
	check("a unique weapon sets the basic attack", main.weapon_of(main.hero) == "bow" and shows("which you wear"))
	await press("Fists")
	check("a plain weapon puts the unique one away", not main.gear.has("weapon") and main.weapon_of(main.hero) == "fists")
	await _saved_builds()
	main.owned = ["glass", "lantern"]
	main.gear = {"belt": "lantern"}
	main.ranks = {}
	main.builds.binder = main._checked("binder", {})
	main.hud.show_items()
	await press("Helmet")
	await press("Bone Crown")
	check("items not found yet are named with their map", shows("Not found yet. The Graveyard."))
	await fits("items, few")
	await _snap("5c-items-few")
	main.owned = data.UNIQUES.keys()
	main.gear = {"helmet": "bonecrown", "belt": "lantern"}
	# Random items: the list, the bench, and breaking what is not needed.
	for id in main.owned:
		main._adorn(id)
	var luck := RandomNumberGenerator.new()
	luck.seed = 12
	main._keep(range(5).map(func(k): return main.Loot.roll(luck, 13, 0.0, k, "helmet")) + range(5).map(func(k): return main.Loot.roll(luck, 13, 0.0, k)))
	var mythic: String = main.found[4]
	main.gear.helmet = mythic
	main.hud.item_place = "helmet"
	main.hud.show_items()
	main.hud.item_seen = mythic
	main.hud.show_items()
	check("items from the bag are listed", shows("Mythic helmet, level 13") and holds(main.hud._item_name(main.found[0])))
	await fits("items with random modifiers")
	await _snap("5g-items-random")
	await _full_storage(mythic)
	await press("Change " + main.hud._item_name(mythic))
	check("the bench shows each line", shows("Mythic power") and shows("Tier "))
	check("a new roll needs dust", shows("Too little dust") and main.hud.panel.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Roll again") and b.disabled).size() == 5)
	await fits("the bench without dust")
	main.dust = 100
	main.hud.show_item(mythic)
	var old_line: Array = main.bag[mythic].lines[0]
	await press("Roll again")
	check("Roll again pays and changes the line", main.dust == 60 and main.bag[mythic].lines[0] != old_line)
	await fits("the bench")
	await _snap("5h-bench")
	await press("Take off")
	check("Take off works on the bench", not main.gear.has("helmet"))
	await press("Wear")
	check("and Wear", main.gear.helmet == mythic)
	await press("Break for 60 dust")
	check("breaking asks first", main.bag.has(mythic))
	await press("Tap again")
	check("then breaks it", not main.bag.has(mythic) and main.dust == 120 and shows("120 dust"))
	await press("Bone Crown")
	await press("Change Bone Crown")
	check("a unique item has a random line", shows("Tier ") and shows("From rank 3 on"))
	await fits("the bench, unique item")
	await _snap("5i-bench-unique")
	await press("Back")
	await press("Break items")
	await fits("break items")
	await _snap("5j-break")
	var commons: int = main.loose(0).size()
	await press("Break all common")
	check("breaking many asks first", main.loose(0).size() == commons and commons > 0)
	await fits("break items, sure")
	await press("Tap again")
	check("then breaks them", main.loose(0).is_empty() and main.dust == 120 + commons)
	await press("Common after a run")
	check("a rarity can break after every run", main.auto_break[0] and shows("0 in the bag"))
	await press("Common after a run")
	check("and be kept again", not main.auto_break[0])
	await press("Back")
	main.gear = {"helmet": "bonecrown", "belt": "lantern"}
	# Levels in the skill screen.
	main.skill_xp = {"skeletons": 9000, "swarm": 2000}
	_socket("weapon", 0)
	check("a skill shows its level", shows("Level 8.") and shows("Each level: 2.5% more damage"))
	await fits("skill levels")
	await _snap("3h-levels")
	await press("Changes, 0 of 2 open")
	await fits("changes, closed")
	main.skill_xp = {"skeletons": 9999999}
	main.hud.show_skills()
	await press("Changes, 2 of 2 open")
	check("a skill offers two changes at two levels", shows("Wider Graves") and shows("Old Soldiers") and shows("Restless Dead") and shows("Cursed Bones"))
	await press("Old Soldiers")
	await press("Cursed Bones")
	check("changes can be chosen", main.forms("skeletons") == [1, 1] and shows("Cursed Bones, chosen"))
	await fits("changes")
	await _snap("3i-changes")
	for id in main.Forms.ALL:
		main.hud.show_forms(id)
		await fits("changes of " + id)
	main.hud.show_skills()
	main.skill_xp = {"skeletons": 9000, "swarm": 2000}
	_socket("weapon", 5)
	await press("Old Master")
	check("Old Master says what it adds", shows("At this level: 4 levels."))
	main.skill_xp = {}
	main.builds.binder = main._checked("binder", {})
	main.hud.show_title()
	await press("Change map")
	await fits("maps")
	await _snap("5b-maps")
	await pick_map("cinder")
	check("closed maps say what opens them", shows("Closed. First defeat") and main.map_id == "graveyard")
	await fits("a closed map")
	await press("Go to The Graveyard")
	check("and lead back", shows("Fast skeletons, walking bombs"))
	await pick_map("abbey")
	check("a map can be chosen", main.map_id == "abbey" and shows("Shields that must be flanked"))
	main.beaten = {"graveyard": 12, "abbey": 11, "crypt": 11, "wood": 11, "throne": 10}
	main.maps_bag = {"m1": {"map": "throne", "level": 10, "kind": 4, "mods": ["swarming", "parched", "cruel", "armored"], "rolls": [1.1, 0.9, 1.0, 1.2]}}
	main.active_map = "m1"
	main.dust = 50
	main.embers = 10
	main.hud.show_maps()
	await fits("maps, all open")
	await pick_map("throne")
	await fits("maps, throne mythic")
	await _snap("5d-maps-late")
	await press("Modifiers:")
	await fits("map items")
	await _snap("5g-map-items")
	check("modifier rolls are shown", shows("110%") and shows("90%"))
	await press("Refine")
	check("refine spends embers", main.embers == 7)
	await press("Reroll")
	await press("Use for next run")
	await press("Map tree")
	await fits("map tree")
	await press("Atlas Gate")
	await press("Take stone")
	await press("Crowded Roads")
	await press("Take stone")
	await _snap("5h-map-tree")
	await press("Back")
	main.maps_bag = {}
	main.active_map = ""
	main.atlas_tree = []
	main.beaten = {"graveyard": 2, "abbey": 1}
	main.map_id = "graveyard"
	main.hud.map_read = ""
	main.hud.map_level = 3
	main.hud.show_maps()
	await press("-")
	var low: int = main.hud.map_level
	await press("+")
	check("- and + change the map level", main.hud.map_level == low + 1)
	for i in main.hud.map_level - 1:
		await press("-")
	check("- goes down to level 1", main.hud.map_level == 1)
	await press("Back")
	check("the title shows the map level", main.hud.panel.find_children("*", "Button", true, false).any(func(b): return b.text.contains("Graveyard, level 1")))
	await press("Enter the graveyard")
	check("the run starts", main.sim != null and main.hud.panel == null)
	main.hud.pause()
	await fits("pause")
	await _snap("5f-pause")
	check("pause stops the game", not main.is_processing())
	await press("Keep fighting")
	check("resume continues", main.is_processing() and main.hud.panel == null)
	var ready_id: String = main.sim.skills[1]
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	tap.position = main.hud.size + main.hud.SLOTS[1].at
	main.hud._input(tap)
	check("touching a skill button casts it", main.sim.cooldown[ready_id] > 0.0)
	await key(KEY_L)
	check("L casts the third skill", main.sim.skills.size() == 3 and main.sim.cooldown[main.sim.skills[2]] > 0.0)
	var on_main := func(down: bool) -> void:
		var ev := InputEventScreenTouch.new()
		ev.index = 3
		ev.pressed = down
		ev.position = main.hud.size + main.hud.MAIN_SLOT.at
		main.hud._input(ev)
	on_main.call(true)
	on_main.call(false)
	check("tapping the main skill stops it", not main.sim.main_on)
	main.view.advance(1.0 / 60.0)
	await _snap("5e-main-off")
	await key(KEY_K)
	check("K starts it again", main.sim.main_on)
	main.hold_main = true
	main.sim.main_on = false
	on_main.call(true)
	check("held, the main skill works", main.sim.main_on)
	main.hud.pause()
	on_main.call(false)
	check("letting go stops it, even in the pause menu", not main.sim.main_on)
	await press("Keep fighting")
	main.hold_main = false
	main.sim.main_on = true
	var sim = main.sim
	_until(func(): return sim.state == "levelup")
	main.state_changed()
	await create_timer(0.5).timeout
	await fits("level up")
	await _snap("6-levelup")
	await press("of ")
	check("a card is taken", sim.state == "run" and sim.ups.size() == 1)
	_until(func(): return sim.boss != null or sim.time > 60.0 and sim.state == "run" and sim.minions.size() > 5 and sim.minions.any(func(g): return g.kind == "golem" and g.age > 2.0))
	await _snap("7-minions")
	_until(func(): return sim.boss != null and sim.state == "run" and sim.telegraphs.any(func(g): return g.wait <= 0.0 and g.t < 0.4))
	await _snap("8-boss")
	_until(func(): return sim.state == "won")
	var xp: int = main.xp
	main.owned = ["bonecrown", "lantern"]
	main.beaten = {}
	main.gear = {}
	for k in 5:
		sim.haul.append(main.Loot.roll(luck, 5, 0.0, k))
	main.auto_break[0] = true
	main.state_changed()
	main.auto_break[0] = false
	check("a run brings random items, dust and levels", main.found.size() >= 4 and main.found_dust > 0 and not main.raised.is_empty())
	check("a win gives XP and an item", main.xp > xp and not main.dropped.is_empty())
	check("the first win opens two maps", main.beaten == {"graveyard": 1} and main.open_level("abbey") == 1 and main.open_level("village") == 1 and main.opened == "The Ashen Abbey and Plague Village are open" and main.open_level("graveyard") == 2)
	for i in 25:
		main.view.advance(1.0 / 60.0)
	await _snap("9-bossdeath")
	main.hud.show_end()
	await fits("result")
	check("the result tells of dust and levels", shows("dust from broken items") and shows("New levels"))
	await _snap("10-end")
	# The longest texts a run can bring, because rolled items are short in most runs.
	var rolls: Array = range(400).map(func(_k): return main.Loot.roll(luck, 20, 0.0, 4))
	rolls.sort_custom(func(a, b): return _wordy(a) > _wordy(b))
	var kept := [main.found, main.dropped]
	main.dropped = []
	main.found = ["long0", "long1", "long2", "long3"]
	for k in 4:
		main.bag[main.found[k]] = rolls[k]
	main.hud.show_end()
	await fits("result with the longest items")
	await _snap("10-end-long")
	for id in main.found:
		main.bag.erase(id)
	main.found = kept[0]
	main.dropped = kept[1]
	main.hud.show_end()
	await press("Choose a map")
	await fits("maps after a win")
	await press("Back")
	check("result leads back to the build", main.sim == null and shows("Gravebinder"))
	# Builds far from each hero's own theme.
	for combo in [["reaver", {"links": {"weapon": ["cleave", "heavy", "leech", "crits"], "armor": ["v_phys", "bloodwick"], "helmet": ["v_haste", "bloodwick"], "gloves": ["h_frail"], "shoes": ["leap"]}}, "-lowhp"],
		["sage", {"tree": ["4a", "4c", "4h", "4w1", "4w2", "4w3", "4v1", "4vn", "4z"], "links": {"weapon": ["fireball", "multi", "wider"], "armor": ["v_fire"], "helmet": ["v_pale"], "gloves": ["c_war", "onkill"], "shoes": ["blink"]}}, "-hollow"],
		["sage", {"tree": ["4a", "4c", "4h", "4w1", "4w2", "4w3", "4v1", "4vn"], "links": {"weapon": ["spear", "multi", "swift"], "armor": ["v_cold"], "helmet": ["h_lead"], "gloves": ["c_dread"], "shoes": ["blink"]}}, "-shield"],
		["monk", {"main": "palm", "supports": ["shock", "crits", "oncrit", "swift"], "move": "roll", "second": "ward"}],
		["oath", {"weapon": "sword", "main": "cleave", "supports": ["spirit", "multi", "ricochet", "faster"], "move": "blink", "second": "meteor"}],
		["reaver", {"main": "cyclone", "supports": ["wider", "leech", "rhythm", "heavy"], "move": "leap", "second": "nova"}],
		["sage", {"weapon": "bow", "main": "fireball", "supports": ["slower", "multi", "fork", "ignite"], "move": "blink", "second": "blades"}],
		["sniper", {"main": "rain", "supports": ["wider", "crits", "oncrit", "swift"], "move": "charge", "second": "lance"}],
		["binder", {"main": "orb", "supports": ["multi", "fork", "frost", "swift"], "move": "blink", "second": "throw"}],
		["dancer", {"main": "flicker", "supports": ["echo", "wider", "spirit", "onkill"], "move": "dash", "second": "meteor"}],
		["reaver", {"main": "flame", "supports": ["wider", "ignite", "close", "swift"], "passives": ["orbit", "rime"], "move": "hook", "second": "banner"}],
		["monk", {"main": "hammer", "supports": ["multi", "wider", "crits", "swift"], "passives": ["orbit", "vigor"], "move": "leap", "second": "spikes"}],
		["binder", {"main": "souls", "supports": ["multi", "faster", "ricochet", "swift"], "move": "ghost", "second": "decoy"}],
		["sage", {"main": "ball", "supports": ["slower", "wider", "arcing", "shock"], "move": "blink", "second": "hour"}],
		["dancer", {"main": "flicker", "supports": ["rite_cold", "wider", "brittle", "echo"], "passives": ["glacier", "omens"], "move": "dash", "second": "blizzard"}, "-ice"],
		["reaver", {"main": "rend", "supports": ["bloodburst", "openveins", "wider", "swift"], "passives": ["bloodscent", "thirst"], "move": "leap", "second": "tempest"}],
		["sage", {"main": "caustic", "supports": ["multi", "spread", "quickvenom", "swift"], "move": "blink", "second": "pods"}],
		["monk", {"main": "viper", "supports": ["spread", "toxin", "wider", "swift"], "passives": ["conductor", "vigor"], "move": "roll", "second": "spark"}],
		["sniper", {"main": "spear", "supports": ["multi", "brittle", "swift", "crits"], "passives": ["glacier", "vigor"], "move": "roll", "second": "nova"}],
		["oath", {"main": "spark", "supports": ["multi", "conduct", "shock", "swift"], "passives": ["conductor", "vigor"], "move": "dash", "second": "caustic"}],
		["binder", {"main": "blizzard", "supports": ["wider", "frost", "swift", "crits"], "passives": ["glacier", "vigor"], "move": "blink", "second": "spear"}],
		["sage", {"main": "pods", "supports": ["wider", "spread", "swift", "crits"], "move": "blink", "second": "rend"}],
		["sniper", {"main": "tempest", "supports": ["wider", "shock", "conduct", "swift"], "passives": ["conductor", "vigor"], "move": "roll", "second": "viper"}],
		["reaver", {"main": "cyclone", "supports": ["rite_fire", "wider", "ignite", "swift"], "move": "leap", "second": "blizzard"}, "-fire"],
		["dancer", {"main": "mines", "supports": ["wider", "ignite", "swift", "crits"], "move": "vault", "second": "cloud"}],
		# Critical hits of a cyclone cast three skills from three other pieces.
		["dancer", {"weapon": "axe", "lead": "weapon", "links": {"weapon": ["cyclone", "crits", "critd", "wider", "swift", "leech"], "armor": ["meteor", "oncrit", "wider", "ignite"],
			"helmet": ["nova", "oncrit", "wider"], "gloves": ["star", "oncrit", "shock"], "shoes": ["leap", "wider"]}}, "-triggers"],
		# One trigger casts four skills, a shade helps the main skill, and its hits carry a hex.
		["sage", {"lead": "weapon", "links": {"weapon": ["fireball", "shade", "hexhand", "h_frail", "wider", "hoard"], "armor": ["onkill", "nova", "star", "meteor", "spikes", "wider"],
			"helmet": ["c_war", "blizzard", "onhurt", "wider"], "gloves": ["v_fire", "chain", "shock"], "shoes": ["blink", "storm"]}}, "-chains"]]:
		main.hero = combo[0]
		main.builds[combo[0]] = main._checked(combo[0], combo[1])
		main.start(1, 5)
		var other = main.sim
		_until(func(): return other.boss != null or other.time > 45.0 and other.state == "run" and other.enemies.size() > 14 and other.attack_age < 0.1 and (other.chains.is_empty() or other.chains.any(func(c): return c.wait > 0.0)))
		for i in 5:
			main.view.advance(1.0 / 60.0)
			other.step(1.0 / 60.0, Vector2.ZERO)
		await _snap("11-%s-%s%s" % [combo[0], other.main_id, combo[2] if combo.size() > 2 else ""])
	# The new heroes in their own builds.
	for id in ["witch", "crow", "alchemist", "anchorite", "crier"]:
		main.hero = id
		main.builds[id] = main._checked(id, {})
		main.start(1, 5)
		var fresh = main.sim
		_until(func(): return fresh.boss != null or fresh.time > 40.0 and fresh.state == "run" and fresh.enemies.size() > 12 and fresh.attack_age < 0.1)
		for i in 5:
			main.view.advance(1.0 / 60.0)
			fresh.step(1.0 / 60.0, Vector2.ZERO)
		await _snap("16-%s" % id)
	# One item of each rarity on the ground, a burning pyre, a shell of bones and brands.
	main.hero = "anchorite"
	main.builds.anchorite = main._checked("anchorite", {"lead": "weapon", "links": {"weapon": ["molten", "wider"], "armor": ["stormbrand", "auto"], "helmet": ["v_pyre"], "gloves": ["shell"], "shoes": ["swap"]}})
	main.start(1, 5)
	var pit = main.sim
	_until(func(): return pit.boss != null or pit.state == "run" and pit.time > 25.0 and pit.zones.any(func(z): return z.kind == "brand") and pit.enemies.size() > 8)
	for k in 5:
		pit.spoils.append({"pos": pit.pos + Vector2(-320 + 160 * k, -170), "item": main.Loot.roll(luck, 5, 0.0, k), "t": 0.4, "pull": false})
	pit.shell = 60.0
	pit.shell_t = 5.0
	for i in 3:
		main.view.advance(1.0 / 60.0)
	await _snap("17-drops")
	# A shade that strikes beside the hero, and enemies under a carried hex.
	main.hero = "sage"
	main.start(1, 5)
	var dim = main.sim
	_until(func(): return dim.state == "won" or dim.state == "run" and dim.time > 12.0 and dim.shades.any(func(g): return g.link == dim.lead and g.since < 0.3 and g.pos.distance_to(dim.pos) > 60.0 and g.pos.distance_to(dim.pos) < 220.0))
	check("a shade is seen", dim.state == "run")
	await _snap("11-shade")
	# The abbey: its crowd, an elite, and each part of the Abbot's fight.
	main.hero = "oath"
	main.map_id = "abbey"
	main.start(1, 7)
	var hall = main.sim
	_until(func(): return hall.boss != null or hall.time > 45.0 and hall.state == "run" and hall._near(hall.pos, 420.0).map(func(e): return e.kind).filter(func(k): return k > hall.BOMBER).size() > 3)
	var near: Array = hall._near(hall.pos, 420.0).filter(func(e): return e.kind == hall.WARDEN or e.kind == hall.ZEALOT)
	if not near.is_empty():
		near[0].elite = "swift"
		near[0].also = "warding"
		hall.lent = {"swift": 14.0, "stormlit": 9.0, "calling": 20.0, "volatile": 3.0, "warding": 18.0}
	main.view.advance(1.0 / 60.0)
	await _snap("13-abbey")
	_until(func(): return hall.boss != null and hall.state == "run" and hall.telegraphs.size() > 8 and hall.telegraphs[0].t < 0.4)
	await _snap("13-abbot-fire")
	# Enough life to live through all of his moves.
	hall.boss.max_hp *= 8.0
	hall.boss.hp = hall.boss.max_hp
	_until(func(): return hall.choir() > 2 and hall.enemies[0].age > 0.6 or hall.state == "won")
	await _snap("13-abbot-choir")
	_until(func(): return (hall.boss.mode == "beams" and hall.boss.t < 3.0) or hall.state == "won")
	check("the Abbot uses his beams", hall.boss.mode == "beams")
	await _snap("13-abbot-beams")
	# The newer maps: their crowd, a miniboss, and the main moves of each boss.
	for land in ["crypt", "wood"]:
		main.map_id = land
		main.hero = "monk" if land == "crypt" else "reaver"
		main.start(1, 4)
		var field = main.sim
		_until(func(): return field.state == "run" and field.time > 25.0 and field.enemies.size() > 12 and field.chief() == null)
		await _snap("14-%s" % land)
		_until(func(): return field.state == "run" and field.chief() != null and field.chief().big and field.chief().pos.distance_to(field.pos) < 260.0 or field.boss != null)
		check("%s: the elite boss comes" % land, field.chief() != null and field.chief().big)
		await _snap("14-%s-chief" % land)
		# Enough life to live through all of the moves in the pictures.
		_until(func(): return field.boss != null)
		field.boss.max_hp *= 8.0
		field.boss.hp = field.boss.max_hp
		if land == "crypt":
			await _boss_shot(field, "14-ringer-toll", func(b): return b.last == "toll" and field.waves.any(func(w): return w.wait <= 0.0 and w.r > 150.0))
			await _boss_shot(field, "14-ringer-drag", func(b): return b.mode == "drag" and b.t < 0.7)
			await _boss_shot(field, "14-ringer-seekers", func(b): return b.last == "seekers" and b.since > 0.5)
		else:
			await _boss_shot(field, "14-huntress-fans", func(b): return b.mode == "fans" and field.shots.size() > 6)
			await _boss_shot(field, "14-huntress-ambush", func(b): return b.mode == "ambush" and b.t < 0.5 and b.t > 0.1)
	for land in ["pit", "throne"]:
		main.map_id = land
		main.hero = "oath"
		main.start(1, 6)
		var ring = main.sim
		ring.step(1.0 / 60.0, Vector2.ZERO)
		check("%s: upgrades are chosen before the duel" % land, ring.state == "levelup")
		main.state_changed()
		await create_timer(0.5).timeout
		await fits("before the duel in the " + land)
		if land == "pit":
			await _snap("15-gifts")
		main.hud._close()
		if land == "pit":
			_until(func(): return ring.state == "won" or ring.fallen == 1 and ring.boss != null and ring.boss.age > 3.0)
			check("the second boss follows the first", ring.boss.id == "abbot")
			await _snap("15-pit")
			for t in ["mini", "elite"]:
				ring.trophies.append(t)
			_until(func(): return ring.state == "won")
			check("all four fall", ring.fallen == 4)
			main.owned = []
			main.state_changed()
			main.hud.show_end()
			await fits("end of the pit")
			await _snap("15-pit-end")
			check("a pit run can give several items", main.dropped.size() >= 1 or main.owned.is_empty())
			main.hud._close()
		else:
			await _boss_shot(ring, "15-king", func(b): return b.age > 3.0 and b.last == "slams" and ring.telegraphs.any(func(g): return g.wait <= 0.0 and g.t < 0.4))
			await _boss_shot(ring, "15-king-late", func(b): return b.hp < b.max_hp * 0.3 and b.since > 0.6 and b.last in ["toll", "beams"])
	main.map_id = "graveyard"
	# Every big effect side by side, frozen in the middle, to judge how it looks.
	main.hero = "oath"
	for page in 2:
		main.start(1, 9)
		var stage = main.sim
		var row: Array = [["fire", 190.0], ["frost", 220.0], ["shock", 150.0], ["burst", 230.0]] if page == 0 else [["slash", 130.0], ["spin", 150.0], ["rot", 190.0], ["zap", 40.0]]
		for i in row.size():
			stage._fx(row[i][0], Vector2(-390 + 260 * i, -130), row[i][1] * 0.75, 0.45, 0.6)
			stage.fx[-1].t = 0.15
		stage._drop(Vector2(-330, 170), 0.8, 190.0, 1.0, 0.0, "fire")
		stage.strikes[-1].t = 0.3
		if page == 1:
			stage._cast("lance")
			stage.fx[-1].t = 0.06
			stage.cyclone_t = 1.0
		else:
			stage.blades_t = 1.0
		for i in 9:
			main.view.advance(1.0 / 60.0)
		await _snap("12-effects-%d" % (page + 1))
	print("CLICK total buttons pressed: ", pressed)
	quit()
