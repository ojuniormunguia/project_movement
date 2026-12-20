class_name PlayerController
extends CharacterBody3D
## GTA 6-style third-person character controller with over-the-shoulder camera,
## deterministic AnimationTree locomotion, wall face-plant/press reaction, parkour, weapon, and soft-limit ragdoll.

signal player_damaged(damage: float, hit_origin: Vector3)
signal takedown_rewarded(source_label: String, hp_gained: int, ammo_text: String)

enum State {
	LOCOMOTION,
	CROUCH,
	SLIDE,
	ROLL,
	COVER,
	AIRBORNE,
	WALL_PRESS,
	PARKOUR,
	DIVE,
	DIVE_GROUNDED,
	DIVE_GETUP,
	PRONE_CRAWL,
	MEATSHIELD,
	TAKEDOWN,
	SEATED,
	RAGDOLL,
	DOWNED_SHOOT,
	RAG2N_RECOVERY,
	DEAD,
}

const MAX_STEP_HEIGHT: float = 0.45

@export_group("Movement")
@export var walk_speed: float = 2.15
@export var sprint_speed: float = 5.8
@export var aim_move_speed: float = 2.2
@export var crouch_speed: float = 1.9
@export var ground_accel: float = 38.0
@export var ground_decel: float = 48.0
@export var air_control: float = 0.25
@export var jump_velocity: float = 7.4
@export var gravity: float = 20.0
@export var fall_gravity_mult: float = 1.2
@export var turn_speed: float = 12.0
@export var bank_angle_max: float = 0.14

@export_group("Camera")
@export var mouse_sensitivity: float = 0.0024
@export var min_pitch_deg: float = -65.0
@export var max_pitch_deg: float = 55.0
@export var default_arm_length: float = 3.2
@export var aim_arm_length: float = 1.65
@export var default_arm_offset: Vector3 = Vector3(0.55, 0.12, 0.0)
@export var aim_arm_offset: Vector3 = Vector3(0.72, 0.18, 0.0)
@export var default_fov: float = 65.0
@export var aim_fov: float = 46.0

@export_group("Shootdodge")
@export var dive_horiz_speed: float = 9.5
@export var dive_vert_launch: float = 6.2
@export var dive_gravity: float = 15.5

@export_group("Combat & Bullet Time")
@export var max_health: float = 100.0
@export var passive_regen_delay: float = 3.0
@export var passive_regen_rate: float = 8.0
@export var passive_regen_cap: float = 50.0
@export var heal_item_amount: float = 50.0
@export var max_armor: float = 100.0
@export var armor_plate_amount: float = 50.0
@export var bullet_time_scale: float = 0.30
@export var dive_slowmo_scale: float = 0.45
@export var bullet_time_max: float = 6.0
@export var bullet_time_drain: float = 1.0
@export var bullet_time_recharge: float = 0.22
var cool_kill_refill_mult: float = 1.0
var move_speed_mult: float = 1.0
var damage_reduction: float = 0.0

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual_root: Node3D = $VisualRoot
@onready var character_model: Node3D = $VisualRoot/CharacterModel
@onready var wall_chest_ray: RayCast3D = $VisualRoot/WallChestRay
@onready var wall_head_ray: RayCast3D = $VisualRoot/WallHeadRay
@onready var wall_torso_shape: ShapeCast3D = $VisualRoot/WallTorsoShape

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D

@onready var anim_tree: AnimationTree = $AnimationTree
@onready var parkour: ParkourComponent = $ParkourComponent
@onready var ragdoll: SoftRagdollController = $SoftRagdollController
@onready var weapon: WeaponComponent = $WeaponComponent
@onready var cover: CoverComponent = $CoverComponent

var state: State = State.LOCOMOTION
var is_aiming: bool = false
var is_crouching: bool = false
var health: float = 100.0
var armor: float = 0.0
var bullet_time_active: bool = false
var bullet_time_energy: float = 6.0

var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _playback: AnimationNodeStateMachinePlayback
var _pose_modifier: ProceduralPoseModifier

var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.22
var _recoil_pitch: float = 0.0
var _recoil_yaw: float = 0.0
var _recoil_kick: float = 0.0
var _mouse_captured: bool = true

var _wall_press_amount: float = 0.0
var _wall_impact_jolt: float = 0.0
var _was_on_floor: bool = true
var _shoot_timer: float = 0.0
var _aim_hold_timer: float = 0.0
var _aim_weight: float = 0.0
var _aim_target_point: Vector3 = Vector3.ZERO
var _jump_start_timer: float = 0.0
var _jump_land_timer: float = 0.0
var _dive_elapsed: float = 0.0
var _dive_forward: Vector3 = Vector3.FORWARD
var _dive_is_supine: bool = true
var _dive_ground_elapsed: float = 0.0
var _dive_getup_elapsed: float = 0.0
var _dive_getup_duration: float = 0.28
var _knockdown_cooldown: float = 0.0
var _model_y_offset: float = 0.0
var _slide_timer: float = 0.0
var _slide_dir: Vector3 = Vector3.FORWARD
var _slide_speed: float = 8.0
var _roll_timer: float = 0.0
var _roll_dir: Vector3 = Vector3.FORWARD
var _crouch_tap_timer: float = 0.0
var _dive_slowmo_timer: float = 0.0
var shoulder_side: float = 1.0
var _shoulder_blend: float = 1.0
var _rmb_release_time: float = -99.0
var _cover_reenter_cooldown: float = 0.0
var _c_hold_active: bool = false
var _c_hold_time: float = 0.0
var _crawl_cycle: float = 0.0
var _aim_zoom_level: float = 0.35
var _hip_cam_distance: float = 3.2
var _muzzle_obstructed: bool = false
var _obstruction_point: Vector3 = Vector3.ZERO
var _dismember: DismembermentHelper = DismembermentHelper.new()
var _pelvis_ground_offset: float = 0.0
var _spawn_transform: Transform3D = Transform3D.IDENTITY
var _death_elapsed: float = 0.0
var _capsule_height: float = 1.78
var _move_blend: float = 0.0
var _move_blend_2d: Vector2 = Vector2.ZERO
var _torso_lean: Vector2 = Vector2.ZERO
var _requested_anim_state: String = ""
var _bank_angle: float = 0.0

var _flinch_timer: float = 0.0
var _flinch_duration: float = 0.32
var _flinch_bone: String = ""
var _flinch_local_dir: Vector3 = Vector3.ZERO
var _stagger_timer: float = 0.0
var _stagger_duration: float = 0.55
var _stagger_local_dir: Vector3 = Vector3.ZERO
var _wound_helper: WoundReactionHelper = WoundReactionHelper.new()
var _time_since_damage: float = 99.0
var _heal_anim_timer: float = 0.0
var _footstep_timer: float = 0.0
var _quick_grenade_aiming: bool = false
var _grenade_arc_mesh: MeshInstance3D = null
var _camera_shake: float = 0.0
var _gun_fov_kick: float = 0.0
var _gun_juice_intensity: float = 0.0
var _music_shake_strength: float = 0.0
var _music_fov_pulse: float = 0.0
var _music_roll_phase: float = 0.0
var meatshield_enemy: EnemyAI = null
var _choke_sfx_timer: float = 0.0
var _throw_anim_timer: float = 0.0
var _nearby_grabbable: EnemyAI = null
var _nearby_takedown_target: EnemyAI = null
var _takedown_victim: EnemyAI = null
var _takedown_weapon_slot: int = 1
var _takedown_timer: float = 0.0
var _takedown_duration: float = 1.45
var _takedown_beat_flags: Array[bool] = [false, false, false, false]
var _takedown_start_pos: Vector3 = Vector3.ZERO
var _takedown_victim_pos: Vector3 = Vector3.ZERO
var _takedown_face_dir: Vector3 = Vector3.FORWARD
var _cinematic_exit_blend: float = 0.0
var _cinematic_cam_xform: Transform3D = Transform3D.IDENTITY
var _cinematic_cam_fov: float = 65.0
var medkit_count: int = 3
var armor_plate_count: int = 1
var weapon_wheel_open: bool = false
var _neck_snap_timer: float = 0.0
var _neck_snap_cracked: bool = false
var held_throwable: RigidBody3D = null
var held_throw_kind: int = ThrowableProp.Kind.PROP
var held_throw_label: String = ""
var _nearby_throwable: RigidBody3D = null
var _empty_mag_throw_cd: float = 0.0
var _bloody_footsteps_left: int = 0
var _footstep_left_toggle: bool = false
var seated_furniture: Node3D = null
var _seat_anchor_pos: Vector3 = Vector3.ZERO
var _seat_anchor_yaw: float = 0.0
var _desperation_banner_timer: float = 0.0
var _throw_lock_target: EnemyAI = null
var _hitstop_timer: float = 0.0
var combat_locked_pre_alarm: bool = false
var throw_speed_multiplier: float = 1.0
var takedown_bonus_hp: float = 0.0


func _ready() -> void:
	add_to_group("player")
	floor_max_angle = deg_to_rad(56.0)
	floor_snap_length = 0.35
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_mouse_captured = true
	health = max_health
	bullet_time_energy = bullet_time_max
	_spawn_transform = global_transform

	_skeleton = DevMaterials.find_skeleton(character_model)
	_anim_player = DevMaterials.find_animation_player(character_model)
	DevMaterials.prepare_and_audit_animations(_anim_player, _skeleton, String(name))

	_build_animation_tree()
	_setup_pose_modifier()
	parkour.setup(self, visual_root)
	cover.setup(self, visual_root)
	ragdoll.setup(_skeleton, self, visual_root, anim_tree)
	_dismember.setup(_skeleton, ragdoll, Color(0.95, 0.82, 0.25))
	weapon.setup(_skeleton, camera, self)

	ragdoll.downed_shooting_started.connect(_on_downed_shooting_started)
	ragdoll.ragdoll_recovery_started.connect(_on_ragdoll_recovery_started)
	ragdoll.ragdoll_recovery_finished.connect(_on_ragdoll_recovery_finished)
	ragdoll.standing_recovery_finished.connect(_on_ragdoll_recovery_finished)
	weapon.fired.connect(_on_weapon_fired)

	camera_pivot.global_position = global_position + Vector3(0.0, 1.55, 0.0)
	if spring_arm != null:
		var arm_sphere := SphereShape3D.new()
		arm_sphere.radius = 0.24
		spring_arm.shape = arm_sphere
		spring_arm.margin = 0.14
		spring_arm.collision_mask = 1
	if camera != null:
		camera.near = 0.08
	_setup_grenade_arc_mesh()
	call_deferred("_verify_animation_live")


func _setup_grenade_arc_mesh() -> void:
	_grenade_arc_mesh = MeshInstance3D.new()
	_grenade_arc_mesh.name = "GrenadeArcPreview"
	_grenade_arc_mesh.top_level = true
	_grenade_arc_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var im := ImmediateMesh.new()
	_grenade_arc_mesh.mesh = im
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.72, 0.22, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grenade_arc_mesh.material_override = mat
	_grenade_arc_mesh.visible = false
	add_child(_grenade_arc_mesh)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _setup_pose_modifier() -> void:
	if _skeleton == null:
		return
	_pose_modifier = ProceduralPoseModifier.new()
	_pose_modifier.name = "ProceduralPoseModifier"
	_pose_modifier.callback = Callable(self, "_on_skeleton_modify")
	_pose_modifier.active = false
	_pose_modifier.influence = 1.0
	_skeleton.add_child(_pose_modifier)


func _build_animation_tree() -> void:
	if _anim_player == null:
		push_warning("PlayerController: AnimationPlayer not found in CharacterModel.")
		return

	var sm := AnimationNodeStateMachine.new()

	# Separate Idle from Move BlendSpace2D so Idle never blends out-of-phase with Walk.
	_add_anim_node(sm, "Idle", ["Idle", "Idle_Loop"], Vector2(120, 120))

	var move_bt := AnimationNodeBlendTree.new()
	var move_bs := AnimationNodeBlendSpace2D.new()
	move_bs.min_space = Vector2(-1.0, -1.0)
	move_bs.max_space = Vector2(1.0, 1.0)
	move_bs.sync = true
	move_bs.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	_add_bs2d_point(move_bs, ["Walk", "Walk_Loop"], Vector2(0.0, 0.37))
	_add_bs2d_point(move_bs, ["Jog_Fwd", "Jog_Fwd_Loop"], Vector2(0.0, 0.70))
	_add_bs2d_point(move_bs, ["Sprint", "Sprint_Loop"], Vector2(0.0, 1.0))
	_add_bs2d_point(move_bs, ["Walk", "Walk_Loop"], Vector2(0.0, -0.37))
	_add_bs2d_point(move_bs, ["Walk", "Walk_Loop"], Vector2(-0.37, 0.0))
	_add_bs2d_point(move_bs, ["Walk", "Walk_Loop"], Vector2(0.37, 0.0))
	_add_bs2d_point(move_bs, ["Jog_Fwd", "Jog_Fwd_Loop"], Vector2(-0.68, 0.68))
	_add_bs2d_point(move_bs, ["Jog_Fwd", "Jog_Fwd_Loop"], Vector2(0.68, 0.68))
	var move_ts := AnimationNodeTimeScale.new()
	move_bt.add_node("MoveBS", move_bs, Vector2(0, 0))
	move_bt.add_node("TimeScale", move_ts, Vector2(180, 0))
	move_bt.connect_node("TimeScale", 0, "MoveBS")
	move_bt.connect_node("output", 0, "TimeScale")
	sm.add_node("Move", move_bt, Vector2(280, 120))

	_add_anim_node(sm, "CrouchIdle", ["Crouch_Idle", "Crouch_Idle_Loop"], Vector2(120, 260))
	_add_anim_node(sm, "CrouchMove", ["Crouch_Fwd", "Crouch_Fwd_Loop"], Vector2(280, 260))
	_add_anim_node(sm, "JumpStart", ["Jump_Start"], Vector2(460, 20))
	_add_anim_node(sm, "JumpAir", ["Jump", "Jump_Loop"], Vector2(640, 20))
	_add_anim_node(sm, "JumpLand", ["Jump_Land"], Vector2(460, 120))
	_add_anim_node(sm, "WallPress", ["Idle", "Idle_Loop"], Vector2(460, 260))
	_add_anim_node(sm, "LedgeHang", ["Jump", "Jump_Loop"], Vector2(640, 140))
	_add_anim_node(sm, "Vault", ["Jump", "Jump_Loop"], Vector2(640, 260))
	var roll_bt := AnimationNodeBlendTree.new()
	var roll_anim := DevMaterials.make_anim_node(_anim_player, DevMaterials.resolve_anim_name(_anim_player, ["Roll", "Roll_RM", "Crouch_Fwd", "Crouch_Fwd_Loop"]), true)
	var roll_ts := AnimationNodeTimeScale.new()
	roll_bt.add_node("RollAnim", roll_anim, Vector2(0, 0))
	roll_bt.add_node("TimeScale", roll_ts, Vector2(180, 0))
	roll_bt.connect_node("TimeScale", 0, "RollAnim")
	roll_bt.connect_node("output", 0, "TimeScale")
	sm.add_node("Roll", roll_bt, Vector2(280, 360))
	_add_anim_node(sm, "GetUpFront", ["GetUp_Front", "Idle", "Idle_Loop"], Vector2(640, 360))
	var gb_bt := AnimationNodeBlendTree.new()
	var gb_anim := DevMaterials.make_anim_node(_anim_player, DevMaterials.resolve_anim_name(_anim_player, ["GetUp_Back", "Idle", "Idle_Loop"]), false)
	var gb_ts := AnimationNodeTimeScale.new()
	gb_bt.add_node("Clip", gb_anim, Vector2(0, 0))
	gb_bt.add_node("TimeScale", gb_ts, Vector2(180, 0))
	gb_bt.connect_node("TimeScale", 0, "Clip")
	gb_bt.connect_node("output", 0, "TimeScale")
	sm.add_node("GetUpBack", gb_bt, Vector2(780, 360))
	var aim_bs := AnimationNodeBlendSpace1D.new()
	aim_bs.min_space = -1.0
	aim_bs.max_space = 1.0
	_add_bs1d_point(aim_bs, ["Pistol_Aim_Down", "Pistol_Idle", "Pistol_Idle_Loop"], -1.0)
	_add_bs1d_point(aim_bs, ["Pistol_Aim_Neutral", "Pistol_Idle", "Pistol_Idle_Loop"], 0.0)
	_add_bs1d_point(aim_bs, ["Pistol_Aim_Up", "Pistol_Idle", "Pistol_Idle_Loop"], 1.0)
	sm.add_node("AimIdle", aim_bs, Vector2(200, -20))
	_add_anim_node(sm, "Shoot", ["Pistol_Shoot"], Vector2(460, -90))

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "Idle", start_tr)

	var air_tr := AnimationNodeStateMachineTransition.new()
	air_tr.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
	air_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	air_tr.xfade_time = 0.14
	sm.add_transition("JumpStart", "JumpAir", air_tr)

	var land_tr := AnimationNodeStateMachineTransition.new()
	land_tr.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
	land_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	land_tr.xfade_time = 0.16
	sm.add_transition("JumpLand", "Idle", land_tr)

	var shoot_tr := AnimationNodeStateMachineTransition.new()
	shoot_tr.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
	shoot_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	shoot_tr.xfade_time = 0.14
	sm.add_transition("Shoot", "AimIdle", shoot_tr)

	var all_states: Array[String] = [
		"Idle", "Move", "CrouchIdle", "CrouchMove",
		"JumpStart", "JumpAir", "JumpLand",
		"WallPress", "LedgeHang", "Vault", "Roll",
		"GetUpFront", "GetUpBack", "AimIdle", "Shoot",
	]
	for fast_st in ["JumpStart", "Roll"]:
		for from_st in ["Idle", "Move", "CrouchIdle", "CrouchMove", "AimIdle"]:
			if not sm.has_transition(from_st, fast_st):
				var ftr := AnimationNodeStateMachineTransition.new()
				ftr.xfade_time = 0.12
				sm.add_transition(from_st, fast_st, ftr)
	_connect_all_states(sm, all_states, 0.16)

	if anim_tree.get_parent() != character_model:
		anim_tree.reparent(character_model, false)

	anim_tree.tree_root = sm
	anim_tree.root_motion_track = NodePath("")
	anim_tree.root_node = NodePath("..")
	anim_tree.anim_player = NodePath("../" + String(_anim_player.name))
	anim_tree.callback_mode_process = AnimationTree.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	anim_tree.deterministic = true
	anim_tree.active = true
	anim_tree.set("parameters/Move/TimeScale/scale", 1.0)
	anim_tree.set("parameters/Roll/TimeScale/scale", 1.45)
	anim_tree.set("parameters/GetUpBack/TimeScale/scale", 1.75)
	_playback = anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if _playback != null:
		_playback.start("Idle")
		_requested_anim_state = "Idle"
	print("[AnimTreeAudit:%s] active=%s parent='%s' anim_player='%s' root_node='%s' state=%s" % [
		String(name),
		anim_tree.active,
		String(anim_tree.get_parent().name),
		str(anim_tree.anim_player),
		str(anim_tree.root_node),
		String(_playback.get_current_node()) if _playback != null else "none",
	])


func _verify_animation_live() -> void:
	if _skeleton == null:
		return
	var arm_idx := _skeleton.find_bone("DEF-upper_arm.L")
	var pose_diff := 0.0
	if arm_idx != -1:
		var pose_q := _skeleton.get_bone_pose_rotation(arm_idx)
		var rest_q := _skeleton.get_bone_rest(arm_idx).basis.orthonormalized().get_rotation_quaternion()
		pose_diff = pose_q.angle_to(rest_q)
	print("[AnimLiveCheck:%s] skel_global_scale=%s arm_pose_delta_rad=%.3f" % [
		String(name),
		str(_skeleton.global_basis.get_scale()),
		pose_diff,
	])


