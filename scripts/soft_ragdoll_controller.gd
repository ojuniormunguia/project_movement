class_name SoftRagdollController
extends Node
## Soft-limit ragdoll controller for Quaternius humanoid rigs.
## Uses locked-linear 6DOF PhysicalBone3D sockets under PhysicalBoneSimulator3D,
## relaxed curled & falling self-preservation target poses (never T-pose),
## ground-proximity spring relaxation, auto-getup timer, and Rag2N pose recovery.

signal ragdoll_started
signal downed_shooting_started
signal ragdoll_recovery_started
signal ragdoll_recovery_finished
signal standing_recovery_finished
signal cannot_stand_missing_leg

const EuphoriaSDKScript := preload("res://scripts/euphoria_sdk.gd")

enum State {
	INACTIVE,
	RAGDOLL,
	DOWNED_SHOOT,
	RECOVERING,
}

enum RagdollMode {
	NONE,
	EUPHORIA_STUMBLE,
	DOWNED_COMBAT,
	DEAD,
}

@export_group("Soft Joint Limits")
@export var soft_limit_stiffness: float = 10.0
@export var soft_limit_damping: float = 3.2
@export var max_soft_accel: float = 14.0
@export_range(0.05, 0.6, 0.05) var soft_zone_ratio: float = 0.12

@export_group("Active Self-Preservation & Relaxed Posture")
@export var motor_frequency: float = 12.0
@export var damping_ratio: float = 1.0
@export var max_angular_step: float = 20.0
@export var relaxed_stiffness: float = 9.0
@export var brace_stiffness: float = 14.0
@export var settled_stiffness: float = 2.0
@export var posture_damping: float = 2.5
@export var max_posture_accel: float = 18.0
@export var max_limb_torque: float = 3.5
@export var max_torso_torque: float = 6.0
@export var posture_strength: float = 1.0

@export_group("Downed & Dead Modes")
@export var ragdoll_gravity_scale: float = 2.0
@export var dead_stiffness: float = 0.5
@export var dead_damping: float = 4.2
@export var downed_impact_delay: float = 0.22
@export var downed_auto_recover_sec: float = 0.85
@export var max_knockdown_duration: float = 1.5

@export_group("Recovery (Rag2N)")
@export var recovery_duration: float = 0.45
@export var max_angular_speed: float = 7.5
@export var max_linear_speed: float = 30.0

var state: State = State.INACTIVE
var ragdoll_mode: RagdollMode = RagdollMode.NONE

var _skeleton: Skeleton3D
var _owner_body: CharacterBody3D
var _visual_root: Node3D
var _anim_tree: AnimationTree
var _simulator: PhysicalBoneSimulator3D

var _bones: Dictionary = {} # bone_name -> PhysicalBone3D
var _bone_specs: Array[Dictionary] = []
var _bone_inertias: Dictionary = {} # bone_name -> float
var _own_inertia: Dictionary = {} # bone_name -> float
var _bone_groups: Dictionary = {} # bone_name -> String ("legs", "spine", "head", "arms")
var _rest_rel_quats: Dictionary = {} # bone_name -> Quaternion
var _idle_rel_quats: Dictionary = {} # bone_name -> Quaternion (Idle frame 0 delta from rest)
var _owner_collision_shapes: Array[CollisionShape3D] = []

var _brace_blend: float = 0.0
var _settled_blend: float = 0.0
var _auto_recover_after: float = 0.0
var _settled_timer: float = 0.0
var _ragdoll_elapsed: float = 0.0
var _total_knockdown_elapsed: float = 0.0
var _downed_elapsed: float = 0.0
var _downed_blend: float = 0.0
var _is_supine: bool = true
var _group_fades: Dictionary = {} # group -> [start_tone, duration]
var _last_wound_bone: String = "DEF-spine.003"

var _recovery_elapsed: float = 0.0
var _recovery_match_duration: float = 0.35
var _recovery_total_duration: float = 1.65
var _is_standing_recovery: bool = false
var _pose_snapshot: Array[Dictionary] = []

var _prev_bone_global_pos: Dictionary = {}
var _prev_bone_global_rot: Dictionary = {}
var _anim_bone_lin_vel: Dictionary = {}
var _anim_bone_ang_vel: Dictionary = {}

var _euphoria_is_lethal: bool = false
var _euphoria_balance: float = 1.0
var _euphoria_step_phase: float = 0.0
var _euphoria_step_sign: float = 1.0
var _euphoria_tilt_deg: float = 0.0
var _dead_enter_elapsed: float = 0.0

var euphoria: RefCounted = EuphoriaSDKScript.new()
var _euphoria_out: Dictionary = {}

var _damage_by_bone: Dictionary = {}
var _most_damaged_bone: String = "DEF-spine.003"
var _dismembered_bones: Dictionary = {}


func setup(
	skeleton: Skeleton3D,
	owner_body: CharacterBody3D,
	visual_root: Node3D,
	anim_tree: AnimationTree
) -> void:
	_skeleton = skeleton
	_owner_body = owner_body
	_visual_root = visual_root
	_anim_tree = anim_tree

	_owner_collision_shapes.clear()
	if _owner_body != null:
		for child in _owner_body.get_children():
			if child is CollisionShape3D:
				_owner_collision_shapes.append(child)

	if _skeleton == null:
		push_warning("SoftRagdollController: Skeleton3D is null.")
		return

	_build_physical_skeleton()
	_capture_idle_pose_targets()
	_simulator.physical_bones_stop_simulation()
	_simulator.active = false
	state = State.INACTIVE


func post_euphoria_message(msg_name: String, params: Dictionary = {}) -> void:
	if euphoria != null:
		euphoria.post_message(msg_name, params)


func stop_euphoria_behavior(msg_name: String) -> void:
	if euphoria != null:
		euphoria.stop_behavior(msg_name)


func get_euphoria_active_behaviors() -> Array[String]:
	if euphoria != null:
		return euphoria.get_active_behaviors()
	return []


func get_euphoria_telemetry() -> Dictionary:
	var t: Dictionary = euphoria.get_telemetry() if euphoria != null else {}
	t["ragdoll_state"] = state
	t["ragdoll_mode"] = ragdoll_mode
	t["ragdoll_elapsed"] = _ragdoll_elapsed
	return t


