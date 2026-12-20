class_name CoverComponent
extends Node
## Shoulder-aware auto-cover system for low barriers and high walls with edge shimmying and aim-peeking.

enum CoverState {
	NONE,
	LOW_COVER,
	HIGH_COVER,
}

@export var cover_shimmy_speed: float = 2.2
@export var wall_offset: float = 0.36
@export var high_peek_offset: float = 0.52
@export var entry_duration: float = 0.18
@export var auto_enter_distance: float = 0.85

var cover_state: CoverState = CoverState.NONE
var cover_normal: Vector3 = Vector3.FORWARD
var cover_point: Vector3 = Vector3.ZERO
var peek_amount: float = 0.0
var at_left_edge: bool = false
var at_right_edge: bool = false
var peek_side: float = 1.0
var facing_side: float = 1.0

var _player: CharacterBody3D
var _visual_root: Node3D
var _shimmy_input: float = 0.0
var _entry_timer: float = 0.0
var _pull_away_timer: float = 0.0
var _cover_blend: float = 0.0


func setup(player: CharacterBody3D, visual_root: Node3D) -> void:
	_player = player
	_visual_root = visual_root


func is_in_cover() -> bool:
	return cover_state != CoverState.NONE


func get_state_name() -> String:
	match cover_state:
		CoverState.LOW_COVER:
			return "LOW"
		CoverState.HIGH_COVER:
			return "HIGH"
		_:
			return "NONE"


func try_auto_enter_cover(move_dir: Vector3, shoulder_side: float = 1.0) -> bool:
	if _player == null or _visual_root == null or move_dir.length_squared() < 0.05:
		return false
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	if space == null:
		return false

	var base_dir: Vector3 = Vector3(move_dir.x, 0.0, move_dir.z).normalized()
	var dirs: Array[Vector3] = [
		base_dir,
		base_dir.rotated(Vector3.UP, deg_to_rad(25.0)),
		base_dir.rotated(Vector3.UP, deg_to_rad(-25.0)),
	]

	var waist_origin: Vector3 = _player.global_position + Vector3(0.0, 0.72, 0.0)
	var chest_origin: Vector3 = _player.global_position + Vector3(0.0, 1.18, 0.0)
	var exclude_rids: Array[RID] = [_player.get_rid()]

	for d in dirs:
		var q := PhysicsRayQueryParameters3D.create(waist_origin, waist_origin + d * auto_enter_distance, 1)
		q.exclude = exclude_rids
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			var cq := PhysicsRayQueryParameters3D.create(chest_origin, chest_origin + d * auto_enter_distance, 1)
			cq.exclude = exclude_rids
			hit = space.intersect_ray(cq)
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		if absf(n.y) > 0.25:
			continue

		var h_norm: Vector3 = Vector3(n.x, 0.0, n.z).normalized()
		if base_dir.dot(-h_norm) < 0.35:
			continue

		var hit_pos: Vector3 = hit["position"]
		var head_origin: Vector3 = _player.global_position + Vector3(0.0, 1.48, 0.0)
		var hq := PhysicsRayQueryParameters3D.create(head_origin, head_origin - h_norm * 1.15, 1)
		hq.exclude = exclude_rids
		var head_hit: Dictionary = space.intersect_ray(hq)

		cover_normal = h_norm
		cover_point = Vector3(hit_pos.x, _player.global_position.y, hit_pos.z)
		cover_state = CoverState.LOW_COVER if head_hit.is_empty() else CoverState.HIGH_COVER
		facing_side = 1.0 if shoulder_side >= 0.0 else -1.0
		peek_side = facing_side
		peek_amount = 0.0
		_shimmy_input = 0.0
		_entry_timer = 0.0
		_pull_away_timer = 0.0
		_cover_blend = 0.0
		return true

	return false


func exit_cover() -> void:
	cover_state = CoverState.NONE
	peek_amount = 0.0
	_shimmy_input = 0.0
	_entry_timer = 0.0
	_pull_away_timer = 0.0
	_cover_blend = 0.0


