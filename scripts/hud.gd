extends Control
## Touch controls, the in-run display and every menu. Look and tone follow DESIGN.md.

const Data = preload("res://scripts/data.gd")
const Look = preload("res://scripts/look.gd")
const Forms = preload("res://scripts/forms.gd")
const TreeView = preload("res://scripts/tree_view.gd")
const RunHud = preload("res://scripts/run_hud.gd")
## Buttons during a run, movement first. They follow sim.skills.
## The movement skill lies under the resting thumb, the others on one arc around it, all the same way to go.
const SLOTS := [
	{"key": KEY_SPACE, "at": Vector2(-108, -112), "r": 68.0},
	{"key": KEY_J, "at": Vector2(-266, -98), "r": 52.0},
	{"key": KEY_L, "at": Vector2(-222, -224), "r": 52.0},
]
## The main skill works by itself. This button stops it, or holds it back until it is pressed.
const MAIN_SLOT := {"key": KEY_K, "at": Vector2(-99, -270), "r": 48.0}
## Pieces of equipment that carry skills, and "body" for the weapon type and the passive skills.
const PIECES := {"weapon": "Weapon", "armor": "Armor", "helmet": "Helmet", "gloves": "Gloves", "shoes": "Shoes", "body": "Attack, passives"}
const SlotArt = preload("res://scripts/slot_art.gd")
const ChainArt = preload("res://scripts/chain_art.gd")
const NEEDS := {"": "a skill that deals damage", "proj": "a projectile skill", "area": "an area skill", "melee": "a melee skill", "minion": "a minion skill", "use": "a skill that is used in single casts", "lead": "the main skill", "shade": "a skill that is used in single casts, other than Flicker Strike", "aura": "an aura", "cry": "a shout",
	"button": "a skill with a button", "other": "a skill that is neither the main skill nor an aura", "long": "a skill that lasts for a while", "iron": "a physical skill that no rite has changed",
	"restless": "a skill that deals damage in single casts and that no rite has changed", "farhand": "a melee skill other than Flicker Strike"}
const Loot = preload("res://scripts/loot.gd")
const Atlas = preload("res://scripts/atlas.gd")
const STICK := 85.0

var main
var panel: Control
var back := Callable() # what Escape and the phone's back button do on this screen
var stick_id := -1
var main_touch := -1 # finger that holds the button of the main skill
var stick_from := Vector2.ZERO
var stick := Vector2.ZERO
const TAP := 88.0 # 44 dp on a phone whose short side is 360 dp
var map_level := 0
var map_read := ""     # the map that is read on the map screen, which may still be closed
var map_seen := ""     # map item being inspected in show_map_items
var map_break := ""    # map item waiting for a second tap to break
var atlas_seen := "root" # selected stone on the Atlas map tree screen
var item_place := ""   # the place the storage is limited to, empty for all of them
var item_seen := ""    # the item that is read beside the storage
var item_newest := false
var stash_at := 0      # how far the storage is scrolled
var piece := "weapon" # the piece of equipment and its socket that the skill screen shows
var slot := 0
var shelf := "" # "skills" or "supports", empty until the skill screen picks the one that suits the socket
var icons := {}
var portraits: Texture2D = load("res://assets/sprites/portraits.png")
var run_hud: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	run_hud = RunHud.new()
	run_hud.hud = self
	run_hud.main = main
	add_child(run_hud)

func _process(_dt: float) -> void:
	queue_redraw()

# --- input -------------------------------------------------------------------

func playing() -> bool:
	return main.sim != null and panel == null

func begin() -> void:
	_close()
	run_hud.begin()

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
	# Letting go counts even while a menu is open, or the skill would go on alone.
	if ev is InputEventScreenTouch and not ev.pressed and ev.index == main_touch:
		main_touch = -1
		_main_button(false)
	elif ev is InputEventKey and not ev.pressed and ev.physical_keycode == MAIN_SLOT.key:
		_main_button(false)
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
		for i in main.sim.skills.size():
			if ev.position.distance_to(size + SLOTS[i].at) < SLOTS[i].r + 8.0:
				main.sim.use(main.sim.skills[i])
				return
		if ev.position.distance_to(size + MAIN_SLOT.at) < MAIN_SLOT.r + 8.0:
			main_touch = ev.index
			_main_button(true)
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
		for i in main.sim.skills.size():
			if ev.physical_keycode == SLOTS[i].key:
				main.sim.use(main.sim.skills[i])
		if ev.physical_keycode == MAIN_SLOT.key:
			_main_button(true)

## Tapping turns the main skill on or off. With "Hold" in the settings it works only while pressed.
func _main_button(down: bool) -> void:
	if main.sim == null:
		return
	if main.hold_main:
		main.sim.set_main(down)
	elif down:
		main.sim.set_main(not main.sim.main_on)
		main.audio.play("tap")

func go_back() -> void:
	if playing():
		pause()
	elif back.is_valid():
		main.audio.play("tap")
		back.call()
	else:
		show_quit()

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
## An item has its frame, and one with random modifiers also the nails and the colour of its rarity.
func _line(parent: Node, art: String, head: String, sub: String, box: Vector2, chosen: bool, action: Callable, kind := "", grade := -1) -> Button:
	var b := _button(parent, "", action, box, false, chosen)
	var r := _row(b, 14)
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	if kind != "":
		var frame := SlotArt.new()
		frame.kind = kind
		frame.icon = _icon(art)
		frame.rim = Look.CANDLE if grade < 0 else Look.GRADES[grade]
		frame.nails = grade + 1
		frame.custom_minimum_size = Vector2(66, 66)
		r.add_child(frame)
	else:
		_picture(r, _icon(art), Vector2(44, 44), Look.CANDLE if chosen else Look.BONE)
	var t := _col(r, -4)
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(t, head, 23, Look.BONE, Look.strong).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if sub != "":
		_label(t, sub, 19, Look.ASH).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b

## Height a _line needs for its second text, when that text is this wide.
func _line_height(sub: String, width: float) -> float:
	var rows := roundi(Look.body.get_multiline_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, width, 19).y / Look.body.get_height(19))
	return 20.0 + Look.strong.get_height(23) + rows * (Look.body.get_height(19) - 6.0) + 4.0

## Button with a framed icon above a short name. The frame shows what the piece is.
func _tile(parent: Node, art: String, text: String, box: Vector2, chosen: bool, action: Callable, tint := Look.BONE, kind := "skill", caption := "") -> Button:
	var b := _button(parent, "", action, box, false, chosen)
	if kind == "support":
		Look.bare(b)
	var c := _col(b, 0)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
	if caption != "":
		_label(c, caption, 17, Look.ASH).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var frame := SlotArt.new()
	frame.kind = kind
	frame.icon = _icon(art)
	frame.tint = Look.CANDLE if chosen else tint
	frame.rim = Look.CANDLE if chosen or kind == "main" else (Look.CHAIN if tint == Look.BONE else Look.SEAM)
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.custom_minimum_size.y = 46
	c.add_child(frame)
	b.set_meta("frame", frame)
	var l := _label(c, text, 18, Look.CANDLE if chosen and kind == "support" else (Look.BONE if tint == Look.BONE else Look.ASH))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Room for two lines everywhere, so frames in one row line up.
	l.custom_minimum_size.y = 49 if caption == "" else 44
	return b

func _kind_of(i: int) -> String:
	if piece == "body":
		return "weapon" if i == 0 else "passive"
	return _frame_of(main.socket(piece, i))

func _frame_of(id: String) -> String:
	if not Data.SKILLS.has(id):
		return "support"
	if Data.AURAS.has(id):
		return "aura"
	return "main" if main.build().lead == id else "skill"

## What an aura locks, in words. Empty if it does not burn.
func _locks(id: String) -> String:
	for a in main.candles():
		if a.id == id and a.lit:
			if a.from == "hit":
				return "nothing"
			if a.from == "spirit":
				return "%d spirit" % a.lock
			return "%d%% of max %s" % [roundi(a.lock * 100), "soul shield" if a.from == "soul" else "HP"]
	return ""

## All auras of the build together.
func _all_locks() -> String:
	var parts := []
	for from in ["spirit", "hp", "soul"]:
		var sum := 0.0
		for a in main.candles():
			if a.lit and a.from == from:
				sum += a.lock
		if sum > 0.0 and from == "spirit":
			parts.append("%d of %d spirit" % [sum, main.spirit()])
		elif sum > 0.0:
			parts.append("%d%% of %s" % [roundi(sum * 100), "soul shield" if from == "soul" else "HP"])
	return " and ".join(parts) if not parts.is_empty() else "nothing"

## Why an aura does not burn.
func _unlit(id: String) -> String:
	for a in main.candles():
		if a.id == id and a.from == "spirit":
			return "it needs %d spirit, and too little of your %d is left. Blood Wick lets it lock HP instead." % [a.lock, main.spirit()]
		if a.id == id and a.lock > 8.0:
			return "you have no soul shield to lock."
	return "too little is left to lock. One tenth always stays free."

## One socket of the chosen piece. A support that does nothing with any skill beside it is dimmed.
func _slot_tile(parent: Node, i: int, box: Vector2) -> Button:
	var id: String = main.socket(piece, i)
	var b := _tile(parent, id if id != "" else "empty", _what(id).name if id != "" else "Empty", box, i == slot, func():
		slot = i
		shelf = ""
		show_skills(), Look.BONE if id != "" and main.fits(piece, i, id) else Look.SEAM, _kind_of(i))
	return b

func _what(id: String) -> Dictionary:
	for list in [Data.SKILLS, Data.SUPPORTS, Data.WEAPONS, Data.PASSIVES]:
		if list.has(id):
			return Data.main_info(id) if list == Data.SKILLS and main.build().lead == id else list[id]
	return {}

## How a skill comes into play, in a few words.
func _role(id: String) -> String:
	if main.build().lead == id:
		return "main skill"
	if Data.AURAS.has(id):
		return "aura" if _locks(id) != "" else "not lit"
	var trigger: String = main.trigger_of(id)
	if trigger != "":
		return Data.SUPPORTS[trigger].name.trim_prefix("Cast ")
	return "button" if main.pressed().find(id) < Data.BUTTONS else "no button left"

## "Fireball", "Fireball and Nova", "Fireball, Nova and 2 more".
func _names(ids: Array) -> String:
	var names: Array = ids.map(func(id): return Data.SKILLS[id].name)
	if names.size() > 3:
		return "%s, %s and %d more" % [names[0], names[1], names.size() - 2]
	return " and ".join(names) if names.size() < 3 else "%s, %s and %s" % names

