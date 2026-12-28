extends Control

const Data = preload("res://scripts/data.gd")
const View = preload("res://scripts/view.gd")
const TreeView = preload("res://scripts/tree_view.gd")
const SLOTS := [
	{"key": KEY_SPACE, "at": Vector2(-120, -120), "r": 66.0},
	{"key": KEY_J, "at": Vector2(-275, -95), "r": 56.0},
	{"key": KEY_K, "at": Vector2(-105, -275), "r": 56.0},
]
const STICK := 85.0

var main
var panel: CenterContainer
var stick_id := -1
var stick_from := Vector2.ZERO
var stick := Vector2.ZERO
var map_level := 0
var slot := 0
var icons := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(_dt: float) -> void:
	queue_redraw()

func playing() -> bool:
	return main.sim != null and panel == null

func begin() -> void:
	_close()

func move_vector() -> Vector2:
	var k := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	return k.normalized() if k != Vector2.ZERO else stick

func _input(ev: InputEvent) -> void:
	if not playing():
		return
	if ev is InputEventScreenTouch:
		if not ev.pressed:
			if ev.index == stick_id:
				_drop_stick()
			return
		if Rect2(size.x - 90, 10, 80, 70).has_point(ev.position):
			pause()
			return
		for i in SLOTS.size():
			if ev.position.distance_to(size + SLOTS[i].at) < SLOTS[i].r + 14.0:
				main.sim.use(main.sim.skills[i])
				return
		if stick_id == -1 and ev.position.x < size.x * 0.55:
			stick_id = ev.index
			stick_from = ev.position
			stick = Vector2.ZERO
	elif ev is InputEventScreenDrag and ev.index == stick_id:
		var d: Vector2 = ev.position - stick_from
		if d.length() > STICK:
			stick_from = ev.position - d.normalized() * STICK
		stick = (d / STICK).limit_length(1.0)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		for i in SLOTS.size():
			if ev.physical_keycode == SLOTS[i].key:
				main.sim.use(main.sim.skills[i])
		if ev.physical_keycode == KEY_ESCAPE:
			pause()

func _drop_stick() -> void:
	stick_id = -1
	stick = Vector2.ZERO

func _close() -> void:
	if panel:
		panel.queue_free()
		panel = null
	_drop_stick()

func _open(title: String, note := "") -> VBoxContainer:
	_close()
	panel = CenterContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)
	_label(box, title, 46, Color("f2d9a0"))
	if note != "":
		_label(box, note, 24, Color("c4c2bb"))
	return box

