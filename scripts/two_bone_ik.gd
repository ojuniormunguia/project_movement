class_name TwoBoneIK
extends RefCounted
## Analytical Two-Bone IK solver operating on Skeleton3D poses inside SkeletonModifier3D.

static func solve_limb(
	skel: Skeleton3D,
	upper_name: String,
	lower_name: String,
	tip_name: String,
	target_world: Vector3,
	pole_world: Vector3,
	weight: float
) -> void:
	if skel == null or weight <= 0.005:
		return
	if not target_world.is_finite() or not pole_world.is_finite():
		return

	var u_idx: int = skel.find_bone(upper_name)
	var l_idx: int = skel.find_bone(lower_name)
	var t_idx: int = skel.find_bone(tip_name)
	if u_idx == -1 or l_idx == -1 or t_idx == -1:
		return

	var inv_skel: Transform3D = skel.global_transform.affine_inverse()
	var target_local: Vector3 = inv_skel * target_world
	var pole_local: Vector3 = inv_skel * pole_world

	var a_pose: Transform3D = skel.get_bone_global_pose(u_idx)
	var b_pose: Transform3D = skel.get_bone_global_pose(l_idx)
	var c_pose: Transform3D = skel.get_bone_global_pose(t_idx)

	var a_pos: Vector3 = a_pose.origin
	var b_pos: Vector3 = b_pose.origin
	var c_pos: Vector3 = c_pose.origin

	var len1: float = maxf(a_pos.distance_to(b_pos), 0.05)
	var len2: float = maxf(b_pos.distance_to(c_pos), 0.05)
	var to_target: Vector3 = target_local - a_pos
	if to_target.length_squared() < 0.0001:
		return

	var d: float = clampf(to_target.length(), absf(len1 - len2) + 0.02, (len1 + len2) * 0.992)
	var dir_t: Vector3 = to_target.normalized()
	var cos_a: float = clampf((len1 * len1 + d * d - len2 * len2) / (2.0 * len1 * d), -0.999, 0.999)
	var sin_a: float = sqrt(maxf(1.0 - cos_a * cos_a, 0.0))

	var pole_proj: Vector3 = (pole_local - a_pos) - dir_t * (pole_local - a_pos).dot(dir_t)
	if pole_proj.length_squared() < 0.0001:
		pole_proj = dir_t.cross(Vector3.UP)
		if pole_proj.length_squared() < 0.0001:
			pole_proj = dir_t.cross(Vector3.RIGHT)
	pole_proj = pole_proj.normalized()

	var mid_pos: Vector3 = a_pos + dir_t * (len1 * cos_a) + pole_proj * (len1 * sin_a)
	var cur_u_dir: Vector3 = (b_pos - a_pos).normalized()
	var want_u_dir: Vector3 = (mid_pos - a_pos).normalized()
	if cur_u_dir.length_squared() > 0.0001 and want_u_dir.length_squared() > 0.0001:
		var q_u_delta: Quaternion = Quaternion(cur_u_dir, want_u_dir)
		var new_u_basis: Basis = (Basis(q_u_delta) * a_pose.basis).orthonormalized()
		var u_parent: int = skel.get_bone_parent(u_idx)
		var up_basis: Basis = skel.get_bone_global_pose(u_parent).basis.orthonormalized() if u_parent != -1 else Basis.IDENTITY
		var target_u_local: Quaternion = (up_basis.inverse() * new_u_basis).get_rotation_quaternion().normalized()
		if target_u_local.is_finite():
			var cur_u_local: Quaternion = skel.get_bone_pose_rotation(u_idx)
			skel.set_bone_pose_rotation(u_idx, cur_u_local.slerp(target_u_local, clampf(weight, 0.0, 1.0)))
	skel.force_update_bone_child_transform(u_idx)

	var b_pose_new: Transform3D = skel.get_bone_global_pose(l_idx)
	var c_pose_new: Transform3D = skel.get_bone_global_pose(t_idx)
	var cur_l_dir: Vector3 = (c_pose_new.origin - b_pose_new.origin).normalized()
	var want_l_dir: Vector3 = (target_local - b_pose_new.origin).normalized()
	if cur_l_dir.length_squared() > 0.0001 and want_l_dir.length_squared() > 0.0001:
		var q_l_delta: Quaternion = Quaternion(cur_l_dir, want_l_dir)
		var new_l_basis: Basis = (Basis(q_l_delta) * b_pose_new.basis).orthonormalized()
		var lp_basis: Basis = skel.get_bone_global_pose(u_idx).basis.orthonormalized()
		var target_l_local: Quaternion = (lp_basis.inverse() * new_l_basis).get_rotation_quaternion().normalized()
		if target_l_local.is_finite():
			var cur_l_local: Quaternion = skel.get_bone_pose_rotation(l_idx)
			skel.set_bone_pose_rotation(l_idx, cur_l_local.slerp(target_l_local, clampf(weight, 0.0, 1.0)))
	skel.force_update_bone_child_transform(l_idx)