## A piece of equipment with its first skill and, below the name, its other sockets.
func _piece_tile(parent: Node, p: String, box: Vector2, chosen: bool, small := false) -> Button:
	var b := _button(parent, "", func():
		piece = p
		slot = 0
		shelf = ""
		show_skills(), box, false, chosen)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	var r := _row(b, 10)
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	var body := p == "body"
	# The main skill stands for its piece, otherwise the first skill does.
	var skills: Array = [] if body else main.link(p).filter(func(k): return Data.SKILLS.has(k))
	var id: String = main.weapon_of(main.hero) if body else ("" if skills.is_empty() else (main.build().lead if main.build().lead in skills else skills[0]))
	var frame := SlotArt.new()
	frame.kind = "weapon" if body else (_frame_of(id) if id != "" else "skill")
	frame.icon = _icon(id if id != "" else "empty")
	frame.tint = Look.BONE if id != "" else Look.SEAM
	frame.rim = Look.CANDLE if frame.kind == "main" else Look.CHAIN
	frame.custom_minimum_size = Vector2(44, 44) if small else Vector2(62, 62)
	r.add_child(frame)
	var t := _col(r, -5)
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	var title: String = (Data.WEAPONS[id].name if body else Data.SKILLS[id].name) if id != "" else "Empty"
	if small:
		_label(t, PIECES[p].get_slice(",", 0), 20, Look.BONE, Look.strong)
		return b
	_label(t, title, 22, Look.BONE, Look.strong).clip_text = true
	var note: String = "no skill" if id == "" else ("" if body else _role(id))
	if skills.size() > 1:
		note = "%d skills" % skills.size()
	# Trouble with any of them shows here, so nothing lies idle unnoticed.
	var idle := false
	for k in skills:
		if _role(k) in ["no button left", "not lit"]:
			note = _role(k)
			idle = true
	_label(t, PIECES[p] if body else "%s, %s" % [PIECES[p], note], 17, Color("ff9d85") if idle else Look.ASH).clip_text = true
	var chain := ChainArt.new()
	if body:
		chain.sockets = main.build().passives.map(func(k): return [_icon(k), true, true, false])
	else:
		var open: int = main.sockets()[p]
		for i in Data.LINKS[p]:
			var k: String = main.socket(p, i)
			if k == "" or k != id:
				chain.sockets.append([_icon(k) if k != "" else null, i < open and k != "" and main.fits(p, i, k), i < open, Data.SKILLS.has(k)])
		# Without a skill there is one hole more than fits beside the others.
		if id == "":
			chain.sockets.pop_back()
	t.add_child(chain)
	return b

## Why a support does nothing now.
func _lacks(id: String) -> String:
	var skills: Array = main.link(piece).filter(func(k): return Data.SKILLS.has(k))
	if skills.is_empty():
		return "this piece holds no skill"
	if id == "hexhand":
		return "it needs a hex and a skill that deals damage in this piece"
	if skills.size() > 1 and Data.SUPPORTS[id].need != "cast" and not Data.Elements.RITES.has(id):
		return "no skill in this piece is %s" % NEEDS[Data.SUPPORTS[id].need]
	var skill: String = skills[0]
	if Data.AURAS.has(skill):
		return "an aura takes only supports made for auras" + (", and Wide Reach" if Data.AURAS[skill].has("r") else "")
	if Data.SUPPORTS[id].need == "cast":
		if main.link(piece).any(func(k): return k != id and Data.SUPPORTS.has(k) and Data.SUPPORTS[k].has("trigger")):
			return "another trigger comes first"
		if skills.size() > 1:
			return "a trigger casts neither the main skill nor movement skills nor auras"
		return "the main skill works by itself" if main.build().lead == skill else "movement skills always need a button"
	if not Data.Elements.RITES.has(id):
		return "it needs %s" % NEEDS[Data.SUPPORTS[id].need]
	var own: String = Data.element(skill)
	if own == "":
		return "this skill deals no damage"
	return "the skill has this element already" if Data.Elements.RITES[id] == own else "another rite comes first"

func _heading(parent: Node, text: String, leave: Callable) -> HBoxContainer:
	var r := _row(parent, 20)
	_button(r, "Back", leave, Vector2(130, 66))
	_label(r, text, 46, Look.BONE, Look.title).size_flags_horizontal = SIZE_EXPAND_FILL
	return r

func _held(id: String) -> String:
	return main.weapon_of(id)

func _portrait(id: String) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = portraits
	a.filter_clip = true
	a.region = Rect2(Data.WEAPONS.keys().find(_held(id)) * 192, Data.HEROES.keys().find(id) * 192, 192, 192)
	return a

## What the list offers for the chosen socket. A socket of a piece takes skills and supports, so there are two shelves.
func _pool() -> Dictionary:
	if piece == "body":
		return Data.WEAPONS if slot == 0 else Data.PASSIVES
	return Data.SKILLS if shelf == "skills" else Data.SUPPORTS

# --- menus -------------------------------------------------------------------

func show_title() -> void:
	main.sim = null
	map_read = ""
	main.view.show_title(main.hero, _held(main.hero))
	main.audio.music("music_night")
	if map_level == 0:
		map_level = main.open_level(main.map_id)
	var sides := _row(_open(), 36)
	var h: Dictionary = Data.HEROES[main.hero]

	var left := _col(sides, 0)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(left, h.name, 68, Look.BONE, Look.title)
	_wrap(_label(left, h.text, 24, Look.ASH), 520).size_flags_horizontal = SIZE_SHRINK_BEGIN
	# The 3D hero stands in this gap.
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	left.add_child(gap)
	var who := _row(left, 12)
	_button(who, "Change hero", show_heroes, Vector2(220, 88), false, false, "open")
	_button(who, "Saved builds", show_builds, Vector2(220, 88), false, false, "open")

	var right := _col(sides, 9)
	right.custom_minimum_size.x = 476
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	# Every piece of equipment shows its skill and the supports hanging from it.
	var pieces := GridContainer.new()
	pieces.columns = 2
	pieces.add_theme_constant_override("h_separation", 9)
	pieces.add_theme_constant_override("v_separation", 9)
	right.add_child(pieces)
	for p in PIECES:
		_piece_tile(pieces, p, Vector2(248, 102), p != "body" and main.build().lead in main.build().links[p])
	var more := _row(right, 9)
	var points: int = main.points_left()
	_button(more, "Tree, %d to spend" % points if points > 0 else "Tree", show_tree, Vector2(214, 68), false, points > 0, "open").size_flags_horizontal = SIZE_EXPAND_FILL
	_button(more, "Items", show_items, Vector2(105, 68), false, false, "open")
	_button(more, "Settings", show_settings, Vector2(105, 68), false, false, "open")
	var place: Dictionary = Data.MAPS[main.map_id]
	_button(right, "%s, level %d. Change map" % [place.name, map_level], show_maps, Vector2(0, 88), false, false, "open")
	_button(right, place.enter, func(): main.start(map_level), Vector2(0, 88), true, false, "bell").grab_focus()

## The Android back key or Escape at the title asks before it ends the game.
func show_quit() -> void:
	var c := CenterContainer.new()
	_open(show_title).add_child(c)
	var box := _col(c, 20)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_label(box, "Leave the game?", 50, Look.BONE, Look.title).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var buttons := _row(box, 16)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_button(buttons, "Stay", show_title, Vector2(200, 88), true).grab_focus()
	_button(buttons, "Quit", main.leave, Vector2(200, 88))

## Every hero as a card. The one looked at stands on the left like on the title, and is only taken with the button below.
func show_heroes(id: String = main.hero) -> void:
	main.view.show_title(id, _held(id))
	var h: Dictionary = Data.HEROES[id]
	var page := _open(show_title)
	page.set_meta("clear", true)
	var sides := _row(page, 36)

	var left := _col(sides, 0)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(left, h.name, 68, Look.BONE, Look.title)
	_wrap(_label(left, h.text, 24, Look.ASH), 520).size_flags_horizontal = SIZE_SHRINK_BEGIN
	var b: Dictionary = main.builds.get(id, h.build)
	var skill := Data.leading(b)
	_label(left, "%d HP, speed %d, main skill %s" % [h.hp, h.speed, Data.SKILLS[skill].name if skill != "" else "none"], 22, Look.BONE, Look.strong)

	var right := _col(sides, 14)
	right.custom_minimum_size.x = 520
	_heading(right, "Heroes", show_title)
	# Room for many more: the list scrolls.
	var list := ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_vertical = SIZE_EXPAND_FILL
	list.scroll_deadzone = 14
	right.add_child(list)
	var cards := GridContainer.new()
	cards.columns = 3
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 10)
	list.add_child(cards)
	for k in Data.HEROES:
		var card := _button(cards, "", func(): show_heroes(k), Vector2(163, 196), false, k == id, "equip")
		card.mouse_filter = MOUSE_FILTER_PASS
		if k == id:
			_bring_into_view(list, card)
		var c := _col(card, 0)
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
		_picture(c, _portrait(k), Vector2.ZERO).size_flags_vertical = SIZE_EXPAND_FILL
		var l := _label(c, Data.HEROES[k].name, 21, Look.CANDLE if k == main.hero else Look.BONE, Look.strong)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(right, "Play as %s" % h.name, func():
		main.hero = id
		main.save()
		show_title(), Vector2(0, 88), true, false, "bell").grab_focus()

