class_name ParkourComponent
extends Node
## Handles ledge detection, ledge hang & shimmy, mantle pull-up, and low-obstacle vaulting.

enum ParkourState {
	NONE,
	LEDGE_HANG,
	MANTLE,
	VAULT,
}

@export var shimmy_speed: float = 1.85
@export var mantle_duration: float = 0.46
@export var vault_duration: float = 0.44
@export var regrab_cooldown_duration: float = 0.45

var parkour_state: ParkourState = ParkourState.NONE

var _player: CharacterBody3D
var _visual_root: Node3D
var _ledge_wall_ray: RayCast3D
var _vault_low_ray: RayCast3D
var _vault_high_ray: RayCast3D

var _regrab_cooldown: float = 0.0
var _ledge_normal: Vector3 = Vector3.FORWARD
var _ledge_top_pos: Vector3 = Vector3.ZERO
var _target_hang_pos: Vector3 = Vector3.ZERO
var _target_hang_yaw: float = 0.0
var _hang_blend: float = 0.0
var _wall_feet_supported: bool = false
var _shimmy_phase: float = 0.0
var _shimmy_moving: float = 0.0

var _arc_elapsed: float = 0.0
var _arc_duration: float = 0.4
var _arc_start: Vector3 = Vector3.ZERO
var _arc_mid: Vector3 = Vector3.ZERO
var _arc_end: Vector3 = Vector3.ZERO
var _arc_exit_vel: Vector3 = Vector3.ZERO
var _saved_collision_mask: int = 1
var _vault_hand_pos: Vector3 = Vector3.ZERO
var _vault_forward: Vector3 = Vector3.FORWARD


func setup(player: CharacterBody3D, visual_root: Node3D) -> void:
	_player = player
	_visual_root = visual_root
	_ledge_wall_ray = _visual_root.get_node_or_null("LedgeWallRay") as RayCast3D
	_vault_low_ray = _visual_root.get_node_or_null("VaultLowRay") as RayCast3D
	_vault_high_ray = _visual_root.get_node_or_null("VaultHighRay") as RayCast3D


func is_active() -> bool:
	return parkour_state != ParkourState.NONE


func get_state_name() -> String:
	match parkour_state:
		ParkourState.LEDGE_HANG:
			return "LEDGE_HANG"
		ParkourState.MANTLE:
			return "MANTLE"
		ParkourState.VAULT:
			return "VAULT"
		_:
			return "NONE"


func tick_cooldown(delta: float) -> void:
	if _regrab_cooldown > 0.0:
		_regrab_cooldown = maxf(0.0, _regrab_cooldown - delta)


func try_ledge_grab() -> bool:
	if parkour_state != ParkourState.NONE or _regrab_cooldown > 0.0:
		return false
	if _player == null or _ledge_wall_ray == null:
		return false
	if _player.is_on_floor() or _player.velocity.y > 2.4:
		return false

	_ledge_wall_ray.force_raycast_update()
	if not _ledge_wall_ray.is_colliding():
		return false

	var wall_normal := _ledge_wall_ray.get_collision_normal()
	if absf(wall_normal.y) > 0.25:
		return false

	var wall_hit := _ledge_wall_ray.get_collision_point()
	var horiz_normal := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()
	if horiz_normal.length_squared() < 0.1:
		return false

	var top_hit := _query_ledge_top(wall_hit, horiz_normal)
	if top_hit.is_empty():
		return false

	var top_pos: Vector3 = top_hit["position"]
	var top_normal: Vector3 = top_hit["normal"]
	if top_normal.y < 0.72:
		return false

	var rel_h := top_pos.y - _player.global_position.y
	if rel_h < 1.15 or rel_h > 2.20:
		return false

	if not _has_headroom(top_pos, horiz_normal):
		return false

	_ledge_normal = horiz_normal
	_ledge_top_pos = Vector3(wall_hit.x, top_pos.y, wall_hit.z)
	parkour_state = ParkourState.LEDGE_HANG
	_player.velocity = Vector3.ZERO
	_target_hang_pos = _ledge_top_pos + _ledge_normal * 0.32 + Vector3(0.0, -1.66, 0.0)
	_target_hang_yaw = atan2(-_ledge_normal.x, -_ledge_normal.z)
	_hang_blend = 0.0
	return true