func _build_physical_skeleton() -> void:
	for child in _skeleton.get_children():
		if child is PhysicalBoneSimulator3D or child is PhysicalBone3D:
			child.queue_free()

	_simulator = PhysicalBoneSimulator3D.new()
	_simulator.name = "PhysicalBoneSimulator3D"
	_simulator.active = false
	_skeleton.add_child(_simulator)

	_bones.clear()
	_bone_specs.clear()
	_bone_inertias.clear()
	_own_inertia.clear()
	_bone_groups.clear()
	_rest_rel_quats.clear()

	# 16-bone contiguous anatomical chain with relaxed curled & falling brace targets.
	# Verified glTF rest-pose axes:
	# - Arms (.L/.R): +X=forward, +Z=up(.L) / -Z=up(.R)
	# - Spine/Neck/Head: +X=forward curl
	# - Thighs/Shins: -X=hip flex, +X=knee flex
	_bone_specs = [
		{
			"name": "DEF-hips", "parent": "", "shape": "box",
			"size": Vector3(0.26, 0.14, 0.16), "length": 0.12, "mass": 15.0,
			"min_deg": Vector3.ZERO, "max_deg": Vector3.ZERO,
			"relaxed_deg": Vector3.ZERO, "brace_deg": Vector3.ZERO,
		},
		{
			"name": "DEF-spine.001", "parent": "DEF-hips", "shape": "capsule",
			"radius": 0.10, "length": 0.14, "mass": 8.0,
			"min_deg": Vector3(-18, -18, -15), "max_deg": Vector3(24, 18, 15),
			"relaxed_deg": Vector3(5, 0, 0), "brace_deg": Vector3(10, 0, 0),
		},
		{
			"name": "DEF-spine.002", "parent": "DEF-spine.001", "shape": "capsule",
			"radius": 0.11, "length": 0.13, "mass": 7.0,
			"min_deg": Vector3(-18, -18, -15), "max_deg": Vector3(24, 18, 15),
			"relaxed_deg": Vector3(5, 0, 0), "brace_deg": Vector3(12, 0, 0),
		},
		{
			"name": "DEF-spine.003", "parent": "DEF-spine.002", "shape": "capsule",
			"radius": 0.12, "length": 0.18, "mass": 10.0,
			"min_deg": Vector3(-18, -22, -16), "max_deg": Vector3(26, 22, 16),
			"relaxed_deg": Vector3(6, 0, 0), "brace_deg": Vector3(12, 0, 0),
		},
		{
			"name": "DEF-neck", "parent": "DEF-spine.003", "shape": "capsule",
			"radius": 0.045, "length": 0.09, "mass": 2.0,
			"min_deg": Vector3(-22, -28, -18), "max_deg": Vector3(28, 28, 18),
			"relaxed_deg": Vector3(8, 0, 0), "brace_deg": Vector3(14, 0, 0),
		},
		{
			"name": "DEF-head", "parent": "DEF-neck", "shape": "capsule",
			"radius": 0.095, "length": 0.18, "mass": 5.0,
			"min_deg": Vector3(-28, -38, -22), "max_deg": Vector3(36, 38, 22),
			"relaxed_deg": Vector3(10, 0, 0), "brace_deg": Vector3(18, 0, 0),
		},
		{
			"name": "DEF-upper_arm.L", "parent": "DEF-spine.003", "shape": "capsule",
			"radius": 0.05, "length": 0.26, "mass": 3.0,
			"min_deg": Vector3(-40, -50, -105), "max_deg": Vector3(115, 50, 25),
			"relaxed_deg": Vector3(24, 14, -84), "brace_deg": Vector3(78, 22, -32),
		},
		{
			"name": "DEF-forearm.L", "parent": "DEF-upper_arm.L", "shape": "capsule",
			"radius": 0.042, "length": 0.27, "mass": 2.5, "hinge_x": true,
			"min_deg": Vector3(0, 0, 0), "max_deg": Vector3(130, 0, 0),
			"relaxed_deg": Vector3(45, 0, 0), "brace_deg": Vector3(105, 0, 0),
		},
		{
			"name": "DEF-upper_arm.R", "parent": "DEF-spine.003", "shape": "capsule",
			"radius": 0.05, "length": 0.26, "mass": 3.0,
			"min_deg": Vector3(-40, -50, -25), "max_deg": Vector3(115, 50, 105),
			"relaxed_deg": Vector3(24, -14, 84), "brace_deg": Vector3(78, -22, 32),
		},
		{
			"name": "DEF-forearm.R", "parent": "DEF-upper_arm.R", "shape": "capsule",
			"radius": 0.042, "length": 0.27, "mass": 2.5, "hinge_x": true,
			"min_deg": Vector3(0, 0, 0), "max_deg": Vector3(130, 0, 0),
			"relaxed_deg": Vector3(45, 0, 0), "brace_deg": Vector3(105, 0, 0),
		},
		{
			"name": "DEF-thigh.L", "parent": "DEF-hips", "shape": "capsule",
			"radius": 0.075, "length": 0.38, "mass": 8.0,
			"min_deg": Vector3(-90, -28, -22), "max_deg": Vector3(32, 28, 38),
			"relaxed_deg": Vector3(-20, 0, 6), "brace_deg": Vector3(-48, 0, 8),
		},
		{
			"name": "DEF-shin.L", "parent": "DEF-thigh.L", "shape": "capsule",
			"radius": 0.055, "length": 0.40, "mass": 3.5, "hinge_x": true,
			"min_deg": Vector3(0, 0, 0), "max_deg": Vector3(130, 0, 0),
			"relaxed_deg": Vector3(26, 0, 0), "brace_deg": Vector3(65, 0, 0),
		},
		{
			"name": "DEF-foot.L", "parent": "DEF-shin.L", "shape": "box",
			"size": Vector3(0.08, 0.14, 0.06), "length": 0.17, "mass": 1.5,
			"min_deg": Vector3(-35, -18, -18), "max_deg": Vector3(40, 18, 18),
			"relaxed_deg": Vector3(10, 0, 0), "brace_deg": Vector3(15, 0, 0),
		},
		{
			"name": "DEF-thigh.R", "parent": "DEF-hips", "shape": "capsule",
			"radius": 0.075, "length": 0.38, "mass": 8.0,
			"min_deg": Vector3(-90, -28, -38), "max_deg": Vector3(32, 28, 22),
			"relaxed_deg": Vector3(-20, 0, -6), "brace_deg": Vector3(-48, 0, -8),
		},
		{
			"name": "DEF-shin.R", "parent": "DEF-thigh.R", "shape": "capsule",
			"radius": 0.055, "length": 0.40, "mass": 3.5, "hinge_x": true,
			"min_deg": Vector3(0, 0, 0), "max_deg": Vector3(130, 0, 0),
			"relaxed_deg": Vector3(26, 0, 0), "brace_deg": Vector3(65, 0, 0),
		},
		{
			"name": "DEF-foot.R", "parent": "DEF-shin.R", "shape": "box",
			"size": Vector3(0.08, 0.14, 0.06), "length": 0.17, "mass": 1.5,
			"min_deg": Vector3(-35, -18, -18), "max_deg": Vector3(40, 18, 18),
			"relaxed_deg": Vector3(10, 0, 0), "brace_deg": Vector3(15, 0, 0),
		},
	]

	var bound_count := 0
	var created_bones: Array[Dictionary] = []

	for spec in _bone_specs:
		var bone_name: String = spec["name"]
		var bone_idx := _skeleton.find_bone(bone_name)
		if bone_idx == -1:
			push_warning("SoftRagdollController: Bone not found: %s" % bone_name)
			continue

		var pbone := PhysicalBone3D.new()
		pbone.name = "PB_" + bone_name
		var mass_val: float = spec["mass"]
		var length: float = spec["length"]
		pbone.mass = mass_val
		pbone.gravity_scale = ragdoll_gravity_scale
		pbone.friction = 0.35 if "arm" in bone_name else 0.80
		pbone.bounce = 0.0
		pbone.linear_damp = 0.5
		pbone.angular_damp = 3.0
		pbone.collision_layer = 8 # Layer 4: Ragdoll
		pbone.collision_mask = 1  # Layer 1: World ONLY

		pbone.body_offset = Transform3D(Basis.IDENTITY, Vector3(0.0, length * 0.5, 0.0))
		pbone.joint_offset = pbone.body_offset.affine_inverse()
		var rest_xform := _skeleton.get_bone_global_rest(bone_idx)
		pbone.transform = Transform3D(rest_xform.basis.orthonormalized(), rest_xform.origin) * pbone.body_offset

		var col := CollisionShape3D.new()
		col.position = Vector3.ZERO
		if spec["shape"] == "box":
			var box := BoxShape3D.new()
			box.size = spec["size"]
			col.shape = box
		else:
			var cap := CapsuleShape3D.new()
			var spec_radius: float = spec["radius"]
			var r: float = minf(spec_radius, length * 0.30)
			cap.radius = r
			cap.height = clampf(length * 0.68, r * 2.05, maxf(length - 0.03, r * 2.05))
			col.shape = cap
		pbone.add_child(col)

		pbone.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		pbone.bone_name = bone_name
		_simulator.add_child(pbone)

		if pbone.get_bone_id() >= 0:
			bound_count += 1
		else:
			push_warning("SoftRagdollController: Failed to bind PhysicalBone3D to %s" % bone_name)

		if _owner_body != null:
			pbone.add_collision_exception_with(_owner_body)

		_bones[bone_name] = pbone
		_bone_inertias[bone_name] = maxf(mass_val * length * length / 8.0, 0.075)
		_own_inertia[bone_name] = maxf(mass_val * length * length / 12.0, 0.004)
		_bone_groups[bone_name] = _guess_group(bone_name)
		created_bones.append({"pbone": pbone, "spec": spec, "bone_idx": bone_idx})

	for i in range(created_bones.size()):
		var pb_a: PhysicalBone3D = created_bones[i]["pbone"]
		for j in range(i + 1, created_bones.size()):
			var pb_b: PhysicalBone3D = created_bones[j]["pbone"]
			pb_a.add_collision_exception_with(pb_b)

	var joint_count := 0
	for entry in created_bones:
		var pbone: PhysicalBone3D = entry["pbone"]
		var spec: Dictionary = entry["spec"]
		var bone_idx: int = entry["bone_idx"]
		var bone_name: String = spec["name"]
		var parent_name: String = spec["parent"]
		if parent_name.is_empty():
			continue

		pbone.joint_type = PhysicalBone3D.JOINT_TYPE_6DOF
		var min_deg: Vector3 = spec["min_deg"]
		var max_deg: Vector3 = spec["max_deg"]
		var is_hinge_x: bool = spec.get("hinge_x", false)
		if is_hinge_x:
			if "forearm" in bone_name:
				_configure_6dof_axis(pbone, "x", -135.0, 135.0)
				_configure_6dof_axis(pbone, "y", -10.0, 10.0)
				_configure_6dof_axis(pbone, "z", -10.0, 10.0)
			else:
				_configure_6dof_axis(pbone, "x", min_deg.x, max_deg.x)
				_configure_6dof_axis(pbone, "y", 0.0, 0.0)
				_configure_6dof_axis(pbone, "z", 0.0, 0.0)
		else:
			var safety_pad := 10.0
			var x_min: float = min_deg.x - safety_pad
			var x_max: float = max_deg.x + safety_pad
			var y_min: float = min_deg.y - safety_pad
			var y_max: float = max_deg.y + safety_pad
			var z_min: float = min_deg.z - safety_pad
			var z_max: float = max_deg.z + safety_pad
			if bone_name in ["DEF-upper_arm.L", "DEF-upper_arm.R"]:
				x_min = -120.0
				x_max = 120.0
				y_min = -65.0
				y_max = 65.0
				z_min = -115.0
				z_max = 115.0
			_configure_6dof_axis(pbone, "x", x_min, x_max)
			_configure_6dof_axis(pbone, "y", y_min, y_max)
			_configure_6dof_axis(pbone, "z", z_min, z_max)
		joint_count += 1

		var parent_idx := _skeleton.find_bone(parent_name)
		if parent_idx != -1:
			var p_rest := _skeleton.get_bone_global_rest(parent_idx).basis.orthonormalized()
			var c_rest := _skeleton.get_bone_global_rest(bone_idx).basis.orthonormalized()
			_rest_rel_quats[bone_name] = (p_rest.inverse() * c_rest).get_rotation_quaternion().normalized()
		else:
			_rest_rel_quats[bone_name] = Quaternion.IDENTITY

	if _owner_body != null:
		_simulator.physical_bones_add_collision_exception(_owner_body.get_rid())

	var owner_lbl: String = String(_owner_body.name) if _owner_body != null else "Unknown"
	print("[RagdollAudit:%s] skel_scale=%s bound=%d/%d joints_6dof=%d (layer=8 mask=1)" % [
		owner_lbl,
		str(_skeleton.global_basis.get_scale()),
		bound_count,
		_bone_specs.size(),
		joint_count,
	])


func _configure_6dof_axis(pbone: PhysicalBone3D, axis: String, min_deg: float, max_deg: float) -> void:
	pbone.set("joint_constraints/%s/linear_limit_enabled" % axis, true)
	pbone.set("joint_constraints/%s/linear_limit_lower" % axis, 0.0)
	pbone.set("joint_constraints/%s/linear_limit_upper" % axis, 0.0)

	pbone.set("joint_constraints/%s/angular_limit_enabled" % axis, true)
	pbone.set("joint_constraints/%s/angular_limit_lower" % axis, deg_to_rad(min_deg))
	pbone.set("joint_constraints/%s/angular_limit_upper" % axis, deg_to_rad(max_deg))