func update_cover(
	delta: float,
	input_vec: Vector2,
	wants_peek: bool,
	cam_fwd: Vector3,
	move_dir: Vector3 = Vector3.ZERO,
	shoulder_side: float = 1.0
) -> bool:
	if cover_state == CoverState.NONE or _player == null or _visual_root == null:
		return false

	facing_side = 1.0 if shoulder_side >= 0.0 else -1.0
	_entry_timer = minf(_entry_timer + delta, entry_duration)
	_cover_blend = lerpf(_cover_blend, 1.0, 1.0 - exp(-12.0 * delta))

	# Auto-exit when walking/pulling WASD away from the cover wall for >= 0.15s
	if not wants_peek and move_dir.length_squared() > 0.20 and move_dir.normalized().dot(cover_normal) > 0.45:
		_pull_away_timer += delta
		if _pull_away_timer >= 0.15:
			exit_cover()
			return false
	else:
		_pull_away_timer = 0.0

	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var tangent: Vector3 = Vector3.UP.cross(cover_normal).normalized()

	at_right_edge = false
	at_left_edge = false
	if space != null:
		var exclude_rids: Array[RID] = [_player.get_rid()]
		var right_probe: Vector3 = cover_point + tangent * 0.48 + cover_normal * 0.40 + Vector3(0.0, 0.78, 0.0)
		var rq := PhysicsRayQueryParameters3D.create(right_probe, right_probe - cover_normal * 0.90, 1)
		rq.exclude = exclude_rids
		at_right_edge = space.intersect_ray(rq).is_empty()

		var left_probe: Vector3 = cover_point - tangent * 0.48 + cover_normal * 0.40 + Vector3(0.0, 0.78, 0.0)
		var lq := PhysicsRayQueryParameters3D.create(left_probe, left_probe - cover_normal * 0.90, 1)
		lq.exclude = exclude_rids
		at_left_edge = space.intersect_ray(lq).is_empty()

	peek_amount = lerpf(peek_amount, 1.0 if wants_peek else 0.0, 1.0 - exp(-12.0 * delta))

	_shimmy_input = input_vec.x
	if not wants_peek and absf(_shimmy_input) > 0.12 and space != null:
		var move_sign: float = signf(_shimmy_input)
		var blocked_edge: bool = (move_sign > 0.0 and at_right_edge) or (move_sign < 0.0 and at_left_edge)
		if not blocked_edge:
			var step_pos: Vector3 = cover_point + tangent * (_shimmy_input * cover_shimmy_speed * delta)
			var wall_probe: Vector3 = step_pos + cover_normal * 0.55 + Vector3(0.0, 0.78, 0.0)
			var wq := PhysicsRayQueryParameters3D.create(wall_probe, wall_probe - cover_normal * 1.10, 1)
			wq.exclude = [_player.get_rid()]
			var whit: Dictionary = space.intersect_ray(wq)
			if not whit.is_empty():
				var wn: Vector3 = whit["normal"]
				if absf(wn.y) < 0.25:
					cover_normal = cover_normal.slerp(Vector3(wn.x, 0.0, wn.z).normalized(), 1.0 - exp(-14.0 * delta)).normalized()
					var wp: Vector3 = whit["position"]
					cover_point = Vector3(wp.x, _player.global_position.y, wp.z)

	var peek_offset: Vector3 = Vector3.ZERO
	if cover_state == CoverState.HIGH_COVER:
		if at_right_edge and not at_left_edge:
			peek_side = 1.0
		elif at_left_edge and not at_right_edge:
			peek_side = -1.0
		else:
			peek_side = facing_side
		peek_offset = tangent * (peek_side * high_peek_offset * peek_amount)

	var target_xz: Vector3 = cover_point + cover_normal * wall_offset + peek_offset
	var slide_t: float = 1.0 - exp(-15.0 * delta)
	var next_x: float = lerpf(_player.global_position.x, target_xz.x, slide_t)
	var next_z: float = lerpf(_player.global_position.z, target_xz.z, slide_t)
	_player.velocity.x = (next_x - _player.global_position.x) / maxf(delta, 0.001)
	_player.velocity.z = (next_z - _player.global_position.z) / maxf(delta, 0.001)

	if not _player.is_on_floor():
		_player.velocity.y -= 20.0 * delta
	_player.move_and_slide()

	# Orient back/hip against wall normal, angled slightly toward shoulder_side so peek & weapon tuck look grounded.
	var wall_yaw: float = atan2(cover_normal.x, cover_normal.z)
	var cover_stance_yaw: float = wall_yaw + deg_to_rad(36.0 * facing_side)
	var aim_yaw: float = atan2(cam_fwd.x, cam_fwd.z)
	var target_yaw: float = lerp_angle(cover_stance_yaw, aim_yaw, clampf((peek_amount - 0.15) / 0.6, 0.0, 1.0))
	_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, 1.0 - exp(-14.0 * delta))
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, 0.0, 1.0 - exp(-12.0 * delta))
	return true


