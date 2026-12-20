class_name ClubCivilian
extends Node3D
## Rigged Quaternius humanoid clubber (dancing or drinking) who panics & sprints
## toward the service exit when Rina triggers the Emergency Alarm.

enum CivRole { DANCING, DRINKING }

const MODEL_SCENE := preload("res://assets/characters/Quaternius_Mannequin.glb")
const ANIM_LIB_PATH := "res://assets/animations/UniversalAnimationLibrary.glb"

static var _cached_idle: Animation = null
static var _cached_sprint: Animation = null

var role: int = CivRole.DANCING
var _phase: float = 0.0
var _evacuating: bool = false
var _evacuated: bool = false
var _exit_target: Vector3 = Vector3.ZERO
var _evac_timer: float = 0.0

var _model: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _drink_attach: BoneAttachment3D = null


static func _ensure_cached_clips(skel_path_prefix: String) -> void:
	if _cached_idle != null and _cached_sprint != null:
		return
	var packed := ResourceLoader.load(ANIM_LIB_PATH) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	var src_ap := DevMaterials.find_animation_player(inst)
	if src_ap != null:
		var idle_src: String = DevMaterials.resolve_anim_name(src_ap, ["Idle_Loop", "Idle"])
		if not idle_src.is_empty():
			_cached_idle = _remap_clip(src_ap.get_animation(idle_src), skel_path_prefix, Animation.LOOP_LINEAR)
		var sprint_src: String = DevMaterials.resolve_anim_name(src_ap, ["Sprint_Loop", "Sprint", "Jog_Fwd_Loop"])
		if not sprint_src.is_empty():
			_cached_sprint = _remap_clip(src_ap.get_animation(sprint_src), skel_path_prefix, Animation.LOOP_LINEAR)
	inst.free()


static func _remap_clip(src: Animation, skel_prefix: String, loop_m: Animation.LoopMode) -> Animation:
	if src == null:
		return null
	var dup := src.duplicate(true) as Animation
	dup.loop_mode = loop_m
	for t in range(dup.get_track_count()):
		var tp: NodePath = dup.track_get_path(t)
		var bone_sub: String = String(tp.get_concatenated_subnames())
		if not bone_sub.is_empty():
			dup.track_set_path(t, NodePath(skel_prefix + ":" + bone_sub))
	return dup


func setup(p_role: int, outfit_color: Color, phase_offset: float) -> void:
	role = p_role
	_phase = phase_offset

	_model = MODEL_SCENE.instantiate() as Node3D
	_model.name = "CharacterModel"
	add_child(_model)

	_skeleton = DevMaterials.find_skeleton(_model)
	var mesh_inst: MeshInstance3D = null
	for ch in _model.find_children("", "MeshInstance3D", true, false):
		if ch is MeshInstance3D:
			mesh_inst = ch as MeshInstance3D
			break
	if mesh_inst != null:
		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = outfit_color
		body_mat.roughness = 0.55
		var joint_mat := StandardMaterial3D.new()
		joint_mat.albedo_color = Color(0.14, 0.15, 0.20)
		joint_mat.roughness = 0.72
		var sc: int = mesh_inst.get_surface_override_material_count()
		if sc >= 1:
			mesh_inst.set_surface_override_material(0, body_mat)
		if sc >= 2:
			mesh_inst.set_surface_override_material(1, joint_mat)

	if _skeleton != null:
		var skel_rel: String = String(_model.get_path_to(_skeleton))
		_ensure_cached_clips(skel_rel)
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "CivAnimPlayer"
		_model.add_child(_anim_player)
		var lib := AnimationLibrary.new()
		if _cached_idle != null:
			lib.add_animation("Idle_Loop", _cached_idle)
		if _cached_sprint != null:
			lib.add_animation("Sprint_Loop", _cached_sprint)
		_anim_player.add_animation_library("", lib)
		if lib.has_animation("Idle_Loop"):
			_anim_player.play("Idle_Loop")
			_anim_player.seek(fmod(phase_offset * 0.37, 1.5), true)

		if role == CivRole.DRINKING and _skeleton.find_bone("DEF-hand.R") != -1:
			_drink_attach = BoneAttachment3D.new()
			_drink_attach.bone_name = "DEF-hand.R"
			_skeleton.add_child(_drink_attach)
			var cup := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.055
			cm.bottom_radius = 0.038
			cm.height = 0.13
			cup.mesh = cm
			cup.position = Vector3(0.0, 0.06, 0.04)
			var cup_mat := StandardMaterial3D.new()
			cup_mat.albedo_color = Color(0.20, 0.92, 0.98)
			cup_mat.emission_enabled = true
			cup_mat.emission = Color(0.20, 0.92, 0.98)
			cup_mat.emission_energy_multiplier = 1.6
			cup.material_override = cup_mat
			_drink_attach.add_child(cup)