func _physics_process(delta: float) -> void:
	if state == State.DOWNED_SHOOT:
		_downed_elapsed += delta
		_total_knockdown_elapsed += delta
		_downed_blend = clampf(_downed_elapsed / 0.22, 0.0, 1.0)
		if has_missing_leg():
			_auto_recover_after = 0.0
			return
		if (_auto_recover_after > 0.0 and _downed_elapsed >= _auto_recover_after) or (_total_knockdown_elapsed >= max_knockdown_duration):
			_auto_recover_after = 0.0
			start_rag2n_recovery()
		return

	if state != State.RAGDOLL:
		return

	_ragdoll_elapsed += delta
	if ragdoll_mode != RagdollMode.DEAD:
		_total_knockdown_elapsed += delta
	var hips_vel := _get_hips_linear_velocity()
	var ground_dist := _measure_hips_ground_distance()
	var falling_or_airborne: bool = (hips_vel.y < -2.0) or (ground_dist > 0.65)
	var settled: bool = (hips_vel.length() < 0.5) and (ground_dist < 0.60)

	_brace_blend = move_toward(_brace_blend, 1.0 if falling_or_airborne else 0.0, 5.0 * delta)
	_settled_blend = move_toward(_settled_blend, 1.0 if settled else 0.0, 2.5 * delta)

	if ragdoll_mode == RagdollMode.EUPHORIA_STUMBLE and not has_missing_leg() and euphoria == null:
		_apply_euphoria_balance(delta, hips_vel, ground_dist)

	var space: PhysicsDirectSpaceState3D = _owner_body.get_world_3d().direct_space_state if (_owner_body != null and _owner_body.is_inside_tree()) else null
	if euphoria != null:
		_euphoria_out = euphoria.step(delta, _bones, _skeleton, space, _dismembered_bones, {
			"is_dead": ragdoll_mode == RagdollMode.DEAD,
			"ragdoll_elapsed": _ragdoll_elapsed,
			"ground_dist": ground_dist,
			"last_wound_bone": _last_wound_bone,
		})
		_euphoria_tilt_deg = float(_euphoria_out.get("tilt_deg", _euphoria_tilt_deg))
		_euphoria_balance = float(_euphoria_out.get("balance_score", _euphoria_balance))
		var wf: Dictionary = _euphoria_out.get("world_forces", {})
		for bname in wf.keys():
			if _bones.has(bname):
				var pb_f: PhysicalBone3D = _bones[bname]
				var fv: Vector3 = wf[bname]
				if fv.is_finite():
					PhysicsServer3D.body_set_state(pb_f.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)
					pb_f.apply_central_impulse(fv.limit_length(4.0))
		var wan: Dictionary = _euphoria_out.get("world_ang_nudges", {})
		for bname in wan.keys():
			if _bones.has(bname):
				var pb_w: PhysicalBone3D = _bones[bname]
				var aw: Vector3 = wan[bname]
				if aw.is_finite():
					var cur_w_var: Variant = PhysicsServer3D.body_get_state(pb_w.get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)
					var cur_w: Vector3 = cur_w_var if cur_w_var is Vector3 and (cur_w_var as Vector3).is_finite() else Vector3.ZERO
					var next_w: Vector3 = (cur_w + aw.limit_length(4.5)).limit_length(max_angular_speed)
					PhysicsServer3D.body_set_state(pb_w.get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, next_w)
	else:
		_euphoria_out = {}

	_apply_velocity_motor_muscles(delta)

	if ragdoll_mode == RagdollMode.DEAD:
		if euphoria == null and _ragdoll_elapsed < 1.8:
			_apply_dying_wound_clutch_force(delta)
		return

	if not has_missing_leg() and _total_knockdown_elapsed >= max_knockdown_duration:
		start_rag2n_recovery()
		return

	if ragdoll_mode == RagdollMode.EUPHORIA_STUMBLE:
		var hips_speed_xz: float = Vector2(hips_vel.x, hips_vel.z).length()
		var bal_failed: bool = bool(_euphoria_out.get("balance_failed", false))
		var cfg: Dictionary = EuphoriaSDKScript.get_preset_config()
		var fail_tilt: float = float(cfg.get("fail_tilt_deg", 52.0))
		var bal_time: float = float(cfg.get("balance_time", 1.15))
		if _euphoria_is_lethal:
			if bal_failed or _ragdoll_elapsed >= minf(bal_time, 1.35) or _euphoria_tilt_deg >= fail_tilt:
				ragdoll_mode = RagdollMode.DEAD
				_dead_enter_elapsed = _ragdoll_elapsed
				_group_fades = {
					"legs": [0.24, 0.45],
					"spine": [0.32, 0.65],
					"head": [0.24, 0.45],
					"arms": [0.0, 0.05],
				}
				if euphoria != null:
					euphoria.stop_behavior("bodyBalance")
					euphoria.stop_behavior("stayUpright")
					euphoria.stop_behavior("grab")
					euphoria.post_message("bodyWrithe", {
						"duration": float(cfg.get("writhe_dur", 1.6)),
						"intensity": 0.85,
						"clutch_wound": not (_most_damaged_bone == "DEF-head"),
					})
					if _most_damaged_bone != "DEF-head":
						euphoria.post_message("reachForWound", {
							"body_part": _most_damaged_bone,
							"delay": 0.04,
							"duration": 1.6,
							"strength": 1.05,
							"two_handed": true,
						})
				for bname in _bones:
					var pbone: PhysicalBone3D = _bones[bname]
					pbone.angular_damp = 0.55
					pbone.linear_damp = 0.30
				_apply_dead_arm_drop_impulse()
		elif has_missing_leg():
			ragdoll_mode = RagdollMode.DOWNED_COMBAT
			_auto_recover_after = 0.0
			if _ragdoll_elapsed >= downed_impact_delay:
				_enter_downed_shooting()
				cannot_stand_missing_leg.emit()
		else:
			if _ragdoll_elapsed >= 0.42 and _euphoria_tilt_deg < 24.0 and hips_speed_xz < 1.35 and ground_dist > 0.52 and not bal_failed:
				_start_standing_recovery()
			elif bal_failed or _euphoria_tilt_deg >= fail_tilt or ground_dist < 0.48 or _ragdoll_elapsed >= 0.95:
				ragdoll_mode = RagdollMode.DOWNED_COMBAT
				_auto_recover_after = downed_auto_recover_sec
				if euphoria != null:
					euphoria.post_message("catchFall", {})
		return

	if ragdoll_mode == RagdollMode.DOWNED_COMBAT:
		if _ragdoll_elapsed >= downed_impact_delay and ((ground_dist < 0.65 and hips_vel.length() < 3.4) or _ragdoll_elapsed >= 0.55):
			_enter_downed_shooting()
			if has_missing_leg():
				cannot_stand_missing_leg.emit()
		return

	if settled:
		_settled_timer += delta
		if _auto_recover_after > 0.0 and _settled_timer >= _auto_recover_after:
			_auto_recover_after = 0.0
			if _visual_root != null:
				var cm := _visual_root.get_node_or_null("CharacterModel") as Node3D
				if cm != null:
					cm.position.y = 0.0
			start_rag2n_recovery()
	else:
		_settled_timer = 0.0