func _connect_all_states(sm: AnimationNodeStateMachine, states: Array[String], xfade: float) -> void:
	var ease_curve := Curve.new()
	ease_curve.add_point(Vector2(0.0, 0.0))
	ease_curve.add_point(Vector2(0.5, 0.5))
	ease_curve.add_point(Vector2(1.0, 1.0))
	ease_curve.set_point_right_mode(0, Curve.TANGENT_FREE)
	ease_curve.set_point_left_mode(2, Curve.TANGENT_FREE)
	ease_curve.set_point_right_tangent(0, 0.0)
	ease_curve.set_point_left_tangent(2, 0.0)
	for from_st in states:
		for to_st in states:
			if from_st == to_st:
				continue
			if not sm.has_transition(from_st, to_st):
				var tr := AnimationNodeStateMachineTransition.new()
				tr.xfade_time = 0.22 if (from_st in ["CrouchIdle", "CrouchMove"] or to_st in ["CrouchIdle", "CrouchMove"]) else xfade
				tr.xfade_curve = ease_curve
				sm.add_transition(from_st, to_st, tr)


func _add_bs2d_point(bs: AnimationNodeBlendSpace2D, candidates: Array[String], pos: Vector2) -> void:
	var resolved := DevMaterials.resolve_anim_name(_anim_player, candidates)
	var node := DevMaterials.make_anim_node(_anim_player, resolved, true)
	bs.add_blend_point(node, pos)


func _add_anim_node(sm: AnimationNodeStateMachine, state_name: String, candidates: Array[String], pos: Vector2) -> void:
	var resolved := DevMaterials.resolve_anim_name(_anim_player, candidates)
	var node := DevMaterials.make_anim_node(_anim_player, resolved, true)
	sm.add_node(state_name, node, pos)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _mouse_captured and not weapon_wheel_open:
		var sens: float = mouse_sensitivity * (0.38 if (is_aiming and weapon.is_sniper_selected()) else 1.0)
		_cam_yaw -= event.relative.x * sens
		_cam_pitch = clampf(
			_cam_pitch - event.relative.y * sens,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)

	if event.is_action_released("aim"):
		_rmb_release_time = float(Time.get_ticks_msec()) * 0.001
	elif event.is_action_pressed("aim"):
		var now_sec: float = float(Time.get_ticks_msec()) * 0.001
		if now_sec - _rmb_release_time <= 0.28:
			toggle_shoulder_side()
			_rmb_release_time = -99.0

	if event.is_action_pressed("ragdoll_toggle"):
		if state == State.DEAD:
			if _death_elapsed >= 0.45:
				respawn_player()
			return
		_handle_ragdoll_toggle()

	if event.is_action_pressed("jump") and state == State.DEAD:
		if _death_elapsed >= 0.45:
			respawn_player()
		return

	if event.is_action_pressed("bullet_time"):
		toggle_bullet_time()

	if event.is_action_pressed("combat_roll"):
		_try_trigger_combat_roll()

	if event.is_action_pressed("meatshield_grab") and not combat_locked_pre_alarm:
		if state != State.MEATSHIELD:
			_try_grab_meatshield()

	if event.is_action_pressed("takedown") and not combat_locked_pre_alarm:
		if state in [State.LOCOMOTION, State.CROUCH, State.COVER]:
			try_start_takedown()

	if event.is_action_pressed("interact_throw") and not combat_locked_pre_alarm:
		if state not in [State.DEAD, State.RAGDOLL, State.RAG2N_RECOVERY, State.TAKEDOWN, State.MEATSHIELD]:
			if held_throwable != null and is_instance_valid(held_throwable):
				throw_held_object()
			else:
				grab_throwable()

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if is_aiming:
				_aim_zoom_level = clampf(_aim_zoom_level + 0.15, 0.0, 1.0)
			else:
				_hip_cam_distance = clampf(_hip_cam_distance - 0.35, 1.8, 4.8)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if is_aiming:
				_aim_zoom_level = clampf(_aim_zoom_level - 0.15, 0.0, 1.0)
			else:
				_hip_cam_distance = clampf(_hip_cam_distance + 0.35, 1.8, 4.8)

	if event.is_action_pressed("reload"):
		if state == State.DEAD:
			if _death_elapsed >= 0.45:
				respawn_player()
			return
		weapon.start_reload()

	if event.is_action_pressed("quick_grenade") and not combat_locked_pre_alarm:
		_quick_grenade_aiming = true
	elif event.is_action_released("quick_grenade"):
		if _quick_grenade_aiming:
			_quick_grenade_aiming = false
			throw_grenade_at_aim()

	if event.is_action_pressed("weapon_tier_1"):
		weapon.set_tier(WeaponComponent.WeaponSlot.PISTOL)
	elif event.is_action_pressed("weapon_tier_2"):
		weapon.set_tier(WeaponComponent.WeaponSlot.SMG)
	elif event.is_action_pressed("weapon_tier_3"):
		weapon.set_tier(WeaponComponent.WeaponSlot.SHOTGUN)
	elif event.is_action_pressed("weapon_tier_4"):
		weapon.set_tier(WeaponComponent.WeaponSlot.SNIPER)
	elif event.is_action_pressed("weapon_tier_5"):
		weapon.set_tier(WeaponComponent.WeaponSlot.GRENADE)

	if event.is_action_pressed("test_player_hit"):
		var cam_fwd: Vector3 = -Basis(Vector3.UP, _cam_yaw).z
		var hit_dir: Vector3 = -cam_fwd
		var info: Dictionary = weapon.get_tier_info()
		take_hit(
			float(info["damage"]) * 0.25,
			global_position + Vector3(0.0, 1.25, 0.0),
			hit_dir,
			"DEF-spine.003",
			float(info["impulse"]),
			Vector3.ZERO,
			int(info["tier"])
		)


func toggle_shoulder_side() -> void:
	shoulder_side = -1.0 if shoulder_side > 0.0 else 1.0


func toggle_bullet_time() -> void:
	if state == State.DEAD:
		bullet_time_active = false
		return
	if bullet_time_active:
		bullet_time_active = false
		SFXManager.play_2d(get_tree(), "slowmo_out", -4.0, 0.02)
	elif bullet_time_energy > 0.35:
		bullet_time_active = true
		SFXManager.play_2d(get_tree(), "slowmo_in", -4.0, 0.02)


func add_medkit(amount: int = 1) -> void:
	medkit_count = maxi(0, medkit_count + amount)


func add_armor_plate(amount: int = 1) -> void:
	armor_plate_count = maxi(0, armor_plate_count + amount)


func trigger_heal_item() -> bool:
	if state == State.DEAD or health >= max_health or medkit_count <= 0:
		return false
	medkit_count -= 1
	health = minf(max_health, health + heal_item_amount)
	_heal_anim_timer = 0.75
	SFXManager.play_2d(get_tree(), "heal", -3.0, 0.03)
	return true


func trigger_armor_plate() -> bool:
	if state == State.DEAD or armor >= max_armor or armor_plate_count <= 0:
		return false
	armor_plate_count -= 1
	armor = minf(max_armor, armor + armor_plate_amount)
	_heal_anim_timer = 0.75
	SFXManager.play_2d(get_tree(), "pickup_weapon", -2.5, 0.04)
	return true


func trigger_smart_consumable() -> String:
	if state == State.DEAD:
		return ""
	var can_heal: bool = (medkit_count > 0 and health < max_health)
	var can_armor: bool = (armor_plate_count > 0 and armor < max_armor)
	if health < 80.0:
		if can_heal and trigger_heal_item():
			return "HEAL"
		if can_armor and trigger_armor_plate():
			return "ARMOR"
	else:
		if can_armor and trigger_armor_plate():
			return "ARMOR"
		if can_heal and trigger_heal_item():
			return "HEAL"
	return ""


func throw_grenade_at_aim() -> FragGrenade:
	if state in [State.RAGDOLL, State.RAG2N_RECOVERY, State.DEAD]:
		return null
	var from_pos: Vector3 = global_position + Vector3(0.0, 1.45, 0.0) + visual_root.global_transform.basis.z * 0.45
	var target_pt: Vector3 = _aim_target_point if _aim_target_point.length_squared() > 0.01 else weapon.get_aim_target_point()
	var throw_vel: Vector3 = weapon.compute_grenade_throw_velocity(target_pt, from_pos)
	_aim_hold_timer = 0.50
	return weapon.throw_grenade(from_pos, throw_vel)


func _try_trigger_combat_roll() -> void:
	if state in [State.ROLL, State.DIVE, State.DIVE_GROUNDED, State.DIVE_GETUP, State.RAGDOLL, State.DOWNED_SHOOT, State.RAG2N_RECOVERY, State.DEAD, State.PARKOUR]:
		return
	if not is_on_floor() and state != State.COVER:
		return
	if state == State.COVER:
		cover.exit_cover()
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var roll_dir: Vector3 = _get_camera_move_dir(input_vec)
	if roll_dir.length_squared() < 0.05:
		roll_dir = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y)).normalized()
	_start_combat_roll(roll_dir)


func _handle_cover_toggle() -> void:
	if state in [State.DIVE, State.ROLL, State.RAGDOLL, State.DOWNED_SHOOT, State.RAG2N_RECOVERY, State.DEAD, State.PARKOUR]:
		return
	if state == State.COVER:
		cover.exit_cover()
		state = State.LOCOMOTION
		return
	var cam_fwd: Vector3 = -Basis(Vector3.UP, _cam_yaw).z
	if cover.try_enter_cover(cam_fwd):
		is_crouching = false
		state = State.COVER


func _get_camera_move_dir(input_vec: Vector2) -> Vector3:
	var cam_basis: Basis = Basis(Vector3.UP, _cam_yaw)
	var cam_fwd: Vector3 = -cam_basis.z
	var cam_right: Vector3 = cam_basis.x
	var move_dir: Vector3 = (cam_right * input_vec.x - cam_fwd * input_vec.y)
	move_dir.y = 0.0
	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()
	return move_dir


func start_action_dive() -> void:
	if state in [State.DIVE, State.DIVE_GROUNDED, State.DIVE_GETUP, State.RAGDOLL, State.DOWNED_SHOOT, State.RAG2N_RECOVERY, State.DEAD]:
		return
	if state == State.COVER:
		cover.exit_cover()

	if parkour.is_active():
		parkour.parkour_state = ParkourComponent.ParkourState.NONE
		collision_mask = 1

	is_crouching = false
	character_model.rotation = Vector3.ZERO
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var dive_dir: Vector3 = _get_camera_move_dir(input_vec)
	if dive_dir.length_squared() < 0.05:
		dive_dir = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y))
	if dive_dir.length_squared() < 0.01 and camera != null:
		dive_dir = -camera.global_transform.basis.z
		dive_dir.y = 0.0
	dive_dir = dive_dir.normalized()

	var cam_fwd: Vector3 = -Basis(Vector3.UP, _cam_yaw).z
	_dive_is_supine = dive_dir.dot(cam_fwd) < 0.25
	_dive_forward = dive_dir
	_dive_elapsed = 0.0
	_dive_ground_elapsed = 0.0
	_dive_getup_elapsed = 0.0
	visual_root.rotation.y = atan2(_dive_forward.x, _dive_forward.z)
	visual_root.rotation.z = 0.0
	velocity = _dive_forward * dive_horiz_speed + Vector3(0.0, dive_vert_launch, 0.0)
	if is_aiming or Input.is_action_pressed("aim") or Input.is_action_pressed("fire"):
		_dive_slowmo_timer = 0.70
	state = State.DIVE
	_travel_anim("JumpAir")


func _start_combat_roll(roll_dir: Vector3) -> void:
	is_crouching = false
	_roll_dir = roll_dir.normalized()
	_roll_timer = 0.0
	visual_root.rotation.y = atan2(_roll_dir.x, _roll_dir.z)
	visual_root.rotation.z = 0.0
	state = State.ROLL
	_travel_anim("CrouchMove")


func _start_slide(slide_dir: Vector3) -> void:
	is_crouching = false
	_slide_dir = slide_dir.normalized()
	_slide_timer = 0.0
	_slide_speed = 10.5
	visual_root.rotation.y = atan2(_slide_dir.x, _slide_dir.z)
	visual_root.rotation.z = 0.0
	state = State.SLIDE
	_travel_anim("CrouchMove")


func _handle_ragdoll_toggle() -> void:
	if state == State.DEAD:
		return
	if state == State.RAGDOLL or state == State.DOWNED_SHOOT:
		state = State.RAG2N_RECOVERY
		ragdoll.start_rag2n_recovery()
	elif state != State.RAG2N_RECOVERY:
		if state == State.COVER:
			cover.exit_cover()
		if state == State.SEATED:
			stand_up_from_seat()
		if parkour.is_active():
			parkour.parkour_state = ParkourComponent.ParkourState.NONE
			collision_mask = 1
		state = State.RAGDOLL
		ragdoll.activate_downed_ragdoll(velocity, 0.0)


func _on_downed_shooting_started() -> void:
	state = State.DOWNED_SHOOT
	character_model.position.y = -0.76
	if _pose_modifier != null:
		_pose_modifier.active = true


func _on_ragdoll_recovery_started() -> void:
	state = State.RAG2N_RECOVERY
	if _playback != null:
		_travel_anim("GetUpBack" if ragdoll.is_supine() else "GetUpFront")


func _on_ragdoll_recovery_finished() -> void:
	if state == State.RAG2N_RECOVERY:
		_knockdown_cooldown = maxf(_knockdown_cooldown, 3.5)
		state = State.LOCOMOTION
		_requested_anim_state = ""


func _on_weapon_fired(kick: float) -> void:
	_recoil_pitch = minf(_recoil_pitch + kick, 0.14)
	_recoil_yaw = clampf(_recoil_yaw + randf_range(-kick * 0.35, kick * 0.35), -0.05, 0.05)
	_recoil_kick = minf(_recoil_kick + kick * 14.0, 1.0)
	_shoot_timer = 0.20
	_aim_hold_timer = 0.55
	match weapon.current_slot:
		WeaponComponent.WeaponSlot.PISTOL:
			add_camera_shake(0.14)
			_gun_fov_kick = minf(_gun_fov_kick + 0.8, 1.6)
			_gun_juice_intensity = minf(_gun_juice_intensity + 0.14, 0.30)
			_cam_pitch = clampf(_cam_pitch + 0.010, deg_to_rad(-65.0), deg_to_rad(65.0))
		WeaponComponent.WeaponSlot.SMG:
			add_camera_shake(0.09)
			_gun_fov_kick = minf(_gun_fov_kick + 0.55, 1.4)
			_gun_juice_intensity = minf(_gun_juice_intensity + 0.10, 0.28)
			_cam_pitch = clampf(_cam_pitch + 0.007, deg_to_rad(-65.0), deg_to_rad(65.0))
		WeaponComponent.WeaponSlot.SHOTGUN:
			add_camera_shake(0.42)
			_gun_fov_kick = minf(_gun_fov_kick + 2.2, 3.2)
			_gun_juice_intensity = minf(_gun_juice_intensity + 0.34, 0.50)
			_cam_pitch = clampf(_cam_pitch + 0.028, deg_to_rad(-65.0), deg_to_rad(65.0))
		WeaponComponent.WeaponSlot.SNIPER:
			add_camera_shake(0.48)
			_gun_fov_kick = minf(_gun_fov_kick + 2.6, 3.6)
			_gun_juice_intensity = minf(_gun_juice_intensity + 0.38, 0.55)
			_cam_pitch = clampf(_cam_pitch + 0.032, deg_to_rad(-65.0), deg_to_rad(65.0))
	var squad := get_tree().get_first_node_in_group("squad_coordinator") as SquadCoordinator
	if squad != null:
		squad.broadcast_noise(global_position, weapon.get_noise_radius())


func _release_meatshield_if_held() -> void:
	if meatshield_enemy != null and is_instance_valid(meatshield_enemy):
		meatshield_enemy.release_meatshield_interrupted()
	meatshield_enemy = null
	_neck_snap_timer = 0.0
	_neck_snap_cracked = false


func take_hit(damage: float, hit_point: Vector3, shot_dir: Vector3, struck_bone: String, impulse: float, rot_torque: Vector3, hit_tier: int = 2, can_dismember: bool = false) -> void:
	if state == State.SEATED:
		stand_up_from_seat()
	ragdoll.record_bone_damage(struck_bone, damage)
	if state == State.DEAD:
		if can_dismember:
			_dismember.try_dismember(struck_bone, hit_point, shot_dir, impulse * 0.65, get_tree())
		ragdoll.apply_localized_impulse(hit_point, shot_dir * impulse, struck_bone, rot_torque)
		return

	var had_armor: bool = (armor > 0.0)
	damage *= (1.0 - clampf(damage_reduction, 0.0, 0.55))
	var absorbed: float = minf(armor, damage)
	armor = maxf(0.0, armor - absorbed)
	var hp_dmg: float = maxf(0.0, damage - absorbed)
	health = maxf(0.0, health - hp_dmg)
	_time_since_damage = 0.0
	player_damaged.emit(hp_dmg, hit_point - shot_dir * 4.0)
	if can_dismember:
		var severed_region: String = _dismember.try_dismember(struck_bone, hit_point, shot_dir, impulse * 0.65, get_tree())
		if severed_region in ["HEAD", "LEG_L", "LEG_R"]:
			health = 0.0
	var flat_dir: Vector3 = Vector3(shot_dir.x, 0.0, shot_dir.z)
	if flat_dir.length_squared() > 0.001:
		flat_dir = flat_dir.normalized()

	if health <= 0.0:
		_release_meatshield_if_held()
		drop_held_throwable()
		bullet_time_active = false
		_dive_slowmo_timer = 0.0
		Engine.time_scale = 1.0
		if state == State.COVER:
			cover.exit_cover()
		if parkour.is_active():
			parkour.parkour_state = ParkourComponent.ParkourState.NONE
			collision_mask = 1
		character_model.rotation = Vector3.ZERO
		state = State.DEAD
		_death_elapsed = 0.0
		if _pose_modifier != null:
			_pose_modifier.active = false
		BloodVFX.spawn_death_blood_pool(get_tree(), global_position + Vector3(0.0, 0.85, 0.0), shot_dir)
		ragdoll.activate_dead_ragdoll(velocity + shot_dir * 3.0)
		ragdoll.apply_localized_impulse(hit_point, shot_dir * impulse, struck_bone, rot_torque)
		weapon.detach_as_physics_prop(velocity * 0.5)
		return

	if hit_tier >= WeaponComponent.HitTier.HEAVY and not had_armor:
		if _knockdown_cooldown <= 0.0:
			_knockdown_cooldown = 4.5
			_release_meatshield_if_held()
			if state == State.COVER:
				cover.exit_cover()
			if parkour.is_active():
				parkour.parkour_state = ParkourComponent.ParkourState.NONE
				collision_mask = 1
			character_model.rotation = Vector3.ZERO
			state = State.RAGDOLL
			if _pose_modifier != null:
				_pose_modifier.active = false
			ragdoll.activate_euphoria_stumble(velocity + shot_dir * 1.2, hit_point, shot_dir, struck_bone, minf(impulse * 0.72, 14.0), false, hit_point - shot_dir * 4.0)
			return
		hit_tier = WeaponComponent.HitTier.MEDIUM

	var local_dir: Vector3 = visual_root.global_transform.basis.inverse() * shot_dir.normalized()
	_wound_helper.record_hit(_skeleton, struck_bone, hit_point, _aim_weight > 0.25)
	if hit_tier == WeaponComponent.HitTier.MEDIUM:
		velocity += flat_dir * 5.2
		_stagger_local_dir = local_dir
		_stagger_duration = 0.55
		_stagger_timer = _stagger_duration
	else:
		velocity += flat_dir * 1.5
		_flinch_bone = struck_bone if not struck_bone.is_empty() else "DEF-spine.003"
		_flinch_local_dir = local_dir
		_flinch_duration = 0.32
		_flinch_timer = _flinch_duration


