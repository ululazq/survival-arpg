extends Control
## Touch controls, the in-run display and every menu. Look and tone follow DESIGN.md.

const Data = preload("res://scripts/data.gd")
const Look = preload("res://scripts/look.gd")
const TreeView = preload("res://scripts/tree_view.gd")
const SLOTS := [
	{"key": KEY_SPACE, "at": Vector2(-120, -120), "r": 66.0},
	{"key": KEY_J, "at": Vector2(-275, -95), "r": 56.0},
	{"key": KEY_K, "at": Vector2(-105, -275), "r": 56.0},
]
const SLOT_NAMES := ["Attack", "Skill 1", "Skill 2", "Skill 3", "Passive 1", "Passive 2"]
const STICK := 85.0

var main
var panel: Control
var back := Callable() # what Escape and the phone's back button do on this screen
var stick_id := -1
var stick_from := Vector2.ZERO
var stick := Vector2.ZERO
const TAP := 88.0 # 44 dp on a phone whose short side is 360 dp
var map_level := 0
var slot := 0
var icons := {}
var portraits: Texture2D = load("res://assets/sprites/portraits.png")
var ready_flash := [0.0, 0.0, 0.0]

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	if main.sim:
		for i in 3:
			var left: float = main.sim.cooldown[main.sim.skills[i]]
			ready_flash[i] = 0.35 if left > 0.0 else maxf(0.0, ready_flash[i] - dt)
	queue_redraw()

# --- input -------------------------------------------------------------------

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
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_ESCAPE:
		go_back()
		get_viewport().set_input_as_handled()
		return
	if not playing():
		return
	if ev is InputEventScreenTouch:
		if not ev.pressed:
			if ev.index == stick_id:
				_drop_stick()
			return
		if Rect2(size.x - 110, 0, 110, 92).has_point(ev.position):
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

func go_back() -> void:
	if playing():
		pause()
	elif back.is_valid():
		main.audio.play("tap")
		back.call()

func _drop_stick() -> void:
	stick_id = -1
	stick = Vector2.ZERO

# --- building blocks ---------------------------------------------------------

func _close() -> void:
	if panel:
		panel.queue_free()
		panel = null
	back = Callable()
	_drop_stick()

## Opens an empty screen with side margins wide enough for rounded phone corners.
func _open(on_back := Callable()) -> MarginContainer:
	_close()
	back = on_back
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 48)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 22)
	add_child(m)
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = m
	return m

func _col(parent: Node, gap := 12) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

func _row(parent: Node, gap := 12) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

func _label(parent: Node, text: String, px: int, color := Look.BONE, font: Font = Look.body) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	# Grenze has tall line gaps, so wrapped text is pulled together.
	l.add_theme_constant_override("line_spacing", -int(px * 0.32))
	parent.add_child(l)
	return l