func _get_hips_linear_velocity() -> Vector3:
	if not _bones.has("DEF-hips"):
		return Vector3.ZERO
	var hips: PhysicalBone3D = _bones["DEF-hips"]
	var v: Variant = PhysicsServer3D.body_get_state(hips.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	return v if v is Vector3 else Vector3.ZERO


func _measure_hips_ground_distance() -> float:
	if not _bones.has("DEF-hips") or _owner_body == null:
		return 0.0
	var space := _owner_body.get_world_3d().direct_space_state
	if space == null:
		return 0.0
	var hips_pos := (_bones["DEF-hips"] as PhysicalBone3D).global_position
	var q := PhysicsRayQueryParameters3D.create(hips_pos, hips_pos + Vector3(0.0, -4.0, 0.0), 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return 4.0
	return hips_pos.distance_to(hit["position"] as Vector3)


func _guess_group(bone_name: String) -> String:
	if "thigh" in bone_name or "shin" in bone_name or "foot" in bone_name:
		return "legs"
	if "arm" in bone_name:
		return "arms"
	if "head" in bone_name or "neck" in bone_name:
		return "head"
	return "spine"


func _get_group_tone(group_name: String) -> float:
	if ragdoll_mode == RagdollMode.DEAD and _group_fades.has(group_name):
		var fade_arr: Array = _group_fades[group_name]
		var start_tone: float = float(fade_arr[0])
		var dur: float = maxf(float(fade_arr[1]), 0.05)
		var dead_el: float = maxf(_ragdoll_elapsed - _dead_enter_elapsed, 0.0)
		var k: float = clampf(dead_el / dur, 0.0, 1.0)
		var smooth: float = k * k * (3.0 - 2.0 * k)
		return lerpf(start_tone, 0.0, smooth)
	var active_tone: float = lerpf(0.78, 1.0, _brace_blend)
	if _settled_blend > 0.01:
		active_tone = lerpf(active_tone, 0.24, _settled_blend)
	return active_tone * posture_strength


func _apply_velocity_motor_muscles(delta: float) -> void:
	var fall_forward: bool = false
	var chest_basis: Basis = Basis.IDENTITY
	var has_chest: bool = _bones.has("DEF-spine.003")
	if has_chest:
		var chest_pb: PhysicalBone3D = _bones["DEF-spine.003"]
		chest_basis = chest_pb.global_transform.basis.orthonormalized()
		if _brace_blend > 0.1:
			fall_forward = chest_basis.z.y < 0.0

	var new_omegas: Dictionary = {}
	for n in _bones:
		var pb: PhysicalBone3D = _bones[n]
		var ov: Variant = PhysicsServer3D.body_get_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)
		new_omegas[n] = ov if ov is Vector3 else Vector3.ZERO

	for spec in _bone_specs:
		var bone_name: String = spec["name"]
		var parent_name: String = spec["parent"]
		if parent_name.is_empty():
			continue
		if not _bones.has(bone_name) or not _bones.has(parent_name):
			continue

		var child_bone: PhysicalBone3D = _bones[bone_name]
		var parent_bone: PhysicalBone3D = _bones[parent_name]
		var child_rid := child_bone.get_rid()

		var p_basis := parent_bone.global_transform.basis.orthonormalized()
		var c_basis := child_bone.global_transform.basis.orthonormalized()
		var q_actual := (p_basis.inverse() * c_basis).get_rotation_quaternion().normalized()
		var q_rest: Quaternion = _rest_rel_quats.get(bone_name, Quaternion.IDENTITY)
		var q_delta := (q_rest.inverse() * q_actual).normalized()
		var euler := q_delta.get_euler(EULER_ORDER_XYZ)

		var child_omega: Vector3 = new_omegas[bone_name]
		var parent_omega: Vector3 = new_omegas[parent_name]
		var rel_omega_world := child_omega - parent_omega
		var rest_world_basis := p_basis * Basis(q_rest)
		var rel_omega_local := rest_world_basis.inverse() * rel_omega_world

		# 1) Progressive Soft Joint Limits (angular velocity resistance, zero runaway torque)
		var g_name: String = _bone_groups.get(bone_name, "spine")
		var e_tones: Dictionary = _euphoria_out.get("bone_tone_scale", {})
		var e_tone_mult: float = float(e_tones.get(bone_name, 1.0))
		var tone_val: float = _get_group_tone(g_name) * e_tone_mult
		var alpha_soft := Vector3.ZERO
		var skip_arm_limits: bool = (ragdoll_mode == RagdollMode.DEAD and tone_val <= 0.01 and "arm" in bone_name)
		if skip_arm_limits:
			var ext_rad: float = deg_to_rad(120.0)
			if absf(euler.x) > ext_rad or absf(euler.y) > ext_rad or absf(euler.z) > ext_rad:
				alpha_soft = Vector3(
					_compute_axis_soft_accel(euler.x, rel_omega_local.x, -ext_rad, ext_rad),
					_compute_axis_soft_accel(euler.y, rel_omega_local.y, -ext_rad, ext_rad),
					_compute_axis_soft_accel(euler.z, rel_omega_local.z, -ext_rad, ext_rad)
				)
		else:
			var min_deg: Vector3 = spec["min_deg"]
			var max_deg: Vector3 = spec["max_deg"]
			var min_rad := Vector3(deg_to_rad(min_deg.x), deg_to_rad(min_deg.y), deg_to_rad(min_deg.z))
			var max_rad := Vector3(deg_to_rad(max_deg.x), deg_to_rad(max_deg.y), deg_to_rad(max_deg.z))
			var is_hinge_x: bool = spec.get("hinge_x", false)
			alpha_soft = Vector3(
				_compute_axis_soft_accel(euler.x, rel_omega_local.x, min_rad.x, max_rad.x),
				0.0 if is_hinge_x else _compute_axis_soft_accel(euler.y, rel_omega_local.y, min_rad.y, max_rad.y),
				0.0 if is_hinge_x else _compute_axis_soft_accel(euler.z, rel_omega_local.z, min_rad.z, max_rad.z)
			)
		if alpha_soft.length() > max_soft_accel:
			alpha_soft = alpha_soft.normalized() * max_soft_accel

		# 2) Dynamic Target Pose & 3) Critically-damped velocity motor
		var dw: Vector3 = (rest_world_basis * alpha_soft) * delta

		if not (ragdoll_mode == RagdollMode.DEAD and tone_val <= 0.01):
			var relaxed_deg: Vector3 = spec["relaxed_deg"]
			var brace_deg: Vector3 = spec["brace_deg"]
			var custom_err_world: Vector3 = Vector3.ZERO
			var custom_err_angle: float = -1.0

			var e_targets: Dictionary = _euphoria_out.get("bone_target_euler", {})
			var e_weights: Dictionary = _euphoria_out.get("bone_target_weight", {})
			var use_custom_euler: bool = false
			if e_targets.has(bone_name) and float(e_weights.get(bone_name, 0.0)) > 0.01:
				var ew: float = clampf(float(e_weights[bone_name]), 0.0, 1.0)
				var e_deg: Vector3 = e_targets[bone_name]
				relaxed_deg = relaxed_deg.lerp(e_deg, ew)
				use_custom_euler = true
			elif _brace_blend > 0.1 and fall_forward and bone_name in ["DEF-upper_arm.L", "DEF-upper_arm.R"]:
				brace_deg = Vector3(95.0, 12.0 if bone_name.ends_with(".L") else -12.0, -16.0 if bone_name.ends_with(".L") else 16.0)
			elif _brace_blend > 0.1 and fall_forward and bone_name in ["DEF-forearm.L", "DEF-forearm.R"]:
				brace_deg = Vector3(28.0, 0.0, 0.0)
			elif ragdoll_mode == RagdollMode.DOWNED_COMBAT and _settled_blend > 0.3 and bone_name in ["DEF-upper_arm.L", "DEF-forearm.L"]:
				use_custom_euler = true
				if "head" in _last_wound_bone:
					relaxed_deg = Vector3(88.0, 22.0, -18.0) if bone_name == "DEF-upper_arm.L" else Vector3(112.0, 0.0, 0.0)
				else:
					relaxed_deg = Vector3(54.0, 38.0, -24.0) if bone_name == "DEF-upper_arm.L" else Vector3(96.0, 0.0, 0.0)

			var err_angle: float = 0.0
			var err_axis_world: Vector3 = Vector3.ZERO
			if custom_err_angle >= 0.0:
				err_angle = custom_err_angle
				err_axis_world = custom_err_world
			else:
				var q_relaxed: Quaternion = _idle_rel_quats.get(bone_name, Quaternion.from_euler(Vector3(
					deg_to_rad(relaxed_deg.x), deg_to_rad(relaxed_deg.y), deg_to_rad(relaxed_deg.z)
				)))
				if use_custom_euler:
					q_relaxed = Quaternion.from_euler(Vector3(
						deg_to_rad(relaxed_deg.x), deg_to_rad(relaxed_deg.y), deg_to_rad(relaxed_deg.z)
					))
				var q_brace := Quaternion.from_euler(Vector3(
					deg_to_rad(brace_deg.x), deg_to_rad(brace_deg.y), deg_to_rad(brace_deg.z)
				))
				var q_target := q_relaxed.slerp(q_brace, _brace_blend)

				var q_err := (q_target * q_delta.inverse()).normalized()
				if q_err.w < 0.0:
					q_err = -q_err
				err_angle = 2.0 * acos(clampf(q_err.w, -1.0, 1.0))
				if err_angle > 0.001:
					var sin_half := sqrt(maxf(1.0 - q_err.w * q_err.w, 0.0))
					var err_axis_local := Vector3(q_err.x, q_err.y, q_err.z) / maxf(sin_half, 0.0001)
					err_axis_world = (rest_world_basis * err_axis_local).normalized()

			var rate: float = motor_frequency * tone_val
			var want_w: Vector3 = parent_omega + err_axis_world * (err_angle * rate)
			var k: float = clampf(damping_ratio * rate * delta * 2.0, 0.0, 0.85)
			dw += ((want_w - child_omega) * k).limit_length(max_angular_step)

		child_omega += dw
		var inertia_ratio: float = float(_own_inertia.get(bone_name, 0.01)) / maxf(float(_own_inertia.get(parent_name, 0.02)), 0.004)
		parent_omega -= dw * clampf(inertia_ratio, 0.0, 0.75)

		if child_omega.length() > max_angular_speed:
			child_omega = child_omega.normalized() * max_angular_speed
		if parent_omega.length() > max_angular_speed:
			parent_omega = parent_omega.normalized() * max_angular_speed

		new_omegas[bone_name] = child_omega
		new_omegas[parent_name] = parent_omega

		var child_lin_var: Variant = PhysicsServer3D.body_get_state(child_rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
		if child_lin_var is Vector3 and (child_lin_var as Vector3).length() > max_linear_speed:
			PhysicsServer3D.body_set_state(
				child_rid,
				PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,
				(child_lin_var as Vector3).normalized() * max_linear_speed
			)

	for n in new_omegas:
		var pb: PhysicalBone3D = _bones[n]
		var w: Vector3 = new_omegas[n]
		if w.is_finite():
			PhysicsServer3D.body_set_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, w)


func _compute_axis_soft_accel(angle: float, omega: float, min_ang: float, max_ang: float) -> float:
	var span := maxf(max_ang - min_ang, 0.08)
	var zone := span * soft_zone_ratio
	var accel := 0.0

	if angle > max_ang - zone:
		var pen := (angle - (max_ang - zone)) / maxf(zone, 0.01)
		var stiffness_curve := pen * pen if pen < 1.0 else (1.0 + (pen - 1.0) * 2.0)
		accel -= stiffness_curve * soft_limit_stiffness
		if omega > 0.0:
			accel -= omega * soft_limit_damping * clampf(pen, 0.25, 2.0)
	elif angle < min_ang + zone:
		var pen := ((min_ang + zone) - angle) / maxf(zone, 0.01)
		var stiffness_curve := pen * pen if pen < 1.0 else (1.0 + (pen - 1.0) * 2.0)
		accel += stiffness_curve * soft_limit_stiffness
		if omega < 0.0:
			accel -= omega * soft_limit_damping * clampf(pen, 0.25, 2.0)

	return accel


func activate_downed_ragdoll(
	initial_velocity: Vector3 = Vector3.ZERO,
	auto_recover_sec: float = 2.5
) -> void:
	ragdoll_mode = RagdollMode.DOWNED_COMBAT
	if euphoria != null:
		euphoria.stop_all_behaviors()
		euphoria.post_message("catchFall", {})
		euphoria.post_message("grab", {})
	activate_ragdoll(initial_velocity, 1.0, auto_recover_sec)


func record_bone_damage(bone_name: String, damage: float) -> void:
	if bone_name.is_empty():
		return
	var target: String = bone_name
	if not _bones.has(target):
		target = "DEF-spine.003"
	var prev: float = float(_damage_by_bone.get(target, 0.0))
	var next_dmg: float = prev + maxf(damage, 0.0)
	_damage_by_bone[target] = next_dmg
	var best_dmg: float = float(_damage_by_bone.get(_most_damaged_bone, -1.0))
	if next_dmg >= best_dmg:
		_most_damaged_bone = target
	_last_wound_bone = _most_damaged_bone


func has_missing_leg() -> bool:
	return _dismembered_bones.has("DEF-thigh.L") or _dismembered_bones.has("DEF-thigh.R")


func disable_dismembered_bones(bone_names: Array[String]) -> void:
	for bname in bone_names:
		_dismembered_bones[bname] = true
		if _bones.has(bname):
			var pb: PhysicalBone3D = _bones[bname]
			pb.collision_layer = 0
			pb.collision_mask = 0


func reset_dismembered_bones() -> void:
	_dismembered_bones.clear()
	for bname in _bones:
		var pb: PhysicalBone3D = _bones[bname]
		pb.collision_layer = 8
		pb.collision_mask = 1
		for ch in pb.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).disabled = false
	if _skeleton != null:
		for i in range(_skeleton.get_bone_count()):
			_skeleton.set_bone_pose_scale(i, Vector3.ONE)
		_skeleton.force_update_all_bone_transforms()


