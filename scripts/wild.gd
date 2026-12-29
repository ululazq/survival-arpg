extends Node3D
## What grows, drifts and lies in the air of a map. Grass grows piece by piece around the camera, so a run starts without a wait.

const Models = preload("res://scripts/models.gd")
const U := 32.0
const PIECE := 4 # cells along one side of a piece
const PER_CELL := 17
const BITS := 54 # sparks, leaves or dust around the camera

var blades: ShaderMaterial
var haze: ShaderMaterial
var breeze: ShaderMaterial
var air := MultiMeshInstance3D.new()
var cover: Array = [] # see STYLE in view.gd, empty where nothing grows
var airy := false
var mist := MeshInstance3D.new()
var tuft: ArrayMesh
var pieces := {} # place -> MultiMeshInstance3D, or null where nothing grows
var speck: Image # the noise the ground shader uses, to find bare earth
var land         # null on the title screen
var cell := 2.5
var dirt_from := 0.55
var level := 0
var at_once := false # tests draw few frames, so everything has to stand in the first one

func setup(paint: ShaderMaterial, fog: ShaderMaterial, bits: ShaderMaterial) -> void:
	breeze = bits
	blades = paint
	haze = fog
	tuft = _tuft()
	speck = load(Models.DIR + "noise.res").get_image()
	if speck.is_compressed():
		speck.decompress()
	var plane := PlaneMesh.new()
	plane.size = Vector2(70, 60)
	plane.subdivide_width = 34
	plane.subdivide_depth = 29
	mist.mesh = plane
	mist.material_override = haze
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.render_priority = -7
	add_child(mist)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = BITS
	# The shader moves them, so they must never be left out as out of sight.
	mm.custom_aabb = AABB(Vector3(-9999, -99, -9999), Vector3(19998, 198, 19998))
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for i in BITS:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(dice.randf(), dice.randf(), dice.randf(), dice.randf()))
	air.multimesh = mm
	air.material_override = breeze
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	breeze.render_priority = 4
	add_child(air)
	visible = false

## how is 0 for none, 1 for half of the grass, 2 for all of it.
func start(how: int, plan, look: Dictionary) -> void:
	for key in pieces:
		if pieces[key]:
			remove_child(pieces[key])
			pieces[key].free()
	pieces.clear()
	level = how
	land = plan
	dirt_from = look.dirt
	visible = how > 0
	cover = look.cover
	haze.set_shader_parameter("tint", Vector3(look.mist.r, look.mist.g, look.mist.b))
	haze.set_shader_parameter("dense", look.mist.a)
	airy = not look.air.is_empty()
	if airy:
		breeze.set_shader_parameter("tint", look.air[0])
		breeze.set_shader_parameter("size", look.air[1])
		breeze.set_shader_parameter("fall", look.air[2])
		breeze.set_shader_parameter("leaf", float(look.air[3]))

## Moves the air with the camera.
func breathe(focus: Vector3, right: Vector3, up: Vector3, moving: bool) -> void:
	air.visible = airy and moving
	if visible and air.visible:
		breeze.set_shader_parameter("focus", focus)
		breeze.set_shader_parameter("right", right)
		breeze.set_shader_parameter("up", up)

func step(focus: Vector3, hero: Vector3, wind: float, all := false) -> void:
	if not visible:
		return
	mist.position = Vector3(snappedf(focus.x, 2.0), 0.5, snappedf(focus.z - 4.0, 2.0))
	for m in [blades, haze]:
		m.set_shader_parameter("hero_at", Vector4(hero.x, 0.0, hero.z, wind))
	if cover.is_empty():
		return
	var base: Vector2 = land.base / U if land else Vector2.ZERO
	var size := cell * PIECE
	var from := Vector2i(((Vector2(focus.x - 23.0, focus.z - 21.0) - base) / size).floor())
	var to := Vector2i(((Vector2(focus.x + 23.0, focus.z + 12.0) - base) / size).floor())
	var grown := 0
	for key in pieces:
		if pieces[key]:
			pieces[key].visible = key.x >= from.x and key.x <= to.x and key.y >= from.y and key.y <= to.y
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			var key := Vector2i(x, y)
			if not pieces.has(key) and (all or at_once or grown < 1):
				pieces[key] = _grow(key, base)
				grown += 1

func _speck(p: Vector2, over: float) -> float:
	var q := p / over
	var size := speck.get_width()
	return speck.get_pixel(int(fposmod(q.x, 1.0) * size) % size, int(fposmod(q.y, 1.0) * size) % size).r

func _grow(key: Vector2i, base: Vector2) -> MultiMeshInstance3D:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(key)
	var buf := PackedFloat32Array()
	var n := 0
	for cx in PIECE:
		for cy in PIECE:
			var x := key.x * PIECE + cx
			var y := key.y * PIECE + cy
			var inside := true
			if land:
				inside = _open(x, y)
				if not inside and not (cover[4] and _by_the_floor(x, y)):
					continue
			for i in roundi(PER_CELL * cover[3] * (1.0 if level > 1 else 0.5)):
				var p := base + (Vector2(x, y) + Vector2(dice.randf(), dice.randf())) * cell
				var earth := _speck(p, 61.0) + (_speck(p, 9.0) - 0.5) * 0.22 - dirt_from
				# On the floor it only grows on bare earth and stays low, so feet and marks can be seen.
				if inside and earth < 0.02:
					continue
				if land and inside and p.distance_to(land.goal / U) < 14.0:
					continue
				var tall: float = (dice.randf_range(0.24, 0.44) if inside else dice.randf_range(0.4, 0.75) * cover[2])
				var wide := dice.randf_range(0.8, 1.3)
				var turn := dice.randf() * TAU
				var dry := dice.randf()
				var c: Color = cover[0].lerp(cover[1], dry * dry)
				if not inside:
					c = c.darkened(0.3)
				buf.append_array(PackedFloat32Array([cos(turn) * wide, 0, sin(turn) * wide, p.x, 0, tall, 0, 0, -sin(turn) * wide, 0, cos(turn) * wide, p.y, c.r, c.g, c.b, 1, dice.randf(), 0, 0, 0]))
				n += 1
	if n == 0:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = tuft
	mm.instance_count = n
	mm.buffer = buf
	var side := cell * PIECE
	mm.custom_aabb = AABB(Vector3(base.x + key.x * side - 1.0, -0.2, base.y + key.y * side - 1.0), Vector3(side + 2.0, 2.0, side + 2.0))
	var at := MultiMeshInstance3D.new()
	at.multimesh = mm
	at.material_override = blades
	at.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(at)
	return at

func _open(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < land.w and y < land.h and land.open[y * land.w + x] == 1

func _by_the_floor(x: int, y: int) -> bool:
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			if _open(x + dx, y + dy):
				return true
	return false

## Five blades of three triangles each.
func _tuft() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in 5:
		var turn := TAU * i / 5.0 + 0.4 * (i % 2)
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := Vector3(-out.z, 0, out.x) * 0.042
		var root := out * 0.07
		var bend := out * (0.1 + 0.05 * (i % 3))
		var high := 1.0 - 0.13 * (i % 3)
		var first := v.size()
		v.append_array(PackedVector3Array([root - side, root + side, root + bend * 0.4 - side * 0.75 + Vector3(0, 0.55 * high, 0), root + bend * 0.4 + side * 0.75 + Vector3(0, 0.55 * high, 0), root + bend + Vector3(0, high, 0)]))
		uv.append_array(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.55), Vector2(1, 0.55), Vector2(0.5, 1)]))
		for k in [0, 1, 2, 2, 1, 3, 2, 3, 4]:
			idx.append(first + k)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