func trigger_evacuate(exit_pos: Vector3) -> void:
	_evacuating = true
	_exit_target = exit_pos
	_evac_timer = 0.0
	if _anim_player != null and _anim_player.has_animation("Sprint_Loop"):
		_anim_player.play("Sprint_Loop", 0.14, 1.25)


func is_evacuating() -> bool:
	return _evacuating


func is_evacuated() -> bool:
	return _evacuated


func _blend_bone(bone_name: String, euler_rad: Vector3, weight: float) -> void:
	if _skeleton == null:
		return
	var idx: int = _skeleton.find_bone(bone_name)
	if idx == -1:
		return
	var cur: Quaternion = _skeleton.get_bone_pose_rotation(idx)
	var rest_rot: Quaternion = _skeleton.get_bone_rest(idx).basis.orthonormalized().get_rotation_quaternion()
	var target: Quaternion = rest_rot * Quaternion.from_euler(euler_rad)
	_skeleton.set_bone_pose_rotation(idx, cur.slerp(target, clampf(weight, 0.0, 1.0)))


func tick_clubber(delta: float, beat_pulse: float, bass_energy: float) -> void:
	if _evacuated:
		return
	_phase += delta * (14.0 if _evacuating else 6.4)

	if _evacuating:
		_evac_timer += delta
		var to_exit: Vector3 = _exit_target - global_position
		to_exit.y = 0.0
		var dist: float = to_exit.length()
		if dist <= 1.6 or _evac_timer >= 3.1:
			_evacuated = true
			visible = false
			return
		var dir: Vector3 = to_exit / dist
		global_position += dir * 6.8 * delta
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(12.0 * delta, 0.0, 1.0))
		_blend_bone("DEF-upper_arm.L", Vector3(deg_to_rad(-135.0), 0.0, deg_to_rad(-16.0)), 0.72)
		_blend_bone("DEF-upper_arm.R", Vector3(deg_to_rad(-135.0), 0.0, deg_to_rad(16.0)), 0.72)
		return

	if role == CivRole.DANCING:
		var bounce: float = beat_pulse * 0.09 + absf(sin(_phase)) * 0.04
		if _model != null:
			_model.position.y = bounce
		_blend_bone("DEF-spine.002", Vector3(beat_pulse * 0.14, sin(_phase * 0.5) * 0.24, cos(_phase * 0.5) * 0.10), 0.65)
		_blend_bone("DEF-upper_arm.L", Vector3(deg_to_rad(-95.0) - beat_pulse * 0.65 + sin(_phase) * 0.25, 0.0, deg_to_rad(-22.0)), 0.70)
		_blend_bone("DEF-upper_arm.R", Vector3(deg_to_rad(-95.0) - beat_pulse * 0.65 - sin(_phase) * 0.25, 0.0, deg_to_rad(22.0)), 0.70)
		_blend_bone("DEF-forearm.L", Vector3(deg_to_rad(-55.0), 0.0, 0.0), 0.65)
		_blend_bone("DEF-forearm.R", Vector3(deg_to_rad(-55.0), 0.0, 0.0), 0.65)
	else:
		if _model != null:
			_model.position.y = bass_energy * 0.03
		var sip: float = maxf(0.0, sin(_phase * 0.35))
		_blend_bone("DEF-spine.002", Vector3(0.05, sin(_phase * 0.25) * 0.10, 0.0), 0.50)
		_blend_bone("DEF-upper_arm.R", Vector3(lerpf(-0.55, -1.35, sip), 0.0, deg_to_rad(14.0)), 0.70)
		_blend_bone("DEF-forearm.R", Vector3(lerpf(-0.65, -1.25, sip), 0.0, 0.0), 0.70)