func respawn_player(skip_level_reset: bool = false) -> void:
	if not skip_level_reset:
		var lvl_mgr: Node = get_tree().get_first_node_in_group("level_manager")
		if lvl_mgr == null:
			lvl_mgr = get_tree().current_scene
		if lvl_mgr != null and lvl_mgr.has_method("on_player_died_in_level") and int(lvl_mgr.get("game_mode")) == 1:
			lvl_mgr.on_player_died_in_level()
			return
	_release_meatshield_if_held()
	ragdoll.force_reset_from_ragdoll()
	_dismember.reset()
	if _skeleton != null:
		for i in range(_skeleton.get_bone_count()):
			_skeleton.set_bone_pose_scale(i, Vector3.ONE)
		_skeleton.force_update_all_bone_transforms()
	if not skip_level_reset:
		weapon.reattach_weapon()
	else:
		var saved_slot: int = weapon.current_slot
		var saved_mag: Dictionary = weapon._mag_ammo.duplicate()
		var saved_res: Dictionary = weapon._reserve_ammo.duplicate()
		var saved_unl: Dictionary = weapon._unlocked_weapons.duplicate()
		weapon.reattach_weapon()
		weapon._mag_ammo = saved_mag
		weapon._reserve_ammo = saved_res
		weapon._unlocked_weapons = saved_unl
		weapon.set_tier(saved_slot)
	cover.exit_cover()
	parkour.parkour_state = ParkourComponent.ParkourState.NONE
	collision_mask = 1
	_takedown_victim = null
	_nearby_takedown_target = null
	_cinematic_exit_blend = 0.0
	if camera != null:
		camera.top_level = false
		camera.transform = Transform3D.IDENTITY
	health = max_health
	bullet_time_active = false
	bullet_time_energy = bullet_time_max
	_dive_slowmo_timer = 0.0
	Engine.time_scale = 1.0
	is_crouching = false
	is_aiming = false
	_aim_weight = 0.0
	_aim_hold_timer = 0.0
	_flinch_timer = 0.0
	_stagger_timer = 0.0
	_death_elapsed = 0.0
	_heal_anim_timer = 0.0
	_time_since_damage = 99.0
	_wound_helper.clear()
	character_model.rotation = Vector3.ZERO
	character_model.position.y = 0.0
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	state = State.LOCOMOTION
	_requested_anim_state = ""


func _update_bullet_time(unscaled_delta: float) -> void:
	if state == State.DEAD:
		_hitstop_timer = 0.0
		bullet_time_active = false
		_dive_slowmo_timer = 0.0
		var death_scale: float = 0.38 if _death_elapsed < 1.0 else 0.62
		Engine.time_scale = lerpf(Engine.time_scale, death_scale, 1.0 - exp(-8.0 * unscaled_delta))
		return

	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - unscaled_delta)
		Engine.time_scale = 0.08
		return

	if bullet_time_active:
		bullet_time_energy = maxf(0.0, bullet_time_energy - bullet_time_drain * unscaled_delta)
		if bullet_time_energy <= 0.0:
			bullet_time_active = false
	else:
		bullet_time_energy = minf(bullet_time_max, bullet_time_energy + bullet_time_recharge * unscaled_delta)

	if _dive_slowmo_timer > 0.0:
		_dive_slowmo_timer = maxf(0.0, _dive_slowmo_timer - unscaled_delta)

	var target_scale: float = 1.0
	if bullet_time_active:
		target_scale = bullet_time_scale
	elif _dive_slowmo_timer > 0.0:
		target_scale = dive_slowmo_scale
	if weapon_wheel_open:
		target_scale = minf(target_scale, 0.24)
	Engine.time_scale = lerpf(Engine.time_scale, target_scale, 1.0 - exp(-10.0 * unscaled_delta))


func _physics_process(delta: float) -> void:
	var unscaled_delta: float = delta / maxf(Engine.time_scale, 0.05)
	_update_bullet_time(unscaled_delta)
	parkour.tick_cooldown(delta)
	if _knockdown_cooldown > 0.0:
		_knockdown_cooldown = maxf(0.0, _knockdown_cooldown - delta)
	if _cover_reenter_cooldown > 0.0:
		_cover_reenter_cooldown = maxf(0.0, _cover_reenter_cooldown - delta)

	if state == State.DEAD:
		_death_elapsed += unscaled_delta
		return

	if _empty_mag_throw_cd > 0.0:
		_empty_mag_throw_cd = maxf(0.0, _empty_mag_throw_cd - delta)
	if _desperation_banner_timer > 0.0:
		_desperation_banner_timer = maxf(0.0, _desperation_banner_timer - delta)
	var can_shoot: bool = (not combat_locked_pre_alarm) and state not in [State.RAGDOLL, State.RAG2N_RECOVERY, State.DEAD, State.TAKEDOWN]
	is_aiming = Input.is_action_pressed("aim") and can_shoot

	_time_since_damage += delta
	if _time_since_damage >= passive_regen_delay and health < passive_regen_cap:
		health = minf(passive_regen_cap, health + passive_regen_rate * delta)

	if _heal_anim_timer > 0.0:
		_heal_anim_timer = maxf(0.0, _heal_anim_timer - delta)
	_wound_helper.tick(delta, state in [State.RAGDOLL, State.DEAD])

	if _mouse_captured and can_shoot and not weapon_wheel_open:
		if held_throwable != null and is_instance_valid(held_throwable):
			if Input.is_action_just_pressed("fire"):
				throw_held_object()
		elif weapon.is_grenade_selected():
			if Input.is_action_just_pressed("fire"):
				throw_grenade_at_aim()
		elif weapon.is_current_gun_completely_dry():
			if Input.is_action_just_pressed("fire"):
				try_throw_empty_mag()
		elif weapon.is_automatic():
			if Input.is_action_pressed("fire"):
				if weapon.fire(is_aiming):
					_aim_hold_timer = 0.55
		else:
			if Input.is_action_just_pressed("fire"):
				if weapon.fire(is_aiming):
					_aim_hold_timer = 0.55

	_update_held_throwable_transform(delta)
	_nearby_throwable = _find_nearest_throwable(2.8) if (held_throwable == null and state in [State.LOCOMOTION, State.CROUCH, State.COVER]) else null
	_update_grenade_arc_preview(can_shoot)
	_update_footsteps(delta)

	if _aim_hold_timer > 0.0:
		_aim_hold_timer = maxf(0.0, _aim_hold_timer - delta)
	if _throw_anim_timer > 0.0:
		_throw_anim_timer = maxf(0.0, _throw_anim_timer - delta)
	_nearby_grabbable = _find_nearest_meatshield_target() if state in [State.LOCOMOTION, State.CROUCH] else null
	_nearby_takedown_target = _find_nearest_takedown_target() if state in [State.LOCOMOTION, State.CROUCH, State.COVER] else null

	var sprint_override: bool = Input.is_action_pressed("sprint") and not is_aiming and not Input.is_action_pressed("fire") and not is_crouching
	if sprint_override and _aim_hold_timer > 0.0:
		_aim_hold_timer = 0.0
	var wants_aim: bool = can_shoot and (is_aiming or _aim_hold_timer > 0.0)
	if state == State.ROLL and _roll_timer >= 0.04 and _roll_timer <= 0.30:
		wants_aim = false
	if wants_aim:
		_aim_weight = move_toward(_aim_weight, 1.0, delta / 0.12)
	else:
		var drop_dur: float = 0.10 if sprint_override else 0.28
		_aim_weight = move_toward(_aim_weight, 0.0, delta / drop_dur)
	_aim_target_point = weapon.get_aim_target_point()
	if can_shoot and not weapon.is_grenade_selected() and (is_aiming or _aim_hold_timer > 0.0):
		var obs: Dictionary = weapon.check_muzzle_obstruction(_aim_target_point)
		_muzzle_obstructed = bool(obs["obstructed"])
		_obstruction_point = obs["point"] as Vector3
	else:
		_muzzle_obstructed = false
	_update_capsule_height(delta)

	if state == State.SEATED:
		if seated_furniture == null or not is_instance_valid(seated_furniture):
			stand_up_from_seat()
		else:
			var s_in: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
			if s_in.length() > 0.25 or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("crouch") or is_aiming or Input.is_action_pressed("fire"):
				stand_up_from_seat()
			else:
				velocity = Vector3.ZERO
				global_position = _seat_anchor_pos
				visual_root.rotation.y = lerp_angle(visual_root.rotation.y, _seat_anchor_yaw, 1.0 - exp(-12.0 * delta))
				character_model.position.y = lerpf(character_model.position.y, -0.36, 1.0 - exp(-14.0 * delta))
				_update_animations(delta)
				return

	if state == State.DOWNED_SHOOT:
		var wake_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
		if wake_vec.length() > 0.25 or Input.is_action_just_pressed("jump"):
			ragdoll.start_rag2n_recovery()
		return

	if state == State.RAGDOLL or state == State.RAG2N_RECOVERY:
		return

	if state == State.DIVE:
		_update_action_dive(delta)
		return

	if state == State.DIVE_GROUNDED:
		_update_dive_grounded(delta)
		return

	if state == State.DIVE_GETUP:
		_update_dive_getup(delta)
		return

	if state == State.PRONE_CRAWL:
		_update_prone_crawl(delta)
		return

	if state == State.SLIDE:
		_update_slide(delta)
		return

	if state == State.ROLL:
		_update_roll(delta)
		return

	if state == State.MEATSHIELD:
		_update_meatshield(delta)
		return

	if state == State.TAKEDOWN:
		_update_takedown(delta)
		return

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var cam_basis := Basis(Vector3.UP, _cam_yaw)
	var cam_fwd := -cam_basis.z
	var move_dir := _get_camera_move_dir(input_vec)

	if state == State.COVER:
		if Input.is_action_just_pressed("crouch"):
			cover.exit_cover()
			_cover_reenter_cooldown = 0.45
			is_crouching = false
			state = State.LOCOMOTION
			return
		if Input.is_action_just_pressed("jump"):
			cover.exit_cover()
			_cover_reenter_cooldown = 0.45
			if parkour.try_vault(-cover.cover_normal):
				state = State.PARKOUR
				return
			state = State.LOCOMOTION
			return
		if not cover.update_cover(delta, input_vec, is_aiming or _aim_hold_timer > 0.0, cam_fwd, move_dir, shoulder_side):
			_cover_reenter_cooldown = 0.45
			is_crouching = false
			state = State.LOCOMOTION
		return

	if parkour.is_active():
		state = State.PARKOUR
		parkour.update_parkour(delta, input_vec)
		if not parkour.is_active():
			state = State.LOCOMOTION if is_on_floor() else State.AIRBORNE
		return

	# Auto-enter Cover when crouching and moving within 0.85m of a valid cover wall
	if state == State.CROUCH and is_on_floor() and move_dir.length_squared() > 0.05 and _cover_reenter_cooldown <= 0.0:
		if cover.try_auto_enter_cover(move_dir, shoulder_side):
			is_crouching = false
			state = State.COVER
			return

	# Refined C Input:
	# 1) In Air -> Shootdodge Dive
	# 2) Holding Shift -> Tap C (<0.18s) = Fast Combat Roll | Hold C (>=0.18s) = Generous Slide -> Crawl
	# 3) Standing/Walking -> Toggle Crouch
	if Input.is_action_just_pressed("crouch"):
		if not is_on_floor():
			_c_hold_active = false
			start_action_dive()
			return
		if Input.is_action_pressed("sprint"):
			_c_hold_active = true
			_c_hold_time = 0.0
		else:
			is_crouching = not is_crouching

	if _c_hold_active:
		_c_hold_time += delta
		var dir_choice: Vector3 = move_dir if move_dir.length_squared() > 0.05 else Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y)).normalized()
		if not Input.is_action_pressed("crouch"):
			_c_hold_active = false
			_start_combat_roll(dir_choice)
			return
		elif _c_hold_time >= 0.18:
			_c_hold_active = false
			_start_slide(dir_choice)
			return

	if Input.is_action_just_pressed("jump"):
		if is_on_floor() and parkour.try_vault(move_dir):
			state = State.PARKOUR
			return
		if is_on_floor():
			is_crouching = false
			velocity.y = jump_velocity
			_jump_start_timer = 0.20
			_jump_land_timer = 0.0

	if not is_on_floor() and parkour.try_ledge_grab():
		state = State.PARKOUR
		is_crouching = false
		return

	if not is_on_floor():
		var g: float = gravity * (fall_gravity_mult if velocity.y < 0.0 else 1.0)
		velocity.y -= g * delta

	var wants_sprint: bool = Input.is_action_pressed("sprint") and move_dir.length_squared() > 0.05 and not is_aiming and not Input.is_action_pressed("fire") and not is_crouching
	if wants_sprint and _aim_hold_timer > 0.0:
		_aim_hold_timer = 0.0
	var target_speed := walk_speed * move_speed_mult
	if is_crouching:
		target_speed = crouch_speed * move_speed_mult
	elif wants_sprint:
		target_speed = sprint_speed * move_speed_mult
	elif is_aiming or _aim_hold_timer > 0.0:
		target_speed = aim_move_speed * move_speed_mult

	var desired_vel := move_dir * target_speed
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var accel := ground_accel if move_dir.length_squared() > 0.01 else ground_decel
	if not is_on_floor():
		accel = ground_accel * air_control

	horiz_vel = horiz_vel.move_toward(desired_vel, accel * delta)

	# Wall Face-Plant / Wall-Press Detection
	var wall_hit := _detect_wall_contact(move_dir)
	var pressing_wall: bool = (not wall_hit.is_empty()) and is_on_floor() and not is_crouching and not is_aiming
	if pressing_wall:
		var wall_normal: Vector3 = wall_hit["normal"]
		var into_wall := horiz_vel.dot(-wall_normal)
		if into_wall > 0.0:
			horiz_vel += wall_normal * into_wall
		horiz_vel = horiz_vel.move_toward(Vector3.ZERO, 18.0 * delta)
		if _wall_press_amount < 0.1 and velocity.length() > 4.2:
			_wall_impact_jolt = 1.0
		_wall_press_amount = move_toward(_wall_press_amount, 1.0, 7.5 * delta)
		state = State.WALL_PRESS

		var wall_face := -wall_normal
		var wall_yaw := atan2(wall_face.x, wall_face.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, wall_yaw, clampf(14.0 * delta, 0.0, 1.0))
		_bank_angle = move_toward(_bank_angle, 0.0, 8.0 * delta)
	else:
		_wall_press_amount = move_toward(_wall_press_amount, 0.0, 6.5 * delta)
		if not is_on_floor():
			state = State.AIRBORNE
		elif is_crouching:
			state = State.CROUCH
		else:
			state = State.LOCOMOTION

		_update_character_facing(delta, move_dir, cam_fwd, horiz_vel.length())

	velocity.x = horiz_vel.x
	velocity.z = horiz_vel.z
	_move_and_slide_with_step_up(delta)

	if horiz_vel.length_squared() > 0.25:
		_push_nearby_corpses(velocity)

	if not _was_on_floor and is_on_floor() and state == State.LOCOMOTION:
		_jump_land_timer = 0.18
	_was_on_floor = is_on_floor()


func _move_and_slide_with_step_up(delta: float) -> void:
	var h_vel := Vector3(velocity.x, 0.0, velocity.z)
	if is_on_floor() and h_vel.length_squared() > 0.04:
		var h_dir: Vector3 = h_vel.normalized()
		var step_dist: float = maxf(h_vel.length() * maxf(delta, 0.016), 0.14)
		var step_probe: Vector3 = h_dir * step_dist
		var wall_hit := KinematicCollision3D.new()
		if test_move(global_transform, step_probe, wall_hit) and wall_hit.get_normal().y < 0.5:
			var up_hit := KinematicCollision3D.new()
			var lift_h: float = MAX_STEP_HEIGHT
			if test_move(global_transform, Vector3.UP * MAX_STEP_HEIGHT, up_hit):
				lift_h = maxf(0.0, up_hit.get_travel().y - 0.01)
			if lift_h >= 0.05:
				var raised_xf := global_transform
				raised_xf.origin.y += lift_h
				if not test_move(raised_xf, step_probe):
					var fwd_xf := raised_xf
					fwd_xf.origin += step_probe
					var down_hit := KinematicCollision3D.new()
					if test_move(fwd_xf, Vector3.DOWN * (lift_h + 0.04), down_hit) and down_hit.get_normal().y >= 0.65:
						var step_rise: float = lift_h + down_hit.get_travel().y
						if step_rise > 0.015 and step_rise <= MAX_STEP_HEIGHT + 0.02:
							global_position.y += step_rise + 0.012
	move_and_slide()


func _detect_wall_contact(move_dir: Vector3) -> Dictionary:
	if move_dir.length_squared() < 0.05:
		return {}

	wall_chest_ray.force_raycast_update()
	wall_head_ray.force_raycast_update()
	wall_torso_shape.force_shapecast_update()

	var wall_normal := Vector3.ZERO
	var has_hit := false

	if wall_chest_ray.is_colliding():
		wall_normal = wall_chest_ray.get_collision_normal()
		has_hit = true
	elif wall_head_ray.is_colliding():
		wall_normal = wall_head_ray.get_collision_normal()
		has_hit = true
	elif wall_torso_shape.is_colliding():
		wall_normal = wall_torso_shape.get_collision_normal(0)
		has_hit = true

	if not has_hit or absf(wall_normal.y) > 0.25:
		return {}

	var h_norm := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()
	if move_dir.normalized().dot(-h_norm) < 0.58:
		return {}

	return {"normal": h_norm}


func _update_capsule_height(delta: float) -> void:
	if collision_shape == null or not (collision_shape.shape is CapsuleShape3D):
		return
	var target_h: float = 1.78
	if state == State.DIVE_GROUNDED or state == State.PRONE_CRAWL:
		target_h = 0.76
	elif state == State.ROLL:
		target_h = 0.90
	elif state == State.SLIDE:
		target_h = 1.05
	elif state == State.DIVE:
		target_h = 1.15
	elif is_crouching or (state == State.COVER and cover.cover_state == CoverComponent.CoverState.LOW_COVER and cover.peek_amount < 0.5):
		target_h = 1.24
	_capsule_height = lerpf(_capsule_height, target_h, 1.0 - exp(-14.0 * delta))
	var cap: CapsuleShape3D = collision_shape.shape as CapsuleShape3D
	cap.height = clampf(_capsule_height, 0.80, 1.78)
	collision_shape.position.y = cap.height * 0.5


func _push_nearby_corpses(push_vel: Vector3) -> void:
	var bodies: Array[Node] = get_tree().get_nodes_in_group("dead_bodies")
	for b in bodies:
		if b is EnemyAI:
			(b as EnemyAI).ragdoll.push_ragdoll_nearby(global_position, push_vel, 0.85)


func _update_character_facing(delta: float, move_dir: Vector3, cam_fwd: Vector3, speed: float) -> void:
	var target_yaw := visual_root.rotation.y
	if is_aiming or _aim_hold_timer > 0.0:
		target_yaw = atan2(cam_fwd.x, cam_fwd.z)
	elif move_dir.length_squared() > 0.01:
		target_yaw = atan2(move_dir.x, move_dir.z)

	var angle_diff := wrapf(target_yaw - visual_root.rotation.y, -PI, PI)
	var max_turn_rate: float = lerpf(8.5, 5.8, clampf(speed / sprint_speed, 0.0, 1.0))
	var step: float = clampf(angle_diff, -max_turn_rate * delta, max_turn_rate * delta)
	visual_root.rotation.y = wrapf(visual_root.rotation.y + step * (1.0 - exp(-14.0 * delta)) + (angle_diff - step) * clampf(4.0 * delta, 0.0, 0.4), -PI, PI)

	var desired_bank := clampf(-angle_diff * 0.28 * (speed / sprint_speed), -bank_angle_max, bank_angle_max)
	if is_aiming or _aim_hold_timer > 0.0 or speed < 1.5:
		desired_bank = 0.0
	_bank_angle = lerpf(_bank_angle, desired_bank, 1.0 - exp(-8.0 * delta))
	visual_root.rotation.z = _bank_angle
	var fwd_lean: float = clampf(speed / sprint_speed, 0.0, 1.0) * 0.08
	_torso_lean = _torso_lean.lerp(Vector2(fwd_lean, _bank_angle * 1.4), 1.0 - exp(-8.0 * delta))