func _apply_dying_wound_clutch_force(delta: float) -> void:
	var target_b: String = _most_damaged_bone if _bones.has(_most_damaged_bone) else "DEF-spine.003"
	if not _bones.has(target_b):
		return
	var wound_pos: Vector3 = (_bones[target_b] as PhysicalBone3D).global_position
	var fade: float = clampf(1.0 - (_ragdoll_elapsed / 1.8), 0.0, 1.0)
	if fade <= 0.01:
		return

	var arms: Array[String] = []
	if not _dismembered_bones.has("DEF-upper_arm.L") and _bones.has("DEF-forearm.L"):
		arms.append("DEF-forearm.L")
	if not _dismembered_bones.has("DEF-upper_arm.R") and _bones.has("DEF-forearm.R"):
		arms.append("DEF-forearm.R")
	if arms.is_empty():
		return

	# Pick nearest available forearm to clutch the most-damaged wound; secondary arm helps on central hits.
	var primary: String = arms[0]
	if arms.size() == 2:
		var d0: float = (_bones[arms[0]] as PhysicalBone3D).global_position.distance_squared_to(wound_pos)
		var d1: float = (_bones[arms[1]] as PhysicalBone3D).global_position.distance_squared_to(wound_pos)
		if d1 < d0:
			primary = arms[1]

	for arm_name in arms:
		var is_primary: bool = (arm_name == primary)
		if not is_primary and not (target_b in ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-head", "DEF-neck", "DEF-hips"]):
			continue
		var fa: PhysicalBone3D = _bones[arm_name]
		var to_wound: Vector3 = wound_pos - fa.global_position
		var dist: float = to_wound.length()
		if dist > 0.06:
			var pull_strength: float = (18.0 if is_primary else 8.0) * fade * clampf(dist * 2.5, 0.25, 1.0)
			var imp: Vector3 = (to_wound.normalized() * pull_strength * delta).limit_length(2.2)
			PhysicsServer3D.body_set_state(fa.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)
			fa.apply_central_impulse(imp)
			var upper_name: String = "DEF-upper_arm.L" if arm_name.ends_with(".L") else "DEF-upper_arm.R"
			if _bones.has(upper_name):
				var ua: PhysicalBone3D = _bones[upper_name]
				var to_w_u: Vector3 = wound_pos - ua.global_position
				if to_w_u.length() > 0.08:
					PhysicsServer3D.body_set_state(ua.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)
					ua.apply_central_impulse((to_w_u.normalized() * (pull_strength * 0.45) * delta).limit_length(1.2))


func activate_dead_ragdoll(initial_velocity: Vector3 = Vector3.ZERO) -> void:
	ragdoll_mode = RagdollMode.DEAD
	_dead_enter_elapsed = 0.0
	_group_fades = {
		"legs": [0.16, 0.55],
		"spine": [0.22, 0.65],
		"head": [0.14, 0.45],
		"arms": [0.0, 0.02],
	}
	if euphoria != null:
		euphoria.stop_all_behaviors()
		var cfg: Dictionary = EuphoriaSDKScript.get_preset_config()
		if _most_damaged_bone != "DEF-head":
			euphoria.post_message("bodyWrithe", {
				"duration": minf(float(cfg.get("writhe_dur", 1.8)), 1.6),
				"intensity": 0.72,
				"clutch_wound": true,
			})
			euphoria.post_message("reachForWound", {
				"body_part": _most_damaged_bone,
				"delay": 0.02,
				"duration": 1.65,
				"strength": 1.0,
				"two_handed": true,
			})
		euphoria.post_message("catchFall", {"arms_strength": 0.45})
	activate_ragdoll(initial_velocity, 0.05, 0.0)
	_apply_dead_arm_drop_impulse()


func activate_euphoria_stumble(
	initial_vel: Vector3,
	hit_point: Vector3,
	shot_dir: Vector3,
	hit_bone: String,
	impulse: float,
	is_lethal: bool = false,
	shooter_pos: Vector3 = Vector3.ZERO
) -> void:
	ragdoll_mode = RagdollMode.EUPHORIA_STUMBLE
	_dead_enter_elapsed = 0.0
	_euphoria_is_lethal = is_lethal
	_euphoria_balance = 1.0
	_euphoria_step_phase = 0.0
	_euphoria_step_sign = 1.0 if randf() >= 0.5 else -1.0
	_euphoria_tilt_deg = 0.0
	if euphoria != null:
		var cfg: Dictionary = EuphoriaSDKScript.get_preset_config()
		euphoria.stop_all_behaviors()
		euphoria.post_message("configureBalance", {
			"max_steps": int(cfg.get("max_steps", 6)),
			"max_balance_time": float(cfg.get("balance_time", 1.35)),
			"fail_tilt_deg": float(cfg.get("fail_tilt_deg", 54.0)),
			"leg_stiffness": float(cfg.get("leg_stiffness", 1.08)),
		})
		euphoria.post_message("stayUpright", {
			"force_strength": 12.0 * float(cfg.get("leg_stiffness", 1.0)),
			"turn_toward_velocity": true,
			"use_forces": true,
		})
		euphoria.post_message("bodyBalance", {
			"arm_windmill": float(cfg.get("arm_windmill", 1.15)),
			"step_freq": 4.8,
		})
		euphoria.post_message("grab", {
			"grip_strength": float(cfg.get("grab_strength", 1.0)),
		})
		euphoria.post_message("catchFall", {})
		if shooter_pos != Vector3.ZERO and not is_lethal:
			euphoria.post_message("headLook", {"target_pos": shooter_pos, "duration": 1.35})
	activate_ragdoll(initial_vel, 1.0, 0.0)
	var imp_scale: float = float(EuphoriaSDKScript.get_preset_config().get("stumble_impulse_scale", 1.0))
	apply_localized_impulse(hit_point, shot_dir * (impulse * imp_scale), hit_bone, Vector3.ZERO)
	if euphoria != null:
		euphoria.post_message("shot", {
			"body_part": hit_bone if not hit_bone.is_empty() else "DEF-spine.003",
			"hit_point": hit_point,
			"impulse_dir": shot_dir,
			"impulse_mag": impulse,
			"shooter_pos": shooter_pos,
			"is_lethal": is_lethal,
			"reach_for_wound": true,
			"fling": true,
			"head_look": shooter_pos != Vector3.ZERO and not is_lethal,
		})


func record_animated_pose(delta: float) -> void:
	if state != State.INACTIVE or _skeleton == null or delta <= 0.0001:
		return
	var skel_xf: Transform3D = _skeleton.global_transform
	for bname in _bones:
		var idx: int = _skeleton.find_bone(bname)
		if idx == -1:
			continue
		var g_xf: Transform3D = skel_xf * _skeleton.get_bone_global_pose(idx)
		var pos: Vector3 = g_xf.origin
		var rot: Quaternion = g_xf.basis.orthonormalized().get_rotation_quaternion()
		if _prev_bone_global_pos.has(bname):
			var p_pos: Vector3 = _prev_bone_global_pos[bname]
			var p_rot: Quaternion = _prev_bone_global_rot[bname]
			_anim_bone_lin_vel[bname] = ((pos - p_pos) / delta).limit_length(14.0)
			var dq: Quaternion = (rot * p_rot.inverse()).normalized()
			if dq.w < 0.0:
				dq = -dq
			var ang: float = 2.0 * acos(clampf(dq.w, -1.0, 1.0))
			var s_h: float = sqrt(maxf(1.0 - dq.w * dq.w, 0.0))
			if ang > 0.001 and s_h > 0.0001:
				var axis: Vector3 = Vector3(dq.x, dq.y, dq.z) / s_h
				_anim_bone_ang_vel[bname] = (axis * (ang / delta)).limit_length(10.0)
			else:
				_anim_bone_ang_vel[bname] = Vector3.ZERO
		_prev_bone_global_pos[bname] = pos
		_prev_bone_global_rot[bname] = rot


func _apply_dead_arm_drop_impulse() -> void:
	var chest_basis: Basis = Basis.IDENTITY
	if _bones.has("DEF-spine.003"):
		chest_basis = (_bones["DEF-spine.003"] as PhysicalBone3D).global_transform.basis.orthonormalized()
	var drop_vec: Vector3 = (-chest_basis.y * 1.6 + chest_basis.z * 0.8 + Vector3.DOWN * 0.9)
	for bname in ["DEF-upper_arm.L", "DEF-upper_arm.R", "DEF-forearm.L", "DEF-forearm.R"]:
		if _bones.has(bname):
			var pb: PhysicalBone3D = _bones[bname]
			PhysicsServer3D.body_set_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)
			pb.apply_central_impulse(drop_vec)