func _wrap(l: Label, width: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

func _button(parent: Node, text: String, action: Callable, box: Vector2, lead := false, chosen := false, sound := "tap") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = box.max(Vector2(TAP, TAP))
	b.add_theme_font_size_override("font_size", 28 if lead else 25)
	Look.dress(b, lead, chosen)
	b.pressed.connect(func():
		main.audio.play(sound)
		action.call())
	parent.add_child(b)
	return b

func _icon(id: String) -> Texture2D:
	# Keep a reference: a texture loaded inside _draw is freed before it reaches the screen.
	if not icons.has(id):
		icons[id] = load("res://assets/icons/%s.svg" % id)
	return icons[id]

func _picture(parent: Node, art: Texture2D, px: Vector2, tint := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = art
	t.custom_minimum_size = px
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.modulate = tint
	t.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

## Button with an icon on the left and up to two lines of text.
func _line(parent: Node, art: String, head: String, sub: String, box: Vector2, chosen: bool, action: Callable) -> Button:
	var b := _button(parent, "", action, box, false, chosen)
	var r := _row(b, 14)
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	_picture(r, _icon(art), Vector2(44, 44), Look.CANDLE if chosen else Look.BONE)
	var t := _col(r, -4)
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(t, head, 23, Look.BONE, Look.strong).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if sub != "":
		_label(t, sub, 19, Look.ASH).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b

func _heading(parent: Node, text: String, leave: Callable) -> HBoxContainer:
	var r := _row(parent, 20)
	_button(r, "Back", leave, Vector2(130, 66))
	_label(r, text, 46, Look.BONE, Look.title).size_flags_horizontal = SIZE_EXPAND_FILL
	return r

func _portrait(id: String) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = portraits
	a.region = Rect2(Data.ATTACKS.keys().find(main.builds[id].attack) * 256, Data.HEROES.keys().find(id) * 256, 256, 256)
	return a

func _equipped_in(i: int) -> String:
	var b: Dictionary = main.build()
	return b.attack if i == 0 else (b.skills[i - 1] if i < 4 else b.passives[i - 4])

func _pool(i: int) -> Dictionary:
	return Data.ATTACKS if i == 0 else (Data.SKILLS if i < 4 else Data.PASSIVES)

# --- menus -------------------------------------------------------------------

func show_title() -> void:
	main.sim = null
	main.view.sim = null
	main.view.queue_redraw()
	main.audio.music("music_night")
	if map_level == 0:
		map_level = main.unlocked
	var sides := _row(_open(), 36)
	var h: Dictionary = Data.HEROES[main.hero]

	var left := _col(sides, 0)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(left, h.name, 68, Look.BONE, Look.title)
	_wrap(_label(left, h.text, 24, Look.ASH), 520).size_flags_horizontal = SIZE_SHRINK_BEGIN
	_picture(left, _portrait(main.hero), Vector2(100, 200)).size_flags_vertical = SIZE_EXPAND_FILL
	var strip := _row(left, 8)
	for id in Data.HEROES:
		var b := _button(strip, "", func():
			main.hero = id
			show_title(), Vector2(84, 92), false, id == main.hero, "equip")
		b.tooltip_text = Data.HEROES[id].name
		var p := _picture(b, _portrait(id), Vector2.ZERO)
		p.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)

	var right := _col(sides, 9)
	right.custom_minimum_size.x = 440
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	for pair in [[0, 4], [1, 5], [2, 3]]:
		var r := _row(right, 9)
		for i in pair:
			var id := _equipped_in(i)
			var b := _line(r, id, _pool(i)[id].name, "", Vector2(0, 68), false, func():
				slot = i
				show_skills())
			b.size_flags_horizontal = SIZE_EXPAND_FILL
	var more := _row(right, 9)
	var points: int = main.points_left()
	_button(more, "Tree, %d to spend" % points if points > 0 else "Tree", show_tree, Vector2(214, 68), false, points > 0, "open").size_flags_horizontal = SIZE_EXPAND_FILL
	_button(more, "Items", show_items, Vector2(105, 68), false, false, "open")
	_button(more, "Settings", show_settings, Vector2(105, 68), false, false, "open")
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	right.add_child(gap)
	var maps := _row(right, 9)
	var shown: Array = []
	var change := func(by: int) -> void:
		map_level = clampi(map_level + by, 1, main.unlocked)
		shown[0].text = "Map level %d" % map_level
		shown[1].disabled = map_level <= 1
		shown[2].disabled = map_level >= main.unlocked
	var less := _button(maps, "-", change.bind(-1), Vector2(80, 68))
	var l := _label(maps, "", 28, Look.BONE, Look.strong)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := _button(maps, "+", change.bind(1), Vector2(80, 68))
	shown.append_array([l, less, plus])
	change.call(0)
	_button(right, "Enter the graveyard", func(): main.start(map_level), Vector2(0, 88), true, false, "bell").grab_focus()

func show_skills() -> void:
	var page := _col(_open(show_title), 16)
	_heading(page, "Skills of the %s" % Data.HEROES[main.hero].name, show_title)
	var body := _row(page, 32)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	var list := _col(body, 8)
	list.custom_minimum_size.x = 290
	for i in 6:
		var id := _equipped_in(i)
		_line(list, id, _pool(i)[id].name, SLOT_NAMES[i], Vector2(290, 84), i == slot, func():
			slot = i
			show_skills())
	var side := _col(body, 14)
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	var now := _equipped_in(slot)
	var info: Dictionary = _pool(slot)[now]
	_label(side, info.name, 34, Look.CANDLE, Look.title)
	var recharge := " Recharges in %s seconds." % String.num(info.cd, 1) if info.has("cd") else ""
	_wrap(_label(side, info.text + recharge, 23), 780).custom_minimum_size.y = 62
	var grid := GridContainer.new()
	grid.columns = 5 if slot == 0 or slot > 3 else 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	side.add_child(grid)
	var pool := _pool(slot)
	var wide := 154.0 if grid.columns == 5 else 128.0
	for id in pool:
		var b := _button(grid, "", func():
			main.equip(slot, id)
			show_skills(), Vector2(wide, 128), false, id == now)
		var c := _col(b, 2)
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
		_picture(c, _icon(id), Vector2(50, 50), Look.CANDLE if id == now else Look.BONE).size_flags_vertical = SIZE_EXPAND_FILL
		var name_label := _label(c, pool[id].name, 19)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if id == now:
			b.grab_focus()

func show_items() -> void:
	var page := _col(_open(show_title), 18)
	_heading(page, "Items, %d of %d worn" % [main.equipped.size(), Data.MAX_EQUIPPED], show_title)
	if main.owned.is_empty():
		_wrap(_label(page, "No items yet. The Gravekeeper drops one each time you defeat him.", 28), 700)
		return
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	page.add_child(grid)
	for id in main.owned:
		var u: Dictionary = Data.UNIQUES[id]
		var worn: bool = id in main.equipped
		var b := _line(grid, id, u.name, u.text, Vector2(385, 132), worn, func():
			main.toggle(id)
			show_items())
		b.disabled = not worn and main.equipped.size() >= Data.MAX_EQUIPPED
	var missing: int = Data.UNIQUES.size() - main.owned.size()
	if missing > 0:
		_label(page, "%d more to find." % missing, 22, Look.ASH)

func show_settings() -> void:
	var page := _col(_open(show_title), 22)
	_heading(page, "Settings", show_title)
	for part in [["Sound", "sound_level"], ["Music", "music_level"]]:
		var r := _row(page, 24)
		_label(r, part[0], 28).custom_minimum_size.x = 160
		var s := HSlider.new()
		s.max_value = 1.0
		s.step = 0.1
		s.value = main.audio.get(part[1])
		s.custom_minimum_size = Vector2(460, TAP)
		s.tooltip_text = part[0]
		var track := Look.slab(Look.STONE, Look.SEAM, 1)
		track.set_content_margin_all(6)
		s.add_theme_stylebox_override("slider", track)
		var filled := Look.slab(Look.CANDLE, Look.CANDLE, 1)
		filled.set_content_margin_all(6)
		s.add_theme_stylebox_override("grabber_area", filled)
		s.add_theme_stylebox_override("grabber_area_highlight", filled)
		r.add_child(s)
		var shown := _label(r, "%d%%" % roundi(s.value * 100), 28)
		s.value_changed.connect(func(v: float):
			main.audio.set(part[1], v)
			shown.text = "%d%%" % roundi(v * 100)
			main.audio.play("tap")
			main.save())
	var r := _row(page, 24)
	_label(r, "Less motion", 28).custom_minimum_size.x = 160
	_button(r, "On" if main.calm else "Off", func():
		main.calm = not main.calm
		main.save()
		show_settings(), Vector2(130, 66), false, main.calm)
	_label(r, "No screen shake, flicker or damage numbers.", 23, Look.ASH)
	_wrap(_label(page, "Models: KayKit by Kay Lousberg (CC0). Impact and RPG sounds: Kenney (CC0). Icons from game-icons.net by Lorc, Delapouite, Carl Olsen, Willdabeast and Skoll (CC BY 3.0). Fonts: Grenze and Grenze Gotisch (OFL). Made with Godot Engine.", 19, Look.ASH), 900)

func show_tree() -> void:
	var row := _row(_open(show_title), 16)
	var tree := TreeView.new()
	tree.main = main
	tree.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(tree)
	var side := _col(row, 12)
	side.custom_minimum_size.x = 250
	_button(side, "Back", show_title, Vector2(250, 66))
	var points := _label(side, "", 28, Look.CANDLE, Look.strong)
	var head := _wrap(_label(side, "", 34, Look.BONE, Look.title), 250)
	var text := _wrap(_label(side, "", 22), 250)
	text.size_flags_vertical = SIZE_EXPAND_FILL
	var act := _button(side, "", func():
		main.toggle_node(tree.picked)
		tree.changed.emit()
		tree.queue_redraw(), Vector2(250, 74), true)
	var refresh := func() -> void:
		var id: String = tree.picked
		var taken: Array = main.build().tree
		points.text = "%d to spend" % main.points_left()
		act.visible = id != "" and tree.Passives.nodes[id].kind != "start"
		if id == "":
			head.text = Data.HEROES[main.hero].name
			text.text = "Tap a stone to read it. Tap it again to take it. Points come from every run, and refunds are free."
			return
		var n: Dictionary = tree.Passives.nodes[id]
		var sector: int = Data.HEROES[main.hero].sector
		head.text = n.name if n.name != "" else ("Start" if n.kind == "start" else "Small stone")
		text.text = n.text if n.kind != "start" else "A hero begins here. Paths of other heroes do not cross it."
		var mine: bool = id in taken
		act.text = "Refund" if mine else "Take"
		act.disabled = not (tree.Passives.can_refund(taken, sector, id) if mine else main.points_left() > 0 and tree.Passives.can_take(taken, sector, id))
	tree.changed.connect(refresh)
	refresh.call()
	var clear := _button(side, "Refund all", func():
		main.build().tree.clear()
		main.save()
		show_tree(), Vector2(250, 66))
	var free := func() -> void: clear.disabled = main.build().tree.is_empty()
	tree.changed.connect(free)
	free.call()

func show_choices() -> void:
	var sim = main.sim
	var c := CenterContainer.new()
	_open().add_child(c)
	var box := _col(c, 20)
	_label(box, "Level %d. Take one." % sim.level, 46, Look.BONE, Look.title)
	var row := _row(box, 18)
	for i in sim.choices.size():
		var id: String = sim.choices[i]
		var u: Dictionary = Data.UPGRADES[id]
		var b := _button(row, "", func():
			_close()
			main.sim.pick(i), Vector2(330, 210), false, false, "equip")
		var t := _col(b, 6)
		t.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 18)
		_label(t, u.name, 32, Look.CANDLE, Look.title)
		var l := _label(t, u.text, 24)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_vertical = SIZE_EXPAND_FILL
		_label(t, "%d of %d" % [sim.up(id) + 1, u.max], 20, Look.ASH)
		# Guards against a thumb already on the screen picking a card by accident.
		b.disabled = true
		get_tree().create_timer(0.35).timeout.connect(func():
			if is_instance_valid(b):
				b.disabled = false
				if i == 0:
					b.grab_focus())

