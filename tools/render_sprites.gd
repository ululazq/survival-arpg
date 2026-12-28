extends SceneTree
## Turns 3D models into 8-direction sprite sheets, so phones only draw flat pictures.
## Usage: godot --path . -s tools/render_sprites.gd -- <model folder>
## Rows are directions (0 = right, clockwise in 45 degree steps), columns are frames.

const TILT := 50.0
const AIM := 0.8

# hero: [model, parts to hide]. Every hero is rendered with every weapon, since builds are free.
const HEROES := {
	"reaver": ["Barbarian", []],
	"dancer": ["Rogue", ["Rogue_Cape"]],
	"monk": ["Barbarian", ["Barbarian_Hat", "Barbarian_Cape"]],
	"sniper": ["Rogue_Hooded", []],
	"sage": ["Mage", []],
	"oath": ["Knight", []],
	"binder": ["Mage", ["Mage_Hat"]],
}
# attack: [model holding the weapon, weapon, attack animation]
const WEAPONS := {
	"sword": ["Knight", "1H_Sword", "1H_Melee_Attack_Slice_Horizontal"],
	"axe": ["Barbarian", "2H_Axe", "2H_Melee_Attack_Spin"],
	"fists": ["", "", "Unarmed_Melee_Attack_Punch_A"],
	"bow": ["Rogue_Hooded", "2H_Crossbow", "2H_Ranged_Shoot"],
	"fire": ["Mage", "2H_Staff", "Spellcast_Shoot"],
}
const GEAR := ["1H_Axe", "2H_Axe", "1H_Axe_Offhand", "Barbarian_Round_Shield", "Mug", "1H_Sword", "2H_Sword",
	"1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield", "Spellbook",
	"Spellbook_open", "1H_Wand", "2H_Staff", "Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable"]
const MONSTERS := [
	["Skeleton_Minion", "", "", "Walking_D_Skeletons", "Unarmed_Melee_Attack_Punch_A"],
	["Skeleton_Rogue", "Rogue_Hooded", "Knife", "Running_C", "1H_Melee_Attack_Stab"],
	["Skeleton_Mage", "Mage", "2H_Staff", "Walking_A", "Spellcast_Shoot"],
	["Skeleton_Warrior", "Barbarian", "1H_Axe", "Walking_A", "1H_Melee_Attack_Chop"],
]
const FLOORS := ["floor_tile_large", "floor_tile_large_rocks", "floor_dirt_large", "floor_dirt_large_rocky"]
const PROPS := ["gravestone", "gravemarker_A", "gravemarker_B", "grave_A_destroyed", "post_skull", "coffin", "bone_A", "shrine_candles", "post_lantern", "lantern_standing"]

var dir := ""
var view: SubViewport
var cam: Camera3D
var failed := false

func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute("res://assets/sprites")
	view = SubViewport.new()
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.1
	view.add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("9aa0c8")
	world.environment.ambient_light_energy = 0.55
	view.add_child(world)
	_run()

func _run() -> void:
	_tilted(3.8)
	for id in HEROES:
		for w in WEAPONS:
			_save(await _sheet(_dressed(id, w), 128, [["Idle", 4, 0.0, 1.0], ["Running_A", 8, 0.0, 1.0], [WEAPONS[w][2], 8, 0.08, 0.85], ["Death_A", 6, 0.05, 1.0]]), "%s_%s" % [id, w])
	# Large portraits for the menu: one row per hero, one column per weapon.
	_tilted(3.0, 24.0, 1.05)
	var faces := Image.create(WEAPONS.size() * 256, HEROES.size() * 256, false, Image.FORMAT_RGBA8)
	view.size = Vector2i(256, 256)
	for y in HEROES.size():
		for x in WEAPONS.size():
			var node := _dressed(HEROES.keys()[y], WEAPONS.keys()[x])
			view.add_child(node)
			var player: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
			player.play("Idle")
			player.seek(0.4, true)
			node.rotation.y = 0.35
			await process_frame
			faces.blit_rect(await _shoot(), Rect2i(0, 0, 256, 256), Vector2i(x * 256, y * 256))
			view.remove_child(node)
			node.free()
	_save(faces, "portraits")
	_tilted(3.8)
	var atlas := Image.create(26 * 96, 32 * 96, false, Image.FORMAT_RGBA8)
	for i in MONSTERS.size():
		var m: Array = MONSTERS[i]
		var node := _model(m[0] + ".glb")
		if m[1] != "":
			_arm(node, m[1] + ".glb", m[2])
		var img := await _sheet(node, 96, [[m[3], 8, 0.0, 1.0], [m[4], 6, 0.1, 0.8], ["Death_A", 6, 0.05, 1.0], ["Spawn_Ground_Skeletons", 6, 0.1, 1.0]])
		atlas.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(0, i * 8 * 96))
	_save(atlas, "monsters")
	_tilted(5.8) # wide enough for the axe when he falls
	var boss := _model("Skeleton_Warrior.glb")
	_arm(boss, "Barbarian.glb", "2H_Axe")
	_save(await _sheet(boss, 200, [["Walking_A", 8, 0.0, 1.0], ["2H_Melee_Attack_Chop", 6, 0.1, 0.8], ["Death_A", 6, 0.05, 1.0]]), "boss")
	await _stills("props", PROPS, "props/%s.gltf", 160, false)
	await _stills("floor", FLOORS, "floors/%s.gltf.glb", 256, true)
	quit(1 if failed else 0)