## Saved builds on the left, what the chosen one holds on the right. "sure" is the button that waits for a second tap.
func show_builds(at := -1, sure := "", news := "") -> void:
	var all: Array = main.presets
	var mine: int = range(all.size()).filter(func(i): return main.in_use(i)).reduce(func(a, i): return i if a < 0 else a, -1)
	if at < 0:
		at = maxi(mine, 0)
	at = mini(at, all.size() - 1)
	var page := _col(_open(show_title), 14)
	var top := _heading(page, "Saved builds", show_title)
	_label(top, "%d of %d" % [all.size(), main.PRESETS], 25, Look.ASH).size_flags_vertical = SIZE_SHRINK_CENTER
	var full: bool = all.size() >= main.PRESETS
	var add := _button(top, "This build is saved" if mine >= 0 else ("All places are taken" if full else "Save this build"), func():
		show_builds(main.save_preset(), "", "Saved. You can give it a name of your own."), Vector2(270, 88), all.is_empty(), false, "equip")
	add.disabled = mine >= 0 or full
	if all.is_empty():
		_wrap(_label(page, "Nothing is saved yet. A saved build keeps the hero, all sockets, the tree, the passives, the changes of skills and what you wear. Save one here, then try something else and come back with one tap.", 25, Look.ASH), 900)
		add.grab_focus()
		return
	var sides := _row(page, 24)
	sides.size_flags_vertical = SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x = 440
	scroll.scroll_deadzone = 14
	sides.add_child(scroll)
	var list := _col(scroll, 10)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	for i in all.size():
		var b := _line(list, all[i].build.lead, all[i].name, Data.HEROES[all[i].hero].name + (", in use" if i == mine else ""), Vector2(0, 108), i == at, func(): show_builds(i))
		b.mouse_filter = MOUSE_FILTER_PASS
		if i == at:
			_bring_into_view(scroll, b)

	var p: Dictionary = all[at]
	var right := _col(sides, 10)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	var title := _row(right, 14)
	var named := LineEdit.new()
	named.text = p.name
	named.max_length = main.NAME_LETTERS
	named.tooltip_text = "Name of this build"
	named.custom_minimum_size = Vector2(400, TAP)
	Look.dress_field(named)
	# Every letter counts at once, so no way of leaving the page loses the name.
	named.text_changed.connect(func(text: String): main.rename_preset(at, text))
	named.text_submitted.connect(func(_text: String): show_builds(at))
	title.add_child(named)
	_label(title, "Tap the name to change it.", 21, Look.ASH).size_flags_vertical = SIZE_SHRINK_CENTER
	var keys: Array = TreeView.Passives.keystones(p.build.tree).map(func(k): return _keystone_name(k))
	_wrap(_label(right, "%s, %d points in the tree%s" % [Data.HEROES[p.hero].name, p.build.tree.size(), "" if keys.is_empty() else ": " + _some_names(keys, 3)], 23, Look.BONE, Look.strong), 700)
	var skills: Array = p.build.links.values().reduce(func(a, r): return a + r, []).filter(func(k): return Data.SKILLS.has(k) and k != p.build.lead)
	skills.push_front(p.build.lead)
	_frames(right, skills.slice(0, 9).map(func(k): return ["main" if k == p.build.lead else ("aura" if Data.AURAS.has(k) else "skill"), k, -1]))
	_wrap(_label(right, _some_names(skills.map(func(k): return Data.SKILLS[k].name), 5), 21, Look.ASH), 700)
	var gone: Array = main.missing(at)
	var wears: Array = p.gear.keys().filter(func(place): return not place in gone).map(func(place): return p.gear[place])
	if wears.is_empty():
		_label(right, "Wears nothing.", 21, Look.ASH)
	else:
		_frames(right, wears.map(func(id): return ["gear", _item_art(id), _grade(id)]))
	var says := news
	if not gone.is_empty():
		says += (" " if says != "" else "") + "Broken since: %s. You keep what you wear there." % _some_names(gone.map(func(k): return Data.GEAR[k].to_lower()), 3)
	if at != mine and main.would_lose(at):
		says += (" " if says != "" else "") + "The build your %s has now is not saved, and this one takes its place." % Data.HEROES[p.hero].name
	var note := _wrap(_label(right, says, 22, Look.CANDLE), 700)
	note.size_flags_vertical = SIZE_EXPAND_FILL
	var act := _row(right, 12)
	var play := _button(act, "In use" if at == mine else "Take this build", func():
		main.use_preset(at)
		show_title(), Vector2(230, 88), true, false, "bell")
	play.disabled = at == mine
	var over := _button(act, "Tap again to replace" if sure == "over" else "Replace with mine", func():
		if sure != "over":
			show_builds(at, "over", "It keeps its name and takes over what your %s plays and wears now." % Data.HEROES[main.hero].name)
			return
		main.save_preset(at)
		show_builds(at, "", "Replaced."), Vector2(270, 88), false, sure == "over")
	over.disabled = at == mine
	var drop := _button(act, "Tap again" if sure == "gone" else "Delete", func():
		if sure != "gone":
			show_builds(at, "gone", "This deletes the saved build. Your items stay.")
			return
		main.delete_preset(at)
		show_builds(), Vector2(150, 88), false, sure == "gone")
	(over if sure == "over" else (drop if sure == "gone" or play.disabled else play)).grab_focus()

## A row of small frames: [[kind, icon, rarity], ...]
func _frames(parent: Node, parts: Array) -> void:
	var r := _row(parent, 8)
	for part in parts:
		var frame := SlotArt.new()
		frame.kind = part[0]
		frame.icon = _icon(part[1])
		frame.custom_minimum_size = Vector2(68, 68)
		if part[0] == "gear":
			frame.rim = Look.CANDLE if part[2] < 0 else Look.GRADES[part[2]]
			frame.nails = part[2] + 1
		else:
			frame.rim = Look.CANDLE if part[0] == "main" else Look.CHAIN
		r.add_child(frame)

func _some_names(names: Array, most: int) -> String:
	return ", ".join(names.slice(0, most)) + (" and %d more" % (names.size() - most) if names.size() > most else "")

func _keystone_name(key: String) -> String:
	for n in TreeView.Passives.nodes.values():
		if n.get("key", "") == key:
			return n.name
	return key

func _bosses(id: String) -> String:
	var all: Array = Data.MAPS[id].bosses
	return Data.BOSSES[all[0]].name if all.size() == 1 else ("Four bosses in a row" if all.size() == 4 else "Six bosses in a row")

## Why a map is still closed.
func _closed(id: String) -> String:
	var left: Array = Data.MAPS[id].after.filter(func(k): return main.beaten.get(k, 0) == 0)
	if left.size() > 2:
		return "Closed. %d bosses before it still stand." % left.size()
	return "Closed. First defeat %s." % " and ".join(left.map(func(k): return Data.BOSSES[Data.MAPS[k].bosses[0]].name))

const ATLAS_STEP := Vector2(118, 108)

## All maps as places on a road, from the graveyard on the left to the deepest maps on the right. The chosen one is read
## on the right. Closed maps can be read as well, but not entered.
func show_maps() -> void:
	var page := _col(_open(show_title), 12)
	var head := _row(page, 12)
	_button(head, "Back", show_title, Vector2(110, 88))
	var title := _label(head, "Choose a map", 44, Look.BONE, Look.title)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	var pts: int = main.atlas_points()
	var left_pts: int = maxi(0, pts - main.atlas_tree.size())
	_button(head, "Map tree (%d/%d)" % [main.atlas_tree.size(), pts] if left_pts == 0 else "Map tree, %d left" % left_pts, show_atlas_tree, Vector2(240, 88), false, left_pts > 0, "open")
	var row := _row(page, 14)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	if map_read == "" or main.open_level(map_read) > 0:
		map_read = main.map_id
	var here := map_read
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.custom_minimum_size = Vector2(656, 0)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_child(scroll)
	var field := Control.new()
	field.custom_minimum_size = Vector2(ATLAS_STEP.x * 6, ATLAS_STEP.y * 5)
	field.mouse_filter = MOUSE_FILTER_PASS
	scroll.add_child(field)
	var spot := func(id: String) -> Vector2: return (Data.ATLAS[id] + Vector2(0.5, 0.36)) * ATLAS_STEP
	field.draw.connect(func():
		for id in Data.MAPS:
			for from in Data.roads(id):
				# A road is lit once the map it starts from is won.
				var lit: bool = main.beaten.get(from, 0) > 0
				field.draw_line(spot.call(from), spot.call(id), Look.EDGE, 12.0)
				field.draw_line(spot.call(from), spot.call(id), Look.BONE if lit else Look.SEAM, 5.0 if lit else 3.0))
	for id in Data.MAPS:
		var top: int = main.open_level(id)
		var b := _button(field, "", func():
			map_read = id
			if top > 0:
				main.map_id = id
				map_level = top
				if main.active_map != "" and (not main.maps_bag.has(main.active_map) or main.maps_bag[main.active_map].map != id):
					main.active_map = ""
				main.save()
			show_maps(), ATLAS_STEP - Vector2(4, 4), false, false, "open")
		b.mouse_filter = MOUSE_FILTER_PASS
		Look.bare(b)
		b.position = Data.ATLAS[id] * ATLAS_STEP + Vector2(2, 0)
		b.size = b.custom_minimum_size
		b.tooltip_text = Data.MAPS[id].name
		var t := _col(b, -5)
		t.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 2)
		var frame := SlotArt.new()
		frame.kind = "map"
		frame.icon = _icon("p_" + id)
		var stocked: bool = not main.maps_for(id).is_empty()
		frame.tint = Look.CANDLE if id == here else (Look.BONE if top > 0 else Look.SEAM)
		frame.rim = Look.CANDLE if id == here else (Look.BONE if top > 0 else Look.SEAM)
		frame.size_flags_vertical = SIZE_EXPAND_FILL
		t.add_child(frame)
		var won: int = main.beaten.get(id, 0)
		var sub: String = "Lv %d won" % won if won > 0 else ("Not won" if top > 0 else "Closed")
		if stocked and top > 0:
			sub = "%s (%d)" % [sub, main.maps_for(id).size()]
		for says in [[Data.MAPS[id].name.trim_prefix("The "), 16, Look.BONE if top > 0 else Look.ASH], [sub, 15, Look.CANDLE if stocked and id != here else Look.ASH]]:
			var l := _label(t, says[0], says[1], says[2], Look.strong if says[1] == 16 else Look.body)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_color_override("font_outline_color", Look.NIGHT)
			l.add_theme_constant_override("outline_size", 8)
	var place: Dictionary = Data.MAPS[here]
	var top_level: int = main.open_level(here)
	var stone := PanelContainer.new()
	stone.add_theme_stylebox_override("panel", Look.slab(Look.STONE, Look.EDGE, 5, 1))
	stone.get_theme_stylebox("panel").set_content_margin_all(14)
	stone.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(stone)
	var c := _col(stone, 5)
	var wide := 500.0
	_label(c, place.name, 38, Look.BONE, Look.title)
	_label(c, _bosses(here), 22, Look.BONE, Look.strong)
	_wrap(_label(c, place.text, 19, Look.ASH), wide)
	var found: int = place.drops.filter(func(k): return k in main.owned).size()
	# One line for both, because the throne has the longest rules of all maps below it.
	var weak: String = Data.Elements.about(Data.BOSSES[place.bosses[0]]) + ". " if place.bosses.size() == 1 else ""
	_wrap(_label(c, "%sUnique items: %d of %d." % [weak, found, place.drops.size()], 19), wide)
	var rules := _wrap(_label(c, "", 19), wide)
	rules.size_flags_vertical = SIZE_EXPAND_FILL
	rules.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	if top_level == 0:
		rules.text = _closed(here)
		_button(c, "Go to %s" % Data.MAPS[main.map_id].name, func():
			map_read = main.map_id
			show_maps(), Vector2(0, 88)).grab_focus()
		return
	var has_item: bool = main.active_map != "" and main.maps_bag.has(main.active_map) and main.maps_bag[main.active_map].map == here
	var stocked_here: Array = main.maps_for(here)
	var mod_label := "Modifiers: Plain"
	if has_item:
		var mi: Dictionary = main.maps_bag[main.active_map]
		var pct := roundi(Data.map_find(mi.mods, main.atlas_mods()) * 100.0)
		mod_label = "Modifiers: %s (+%d%% finds)" % [Loot.KINDS[mi.kind].name, pct]
	elif not stocked_here.is_empty():
		mod_label = "Modifiers: Plain (%d waiting)" % stocked_here.size()
	_button(c, mod_label, func():
		map_seen = main.active_map if has_item else ""
		map_break = ""
		show_map_items(here), Vector2(0, 88), false, has_item, "open")
	if has_item:
		var mi: Dictionary = main.maps_bag[main.active_map]
		var names: Array = mi.mods.map(func(k): return Data.MAP_MODS[k].name)
		_wrap(_label(c, ", ".join(names), 18, Look.CANDLE), wide)
	var levels := _row(c, 9)
	var shown: Array = []
	var change := func(by: int) -> void:
		if has_item:
			var mi: Dictionary = main.maps_bag[main.active_map]
			var hard: Dictionary = Data.TIERS[Data.tier(mi.level)]
			shown[0].text = "%s, level %d (map item)" % [hard.name, mi.level]
			shown[1].disabled = true
			shown[2].disabled = true
			rules.text = hard.text
			return
		map_level = clampi(map_level + by, 1, top_level)
		var hard: Dictionary = Data.TIERS[Data.tier(map_level)]
		shown[0].text = "%s, level %d" % [hard.name, map_level]
		shown[1].disabled = map_level <= 1
		shown[2].disabled = map_level >= top_level
		rules.text = hard.text
		# On the highest open level, say what opens the next one.
		if map_level == top_level and top_level < Data.MAX_LEVEL:
			var next := "Win here to open level %d of %d." % [top_level + 1, Data.MAX_LEVEL]
			if here == "throne":
				next = "Win level %d in the graveyard, abbey, crypt and wood to meet him there." % (top_level + 1)
			elif main.beaten.get(here, 0) >= top_level:
				next = "Defeat the Hollow King on level %d to open levels %d to %d." % [Data.KING_LEVEL, Data.FREE_LEVEL + 1, Data.MAX_LEVEL]
			rules.text = (hard.text + "\n" + next).strip_edges()
	var less := _button(levels, "-", change.bind(-1), Vector2(88, 88))
	var l := _label(levels, "", 25, Look.BONE, Look.strong)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := _button(levels, "+", change.bind(1), Vector2(88, 88))
	shown.append_array([l, less, plus])
	change.call(0)
	_button(c, place.enter, func(): main.start(map_level), Vector2(0, 88), true, false, "bell").grab_focus()