func _process(delta: float) -> void:
	_update_camera(delta)
	_wall_impact_jolt = move_toward(_wall_impact_jolt, 0.0, 4.5 * delta)
	_recoil_kick = move_toward(_recoil_kick, 0.0, 6.5 * delta)
	if _shoot_timer > 0.0:
		_shoot_timer = maxf(0.0, _shoot_timer - delta)
	if _jump_start_timer > 0.0:
		_jump_start_timer = maxf(0.0, _jump_start_timer - delta)
	if _jump_land_timer > 0.0:
		_jump_land_timer = maxf(0.0, _jump_land_timer - delta)
	if _flinch_timer > 0.0:
		_flinch_timer = maxf(0.0, _flinch_timer - delta)
	if _stagger_timer > 0.0:
		_stagger_timer = maxf(0.0, _stagger_timer - delta)

	# Smooth foot/pelvis grounding across all stances (zero vertical height pops).
	var target_model_y: float = _pelvis_ground_offset
	if state == State.SLIDE:
		target_model_y = -0.44
	elif state == State.PRONE_CRAWL or state == State.DOWNED_SHOOT:
		target_model_y = -0.76
	elif state == State.DIVE:
		target_model_y = -0.18
	elif state == State.DIVE_GROUNDED:
		target_model_y = -0.78
	elif state == State.DIVE_GETUP:
		var gt_y: float = clampf(_dive_getup_elapsed / _dive_getup_duration, 0.0, 1.0)
		target_model_y = lerpf(-0.78, _pelvis_ground_offset, gt_y * gt_y * (3.0 - 2.0 * gt_y))
	elif state == State.ROLL:
		target_model_y = 0.0
	else:
		var target_pelvis_y: float = 0.0
		if is_on_floor() and state in [State.LOCOMOTION, State.CROUCH]:
			var floor_n: Vector3 = get_floor_normal()
			if floor_n.y < 0.99:
				target_pelvis_y = -clampf((1.0 - floor_n.y) * 0.45, 0.0, 0.10)
		_pelvis_ground_offset = lerpf(_pelvis_ground_offset, target_pelvis_y, 1.0 - exp(-12.0 * delta))
		target_model_y = _pelvis_ground_offset
		character_model.position.z = 0.0
	_model_y_offset = lerpf(_model_y_offset, target_model_y, 1.0 - exp(-13.0 * delta))
	character_model.position.y = _model_y_offset

	if state == State.RAGDOLL or state == State.DEAD:
		if _pose_modifier != null:
			_pose_modifier.active = false
		return

	ragdoll.record_animated_pose(delta)

	if state == State.SEATED:
		if seated_furniture == null or not is_instance_valid(seated_furniture):
			stand_up_from_seat()
		else:
			var s_in: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
			if s_in.length() > 0.25 or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("crouch") or is_aiming or Input.is_action_pressed("fire"):
				stand_up_from_seat()
			else:
				velocity = Vector3.ZERO
				global_position = _seat_anchor_pos
				visual_root.rotation.y = lerp_angle(visual_root.rotation.y, _seat_anchor_yaw, 1.0 - exp(-12.0 * delta))
				character_model.position.y = lerpf(character_model.position.y, -0.36, 1.0 - exp(-14.0 * delta))
				_update_animations(delta)
				return

	if state == State.DOWNED_SHOOT:
		if _pose_modifier != null:
			_pose_modifier.active = true
		return

	if state == State.RAG2N_RECOVERY:
		if _pose_modifier != null:
			_pose_modifier.active = true
		ragdoll.step_recovery(delta)
		return

	if _pose_modifier != null:
		_pose_modifier.active = (
			parkour.is_active()
			or state == State.COVER
			or state == State.MEATSHIELD
			or state == State.TAKEDOWN
			or _throw_anim_timer > 0.0
			or _wall_press_amount > 0.01
			or state in [State.DIVE, State.DIVE_GROUNDED, State.DIVE_GETUP, State.PRONE_CRAWL, State.SLIDE, State.ROLL]
			or _aim_weight > 0.01
			or _flinch_timer > 0.0
			or _stagger_timer > 0.0
			or weapon.is_reloading
			or _heal_anim_timer > 0.0
			or _wound_helper.is_active()
		)

	_update_animations(delta)


func _update_action_dive(delta: float) -> void:
	_dive_elapsed += delta
	if is_aiming or Input.is_action_pressed("aim") or Input.is_action_pressed("fire"):
		_dive_slowmo_timer = maxf(_dive_slowmo_timer, 0.22)
	velocity.y -= dive_gravity * delta
	move_and_slide()

	if _dive_elapsed >= 0.14 and is_on_floor():
		velocity.x *= 0.55
		velocity.z *= 0.55
		_dive_ground_elapsed = 0.0
		state = State.DIVE_GROUNDED
		_travel_anim("Idle")


func _update_dive_grounded(delta: float) -> void:
	_dive_ground_elapsed += delta
	if not is_on_floor():
		velocity.y -= gravity * delta
	velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
	move_and_slide()

	# Smooth 360-degree body swivel if aiming far behind current facing.
	if _aim_target_point != Vector3.ZERO:
		var to_aim: Vector3 = _aim_target_point - global_position
		to_aim.y = 0.0
		if to_aim.length_squared() > 0.25:
			var aim_yaw: float = atan2(to_aim.x, to_aim.z)
			var diff: float = absf(wrapf(aim_yaw - visual_root.rotation.y, -PI, PI))
			if diff > deg_to_rad(110.0):
				visual_root.rotation.y = lerp_angle(visual_root.rotation.y, aim_yaw, 1.0 - exp(-5.0 * delta))

	if _dive_ground_elapsed >= 0.18:
		var wake_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
		if wake_vec.length() > 0.25 or Input.is_action_just_pressed("jump"):
			_dive_getup_elapsed = 0.0
			state = State.DIVE_GETUP


func _update_dive_getup(delta: float) -> void:
	_dive_getup_elapsed += delta
	if not is_on_floor():
		velocity.y -= gravity * delta
	velocity.x = move_toward(velocity.x, 0.0, 24.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 24.0 * delta)
	move_and_slide()

	if _dive_getup_elapsed >= _dive_getup_duration:
		_model_y_offset = _pelvis_ground_offset
		character_model.position = Vector3(0.0, _pelvis_ground_offset, 0.0)
		is_crouching = false
		state = State.LOCOMOTION


func _update_roll(delta: float) -> void:
	_roll_timer += delta
	var t: float = clampf(_roll_timer / 0.42, 0.0, 1.0)
	var roll_speed: float = lerpf(10.0, 3.8, t)

	if not is_on_floor():
		var g: float = gravity * (fall_gravity_mult if velocity.y < 0.0 else 1.0)
		velocity.y -= g * delta

	velocity.x = _roll_dir.x * roll_speed
	velocity.z = _roll_dir.z * roll_speed
	_move_and_slide_with_step_up(delta)
	_push_nearby_corpses(velocity)

	if _slide_speed > 4.5:
		for node in get_tree().get_nodes_in_group("enemies"):
			if not (node is EnemyAI):
				continue
			var en: EnemyAI = node as EnemyAI
			if en.ai_state in [EnemyAI.AIState.DEAD, EnemyAI.AIState.WRITHING_DOWNED, EnemyAI.AIState.MEATSHIELD_HELD, EnemyAI.AIState.TAKEDOWN_VICTIM, EnemyAI.AIState.BEING_CARRIED]:
				continue
			var diff: Vector3 = en.global_position - global_position
			if absf(diff.y) <= 1.2 and Vector2(diff.x, diff.z).length() <= 1.35:
				en.enter_knocked_down_nonlethal(_slide_dir)
				on_throwable_knockdown_hit(en, ThrowableProp.Kind.PROP)
				SFXManager.play_3d(get_tree(), "takedown_impact", en.global_position + Vector3.UP * 0.8, 0.5, 0.06)
				add_camera_shake(0.24)

	character_model.rotation = Vector3.ZERO
	character_model.position = Vector3(0.0, 0.0, 0.0)

	if _roll_timer >= 0.42:
		character_model.rotation = Vector3.ZERO
		character_model.position = Vector3(0.0, _pelvis_ground_offset, 0.0)
		is_crouching = false
		state = State.LOCOMOTION


func _update_slide(delta: float) -> void:
	_slide_timer += delta
	var t: float = clampf(_slide_timer / 1.20, 0.0, 1.0)
	_slide_speed = lerpf(10.5, 2.2, t)

	if not is_on_floor():
		var g: float = gravity * (fall_gravity_mult if velocity.y < 0.0 else 1.0)
		velocity.y -= g * delta

	velocity.x = _slide_dir.x * _slide_speed
	velocity.z = _slide_dir.z * _slide_speed
	move_and_slide()
	_push_nearby_corpses(velocity)

	if _slide_speed > 4.5:
		for node in get_tree().get_nodes_in_group("enemies"):
			if not (node is EnemyAI):
				continue
			var en: EnemyAI = node as EnemyAI
			if en.ai_state in [EnemyAI.AIState.DEAD, EnemyAI.AIState.WRITHING_DOWNED, EnemyAI.AIState.MEATSHIELD_HELD, EnemyAI.AIState.TAKEDOWN_VICTIM, EnemyAI.AIState.BEING_CARRIED]:
				continue
			var diff: Vector3 = en.global_position - global_position
			if absf(diff.y) <= 1.2 and Vector2(diff.x, diff.z).length() <= 1.35:
				en.enter_knocked_down_nonlethal(_slide_dir)
				on_throwable_knockdown_hit(en, ThrowableProp.Kind.PROP)
				SFXManager.play_3d(get_tree(), "takedown_impact", en.global_position + Vector3.UP * 0.8, 0.5, 0.06)
				add_camera_shake(0.24)

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
		_jump_start_timer = 0.20
		state = State.AIRBORNE
		return

	if _slide_timer >= 1.20 or (is_on_wall() and _slide_timer > 0.15):
		_crawl_cycle = 0.0
		_dive_is_supine = false
		state = State.PRONE_CRAWL
		_travel_anim("Idle")


func _update_prone_crawl(delta: float) -> void:
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var cam_basis: Basis = Basis(Vector3.UP, _cam_yaw)
	var cam_fwd: Vector3 = -cam_basis.z
	var move_dir: Vector3 = _get_camera_move_dir(input_vec)
	var crawl_speed: float = 1.45

	if not is_on_floor():
		velocity.y -= gravity * delta

	if move_dir.length_squared() > 0.02:
		var target_vx: float = move_dir.x * crawl_speed
		var target_vz: float = move_dir.z * crawl_speed
		velocity.x = lerpf(velocity.x, target_vx, 1.0 - exp(-10.0 * delta))
		velocity.z = lerpf(velocity.z, target_vz, 1.0 - exp(-10.0 * delta))
		_crawl_cycle += delta * 6.5
		var target_yaw: float = atan2(cam_fwd.x, cam_fwd.z) if (is_aiming or _aim_hold_timer > 0.0) else atan2(move_dir.x, move_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, 1.0 - exp(-7.0 * delta))
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		if is_aiming or _aim_hold_timer > 0.0:
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(cam_fwd.x, cam_fwd.z), 1.0 - exp(-7.0 * delta))

	move_and_slide()
	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("crouch"):
		_dive_is_supine = false
		_dive_getup_elapsed = 0.0
		state = State.DIVE_GETUP


func _on_skeleton_modify(skel: Skeleton3D) -> void:
	if state == State.RAGDOLL or state == State.DEAD:
		return

	if state == State.DOWNED_SHOOT:
		ragdoll.apply_downed_shoot_pose(skel, _aim_target_point, _recoil_kick)
		return
	if state == State.RAG2N_RECOVERY:
		ragdoll.apply_recovery_blend(skel)
		return
	if state == State.TAKEDOWN:
		_apply_takedown_pose(skel)
		return
	if state == State.DIVE:
		var w: float = clampf(_dive_elapsed / 0.14, 0.0, 1.0) * 0.90
		character_model.position.y = lerpf(0.0, -0.18, w)
		var air_hip_pitch: float = deg_to_rad(-68.0) if _dive_is_supine else deg_to_rad(66.0)
		_blend_bone_from_rest(skel, "DEF-hips", Vector3(air_hip_pitch, 0.0, 0.0), w)
		_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-18.0 if _dive_is_supine else 20.0), 0.0, deg_to_rad(8.0)), w)
		_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(-18.0 if _dive_is_supine else 20.0), 0.0, deg_to_rad(-8.0)), w)
		_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(28.0), 0.0, 0.0), w)
		_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(28.0), 0.0, 0.0), w)
		var free_arm_w: float = w * (1.0 - _aim_weight * 0.8)
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(95.0), 0.0, deg_to_rad(18.0)), free_arm_w)
		_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(24.0), 0.0, 0.0), free_arm_w)
		_apply_upper_body_aim(skel, maxf(_aim_weight, 0.85), true)
		return
	elif state == State.DIVE_GROUNDED or state == State.DIVE_GETUP:
		var gw: float = 1.0
		if state == State.DIVE_GROUNDED:
			var sq: float = clampf(_dive_ground_elapsed / 0.15, 0.0, 1.0)
			gw = lerpf(0.88, 1.0, sq)
		else:
			var gt: float = clampf(_dive_getup_elapsed / _dive_getup_duration, 0.0, 1.0)
			gw = 1.0 - (gt * gt * (3.0 - 2.0 * gt))
		if _dive_is_supine:
			_blend_bone_from_rest(skel, "DEF-hips", Vector3(deg_to_rad(-72.0), 0.0, 0.0), gw)
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-26.0), 0.0, deg_to_rad(8.0)), gw)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(-18.0), 0.0, deg_to_rad(-10.0)), gw)
			_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(46.0), 0.0, 0.0), gw)
			_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(36.0), 0.0, 0.0), gw)
			_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(16.0), 0.0, 0.0), gw)
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-25.0), 0.0, deg_to_rad(-48.0)), gw)
			_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(52.0), 0.0, 0.0), gw)
		else:
			_blend_bone_from_rest(skel, "DEF-hips", Vector3(deg_to_rad(74.0), 0.0, 0.0), gw)
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(12.0), 0.0, deg_to_rad(7.0)), gw)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(8.0), 0.0, deg_to_rad(-9.0)), gw)
			_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(24.0), 0.0, 0.0), gw)
			_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(18.0), 0.0, 0.0), gw)
			_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(-14.0), 0.0, 0.0), gw)
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(65.0), deg_to_rad(22.0), deg_to_rad(-25.0)), gw)
			_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(88.0), 0.0, 0.0), gw)
		_apply_prone_world_aim(skel, maxf(_aim_weight, 0.90) * gw, _dive_is_supine)
		return
	elif state == State.ROLL:
		# Real Roll mocap clip handles full body roll; keep subtle torso curl polish without dipping below Y=0.
		var tuck_w: float = sin(clampf(_roll_timer / 0.42, 0.0, 1.0) * PI) * 0.35
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(14.0), 0.0, 0.0), tuck_w)
	elif state == State.SLIDE:
		var sw: float = clampf(_slide_timer / 0.16, 0.0, 1.0) * 0.90
		character_model.position.y = lerpf(0.0, -0.44, sw)
		_blend_bone_from_rest(skel, "DEF-hips", Vector3(deg_to_rad(-24.0), 0.0, 0.0), sw)
		_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-62.0), 0.0, deg_to_rad(8.0)), sw)
		_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(22.0), 0.0, 0.0), sw)
		_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(14.0), 0.0, deg_to_rad(-10.0)), sw)
		_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(105.0), 0.0, 0.0), sw)
	elif state == State.PRONE_CRAWL:
		character_model.position.y = -0.76
		var leg_swing: float = sin(_crawl_cycle) * 0.14
		_blend_bone_from_rest(skel, "DEF-hips", Vector3(deg_to_rad(76.0), 0.0, 0.0), 0.96)
		_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(4.0) + leg_swing, 0.0, deg_to_rad(6.0)), 0.94)
		_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(4.0) - leg_swing, 0.0, deg_to_rad(-6.0)), 0.94)
		_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(8.0), 0.0, 0.0), 0.94)
		_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(8.0), 0.0, 0.0), 0.94)
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(-16.0), 0.0, 0.0), 0.92)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(-16.0), 0.0, 0.0), 0.92)
		_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(-14.0), 0.0, 0.0), 0.92)
		var prone_aim_w: float = maxf(_aim_weight, 0.85)
		_apply_prone_world_aim(skel, prone_aim_w)
		if not (is_aiming or _aim_hold_timer > 0.0):
			var vis_b: Basis = visual_root.global_transform.basis.orthonormalized()
			var prop_pt: Vector3 = global_position + vis_b.x * 0.34 + vis_b.z * (0.28 + sin(_crawl_cycle) * 0.08) + Vector3(0.0, 0.06, 0.0)
			var pole_pt: Vector3 = prop_pt + vis_b.x * 0.45 + Vector3.UP * 0.25 - vis_b.z * 0.15
			TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", prop_pt, pole_pt, 0.88)
		return

	if state == State.SEATED:
		_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-84.0), 0.0, deg_to_rad(5.0)), 0.94)
		_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(-84.0), 0.0, deg_to_rad(-5.0)), 0.94)
		_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(86.0), 0.0, 0.0), 0.94)
		_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(86.0), 0.0, 0.0), 0.94)
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(-4.0), 0.0, 0.0), 0.85)
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-28.0), 0.0, deg_to_rad(14.0)), 0.82)
		_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(-42.0), 0.0, 0.0), 0.82)
		_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-28.0), 0.0, deg_to_rad(-14.0)), 0.82)
		_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-42.0), 0.0, 0.0), 0.82)
		return

	if state == State.SEATED:
		_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-84.0), 0.0, deg_to_rad(5.0)), 0.94)
		_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(-84.0), 0.0, deg_to_rad(-5.0)), 0.94)
		_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(86.0), 0.0, 0.0), 0.94)
		_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(86.0), 0.0, 0.0), 0.94)
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(-4.0), 0.0, 0.0), 0.85)
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-28.0), 0.0, deg_to_rad(14.0)), 0.82)
		_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(-42.0), 0.0, 0.0), 0.82)
		_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-28.0), 0.0, deg_to_rad(-14.0)), 0.82)
		_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-42.0), 0.0, 0.0), 0.82)
		return

	if parkour.is_active():
		parkour.apply_pose_overlay(skel, _aim_weight > 0.25)
	if state == State.MEATSHIELD:
		_apply_meatshield_player_pose(skel)
	if state == State.COVER:
		cover.apply_pose_overlay(skel, weapon.get_left_hand_grip_world_pos())
	if state == State.LOCOMOTION and _torso_lean.length_squared() > 0.0001:
		_add_bone_offset(skel, "DEF-spine.001", Vector3(_torso_lean.x * 0.5, 0.0, _torso_lean.y * 0.5))
		_add_bone_offset(skel, "DEF-spine.002", Vector3(_torso_lean.x * 0.5, 0.0, _torso_lean.y * 0.5))
	if _wall_press_amount > 0.01:
		var w := clampf(_wall_press_amount * (1.0 - _aim_weight * 0.8), 0.0, 1.0)
		var jolt := _wall_impact_jolt * 0.10
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(0.10 + jolt, 0.0, 0.0), clampf(0.45 * w, 0.0, 0.55))
		_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(0.14 + jolt, 0.0, 0.0), clampf(0.50 * w, 0.0, 0.55))
		_blend_bone_from_rest(skel, "DEF-neck", Vector3(-0.06, 0.28, 0.0), clampf(0.50 * w, 0.0, 0.55))
		_blend_bone_from_rest(skel, "DEF-head", Vector3(-0.04, 0.34, 0.08), clampf(0.55 * w, 0.0, 0.55))
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(1.10, 0.0, -0.22), clampf(0.55 * w, 0.0, 0.55))
		_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(1.10, 0.0, 0.22), clampf(0.55 * w, 0.0, 0.55))
		_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(0.50, 0.0, 0.50), clampf(0.50 * w, 0.0, 0.55))
		_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(0.50, 0.0, -0.50), clampf(0.50 * w, 0.0, 0.55))

	if _aim_weight > 0.01:
		_apply_upper_body_aim(skel, _aim_weight)

	if _flinch_timer > 0.0:
		var fn: float = sin(clampf(_flinch_timer / _flinch_duration, 0.0, 1.0) * PI)
		var fb: String = _flinch_bone if not _flinch_bone.is_empty() else "DEF-spine.003"
		_add_bone_offset(skel, fb, Vector3(_flinch_local_dir.z * 0.36 * fn, _flinch_local_dir.x * 0.22 * fn, -_flinch_local_dir.x * 0.26 * fn))
		_add_bone_offset(skel, "DEF-spine.002", Vector3(_flinch_local_dir.z * 0.16 * fn, 0.0, 0.0))

	if _stagger_timer > 0.0:
		var sn: float = sin(clampf(_stagger_timer / _stagger_duration, 0.0, 1.0) * PI)
		_add_bone_offset(skel, "DEF-spine.001", Vector3(_stagger_local_dir.z * 0.38 * sn, 0.0, -_stagger_local_dir.x * 0.28 * sn))
		_add_bone_offset(skel, "DEF-spine.003", Vector3(_stagger_local_dir.z * 0.32 * sn, _stagger_local_dir.x * 0.24 * sn, 0.0))
		_add_bone_offset(skel, "DEF-head", Vector3(-0.34 * sn, 0.0, 0.0))

	if _throw_anim_timer > 0.0:
		var tw: float = sin(clampf(_throw_anim_timer / 0.34, 0.0, 1.0) * PI)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(22.0), deg_to_rad(-14.0), 0.0), tw * 0.78)
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(88.0), deg_to_rad(10.0), deg_to_rad(-16.0)), tw * 0.88)
		_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(18.0), 0.0, 0.0), tw * 0.88)
	elif weapon.is_reloading:
		if not _apply_reload_clip_pose(skel, weapon.get_reload_progress()):
			var rp: float = sin(weapon.get_reload_progress() * PI)
			_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(52.0), deg_to_rad(-28.0), deg_to_rad(14.0)), rp * 0.85)
			_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(68.0), 0.0, 0.0), rp * 0.85)
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(58.0), deg_to_rad(30.0), deg_to_rad(-16.0)), rp * 0.90)
			_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(74.0), 0.0, 0.0), rp * 0.90)
	elif _heal_anim_timer > 0.0:
		var hp_w: float = sin(clampf(_heal_anim_timer / 0.75, 0.0, 1.0) * PI)
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(64.0), deg_to_rad(36.0), deg_to_rad(-22.0)), hp_w * 0.90)
		_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(95.0), 0.0, 0.0), hp_w * 0.90)
	elif _wound_helper.is_active():
		var c_fwd: Vector3 = visual_root.global_transform.basis.z.normalized()
		var c_right: Vector3 = visual_root.global_transform.basis.x.normalized()
		_wound_helper.apply_ik(skel, c_fwd, c_right, _aim_weight > 0.25)


