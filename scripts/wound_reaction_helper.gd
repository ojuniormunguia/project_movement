class_name WoundReactionHelper
extends RefCounted

var wound_bone_idx: int = -1
var wound_local_pos: Vector3 = Vector3.ZERO
var wound_timer: float = 0.0
var wound_duration: float = 1.5
var wound_weight: float = 0.0
var use_left_arm: bool = true

func record_hit(skel: Skeleton3D, hit_bone_name: String, hit_world_pos: Vector3, right_hand_busy: bool) -> void:
	if skel == null:
		return
	var b_idx: int = skel.find_bone(hit_bone_name)
	if b_idx < 0:
		b_idx = skel.find_bone("DEF-spine.002")
	if b_idx < 0:
		b_idx = skel.find_bone("DEF-spine.001")
	if b_idx < 0:
		return

	wound_bone_idx = b_idx
	var bone_global: Transform3D = skel.global_transform * skel.get_bone_global_pose(b_idx)
	var local_pt: Vector3 = bone_global.affine_inverse() * hit_world_pos
	if local_pt.length() > 0.28:
		local_pt = local_pt.normalized() * 0.28
	wound_local_pos = local_pt
	wound_timer = wound_duration

	if right_hand_busy:
		use_left_arm = true
	else:
		if hit_bone_name.ends_with(".L"):
			use_left_arm = false
		elif hit_bone_name.ends_with(".R"):
			use_left_arm = true
		else:
			var l_idx: int = skel.find_bone("DEF-upper_arm.L")
			var r_idx: int = skel.find_bone("DEF-upper_arm.R")
			if l_idx >= 0 and r_idx >= 0:
				var l_pos: Vector3 = (skel.global_transform * skel.get_bone_global_pose(l_idx)).origin
				var r_pos: Vector3 = (skel.global_transform * skel.get_bone_global_pose(r_idx)).origin
				use_left_arm = l_pos.distance_squared_to(hit_world_pos) <= r_pos.distance_squared_to(hit_world_pos)
			else:
				use_left_arm = true

func clear() -> void:
	wound_timer = 0.0
	wound_weight = 0.0
	wound_bone_idx = -1

func tick(delta: float, is_disabled: bool) -> void:
	if is_disabled:
		wound_timer = 0.0
		wound_weight = move_toward(wound_weight, 0.0, delta * 8.0)
		return
	if wound_timer > 0.0:
		wound_timer = maxf(0.0, wound_timer - delta)
	var target_w: float = 0.0
	if wound_timer > 0.0:
		target_w = 0.88 if wound_timer > 0.35 else clampf(wound_timer / 0.35, 0.0, 1.0) * 0.88
	wound_weight = lerpf(wound_weight, target_w, 1.0 - exp(-12.0 * delta))

func is_active() -> bool:
	return wound_weight > 0.02 and wound_bone_idx >= 0

func apply_ik(skel: Skeleton3D, char_fwd: Vector3, char_right: Vector3, right_hand_busy: bool) -> void:
	if not is_active() or skel == null:
		return
	var bone_global: Transform3D = skel.global_transform * skel.get_bone_global_pose(wound_bone_idx)
	var target_world: Vector3 = bone_global * wound_local_pos + char_fwd * 0.04

	var pick_left: bool = true if right_hand_busy else use_left_arm
	var u_name: String = "DEF-upper_arm.L" if pick_left else "DEF-upper_arm.R"
	var l_name: String = "DEF-forearm.L" if pick_left else "DEF-forearm.R"
	var h_name: String = "DEF-hand.L" if pick_left else "DEF-hand.R"
	var side_sign: float = -1.0 if pick_left else 1.0
	var pole_world: Vector3 = (bone_global.origin + char_right * (0.45 * side_sign) + Vector3.DOWN * 0.35 + char_fwd * 0.15)
	TwoBoneIK.solve_limb(skel, u_name, l_name, h_name, target_world, pole_world, wound_weight)