## Pick, inspect, reroll or break map items carrying modifiers for a chosen map.
func show_map_items(place_id: String) -> void:
	var page := _col(_open(show_maps), 12)
	var head := _row(page, 12)
	_button(head, "Back", show_maps, Vector2(110, 88))
	var title := _label(head, "%s modifiers" % Data.MAPS[place_id].name, 40, Look.BONE, Look.title)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	_label(head, "%d dust" % main.dust, 26, Look.BONE, Look.strong).size_flags_vertical = SIZE_SHRINK_CENTER
	var row := _row(page, 14)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(540, 0)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_child(scroll)
	var list := _col(scroll, 8)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	var plain_on: bool = map_seen == ""
	var pb := _button(list, "Plain (no modifiers)", func():
		map_seen = ""
		map_break = ""
		main.pick_map_item("")
		show_map_items(place_id), Vector2(0, 88), false, plain_on and main.active_map == "")
	pb.mouse_filter = MOUSE_FILTER_PASS
	var mine: Array = main.maps_for(place_id)
	var others: Array = main.maps_bag.keys().filter(func(id): return main.maps_bag[id].map != place_id)
	for id in mine + others:
		var mi: Dictionary = main.maps_bag[id]
		var pct := roundi(Data.map_find(mi.mods, main.atlas_mods()) * 100.0)
		var tag := "%s, Lv %d (+%d%%)" % [Loot.KINDS[mi.kind].name, mi.level, pct]
		if mi.map != place_id:
			tag = "%s: %s" % [Data.MAPS[mi.map].name.trim_prefix("The "), tag]
		var b := _button(list, tag, func():
			map_seen = id
			map_break = ""
			show_map_items(place_id), Vector2(0, 88), false, map_seen == id)
		b.mouse_filter = MOUSE_FILTER_PASS
	var stone := PanelContainer.new()
	stone.add_theme_stylebox_override("panel", Look.slab(Look.STONE, Look.EDGE, 5, 1))
	stone.get_theme_stylebox("panel").set_content_margin_all(18)
	stone.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(stone)
	var c := _col(stone, 8)
	var wide := 600.0
	if map_seen == "" or not main.maps_bag.has(map_seen):
		_label(c, "Plain map", 36, Look.BONE, Look.title)
		_wrap(_label(c, "No extra danger, normal finds. Win maps to collect modified map items.", 22, Look.ASH), wide)
		var empty_note := _wrap(_label(c, "Map items are spent when a run ends, whether you win or fall. Plain maps are always free." if mine.is_empty() else "Pick a map item on the left to inspect its modifiers.", 21), wide)
		empty_note.size_flags_vertical = SIZE_EXPAND_FILL
		empty_note.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_button(c, "Done", show_maps, Vector2(0, 88), true).grab_focus()
		return
	var mi: Dictionary = main.maps_bag[map_seen]
	var pct := roundi(Data.map_find(mi.mods, main.atlas_mods()) * 100.0)
	_label(c, "%s %s" % [Loot.KINDS[mi.kind].name, Data.MAPS[mi.map].name], 34, Look.BONE, Look.title)
	_label(c, "Level %d, +%d%% unique finds. Spent when the run ends." % [mi.level, pct], 21, Look.CANDLE, Look.strong)
	for mod_id in mi.mods:
		var md: Dictionary = Data.MAP_MODS[mod_id]
		_wrap(_label(c, "%s: %s" % [md.name, md.text], 20, Look.BONE), wide)
	var spacer := Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	spacer.mouse_filter = MOUSE_FILTER_IGNORE
	c.add_child(spacer)
	var actions := _row(c, 10)
	var dust_gain: int = roundi(Loot.KINDS[mi.kind].dust * (1.0 + float(main.atlas_mods().get("dust", 0.0))))
	var rr := _button(actions, "Reroll (%d dust)" % Data.MAP_REROLL, func():
		main.reroll_map(map_seen)
		map_break = ""
		show_map_items(place_id), Vector2(0, 88))
	rr.disabled = main.dust < Data.MAP_REROLL
	rr.size_flags_horizontal = SIZE_EXPAND_FILL
	var br := _button(actions, "Tap again to break" if map_break == map_seen else "Break (+%d dust)" % dust_gain, func():
		if map_break == map_seen:
			var doomed := map_seen
			map_seen = ""
			map_break = ""
			main.break_map(doomed)
		else:
			map_break = map_seen
		show_map_items(place_id), Vector2(0, 88))
	br.size_flags_horizontal = SIZE_EXPAND_FILL
	if mi.map == place_id:
		_button(c, "Use for next run", func():
			main.pick_map_item(map_seen)
			show_maps(), Vector2(0, 88), true).grab_focus()
	else:
		_wrap(_label(c, "This map item belongs to %s." % Data.MAPS[mi.map].name, 20, Look.ASH), wide)

const ATLAS_TREE_STEP := Vector2(120, 108)

## PoE-style Atlas map tree: 17 connected stones across 4 branches, unlocked with 1 point per beaten map.
func show_atlas_tree() -> void:
	var page := _col(_open(show_maps), 12)
	var head := _row(page, 12)
	_button(head, "Back", show_maps, Vector2(110, 88))
	var title := _label(head, "Map tree", 44, Look.BONE, Look.title)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	var pts: int = main.atlas_points()
	var spent: int = main.atlas_tree.size()
	var left_pts: int = maxi(0, pts - spent)
	_label(head, "%d of %d points (%d left)" % [spent, pts, left_pts], 24, Look.CANDLE if left_pts > 0 else Look.ASH, Look.strong).size_flags_vertical = SIZE_SHRINK_CENTER
	var clear_b := _button(head, "Clear tree", func():
		main.clear_atlas()
		show_atlas_tree(), Vector2(150, 88))
	clear_b.disabled = spent == 0
	var row := _row(page, 16)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	var field := Control.new()
	field.custom_minimum_size = Vector2(ATLAS_TREE_STEP.x * 5, ATLAS_TREE_STEP.y * 5)
	field.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(field)
	var spot := func(id: String) -> Vector2: return (Atlas.STONES[id].at + Vector2(0.5, 0.5)) * ATLAS_TREE_STEP
	field.draw.connect(func():
		for e in Atlas.EDGES:
			var a: bool = e[0] in main.atlas_tree
			var b: bool = e[1] in main.atlas_tree
			var col := Look.CANDLE if a and b else (Look.BONE if a or b else Look.SEAM)
			field.draw_line(spot.call(e[0]), spot.call(e[1]), Look.EDGE, 12.0)
			field.draw_line(spot.call(e[0]), spot.call(e[1]), col, 5.0 if a and b else 3.0))
	for id in Atlas.STONES:
		var st: Dictionary = Atlas.STONES[id]
		var taken: bool = id in main.atlas_tree
		var reach: bool = (id == Atlas.START) if main.atlas_tree.is_empty() else Atlas.neighbors(id).any(func(k): return k in main.atlas_tree)
		var b := _button(field, "", func():
			atlas_seen = id
			show_atlas_tree(), Vector2(92, 92), false, false, "open")
		Look.bare(b)
		b.position = spot.call(id) - Vector2(46, 46)
		b.size = Vector2(92, 92)
		b.tooltip_text = st.name
		var frame := SlotArt.new()
		frame.kind = "skill" if st.notable else "passive"
		frame.icon = _icon(st.icon)
		frame.tint = Look.CANDLE if taken else (Look.BONE if reach else Look.SEAM)
		frame.rim = Look.CANDLE if id == atlas_seen else (Look.CANDLE if taken else (Look.BONE if reach else Look.SEAM))
		frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
		b.add_child(frame)
	if not Atlas.STONES.has(atlas_seen):
		atlas_seen = Atlas.START
	var sel: Dictionary = Atlas.STONES[atlas_seen]
	var taken: bool = atlas_seen in main.atlas_tree
	var can_add: bool = not taken and left_pts > 0 and Atlas.valid(main.atlas_tree + [atlas_seen])
	var can_drop: bool = taken and Atlas.valid(main.atlas_tree.filter(func(k): return k != atlas_seen))
	var stone := PanelContainer.new()
	stone.add_theme_stylebox_override("panel", Look.slab(Look.STONE, Look.EDGE, 5, 1))
	stone.get_theme_stylebox("panel").set_content_margin_all(18)
	stone.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(stone)
	var c := _col(stone, 10)
	var wide := 520.0
	_label(c, sel.name, 38, Look.BONE, Look.title)
	_label(c, "Notable stone" if sel.notable else "Atlas stone", 21, Look.CANDLE if sel.notable else Look.ASH, Look.strong)
	_wrap(_label(c, sel.text, 23, Look.BONE), wide)
	var note := "Active." if taken else ("Ready to take." if can_add else ("Win a new map for another point." if left_pts == 0 else "Take a stone connected to it first."))
	if taken and not can_drop:
		note = "Active. Remove outer stones before this one."
	var nl := _wrap(_label(c, note, 20, Look.ASH), wide)
	nl.size_flags_vertical = SIZE_EXPAND_FILL
	nl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var act := _button(c, "Remove stone" if taken else "Take stone", func():
		main.toggle_atlas(atlas_seen)
		show_atlas_tree(), Vector2(0, 88), not taken and can_add)
	act.disabled = not (can_drop if taken else can_add)
	if not act.disabled:
		act.grab_focus()

