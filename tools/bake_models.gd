extends SceneTree
## Prepares the 3D models once per build. Usage: godot --path . -s tools/bake_models.gd -- <model folder>
## Monsters: each animation frame goes into a texture, so the graphics chip can animate hundreds of them in one draw call.
## Heroes and the boss keep their skeletons. Props and weapons become single meshes coloured per corner.

const Models = preload("res://scripts/models.gd")
const Figure = preload("res://scripts/figure.gd")
const FACES := ["sword", "axe", "fists", "bow", "fire"]

var dir := ""
var stage: Node3D
var failed := false

func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(Models.DIR)
	DirAccess.make_dir_recursive_absolute("res://assets/sprites")
	stage = Node3D.new()
	root.add_child(stage)
	_run()

func _run() -> void:
	await process_frame
	for id in [Models.RIG, Models.DEAD_RIG]:
		if DirAccess.copy_absolute(dir.path_join(id + ".glb"), ProjectSettings.globalize_path(Models.DIR + id + ".glb")) != OK:
			_fail("cannot copy " + id)
	for id in Models.FIGURES:
		_store(_built("figure_" + id), "figure_" + id)
	for w in Models.WEAPONS:
		if Models.WEAPONS[w] != "":
			_store(_weapon(w, Models.WEAPONS[w]), "weapon_" + w)
	# What tools/make_gear.py wrote.
	for file in DirAccess.get_files_at(dir.path_join("gothic")):
		var id := file.get_basename()
		if id.begins_with("gear_"):
			_store(_built(id), id)
		elif id.begins_with("weapon_") and not id.trim_prefix("weapon_") in Models.WEAPONS.values():
			_store(_weapon("bow" if id.trim_prefix("weapon_") in Models.LAID else "", id.trim_prefix("weapon_")), id)
	for i in Models.MONSTERS.size():
		_monster(i)
	for id in Models.PROPS:
		var file := "props/%s.gltf" % id
		if id.begins_with("hall_"):
			file = "floors/%s.gltf.glb" % id.trim_prefix("hall_")
			if not FileAccess.file_exists(dir.path_join(file)):
				file = file.replace(".gltf", "")
		var node := _model(file)
		_store(_flatten(node), "prop_" + id)
		node.free()
	for id in Models.GOTHIC:
		_store(_built(id), "prop_" + id)
	_noise()
	await _pictures()
	quit(1 if failed else 0)

func _fail(why: String) -> void:
	printerr("BAKE FAILED: ", why)
	failed = true