func _apply_upper_body_aim(skel: Skeleton3D, weight: float, wide_360: bool = false) -> void:
	var chest_h: float = 1.38
	if state == State.SLIDE:
		chest_h = 0.72
	elif state == State.DIVE_GROUNDED or state == State.DIVE_GETUP or state == State.PRONE_CRAWL:
		chest_h = 0.55
	var chest_world: Vector3 = global_position + Vector3(0.0, chest_h, 0.0)
	var world_dir: Vector3 = (_aim_target_point - chest_world).normalized()
	if world_dir.length_squared() < 0.001:
		return

	var local_dir: Vector3 = (visual_root.global_transform.basis.inverse() * world_dir).normalized()
	var yaw_lim: float = deg_to_rad(150.0 if wide_360 else 105.0)
	var local_yaw: float = clampf(atan2(local_dir.x, local_dir.z), -yaw_lim, yaw_lim)
	var local_pitch: float = clampf(-asin(clampf(local_dir.y, -0.95, 0.95)), deg_to_rad(-65.0), deg_to_rad(65.0))

	var recoil_rad: float = _recoil_kick * 0.16
	# Distribute yaw and pitch across spine, neck, head.
	_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(local_pitch * 0.15, local_yaw * 0.20, 0.0), weight * 0.85)
	_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(local_pitch * 0.25, local_yaw * 0.30, deg_to_rad(5.0 * _shoulder_blend)), weight * 0.90)
	_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(local_pitch * 0.30 - recoil_rad * 0.35, local_yaw * 0.30, deg_to_rad(6.0 * _shoulder_blend)), weight * 0.95)
	_blend_bone_from_rest(skel, "DEF-neck", Vector3(local_pitch * 0.15, local_yaw * 0.20, 0.0), weight * 0.85)
	_blend_bone_from_rest(skel, "DEF-head", Vector3(local_pitch * 0.20, local_yaw * 0.25, 0.0), weight * 0.85)

	# Point right arm along aim vector (in Quaternius DEF-upper_arm.R space, +X=forward, +Z=down).
	var arm_pitch: float = deg_to_rad(86.0) - local_pitch * 0.55 - recoil_rad
	var arm_yaw_side: float = local_yaw * 0.25
	_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(arm_pitch, arm_yaw_side + deg_to_rad(18.0), deg_to_rad(16.0)), weight)
	_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(48.0) - recoil_rad * 0.6, 0.0, deg_to_rad(-10.0)), weight)
	_blend_bone_from_rest(skel, "DEF-hand.R", Vector3(-recoil_rad * 1.4, 0.0, 0.0), weight)

	for b_upd in ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-shoulder.L", "DEF-shoulder.R", "DEF-upper_arm.R", "DEF-forearm.R", "DEF-hand.R"]:
		var u_i: int = skel.find_bone(b_upd)
		if u_i != -1:
			skel.force_update_bone_child_transform(u_i)

	# Two-hand support on weapon LeftHandGrip via TwoBoneIK (unless busy with parkour/reload/heal/wound).
	var left_busy: bool = (
		parkour.parkour_state == ParkourComponent.ParkourState.LEDGE_HANG
		or state == State.MEATSHIELD
		or weapon.is_reloading
		or _heal_anim_timer > 0.0
		or _wound_helper.is_active()
	)
	if not left_busy:
		var vis_basis: Basis = visual_root.global_transform.basis.orthonormalized()
		var grip_world: Vector3 = weapon.get_left_hand_grip_world_pos()
		var pole_world: Vector3 = chest_world + vis_basis.x * 0.45 + Vector3.DOWN * 0.35 + vis_basis.z * 0.12
		TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", grip_world, pole_world, weight)


func _apply_prone_world_aim(skel: Skeleton3D, weight: float, is_supine: bool = false) -> void:
	if _aim_target_point == Vector3.ZERO:
		return
	var chest_world: Vector3 = global_position + Vector3(0.0, 0.42, 0.0)
	var world_dir: Vector3 = (_aim_target_point - chest_world).normalized()
	if world_dir.length_squared() < 0.001:
		return
	var local_dir: Vector3 = (visual_root.global_transform.basis.inverse() * world_dir).normalized()
	var local_yaw: float = clampf(atan2(local_dir.x, local_dir.z), deg_to_rad(-85.0), deg_to_rad(85.0))
	var rec: float = _recoil_kick * 0.16
	_blend_bone_from_rest(skel, "DEF-neck", Vector3(deg_to_rad(18.0 if is_supine else -18.0), local_yaw * 0.25, 0.0), weight * 0.85)
	_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(16.0 if is_supine else -16.0), local_yaw * 0.30, 0.0), weight * 0.85)
	for b_chain in ["DEF-hips", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-shoulder.R", "DEF-shoulder.L"]:
		var ci: int = skel.find_bone(b_chain)
		if ci != -1:
			skel.force_update_bone_child_transform(ci)
	var arm_r_idx: int = skel.find_bone("DEF-upper_arm.R")
	if arm_r_idx != -1:
		var p_idx: int = skel.get_bone_parent(arm_r_idx)
		var p_world_basis: Basis = (skel.global_transform * skel.get_bone_global_pose(p_idx)).basis.orthonormalized() if p_idx != -1 else skel.global_transform.basis.orthonormalized()
		var arm_world_xf: Transform3D = skel.global_transform * skel.get_bone_global_pose(arm_r_idx)
		var cur_world_y: Vector3 = arm_world_xf.basis.y.normalized()
		var want_world_dir: Vector3 = (_aim_target_point - arm_world_xf.origin).normalized()
		if want_world_dir.length_squared() > 0.001:
			var q_delta_world: Quaternion = Quaternion(cur_world_y, want_world_dir).normalized()
			var target_world_basis: Basis = (Basis(q_delta_world) * arm_world_xf.basis).orthonormalized()
			var target_local_q: Quaternion = (p_world_basis.inverse() * target_world_basis).get_rotation_quaternion().normalized()
			skel.set_bone_pose_rotation(arm_r_idx, skel.get_bone_pose_rotation(arm_r_idx).slerp(target_local_q, weight))
			skel.force_update_bone_child_transform(arm_r_idx)
	_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(14.0) - rec * 0.6, 0.0, 0.0), weight)
	_blend_bone_from_rest(skel, "DEF-hand.R", Vector3(-rec * 1.4, 0.0, 0.0), weight)
	for b_upd in ["DEF-upper_arm.R", "DEF-forearm.R"]:
		var u_i: int = skel.find_bone(b_upd)
		if u_i != -1:
			skel.force_update_bone_child_transform(u_i)
	if is_aiming or _aim_hold_timer > 0.0:
		var vis_basis: Basis = visual_root.global_transform.basis.orthonormalized()
		var grip_world: Vector3 = weapon.get_left_hand_grip_world_pos()
		var pole_world: Vector3 = chest_world + vis_basis.x * 0.45 + Vector3.DOWN * 0.15 + vis_basis.z * 0.12
		TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", grip_world, pole_world, weight * 0.9)


func _apply_reload_clip_pose(skel: Skeleton3D, progress: float) -> bool:
	if _anim_player == null or not _anim_player.has_animation("Pistol_Reload"):
		return false
	var anim: Animation = _anim_player.get_animation("Pistol_Reload")
	if anim == null:
		return false
	var sample_t: float = clampf(progress, 0.0, 1.0) * anim.length
	var blend_w: float = sin(clampf(progress, 0.0, 1.0) * PI)
	blend_w = clampf(blend_w * 2.2, 0.0, 1.0)
	var upper_bones: Array[String] = [
		"DEF-spine.003", "DEF-shoulder.L", "DEF-shoulder.R",
		"DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L",
		"DEF-upper_arm.R", "DEF-forearm.R", "DEF-hand.R",
	]
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var tp: NodePath = anim.track_get_path(t)
		var bname: String = String(tp.get_concatenated_subnames())
		if bname not in upper_bones:
			continue
		var idx: int = skel.find_bone(bname)
		if idx == -1:
			continue
		var q_clip: Quaternion = anim.rotation_track_interpolate(t, sample_t).normalized()
		skel.set_bone_pose_rotation(idx, skel.get_bone_pose_rotation(idx).slerp(q_clip, blend_w))
	return true


func _add_bs1d_point(bs: AnimationNodeBlendSpace1D, candidates: Array[String], pos: float) -> void:
	var resolved := DevMaterials.resolve_anim_name(_anim_player, candidates)
	var node := DevMaterials.make_anim_node(_anim_player, resolved, true)
	bs.add_blend_point(node, pos)


func _add_bone_offset(skel: Skeleton3D, bone_name: String, euler_rad: Vector3) -> void:
	var idx: int = skel.find_bone(bone_name)
	if idx == -1:
		return
	var cur: Quaternion = skel.get_bone_pose_rotation(idx)
	skel.set_bone_pose_rotation(idx, cur * Quaternion.from_euler(euler_rad))


func add_camera_shake(amount: float) -> void:
	_camera_shake = clampf(_camera_shake + amount, 0.0, 1.2)


func apply_music_beat_pulse(beat_pulse: float, bass: float, is_loud: bool) -> void:
	if state == State.DEAD:
		return
	var gain: float = 1.0 if is_loud else 0.42
	_music_shake_strength = maxf(_music_shake_strength, (beat_pulse * 0.18 + bass * 0.05) * gain)
	_music_fov_pulse = maxf(_music_fov_pulse, beat_pulse * 1.35 * gain)


func _update_camera(delta: float) -> void:
	var unscaled_delta: float = delta / maxf(Engine.time_scale, 0.05)
	_camera_shake = move_toward(_camera_shake, 0.0, 2.2 * unscaled_delta)
	_gun_fov_kick = lerpf(_gun_fov_kick, 0.0, 1.0 - exp(-18.0 * unscaled_delta))
	_gun_juice_intensity = move_toward(_gun_juice_intensity, 0.0, 3.8 * unscaled_delta)
	_music_shake_strength = move_toward(_music_shake_strength, 0.0, 4.2 * unscaled_delta)
	_music_fov_pulse = lerpf(_music_fov_pulse, 0.0, 1.0 - exp(-14.0 * unscaled_delta))
	_music_roll_phase += unscaled_delta * 11.0
	var target_pivot := global_position + Vector3(0.0, 1.55, 0.0)
	if state == State.RAGDOLL or state == State.DEAD:
		target_pivot = ragdoll.get_pelvis_world_position() + Vector3(0.0, 0.55, 0.0)
	elif state == State.DOWNED_SHOOT or state == State.DIVE_GROUNDED or state == State.PRONE_CRAWL:
		target_pivot = global_position + Vector3(0.0, 0.68, 0.0)
	elif state == State.SLIDE or state == State.ROLL:
		target_pivot = global_position + Vector3(0.0, 0.92, 0.0)
	elif state == State.COVER and cover.cover_state == CoverComponent.CoverState.LOW_COVER and cover.peek_amount < 0.5:
		target_pivot = global_position + Vector3(0.0, 1.12, 0.0)
	elif is_crouching:
		target_pivot = global_position + Vector3(0.0, 1.12, 0.0)

	# Ceiling & overhead clearance check so camera pivot never clips into 2nd/3rd floor slabs
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space != null:
		var ceil_from: Vector3 = Vector3(target_pivot.x, global_position.y + 0.85, target_pivot.z)
		var ceil_to: Vector3 = target_pivot + Vector3(0.0, 0.55, 0.0)
		var cq := PhysicsRayQueryParameters3D.create(ceil_from, ceil_to, 1)
		cq.exclude = [get_rid()]
		var chit: Dictionary = space.intersect_ray(cq)
		if not chit.is_empty():
			var hit_y: float = (chit["position"] as Vector3).y
			target_pivot.y = minf(target_pivot.y, hit_y - 0.36)

	var lag_t := 1.0 - exp(-14.0 * unscaled_delta)
	camera_pivot.global_position = camera_pivot.global_position.lerp(target_pivot, lag_t)

	_recoil_pitch = move_toward(_recoil_pitch, 0.0, 0.30 * unscaled_delta)
	_recoil_yaw = move_toward(_recoil_yaw, 0.0, 0.22 * unscaled_delta)
	var shake_p: float = randf_range(-1.0, 1.0) * _camera_shake * 0.035
	var shake_y: float = randf_range(-1.0, 1.0) * _camera_shake * 0.035
	var m_damp: float = 0.25 if is_aiming else 1.0
	var m_p: float = sin(_music_roll_phase * 1.9) * _music_shake_strength * 0.015 * m_damp
	var m_y: float = cos(_music_roll_phase * 1.4) * _music_shake_strength * 0.012 * m_damp
	var m_r: float = sin(_music_roll_phase) * _music_shake_strength * 0.020 * m_damp
	camera_pivot.rotation = Vector3(_cam_pitch + _recoil_pitch + shake_p + m_p, _cam_yaw + _recoil_yaw + shake_y + m_y, m_r)

	_shoulder_blend = lerpf(_shoulder_blend, shoulder_side, 1.0 - exp(-16.0 * unscaled_delta))
	var bt_intensity: float = clampf((1.0 - Engine.time_scale) / maxf(1.0 - bullet_time_scale, 0.1), 0.0, 1.0)
	var sniper_scoped: bool = is_aiming and weapon.is_sniper_selected()
	var target_len := 1.25 if sniper_scoped else (aim_arm_length if is_aiming else _hip_cam_distance)
	var target_offset := aim_arm_offset if is_aiming else default_arm_offset
	if sniper_scoped:
		target_offset = Vector3(0.42, 0.22, 0.0)
	target_offset.x *= _shoulder_blend

	# Shoulder-offset wall/ceiling clearance probe so SpringArm3D never originates inside geometry
	if space != null and target_offset.length_squared() > 0.001:
		var world_off: Vector3 = Basis.from_euler(Vector3(_cam_pitch, _cam_yaw, 0.0)) * target_offset
		var sq := PhysicsRayQueryParameters3D.create(camera_pivot.global_position, camera_pivot.global_position + world_off, 1)
		sq.exclude = [get_rid()]
		var shit: Dictionary = space.intersect_ray(sq)
		if not shit.is_empty():
			var frac: float = clampf(camera_pivot.global_position.distance_to(shit["position"] as Vector3) / maxf(world_off.length(), 0.01), 0.0, 1.0)
			target_offset *= maxf(frac - 0.18, 0.0)

	var base_fov: float = lerpf(34.0, 10.0, _aim_zoom_level) if sniper_scoped else (lerpf(56.0, 28.0, _aim_zoom_level) if is_aiming else default_fov)
	var target_fov := base_fov - 6.0 * bt_intensity + _gun_fov_kick + _music_fov_pulse * (0.25 if is_aiming else 1.0)
	var zoom_t := 1.0 - exp(-12.0 * unscaled_delta)

	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_len, zoom_t)
	spring_arm.position = spring_arm.position.lerp(target_offset, zoom_t)
	camera.fov = lerpf(camera.fov, target_fov, zoom_t)
	camera.h_offset = randf_range(-1.0, 1.0) * _camera_shake * 0.05
	camera.v_offset = randf_range(-1.0, 1.0) * _camera_shake * 0.05

	if state == State.TAKEDOWN:
		_update_takedown_camera(unscaled_delta)
	elif _cinematic_exit_blend > 0.001:
		_cinematic_exit_blend = move_toward(_cinematic_exit_blend, 0.0, unscaled_delta / 0.30)
		camera.top_level = true
		var normal_xf: Transform3D = spring_arm.global_transform
		camera.global_transform = normal_xf.interpolate_with(_cinematic_cam_xform, _cinematic_exit_blend * _cinematic_exit_blend)
		camera.fov = lerpf(target_fov, _cinematic_cam_fov, _cinematic_exit_blend)
		if _cinematic_exit_blend <= 0.001:
			camera.top_level = false
			camera.transform = Transform3D.IDENTITY
	elif camera.top_level:
		camera.top_level = false
		camera.transform = Transform3D.IDENTITY


func _update_animations(delta: float) -> void:
	if _playback == null:
		return

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var horiz_speed := horiz_vel.length()
	var vis_fwd := Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y)).normalized()
	var vis_right := Vector3(vis_fwd.z, 0.0, -vis_fwd.x)
	var local_fwd_blend: float = clampf(horiz_vel.dot(vis_fwd) / maxf(sprint_speed, 0.1), -1.0, 1.0)
	var local_right_blend: float = clampf(horiz_vel.dot(vis_right) / maxf(sprint_speed, 0.1), -1.0, 1.0)
	_move_blend_2d = _move_blend_2d.lerp(Vector2(local_right_blend, local_fwd_blend), 1.0 - exp(-10.0 * delta))
	anim_tree.set("parameters/Move/MoveBS/blend_position", _move_blend_2d)
	var b_mag: float = clampf(_move_blend_2d.length(), 0.0, 1.0)
	var clip_stride_spd: float = 1.60
	if b_mag <= 0.37:
		clip_stride_spd = 1.60
	elif b_mag <= 0.70:
		clip_stride_spd = lerpf(1.60, 3.80, (b_mag - 0.37) / 0.33)
	else:
		clip_stride_spd = lerpf(3.80, 5.80, (b_mag - 0.70) / 0.30)
	anim_tree.set("parameters/Move/TimeScale/scale", clampf(horiz_speed / maxf(clip_stride_spd, 0.4), 0.45, 1.60))
	anim_tree.set("parameters/AimIdle/blend_position", clampf(-_cam_pitch / deg_to_rad(55.0), -1.0, 1.0))

	if parkour.parkour_state == ParkourComponent.ParkourState.LEDGE_HANG:
		_travel_anim("LedgeHang")
	elif parkour.parkour_state == ParkourComponent.ParkourState.VAULT or parkour.parkour_state == ParkourComponent.ParkourState.MANTLE:
		_travel_anim("Vault")
	elif state == State.WALL_PRESS:
		_travel_anim("WallPress")
	elif _jump_start_timer > 0.0:
		_travel_anim("JumpStart")
	elif state == State.AIRBORNE:
		_travel_anim("JumpAir")
	elif _jump_land_timer > 0.0 and horiz_speed < 1.2:
		_travel_anim("JumpLand")
	elif state == State.ROLL:
		_travel_anim("Roll")
	elif state == State.SLIDE:
		_travel_anim("CrouchMove")
	elif state == State.COVER:
		if cover.cover_state == CoverComponent.CoverState.LOW_COVER and cover.peek_amount < 0.5:
			_travel_anim("CrouchMove" if horiz_speed > 0.25 else "CrouchIdle")
		elif horiz_speed > 0.25:
			_travel_anim("Move")
		else:
			_travel_anim("AimIdle" if cover.peek_amount >= 0.5 else "Idle")
	elif state == State.CROUCH:
		_travel_anim("CrouchMove" if horiz_speed > 0.25 else "CrouchIdle")
	elif state == State.SEATED:
		_travel_anim("Idle")
	elif state == State.MEATSHIELD:
		if horiz_speed >= 0.25:
			_travel_anim("Move")
		else:
			_travel_anim("AimIdle" if (is_aiming or _aim_hold_timer > 0.0) else "Idle")
	elif _shoot_timer > 0.0 and horiz_speed < 0.25:
		_travel_anim("Shoot")
	elif (is_aiming or _aim_hold_timer > 0.0) and horiz_speed < 0.25:
		_travel_anim("AimIdle")
	elif horiz_speed >= 0.20:
		_travel_anim("Move")
	else:
		_travel_anim("Idle")


