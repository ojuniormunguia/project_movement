class_name GetUpAnimationBuilder
extends RefCounted
## Builds directional GetUp_Front (prone) and GetUp_Back (supine) Animation clips.
## Loads real mocap LayToIdle from UAL2_GetUp.glb for GetUp_Back when available,
## and uses verified Quaternius bone axes + cubic interpolation + Idle frame-0 end poses.

const UAL2_GETUP_PATH := "res://assets/animations/UAL2_GetUp.glb"

const FRONT_KEYFRAMES: Array = [
	[0.0, Vector3(0.0, 0.0, -0.76), {
		"DEF-hips": Vector3(84, 0, 0),
		"DEF-spine.001": Vector3(-8, 0, 0),
		"DEF-spine.002": Vector3(-8, 0, 0),
		"DEF-head": Vector3(-24, 0, 0),
		"DEF-upper_arm.L": Vector3(62, 14, -32),
		"DEF-upper_arm.R": Vector3(62, -14, 32),
		"DEF-forearm.L": Vector3(88, 0, 0),
		"DEF-forearm.R": Vector3(88, 0, 0),
		"DEF-thigh.L": Vector3(8, 0, 6),
		"DEF-thigh.R": Vector3(8, 0, -6),
		"DEF-shin.L": Vector3(14, 0, 0),
		"DEF-shin.R": Vector3(14, 0, 0),
	}],
	[0.24, Vector3(0.0, 0.0, -0.46), {
		"DEF-hips": Vector3(58, 0, 0),
		"DEF-spine.001": Vector3(-6, 0, 0),
		"DEF-spine.002": Vector3(-6, 0, 0),
		"DEF-head": Vector3(-32, 0, 0),
		"DEF-upper_arm.L": Vector3(78, 10, -18),
		"DEF-upper_arm.R": Vector3(78, -10, 18),
		"DEF-forearm.L": Vector3(24, 0, 0),
		"DEF-forearm.R": Vector3(24, 0, 0),
		"DEF-thigh.L": Vector3(-72, 0, 8),
		"DEF-thigh.R": Vector3(-72, 0, -8),
		"DEF-shin.L": Vector3(88, 0, 0),
		"DEF-shin.R": Vector3(88, 0, 0),
	}],
	[0.56, Vector3(0.0, 0.0, -0.24), {
		"DEF-hips": Vector3(24, 0, 0),
		"DEF-spine.001": Vector3(6, 0, 0),
		"DEF-spine.002": Vector3(6, 0, 0),
		"DEF-head": Vector3(-14, 0, 0),
		"DEF-upper_arm.L": Vector3(38, 0, -48),
		"DEF-upper_arm.R": Vector3(44, 0, 44),
		"DEF-forearm.L": Vector3(32, 0, 0),
		"DEF-forearm.R": Vector3(42, 0, 0),
		"DEF-thigh.L": Vector3(-78, 0, 6),
		"DEF-thigh.R": Vector3(-22, 0, -6),
		"DEF-shin.L": Vector3(82, 0, 0),
		"DEF-shin.R": Vector3(54, 0, 0),
	}],
	[0.88, Vector3.ZERO, {}],
]