func _store(res: Resource, id: String) -> void:
	var err := ResourceSaver.save(res, Models.DIR + id + ".res", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		_fail("cannot save %s (%d)" % [id, err])
	print("BAKED ", id)

func _model(file: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(dir.path_join(file), state)
	if err != OK:
		_fail("cannot load %s (%d)" % [file, err])
		return Node3D.new()
	return doc.generate_scene(state)

func _image(mat: Material) -> Image:
	if mat is BaseMaterial3D and mat.albedo_texture:
		var img: Image = mat.albedo_texture.get_image()
		if img.is_compressed():
			img.decompress()
		return img
	return null

# --- meshes ------------------------------------------------------------------

## Colour of every corner, read from the texture. Eyes and other parts without a texture use their glow.
func _colors(arrays: Array, mat: Material) -> PackedColorArray:
	var out := PackedColorArray()
	var img := _image(mat)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] else PackedVector2Array()
	var plain := Color.WHITE
	if mat is BaseMaterial3D:
		plain = mat.emission if mat.emission_enabled else mat.albedo_color
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		if img and i < uv.size():
			out.append(img.get_pixel(clampi(int(fposmod(uv[i].x, 1.0) * img.get_width()), 0, img.get_width() - 1),
				clampi(int(fposmod(uv[i].y, 1.0) * img.get_height()), 0, img.get_height() - 1)))
		else:
			out.append(plain)
	return out

func _to_root(node: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while node != top and node != null:
		t = node.transform * t
		node = node.get_parent() as Node3D
	return t

func _new_arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	a[Mesh.ARRAY_COLOR] = PackedColorArray()
	a[Mesh.ARRAY_INDEX] = PackedInt32Array()
	return a

func _append(into: Array, from: Array, colors: PackedColorArray, t: Transform3D) -> void:
	var first: int = into[Mesh.ARRAY_VERTEX].size()
	var turn := t.basis.inverse().transposed()
	for v in from[Mesh.ARRAY_VERTEX]:
		into[Mesh.ARRAY_VERTEX].append(t * v)
	for n in from[Mesh.ARRAY_NORMAL]:
		into[Mesh.ARRAY_NORMAL].append((turn * n).normalized())
	into[Mesh.ARRAY_COLOR].append_array(colors)
	for i in from[Mesh.ARRAY_INDEX]:
		into[Mesh.ARRAY_INDEX].append(first + i)

func _mesh(arrays: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

func _flatten(node: Node3D) -> ArrayMesh:
	var all := _new_arrays()
	for part in node.find_children("*", "MeshInstance3D", true, false):
		for s in part.mesh.get_surface_count():
			var a: Array = part.mesh.surface_get_arrays(s)
			_append(all, a, _colors(a, part.mesh.surface_get_material(s)), _to_root(part, node))
	return _mesh(all)

## A prop or a figure written by the Blender scripts. Figures have a fourth colour value and name their bones.
func _built(id: String) -> ArrayMesh:
	var d = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("gothic/%s.json" % id)))
	if not d is Dictionary:
		_fail("cannot read " + id)
		return ArrayMesh.new()
	var a := _new_arrays()
	if d.has("names"):
		var pull := PackedInt32Array()
		var weights := PackedFloat32Array()
		for b in d.b:
			pull.append(int(b))
		for w in d.w:
			weights.append(w)
		a[Mesh.ARRAY_BONES] = pull
		a[Mesh.ARRAY_WEIGHTS] = weights
	var n: int = d.c.size() * 3 / d.v.size()
	for i in range(0, d.v.size(), 3):
		a[Mesh.ARRAY_VERTEX].append(Vector3(d.v[i], d.v[i + 1], d.v[i + 2]))
		a[Mesh.ARRAY_NORMAL].append(Vector3(d.n[i], d.n[i + 1], d.n[i + 2]))
		var c: int = i / 3 * n
		a[Mesh.ARRAY_COLOR].append(Color(d.c[c], d.c[c + 1], d.c[c + 2], d.c[c + 3] if n == 4 else 1.0))
	for i in d.i:
		a[Mesh.ARRAY_INDEX].append(int(i))
	if not d.has("names"):
		return _mesh(a)
	# One surface for each piece of equipment, so scripts/outfit.gd can leave some out.
	var m := ArrayMesh.new()
	var zones := []
	for cut in d.cuts:
		var first := int(cut[1])
		var last := first + int(cut[2])
		var part := _new_arrays()
		for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
			part[k] = a[k].slice(first, last)
		for k in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			part[k] = a[k].slice(first * 4, last * 4)
		for i in range(int(cut[3]), int(cut[3]) + int(cut[4])):
			part[Mesh.ARRAY_INDEX].append(a[Mesh.ARRAY_INDEX][i] - first)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
		zones.append(cut[0])
	m.set_meta("bones", d.names)
	m.set_meta("zones", zones)
	return m

## A figure on the KayKit bones, with animations that fit its longer limbs.
func _body(who: String) -> Node3D:
	var node := _model(Models.rig(who) + ".glb")
	stage.add_child(node)
	var bones := Figure.shape(node)
	Figure.dress(node, bones, _built("figure_" + who))
	var player: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
	for id in player.get_animation_list():
		var a := player.get_animation(id)
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				var reach := Figure.reach(bones, a.track_get_path(t).get_concatenated_subnames())
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, a.track_get_key_value(t, k) * reach)
	return node

func _weapon(w: String, shape: String) -> ArrayMesh:
	var from := _built("weapon_" + shape)
	var out := ArrayMesh.new()
	# The crossbow lies along the arm, the others stand up from the hand.
	var hold := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.0, -0.01, -0.105)) if w == "bow" else Transform3D.IDENTITY
	for s in from.get_surface_count():
		var a := from.surface_get_arrays(s)
		var part := _new_arrays()
		_append(part, a, a[Mesh.ARRAY_COLOR], hold)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
	out.set_meta("zones", from.get_meta("zones", []))
	return out

# --- monsters ----------------------------------------------------------------

func _hand(bones: Skeleton3D) -> int:
	for b in bones.get_bone_count():
		var n := bones.get_bone_name(b).to_lower()
		if n.begins_with("handslot") and n.ends_with("r"):
			return b
	_fail("no hand bone")
	return 0