func _blend_bone_from_rest(skel: Skeleton3D, bone_name: String, euler_rad: Vector3, weight: float) -> void:
	var idx := skel.find_bone(bone_name)
	if idx == -1:
		return
	var cur := skel.get_bone_pose_rotation(idx)
	var rest_rot := skel.get_bone_rest(idx).basis.orthonormalized().get_rotation_quaternion()
	var target := rest_rot * Quaternion.from_euler(euler_rad)
	skel.set_bone_pose_rotation(idx, cur.slerp(target, weight))


func _travel_anim(node_name: String) -> void:
	if _playback != null and _requested_anim_state != node_name:
		_requested_anim_state = node_name
		_playback.travel(node_name)


func get_status_dict() -> Dictionary:
	var state_label := "LOCOMOTION"
	match state:
		State.CROUCH:
			state_label = "CROUCH"
		State.SLIDE:
			state_label = "KNEE SLIDE"
		State.ROLL:
			state_label = "COMBAT ROLL"
		State.COVER:
			state_label = "COVER (%s)" % cover.get_state_name()
		State.SEATED:
			state_label = "SEATED"
		State.AIRBORNE:
			state_label = "AIRBORNE"
		State.WALL_PRESS:
			state_label = "WALL_PRESS"
		State.PARKOUR:
			state_label = "PARKOUR (" + parkour.get_state_name() + ")"
		State.DIVE:
			state_label = "SHOOTDODGE AIR"
		State.DIVE_GROUNDED:
			state_label = "SHOOTDODGE GROUNDED"
		State.DIVE_GETUP:
			state_label = "GETTING UP"
		State.PRONE_CRAWL:
			state_label = "PRONE CRAWL"
		State.MEATSHIELD:
			state_label = "MEATSHIELD"
		State.TAKEDOWN:
			state_label = "TAKEDOWN"
		State.RAGDOLL:
			state_label = "RAGDOLL (DOWNED)"
		State.DOWNED_SHOOT:
			state_label = "DOWNED SHOOTING"
		State.RAG2N_RECOVERY:
			state_label = "RAG2N_RECOVERY"
		State.DEAD:
			state_label = "DEAD"

	var bt_intensity: float = clampf((1.0 - Engine.time_scale) / maxf(1.0 - bullet_time_scale, 0.1), 0.0, 1.0)
	var w_info: Dictionary = weapon.get_tier_info()
	return {
		"state": state_label,
		"speed": Vector2(velocity.x, velocity.z).length(),
		"aiming": is_aiming,
		"grounded": is_on_floor(),
		"mouse_captured": _mouse_captured,
		"health": health,
		"max_health": max_health,
		"armor": armor,
		"max_armor": max_armor,
		"bullet_time_pct": (bullet_time_energy / maxf(bullet_time_max, 0.1)) * 100.0,
		"bullet_time_intensity": bt_intensity,
		"is_dead": state == State.DEAD,
		"death_fade": clampf(_death_elapsed / 0.85, 0.0, 1.0) if state == State.DEAD else 0.0,
		"can_respawn": state == State.DEAD and _death_elapsed >= 0.45,
		"cover_state": cover.get_state_name(),
		"shoulder_side": shoulder_side,
		"sniper_scoped": (is_aiming and weapon.is_sniper_selected()),
		"muzzle_obstructed": _muzzle_obstructed,
		"obstruction_point": _obstruction_point,
		"weapon_label": str(w_info["label"]),
		"ammo_text": weapon.get_ammo_text(),
		"reloading": weapon.is_reloading,
		"healing": _heal_anim_timer > 0.0,
		"regen_active": (state != State.DEAD and _time_since_damage >= passive_regen_delay and health < passive_regen_cap),
		"can_grab_meatshield": _nearby_grabbable != null,
		"can_takedown": _nearby_takedown_target != null,
		"in_takedown": state == State.TAKEDOWN,
		"takedown_weapon": str(w_info["label"]),
		"holding_meatshield": state == State.MEATSHIELD and meatshield_enemy != null and is_instance_valid(meatshield_enemy),
		"meatshield_hp": meatshield_enemy.health if (meatshield_enemy != null and is_instance_valid(meatshield_enemy)) else 0.0,
		"meatshield_limbs": meatshield_enemy._dismember.get_severed_count() if (meatshield_enemy != null and is_instance_valid(meatshield_enemy)) else 0,
		"meatshield_choke_pct": meatshield_enemy._choke_progress if (meatshield_enemy != null and is_instance_valid(meatshield_enemy)) else 0.0,
		"medkit_count": medkit_count,
		"armor_plate_count": armor_plate_count,
		"grenade_cooldown": weapon.get_grenade_cooldown(),
		"gun_juice": _gun_juice_intensity,
		"holding_throwable": held_throwable != null and is_instance_valid(held_throwable),
		"held_throw_label": held_throw_label,
		"nearby_throw_label": str(_nearby_throwable.get_meta("throw_label", "PROP")) if (_nearby_throwable != null and is_instance_valid(_nearby_throwable)) else "",
		"out_of_ammo": weapon.get_total_firearm_ammo() <= 0,
		"total_firearm_ammo": weapon.get_total_firearm_ammo(),
		"desperation_prompt": _desperation_banner_timer > 0.0,
	}


func _update_grenade_arc_preview(can_shoot: bool) -> void:
	if _grenade_arc_mesh == null:
		return
	var is_holding_throw: bool = (held_throwable != null and is_instance_valid(held_throwable))
	var show_arc: bool = can_shoot and ((weapon.is_grenade_selected() and is_aiming) or _quick_grenade_aiming or (is_holding_throw and is_aiming))
	_grenade_arc_mesh.visible = show_arc
	if not show_arc:
		_throw_lock_target = null
		return
	var im := _grenade_arc_mesh.mesh as ImmediateMesh
	if im == null:
		return
	var from_pos: Vector3 = global_position + Vector3(0.0, 1.45, 0.0) + visual_root.global_transform.basis.z * 0.45
	var target_pt: Vector3 = _aim_target_point if _aim_target_point.length_squared() > 0.01 else weapon.get_aim_target_point()
	var throw_vel: Vector3 = _compute_prop_throw_velocity(from_pos, target_pt, held_throw_kind) if is_holding_throw else weapon.compute_grenade_throw_velocity(target_pt, from_pos)
	var pts: PackedVector3Array = weapon.compute_grenade_arc(from_pos, throw_vel)
	var arc_mat := _grenade_arc_mesh.material_override as StandardMaterial3D
	if arc_mat != null:
		arc_mat.albedo_color = Color(1.0, 0.24, 0.20, 0.92) if (is_holding_throw and _throw_lock_target != null) else Color(1.0, 0.72, 0.22, 0.85)
	im.clear_surfaces()
	if pts.size() >= 2:
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for pt in pts:
			im.surface_add_vertex(pt)
		im.surface_end()


func _update_footsteps(delta: float) -> void:
	if not is_on_floor() or state not in [State.LOCOMOTION, State.CROUCH, State.COVER]:
		_footstep_timer = 0.0
		return
	var hs: float = Vector2(velocity.x, velocity.z).length()
	if hs < 0.6:
		_footstep_timer = 0.08
		return
	_footstep_timer -= hs * delta
	if _footstep_timer <= 0.0:
		_footstep_timer = 1.35 if hs > 4.2 else 0.92
		SFXManager.play_3d(get_tree(), "footstep", global_position, -11.0, 0.12)
		if BloodVFX.is_point_in_blood_pool(get_tree(), global_position):
			_bloody_footsteps_left = 8
		elif _bloody_footsteps_left > 0:
			var sc_root: Node = get_tree().current_scene
			if sc_root != null:
				BloodVFX.spawn_bloody_footprint(sc_root, global_position, visual_root.rotation.y, _footstep_left_toggle, float(_bloody_footsteps_left) / 8.0)
			_footstep_left_toggle = not _footstep_left_toggle
			_bloody_footsteps_left -= 1


func _find_nearest_meatshield_target() -> EnemyAI:
	var best: EnemyAI = null
	var best_d2: float = 2.35 * 2.35
	for n in get_tree().get_nodes_in_group("enemies"):
		if n is EnemyAI:
			var e: EnemyAI = n as EnemyAI
			if e.is_meatshield_grabbable():
				var d2: float = global_position.distance_squared_to(e.global_position)
				if d2 <= best_d2:
					best_d2 = d2
					best = e
	return best


func _try_grab_meatshield() -> bool:
	if state in [State.MEATSHIELD, State.RAGDOLL, State.DOWNED_SHOOT, State.RAG2N_RECOVERY, State.DEAD, State.PARKOUR, State.DIVE]:
		return false
	var target: EnemyAI = _find_nearest_meatshield_target()
	if target == null:
		return false
	if state == State.COVER:
		cover.exit_cover()
	drop_held_throwable()
	is_crouching = false
	meatshield_enemy = target
	_choke_sfx_timer = 0.0
	target.enter_meatshield(self)
	state = State.MEATSHIELD
	SFXManager.play_3d(get_tree(), "vault", global_position + Vector3.UP * 1.1, -3.0, 0.08)
	return true


func _update_meatshield(delta: float) -> void:
	if meatshield_enemy == null or not is_instance_valid(meatshield_enemy) or (meatshield_enemy.ai_state != EnemyAI.AIState.MEATSHIELD_HELD and meatshield_enemy.ai_state != EnemyAI.AIState.MEATSHIELD_SNAP):
		meatshield_enemy = null
		_neck_snap_timer = 0.0
		state = State.LOCOMOTION
		return

	if _neck_snap_timer > 0.0:
		_neck_snap_timer -= delta
		var snap_t: float = clampf(1.0 - (_neck_snap_timer / 0.52), 0.0, 1.0)
		meatshield_enemy.update_neck_snap_pose(snap_t)
		if snap_t >= 0.48 and not _neck_snap_cracked:
			_neck_snap_cracked = true
			SFXManager.play_3d(get_tree(), "neck_snap", meatshield_enemy.global_position + Vector3.UP * 1.4, 0.0, 0.04)
			add_camera_shake(0.22)
		if _neck_snap_timer <= 0.0:
			meatshield_enemy.finish_meatshield_neck_snap()
			_grant_takedown_rewards("NECK SNAP", weapon.current_slot)
			meatshield_enemy = null
			_neck_snap_timer = 0.0
			state = State.LOCOMOTION
		return

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var cam_basis: Basis = Basis(Vector3.UP, _cam_yaw)
	var cam_fwd: Vector3 = -cam_basis.z
	var move_dir: Vector3 = _get_camera_move_dir(input_vec)

	if not is_on_floor():
		velocity.y -= gravity * delta
	var horiz_vel: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	horiz_vel = horiz_vel.move_toward(move_dir * 2.2, ground_accel * delta)
	velocity.x = horiz_vel.x
	velocity.z = horiz_vel.z
	_move_and_slide_with_step_up(delta)

	var target_yaw: float = atan2(cam_fwd.x, cam_fwd.z)
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, 1.0 - exp(-12.0 * delta))
	visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, 1.0 - exp(-12.0 * delta))

	if Input.is_action_just_pressed("ragdoll_impulse"):
		var throw_vel: Vector3 = cam_fwd * 13.5 + Vector3(0.0, 2.8, 0.0)
		meatshield_enemy.release_meatshield_throw(throw_vel)
		meatshield_enemy = null
		_throw_anim_timer = 0.34
		SFXManager.play_3d(get_tree(), "throw_whoosh", global_position + Vector3.UP * 1.2, -2.0, 0.05)
		state = State.LOCOMOTION
		return

	if Input.is_action_just_pressed("crouch"):
		_neck_snap_timer = 0.52
		_neck_snap_cracked = false
		meatshield_enemy.start_meatshield_neck_snap()
		return

	var choking: bool = Input.is_action_pressed("meatshield_grab")
	if choking:
		_choke_sfx_timer -= delta
		if _choke_sfx_timer <= 0.0:
			_choke_sfx_timer = 0.32
			SFXManager.play_3d(get_tree(), "choke", global_position + Vector3.UP * 1.3, -3.0, 0.06)

	var vis_fwd: Vector3 = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y)).normalized()
	var vis_right: Vector3 = Vector3(vis_fwd.z, 0.0, -vis_fwd.x)
	var hold_pos: Vector3 = global_position + vis_fwd * 0.44 - vis_right * 0.08
	var choked_out: bool = meatshield_enemy.update_meatshield_pose(delta, hold_pos, visual_root.rotation.y, horiz_vel.length(), choking)
	if choked_out:
		meatshield_enemy.release_meatshield_choked_out()
		meatshield_enemy = null
		state = State.LOCOMOTION


func get_meatshield_arm_world_pos() -> Vector3:
	if _skeleton != null:
		var idx: int = _skeleton.find_bone("DEF-forearm.L")
		if idx != -1:
			return (_skeleton.global_transform * _skeleton.get_bone_global_pose(idx)).origin
	return global_position + Vector3(0.0, 1.32, 0.0) + visual_root.global_transform.basis.z * 0.35


func on_meatshield_exploded(blast_pos: Vector3) -> void:
	meatshield_enemy = null
	if state == State.MEATSHIELD:
		state = State.LOCOMOTION
	add_camera_shake(0.75)
	var away: Vector3 = global_position - blast_pos
	away.y = 0.0
	if away.length_squared() > 0.001:
		velocity += away.normalized() * 3.8
	_stagger_local_dir = visual_root.global_transform.basis.inverse() * (-away.normalized() if away.length_squared() > 0.001 else Vector3.BACK)
	_stagger_duration = 0.40
	_stagger_timer = 0.40


func _apply_meatshield_player_pose(skel: Skeleton3D) -> void:
	if meatshield_enemy == null or not is_instance_valid(meatshield_enemy):
		return
	var vis_b: Basis = visual_root.global_transform.basis.orthonormalized()
	var neck_target: Vector3 = meatshield_enemy.global_position + Vector3(0.0, 1.38, 0.0)
	var head_target: Vector3 = meatshield_enemy.global_position + Vector3(0.0, 1.56, 0.0)
	if meatshield_enemy._skeleton != null:
		var n_idx: int = meatshield_enemy._skeleton.find_bone("DEF-neck")
		if n_idx != -1:
			neck_target = (meatshield_enemy._skeleton.global_transform * meatshield_enemy._skeleton.get_bone_global_pose(n_idx)).origin
		var h_idx: int = meatshield_enemy._skeleton.find_bone("DEF-head")
		if h_idx != -1:
			head_target = (meatshield_enemy._skeleton.global_transform * meatshield_enemy._skeleton.get_bone_global_pose(h_idx)).origin

	if _neck_snap_timer > 0.0:
		var snap_t: float = clampf(1.0 - (_neck_snap_timer / 0.52), 0.0, 1.0)
		var twist_w: float = sin(clampf((snap_t - 0.30) / 0.45, 0.0, 1.0) * PI)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(14.0), deg_to_rad(-18.0 * twist_w), 0.0), 0.85)
		_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(12.0), deg_to_rad(-22.0 * twist_w), 0.0), 0.88)
		skel.force_update_all_bone_transforms()
		var pole_l2: Vector3 = global_position + Vector3(0.0, 1.35, 0.0) - vis_b.x * 0.52 + vis_b.z * 0.15
		var pole_r2: Vector3 = global_position + Vector3(0.0, 1.35, 0.0) + vis_b.x * 0.52 + vis_b.z * 0.15
		TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", head_target - vis_b.x * 0.08, pole_l2, 0.94)
		TwoBoneIK.solve_limb(skel, "DEF-upper_arm.R", "DEF-forearm.R", "DEF-hand.R", head_target + vis_b.x * 0.08, pole_r2, 0.94)
		return

	var choking: bool = Input.is_action_pressed("meatshield_grab")
	_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(10.0), deg_to_rad(-8.0), 0.0), 0.78)
	_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(8.0), deg_to_rad(-8.0), 0.0), 0.80)
	skel.force_update_all_bone_transforms()

	var throat_offset: Vector3 = vis_b.x * (0.06 if choking else 0.02) - vis_b.z * (0.05 if choking else 0.0)
	var pole_l: Vector3 = global_position + Vector3(0.0, 1.25, 0.0) - vis_b.x * 0.48 + vis_b.z * 0.15
	TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", neck_target + throat_offset, pole_l, 0.92)


func add_armor(amount: float) -> void:
	armor = minf(max_armor, armor + amount)


func reset_for_new_level(spawn_pos: Vector3, keep_loadout: bool = false, keep_health: bool = false) -> void:
	var saved_hp: float = clampf(health, 1.0, max_health)
	var saved_armor: float = clampf(armor, 0.0, max_armor)
	var saved_plates: int = armor_plate_count
	if meatshield_enemy != null and is_instance_valid(meatshield_enemy):
		meatshield_enemy.meatshield_holder = null
		meatshield_enemy = null
	_neck_snap_timer = 0.0
	_spawn_transform = Transform3D(Basis.IDENTITY, spawn_pos)
	respawn_player(true)
	if keep_health:
		health = clampf(saved_hp, 1.0, max_health)
		armor = saved_armor
	else:
		armor = 0.0
	armor_plate_count = saved_plates if keep_loadout else 1


func _find_nearest_takedown_target() -> EnemyAI:
	var best: EnemyAI = null
	var best_d2: float = 2.75 * 2.75
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is EnemyAI:
			var en: EnemyAI = e as EnemyAI
			if not en.is_takedown_eligible():
				continue
			var diff: Vector3 = en.global_position - global_position
			if absf(diff.y) > 1.35:
				continue
			var d2: float = Vector2(diff.x, diff.z).length_squared()
			if d2 < best_d2:
				best_d2 = d2
				best = en
	return best