func _label(parent: Node, text: String, px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, action: Callable, wide := 320.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(wide, 84)
	b.add_theme_font_size_override("font_size", 26)
	for look in [["normal", "2b2d3a", "6b5a3c"], ["hover", "353849", "e8b54a"], ["pressed", "4a3d26", "e8b54a"], ["disabled", "22242e", "3a3a42"]]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(look[1])
		s.border_color = Color(look[2])
		s.set_border_width_all(2)
		s.set_content_margin_all(14)
		b.add_theme_stylebox_override(look[0], s)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _icon(id: String) -> Texture2D:
	# Keep a reference: a texture loaded inside _draw is freed before it reaches the screen.
	if not icons.has(id):
		icons[id] = load("res://assets/icons/%s.svg" % id)
	return icons[id]

## A tall button with a picture on top, a name and a wrapped line of text.
func _card(parent: Node, art: Texture2D, title: String, text: String, box: Vector2, lit: bool, action: Callable) -> Button:
	var b := _button(parent, "", action, box.x)
	b.custom_minimum_size = box
	if lit:
		var s: StyleBoxFlat = b.get_theme_stylebox("pressed").duplicate()
		s.set_border_width_all(4)
		b.add_theme_stylebox_override("normal", s)
		b.add_theme_stylebox_override("hover", s)
	var col := VBoxContainer.new()
	col.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	if art:
		var pic := TextureRect.new()
		pic.texture = art
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.size_flags_vertical = SIZE_EXPAND_FILL
		pic.mouse_filter = MOUSE_FILTER_IGNORE
		col.add_child(pic)
	if title != "":
		_label(col, title, 24, Color("f2d9a0"))
	var l := _label(col, text, 18, Color("c4c2bb"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b

func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	return row

func _portrait(id: String) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = load(View.SPRITES % ("%s_%s" % [id, main.builds[id].attack]))
	a.region = Rect2(14, 2 * 128 + 8, 100, 104) # idle frame, facing the player
	return a

func show_title() -> void:
	main.sim = null
	main.view.sim = null
	main.view.queue_redraw()
	if map_level == 0:
		map_level = main.unlocked
	var box := _open("SURVIVAL ARPG", "Pick any hero. Build anything.")
	var heroes := _row(box)
	for id in Data.HEROES:
		var h: Dictionary = Data.HEROES[id]
		_card(heroes, _portrait(id), h.name, h.text, Vector2(190, 320), id == main.hero, func():
			main.hero = id
			show_title())
	var tools := _row(box)
	_button(tools, "Skills", show_skills, 220.0)
	_button(tools, "Passives" + (" (%d)" % main.points_left() if main.points_left() > 0 else ""), show_tree, 260.0)
	_button(tools, "Items %d/%d" % [main.owned.size(), Data.UNIQUES.size()], show_items, 220.0)
	var row := _row(box)
	var shown: Array = []
	var change := func(by: int) -> void:
		map_level = clampi(map_level + by, 1, main.unlocked)
		shown[0].text = "Map level %d" % map_level
	_button(row, "-", change.bind(-1), 84.0)
	var l := _label(row, "Map level %d" % map_level, 28, Color.WHITE)
	l.custom_minimum_size.x = 200
	shown.append(l)
	_button(row, "+", change.bind(1), 84.0)
	_button(row, "Start", func(): main.start(map_level), 300.0)

func show_skills() -> void:
	var b: Dictionary = main.build()
	var box := _open("%s: attack and skills" % Data.HEROES[main.hero].name, "Tap a slot, then tap what goes in it. Any hero can use everything.")
	var slots := _row(box)
	var now: Array = [b.attack] + b.skills
	for i in 4:
		var d: Dictionary = Data.ATTACKS[now[i]] if i == 0 else Data.SKILLS[now[i]]
		_card(slots, _icon(now[i]), d.name, "Attack" if i == 0 else "Skill %d" % i, Vector2(230, 150), i == slot, func():
			slot = i
			show_skills())
	var info: Dictionary = Data.ATTACKS[now[0]] if slot == 0 else Data.SKILLS[now[slot]]
	_label(box, info.text + ("" if slot == 0 else "  Recharge %.1f s." % info.cd), 22, Color("f2d9a0"))
	var grid := GridContainer.new()
	grid.columns = 5 if slot == 0 else 8
	grid.size_flags_horizontal = SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	var pool: Dictionary = Data.ATTACKS if slot == 0 else Data.SKILLS
	for id in pool:
		_card(grid, _icon(id), "", pool[id].name, Vector2(146, 116), id == now[slot], func():
			main.equip(slot, id)
			show_skills())
	_button(_row(box), "Back", show_title, 260.0)

func show_tree() -> void:
	var box := _open("", "")
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var row := _row(box)
	var tree := TreeView.new()
	tree.main = main
	row.add_child(tree)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 250
	side.add_theme_constant_override("separation", 14)
	row.add_child(side)
	var points := _label(side, "", 26, Color("f2d9a0"))
	var title := _label(side, "", 24, Color.WHITE)
	var text := _label(side, "", 20, Color("c4c2bb"))
	for l in [title, text]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.y = 170
	var act := _button(side, "", func():
		main.toggle_node(tree.picked)
		tree.changed.emit()
		tree.queue_redraw(), 250.0)
	var refresh := func() -> void:
		var id: String = tree.picked
		var taken: Array = main.build().tree
		points.text = "Points: %d" % main.points_left()
		if id == "":
			title.text = Data.HEROES[main.hero].name
			text.text = "Tap a node to read it, tap again to take it. Refunds are free. You get points from every run."
			act.visible = false
			return
		var n: Dictionary = tree.Passives.nodes[id]
		var sector: int = Data.HEROES[main.hero].sector
		title.text = n.name if n.name != "" else ("Start" if n.kind == "start" else "Passive")
		text.text = n.text if n.kind != "start" else "Where a hero begins. The path does not pass through it."
		act.visible = n.kind != "start"
		act.text = "Refund" if id in taken else "Take"
		act.disabled = not (tree.Passives.can_refund(taken, sector, id) if id in taken else main.points_left() > 0 and tree.Passives.can_take(taken, sector, id))
	tree.changed.connect(refresh)
	refresh.call()
	_button(side, "Reset all", func():
		main.build().tree.clear()
		main.save()
		show_tree(), 250.0)
	_button(side, "Back", show_title, 250.0)

func show_items() -> void:
	var box := _open("Unique items", "Each boss kill drops one. Equip up to %d.  Equipped: %d" % [Data.MAX_EQUIPPED, main.equipped.size()])
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	for id in Data.UNIQUES:
		var u: Dictionary = Data.UNIQUES[id]
		var mine: bool = id in main.owned
		var c := _card(grid, _icon(id), u.name, u.text if mine else "Not found yet", Vector2(270, 205), id in main.equipped, func():
			main.toggle(id)
			show_items())
		c.disabled = not mine
		if not mine:
			c.modulate = Color(1, 1, 1, 0.55)
	var row := _row(box)
	_button(row, "Back", show_title, 260.0)
	_label(box, "Models: KayKit by Kay Lousberg (CC0).  Icons: Lorc, Delapouite, Carl Olsen, Willdabeast, game-icons.net (CC BY 3.0).", 16, Color("8f8d86"))

func show_choices() -> void:
	var sim = main.sim
	var box := _open("Level %d" % sim.level, "Choose one")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	for i in sim.choices.size():
		var id: String = sim.choices[i]
		var u: Dictionary = Data.UPGRADES[id]
		var b := _button(row, "%s\n\n%s\n\n%d / %d" % [u.name, u.text, sim.up(id) + 1, u.max], _pick.bind(i), 300.0)
		b.custom_minimum_size.y = 220
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# Guards against a thumb already on the screen picking a card by accident.
		b.disabled = true
		get_tree().create_timer(0.35).timeout.connect(func():
			if is_instance_valid(b):
				b.disabled = false)

func _pick(i: int) -> void:
	_close()
	main.sim.pick(i)

func show_end() -> void:
	var sim = main.sim
	var won: bool = sim.state == "won"
	var box := _open("Gravekeeper defeated" if won else "You fell",
		"Map level %d    Time %s    Kills %d    Level %d    +%d XP" % [sim.level_map, _clock(sim.time), sim.kills, sim.level, main.gained])
	if main.points_left() > 0:
		_label(box, "Passive points to spend: %d" % main.points_left(), 24, Color("e8b54a"))
	if won and main.dropped != "":
		var u: Dictionary = Data.UNIQUES[main.dropped]
		_card(_row(box), _icon(main.dropped), "New item: " + u.name, u.text, Vector2(460, 190), true, show_items)
	if won and sim.level_map < main.MAX_LEVEL:
		_button(box, "Next map level", func():
			map_level = sim.level_map + 1
			main.start(map_level))
	_button(box, "Play again", func(): main.start(sim.level_map))
	_button(box, "Main menu", show_title)

func pause() -> void:
	if not playing() or main.sim.state != "run":
		return
	main.set_process(false)
	var box := _open("Paused")
	_button(box, "Resume", func():
		main.set_process(true)
		_close())
	_button(box, "Main menu", func():
		main.set_process(true)
		show_title())

func _clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]

func _text(at: Vector2, s: String, px: int, color := Color.WHITE, width := 200.0) -> void:
	draw_string(get_theme_default_font(), at - Vector2(width * 0.5, 0), s, HORIZONTAL_ALIGNMENT_CENTER, width, px, color)

func _bar(r: Rect2, k: float, c: Color) -> void:
	draw_rect(r.grow(3), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), r.size.y)), c)