func _apply_euphoria_balance(delta: float, hips_vel: Vector3, ground_dist: float) -> void:
	if not _bones.has("DEF-hips"):
		return
	var hips: PhysicalBone3D = _bones["DEF-hips"]
	var hips_basis: Basis = hips.global_transform.basis.orthonormalized()
	var up_dot: float = clampf(hips_basis.y.dot(Vector3.UP), -1.0, 1.0)
	_euphoria_tilt_deg = rad_to_deg(acos(up_dot))

	var hips_vel_xz: Vector3 = Vector3(hips_vel.x, 0.0, hips_vel.z)
	_euphoria_step_phase += delta * (4.5 + hips_vel_xz.length() * 2.4)
	_euphoria_balance = clampf(1.0 - maxf((_euphoria_tilt_deg - 24.0) / 28.0, 0.0), 0.0, 1.0)
	if _euphoria_tilt_deg >= 48.0 or ground_dist >= 1.15:
		return

	# Pelvis & torso upright support
	var up_corr: Vector3 = hips_basis.y.cross(Vector3.UP)
	for bname in ["DEF-hips", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003"]:
		if not _bones.has(bname):
			continue
		var pb: PhysicalBone3D = _bones[bname]
		var ov: Variant = PhysicsServer3D.body_get_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)
		var cur_w: Vector3 = ov if ov is Vector3 else Vector3.ZERO
		var gain: float = 12.0 if bname == "DEF-hips" else 7.5
		var next_w: Vector3 = cur_w + (up_corr * (gain * _euphoria_balance) * delta).limit_length(4.5)
		PhysicsServer3D.body_set_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, next_w)

	# Gentle leg-support buoyancy keeping pelvis near standing height
	var height_err: float = clampf(0.90 - ground_dist, 0.0, 0.35)
	if height_err > 0.01:
		hips.apply_central_impulse(Vector3.UP * (height_err * 145.0 * delta * _euphoria_balance))


func _capture_idle_pose_targets() -> void:
	_idle_rel_quats.clear()
	if _skeleton == null:
		return
	var anim_player: AnimationPlayer = null
	if _anim_tree != null and _anim_tree.anim_player != NodePath(""):
		anim_player = _anim_tree.get_node_or_null(_anim_tree.anim_player) as AnimationPlayer
	if anim_player == null and _skeleton.get_parent() != null:
		anim_player = DevMaterials.find_animation_player(_skeleton.get_parent())
	if anim_player == null:
		return

	var idle_anim: Animation = null
	for candidate in ["Idle", "UAL_Library/Idle"]:
		if anim_player.has_animation(candidate):
			idle_anim = anim_player.get_animation(candidate)
			break
	if idle_anim == null:
		return

	var track_by_bone: Dictionary = {}
	for t in range(idle_anim.get_track_count()):
		if idle_anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var np: NodePath = idle_anim.track_get_path(t)
			if np.get_subname_count() > 0:
				track_by_bone[String(np.get_subname(0))] = t

	var b_count: int = _skeleton.get_bone_count()
	var global_rots: Array[Quaternion] = []
	global_rots.resize(b_count)
	for i in range(b_count):
		var b_name: String = _skeleton.get_bone_name(i)
		var q_local: Quaternion = _skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
		if track_by_bone.has(b_name):
			var t_idx: int = int(track_by_bone[b_name])
			q_local = idle_anim.rotation_track_interpolate(t_idx, 0.0).normalized()
		var p_idx: int = _skeleton.get_bone_parent(i)
		if p_idx >= 0:
			global_rots[i] = (global_rots[p_idx] * q_local).normalized()
		else:
			global_rots[i] = q_local

	for spec in _bone_specs:
		var bone_name: String = spec["name"]
		var parent_name: String = spec["parent"]
		if parent_name.is_empty():
			continue
		var c_idx: int = _skeleton.find_bone(bone_name)
		var p_idx: int = _skeleton.find_bone(parent_name)
		if c_idx < 0 or p_idx < 0:
			continue
		var q_actual_idle: Quaternion = (global_rots[p_idx].inverse() * global_rots[c_idx]).normalized()
		var q_rest: Quaternion = _rest_rel_quats.get(bone_name, Quaternion.IDENTITY)
		_idle_rel_quats[bone_name] = (q_rest.inverse() * q_actual_idle).normalized()


func push_ragdoll_nearby(world_pos: Vector3, push_vel: Vector3, radius: float = 0.75) -> void:
	if state != State.RAGDOLL or _bones.is_empty():
		return
	var r2: float = radius * radius
	var push_dir: Vector3 = Vector3(push_vel.x, 0.0, push_vel.z)
	if push_dir.length_squared() < 0.05:
		return
	var imp: Vector3 = push_dir.limit_length(4.5) * 0.35 + Vector3(0.0, 0.35, 0.0)
	for n in _bones:
		var pb: PhysicalBone3D = _bones[n]
		if pb.global_position.distance_squared_to(world_pos + Vector3(0.0, 0.35, 0.0)) <= r2:
			PhysicsServer3D.body_set_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)
			pb.apply_central_impulse(imp)


func is_supine() -> bool:
	return _is_supine


func force_reset_from_ragdoll() -> void:
	if _simulator != null:
		_simulator.physical_bones_stop_simulation()
		_simulator.active = false
	for col in _owner_collision_shapes:
		col.disabled = false
	if _visual_root != null:
		var cm := _visual_root.get_node_or_null("CharacterModel") as Node3D
		if cm != null:
			cm.position.y = 0.0
	ragdoll_mode = RagdollMode.NONE
	state = State.INACTIVE
	_pose_snapshot.clear()
	_ragdoll_elapsed = 0.0
	_dead_enter_elapsed = 0.0
	_total_knockdown_elapsed = 0.0
	_euphoria_out = {}
	if euphoria != null:
		euphoria.stop_all_behaviors()
	_downed_elapsed = 0.0
	_downed_blend = 0.0
	_settled_timer = 0.0
	_auto_recover_after = 0.0
	_damage_by_bone.clear()
	_most_damaged_bone = "DEF-spine.003"
	reset_dismembered_bones()
	if _visual_root != null:
		var cm := _visual_root.get_node_or_null("CharacterModel") as Node3D
		if cm != null:
			cm.position.y = 0.0
	if _anim_tree != null:
		_anim_tree.active = true
		var playback := _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
		if playback != null:
			playback.start("Idle")


func activate_ragdoll(
	initial_velocity: Vector3 = Vector3.ZERO,
	strength: float = 1.0,
	auto_recover_sec: float = 0.0
) -> void:
	if _simulator == null or _skeleton == null:
		return
	posture_strength = strength
	_auto_recover_after = auto_recover_sec
	_settled_timer = 0.0
	_ragdoll_elapsed = 0.0
	_dead_enter_elapsed = 0.0
	_total_knockdown_elapsed = 0.0
	_downed_elapsed = 0.0
	_downed_blend = 0.0
	_brace_blend = 0.0
	_settled_blend = 0.0
	state = State.RAGDOLL

	for col in _owner_collision_shapes:
		col.disabled = true
	if _anim_tree != null:
		_anim_tree.active = false

	_simulator.active = true
	_simulator.influence = 1.0
	_simulator.physical_bones_start_simulation()

	var start_vel := initial_velocity
	if start_vel.length() > 24.0:
		start_vel = start_vel.normalized() * 24.0
	if start_vel.length_squared() < 0.05:
		start_vel = Vector3(0.0, -0.35, 0.25)

	for bone_name in _bones:
		var pbone: PhysicalBone3D = _bones[bone_name]
		pbone.angular_damp = 0.55 if ragdoll_mode == RagdollMode.DEAD else 2.0
		pbone.linear_damp = 0.30 if ragdoll_mode == RagdollMode.DEAD else 0.5
		var bone_lin: Vector3 = start_vel
		if _anim_bone_lin_vel.has(bone_name):
			bone_lin = (start_vel * 0.5 + (_anim_bone_lin_vel[bone_name] as Vector3) * 0.5).limit_length(24.0)
		PhysicsServer3D.body_set_state(
			pbone.get_rid(),
			PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,
			bone_lin
		)
		if _anim_bone_ang_vel.has(bone_name):
			PhysicsServer3D.body_set_state(
				pbone.get_rid(),
				PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,
				(_anim_bone_ang_vel[bone_name] as Vector3) * 0.5
			)

	ragdoll_started.emit()


func apply_dive_tumble_torque(dive_forward: Vector3) -> void:
	if state != State.RAGDOLL:
		return
	var fwd := Vector3(dive_forward.x, 0.0, dive_forward.z).normalized()
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	var pitch_axis := Vector3.UP.cross(fwd).normalized()

	if _bones.has("DEF-spine.003"):
		var chest: PhysicalBone3D = _bones["DEF-spine.003"]
		PhysicsServer3D.body_apply_torque_impulse(chest.get_rid(), pitch_axis * 1.4)
	if _bones.has("DEF-thigh.L"):
		PhysicsServer3D.body_apply_torque_impulse((_bones["DEF-thigh.L"] as PhysicalBone3D).get_rid(), pitch_axis * 0.9)
	if _bones.has("DEF-thigh.R"):
		PhysicsServer3D.body_apply_torque_impulse((_bones["DEF-thigh.R"] as PhysicalBone3D).get_rid(), pitch_axis * 0.9)