func try_start_takedown(forced_victim: EnemyAI = null) -> bool:
	if state in [State.TAKEDOWN, State.RAGDOLL, State.DOWNED_SHOOT, State.RAG2N_RECOVERY, State.DEAD, State.MEATSHIELD, State.PARKOUR, State.DIVE]:
		return false
	var victim: EnemyAI = forced_victim if forced_victim != null else _find_nearest_takedown_target()
	if victim == null or not is_instance_valid(victim) or not victim.is_takedown_eligible():
		return false

	_release_meatshield_if_held()
	drop_held_throwable()
	if state == State.COVER:
		cover.exit_cover()
	is_crouching = false
	is_aiming = false
	_quick_grenade_aiming = false
	if weapon.is_reloading:
		weapon.cancel_reload()

	_takedown_victim = victim
	_takedown_weapon_slot = weapon.current_slot
	_takedown_timer = 0.0
	_takedown_duration = 1.45 if _takedown_weapon_slot == WeaponComponent.WeaponSlot.PISTOL else 1.55
	_takedown_beat_flags = [false, false, false, false]

	var to_v: Vector3 = victim.global_position - global_position
	to_v.y = 0.0
	if to_v.length_squared() < 0.01:
		to_v = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y))
	_takedown_face_dir = to_v.normalized()
	_takedown_start_pos = global_position
	var desired_v_pos: Vector3 = global_position + _takedown_face_dir * 0.96
	desired_v_pos.y = global_position.y
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 1.0, 0.0), desired_v_pos + Vector3(0.0, 1.0, 0.0), 1)
		q.exclude = [get_rid(), victim.get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"] as Vector3
			desired_v_pos = Vector3(hp.x, global_position.y, hp.z) - _takedown_face_dir * 0.42
	_takedown_victim_pos = desired_v_pos

	state = State.TAKEDOWN
	velocity = Vector3.ZERO
	victim.start_takedown_victim(self, _takedown_weapon_slot)
	SFXManager.play_2d(get_tree(), "takedown_whoosh", -2.5, 0.04)
	if _pose_modifier != null:
		_pose_modifier.active = true
	_travel_anim("Idle")
	return true


func refill_cool_on_kill(is_headshot: bool = false, is_takedown: bool = false) -> void:
	var frac: float = 0.36 if is_takedown else (0.32 if is_headshot else 0.22)
	bullet_time_energy = minf(bullet_time_max, bullet_time_energy + bullet_time_max * frac * cool_kill_refill_mult)


func _grant_takedown_rewards(source_label: String = "TAKEDOWN", weapon_slot_override: int = -1) -> void:
	var before_hp: float = health
	health = minf(max_health, health + 25.0 + takedown_bonus_hp)
	var hp_gained: int = roundi(health - before_hp)
	refill_cool_on_kill(false, true)
	var ammo_res: Dictionary = weapon.grant_takedown_ammo(weapon_slot_override)
	SFXManager.play_2d(get_tree(), "pickup_ammo", -6.0, 0.04)
	takedown_rewarded.emit(source_label, hp_gained, str(ammo_res.get("label", "")))


func _td_ss(t: float, a: float, b: float) -> float:
	var x: float = clampf((t - a) / maxf(b - a, 0.001), 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _td_bell(t: float, c: float, w: float) -> float:
	var d: float = absf(t - c) / maxf(w, 0.001)
	if d >= 1.0:
		return 0.0
	var s: float = 1.0 - d * d
	return s * s


func _update_takedown(delta: float) -> void:
	var unscaled_delta: float = delta / maxf(Engine.time_scale, 0.05)
	_takedown_timer += unscaled_delta
	var t: float = clampf(_takedown_timer / maxf(_takedown_duration, 0.1), 0.0, 1.0)
	var face_yaw: float = atan2(_takedown_face_dir.x, _takedown_face_dir.z)
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, face_yaw, clampf(14.0 * unscaled_delta, 0.0, 1.0))

	# Subtle attacker step-in during approach/strike without altering _takedown_start_pos for camera framing
	var step_w: float = _td_ss(t, 0.02, 0.38) * (1.0 - _td_ss(t, 0.72, 0.98) * 0.35)
	var desired_p_pos: Vector3 = _takedown_start_pos + _takedown_face_dir * (0.18 * step_w)
	global_position = Vector3(
		lerpf(global_position.x, desired_p_pos.x, clampf(14.0 * unscaled_delta, 0.0, 1.0)),
		global_position.y,
		lerpf(global_position.z, desired_p_pos.z, clampf(14.0 * unscaled_delta, 0.0, 1.0))
	)

	if _takedown_victim != null and is_instance_valid(_takedown_victim) and _takedown_victim.ai_state == EnemyAI.AIState.TAKEDOWN_VICTIM:
		_takedown_victim.update_takedown_victim(t, _takedown_victim_pos, atan2(-_takedown_face_dir.x, -_takedown_face_dir.z))

	# Slow-motion climax window around the execution shot
	if t >= 0.44 and t < 0.72:
		_dive_slowmo_timer = 0.08

	match _takedown_weapon_slot:
		WeaponComponent.WeaponSlot.PISTOL:
			if t >= 0.16 and not _takedown_beat_flags[0]:
				_takedown_beat_flags[0] = true
				SFXManager.play_3d(get_tree(), "takedown_impact", _takedown_victim_pos + Vector3(0.0, 1.1, 0.0), -1.0, 0.05)
				add_camera_shake(0.18)
			if t >= 0.54 and not _takedown_beat_flags[1]:
				_takedown_beat_flags[1] = true
				SFXManager.play_3d(get_tree(), "pistol", global_position + Vector3(0.0, 1.3, 0.0), 1.5, 0.03)
				weapon.trigger_muzzle_flash()
				_gun_juice_intensity = 0.90
				_gun_fov_kick = -3.8
				add_camera_shake(0.55)
				if _takedown_victim != null and is_instance_valid(_takedown_victim):
					_takedown_victim.finish_takedown_death(_takedown_face_dir, _takedown_weapon_slot, true, "", 5.5)
				_grant_takedown_rewards("TAKEDOWN", _takedown_weapon_slot)
		WeaponComponent.WeaponSlot.SMG:
			if t >= 0.15 and not _takedown_beat_flags[0]:
				_takedown_beat_flags[0] = true
				SFXManager.play_3d(get_tree(), "takedown_impact", _takedown_victim_pos + Vector3(0.0, 1.0, 0.0), -1.0, 0.05)
				add_camera_shake(0.20)
			for bi in range(3):
				var bt_time: float = 0.28 + float(bi) * 0.085
				if t >= bt_time and not _takedown_beat_flags[bi + 1]:
					_takedown_beat_flags[bi + 1] = true
					SFXManager.play_3d(get_tree(), "smg", global_position + Vector3(0.0, 1.3, 0.0), 1.0, 0.05)
					weapon.trigger_muzzle_flash()
					_gun_juice_intensity = 0.55
					add_camera_shake(0.24)
					if _takedown_victim != null and is_instance_valid(_takedown_victim):
						if bi < 2:
							BloodVFX.spawn_blood_impact(get_tree(), _takedown_victim_pos + Vector3(0.0, 1.15, 0.0), _takedown_face_dir, -_takedown_face_dir, false)
						else:
							_gun_juice_intensity = 0.90
							add_camera_shake(0.52)
							_takedown_victim.finish_takedown_death(_takedown_face_dir, _takedown_weapon_slot, true, "", 7.2)
							_grant_takedown_rewards("TAKEDOWN", _takedown_weapon_slot)
		WeaponComponent.WeaponSlot.SHOTGUN:
			if t >= 0.14 and not _takedown_beat_flags[0]:
				_takedown_beat_flags[0] = true
				SFXManager.play_3d(get_tree(), "shotgun_pump", global_position + Vector3(0.0, 1.2, 0.0), 0.0, 0.04)
			if t >= 0.50 and not _takedown_beat_flags[1]:
				_takedown_beat_flags[1] = true
				SFXManager.play_3d(get_tree(), "shotgun", global_position + Vector3(0.0, 1.2, 0.0), 2.5, 0.03)
				weapon.trigger_muzzle_flash()
				_gun_juice_intensity = 1.0
				_gun_fov_kick = -5.0
				add_camera_shake(0.95)
				if _takedown_victim != null and is_instance_valid(_takedown_victim):
					_takedown_victim.finish_takedown_death(_takedown_face_dir, _takedown_weapon_slot, true, "DEF-upper_arm.R", 16.5)
				_grant_takedown_rewards("TAKEDOWN", _takedown_weapon_slot)
		WeaponComponent.WeaponSlot.UNARMED:
			if t >= 0.20 and not _takedown_beat_flags[0]:
				_takedown_beat_flags[0] = true
				SFXManager.play_3d(get_tree(), "takedown_impact", _takedown_victim_pos + Vector3(0.0, 1.35, 0.0), -0.5, 0.06)
				BloodVFX.spawn_blood_impact(get_tree(), _takedown_victim_pos + Vector3(0.0, 1.35, 0.0), _takedown_face_dir, -_takedown_face_dir, false)
				add_camera_shake(0.24)
			if t >= 0.38 and not _takedown_beat_flags[1]:
				_takedown_beat_flags[1] = true
				SFXManager.play_3d(get_tree(), "flesh_hit", _takedown_victim_pos + Vector3(0.0, 1.15, 0.0), 0.0, 0.06)
				BloodVFX.spawn_blood_impact(get_tree(), _takedown_victim_pos + Vector3(0.0, 1.15, 0.0), _takedown_face_dir, -_takedown_face_dir, false)
				add_camera_shake(0.32)
			if t >= 0.56 and not _takedown_beat_flags[2]:
				_takedown_beat_flags[2] = true
				SFXManager.play_3d(get_tree(), "neck_snap", _takedown_victim_pos + Vector3(0.0, 1.4, 0.0), 1.5, 0.04)
				_gun_juice_intensity = 0.85
				add_camera_shake(0.65)
				if _takedown_victim != null and is_instance_valid(_takedown_victim):
					_takedown_victim.finish_takedown_death(_takedown_face_dir, _takedown_weapon_slot, false, "", 8.5)
				_grant_takedown_rewards("TAKEDOWN", _takedown_weapon_slot)
		WeaponComponent.WeaponSlot.BAT:
			if t >= 0.18 and not _takedown_beat_flags[0]:
				_takedown_beat_flags[0] = true
				SFXManager.play_3d(get_tree(), "takedown_impact", _takedown_victim_pos + Vector3(0.0, 0.65, 0.0), 0.0, 0.05)
				add_camera_shake(0.28)
			if t >= 0.54 and not _takedown_beat_flags[1]:
				_takedown_beat_flags[1] = true
				SFXManager.play_3d(get_tree(), "takedown_impact", _takedown_victim_pos + Vector3(0.0, 1.15, 0.0), 3.0, 0.03)
				_gun_juice_intensity = 1.0
				_gun_fov_kick = -4.5
				add_camera_shake(0.95)
				if _takedown_victim != null and is_instance_valid(_takedown_victim):
					_takedown_victim.finish_takedown_death(_takedown_face_dir, _takedown_weapon_slot, true, "", 15.0)
				_grant_takedown_rewards("TAKEDOWN", _takedown_weapon_slot)
		WeaponComponent.WeaponSlot.KNIFE:
			if t >= 0.22 and not _takedown_beat_flags[0]:
				_takedown_beat_flags[0] = true
				SFXManager.play_3d(get_tree(), "flesh_hit", _takedown_victim_pos + Vector3(0.0, 1.15, 0.0), 0.5, 0.05)
				BloodVFX.spawn_blood_impact(get_tree(), _takedown_victim_pos + Vector3(0.0, 1.15, 0.0), _takedown_face_dir, -_takedown_face_dir, true)
				add_camera_shake(0.28)
			if t >= 0.54 and not _takedown_beat_flags[1]:
				_takedown_beat_flags[1] = true
				SFXManager.play_3d(get_tree(), "flesh_hit", _takedown_victim_pos + Vector3(0.0, 1.45, 0.0), 2.0, 0.04)
				BloodVFX.spawn_gore_explosion(get_tree(), _takedown_victim_pos + Vector3(0.0, 1.45, 0.0), Color(0.75, 0.04, 0.05))
				_gun_juice_intensity = 0.90
				add_camera_shake(0.60)
				if _takedown_victim != null and is_instance_valid(_takedown_victim):
					_takedown_victim.finish_takedown_death(_takedown_face_dir, _takedown_weapon_slot, false, "", 6.2)
				_grant_takedown_rewards("TAKEDOWN", _takedown_weapon_slot)
		_:
			if t >= 0.16 and not _takedown_beat_flags[0]:
				_takedown_beat_flags[0] = true
				SFXManager.play_3d(get_tree(), "takedown_impact", _takedown_victim_pos + Vector3(0.0, 1.4, 0.0), -0.5, 0.04)
				add_camera_shake(0.26)
			if t >= 0.52 and not _takedown_beat_flags[1]:
				_takedown_beat_flags[1] = true
				SFXManager.play_3d(get_tree(), "sniper", global_position + Vector3(0.0, 1.3, 0.0), 2.0, 0.03)
				weapon.trigger_muzzle_flash()
				_gun_juice_intensity = 0.95
				_gun_fov_kick = -4.2
				add_camera_shake(0.75)
				if _takedown_victim != null and is_instance_valid(_takedown_victim):
					_takedown_victim.finish_takedown_death(_takedown_face_dir, _takedown_weapon_slot, true, "", 13.5)
				_grant_takedown_rewards("TAKEDOWN", _takedown_weapon_slot)
			if t >= 0.76 and not _takedown_beat_flags[2]:
				_takedown_beat_flags[2] = true
				SFXManager.play_3d(get_tree(), "bolt_cycle", global_position + Vector3(0.0, 1.3, 0.0), -1.0, 0.03)

	if t >= 1.0:
		_takedown_victim = null
		_cinematic_exit_blend = 1.0
		character_model.position.y = 0.0
		state = State.LOCOMOTION


func _aim_right_arm_at_world_pt(skel: Skeleton3D, target_pt: Vector3, weight: float) -> void:
	if weight <= 0.01:
		return
	skel.force_update_all_bone_transforms()
	var arm_r_idx: int = skel.find_bone("DEF-upper_arm.R")
	if arm_r_idx == -1:
		return
	var p_idx: int = skel.get_bone_parent(arm_r_idx)
	var p_world_basis: Basis = (skel.global_transform * skel.get_bone_global_pose(p_idx)).basis.orthonormalized() if p_idx != -1 else skel.global_transform.basis.orthonormalized()
	var arm_world_xf: Transform3D = skel.global_transform * skel.get_bone_global_pose(arm_r_idx)
	var cur_world_y: Vector3 = arm_world_xf.basis.y.normalized()
	var want_world_dir: Vector3 = (target_pt - arm_world_xf.origin).normalized()
	if want_world_dir.length_squared() > 0.001:
		var q_delta_world: Quaternion = Quaternion(cur_world_y, want_world_dir).normalized()
		var target_world_basis: Basis = (Basis(q_delta_world) * arm_world_xf.basis).orthonormalized()
		var target_local_q: Quaternion = (p_world_basis.inverse() * target_world_basis).get_rotation_quaternion().normalized()
		var cur_q: Quaternion = skel.get_bone_pose_rotation(arm_r_idx)
		skel.set_bone_pose_rotation(arm_r_idx, cur_q.slerp(target_local_q, clampf(weight, 0.0, 1.0)))


func _apply_takedown_pose(skel: Skeleton3D) -> void:
	var t: float = clampf(_takedown_timer / maxf(_takedown_duration, 0.1), 0.0, 1.0)
	var vis_b: Basis = visual_root.global_transform.basis.orthonormalized()
	var fwd: Vector3 = _takedown_face_dir
	var right: Vector3 = Vector3.UP.cross(fwd).normalized()
	if right.length_squared() < 0.01:
		right = vis_b.x
	var v_chest: Vector3 = _takedown_victim_pos + Vector3(0.0, 1.15, 0.0)
	var v_head: Vector3 = _takedown_victim_pos + Vector3(0.0, 1.48, 0.0)
	var exit_fade: float = 1.0 - _td_ss(t, 0.80, 1.0)

	match _takedown_weapon_slot:
		WeaponComponent.WeaponSlot.PISTOL:
			var shove_w: float = _td_bell(t, 0.16, 0.16)
			var stance_w: float = _td_ss(t, 0.04, 0.24) * exit_fade
			var aim_w: float = _td_ss(t, 0.22, 0.40) * exit_fade
			var kick_w: float = _td_bell(t, 0.57, 0.11)
			var v_kneel_head: Vector3 = _takedown_victim_pos + Vector3(0.0, lerpf(1.42, 1.06, _td_ss(t, 0.14, 0.40)), 0.0)
			character_model.position.y = lerpf(0.0, -0.08, stance_w)

			# Athletic lunge stance & forward intimidation lean
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-28.0) * stance_w, 0.0, deg_to_rad(8.0)), 0.86)
			_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(36.0) * stance_w, 0.0, 0.0), 0.86)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(18.0) * stance_w, 0.0, deg_to_rad(-8.0)), 0.86)
			_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(22.0) * stance_w, 0.0, 0.0), 0.86)
			_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(14.0) * stance_w - kick_w * 0.18, deg_to_rad(-16.0) * shove_w + deg_to_rad(10.0) * aim_w, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(18.0) * aim_w - kick_w * 0.22, deg_to_rad(-14.0) * aim_w, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-neck", Vector3(deg_to_rad(14.0) * aim_w, 0.0, 0.0), 0.85)
			_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(12.0) * aim_w - kick_w * 0.12, 0.0, 0.0), 0.85)

			# World-space right arm pointing pistol straight into kneeling victim's forehead
			_aim_right_arm_at_world_pt(skel, v_kneel_head + Vector3(0.0, kick_w * 0.38, 0.0), aim_w * 0.94)
			_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-10.0) - kick_w * 0.45, 0.0, 0.0), aim_w * 0.90)
			_blend_bone_from_rest(skel, "DEF-hand.R", Vector3(-kick_w * 0.55, 0.0, 0.0), aim_w * 0.90)

			# Left hand physical chest shove via TwoBoneIK, then resting in ready guard
			if shove_w > 0.05:
				skel.force_update_all_bone_transforms()
				var shove_pt: Vector3 = v_chest - fwd * 0.16 * (1.0 - shove_w)
				var pole_l: Vector3 = global_position + Vector3(0.0, 1.25, 0.0) - right * 0.45
				TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", shove_pt, pole_l, shove_w * 0.92)
			else:
				_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-28.0) * stance_w, 0.0, deg_to_rad(-64.0)), 0.78)
				_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(-65.0) * stance_w, 0.0, 0.0), 0.78)

		WeaponComponent.WeaponSlot.SMG:
			var knee_w: float = _td_bell(t, 0.14, 0.14)
			var crouch_w: float = _td_ss(t, 0.22, 0.36) * exit_fade
			var burst_w: float = _td_ss(t, 0.24, 0.32) * (1.0 - _td_ss(t, 0.65, 0.95))
			var burst_kick: float = maxf(0.0, sin(maxf(t - 0.26, 0.0) * 38.0)) * 0.24 * burst_w
			character_model.position.y = lerpf(0.0, -0.14, crouch_w)

			# Phase 1: Explosive right-knee strike; Phase 2: Low tactical burst crouch
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(-88.0) * knee_w + deg_to_rad(-32.0) * crouch_w, 0.0, deg_to_rad(-6.0)), 0.90)
			_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(112.0) * knee_w + deg_to_rad(44.0) * crouch_w, 0.0, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-22.0) * crouch_w, 0.0, deg_to_rad(8.0)), 0.85)
			_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(36.0) * crouch_w, 0.0, 0.0), 0.85)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(-16.0) * knee_w + deg_to_rad(14.0) * crouch_w - burst_kick * 0.35, 0.0, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(12.0) * crouch_w - burst_kick * 0.30, 0.0, 0.0), 0.88)

			var sweep_y: float = lerpf(1.05, 1.48, _td_ss(t, 0.28, 0.56))
			var smg_tgt: Vector3 = _takedown_victim_pos + Vector3(0.0, sweep_y + burst_kick * 0.35, 0.0)
			_aim_right_arm_at_world_pt(skel, smg_tgt, maxf(burst_w, crouch_w) * 0.92)
			_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-16.0) - burst_kick * 0.5, 0.0, 0.0), 0.88)

			if knee_w > 0.12:
				skel.force_update_all_bone_transforms()
				var grab_pt: Vector3 = _takedown_victim_pos + Vector3(0.0, 1.32, 0.0) + right * 0.18
				TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", grab_pt, global_position + Vector3(0.0, 1.2, 0.0) - right * 0.4, knee_w * 0.90)
			elif burst_w > 0.05:
				skel.force_update_all_bone_transforms()
				var grip_p: Vector3 = weapon.get_left_hand_grip_world_pos()
				TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", grip_p, global_position + Vector3(0.0, 1.0, 0.0) - right * 0.35, burst_w * 0.88)

		WeaponComponent.WeaponSlot.SHOTGUN:
			var brace_w: float = _td_ss(t, 0.04, 0.24) * exit_fade
			var pump_w: float = _td_bell(t, 0.18, 0.14)
			var thrust_w: float = _td_ss(t, 0.26, 0.46) * exit_fade
			var blast_kick: float = _td_bell(t, 0.55, 0.16)
			character_model.position.y = lerpf(0.0, -0.10, brace_w)

			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-34.0) * brace_w, 0.0, deg_to_rad(10.0)), 0.88)
			_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(44.0) * brace_w, 0.0, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(24.0) * brace_w, 0.0, deg_to_rad(-10.0)), 0.88)
			_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(28.0) * brace_w, 0.0, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(16.0) * thrust_w - blast_kick * 0.48, deg_to_rad(-18.0) * brace_w, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(14.0) * thrust_w - blast_kick * 0.38, 0.0, 0.0), 0.90)

			_aim_right_arm_at_world_pt(skel, v_head + Vector3(0.0, blast_kick * 0.55 - 0.12, 0.0), maxf(thrust_w, brace_w * 0.6) * 0.94)
			_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-14.0) - blast_kick * 0.55, 0.0, 0.0), 0.90)
			if brace_w > 0.05:
				skel.force_update_all_bone_transforms()
				var sg_grip: Vector3 = weapon.get_left_hand_grip_world_pos() - fwd * (0.14 * pump_w)
				TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", sg_grip, global_position + Vector3(0.0, 1.05, 0.0) - right * 0.42, brace_w * 0.90)

		_:
			var swing_bell: float = _td_bell(t, 0.16, 0.16)
			var swing_yaw: float = lerpf(-0.75, 0.72, _td_ss(t, 0.04, 0.24)) * swing_bell
			var aim_w2: float = _td_ss(t, 0.28, 0.46) * exit_fade
			var snp_kick: float = _td_bell(t, 0.56, 0.13)
			var bolt_w: float = _td_bell(t, 0.80, 0.12)
			character_model.position.y = lerpf(0.0, -0.07, _td_ss(t, 0.05, 0.25) * exit_fade)

			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-24.0) * exit_fade, 0.0, deg_to_rad(8.0)), 0.85)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(20.0) * exit_fade, 0.0, deg_to_rad(-8.0)), 0.85)
			_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(10.0) * aim_w2, swing_yaw * 0.5, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(12.0) * aim_w2 - snp_kick * 0.42, swing_yaw * 0.8, 0.0), 0.90)

			if swing_bell > 0.18:
				_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-76.0), deg_to_rad(-38.0) + swing_yaw * 0.6, deg_to_rad(24.0)), swing_bell * 0.92)
				_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-65.0), 0.0, 0.0), swing_bell * 0.90)
			else:
				_aim_right_arm_at_world_pt(skel, v_head + Vector3(0.0, snp_kick * 0.45, 0.0), aim_w2 * 0.94)
				_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-14.0) - snp_kick * 0.45 - bolt_w * 0.72, bolt_w * 0.35, 0.0), 0.90)
			if aim_w2 > 0.08:
				skel.force_update_all_bone_transforms()
				TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", weapon.get_left_hand_grip_world_pos(), global_position + Vector3(0.0, 1.05, 0.0) - right * 0.4, aim_w2 * 0.88)
		WeaponComponent.WeaponSlot.UNARMED:
			var j1: float = _td_bell(t, 0.20, 0.14)
			var j2: float = _td_bell(t, 0.38, 0.14)
			var elbow_slam: float = _td_bell(t, 0.56, 0.16)
			var stance_u: float = _td_ss(t, 0.04, 0.22) * exit_fade
			character_model.position.y = lerpf(0.0, -0.10, stance_u)
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-28.0) * stance_u, 0.0, deg_to_rad(8.0)), 0.86)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(22.0) * stance_u, 0.0, deg_to_rad(-8.0)), 0.86)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(14.0) * stance_u, deg_to_rad(-22.0) * j1 + deg_to_rad(26.0) * j2 - deg_to_rad(42.0) * elbow_slam, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-86.0) * j1 - deg_to_rad(40.0) * stance_u, 0.0, deg_to_rad(-28.0)), 0.88)
			_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(-24.0) * j1 - deg_to_rad(75.0) * stance_u, 0.0, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-88.0) * maxf(j2, elbow_slam) - deg_to_rad(38.0) * stance_u, deg_to_rad(24.0) * elbow_slam, deg_to_rad(26.0)), 0.92)
			_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-18.0) * j2 - deg_to_rad(95.0) * elbow_slam, 0.0, 0.0), 0.92)
		WeaponComponent.WeaponSlot.BAT:
			var sweep_w: float = _td_bell(t, 0.18, 0.16)
			var windup_w: float = _td_ss(t, 0.28, 0.46) * (1.0 - _td_ss(t, 0.52, 0.66))
			var swing_w: float = _td_bell(t, 0.56, 0.16)
			var stance_b: float = _td_ss(t, 0.04, 0.22) * exit_fade
			character_model.position.y = lerpf(0.0, -0.10, stance_b)
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-30.0) * stance_b, 0.0, deg_to_rad(10.0)), 0.86)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(24.0) * stance_b, 0.0, deg_to_rad(-10.0)), 0.86)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(16.0) * stance_b, deg_to_rad(-48.0) * windup_w + deg_to_rad(58.0) * swing_w + deg_to_rad(24.0) * sweep_w, 0.0), 0.92)
			_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-84.0) * maxf(windup_w, swing_w) - deg_to_rad(52.0) * sweep_w, deg_to_rad(-36.0) * windup_w + deg_to_rad(42.0) * swing_w, deg_to_rad(26.0)), 0.92)
			_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-48.0) * windup_w - deg_to_rad(14.0) * swing_w, 0.0, 0.0), 0.92)
			skel.force_update_all_bone_transforms()
			TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", weapon.get_left_hand_grip_world_pos(), global_position + Vector3(0.0, 1.05, 0.0) - right * 0.4, stance_b * 0.90)
		WeaponComponent.WeaponSlot.KNIFE:
			var stab_w: float = _td_bell(t, 0.22, 0.16)
			var rip_w: float = _td_bell(t, 0.55, 0.16)
			var stance_k: float = _td_ss(t, 0.04, 0.22) * exit_fade
			character_model.position.y = lerpf(0.0, -0.09, stance_k)
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-28.0) * stance_k, 0.0, deg_to_rad(8.0)), 0.86)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(18.0) * stance_k, deg_to_rad(-22.0) * stab_w + deg_to_rad(32.0) * rip_w, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-84.0) * maxf(stab_w, rip_w) - deg_to_rad(36.0) * stance_k, deg_to_rad(-26.0) * rip_w, deg_to_rad(20.0)), 0.92)
			_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-34.0) * stance_k, 0.0, 0.0), 0.90)
			skel.force_update_all_bone_transforms()
			TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", v_head - fwd * 0.12, global_position + Vector3(0.0, 1.25, 0.0) - right * 0.4, stance_k * 0.88)