func _monster(kind: int) -> void:
	var info: Array = Models.MONSTERS[kind]
	var node := _body(info[0])
	var player: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
	var bones: Skeleton3D = node.find_children("*", "Skeleton3D", true, false)[0]
	var base := _to_root(bones, node)
	# Every corner follows up to four "slots". A slot is a bone and a fixed offset from it.
	var slots := []
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var glow := PackedFloat32Array()
	var pulls := [] # per corner: [slot, weight, slot, weight ...]
	var index := PackedInt32Array()
	var parts := []
	for p in node.find_children("*", "MeshInstance3D", true, false):
		parts.append([p.mesh, p])
	if info[1] != "":
		parts.append([_weapon(info[1], Models.WEAPONS[info[1]]), null])
	for part in parts:
		var mi: MeshInstance3D = part[1]
		var skin: Skin = mi.skin if mi else null
		var first_slot := slots.size()
		if skin:
			for b in skin.get_bind_count():
				var bone := skin.get_bind_bone(b)
				slots.append([bone if bone >= 0 else bones.find_bone(skin.get_bind_name(b)), skin.get_bind_pose(b)])
		elif mi == null:
			slots.append([_hand(bones), Transform3D.IDENTITY])
		elif mi.get_parent() is BoneAttachment3D:
			slots.append([bones.find_bone(mi.get_parent().bone_name), mi.transform])
		else:
			slots.append([-1, base.affine_inverse() * _to_root(mi, node)])
		for s in part[0].get_surface_count():
			var a: Array = part[0].surface_get_arrays(s)
			var mat: Material = part[0].surface_get_material(s)
			var first := verts.size()
			verts.append_array(a[Mesh.ARRAY_VERTEX])
			norms.append_array(a[Mesh.ARRAY_NORMAL])
			var paint: PackedColorArray = a[Mesh.ARRAY_COLOR] if mat == null else _colors(a, mat)
			colors.append_array(paint)
			var n: int = a[Mesh.ARRAY_VERTEX].size()
			var per: int = a[Mesh.ARRAY_BONES].size() / n if skin and a[Mesh.ARRAY_BONES] else 0
			for v in n:
				glow.append(1.0 - paint[v].a)
				var pull := []
				for w in per:
					var weight: float = a[Mesh.ARRAY_WEIGHTS][v * per + w]
					if weight > 0.01:
						pull.append(first_slot + a[Mesh.ARRAY_BONES][v * per + w])
						pull.append(weight)
				pulls.append(pull if not pull.is_empty() else [first_slot, 1.0])
			for i in a[Mesh.ARRAY_INDEX]:
				index.append(first + i)
	# Simplify in a natural stance, then keep only the corners still in use.
	player.play("Idle")
	player.seek(0.0, true)
	var rest := _pose(bones, base, slots, verts, norms, pulls, range(verts.size()))
	var body := _simpler(rest[0], rest[1], index, Models.MONSTER_TRIS)
	var shadow := _simpler(rest[0], rest[1], index, Models.SHADOW_TRIS)
	var used := []
	var at := {}
	for list in [body, shadow]:
		for i in list:
			if not at.has(i):
				at[i] = used.size()
				used.append(i)
	if used.size() > 4096:
		_fail("too many corners: %d" % used.size())
	var pixels := PackedFloat32Array()
	pixels.resize(used.size() * Models.FRAMES * 2 * 4)
	for clip in [[info[2], Models.WALK, true], [info[3], Models.ATTACK, false], ["Death_A", Models.DEATH, false], ["Spawn_Ground_Skeletons", Models.RISE, false], ["Idle_Combat", Models.IDLE, true]]:
		# Only skeletons have these two.
		if not player.has_animation(clip[0]):
			clip[0] = {"Spawn_Ground_Skeletons": "Lie_StandUp", "Idle_Combat": "Idle"}.get(clip[0], clip[0])
		if not player.has_animation(clip[0]):
			_fail("no animation %s in %s" % [clip[0], info[0]])
			continue
		player.play(clip[0])
		var length: float = player.current_animation_length
		var count: int = clip[1][1]
		for f in count:
			player.seek(minf(length - 0.001, length * f / (count if clip[2] else count - 1)), true)
			var posed := _pose(bones, base, slots, verts, norms, pulls, used)
			var row: int = (clip[1][0] + f) * 2 * used.size() * 4
			for i in used.size():
				var p: Vector3 = posed[0][i]
				var n: Vector3 = posed[1][i]
				var o := row + i * 4
				pixels[o] = p.x
				pixels[o + 1] = p.y
				pixels[o + 2] = p.z
				pixels[o + 3] = 1.0
				o += used.size() * 4
				pixels[o] = n.x
				pixels[o + 1] = n.y
				pixels[o + 2] = n.z
				pixels[o + 3] = 1.0
	var img := Image.create_from_data(used.size(), Models.FRAMES * 2, false, Image.FORMAT_RGBAF, pixels.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)
	_store(ImageTexture.create_from_image(img), "monster_%d_frames" % kind)
	for part in [[body, "monster_%d"], [shadow, "monster_%d_shadow"]]:
		var a := _new_arrays()
		var uv2 := PackedVector2Array()
		for i in used.size():
			a[Mesh.ARRAY_VERTEX].append(rest[0][used[i]])
			a[Mesh.ARRAY_NORMAL].append(rest[1][used[i]])
			a[Mesh.ARRAY_COLOR].append(Color(colors[used[i]], 1.0))
			uv2.append(Vector2(i, glow[used[i]]))
		a[Mesh.ARRAY_TEX_UV2] = uv2
		for i in part[0]:
			a[Mesh.ARRAY_INDEX].append(at[i])
		_store(_mesh(a), part[1] % kind)
	print("MONSTER %s: %d corners, %d of %d triangles, shadow %d" % [info[0], used.size(), body.size() / 3, index.size() / 3, shadow.size() / 3])
	stage.remove_child(node)
	node.free()