func try_vault(move_dir: Vector3) -> bool:
	if parkour_state != ParkourState.NONE or _player == null:
		return false
	if _vault_low_ray == null or _vault_high_ray == null:
		return false
	if move_dir.length_squared() < 0.05:
		return false

	_vault_low_ray.force_raycast_update()
	_vault_high_ray.force_raycast_update()

	if not _vault_low_ray.is_colliding() or _vault_high_ray.is_colliding():
		return false

	var wall_normal := _vault_low_ray.get_collision_normal()
	if absf(wall_normal.y) > 0.25:
		return false

	var horiz_normal := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()
	if move_dir.normalized().dot(-horiz_normal) < 0.45:
		return false

	var wall_hit := _vault_low_ray.get_collision_point()
	var space := _player.get_world_3d().direct_space_state
	if space == null:
		return false

	# Find top of vault obstacle.
	var top_probe := Vector3(wall_hit.x, _player.global_position.y + 1.55, wall_hit.z) - horiz_normal * 0.22
	var top_query := PhysicsRayQueryParameters3D.create(top_probe, top_probe + Vector3(0.0, -1.5, 0.0), 1)
	top_query.exclude = [_player.get_rid()]
	var top_hit := space.intersect_ray(top_query)
	if top_hit.is_empty():
		return false

	var top_y: float = (top_hit["position"] as Vector3).y
	var obs_height := top_y - _player.global_position.y
	if obs_height < 0.45 or obs_height > 1.30:
		return false

	# Check landing zone on the far side of the obstacle.
	var forward := -horiz_normal
	var far_probe := Vector3(wall_hit.x, top_y + 0.65, wall_hit.z) + forward * 1.25
	var far_query := PhysicsRayQueryParameters3D.create(far_probe, far_probe + Vector3(0.0, -3.0, 0.0), 1)
	far_query.exclude = [_player.get_rid()]
	var far_hit := space.intersect_ray(far_query)

	var land_pos := Vector3(far_probe.x, _player.global_position.y, far_probe.z)
	if not far_hit.is_empty():
		land_pos = far_hit["position"]
		# Ensure the obstacle isn't actually a thick platform at the same height.
		if land_pos.y > top_y - 0.18:
			return false

	_visual_root.rotation.y = atan2(forward.x, forward.z)
	_vault_forward = forward
	_vault_hand_pos = Vector3(wall_hit.x, top_y + 0.03, wall_hit.z) + forward * 0.20
	_arc_start = _player.global_position
	_arc_mid = Vector3(wall_hit.x, top_y + 0.16, wall_hit.z) + forward * 0.42
	_arc_end = land_pos + Vector3(0.0, 0.04, 0.0)
	_arc_exit_vel = forward * 5.4
	_arc_elapsed = 0.0
	_arc_duration = vault_duration
	SFXManager.play_3d(_player.get_tree(), "vault", _player.global_position + Vector3.UP * 0.8, -5.0, 0.08)
	_begin_parkour_arc(ParkourState.VAULT)
	return true


func update_parkour(delta: float, input_vec: Vector2) -> void:
	match parkour_state:
		ParkourState.LEDGE_HANG:
			_update_ledge_hang(delta, input_vec)
		ParkourState.MANTLE, ParkourState.VAULT:
			_update_arc(delta)