func show_skills() -> void:
	var page := _col(_open(show_title), 12)
	# All pieces stay in view on top. Below them hang the sockets of the chosen one.
	var top := _row(page, 8)
	_button(top, "Back", show_title, Vector2(110, 88))
	for p in PIECES:
		_piece_tile(top, p, Vector2(160, 88), p == piece, true)
	var body := piece == "body"
	var open: int = 3 if body else main.sockets()[piece]
	slot = mini(slot, open - 1)
	var now: String = main.socket(piece, slot)
	var beside: Array = [] if body else main.link(piece).filter(func(k): return Data.SKILLS.has(k))
	if shelf == "":
		shelf = "skills" if Data.SKILLS.has(now) or beside.is_empty() else "supports"
	var is_skill: bool = not body and Data.SKILLS.has(now)
	var lead: bool = is_skill and main.build().lead == now
	var chain := _row(page, 8)
	for i in open:
		var part := _slot_tile(chain, i, Vector2(104, 104))
		if not body:
			part.get_meta("frame").chain_left = i > 0
			part.get_meta("frame").chain_right = i < open - 1
	if not body and open < Data.LINKS[piece]:
		# Only the next closed socket is shown, with what opens it.
		_wrap(_label(chain, "The next socket opens with tree point %d." % Data.opens_at(piece, open), 20, Look.ASH), 150).size_flags_vertical = SIZE_SHRINK_CENTER
	var space := Control.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	space.mouse_filter = MOUSE_FILTER_IGNORE
	chain.add_child(space)
	if is_skill and not lead and Data.MAINS.has(now):
		_button(chain, "Make it the main skill", func():
			main.lead_with(now)
			show_skills(), Vector2(236, 88)).size_flags_vertical = SIZE_SHRINK_CENTER
	if lead:
		_button(chain, "Changes, %d of 2 open" % Forms.AT.filter(func(n): return _level(now) >= n).size(), show_forms.bind(now), Vector2(236, 88), false, false, "open").size_flags_vertical = SIZE_SHRINK_CENTER
	if not body and now != "" and not lead:
		_button(chain, "Take out", func():
			main.equip(piece, slot, "")
			shelf = ""
			show_skills(), Vector2(124, 88)).size_flags_vertical = SIZE_SHRINK_CENTER
	var pool := _pool()
	var works: bool = now == "" or main.fits(piece, slot, now)
	var info: Dictionary = _what(now) if now != "" else {"name": "Empty socket", "text": "Choose a support for %s, or another skill that shares its supports." % _names(beside) if not beside.is_empty() else "Choose any active skill. Supports in the other sockets change it."}
	# Name and text on the left, the two shelves of the list on the right.
	var top_of_list := _row(page, 16)
	var words := _col(top_of_list, 0)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	var heading := _row(words, 16)
	_label(heading, info.name, 34, Look.CANDLE, Look.title)
	var changed: Array = main.helped(piece, slot, now) if not body and now != "" and not is_skill else []
	var about := ""
	if body:
		about = "For the basic attack only" if slot == 0 else "Works by itself"
	elif now != "" and not is_skill:
		about = "Support, changes %s" % _names(changed) if not changed.is_empty() else "Support"
		if Data.SUPPORTS[now].has("trigger") and not changed.is_empty():
			about = "Casts %s" % (_names(changed) + (", one after the other" if changed.size() > 1 else ""))
	elif Data.AURAS.has(now):
		about = "Always burns, needs no button"
	elif now != "":
		about = {"main skill": "Main skill, works by itself", "button": "Has a button", "no button left": "Only %d skills can have a button. Give this one a support that casts it." % Data.BUTTONS}.get(_role(now), "Cast by its support, without a button")
	if not body and now != "":
		about = "Level %d. %s" % [_level(now), about]
	var says := _label(heading, about, 21, Look.ASH if not about.contains("Only %d skills" % Data.BUTTONS) else Color("ff9d85"))
	says.size_flags_vertical = SIZE_SHRINK_CENTER
	says.size_flags_horizontal = SIZE_EXPAND_FILL
	says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not body:
		for kind in ["skills", "supports"]:
			_button(top_of_list, {"skills": "Active skills", "supports": "Supports"}[kind], func():
				shelf = kind
				show_skills(), Vector2(160, 88), false, shelf == kind).size_flags_vertical = SIZE_SHRINK_CENTER
	var text: String = info.text
	if info.has("cd"):
		text += " Recharges in %s seconds." % String.num(info.cd, 1)
	if body and slot == 0 and main.gear.has("weapon"):
		text += " Comes from %s, which you wear." % _item_name(main.gear.weapon)
	if not body and now != "":
		text += " " + _level_text(now)
	if is_skill and Data.element(now) != "":
		var own: String = Data.element(now)
		var turned: String = Data.Elements.turned(own, main.link(piece))
		if turned != "":
			text += " A rite turns it to %s." % Data.Elements.NAMES[turned].to_lower()
		text += " " + Data.Elements.EFFECT[turned if turned != "" else own]
	if not works:
		text += " Does nothing now: %s." % _lacks(now)
	else:
		# An aura and its supports say what it costs.
		for aura in ([now] if is_skill else changed).filter(func(k): return Data.AURAS.has(k)).slice(0, 1):
			works = _locks(aura) != ""
			if works:
				text += " Locks %s. All auras together lock %s." % [_locks(aura), _all_locks()]
			else:
				text += " Not lit: %s" % _unlit(aura)
	_wrap(_label(words, text, 22, Look.BONE if works else Color("ff9d85")), 600).custom_minimum_size.y = 32
	# Long lists scroll. The row that is cut off at the bottom shows that there is more.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	page.add_child(scroll)
	# The focus ring is drawn outside a button and needs this room at the edges of the list.
	var room := MarginContainer.new()
	room.size_flags_horizontal = SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		room.add_theme_constant_override("margin_" + side, 5)
	scroll.add_child(room)
	var list := _col(room, 8)
	for group in _groups(pool):
		if group[0] != "":
			_label(list, group[0], 25, Look.BONE, Look.title)
		var grid := GridContainer.new()
		grid.columns = 9
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		grid.size_flags_horizontal = SIZE_EXPAND_FILL
		list.add_child(grid)
		for id in group[1]:
			# A skill can be used once. Taking one that sits in another socket makes the two change places.
			var elsewhere: Array = Data.LINKS.keys().filter(func(p): return id in main.build().links[p]) if shelf == "skills" and not body else []
			var kind := _kind_of(slot) if body else ("aura" if Data.AURAS.has(id) else ("skill" if shelf == "skills" else "support"))
			var caption := ""
			if kind == "aura":
				# Without spirit the price is paid in HP.
				caption = "%d spirit" % roundi(Data.AURAS[id].lock * Data.SPIRIT_COST) if main.spirit() > 0.0 else "%d%% HP" % roundi(Data.AURAS[id].lock * 100)
			elif not body and main.skill_level(id) > 1:
				caption = "Level %d" % main.skill_level(id)
			if not elsewhere.is_empty() and id != now:
				caption = "In the " + PIECES[elsewhere[0]].to_lower() if elsewhere[0] != piece else "In this piece"
			var b := _tile(grid, id, pool[id].name, Vector2(122, 122), id == now, func():
				main.equip(piece, slot, id)
				show_skills(), Look.BONE if main.fits(piece, slot, id) else Look.SEAM, kind, caption)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			# Lets a finger that starts on a button drag the list.
			b.mouse_filter = MOUSE_FILTER_PASS
			if id == now:
				b.grab_focus()
				_bring_into_view(scroll, b)
		# Keeps the tiles of a short row as wide as those of a full one.
		for i in maxi(0, 9 - group[1].size()):
			var gap := Control.new()
			gap.size_flags_horizontal = SIZE_EXPAND_FILL
			gap.custom_minimum_size.x = 122
			gap.mouse_filter = MOUSE_FILTER_IGNORE
			grid.add_child(gap)

## Active skills are listed by element, so none is overlooked. Supports that fit the skill come first, triggers under their own heading.
func _groups(pool: Dictionary) -> Array:
	var ids: Array = pool.keys()
	if piece == "body":
		return [["", ids]]
	if shelf == "supports":
		var good: Array = ids.filter(func(id): return main.fits(piece, slot, id))
		var casts: Array = ids.filter(func(id): return Data.SUPPORTS[id].has("trigger"))
		return [["Cast by itself when something happens", casts], ["Fits a skill in this piece", good.filter(func(id): return not id in casts)],
			["Does nothing here", ids.filter(func(id): return not id in good and not id in casts)]].filter(func(g): return not g[1].is_empty())
	var out := []
	for el in Data.Elements.NAMES:
		out.append([Data.Elements.NAMES[el], ids.filter(func(id): return Data.element(id) == el and not id in Data.MOVES)])
	out.append(["Movement", ids.filter(func(id): return id in Data.MOVES)])
	out.append(["Auras: always burn and lock spirit", ids.filter(func(id): return Data.AURAS.has(id) and not Data.AURAS[id].has("r"))])
	out.append(["Hexes: auras that weaken enemies near you", ids.filter(func(id): return Data.AURAS.has(id) and Data.AURAS[id].has("r"))])
	out.append(["Shouts", ids.filter(func(id): return id in Data.CRIES)])
	out.append(["Help without damage", ids.filter(func(id): return Data.element(id) == "" and not id in Data.MOVES and not Data.AURAS.has(id) and not id in Data.CRIES)])
	return out.filter(func(g): return not g[1].is_empty())

