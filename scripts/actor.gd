extends Node3D
## A hero or the boss: a real skeleton with blended animations, an outline and a shadow on the ground.

const Models = preload("res://scripts/models.gd")
const Figure = preload("res://scripts/figure.gd")
const HERO := preload("res://shaders/hero.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const SHADOW := preload("res://shaders/hero_shadow.gdshader")
const LEGS := ["leg", "foot", "toe", "heel", "knee", "root", "hips"]

var lit: Array = []   # materials that need the lamps
var faded: Array = [] # materials with a "fade" value
var player: AnimationPlayer
var bones: Skeleton3D
var tree: AnimationTree
var graph: AnimationNodeBlendTree
var hand: BoneAttachment3D
var yaw := 0.0
var go := 0.0
var spin := 0.0
var down := 0.0

## who: a figure, or one of the skeletons with a body of its own.
func setup(who: String, weapon: String, outline := 0.02) -> void:
	var figure := who in Models.FIGURES
	var model: Node3D = load(Models.DIR + (Models.RIG if figure else who) + ".glb").instantiate()
	add_child(model)
	bones = Figure.shape(model)
	var plain := _material(null, outline)
	var skin := plain
	if figure:
		Figure.dress(model, bones, load(Models.DIR + "figure_%s.res" % who))
	else:
		skin = _material(load(Models.DIR + "skin_" + who + ".res"), outline)
	for part in model.find_children("*", "MeshInstance3D", true, false):
		var n := String(part.name)
		if n in Models.GEAR:
			part.visible = false
			continue
		part.material_override = skin
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if "Eyes" in n:
			var eyes := StandardMaterial3D.new()
			eyes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			eyes.albedo_color = Color(1.0, 0.45, 0.15)
			part.material_override = eyes
	player = model.find_children("*", "AnimationPlayer", true, false)[0]
	for b in bones.get_bone_count():
		var n := bones.get_bone_name(b).to_lower()
		if n.begins_with("handslot") and n.ends_with("r"):
			hand = BoneAttachment3D.new()
			hand.bone_name = bones.get_bone_name(b)
			bones.add_child(hand)
	if weapon != "" and weapon != "fists":
		var held := MeshInstance3D.new()
		held.mesh = load(Models.DIR + "weapon_%s.res" % weapon)
		held.material_override = plain
		held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hand.add_child(held)
	_animate(model)

func _material(skin: Texture2D, outline: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HERO
	m.set_shader_parameter("use_skin", 1.0 if skin else 0.0)
	if skin:
		m.set_shader_parameter("skin", skin)
	var line := ShaderMaterial.new()
	line.shader = OUTLINE
	line.set_shader_parameter("width", outline)
	var shadow := ShaderMaterial.new()
	shadow.shader = SHADOW
	m.next_pass = line
	line.next_pass = shadow
	lit.append(m)
	faded.append_array([m, line, shadow])
	return m

func paint(tint: Color, flash: float, fade := 1.0) -> void:
	for m in lit:
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("flash", flash)
	for m in faded:
		m.set_shader_parameter("fade", fade)

## Cuts a part out of an animation. The packs begin attacks with a long wind-up, which feels late in a fast game.
func clip(id: String, from := 0.0, to := 1.0, loop := false) -> String:
	var key := "%s_%d_%d%s" % [id, int(from * 100), int(to * 100), "_loop" if loop else ""]
	var lib := player.get_animation_library(&"")
	if lib.has_animation(key):
		return key
	if not lib.has_animation(id):
		push_error("SCRIPT ERROR: no animation " + id)
		return id
	var a: Animation = lib.get_animation(id)
	var out := Animation.new()
	var length := maxf(0.05, a.length * (to - from))
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var steps := maxi(2, ceili(length * 30.0) + 1)
	for t in a.get_track_count():
		var kind := a.track_get_type(t)
		if not kind in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D] or a.track_get_key_count(t) == 0:
			continue
		var n := out.add_track(kind)
		out.track_set_path(n, a.track_get_path(t))
		var reach := Figure.reach(bones, a.track_get_path(t).get_concatenated_subnames())
		for i in steps:
			var at := length * i / (steps - 1)
			var src := a.length * from + at
			match kind:
				Animation.TYPE_POSITION_3D: out.position_track_insert_key(n, at, a.position_track_interpolate(t, src) * reach)
				Animation.TYPE_ROTATION_3D: out.rotation_track_insert_key(n, at, a.rotation_track_interpolate(t, src))
				Animation.TYPE_SCALE_3D: out.scale_track_insert_key(n, at, a.scale_track_interpolate(t, src))
	lib.add_animation(key, out)
	return key

func _animate(model: Node3D) -> void:
	graph = AnimationNodeBlendTree.new()
	for part in [["idle", clip("Idle", 0, 1, true)], ["run", clip("Running_A", 0, 1, true)], ["swing", clip("1H_Melee_Attack_Slice_Diagonal", 0.25, 0.9)],
		["act", clip("Dodge_Forward")], ["whirl", clip("2H_Melee_Attack_Spinning", 0, 1, true)], ["fall", clip("Death_A")]]:
		var a := AnimationNodeAnimation.new()
		a.animation = part[1]
		graph.add_node(part[0], a)
	for id in ["pace", "swing_pace", "act_pace"]:
		graph.add_node(id, AnimationNodeTimeScale.new())
	graph.add_node("fall_at", AnimationNodeTimeSeek.new())
	for id in ["go", "spin", "down"]:
		graph.add_node(id, AnimationNodeBlend2.new())
	for id in ["hit", "do"]:
		var shot := AnimationNodeOneShot.new()
		shot.fadein_time = 0.05
		shot.fadeout_time = 0.14
		graph.add_node(id, shot)
	var a: Animation = player.get_animation(&"Idle")
	for t in a.get_track_count():
		var path := a.track_get_path(t)
		var bone := String(path.get_concatenated_subnames()).to_lower()
		if not LEGS.any(func(k): return k in bone):
			graph.get_node("hit").set_filter_path(path, true)
	graph.connect_node("pace", 0, "run")
	graph.connect_node("go", 0, "idle")
	graph.connect_node("go", 1, "pace")
	graph.connect_node("swing_pace", 0, "swing")
	graph.connect_node("hit", 0, "go")
	graph.connect_node("hit", 1, "swing_pace")
	graph.connect_node("spin", 0, "hit")
	graph.connect_node("spin", 1, "whirl")
	graph.connect_node("act_pace", 0, "act")
	graph.connect_node("do", 0, "spin")
	graph.connect_node("do", 1, "act_pace")
	graph.connect_node("fall_at", 0, "fall")
	graph.connect_node("down", 0, "do")
	graph.connect_node("down", 1, "fall_at")
	graph.connect_node("output", 0, "down")
	tree = AnimationTree.new()
	tree.tree_root = graph
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.active = true

## Attack with the upper body, so the legs keep running. Standing still, the whole body joins.
func swing(anim: String, seconds: float, whole: bool) -> void:
	graph.get_node("swing").animation = anim
	graph.get_node("hit").filter_enabled = not whole
	tree.set("parameters/swing_pace/scale", clampf(player.get_animation(anim).length / maxf(0.08, seconds), 0.8, 4.0))
	tree.set("parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func act(anim: String, seconds: float) -> void:
	graph.get_node("act").animation = anim
	tree.set("parameters/act_pace/scale", clampf(player.get_animation(anim).length / maxf(0.08, seconds), 0.5, 5.0))
	tree.set("parameters/do/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func step(dt: float, running: bool, whirling: bool, fallen: bool, pace := 1.0) -> void:
	go = move_toward(go, float(running), dt * 9.0)
	spin = move_toward(spin, float(whirling), dt * 8.0)
	if fallen and down == 0.0:
		tree.set("parameters/fall_at/seek_request", 0.0)
	down = move_toward(down, float(fallen), dt * 9.0)
	tree.set("parameters/go/blend_amount", go)
	tree.set("parameters/spin/blend_amount", spin)
	tree.set("parameters/down/blend_amount", down)
	tree.set("parameters/pace/scale", pace)
	tree.advance(dt)

func legs(anim: String) -> void:
	if graph.get_node("run").animation != StringName(anim):
		graph.get_node("run").animation = anim

func turn(to: Vector2, dt: float, speed := 16.0) -> void:
	if to.length_squared() > 0.0001:
		yaw = lerp_angle(yaw, atan2(to.x, to.y), 1.0 - exp(-speed * dt))
		rotation.y = yaw
