extends RefCounted
## Turns the small, big-headed KayKit skeleton into a grown body: long limbs, broad shoulders, a small head.
## Heroes and human enemies wear bodies from tools/make_figures.py, which stand on the same joints.

## How much longer and wider each bone gets, along its own axes. Joints that hang from it move along.
const STRETCH := {
	"root": Vector3(1.7, 1.7, 1.7), "hips": Vector3(1.1, 1.2, 1.1), "spine": Vector3(1.1, 1.1, 1.1), "chest": Vector3(1.3, 1.1, 1.15),
	"upperarm": Vector3(1.1, 1.3, 1.1), "lowerarm": Vector3(1.1, 1.3, 1.1), "wrist": Vector3(1.1, 1.1, 1.1), "hand": Vector3(1.1, 1.1, 1.1),
	"upperleg": Vector3(1.1, 1.75, 1.1), "lowerleg": Vector3(1.1, 1.75, 1.1), "foot": Vector3(1.15, 1.15, 1.15), "toes": Vector3(1.15, 1.15, 1.15),
	"head": Vector3(0.58, 0.58, 0.6),
}

static func key(bone: String) -> String:
	return bone.to_lower().replace("_", ".")

static func stretch(bones: Skeleton3D, b: int) -> Vector3:
	return STRETCH.get(key(bones.get_bone_name(b)).get_slice(".", 0), Vector3.ONE) if b >= 0 else Vector3.ONE

## How far a bone moves away from the one that holds it. Also for the keys of animations.
static func reach(bones: Skeleton3D, bone: String) -> Vector3:
	var b := bones.find_bone(bone)
	return stretch(bones, bones.get_bone_parent(b)) if b >= 0 else Vector3.ONE

## Moves the joints of a model that was just loaded and stretches what it wears. Animations need reach().
static func shape(model: Node3D) -> Skeleton3D:
	var bones: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for b in bones.get_bone_count():
		var rest := bones.get_bone_rest(b)
		rest.origin *= stretch(bones, bones.get_bone_parent(b))
		bones.set_bone_rest(b, rest)
		bones.set_bone_pose_position(b, rest.origin)
	var done := {}
	for part in model.find_children("*", "MeshInstance3D", true, false):
		if part.skin:
			if not done.has(part.skin):
				var skin: Skin = part.skin.duplicate()
				for i in skin.get_bind_count():
					var bone := skin.get_bind_bone(i)
					if bone < 0:
						bone = bones.find_bone(skin.get_bind_name(i))
					skin.set_bind_pose(i, Transform3D(Basis.from_scale(stretch(bones, bone)), Vector3.ZERO) * skin.get_bind_pose(i))
				done[part.skin] = skin
			part.skin = done[part.skin]
		elif part.get_parent() is BoneAttachment3D:
			var hold := stretch(bones, bones.find_bone(part.get_parent().bone_name))
			part.transform = Transform3D(Basis.from_scale(hold), Vector3.ZERO) * part.transform
	return bones

## Takes off everything the model wears and puts on a body whose corners name their bones.
static func dress(model: Node3D, bones: Skeleton3D, mesh: Mesh) -> MeshInstance3D:
	for part in model.find_children("*", "MeshInstance3D", true, false):
		part.get_parent().remove_child(part)
		part.free()
	var at := {}
	for b in bones.get_bone_count():
		at[key(bones.get_bone_name(b))] = b
	var skin := Skin.new()
	for bone in mesh.get_meta("bones"):
		if not at.has(bone):
			push_error("SCRIPT ERROR: no bone " + bone)
			continue
		skin.add_bind(at[bone], bones.get_bone_global_rest(at[bone]).affine_inverse())
	var out := MeshInstance3D.new()
	out.name = "Figure"
	out.mesh = mesh
	out.skin = skin
	bones.add_child(out)
	out.skeleton = NodePath("..")
	return out