## The two steps at which the main skill takes one of two forms. A choice may be made before its step opens.
func show_forms(id: String, focus := -1) -> void:
	var page := _col(_open(show_skills), 14)
	var top := _heading(page, "Changes of %s" % Data.SKILLS[id].name, show_skills)
	_label(top, "Level %d" % _level(id), 25, Look.BONE, Look.strong).size_flags_vertical = SIZE_SHRINK_CENTER
	var picked: Array = main.forms(id)
	for step in Forms.AT.size():
		var open: bool = _level(id) >= Forms.AT[step]
		var line := _row(page, 16)
		_label(line, "From level %d" % Forms.AT[step], 32, Look.CANDLE if open else Look.ASH, Look.title)
		_label(line, "Works now" if open else "Closed until the skill reaches this level. You can choose ahead.", 22, Look.ASH).size_flags_vertical = SIZE_SHRINK_CENTER
		var pair := _row(page, 14)
		pair.size_flags_vertical = SIZE_EXPAND_FILL
		for i in 2:
			var form: Array = Forms.ALL[id][step][i]
			var mine: bool = picked[step] == i
			var b := _button(pair, "", func():
				main.take_form(id, step, i)
				show_forms(id, step), Vector2(0, 170), false, mine, "equip")
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.tooltip_text = form[0]
			var words := _col(b, 2)
			words.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 18)
			words.alignment = BoxContainer.ALIGNMENT_CENTER
			_label(words, form[0] + (", chosen" if mine else ""), 30, Look.CANDLE if mine else Look.BONE, Look.title)
			_label(words, Forms.text(id, form[1]), 23).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if mine and step == maxi(focus, 0):
				b.grab_focus()
	_wrap(_label(page, "One of the two works at a time. Changing it is free. These work only while the skill is your main skill.", 21, Look.ASH), 900)

## Level of a skill or support of the build, with what items and Old Master add.
func _level(id: String) -> int:
	var mods: Dictionary = main.bonuses()
	if Data.SUPPORTS.has(id):
		return Data.support_level(id, main.skill_levels(), mods)
	for part in main.parts():
		if part.id == id:
			return Data.skill_level(id, part.place, part.supports, main.skill_levels(), mods)
	return main.skill_level(id)

func _level_text(id: String) -> String:
	match id:
		"lamplight": return "At this level: %d%% less." % (12 + _level(id))
		"mentor": return "At this level: %d levels." % (4 + _level(id) / 4)
	return Data.level_text(id)

func _bring_into_view(scroll: ScrollContainer, b: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll) and is_instance_valid(b):
		scroll.ensure_control_visible(b)
		if b.get_global_rect().end.y > scroll.get_global_rect().end.y - 6.0:
			scroll.scroll_vertical += 8 # the focus ring below it

func _home_of(id: String) -> String:
	for k in Data.MAPS:
		if id in Data.MAPS[k].drops:
			return Data.MAPS[k].name
	return ""

## What an item does, with its plain bonuses and those of its rank.
func _item_text(id: String) -> String:
	if main.bag.has(id):
		var item: Dictionary = main.bag[id]
		var says: String = "%s, level %d. %s." % [Loot.KINDS[item.kind].name, item.level, TreeView.Passives.describe(Loot.mods(item)).replace("\n", ", ")]
		return says + (" " + Loot.POWERS[item.power] if item.has("power") else "")
	var u: Dictionary = Data.UNIQUES[id]
	var out: String = u.text
	var mods: Dictionary = u.get("mods", {}).duplicate()
	for l in main.extras.get(id, {"lines": []}).lines:
		mods[l[0]] = mods.get(l[0], 0.0) + l[2]
	if not mods.is_empty():
		out += " " + TreeView.Passives.describe(mods).replace("\n", ", ") + "."
	var more: int = main.rank(id) - 1
	if more > 0:
		out += " Rank: +%d%% damage, +%d%% max HP." % [3 * more, 2 * more]
	return out

## The icon of an item. Those from the bag show their place, and weapons their kind.
func _item_art(id: String) -> String:
	if not main.bag.has(id):
		return id
	return Loot.BASES[main.bag[id].base].get("type", "s_" + main.slot_of(id))

func _grade(id: String) -> int:
	return main.bag[id].kind if main.bag.has(id) else -1

func _item_name(id: String) -> String:
	if main.bag.has(id):
		return Loot.name_of(main.bag[id])
	var r: int = main.rank(id)
	return Data.UNIQUES[id].name + (", rank %d" % r if r > 1 else "")

## Order in the storage: mythic, legendary, unique, then the simpler ones.
func _worth(id: String) -> float:
	return float(main.bag[id].kind) if main.bag.has(id) else 2.5

## What the storage shows: everything, or what fits one place. Those worn are among them.
func _stash() -> Array:
	var out: Array = main.owned.filter(func(id): return Data.UNIQUES.has(id)) + main.bag.keys()
	if item_place != "":
		out = out.filter(func(id): return main.slot_of(id) == item_place)
	# Found last comes first. Ids from the bag count up, unique items keep the order they were found in and follow.
	var age := {}
	for i in out.size():
		age[out[i]] = i
	out.sort_custom(func(a, b):
		if not item_newest and _worth(a) != _worth(b):
			return _worth(a) > _worth(b)
		if not item_newest and main.bag.has(a) and main.bag[a].level != main.bag[b].level:
			return main.bag[a].level > main.bag[b].level
		return age[a] > age[b])
	return out

## Plain bonuses of an item, with its random lines and its rank.
func _numbers(id: String) -> Dictionary:
	if main.bag.has(id):
		return Loot.mods(main.bag[id])
	var out: Dictionary = Data.UNIQUES[id].get("mods", {}).duplicate()
	for l in main.extras.get(id, {"lines": []}).lines:
		out[l[0]] = out.get(l[0], 0.0) + l[2]
	var more: int = main.rank(id) - 1
	if more > 0:
		out.dmg = out.get("dmg", 0.0) + 0.03 * more
		out.hp = out.get("hp", 0.0) + 0.02 * more
	return out

## The rule of an item that no number says. Empty if it has none.
func _rule(id: String) -> String:
	if main.bag.has(id):
		return Loot.POWERS[main.bag[id].power] if main.bag[id].has("power") else ""
	return Data.UNIQUES[id].text

func _what_kind(id: String) -> String:
	var place: String = Data.GEAR[main.slot_of(id)].to_lower()
	if main.bag.has(id):
		return "%s %s, level %d" % [Loot.KINDS[_grade(id)].name, place, main.bag[id].level]
	return "Unique %s" % place

## One framed item in the storage or on the body.
func _item_frame(parent: Node, id: String, known := true) -> Control:
	var frame := SlotArt.new()
	frame.kind = "gear"
	frame.icon = _icon(_item_art(id))
	var grade := _grade(id)
	frame.tint = Look.BONE if known else Look.SEAM
	frame.rim = Look.SEAM if not known else (Look.CANDLE if grade < 0 else Look.GRADES[grade])
	frame.nails = grade + 1
	parent.add_child(frame)
	return frame

## The storage: what the hero wears on the left like a body, everything found in the middle, and the item that was tapped
## on the right, compared with what is worn in its place.
func show_items() -> void:
	var page := _col(_open(show_title), 16)
	var top := _heading(page, "Items", show_title)
	_label(top, "%d dust, %d of %d in the bag" % [main.dust, main.bag.size(), Loot.BAG], 23, Look.BONE, Look.strong).size_flags_vertical = SIZE_SHRINK_CENTER
	_button(top, "All places", func():
		item_place = ""
		stash_at = 0
		show_items(), Vector2(150, 88), false, item_place == "")
	_button(top, "Newest first" if item_newest else "Rarest first", func():
		item_newest = not item_newest
		stash_at = 0
		show_items(), Vector2(170, 88))
	_button(top, "Break items", show_breaking, Vector2(160, 88), false, false, "open")
	var row := _row(page, 22)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	var here := _stash()
	var lost: Array = [] if item_place == "" else Data.UNIQUES.keys().filter(func(id): return Data.UNIQUES[id].slot == item_place and not id in main.owned)
	if not item_seen in here and not item_seen in lost:
		item_seen = main.gear.get(item_place, here[0] if not here.is_empty() else "")
	var body := GridContainer.new()
	body.columns = 3
	body.add_theme_constant_override("h_separation", 8)
	body.add_theme_constant_override("v_separation", 8)
	body.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(body)
	for p in ["earring", "helmet", "necklace", "weapon", "armor", "gloves", "ring", "belt", "shoes"]:
		var id: String = main.gear.get(p, "")
		var b := _button(body, "", func():
			item_place = p
			item_seen = main.gear.get(p, "")
			stash_at = 0
			show_items(), Vector2(104, 150), false, p == item_place)
		b.tooltip_text = _item_name(id) if id != "" else "Nothing worn"
		var t := _col(b, 2)
		t.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
		var frame: Control
		if id != "":
			frame = _item_frame(t, id)
		else:
			frame = SlotArt.new()
			frame.kind = "gear"
			frame.icon = _icon("sword" if p == "weapon" else "s_" + p)
			frame.tint = Look.SEAM
			t.add_child(frame)
		frame.size_flags_vertical = SIZE_EXPAND_FILL
		_label(t, Data.GEAR[p], 19, Look.BONE if id != "" else Look.ASH).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x = 482
	scroll.scroll_deadzone = 14
	row.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	for id in here + lost:
		var b := _button(grid, "", func():
			item_seen = id
			stash_at = scroll.scroll_vertical
			show_items(), Vector2(88, 88), false, id == item_seen)
		b.tooltip_text = _item_name(id)
		# Lets a finger that starts on an item drag the list.
		b.mouse_filter = MOUSE_FILTER_PASS
		var frame := _item_frame(b, id, id in here)
		frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 5)
		frame.worn = id in main.gear.values()
		if id == item_seen:
			b.grab_focus()
	if here.is_empty() and lost.is_empty():
		_wrap(_label(grid, "Nothing found yet. Slain enemies leave items on the ground. Walk over them to pick them up.", 23, Look.ASH), 460)
	_scroll_to(scroll, stash_at)
	var stone := PanelContainer.new()
	stone.add_theme_stylebox_override("panel", Look.slab(Look.STONE, Look.EDGE, 5, 1))
	stone.get_theme_stylebox("panel").set_content_margin_all(14)
	stone.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(stone)
	if item_seen == "":
		_wrap(_label(stone, "Tap an item to read it here." if not here.is_empty() else "No items yet.", 23, Look.ASH), 290).size_flags_vertical = SIZE_SHRINK_BEGIN
	else:
		_item_page(_col(stone, 6), item_seen, item_seen in here)