func apply_localized_impulse(
	world_point: Vector3,
	impulse: Vector3,
	bone_name: String = "",
	rotational_torque: Vector3 = Vector3.ZERO
) -> void:
	if state != State.RAGDOLL:
		return

	var target_name := bone_name
	if target_name.is_empty() or not _bones.has(target_name):
		target_name = find_closest_ragdoll_bone(world_point)
	if target_name.is_empty() or not _bones.has(target_name):
		return
	_last_wound_bone = target_name

	var bone: PhysicalBone3D = _bones[target_name]
	var offset := world_point - bone.global_position
	bone.apply_impulse(impulse, offset)
	if rotational_torque.length_squared() > 0.0001:
		PhysicsServer3D.body_apply_torque_impulse(bone.get_rid(), rotational_torque)

	# Counter-rotational torque for realistic cinematic reactions by hit region.
	var shot_dir := impulse.normalized()
	if target_name == "DEF-head":
		var snap_axis := Vector3.UP.cross(shot_dir).normalized()
		PhysicsServer3D.body_apply_torque_impulse(bone.get_rid(), snap_axis * 1.2)
	elif target_name in ["DEF-thigh.L", "DEF-thigh.R", "DEF-shin.L", "DEF-shin.R"]:
		if _bones.has("DEF-hips"):
			var hips: PhysicalBone3D = _bones["DEF-hips"]
			PhysicsServer3D.body_apply_torque_impulse(hips.get_rid(), -rotational_torque * 0.6)
	elif target_name in ["DEF-upper_arm.L", "DEF-upper_arm.R", "DEF-forearm.L", "DEF-forearm.R"]:
		if _bones.has("DEF-spine.003"):
			var chest: PhysicalBone3D = _bones["DEF-spine.003"]
			PhysicsServer3D.body_apply_torque_impulse(chest.get_rid(), rotational_torque * 0.7)

	if target_name != "DEF-spine.003" and _bones.has("DEF-spine.003"):
		var chest: PhysicalBone3D = _bones["DEF-spine.003"]
		chest.apply_impulse(impulse * 0.25, Vector3.ZERO)
	if target_name != "DEF-hips" and _bones.has("DEF-hips"):
		var hips: PhysicalBone3D = _bones["DEF-hips"]
		hips.apply_impulse(impulse * 0.18, Vector3.ZERO)

	if euphoria != null and not _euphoria_is_lethal and ragdoll_mode != RagdollMode.DEAD and euphoria.is_behavior_active("shot"):
		euphoria.post_message("shot", {
			"body_part": target_name,
			"hit_point": world_point,
			"impulse_dir": shot_dir,
			"impulse_mag": impulse.length(),
			"is_lethal": false,
			"reach_for_wound": true,
			"fling": true,
		})


func apply_explosion_launch(blast_center: Vector3, impulse_mag: float) -> void:
	if state != State.RAGDOLL or _bones.is_empty():
		return
	if euphoria != null and ragdoll_mode != RagdollMode.DEAD:
		euphoria.post_message("highFall", {"arms_flail": 1.15, "duration": 2.4})
		euphoria.post_message("pedalLegs", {"frequency": 12.0, "amplitude": 1.0, "duration": 1.9})
		euphoria.post_message("catchFall", {"arms_strength": 1.1})
	var launch_bones: Array[String] = [
		"DEF-hips", "DEF-spine.002", "DEF-spine.003",
		"DEF-thigh.L", "DEF-thigh.R", "DEF-upper_arm.L", "DEF-upper_arm.R"
	]
	for n in _bones:
		var pb_wake: PhysicalBone3D = _bones[n]
		PhysicsServer3D.body_set_state(pb_wake.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)
	for bname in launch_bones:
		if not _bones.has(bname):
			continue
		var pb: PhysicalBone3D = _bones[bname]
		var away: Vector3 = pb.global_position - blast_center
		var horiz: Vector3 = Vector3(away.x, 0.0, away.z)
		var h_dir: Vector3 = horiz.normalized() if horiz.length_squared() > 0.01 else Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
		var dir: Vector3 = (h_dir + Vector3(0.0, 0.58, 0.0)).normalized()
		var scale_f: float = 0.52 if bname in ["DEF-hips", "DEF-spine.003"] else 0.24
		pb.apply_central_impulse(dir * (impulse_mag * scale_f))
		var spin: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized() * (impulse_mag * 0.18)
		PhysicsServer3D.body_apply_torque_impulse(pb.get_rid(), spin)


func _snapshot_skeleton_poses() -> void:
	_pose_snapshot.clear()
	for i in range(_skeleton.get_bone_count()):
		var bone_global := _skeleton.get_bone_global_pose(i)
		var parent_idx := _skeleton.get_bone_parent(i)
		var local_xform := bone_global
		if parent_idx != -1:
			local_xform = _skeleton.get_bone_global_pose(parent_idx).affine_inverse() * bone_global
		_pose_snapshot.append({
			"pos": local_xform.origin,
			"rot": local_xform.basis.orthonormalized().get_rotation_quaternion(),
			"scale": local_xform.basis.get_scale(),
		})


func _place_owner_on_ground_from_ragdoll(pelvis_pos: Vector3, chest_pos: Vector3) -> void:
	if _owner_body != null:
		var ground_pos := pelvis_pos
		var space := _owner_body.get_world_3d().direct_space_state
		if space != null:
			var query := PhysicsRayQueryParameters3D.create(
				pelvis_pos + Vector3(0.0, 0.6, 0.0),
				pelvis_pos + Vector3(0.0, -2.5, 0.0),
				1
			)
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				ground_pos = hit["position"]
		_owner_body.global_position = ground_pos
		_owner_body.velocity = Vector3.ZERO

	if _visual_root != null:
		var horiz := chest_pos - pelvis_pos
		horiz.y = 0.0
		if horiz.length_squared() > 0.01:
			_visual_root.rotation.y = atan2(horiz.x, horiz.z)


func _enter_downed_shooting() -> void:
	if state != State.RAGDOLL or _skeleton == null:
		return

	_snapshot_skeleton_poses()
	var pelvis_pos := get_pelvis_world_position()
	var chest_pos := pelvis_pos
	_is_supine = true
	if _bones.has("DEF-spine.003"):
		var chest_pb: PhysicalBone3D = _bones["DEF-spine.003"]
		chest_pos = chest_pb.global_position
		_is_supine = chest_pb.global_transform.basis.z.y >= 0.0
	elif _bones.has("DEF-hips"):
		var hips_pb: PhysicalBone3D = _bones["DEF-hips"]
		_is_supine = hips_pb.global_transform.basis.z.y >= 0.0

	_simulator.physical_bones_stop_simulation()
	_simulator.active = false
	_place_owner_on_ground_from_ragdoll(pelvis_pos, chest_pos)

	if _anim_tree != null:
		_anim_tree.active = true
		var playback := _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
		if playback != null:
			playback.travel("Idle")

	_downed_elapsed = 0.0
	_downed_blend = 0.0
	_euphoria_out = {}
	if euphoria != null:
		euphoria.stop_all_behaviors()
	state = State.DOWNED_SHOOT
	downed_shooting_started.emit()


func apply_downed_shoot_pose(skel: Skeleton3D, aim_target_point: Vector3, recoil_kick: float) -> void:
	if state != State.DOWNED_SHOOT or skel == null:
		return

	var b: float = _downed_blend * _downed_blend * (3.0 - 2.0 * _downed_blend)
	var count := mini(skel.get_bone_count(), _pose_snapshot.size())
	for i in range(count):
		var snap: Dictionary = _pose_snapshot[i]
		var target_pos: Vector3 = skel.get_bone_pose_position(i)
		var target_rot: Quaternion = skel.get_bone_pose_rotation(i)
		var target_scale: Vector3 = skel.get_bone_pose_scale(i)
		skel.set_bone_pose_position(i, (snap["pos"] as Vector3).lerp(target_pos, b))
		skel.set_bone_pose_rotation(i, (snap["rot"] as Quaternion).slerp(target_rot, b))
		skel.set_bone_pose_scale(i, (snap["scale"] as Vector3).lerp(target_scale, b))

	if _owner_body != null and _visual_root != null and aim_target_point != Vector3.ZERO:
		var to_aim: Vector3 = aim_target_point - _owner_body.global_position
		to_aim.y = 0.0
		if to_aim.length_squared() > 0.04:
			var aim_yaw: float = atan2(to_aim.x, to_aim.z)
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, aim_yaw, 0.14)

	if _visual_root != null:
		var cm := _visual_root.get_node_or_null("CharacterModel") as Node3D
		if cm != null:
			cm.position.y = lerpf(0.0, -0.74 if _is_supine else -0.76, b)

	if _is_supine:
		_blend_bone_from_rest(skel, "DEF-hips", Vector3(deg_to_rad(-74.0), 0.0, 0.0), b)
		_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-48.0), 0.0, deg_to_rad(8.0)), b)
		_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(-48.0), 0.0, deg_to_rad(-8.0)), b)
		_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(78.0), 0.0, 0.0), b)
		_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(78.0), 0.0, 0.0), b)
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(20.0), 0.0, 0.0), b)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(18.0), 0.0, 0.0), b)
		_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(14.0), 0.0, 0.0), b)
	else:
		_blend_bone_from_rest(skel, "DEF-hips", Vector3(deg_to_rad(76.0), 0.0, 0.0), b)
		_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(6.0)), b)
		_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(-6.0)), b)
		_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(8.0), 0.0, 0.0), b)
		_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(8.0), 0.0, 0.0), b)
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(-16.0), 0.0, 0.0), b)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(-16.0), 0.0, 0.0), b)
		_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(-14.0), 0.0, 0.0), b)

	# World-space right arm aiming (compensates for prone/supine DEF-hips pitch so gun points at target!)
	if _owner_body != null and _visual_root != null and aim_target_point != Vector3.ZERO:
		var chest_world: Vector3 = _owner_body.global_position + Vector3(0.0, 0.42, 0.0)
		var world_dir: Vector3 = (aim_target_point - chest_world).normalized()
		if world_dir.length_squared() > 0.001:
			var local_dir: Vector3 = (_visual_root.global_transform.basis.inverse() * world_dir).normalized()
			var local_yaw: float = clampf(atan2(local_dir.x, local_dir.z), deg_to_rad(-85.0), deg_to_rad(85.0))
			var rec: float = recoil_kick * 0.16
			_blend_bone_from_rest(skel, "DEF-neck", Vector3(deg_to_rad(-18.0 if not _is_supine else 18.0), local_yaw * 0.25, 0.0), b * 0.85)
			_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(-16.0 if not _is_supine else 16.0), local_yaw * 0.30, 0.0), b * 0.85)
			skel.force_update_all_bone_transforms()
			var arm_r_idx: int = skel.find_bone("DEF-upper_arm.R")
			if arm_r_idx != -1:
				var p_idx: int = skel.get_bone_parent(arm_r_idx)
				var p_world_basis: Basis = (skel.global_transform * skel.get_bone_global_pose(p_idx)).basis.orthonormalized() if p_idx != -1 else skel.global_transform.basis.orthonormalized()
				var arm_world_xf: Transform3D = skel.global_transform * skel.get_bone_global_pose(arm_r_idx)
				var cur_world_y: Vector3 = arm_world_xf.basis.y.normalized()
				var want_world_dir: Vector3 = (aim_target_point - arm_world_xf.origin).normalized()
				if want_world_dir.length_squared() > 0.001:
					var q_delta_world: Quaternion = Quaternion(cur_world_y, want_world_dir).normalized()
					var target_world_basis: Basis = (Basis(q_delta_world) * arm_world_xf.basis).orthonormalized()
					var target_local_q: Quaternion = (p_world_basis.inverse() * target_world_basis).get_rotation_quaternion().normalized()
					var cur_q: Quaternion = skel.get_bone_pose_rotation(arm_r_idx)
					skel.set_bone_pose_rotation(arm_r_idx, cur_q.slerp(target_local_q, b))
					skel.force_update_all_bone_transforms()
			_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(14.0) - rec * 0.6, 0.0, 0.0), b)
			_blend_bone_from_rest(skel, "DEF-hand.R", Vector3(-rec * 1.4, 0.0, 0.0), b)

	# Left arm braced on the floor beside left shoulder via TwoBoneIK
	if _owner_body != null and _visual_root != null:
		var vis_basis: Basis = _visual_root.global_transform.basis.orthonormalized()
		var prop_pos: Vector3 = _owner_body.global_position + vis_basis.x * 0.34 + vis_basis.z * 0.22 + Vector3(0.0, 0.06, 0.0)
		var pole_pos: Vector3 = prop_pos + vis_basis.x * 0.45 + Vector3.UP * 0.25 - vis_basis.z * 0.15
		TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", prop_pos, pole_pos, b * 0.85)