func show_end() -> void:
	var sim = main.sim
	var won: bool = sim.state == "won"
	var c := CenterContainer.new()
	_open(show_title).add_child(c)
	var box := _col(c, 14)
	_label(box, "The Gravekeeper is dead" if won else "You fell", 60, Look.BONE, Look.title)
	_label(box, "Map level %d, %s, %d kills, %d XP" % [sim.level_map, _clock(sim.time), sim.kills, main.gained], 25, Look.ASH)
	if won and main.dropped != "":
		var u: Dictionary = Data.UNIQUES[main.dropped]
		_label(box, "He dropped an item. Tap it to open your items.", 23)
		_line(box, main.dropped, u.name, u.text, Vector2(560, 116), true, show_items)
	var row := _row(box, 12)
	if won and sim.level_map < main.MAX_LEVEL:
		_button(row, "Go to level %d" % (sim.level_map + 1), func():
			map_level = sim.level_map + 1
			main.start(map_level), Vector2(250, 84), true, false, "bell").grab_focus()
		_button(row, "Play level %d again" % sim.level_map, func(): main.start(sim.level_map), Vector2(250, 84))
	else:
		_button(row, "Try level %d again" % sim.level_map, func(): main.start(sim.level_map), Vector2(250, 84), true, false, "bell").grab_focus()
	var points: int = main.points_left()
	if points > 0:
		_button(row, "Tree, %d to spend" % points, show_tree, Vector2(230, 84), false, true)
	_button(row, "Change build", show_title, Vector2(190, 84))