func _update_ledge_hang(delta: float, input_vec: Vector2) -> void:
	_player.velocity = Vector3.ZERO
	_hang_blend = move_toward(_hang_blend, 1.0, 8.0 * delta)
	_player.global_position = _player.global_position.lerp(_target_hang_pos, 1.0 - exp(-18.0 * delta))
	_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, _target_hang_yaw, 1.0 - exp(-16.0 * delta))
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, 0.0, 1.0 - exp(-14.0 * delta))

	var space_f: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	if space_f != null:
		var foot_origin: Vector3 = _player.global_position + Vector3(0.0, 0.55, 0.0)
		var fq := PhysicsRayQueryParameters3D.create(foot_origin, foot_origin - _ledge_normal * 0.80, 1)
		fq.exclude = [_player.get_rid()]
		_wall_feet_supported = not space_f.intersect_ray(fq).is_empty()

	if Input.is_action_just_pressed("crouch"):
		_drop_from_ledge()
		return

	if Input.is_action_just_pressed("jump"):
		_start_mantle()
		return

	var strafe := input_vec.x
	_shimmy_moving = absf(strafe)
	if _shimmy_moving > 0.1:
		var tangent := Vector3.UP.cross(_ledge_normal).normalized()
		var step := tangent * strafe * shimmy_speed * delta
		var probe_origin := _ledge_top_pos + step + _ledge_normal * 0.65 + Vector3(0.0, -0.18, 0.0)

		var space := _player.get_world_3d().direct_space_state
		if space != null:
			var wall_q := PhysicsRayQueryParameters3D.create(probe_origin, probe_origin - _ledge_normal * 1.15, 1)
			wall_q.exclude = [_player.get_rid()]
			var wall_hit := space.intersect_ray(wall_q)
			if not wall_hit.is_empty():
				var new_norm := wall_hit["normal"] as Vector3
				if absf(new_norm.y) < 0.25:
					var h_norm := Vector3(new_norm.x, 0.0, new_norm.z).normalized()
					var top_hit := _query_ledge_top(wall_hit["position"], h_norm)
					if not top_hit.is_empty() and (top_hit["normal"] as Vector3).y > 0.72:
						var new_top := Vector3((wall_hit["position"] as Vector3).x, (top_hit["position"] as Vector3).y, (wall_hit["position"] as Vector3).z)
						if absf(new_top.y - _ledge_top_pos.y) < 0.35:
							_ledge_normal = _ledge_normal.slerp(h_norm, clampf(12.0 * delta, 0.0, 1.0)).normalized()
							_ledge_top_pos = new_top
							_target_hang_pos = _ledge_top_pos + _ledge_normal * 0.32 + Vector3(0.0, -1.66, 0.0)
							_target_hang_yaw = atan2(-_ledge_normal.x, -_ledge_normal.z)
							_shimmy_phase += delta * 7.5
	else:
		_shimmy_phase = 0.0


func _drop_from_ledge() -> void:
	parkour_state = ParkourState.NONE
	_regrab_cooldown = regrab_cooldown_duration
	_player.velocity = _ledge_normal * 1.1 + Vector3(0.0, -0.5, 0.0)


func _start_mantle() -> void:
	var forward := -_ledge_normal
	_arc_start = _player.global_position
	_arc_mid = Vector3(_ledge_top_pos.x, _ledge_top_pos.y + 0.22, _ledge_top_pos.z) + _ledge_normal * 0.28
	_arc_end = _ledge_top_pos + forward * 0.55 + Vector3(0.0, 0.04, 0.0)
	_arc_exit_vel = forward * 2.0
	_arc_elapsed = 0.0
	_arc_duration = mantle_duration
	_begin_parkour_arc(ParkourState.MANTLE)


func _begin_parkour_arc(target_state: ParkourState) -> void:
	parkour_state = target_state
	_saved_collision_mask = _player.collision_mask
	_player.collision_mask = 0
	_player.velocity = Vector3.ZERO


func _update_arc(delta: float) -> void:
	_arc_elapsed += delta
	var t := clampf(_arc_elapsed / maxf(_arc_duration, 0.05), 0.0, 1.0)
	var s := t * t * (3.0 - 2.0 * t)
	# Quadratic Bezier curve through start -> mid -> end with smoothstep easing.
	var one_m := 1.0 - s
	var pos := one_m * one_m * _arc_start + 2.0 * one_m * s * _arc_mid + s * s * _arc_end
	_player.global_position = pos
	_player.velocity = Vector3.ZERO

	if t >= 1.0:
		_player.collision_mask = _saved_collision_mask
		_player.velocity = _arc_exit_vel
		parkour_state = ParkourState.NONE
		_regrab_cooldown = 0.22


func _snap_to_ledge(ledge_edge: Vector3, wall_normal: Vector3) -> void:
	_player.global_position = ledge_edge + wall_normal * 0.32 + Vector3(0.0, -1.66, 0.0)
	var forward := -wall_normal
	_visual_root.rotation.y = atan2(forward.x, forward.z)
	_visual_root.rotation.z = 0.0