func _draw() -> void:
	var sim = main.sim
	if sim == null:
		draw_rect(Rect2(Vector2.ZERO, size), Color("111219"))
		return
	_bar(Rect2(24, 24, 300, 24), sim.hp / sim.max_hp, Color("c94a3f"))
	_text(Vector2(174, 43), "%d / %d" % [ceili(sim.hp), sim.max_hp], 18)
	_bar(Rect2(24, 58, 300, 10), float(sim.xp) / sim.xp_need(), Color("59c7e8"))
	_text(Vector2(364, 66), "Lv %d" % sim.level, 22)
	if sim.boss:
		_text(Vector2(size.x * 0.5, 40), "The Gravekeeper", 26, Color("f2d9a0"), 400)
		_bar(Rect2(size.x * 0.5 - 220, 52, 440, 18), sim.boss.hp / sim.boss.max_hp, Color("b0553f"))
	else:
		_text(Vector2(size.x * 0.5, 48), _clock(maxf(0, sim.BOSS_TIME - sim.time)), 36)
	_text(Vector2(size.x - 170, 48), "%d fps" % Engine.get_frames_per_second(), 18, Color("9a9890"))
	draw_rect(Rect2(size.x - 62, 26, 9, 32), Color.WHITE)
	draw_rect(Rect2(size.x - 44, 26, 9, 32), Color.WHITE)
	if panel:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.05, 0.75))
		return
	for i in SLOTS.size():
		var id: String = sim.skills[i]
		var r: float = SLOTS[i].r
		var c: Vector2 = size + SLOTS[i].at
		var left: float = sim.cooldown[id]
		var ready := left <= 0.0
		draw_circle(c, r, Color(0.08, 0.08, 0.11, 0.85))
		var half := r * 0.62
		draw_texture_rect(_icon(id), Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), false, Color("f2d9a0") if ready else Color(1, 1, 1, 0.18))
		if ready:
			draw_arc(c, r - 3, 0, TAU, 40, Color("e8b54a"), 5.0)
		else:
			draw_arc(c, r - 3, -PI / 2, -PI / 2 + TAU * (1.0 - left / sim.max_cooldown(id)), 32, Color("a8a398"), 5.0)
			_text(c + Vector2(0, 9), "%.1f" % left, 26, Color.WHITE, r * 2)
	if stick_id != -1:
		draw_circle(stick_from, STICK, Color(1, 1, 1, 0.08))
		draw_circle(stick_from + stick * STICK, 34, Color(1, 1, 1, 0.3))