func _update_takedown_camera(unscaled_delta: float) -> void:
	if camera == null:
		return
	camera.top_level = true
	var t: float = clampf(_takedown_timer / maxf(_takedown_duration, 0.1), 0.0, 1.0)
	var fwd: Vector3 = _takedown_face_dir
	var right: Vector3 = Vector3.UP.cross(fwd).normalized()
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	var mid: Vector3 = _takedown_start_pos.lerp(_takedown_victim_pos, 0.55) + Vector3(0.0, 1.05, 0.0)

	var desired_pos: Vector3
	var look_pt: Vector3
	var desired_fov: float = 42.0
	var roll_rad: float = 0.0

	match _takedown_weapon_slot:
		WeaponComponent.WeaponSlot.PISTOL:
			# Badass low-angle upward hero zoom across pistol & kneeling victim's head
			var orbit: float = lerpf(0.95, 0.42, clampf(t / 0.54, 0.0, 1.0))
			desired_pos = _takedown_victim_pos + right * 1.35 + fwd * orbit + Vector3(0.0, 0.48, 0.0)
			look_pt = _takedown_start_pos.lerp(_takedown_victim_pos, 0.68) + Vector3(0.0, 1.24, 0.0)
			desired_fov = lerpf(48.0, 36.0, clampf(t / 0.54, 0.0, 1.0))
			roll_rad = deg_to_rad(-5.0)
		WeaponComponent.WeaponSlot.SMG:
			var sweep: float = lerpf(-0.65, 0.85, t)
			desired_pos = mid - right * 1.65 + fwd * sweep + Vector3(0.0, 0.18, 0.0)
			look_pt = mid + Vector3(0.0, 0.15, 0.0)
			desired_fov = 42.0
			roll_rad = deg_to_rad(3.5)
		WeaponComponent.WeaponSlot.SHOTGUN:
			desired_pos = _takedown_victim_pos + right * 1.10 + fwd * 1.45 + Vector3(0.0, 0.58, 0.0)
			look_pt = mid + Vector3(0.0, 0.12, 0.0)
			desired_fov = lerpf(46.0, 34.0, clampf(t / 0.50, 0.0, 1.0))
			roll_rad = deg_to_rad(4.5)
		WeaponComponent.WeaponSlot.UNARMED:
			var orb_u: float = lerpf(-0.55, 0.65, t)
			desired_pos = mid - right * 1.55 + fwd * orb_u + Vector3(0.0, 0.22, 0.0)
			look_pt = mid + Vector3(0.0, 0.16, 0.0)
			desired_fov = 40.0
			roll_rad = deg_to_rad(-3.0)
		WeaponComponent.WeaponSlot.BAT:
			desired_pos = _takedown_victim_pos + right * 1.38 + fwd * 0.85 + Vector3(0.0, 0.48, 0.0)
			look_pt = _takedown_victim_pos + Vector3(0.0, 1.05, 0.0)
			desired_fov = lerpf(46.0, 35.0, clampf(t / 0.54, 0.0, 1.0))
			roll_rad = deg_to_rad(-4.5)
		WeaponComponent.WeaponSlot.KNIFE:
			desired_pos = mid + right * 1.18 + fwd * 0.42 + Vector3(0.0, 0.28, 0.0)
			look_pt = _takedown_victim_pos + Vector3(0.0, 1.28, 0.0)
			desired_fov = 35.0
			roll_rad = deg_to_rad(3.5)
		_:
			desired_pos = mid + right * 1.55 - fwd * 0.75 + Vector3(0.0, 0.25, 0.0)
			look_pt = _takedown_victim_pos + Vector3(0.0, 1.25, 0.0)
			desired_fov = 35.0
			roll_rad = deg_to_rad(-3.5)

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space != null:
		var cq := PhysicsRayQueryParameters3D.create(mid, desired_pos, 1)
		cq.exclude = [get_rid()]
		var chit: Dictionary = space.intersect_ray(cq)
		if not chit.is_empty():
			var hp: Vector3 = chit["position"] as Vector3
			desired_pos = mid.lerp(hp, 0.82)

	var cam_dir: Vector3 = (look_pt - desired_pos).normalized()
	if cam_dir.length_squared() < 0.01:
		cam_dir = -fwd
	var target_xf := Transform3D(Basis.looking_at(cam_dir, Vector3.UP).rotated(cam_dir, roll_rad), desired_pos)
	if t < 0.05:
		_cinematic_cam_xform = camera.global_transform
		_cinematic_cam_fov = camera.fov
	var smooth_t: float = 1.0 - exp(-10.0 * unscaled_delta)
	_cinematic_cam_xform = _cinematic_cam_xform.interpolate_with(target_xf, smooth_t)
	_cinematic_cam_fov = lerpf(_cinematic_cam_fov, desired_fov, smooth_t)
	camera.global_transform = _cinematic_cam_xform
	camera.fov = _cinematic_cam_fov


func _find_nearest_throwable(max_dist: float = 2.8) -> RigidBody3D:
	var best: RigidBody3D = null
	var best_score: float = 9999.0
	var cam_fwd: Vector3 = -camera.global_transform.basis.z if camera != null else Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y))
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() > 0.01 else Vector3.FORWARD

	for group_name in ["throwables", "physics_props"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not (node is RigidBody3D):
				continue
			var rb: RigidBody3D = node as RigidBody3D
			if not is_instance_valid(rb) or rb == held_throwable:
				continue
			if not bool(rb.get_meta("grabbable", true)):
				continue
			if rb.mass > 18.0:
				continue
			var diff: Vector3 = rb.global_position - global_position
			if absf(diff.y) > 1.9:
				continue
			var d: float = diff.length()
			if d > max_dist:
				continue
			var dir_xz: Vector3 = Vector3(diff.x, 0.0, diff.z).normalized() if d > 0.05 else cam_fwd
			var view_bonus: float = dir_xz.dot(cam_fwd) * 0.65
			var type_bonus: float = 0.85 if rb.is_in_group("throwables") else 0.0
			var score: float = d - view_bonus - type_bonus
			if score < best_score:
				best_score = score
				best = rb
	return best


func grab_throwable(forced_rb: RigidBody3D = null) -> bool:
	if held_throwable != null and is_instance_valid(held_throwable):
		return false
	var rb: RigidBody3D = forced_rb if (forced_rb != null and is_instance_valid(forced_rb)) else _find_nearest_throwable(2.8)
	if rb == null:
		return false
	held_throwable = rb
	held_throw_kind = int(rb.get_meta("throw_kind", ThrowableProp.Kind.PROP))
	held_throw_label = str(rb.get_meta("throw_label", "OFFICE PROP"))
	rb.freeze = true
	rb.collision_layer = 0
	rb.collision_mask = 0
	weapon.set_weapon_mesh_hidden(true)
	_throw_anim_timer = 0.14
	SFXManager.play_2d(get_tree(), "pickup_weapon", -4.0, 0.08)
	return true


func drop_held_throwable() -> void:
	if held_throwable != null and is_instance_valid(held_throwable):
		held_throwable.freeze = false
		held_throwable.collision_layer = 16 if held_throw_kind != ThrowableProp.Kind.PROP else 8
		held_throwable.collision_mask = (1 | 4 | 16) if held_throw_kind != ThrowableProp.Kind.PROP else (1 | 8)
		held_throwable.linear_velocity = Vector3(0.0, 0.5, 0.0)
	held_throwable = null
	held_throw_label = ""
	_throw_lock_target = null
	weapon.set_weapon_mesh_hidden(false)


func _update_held_throwable_transform(delta: float) -> void:
	if held_throwable == null or not is_instance_valid(held_throwable):
		if held_throwable != null:
			held_throwable = null
			held_throw_label = ""
			weapon.set_weapon_mesh_hidden(false)
		return
	var target_pos: Vector3 = global_position + Vector3(0.0, 1.28, 0.0)
	var vis_b: Basis = visual_root.global_transform.basis.orthonormalized()
	if _skeleton != null:
		var h_idx: int = _skeleton.find_bone("DEF-hand.R")
		if h_idx != -1:
			target_pos = _skeleton.global_transform * _skeleton.get_bone_global_pose(h_idx).origin
	target_pos += vis_b.z * 0.18 + vis_b.x * 0.10 + Vector3(0.0, 0.08, 0.0)
	held_throwable.global_position = held_throwable.global_position.lerp(target_pos, 1.0 - exp(-28.0 * delta))
	held_throwable.global_rotation = Vector3(0.25 if is_aiming else 0.0, visual_root.rotation.y, 0.0)


func _find_throw_assist_target(from_pos: Vector3, aim_dir: Vector3) -> EnemyAI:
	var best: EnemyAI = null
	var best_dot: float = 0.92
	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is EnemyAI):
			continue
		var en: EnemyAI = node as EnemyAI
		if en.ai_state in [EnemyAI.AIState.DEAD, EnemyAI.AIState.WRITHING_DOWNED, EnemyAI.AIState.MEATSHIELD_HELD, EnemyAI.AIState.TAKEDOWN_VICTIM]:
			continue
		var to_e: Vector3 = (en.global_position + Vector3(0.0, 1.15, 0.0)) - from_pos
		var dist: float = to_e.length()
		if dist < 0.5 or dist > 26.0:
			continue
		var d_dot: float = aim_dir.dot(to_e / dist)
		if d_dot > best_dot:
			best_dot = d_dot
			best = en
	return best


func _compute_prop_throw_velocity(from_pos: Vector3, target_pt: Vector3, kind: int) -> Vector3:
	var dir: Vector3 = (target_pt - from_pos).normalized()
	_throw_lock_target = _find_throw_assist_target(from_pos, dir)
	if _throw_lock_target != null:
		var lock_pt: Vector3 = _throw_lock_target.global_position + Vector3(0.0, 1.15, 0.0)
		dir = (lock_pt - from_pos).normalized()
	var spd: float = 19.5
	var lift: float = 2.2
	if held_throwable != null and is_instance_valid(held_throwable) and held_throwable.has_meta("throw_speed"):
		spd = float(held_throwable.get_meta("throw_speed", 24.0))
		lift = 1.15
	elif kind == ThrowableProp.Kind.KNIFE:
		spd = 30.0
		lift = 0.85
	elif kind == ThrowableProp.Kind.BAT:
		spd = 24.0
		lift = 1.45
	elif kind == ThrowableProp.Kind.EMPTY_MAG:
		spd = 23.0
		lift = 1.15
	elif kind == ThrowableProp.Kind.BOTTLE:
		spd = 26.5
		lift = 1.25
	return dir * (spd * throw_speed_multiplier) + Vector3(0.0, lift, 0.0)


func try_sit_on(seat: Node3D) -> bool:
	if seat == null or not is_instance_valid(seat) or state in [State.DEAD, State.RAGDOLL, State.RAG2N_RECOVERY, State.TAKEDOWN, State.MEATSHIELD]:
		return false
	if state == State.COVER:
		cover.exit_cover()
	if parkour.is_active():
		parkour.parkour_state = ParkourComponent.ParkourState.NONE
		collision_mask = 1
	is_crouching = false
	drop_held_throwable()
	var xf: Transform3D = seat.get_seat_world_transform() if seat.has_method("get_seat_world_transform") else seat.global_transform
	_seat_anchor_pos = xf.origin
	_seat_anchor_yaw = atan2(xf.basis.z.x, xf.basis.z.z)
	seated_furniture = seat
	global_position = _seat_anchor_pos
	velocity = Vector3.ZERO
	visual_root.rotation.y = _seat_anchor_yaw
	state = State.SEATED
	SFXManager.play_2d(get_tree(), "footstep", -4.0, 0.05)
	return true


func stand_up_from_seat() -> void:
	if state != State.SEATED:
		return
	var fwd: Vector3 = Vector3(sin(_seat_anchor_yaw), 0.0, cos(_seat_anchor_yaw)).normalized()
	if seated_furniture != null and is_instance_valid(seated_furniture):
		global_position = seated_furniture.global_position + fwd * 0.72 + Vector3(0.0, 0.06, 0.0)
	seated_furniture = null
	character_model.position.y = 0.0
	velocity = Vector3.ZERO
	state = State.LOCOMOTION


func on_seat_destroyed(seat: Node3D) -> void:
	if seated_furniture == seat:
		stand_up_from_seat()


var _smoke_sil_active: bool = false
var _smoke_sil_mat: ShaderMaterial = null


func set_smoke_silhouette_active(enabled: bool) -> void:
	var want: bool = enabled and state != State.DEAD
	if want == _smoke_sil_active:
		return
	_smoke_sil_active = want
	if want and _smoke_sil_mat == null:
		_smoke_sil_mat = NightclubArenaBuilder.get_smoke_silhouette_overlay_material(Color(0.45, 0.94, 1.0, 0.24))
	if character_model != null:
		for ch in character_model.find_children("", "MeshInstance3D", true, false):
			(ch as MeshInstance3D).material_overlay = _smoke_sil_mat if want else null


func throw_held_object() -> bool:
	if held_throwable == null or not is_instance_valid(held_throwable):
		return false
	var rb: RigidBody3D = held_throwable
	var kind: int = held_throw_kind
	held_throwable = null
	held_throw_label = ""
	weapon.set_weapon_mesh_hidden(false)

	var from_pos: Vector3 = global_position + Vector3(0.0, 1.45, 0.0) + visual_root.global_transform.basis.z * 0.55
	rb.global_position = from_pos
	var target_pt: Vector3 = _aim_target_point if _aim_target_point.length_squared() > 0.01 else weapon.get_aim_target_point()
	var throw_vel: Vector3 = _compute_prop_throw_velocity(from_pos, target_pt, kind)
	ThrowableProp.launch_thrown_body(rb, kind, throw_vel, self, false)
	_throw_lock_target = null
	_throw_anim_timer = 0.34
	add_camera_shake(0.14)
	SFXManager.play_2d(get_tree(), "takedown_whoosh", -2.5, 0.08)
	return true


func try_throw_empty_mag() -> bool:
	if _empty_mag_throw_cd > 0.0:
		return false
	_empty_mag_throw_cd = 1.35
	var from_pos: Vector3 = global_position + Vector3(0.0, 1.42, 0.0) + visual_root.global_transform.basis.z * 0.50
	var target_pt: Vector3 = _aim_target_point if _aim_target_point.length_squared() > 0.01 else weapon.get_aim_target_point()
	var throw_vel: Vector3 = _compute_prop_throw_velocity(from_pos, target_pt, ThrowableProp.Kind.EMPTY_MAG)
	var parent_node: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	ThrowableProp.spawn_empty_mag_projectile(parent_node, from_pos, throw_vel, self)
	_throw_lock_target = null
	_throw_anim_timer = 0.28
	add_camera_shake(0.12)
	SFXManager.play_2d(get_tree(), "takedown_whoosh", -3.0, 0.10)
	return true


func on_throwable_knockdown_hit(_enemy: EnemyAI, _kind: int) -> void:
	_hitstop_timer = 0.045
	add_camera_shake(0.22)
	if weapon.get_total_firearm_ammo() <= 0:
		_dive_slowmo_timer = maxf(_dive_slowmo_timer, 0.65)
		_desperation_banner_timer = 2.0