const BACK_KEYFRAMES: Array = [
	[0.0, Vector3(0.0, 0.0, -0.76), {
		"DEF-hips": Vector3(-82, 0, 0),
		"DEF-spine.001": Vector3(12, 0, 0),
		"DEF-spine.002": Vector3(12, 0, 0),
		"DEF-head": Vector3(22, 0, 0),
		"DEF-upper_arm.L": Vector3(-18, 0, -56),
		"DEF-upper_arm.R": Vector3(-18, 0, 56),
		"DEF-forearm.L": Vector3(42, 0, 0),
		"DEF-forearm.R": Vector3(42, 0, 0),
		"DEF-thigh.L": Vector3(-26, 0, 8),
		"DEF-thigh.R": Vector3(-20, 0, -8),
		"DEF-shin.L": Vector3(42, 0, 0),
		"DEF-shin.R": Vector3(32, 0, 0),
	}],
	[0.24, Vector3(0.0, 0.0, -0.52), {
		"DEF-hips": Vector3(-44, 0, 0),
		"DEF-spine.001": Vector3(22, 0, 0),
		"DEF-spine.002": Vector3(20, 0, 0),
		"DEF-head": Vector3(26, 0, 0),
		"DEF-upper_arm.L": Vector3(-28, 0, -44),
		"DEF-upper_arm.R": Vector3(-28, 0, 44),
		"DEF-forearm.L": Vector3(64, 0, 0),
		"DEF-forearm.R": Vector3(64, 0, 0),
		"DEF-thigh.L": Vector3(-68, 0, 10),
		"DEF-thigh.R": Vector3(-56, 0, -10),
		"DEF-shin.L": Vector3(88, 0, 0),
		"DEF-shin.R": Vector3(74, 0, 0),
	}],
	[0.56, Vector3(0.0, 0.0, -0.26), {
		"DEF-hips": Vector3(16, 0, 0),
		"DEF-spine.001": Vector3(10, 0, 0),
		"DEF-spine.002": Vector3(8, 0, 0),
		"DEF-head": Vector3(-8, 0, 0),
		"DEF-upper_arm.L": Vector3(28, 0, -52),
		"DEF-upper_arm.R": Vector3(28, 0, 52),
		"DEF-forearm.L": Vector3(36, 0, 0),
		"DEF-forearm.R": Vector3(36, 0, 0),
		"DEF-thigh.L": Vector3(-64, 0, 6),
		"DEF-thigh.R": Vector3(-28, 0, -6),
		"DEF-shin.L": Vector3(72, 0, 0),
		"DEF-shin.R": Vector3(48, 0, 0),
	}],
	[0.88, Vector3.ZERO, {}],
]


static func ensure_directional_getup_clips(anim_player: AnimationPlayer, skel: Skeleton3D) -> void:
	if anim_player == null or skel == null:
		return
	if not anim_player.has_animation_library(""):
		return
	var lib: AnimationLibrary = anim_player.get_animation_library("")
	if lib == null:
		return

	var anim_root: Node = anim_player.get_node_or_null(anim_player.root_node)
	if anim_root == null:
		anim_root = anim_player.get_parent()
	var skel_path: String = str(anim_root.get_path_to(skel))
	var idle_end_quats: Dictionary = _sample_idle_frame0(lib)

	if not lib.has_animation("GetUp_Front"):
		lib.add_animation("GetUp_Front", _build_clip(skel, skel_path, FRONT_KEYFRAMES, idle_end_quats))

	if not lib.has_animation("GetUp_Back"):
		var mocap_back: Animation = _load_ual2_lay_to_idle(skel, skel_path)
		if mocap_back != null:
			lib.add_animation("GetUp_Back", mocap_back)
		else:
			lib.add_animation("GetUp_Back", _build_clip(skel, skel_path, BACK_KEYFRAMES, idle_end_quats))


static func _load_ual2_lay_to_idle(skel: Skeleton3D, skel_path: String) -> Animation:
	if not ResourceLoader.exists(UAL2_GETUP_PATH):
		return null
	var packed := ResourceLoader.load(UAL2_GETUP_PATH) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	if inst == null:
		return null

	var src_ap: AnimationPlayer = _find_ap_recursive(inst)
	var result: Animation = null
	if src_ap != null:
		var clip_name: String = ""
		for cand in ["LayToIdle", "UAL2_GetUp", "GetUp_Back"]:
			if src_ap.has_animation(cand):
				clip_name = cand
				break
		if clip_name.is_empty():
			for aname in src_ap.get_animation_list():
				if String(aname) != "A_TPose":
					clip_name = String(aname)
					break
		if not clip_name.is_empty():
			var src_anim: Animation = src_ap.get_animation(clip_name)
			if src_anim != null:
				var anim: Animation = src_anim.duplicate(false) as Animation
				var matched: int = 0
				for t in range(anim.get_track_count()):
					var tp: NodePath = anim.track_get_path(t)
					var bone_sub: String = String(tp.get_concatenated_subnames())
					if not bone_sub.is_empty() and skel.find_bone(bone_sub) != -1:
						anim.track_set_path(t, NodePath(skel_path + ":" + bone_sub))
						matched += 1
				if matched > 0:
					anim.loop_mode = Animation.LOOP_NONE
					result = anim
	inst.free()
	return result