func _dressed(id: String, w: String) -> Node3D:
	var node := _model(HEROES[id][0] + ".glb")
	for part in node.find_children("*", "MeshInstance3D", true, false):
		if String(part.name) in GEAR or String(part.name) in HEROES[id][1]:
			part.visible = false
	if WEAPONS[w][0] != "":
		_arm(node, WEAPONS[w][0] + ".glb", WEAPONS[w][1])
	return node

func _tilted(size: float, tilt := TILT, aim := AIM) -> void:
	cam.size = size
	cam.rotation_degrees = Vector3(-tilt, 0, 0)
	cam.position = Vector3(0, aim, 0) + cam.basis.z * 20.0

func _model(file: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(dir.path_join(file), state)
	if err != OK:
		_fail("cannot load %s (%d)" % [file, err])
		return Node3D.new()
	return doc.generate_scene(state)

func _fail(why: String) -> void:
	printerr("RENDER FAILED: ", why)
	failed = true

func _arm(node: Node3D, from: String, mesh: String) -> void:
	var donor := _model(from)
	var found := donor.find_children(mesh, "MeshInstance3D", true, false)
	var bones: Skeleton3D = node.find_children("*", "Skeleton3D", true, false)[0]
	var hand := -1
	for b in bones.get_bone_count():
		var n := bones.get_bone_name(b).to_lower()
		if n.begins_with("handslot") and n.ends_with("r"):
			hand = b
	if found.is_empty() or hand < 0:
		_fail("no %s or hand bone in %s" % [mesh, from])
		return
	var slot := BoneAttachment3D.new()
	slot.bone_name = bones.get_bone_name(hand)
	bones.add_child(slot)
	var item := MeshInstance3D.new()
	item.mesh = found[0].mesh
	item.transform = found[0].transform
	slot.add_child(item)
	donor.free()

func _shoot() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img

func _sheet(node: Node3D, cell: int, clips: Array) -> Image:
	view.size = Vector2i(cell, cell)
	view.add_child(node)
	var player: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
	var total := 0
	for c in clips:
		total += c[1]
	var out := Image.create(total * cell, 8 * cell, false, Image.FORMAT_RGBA8)
	var x := 0
	for c in clips:
		if not player.has_animation(c[0]):
			_fail("no animation %s" % c[0])
			continue
		player.play(c[0])
		var length: float = player.current_animation_length
		for f in c[1]:
			player.seek(length * lerpf(c[2], c[3], float(f) / c[1]), true)
			await process_frame
			for d in 8:
				node.rotation.y = PI / 2 - d * TAU / 8
				var img := await _shoot()
				out.blit_rect(img, Rect2i(0, 0, cell, cell), Vector2i(x * cell, d * cell))
			x += 1
	node.queue_free()
	return out

func _stills(id: String, names: Array, path: String, cell: int, flat: bool) -> void:
	view.size = Vector2i(cell, cell)
	var out := Image.create(names.size() * cell, cell, false, Image.FORMAT_RGBA8)
	for i in names.size():
		var node := _model(path % names[i])
		view.add_child(node)
		if flat:
			var meshes := node.find_children("*", "MeshInstance3D", true, false)
			var box: AABB = meshes[0].global_transform * meshes[0].get_aabb()
			cam.size = box.size.x
			cam.rotation_degrees = Vector3(-90, 0, 0)
			cam.position = box.get_center() + Vector3(0, 20, 0)
		else:
			node.rotation.y = 0.4
		await process_frame
		out.blit_rect(await _shoot(), Rect2i(0, 0, cell, cell), Vector2i(i * cell, 0))
		view.remove_child(node)
		node.free()
	_save(out, id)

func _save(img: Image, id: String) -> void:
	if img.is_invisible():
		_fail(id + " came out empty")
	img.fix_alpha_edges()
	img.save_png("res://assets/sprites/%s.png" % id)
	print("SPRITE ", id, " ", img.get_size())