func apply_pose_overlay(skel: Skeleton3D, left_grip_world: Vector3 = Vector3.ZERO) -> void:
	if skel == null or cover_state == CoverState.NONE or _player == null:
		return
	var tw: float = _cover_blend * clampf(1.0 - peek_amount, 0.0, 1.0)
	if tw < 0.02:
		return

	# Clean athletic crouch/lean stance mirrored by facing_side (zero DEF-hips Y hack, zero backward arm IK)
	var s: float = facing_side
	if cover_state == CoverState.LOW_COVER:
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(10.0), deg_to_rad(10.0 * s), 0.0), tw * 0.72)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(12.0), deg_to_rad(12.0 * s), 0.0), tw * 0.72)
		_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(8.0), deg_to_rad(10.0 * s), 0.0), tw * 0.72)
	else:
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(6.0), deg_to_rad(12.0 * s), 0.0), tw * 0.72)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(6.0), deg_to_rad(14.0 * s), 0.0), tw * 0.75)
		_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(4.0), deg_to_rad(14.0 * s), 0.0), tw * 0.75)

	# Weapon tucked safely across chest (verified Quaternius axes: L -Z=down, R +Z=down)
	_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(42.0), deg_to_rad(-18.0), deg_to_rad(28.0)), tw * 0.85)
	_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(82.0), 0.0, 0.0), tw * 0.85)
	for b_upd in ["DEF-spine.003", "DEF-upper_arm.R", "DEF-forearm.R"]:
		var u_i: int = skel.find_bone(b_upd)
		if u_i != -1:
			skel.force_update_bone_child_transform(u_i)
	if left_grip_world != Vector3.ZERO:
		var vis_b: Basis = _visual_root.global_transform.basis.orthonormalized()
		var pole_w: Vector3 = _player.global_position + Vector3(0.0, 0.9, 0.0) + vis_b.x * 0.45 + vis_b.z * 0.15
		TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", left_grip_world, pole_w, tw * 0.85)
	else:
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(42.0), deg_to_rad(18.0), deg_to_rad(-28.0)), tw * 0.85)
		_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(82.0), 0.0, 0.0), tw * 0.85)


func _blend_bone_from_rest(skel: Skeleton3D, bone_name: String, euler_rad: Vector3, weight: float) -> void:
	var idx: int = skel.find_bone(bone_name)
	if idx == -1:
		return
	var cur: Quaternion = skel.get_bone_pose_rotation(idx)
	var rest_rot: Quaternion = skel.get_bone_rest(idx).basis.orthonormalized().get_rotation_quaternion()
	var target: Quaternion = rest_rot * Quaternion.from_euler(euler_rad)
	skel.set_bone_pose_rotation(idx, cur.slerp(target, clampf(weight, 0.0, 1.0)))