func _pose(bones: Skeleton3D, base: Transform3D, slots: Array, verts: PackedVector3Array, norms: PackedVector3Array, pulls: Array, which: Array) -> Array:
	var now := []
	for s in slots:
		now.append(base * (bones.get_bone_global_pose(s[0]) if s[0] >= 0 else Transform3D.IDENTITY) * s[1])
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	for v in which:
		var pull: Array = pulls[v]
		var at := Vector3.ZERO
		var to := Vector3.ZERO
		var sum := 0.0
		for i in range(0, pull.size(), 2):
			var t: Transform3D = now[pull[i]]
			at += t * verts[v] * pull[i + 1]
			to += t.basis * norms[v] * pull[i + 1]
			sum += pull[i + 1]
		p.append(at / sum)
		n.append(to.normalized())
	return [p, n]

func _simpler(verts: PackedVector3Array, norms: PackedVector3Array, index: PackedInt32Array, want: int) -> PackedInt32Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_INDEX] = index
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	var best := index
	for l in im.get_surface_lod_count(0):
		var list := im.get_surface_lod_indices(0, l)
		if absi(list.size() / 3 - want) < absi(best.size() / 3 - want):
			best = list
	return best

# --- pictures ----------------------------------------------------------------

func _noise() -> void:
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.02
	n.fractal_octaves = 4
	var img := n.get_seamless_image(256, 256)
	img.convert(Image.FORMAT_L8)
	img.generate_mipmaps()
	_store(ImageTexture.create_from_image(img), "noise")

## Ground tiles seen from above, and hero portraits for the menu.
func _pictures() -> void:
	var view := SubViewport.new()
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	view.add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("9aa0c8")
	world.environment.ambient_light_energy = 0.6
	view.add_child(world)
	view.size = Vector2i(512, 512)
	for tile in ["floor_tile_large", "floor_dirt_large"]:
		var node := _model("floors/%s.gltf.glb" % tile)
		view.add_child(node)
		var box := AABB()
		for part in node.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = _to_root(part, node) * part.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		cam.size = box.size.x
		cam.rotation_degrees = Vector3(-90, 0, 0)
		cam.position = box.get_center() + Vector3(0, 20, 0)
		var img := await _shoot(view)
		img.convert(Image.FORMAT_RGB8)
		img.generate_mipmaps()
		_store(ImageTexture.create_from_image(img), tile)
		view.remove_child(node)
		node.free()
	# Head and shoulders, because the face tells them apart.
	cam.size = 1.46
	cam.rotation_degrees = Vector3(-6, 0, 0)
	cam.position = Vector3(0, 1.83, 0) + cam.basis.z * 20.0
	view.size = Vector2i(192, 192)
	var faces := Image.create(FACES.size() * 192, Models.HEROES.size() * 192, false, Image.FORMAT_RGBA8)
	for y in Models.HEROES.size():
		var node := _body(Models.HEROES[y])
		stage.remove_child(node)
		view.add_child(node)
		node.rotation.y = 0.35
		var player: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
		player.play("Idle")
		player.seek(0.4, true)
		var bones: Skeleton3D = node.find_children("*", "Skeleton3D", true, false)[0]
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		bones.get_node("Figure").material_override = paint
		var slot := BoneAttachment3D.new()
		slot.bone_name = bones.get_bone_name(_hand(bones))
		bones.add_child(slot)
		var held := MeshInstance3D.new()
		held.material_override = paint
		slot.add_child(held)
		for x in FACES.size():
			held.mesh = _weapon(FACES[x], Models.WEAPONS[FACES[x]]) if FACES[x] != "fists" else null
			faces.blit_rect(await _shoot(view), Rect2i(0, 0, 192, 192), Vector2i(x * 192, y * 192))
		view.remove_child(node)
		node.free()
	if faces.is_invisible():
		_fail("portraits came out empty")
	faces.fix_alpha_edges()
	faces.save_png("res://assets/sprites/portraits.png")

func _shoot(view: SubViewport) -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img