func _query_ledge_top(wall_hit: Vector3, horiz_normal: Vector3) -> Dictionary:
	var space := _player.get_world_3d().direct_space_state
	if space == null:
		return {}
	var start := wall_hit - horiz_normal * 0.18 + Vector3(0.0, 0.85, 0.0)
	var end := start + Vector3(0.0, -1.25, 0.0)
	var q := PhysicsRayQueryParameters3D.create(start, end, 1)
	q.exclude = [_player.get_rid()]
	return space.intersect_ray(q)


func _has_headroom(top_pos: Vector3, horiz_normal: Vector3) -> bool:
	var space := _player.get_world_3d().direct_space_state
	if space == null:
		return true
	var stand_base := top_pos - horiz_normal * 0.45 + Vector3(0.0, 0.15, 0.0)
	var q := PhysicsRayQueryParameters3D.create(stand_base, stand_base + Vector3(0.0, 1.65, 0.0), 1)
	q.exclude = [_player.get_rid()]
	return space.intersect_ray(q).is_empty()


func apply_pose_overlay(skeleton: Skeleton3D, right_arm_free: bool = false) -> void:
	if skeleton == null:
		return
	if parkour_state == ParkourState.VAULT:
		var t: float = clampf(_arc_elapsed / maxf(_arc_duration, 0.05), 0.0, 1.0)
		var w: float = sin(t * PI)
		_blend_bone_from_rest(skeleton, "DEF-hips", Vector3(deg_to_rad(34.0), 0.0, deg_to_rad(-26.0)), w * 0.92)
		_blend_bone_from_rest(skeleton, "DEF-spine.001", Vector3(deg_to_rad(18.0), deg_to_rad(10.0), 0.0), w * 0.88)
		_blend_bone_from_rest(skeleton, "DEF-spine.002", Vector3(deg_to_rad(16.0), 0.0, 0.0), w * 0.88)
		_blend_bone_from_rest(skeleton, "DEF-head", Vector3(deg_to_rad(-22.0), 0.0, deg_to_rad(14.0)), w * 0.85)
		if t < 0.65:
			var tuck_w: float = clampf(sin((t / 0.65) * PI), 0.0, 1.0) * 0.94
			_blend_bone_from_rest(skeleton, "DEF-thigh.L", Vector3(deg_to_rad(-88.0), 0.0, deg_to_rad(16.0)), tuck_w)
			_blend_bone_from_rest(skeleton, "DEF-thigh.R", Vector3(deg_to_rad(-68.0), 0.0, deg_to_rad(-18.0)), tuck_w)
			_blend_bone_from_rest(skeleton, "DEF-shin.L", Vector3(deg_to_rad(105.0), 0.0, 0.0), tuck_w)
			_blend_bone_from_rest(skeleton, "DEF-shin.R", Vector3(deg_to_rad(90.0), 0.0, 0.0), tuck_w)
		else:
			var land_w: float = clampf(1.0 - (t - 0.65) / 0.35, 0.0, 1.0) * 0.88
			_blend_bone_from_rest(skeleton, "DEF-thigh.L", Vector3(deg_to_rad(-24.0), 0.0, deg_to_rad(6.0)), land_w)
			_blend_bone_from_rest(skeleton, "DEF-thigh.R", Vector3(deg_to_rad(14.0), 0.0, deg_to_rad(-6.0)), land_w)
			_blend_bone_from_rest(skeleton, "DEF-shin.L", Vector3(deg_to_rad(22.0), 0.0, 0.0), land_w)
			_blend_bone_from_rest(skeleton, "DEF-shin.R", Vector3(deg_to_rad(36.0), 0.0, 0.0), land_w)
		if not right_arm_free:
			_blend_bone_from_rest(skeleton, "DEF-upper_arm.R", Vector3(deg_to_rad(-22.0 + t * 48.0), 0.0, deg_to_rad(32.0)), w * 0.85)
			_blend_bone_from_rest(skeleton, "DEF-forearm.R", Vector3(deg_to_rad(56.0), 0.0, 0.0), w * 0.85)
		skeleton.force_update_all_bone_transforms()
		if t >= 0.04 and t <= 0.78:
			var plant_w: float = clampf(sin(((t - 0.04) / 0.74) * PI) * 1.25, 0.0, 1.0)
			var vis_b: Basis = _visual_root.global_transform.basis.orthonormalized()
			var pole_l: Vector3 = _vault_hand_pos - vis_b.x * 0.45 + Vector3.UP * 0.35 - _vault_forward * 0.35
			TwoBoneIK.solve_limb(skeleton, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", _vault_hand_pos, pole_l, plant_w)
		return
	if parkour_state == ParkourState.MANTLE:
		var mt := clampf(_arc_elapsed / maxf(_arc_duration, 0.05), 0.0, 1.0)
		var mw := sin(mt * PI) * 0.70
		_blend_bone_from_rest(skeleton, "DEF-spine.002", Vector3(0.26, 0.0, 0.0), mw)
		_blend_bone_from_rest(skeleton, "DEF-upper_arm.L", Vector3(0.55 - mt * 0.85, 0.0, 0.40), mw)
		_blend_bone_from_rest(skeleton, "DEF-upper_arm.R", Vector3(0.55 - mt * 0.85, 0.0, -0.40), mw)
		_blend_bone_from_rest(skeleton, "DEF-forearm.L", Vector3(0.50, 0.0, 0.0), mw)
		_blend_bone_from_rest(skeleton, "DEF-forearm.R", Vector3(0.50, 0.0, 0.0), mw)
		return
	if parkour_state != ParkourState.LEDGE_HANG:
		return

	var w: float = clampf(_hang_blend, 0.25, 1.0) * 0.92
	var leg_bend: float = 0.55 if _wall_feet_supported else 0.28
	_blend_bone_from_rest(skeleton, "DEF-thigh.L", Vector3(-leg_bend * 0.65, 0.0, 0.04), w * 0.70)
	_blend_bone_from_rest(skeleton, "DEF-thigh.R", Vector3(-leg_bend * 0.65, 0.0, -0.04), w * 0.70)
	_blend_bone_from_rest(skeleton, "DEF-shin.L", Vector3(leg_bend, 0.0, 0.0), w * 0.70)
	_blend_bone_from_rest(skeleton, "DEF-shin.R", Vector3(leg_bend, 0.0, 0.0), w * 0.70)

	var tangent: Vector3 = Vector3.UP.cross(_ledge_normal).normalized()
	var shimmy_l: float = maxf(0.0, sin(_shimmy_phase)) * 0.08 * clampf(_shimmy_moving, 0.0, 1.0)
	var shimmy_r: float = maxf(0.0, -sin(_shimmy_phase)) * 0.08 * clampf(_shimmy_moving, 0.0, 1.0)
	var l_target: Vector3 = _ledge_top_pos - tangent * 0.24 + _ledge_normal * 0.04 + Vector3(0.0, shimmy_l, 0.0)
	var r_target: Vector3 = _ledge_top_pos + tangent * 0.24 + _ledge_normal * 0.04 + Vector3(0.0, shimmy_r, 0.0)
	var l_pole: Vector3 = _player.global_position + Vector3(0.0, 1.35, 0.0) + _ledge_normal * 0.45 - tangent * 0.45
	var r_pole: Vector3 = _player.global_position + Vector3(0.0, 1.35, 0.0) + _ledge_normal * 0.45 + tangent * 0.45

	TwoBoneIK.solve_limb(skeleton, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", l_target, l_pole, w)
	if not right_arm_free:
		TwoBoneIK.solve_limb(skeleton, "DEF-upper_arm.R", "DEF-forearm.R", "DEF-hand.R", r_target, r_pole, w)


func _blend_bone_from_rest(skeleton: Skeleton3D, bone_name: String, euler_rad: Vector3, weight: float) -> void:
	var idx := skeleton.find_bone(bone_name)
	if idx == -1:
		return
	var cur := skeleton.get_bone_pose_rotation(idx)
	var rest_rot := skeleton.get_bone_rest(idx).basis.orthonormalized().get_rotation_quaternion()
	var target := rest_rot * Quaternion.from_euler(euler_rad)
	skeleton.set_bone_pose_rotation(idx, cur.slerp(target, weight))
