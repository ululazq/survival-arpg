extends RefCounted
## Many copies of one mesh in a single draw call. Filled again every frame.

var mm := MultiMesh.new()
var node := MultiMeshInstance3D.new()
var twin: MultiMesh # the shadow uses the same places
var buf := PackedFloat32Array()
var n := 0
var most := 0

func _init(parent: Node3D, mesh: Mesh, material: Material, count: int, order := 0) -> void:
	most = count
	_fill(mm, mesh, count)
	buf.resize(count * 20)
	node.multimesh = mm
	_place(parent, node, material, order)

func _fill(m: MultiMesh, mesh: Mesh, count: int) -> void:
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = count
	m.visible_instance_count = 0

func _place(parent: Node3D, at: MultiMeshInstance3D, material: Material, order: int) -> void:
	material.render_priority = order
	at.material_override = material
	at.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	at.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	parent.add_child(at)

func add_twin(parent: Node3D, mesh: Mesh, material: Material, order: int) -> void:
	twin = MultiMesh.new()
	_fill(twin, mesh, most)
	var at := MultiMeshInstance3D.new()
	at.multimesh = twin
	_place(parent, at, material, order)

func add(b: Basis, o: Vector3, c: Color, d: Color) -> void:
	if n >= most:
		return
	var i := n * 20
	n += 1
	buf[i] = b.x.x
	buf[i + 1] = b.y.x
	buf[i + 2] = b.z.x
	buf[i + 3] = o.x
	buf[i + 4] = b.x.y
	buf[i + 5] = b.y.y
	buf[i + 6] = b.z.y
	buf[i + 7] = o.y
	buf[i + 8] = b.x.z
	buf[i + 9] = b.y.z
	buf[i + 10] = b.z.z
	buf[i + 11] = o.z
	buf[i + 12] = c.r
	buf[i + 13] = c.g
	buf[i + 14] = c.b
	buf[i + 15] = c.a
	buf[i + 16] = d.r
	buf[i + 17] = d.g
	buf[i + 18] = d.b
	buf[i + 19] = d.a

func flush() -> void:
	if n > 0:
		mm.buffer = buf
		if twin:
			twin.buffer = buf
	mm.visible_instance_count = n
	if twin:
		twin.visible_instance_count = n
	n = 0