func _blend_bone_from_rest(skel: Skeleton3D, bone_name: String, euler_rad: Vector3, weight: float) -> void:
	var idx: int = skel.find_bone(bone_name)
	if idx == -1:
		return
	var cur: Quaternion = skel.get_bone_pose_rotation(idx)
	var rest_rot: Quaternion = skel.get_bone_rest(idx).basis.orthonormalized().get_rotation_quaternion()
	var target: Quaternion = rest_rot * Quaternion.from_euler(euler_rad)
	skel.set_bone_pose_rotation(idx, cur.slerp(target, clampf(weight, 0.0, 1.0)))


func _start_standing_recovery() -> void:
	if _skeleton == null or has_missing_leg():
		return
	_snapshot_skeleton_poses()
	var pelvis_pos := get_pelvis_world_position()
	var chest_pos := pelvis_pos
	if _bones.has("DEF-spine.003"):
		chest_pos = (_bones["DEF-spine.003"] as PhysicalBone3D).global_position
	_simulator.physical_bones_stop_simulation()
	_simulator.active = false
	_place_owner_on_ground_from_ragdoll(pelvis_pos, chest_pos)
	for col in _owner_collision_shapes:
		col.disabled = false
	if _visual_root != null:
		var cm := _visual_root.get_node_or_null("CharacterModel") as Node3D
		if cm != null:
			cm.position.y = 0.0
	if _anim_tree != null:
		_anim_tree.active = true
		var playback := _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
		if playback != null:
			playback.travel("Idle")
	_is_standing_recovery = true
	_recovery_match_duration = 0.24
	_recovery_total_duration = 0.24
	_recovery_elapsed = 0.0
	_euphoria_out = {}
	if euphoria != null:
		euphoria.stop_all_behaviors()
	state = State.RECOVERING
	ragdoll_recovery_started.emit()


func start_rag2n_recovery() -> void:
	if ragdoll_mode == RagdollMode.DEAD or (state != State.RAGDOLL and state != State.DOWNED_SHOOT) or _skeleton == null:
		return
	if has_missing_leg():
		cannot_stand_missing_leg.emit()
		return

	_snapshot_skeleton_poses()

	if state == State.RAGDOLL:
		var pelvis_pos := get_pelvis_world_position()
		var chest_pos := pelvis_pos
		if _bones.has("DEF-spine.003"):
			var chest_pb: PhysicalBone3D = _bones["DEF-spine.003"]
			chest_pos = chest_pb.global_position
			_is_supine = chest_pb.global_transform.basis.z.y >= 0.0
		elif _bones.has("DEF-hips"):
			_is_supine = (_bones["DEF-hips"] as PhysicalBone3D).global_transform.basis.z.y >= 0.0
		_simulator.physical_bones_stop_simulation()
		_simulator.active = false
		_place_owner_on_ground_from_ragdoll(pelvis_pos, chest_pos)

	for col in _owner_collision_shapes:
		col.disabled = false
	if _visual_root != null:
		var cm := _visual_root.get_node_or_null("CharacterModel") as Node3D
		if cm != null:
			cm.position.y = 0.0

	if _anim_tree != null:
		_anim_tree.active = true
		var playback := _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
		if playback != null:
			var getup_state: String = "GetUpBack" if _is_supine else "GetUpFront"
			var sm: AnimationNodeStateMachine = _anim_tree.tree_root as AnimationNodeStateMachine
			if sm != null and sm.has_node(getup_state):
				playback.travel(getup_state)
			else:
				playback.travel("Idle")

	_is_standing_recovery = false
	_recovery_match_duration = 0.20
	_recovery_total_duration = 0.88
	_recovery_elapsed = 0.0
	_euphoria_out = {}
	if euphoria != null:
		euphoria.stop_all_behaviors()
	state = State.RECOVERING
	ragdoll_recovery_started.emit()


func step_recovery(delta: float) -> void:
	if state != State.RECOVERING:
		return
	_recovery_elapsed += delta
	if _recovery_elapsed >= maxf(_recovery_total_duration, 0.05):
		var was_standing: bool = _is_standing_recovery
		_is_standing_recovery = false
		state = State.INACTIVE
		ragdoll_mode = RagdollMode.NONE
		_pose_snapshot.clear()
		if was_standing:
			standing_recovery_finished.emit()
		ragdoll_recovery_finished.emit()


func apply_recovery_blend(skel: Skeleton3D) -> void:
	if state != State.RECOVERING or skel == null:
		return
	if _recovery_elapsed >= _recovery_match_duration:
		return

	var count := mini(skel.get_bone_count(), _pose_snapshot.size())
	for i in range(count):
		var bname: String = skel.get_bone_name(i)
		var delay: float = 0.0
		var span: float = 0.14
		if "thigh" in bname or "shin" in bname or "foot" in bname:
			delay = 0.03
			span = 0.15
		elif "arm" in bname or "hand" in bname or "head" in bname or "neck" in bname or "shoulder" in bname:
			delay = 0.05
			span = 0.15
		var t: float = clampf((_recovery_elapsed - delay) / maxf(span, 0.05), 0.0, 1.0)
		var smooth: float = t * t * (3.0 - 2.0 * t)

		var snap := _pose_snapshot[i]
		var target_pos := skel.get_bone_pose_position(i)
		var target_rot := skel.get_bone_pose_rotation(i)
		var target_scale := skel.get_bone_pose_scale(i)

		skel.set_bone_pose_position(i, (snap["pos"] as Vector3).lerp(target_pos, smooth))
		skel.set_bone_pose_rotation(i, (snap["rot"] as Quaternion).slerp(target_rot, smooth))
		skel.set_bone_pose_scale(i, (snap["scale"] as Vector3).lerp(target_scale, smooth))


func is_active() -> bool:
	return state != State.INACTIVE


func is_ragdolled() -> bool:
	return state == State.RAGDOLL


func is_downed_shooting() -> bool:
	return state == State.DOWNED_SHOOT


func is_dead() -> bool:
	return ragdoll_mode == RagdollMode.DEAD


func is_recovering() -> bool:
	return state == State.RECOVERING


func get_pelvis_world_position() -> Vector3:
	if _bones.has("DEF-hips"):
		return (_bones["DEF-hips"] as PhysicalBone3D).global_position
	if _owner_body != null:
		return _owner_body.global_position + Vector3(0.0, 0.9, 0.0)
	return Vector3.ZERO


func find_closest_ragdoll_bone(world_point: Vector3) -> String:
	var best_name := "DEF-spine.003"
	var best_dist := INF
	for bone_name in _bones:
		var pbone: PhysicalBone3D = _bones[bone_name]
		var d := pbone.global_position.distance_squared_to(world_point)
		if d < best_dist:
			best_dist = d
			best_name = bone_name
	return best_name


func find_closest_skeleton_bone(world_point: Vector3) -> String:
	if _skeleton == null:
		return "DEF-spine.003"
	var best_name := "DEF-spine.003"
	var best_dist := INF
	for bone_name in _bones:
		var idx := _skeleton.find_bone(bone_name)
		if idx == -1:
			continue
		var bone_world := _skeleton.global_transform * _skeleton.get_bone_global_pose(idx).origin
		var d := bone_world.distance_squared_to(world_point)
		if d < best_dist:
			best_dist = d
			best_name = bone_name
	return best_name