func pause() -> void:
	if not playing() or main.sim.state != "run":
		return
	main.set_process(false)
	var resume := func():
		main.set_process(true)
		_close()
	var c := CenterContainer.new()
	_open(resume).add_child(c)
	var box := _col(c, 14)
	_label(box, "Paused", 60, Look.BONE, Look.title)
	_button(box, "Keep fighting", resume, Vector2(380, 84), true).grab_focus()
	_button(box, "Leave this run", func():
		main.set_process(true)
		show_title(), Vector2(380, 74))
	_label(box, "Leaving gives no XP.", 21, Look.ASH)

func _clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]

# --- in-run display ----------------------------------------------------------

func _text(at: Vector2, s: String, px: int, color := Look.BONE, width := 200.0, font: Font = Look.strong) -> void:
	var from := at - Vector2(width * 0.5, 0)
	draw_string_outline(font, from, s, HORIZONTAL_ALIGNMENT_CENTER, width, px, 6, Color(0.03, 0.03, 0.05, 0.9))
	draw_string(font, from, s, HORIZONTAL_ALIGNMENT_CENTER, width, px, color)

func _bar(r: Rect2, k: float, c: Color) -> void:
	draw_rect(Rect2(r.position - Vector2(3, 3), r.size + Vector2(6, 9)), Look.EDGE)
	draw_rect(r, Look.STONE)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), r.size.y)), c)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), 3)), c.lightened(0.25))