func _scroll_to(scroll: ScrollContainer, at: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = at

## Everything about one item, and what changes when it is worn instead of the present one.
func _item_page(page: Control, id: String, known: bool) -> void:
	var wide := 290.0
	_wrap(_label(page, _item_name(id), 28, Look.BONE, Look.title), wide)
	var grade := _grade(id)
	_wrap(_label(page, _what_kind(id), 20, Look.CANDLE if grade < 0 else Look.GRADES[grade], Look.strong), wide)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(scroll)
	var text := _col(scroll, 7)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	wide -= 14.0 # room for the scroll bar
	if _rule(id) != "":
		_wrap(_label(text, _rule(id), 21), wide)
	var mine := _numbers(id)
	if not mine.is_empty():
		_wrap(_label(text, TreeView.Passives.describe(mine), 21), wide)
	if id == "names":
		for k in Data.ELITES:
			var lent: Dictionary = Data.ELITES[k]
			_wrap(_label(text, "%s: %s." % [lent.name, lent.get("text", TreeView.Passives.describe(lent.gain).replace("\n", ", "))], 19, Look.ASH), wide)
	if not known:
		_wrap(_label(text, "Not found yet. %s." % _home_of(id), 21, Look.ASH), wide)
		return
	var place: String = main.slot_of(id)
	var worn: String = main.gear.get(place, "")
	if worn != "" and worn != id:
		var gain := {}
		var lose := {}
		var old := _numbers(worn)
		for k in mine.merged(old):
			var by: float = mine.get(k, 0.0) - old.get(k, 0.0)
			# What is too small to be seen in the text is left out.
			if by >= 0.005:
				gain[k] = by
			elif by <= -0.005:
				lose[k] = -by
		_wrap(_label(text, "Instead of %s" % _item_name(worn), 21, Look.ASH, Look.strong), wide)
		if not gain.is_empty():
			_wrap(_label(text, "More: " + TreeView.Passives.describe(gain).replace("\n", ", "), 20), wide)
		var less: String = TreeView.Passives.describe(lose).replace("\n", ", ").replace("+", "")
		if _rule(worn) != "":
			less = (less + ". " if less != "" else "") + _rule(worn)
		if less != "":
			_wrap(_label(text, "Lost: " + less, 20, Look.ASH), wide)
	var needed: Array = main.presets_with(id)
	if not needed.is_empty():
		_wrap(_label(text, "Part of your saved build %s." % _some_names(needed, 2), 19, Look.ASH), wide)
	var acts := _row(page, 8)
	var wear := _button(acts, "Take off" if worn == id else "Wear", func():
		stash_at = _stash_now()
		main.toggle(id)
		show_items(), Vector2(140, 88), worn != id, false, "equip")
	wear.size_flags_horizontal = SIZE_EXPAND_FILL
	var change := _button(acts, "Change", func():
		stash_at = _stash_now()
		show_item(id), Vector2(140, 88), false, false, "open")
	change.size_flags_horizontal = SIZE_EXPAND_FILL
	change.tooltip_text = "Change " + _item_name(id)

func _stash_now() -> int:
	for s in panel.find_children("*", "ScrollContainer", true, false):
		return s.scroll_vertical
	return 0

## One item on the bench: each random modifier can be rolled again for dust.
func show_item(id: String, sure := false) -> void:
	var page := _col(_open(show_items), 14)
	var top := _heading(page, _item_name(id), show_items)
	_label(top, "%d dust" % main.dust, 25, Look.BONE, Look.strong).size_flags_vertical = SIZE_SHRINK_CENTER
	var grade := _grade(id)
	var sides := _row(page, 36)
	sides.size_flags_vertical = SIZE_EXPAND_FILL
	var left := _col(sides, 10)
	left.custom_minimum_size.x = 300
	var frame := SlotArt.new()
	frame.kind = "gear"
	frame.icon = _icon(_item_art(id))
	frame.rim = Look.CANDLE if grade < 0 else Look.GRADES[grade]
	frame.nails = grade + 1
	frame.custom_minimum_size = Vector2(300, 210)
	left.add_child(frame)
	var word := _label(left, "Unique %s" % Data.GEAR[main.slot_of(id)].to_lower() if grade < 0 else "%s %s, level %d" % [Loot.KINDS[grade].name, Data.GEAR[main.slot_of(id)].to_lower(), main.bag[id].level], 25, Look.CANDLE if grade < 0 else Look.GRADES[grade], Look.strong)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var worn: bool = main.gear.get(main.slot_of(id), "") == id
	_button(left, "Take off" if worn else "Wear", func():
		main.toggle(id)
		show_item(id), Vector2(0, 88), not worn, worn, "equip").grab_focus()
	if grade >= 0:
		_button(left, "Tap again to break it" if sure else "Break for %d dust" % Loot.KINDS[grade].dust, func():
			if not sure:
				show_item(id, true)
				return
			main.break_item(id)
			main.audio.play("equip")
			main.save()
			show_items(), Vector2(0, 88), false, sure)

	var right := _col(sides, 10)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	var fixed: Dictionary = Data.UNIQUES[id].get("mods", {}) if grade < 0 else Loot.BASES[main.bag[id].base].mods
	var always: String = TreeView.Passives.describe(fixed).replace("\n", ", ")
	if grade < 0:
		_wrap(_label(right, Data.UNIQUES[id].text, 25), 700)
	if always != "":
		_wrap(_label(right, "Always: %s." % always, 22, Look.ASH), 700)
	var item: Dictionary = main.extras.get(id, {"lines": []}) if grade < 0 else main.bag[id]
	var cost: int = main.again_cost(id)
	var rows: Array = item.lines.map(func(l): return [Loot.line_text(l, maxi(0, grade)), "Tier %d of %d" % [l[1] + 1, Loot.TIERS.size()]])
	if item.has("power"):
		rows.append([Loot.POWERS[item.power], "Mythic power"])
	for i in rows.size():
		var line := _row(right, 14)
		var t := _col(line, -4)
		t.alignment = BoxContainer.ALIGNMENT_CENTER
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		_label(t, rows[i][0], 25, Look.BONE, Look.strong).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label(t, rows[i][1], 20, Look.ASH)
		var b := _button(line, "Roll again, %d dust" % cost, func():
			main.roll_again(id, i)
			show_item(id), Vector2(236, 88))
		b.disabled = main.dust < cost
	var hint := "A new roll uses the level the item was found on." if grade >= 0 else "A new roll uses the hardest level you have won. From rank 3 on a unique item has two random modifiers."
	var needed: Array = main.presets_with(id)
	if not needed.is_empty():
		hint = "Part of your saved build %s. " % _some_names(needed, 2) + hint
	_wrap(_label(right, ("Too little dust. Break items to get more. " if main.dust < cost else "") + hint, 21, Look.ASH), 700)

## Breaks all items of a rarity that nobody wears, now or always as soon as a run ends.
func show_breaking(sure := -1) -> void:
	var page := _col(_open(show_items), 12)
	var top := _heading(page, "Break items", show_items)
	_label(top, "%d dust" % main.dust, 25, Look.BONE, Look.strong).size_flags_vertical = SIZE_SHRINK_CENTER
	_wrap(_label(page, "Dust pays for new modifiers. What you wear or keep in a saved build is never broken here, and unique items cannot be. The bag holds %d items, the rest turns to dust." % Loot.BAG, 23, Look.ASH), 1100)
	for i in Loot.KINDS.size():
		var line := _row(page, 14)
		var frame := SlotArt.new()
		frame.kind = "gear"
		frame.icon = _icon("s_ring")
		frame.rim = Look.GRADES[i]
		frame.nails = i + 1
		frame.custom_minimum_size = Vector2(76, 88)
		line.add_child(frame)
		var n: int = main.loose(i).size()
		var t := _col(line, -4)
		t.alignment = BoxContainer.ALIGNMENT_CENTER
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		_label(t, Loot.KINDS[i].name, 27, Look.GRADES[i], Look.strong)
		_label(t, "%d in the bag and not in use, %d dust each" % [n, Loot.KINDS[i].dust], 21, Look.ASH)
		var always: bool = main.auto_break[i]
		_button(line, "New ones: %s" % ("break" if always else "keep"), func():
			main.auto_break[i] = not always
			main.save()
			show_breaking(), Vector2(230, 88), false, always).tooltip_text = Loot.KINDS[i].name + " after a run"
		var b := _button(line, "Tap again: %d for %d dust" % [n, n * Loot.KINDS[i].dust] if sure == i else "Break all %s" % Loot.KINDS[i].name.to_lower(), func():
			if sure != i:
				show_breaking(i)
				return
			main.break_all(i)
			show_breaking(), Vector2(290, 88), false, sure == i)
		b.disabled = n == 0

## What a set of progress is worth, in a few lines. Used to compare a code with the progress on this phone.
func _reached(p: Dictionary) -> String:
	var won: Array = p.beaten.keys().filter(func(id): return Data.MAPS.has(id))
	var best := "No map won yet"
	if not won.is_empty():
		won.sort_custom(func(a, b): return p.beaten[a] > p.beaten[b])
		best = "%d of %d maps won, best: %s, level %d" % [won.size(), Data.MAPS.size(), Data.MAPS[won[0]].name, p.beaten[won[0]]]
	return "%s\n%d points for the tree\n%d unique items, %d other items, %d dust" % [best, main.points_for(p.xp), p.owned.size(), p.bag.size(), p.dust]

## Keeps progress outside the game. text is what was pasted, news what has just happened.
func show_code(text = null, news := "") -> void:
	var page := _col(_open(show_settings), 14)
	_heading(page, "Progress code", show_settings)
	_wrap(_label(page, "A code holds everything you have reached: levels, points, builds, items and skill levels. Keep it in a note or a message to yourself, or load it on another phone.", 23, Look.ASH), 1100)
	var row := _row(page, 40)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	var mine := _col(row, 10)
	mine.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(mine, "On this phone", 34, Look.BONE, Look.title)
	_wrap(_label(mine, _reached(main.progress()), 23), 500)
	var said := _label(mine, news, 23, Look.CANDLE, Look.strong)
	var copy := _button(mine, "Copy my code", func():
		var code: String = main.Code.write(main.progress())
		DisplayServer.clipboard_set(code)
		said.text = "Copied. %d letters, so paste it, do not type it." % code.length(), Vector2(300, 88), text == null)
	copy.size_flags_horizontal = SIZE_SHRINK_BEGIN
	copy.grab_focus()
	var other := _col(row, 10)
	other.size_flags_horizontal = SIZE_EXPAND_FILL
	var found: Array = [{}, ""] if text == null else main.Code.read(text)
	_label(other, "Load a code" if found[0].is_empty() else "In this code", 34, Look.BONE, Look.title)
	if found[0].is_empty():
		_wrap(_label(other, "Copy a code in another app, then paste it here. You see what is in it before anything changes." if found[1] == "" else found[1], 23, Look.ASH if found[1] == "" else Look.BONE), 500)
		_button(other, "Paste a code", func(): show_code(DisplayServer.clipboard_get()), Vector2(300, 88)).size_flags_horizontal = SIZE_SHRINK_BEGIN
		return
	_wrap(_label(other, _reached(found[0]), 23), 500)
	_wrap(_label(other, "This replaces the progress on this phone. Copy your own code first if you want to keep it.", 23, Look.ASH), 500)
	var choice := _row(other, 12)
	_button(choice, "Replace my progress", func():
		main.load_progress(found[0])
		map_level = 0
		show_code(null, "Progress loaded."), Vector2(300, 88), true, false, "equip")
	_button(choice, "Keep mine", func(): show_code(), Vector2(170, 88))

func show_settings() -> void:
	var page := _col(_open(show_title), 12)
	var top := _heading(page, "Settings", show_title)
	_label(top, "Progress is saved.", 23, Look.ASH).size_flags_vertical = SIZE_SHRINK_CENTER
	_button(top, "Progress code", show_code, Vector2(220, 88))
	_button(top, "Quit game", main.leave, Vector2(190, 88))
	var loud := _row(page, 24)
	for part in [["Sound", "sound_level", 160], ["Music", "music_level", 90]]:
		var r := loud
		_label(r, part[0], 28).custom_minimum_size.x = part[2]
		var s := HSlider.new()
		s.max_value = 1.0
		s.step = 0.1
		s.value = main.audio.get(part[1])
		s.custom_minimum_size = Vector2(320, TAP)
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
		# Wide enough for 100%, so the row does not jump.
		shown.custom_minimum_size.x = 84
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
	_label(r, "No screen shake, flicker, drifting leaves or damage numbers.", 23, Look.ASH)
	var way := _row(page, 24)
	_label(way, "Main skill", 28).custom_minimum_size.x = 160
	_button(way, "Hold" if main.hold_main else "Tap", func():
		main.hold_main = not main.hold_main
		main.save()
		show_settings(), Vector2(130, 66), false, main.hold_main)
	_label(way, "It works only while you hold its button." if main.hold_main else "It works by itself. Tap its button to stop or start it.", 23, Look.ASH)
	var worn := _row(page, 24)
	_label(worn, "Equipment", 28).custom_minimum_size.x = 160
	_button(worn, "Shown" if main.dressed else "Hidden", func():
		main.dressed = not main.dressed
		main.save()
		show_settings(), Vector2(130, 66), false, main.dressed)
	_label(worn, "Your hero wears what you equip. Rings and earrings are too small to see." if main.dressed else "Your hero keeps the look they came with.", 23, Look.ASH)
	var art := _row(page, 24)
	_label(art, "Graphics", 28).custom_minimum_size.x = 160
	var steps := _row(art, 8)
	for i in 3:
		_button(steps, ["Low", "Medium", "High"][i], func():
			main.looks = i
			main.save()
			main.view.apply_looks()
			show_settings(), Vector2(130, 66), false, main.looks == i)
	_label(art, ["Simple effects. Choose it if the game stutters.", "New effects, grass and mist.", "More grass, puddles and a sharper picture."][main.looks], 23, Look.ASH)
	_wrap(_label(page, "Animations and some props: KayKit by Kay Lousberg (CC0). Impact and RPG sounds: Kenney (CC0). Icons from game-icons.net by Lorc, Delapouite, Carl Olsen, Willdabeast, Sbed and Skoll (CC BY 3.0). Fonts: Grenze and Grenze Gotisch (OFL). Made with Godot Engine.", 19, Look.ASH), 900)

func show_tree() -> void:
	var row := _row(_open(show_title), 16)
	var tree := TreeView.new()
	tree.main = main
	tree.hud = self
	tree.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(tree)
	var side := _col(row, 12)
	side.custom_minimum_size.x = 280
	_button(side, "Back", show_title, Vector2(250, 66))
	var points := _label(side, "", 28, Look.CANDLE, Look.strong)
	var head := _wrap(_label(side, "", 34, Look.BONE, Look.title), 250)
	var text := _wrap(_label(side, "", 22), 250)
	text.size_flags_vertical = SIZE_EXPAND_FILL
	var lens := _row(side, 8)
	_button(lens, "-", func(): tree.set_zoom(tree.zoom / 1.25), Vector2(78, 88))
	_button(lens, "+", func(): tree.set_zoom(tree.zoom * 1.25), Vector2(78, 88))
	_button(lens, "All", tree.show_all, Vector2(78, 88))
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
			text.text = "Tap a stone to read it, tap it again to take it. Drag to move, pinch to zoom. Refunds are free."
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
	var before_duel: bool = sim.duel and sim.boss == null and sim.fallen == 0
	_label(box, "Before the duel. Take one, %d left." % (sim.gifts + 1) if before_duel else "Level %d. Take one." % sim.level, 46, Look.BONE, Look.title)
	var row := _row(box, 14)
	var wide := 330 if sim.choices.size() < 4 else 284
	for i in sim.choices.size():
		var id: String = sim.choices[i]
		var u: Dictionary = Data.UPGRADES[id]
		var b := _button(row, "", func():
			_close()
			main.sim.pick(i), Vector2(wide, 210), false, false, "equip")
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
	var box := _col(c, 5)
	var place: Dictionary = Data.MAPS[sim.map_id]
	var slain: String = Data.BOSSES[place.bosses[0]].name + " is dead" if place.bosses.size() == 1 else "All of them are dead"
	_label(box, slain if won else "You fell", 60, Look.BONE, Look.title)
	_label(box, "%s, level %d, %s, %d kills, %d XP" % [place.name, sim.level_map, _clock(sim.time), sim.kills, main.gained], 25, Look.ASH)
	if main.opened != "":
		_label(box, main.opened, 27, Look.CANDLE, Look.strong)
	# Unique items first, then the rarest. Four fit, the others wait in the bag.
	var best: Array = main.found.duplicate()
	best.sort_custom(func(a, b): return _grade(a) > _grade(b))
	best = main.dropped.map(func(d): return d[0]) + best
	if not best.is_empty():
		var rest: int = best.size() - 4
		_label(box, "Items found. Tap one to wear it.%s" % (" %d more in the bag." % rest if rest > 0 else ""), 23)
		var found := GridContainer.new()
		found.columns = mini(2, best.size())
		found.add_theme_constant_override("h_separation", 10)
		found.add_theme_constant_override("v_separation", 10)
		box.add_child(found)
		for id in best.slice(0, 4):
			# As high as its text, because four long mythic items must leave room for the buttons below.
			var says := _item_text(id)
			_line(found, _item_art(id), _item_name(id), says, Vector2(600, maxf(108, _line_height(says, 500))), false, func():
				item_place = main.slot_of(id)
				item_seen = id
				stash_at = 0
				if main.gear.get(item_place, "") != id:
					main.toggle(id)
				show_items(), "gear", _grade(id))
	var gains := []
	if main.found_map != "" and main.maps_bag.has(main.found_map):
		var mi: Dictionary = main.maps_bag[main.found_map]
		gains.append("Map found: %s %s" % [Loot.KINDS[mi.kind].name, Data.MAPS[mi.map].name])
	if main.found_dust > 0:
		gains.append("%d dust from broken items" % main.found_dust)
	if not main.raised.is_empty():
		var names: Array = main.raised.slice(0, 3).map(func(id): return "%s %d" % [_what(id).name, main.skill_level(id)])
		gains.append("New levels: %s%s" % [", ".join(names), " and %d more" % (main.raised.size() - 3) if main.raised.size() > 3 else ""])
		var lead: String = main.build().lead
		if lead in main.raised and main.skill_level(lead) in Forms.AT:
			gains.append("%s has a new change to choose, see its socket" % Data.SKILLS[lead].name)
	if not gains.is_empty():
		_label(box, ". ".join(gains) + ".", 22, Look.ASH).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := _row(box, 12)
	if won and main.open_level(sim.map_id) > sim.level_map:
		_button(row, "Go to level %d" % (sim.level_map + 1), func():
			map_level = sim.level_map + 1
			main.start(map_level), Vector2(250, 84), true, false, "bell").grab_focus()
		if main.opened != "":
			_button(row, "Choose a map", show_maps, Vector2(220, 84), false, true, "open")
		else:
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
	var sides := _row(c, 64)
	var box := _col(sides, 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	# The whole build, since the run itself shows only what changes in a fight.
	var gear := _col(sides, 6)
	for p in PIECES:
		var line := _row(gear, 9)
		var l := _label(line, PIECES[p].get_slice(",", 0), 22, Look.ASH, Look.strong)
		l.custom_minimum_size.x = 92
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = SIZE_FILL
		var row: Array = [main.weapon_of(main.hero)] + main.build().passives if p == "body" else main.link(p)
		for i in row.size():
			var frame := SlotArt.new()
			frame.kind = ("weapon" if i == 0 else "passive") if p == "body" else _frame_of(row[i])
			frame.icon = _icon(row[i] if row[i] != "" else "empty")
			frame.tint = Look.BONE if row[i] != "" and main.fits(p, i, row[i]) else Look.SEAM
			frame.rim = Look.CANDLE if frame.kind == "main" else Look.CHAIN
			frame.chain_left = p != "body" and i > 0
			frame.chain_right = p != "body" and i < row.size() - 1
			frame.custom_minimum_size = Vector2(60, 60)
			line.add_child(frame)
	_label(box, "Paused", 60, Look.BONE, Look.title)
	_button(box, "Keep fighting", resume, Vector2(380, 84), true).grab_focus()
	_button(box, "Leave this run", func():
		main.set_process(true)
		show_title(), Vector2(380, 74))
	_label(box, "Leaving gives no XP.", 21, Look.ASH)
	_label(box, "%s, level %d. Map seed %d." % [Data.MAPS[main.sim.map_id].name, main.sim.level_map, main.sim.seed_n], 21, Look.ASH)

func _clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]

func _draw() -> void:
	if main.sim == null:
		_backdrop()

## The title shows the 3D graveyard as it is. Other menus dim it, so their text stays easy to read.
func _backdrop() -> void:
	if back.is_valid() and not (panel and panel.has_meta("clear")):
		draw_rect(Rect2(Vector2.ZERO, size), Color(Look.NIGHT, 0.93))
	else:
		# Night behind the hero's name at the top left.
		var low := 360.0 if back.is_valid() else 230.0 # the heroes page has one line more
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, low), Vector2(0, low)]),
			PackedColorArray([Color(Look.NIGHT, 0.9), Color(Look.NIGHT, 0.9), Color(Look.NIGHT, 0.0), Color(Look.NIGHT, 0.0)]))