static func _find_ap_recursive(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found: AnimationPlayer = _find_ap_recursive(c)
		if found != null:
			return found
	return null


static func _sample_idle_frame0(lib: AnimationLibrary) -> Dictionary:
	var out: Dictionary = {}
	var idle_anim: Animation = null
	for cand in ["Idle", "Idle_Loop"]:
		if lib.has_animation(cand):
			idle_anim = lib.get_animation(cand)
			break
	if idle_anim == null:
		return out
	for t in range(idle_anim.get_track_count()):
		if idle_anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var np: NodePath = idle_anim.track_get_path(t)
			if np.get_subname_count() > 0:
				out[String(np.get_subname(0))] = idle_anim.rotation_track_interpolate(t, 0.0).normalized()
	return out


static func _build_clip(skel: Skeleton3D, skel_path: String, keyframes: Array, idle_end_quats: Dictionary) -> Animation:
	var anim := Animation.new()
	anim.length = 0.88
	anim.loop_mode = Animation.LOOP_NONE

	var bones: Array[String] = [
		"DEF-hips", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-head",
		"DEF-upper_arm.L", "DEF-forearm.L", "DEF-upper_arm.R", "DEF-forearm.R",
		"DEF-thigh.L", "DEF-shin.L", "DEF-thigh.R", "DEF-shin.R",
	]

	var rot_tracks: Dictionary = {}
	var rest_quats: Dictionary = {}
	for bname in bones:
		var idx: int = skel.find_bone(bname)
		if idx == -1:
			continue
		var tr: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tr, NodePath(skel_path + ":" + bname))
		anim.track_set_interpolation_type(tr, Animation.INTERPOLATION_CUBIC)
		rot_tracks[bname] = tr
		rest_quats[bname] = skel.get_bone_rest(idx).basis.orthonormalized().get_rotation_quaternion()

	var hips_idx: int = skel.find_bone("DEF-hips")
	var hips_pos_tr: int = -1
	var hips_rest_pos: Vector3 = Vector3.ZERO
	if hips_idx != -1:
		hips_pos_tr = anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(hips_pos_tr, NodePath(skel_path + ":DEF-hips"))
		anim.track_set_interpolation_type(hips_pos_tr, Animation.INTERPOLATION_CUBIC)
		hips_rest_pos = skel.get_bone_rest(hips_idx).origin

	for k_i in range(keyframes.size()):
		var kf: Array = keyframes[k_i]
		var t: float = float(kf[0])
		var pos_off: Vector3 = kf[1]
		var eulers: Dictionary = kf[2]
		var is_last: bool = (k_i == keyframes.size() - 1)
		if hips_pos_tr != -1:
			anim.position_track_insert_key(hips_pos_tr, t, hips_rest_pos + pos_off)
		for bname in rot_tracks:
			var tr: int = int(rot_tracks[bname])
			if is_last and eulers.is_empty() and idle_end_quats.has(bname):
				anim.rotation_track_insert_key(tr, t, idle_end_quats[bname])
			else:
				var rest_q: Quaternion = rest_quats[bname]
				var deg: Vector3 = eulers.get(bname, Vector3.ZERO)
				var q: Quaternion = (rest_q * Quaternion.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z)))).normalized()
				anim.rotation_track_insert_key(tr, t, q)

	return anim