func _draw() -> void:
	var sim = main.sim
	if sim == null:
		_backdrop()
		return
	main.view.draw_dark(self, size)
	_bar(Rect2(28, 24, 300, 26), sim.hp / sim.max_hp, Look.BLOOD)
	_text(Vector2(178, 45), "%d / %d" % [ceili(sim.hp), sim.max_hp], 22)
	_bar(Rect2(28, 64, 300, 8), float(sim.xp) / sim.xp_need(), Color("6fb7cf"))
	_text(Vector2(372, 76), "Lv %d" % sim.level, 24, Look.BONE, 80)
	for i in 2:
		var id: String = sim.passives[i]
		var waiting: bool = id == "stone" and sim.stone_next > 0.0
		draw_texture_rect(_icon(id), Rect2(28 + i * 42, 86, 34, 34), false, Color(1, 1, 1, 0.3) if waiting else Look.BONE)
	if sim.boss:
		_text(Vector2(size.x * 0.5, 42), "The Gravekeeper", 34, Look.BONE, 400, Look.title)
		_bar(Rect2(size.x * 0.5 - 220, 56, 440, 18), sim.boss.hp / sim.boss.max_hp, Look.BLOOD)
	else:
		_text(Vector2(size.x * 0.5, 50), _clock(maxf(0, sim.BOSS_TIME - sim.time)), 40, Look.BONE, 200, Look.title)
	_text(Vector2(size.x - 130, 46), "%d fps" % Engine.get_frames_per_second(), 18, Look.ASH, 90, Look.body)
	draw_rect(Rect2(size.x - 62, 26, 9, 32), Look.BONE)
	draw_rect(Rect2(size.x - 44, 26, 9, 32), Look.BONE)
	if panel:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.04, 0.06, 0.84))
		return
	for i in SLOTS.size():
		var id: String = sim.skills[i]
		var r: float = SLOTS[i].r
		var c: Vector2 = size + SLOTS[i].at
		var left: float = sim.cooldown[id]
		var ready := left <= 0.0
		draw_circle(c + Vector2(0, 5), r, Look.EDGE)
		draw_circle(c, r, Color(0.137, 0.145, 0.176, 0.92))
		var half := r * 0.6
		draw_texture_rect(_icon(id), Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), false, Look.BONE if ready else Color(1, 1, 1, 0.16))
		if ready:
			draw_arc(c, r - 3, 0, TAU, 40, Look.CANDLE, 5.0)
			if ready_flash[i] > 0.0:
				draw_arc(c, r + 14.0 * (1.0 - ready_flash[i] / 0.35), 0, TAU, 40, Color(Look.CANDLE, ready_flash[i] / 0.35), 3.0)
		else:
			draw_arc(c, r - 3, -PI / 2, -PI / 2 + TAU * (1.0 - left / sim.max_cooldown(id)), 32, Look.ASH, 5.0)
			_text(c + Vector2(0, 10), "%.1f" % left, 30, Look.BONE, r * 2)
	if stick_id != -1:
		draw_circle(stick_from, STICK, Color(Look.BONE, 0.1))
		draw_circle(stick_from + stick * STICK, 34, Color(Look.BONE, 0.35))

## Graveyard ground behind the menus, with candlelight where the chosen hero stands.
func _backdrop() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.NIGHT)
	var v = main.view
	var s := 170.0
	for x in ceili(size.x / s):
		for y in ceili(size.y / s):
			draw_texture_rect_region(v.floor_tex, Rect2(x * s, y * s, s, s), Rect2(int(absi(hash(Vector2i(x, y))) % 7 == 0) * 256, 0, 256, 256), Color(0.17, 0.175, 0.21))
	if panel and main.sim == null and not back.is_valid():
		var spot := Vector2(size.x * 0.29, size.y * 0.66)
		draw_texture_rect(v.tex.glow, Rect2(spot - Vector2(430, 300), Vector2(860, 600)), false, Color(0.93, 0.62, 0.25, 0.34))
		for p in [[0, Vector2(-250, 40)], [1, Vector2(240, 60)], [7, Vector2(170, -50)]]:
			draw_texture_rect_region(v.prop_tex, Rect2(spot + p[1] - Vector2(95, 95), Vector2(190, 190)), Rect2(p[0] * 160, 0, 160, 160), Color(0.62, 0.56, 0.52))
