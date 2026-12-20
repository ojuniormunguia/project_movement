class_name DevMaterials
extends RefCounted
## Procedural dev grid/checkerboard materials (triplanar UV) and Quaternius rig helpers.

const ANIMATION_LIBRARY_PATH := "res://assets/animations/UniversalAnimationLibrary.glb"

static var _texture_cache: Dictionary = {}


static func create_grid_material(
	base_color: Color,
	grid_color: Color,
	accent_color: Color,
	tile_scale: float = 0.5
) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [base_color.to_html(), grid_color.to_html(), accent_color.to_html()]
	var tex: ImageTexture
	if _texture_cache.has(key):
		tex = _texture_cache[key]
	else:
		tex = _generate_checker_grid_texture(base_color, grid_color, accent_color)
		_texture_cache[key] = tex

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.ao_enabled = true
	mat.ao_texture = _get_grid_ao_texture()
	mat.ao_light_affect = 0.55
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(tile_scale, tile_scale, tile_scale)
	mat.roughness = 0.68
	mat.metallic = 0.08
	mat.rim_enabled = true
	mat.rim = 0.40
	mat.rim_tint = 0.55
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


static var _grid_ao_tex: ImageTexture = null


static func _get_grid_ao_texture() -> ImageTexture:
	if _grid_ao_tex != null:
		return _grid_ao_tex
	var sz: int = 128
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var edge_d: float = minf(minf(float(x), float(sz - 1 - x)), minf(float(y), float(sz - 1 - y)))
			var mid_d: float = minf(absf(float(x) - 64.0), absf(float(y) - 64.0))
			var ao: float = clampf(0.68 + smoothstep(0.0, 10.0, edge_d) * 0.24 + smoothstep(0.0, 4.0, mid_d) * 0.08, 0.58, 1.0)
			img.set_pixel(x, y, Color(ao, ao, ao, 1.0))
	img.generate_mipmaps()
	_grid_ao_tex = ImageTexture.create_from_image(img)
	return _grid_ao_tex


static func _generate_checker_grid_texture(
	base_color: Color,
	grid_color: Color,
	accent_color: Color
) -> ImageTexture:
	var size := 256
	var half := 128
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var alt_color := base_color.lerp(grid_color, 0.25)

	for y in range(size):
		for x in range(size):
			var border: bool = (x < 3 or y < 3 or x >= size - 3 or y >= size - 3)
			var mid_line: bool = (absi(x - half) < 1 or absi(y - half) < 1)
			var sub_line: bool = ((x % 64) == 0 or (y % 64) == 0)
			if border:
				img.set_pixel(x, y, accent_color)
			elif mid_line:
				img.set_pixel(x, y, grid_color)
			elif sub_line:
				img.set_pixel(x, y, grid_color.lerp(base_color, 0.45))
			else:
				var checker: bool = ((x >> 7) + (y >> 7)) % 2 == 0
				img.set_pixel(x, y, base_color if checker else alt_color)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func ground() -> StandardMaterial3D:
	var mat := create_grid_material(
		Color(0.20, 0.23, 0.28),
		Color(0.32, 0.37, 0.44),
		Color(0.50, 0.58, 0.68),
		0.25
	)
	mat.roughness = 0.42
	mat.metallic = 0.12
	return mat


static func vault_wall() -> StandardMaterial3D:
	var mat := create_grid_material(
		Color(0.76, 0.46, 0.18),
		Color(0.55, 0.30, 0.10),
		Color(0.95, 0.72, 0.32),
		0.5
	)
	mat.roughness = 0.62
	return mat


static func climb_platform() -> StandardMaterial3D:
	var mat := create_grid_material(
		Color(0.22, 0.52, 0.74),
		Color(0.14, 0.35, 0.54),
		Color(0.45, 0.80, 0.98),
		0.5
	)
	mat.roughness = 0.62
	return mat


static func stairs_ramp() -> StandardMaterial3D:
	var mat := create_grid_material(
		Color(0.28, 0.62, 0.42),
		Color(0.18, 0.44, 0.28),
		Color(0.52, 0.88, 0.65),
		0.5
	)
	mat.roughness = 0.65
	return mat


static func wall_press_surface() -> StandardMaterial3D:
	var mat := create_grid_material(
		Color(0.58, 0.32, 0.64),
		Color(0.38, 0.20, 0.44),
		Color(0.84, 0.56, 0.92),
		0.5
	)
	mat.roughness = 0.70
	return mat


static func enemy_armor() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.18, 0.20)
	mat.roughness = 0.55
	mat.metallic = 0.1
	return mat


static func enemy_joints() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.18, 0.22)
	mat.roughness = 0.65
	return mat


static func find_skeleton(root: Node) -> Skeleton3D:
	if root == null:
		return null
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found := find_skeleton(child)
		if found != null:
			return found
	return null


static func find_animation_player(root: Node) -> AnimationPlayer:
	if root == null:
		return null
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := find_animation_player(child)
		if found != null:
			return found
	return null


static func find_mesh_instance(root: Node) -> MeshInstance3D:
	if root == null:
		return null
	if root is MeshInstance3D:
		return root as MeshInstance3D
	for child in root.get_children():
		var found := find_mesh_instance(child)
		if found != null:
			return found
	return null


static func prepare_and_audit_animations(
	anim_player: AnimationPlayer,
	skeleton: Skeleton3D,
	owner_label: String
) -> void:
	if anim_player == null or skeleton == null:
		push_warning("[%s] Missing AnimationPlayer or Skeleton3D." % owner_label)
		return

	var src_lib: AnimationLibrary = null
	if (anim_player.has_animation("Idle") or anim_player.has_animation("Idle_Loop")) and anim_player.has_animation_library(""):
		src_lib = anim_player.get_animation_library("")
	elif ResourceLoader.exists(ANIMATION_LIBRARY_PATH):
		var loaded := ResourceLoader.load(ANIMATION_LIBRARY_PATH)
		if loaded is AnimationLibrary:
			src_lib = loaded as AnimationLibrary

	if src_lib == null:
		push_warning("[%s] No AnimationLibrary found." % owner_label)
		return

	var anim_root: Node = anim_player.get_node_or_null(anim_player.root_node)
	if anim_root == null:
		anim_root = anim_player.get_parent()
	var expected_skel_path := str(anim_root.get_path_to(skeleton))

	var loop_names: Array[String] = [
		"Idle", "Idle_Loop",
		"Walk", "Walk_Loop",
		"Walk_Formal", "Walk_Formal_Loop",
		"Jog_Fwd", "Jog_Fwd_Loop",
		"Sprint", "Sprint_Loop",
		"Jump", "Jump_Loop",
		"Crouch_Idle", "Crouch_Idle_Loop",
		"Crouch_Fwd", "Crouch_Fwd_Loop",
		"Pistol_Idle", "Pistol_Idle_Loop",
		"Push", "Push_Loop",
		"Idle_Talking", "Idle_Talking_Loop",
		"Idle_Torch", "Idle_Torch_Loop",
		"Dance", "Dance_Loop",
		"Driving", "Driving_Loop",
		"Swim_Fwd", "Swim_Fwd_Loop",
		"Swim_Idle", "Swim_Idle_Loop",
		"Sitting_Idle", "Sitting_Idle_Loop",
		"Sitting_Talking", "Sitting_Talking_Loop",
		"Spell_Simple_Idle", "Spell_Simple_Idle_Loop",
	]

	var new_lib := AnimationLibrary.new()
	var total_tracks := 0
	var matched_tracks := 0
	var remapped_tracks := 0

	for anim_name in src_lib.get_animation_list():
		var src_anim := src_lib.get_animation(anim_name)
		if src_anim == null:
			continue
		var anim := src_anim.duplicate(false) as Animation
		if anim == null:
			continue

		var anim_str := String(anim_name)
		if anim_str.ends_with("_Loop") or anim_str in loop_names:
			anim.loop_mode = Animation.LOOP_LINEAR

		for t in range(anim.get_track_count()):
			var track_path := anim.track_get_path(t)
			var bone_sub := String(track_path.get_concatenated_subnames())
			if not bone_sub.is_empty():
				total_tracks += 1
				if skeleton.find_bone(bone_sub) != -1:
					matched_tracks += 1
					var node_sub := String(track_path.get_concatenated_names())
					if node_sub != expected_skel_path:
						anim.track_set_path(t, NodePath(expected_skel_path + ":" + bone_sub))
						remapped_tracks += 1

		new_lib.add_animation(anim_name, anim)

	if anim_player.has_animation_library(""):
		anim_player.remove_animation_library("")
	anim_player.add_animation_library("", new_lib)
	GetUpAnimationBuilder.ensure_directional_getup_clips(anim_player, skeleton)

	var idle_key := resolve_anim_name(anim_player, ["Idle", "Idle_Loop"])
	var walk_key := resolve_anim_name(anim_player, ["Walk", "Walk_Loop"])
	var jog_key := resolve_anim_name(anim_player, ["Jog_Fwd", "Jog_Fwd_Loop"])
	var sprint_key := resolve_anim_name(anim_player, ["Sprint", "Sprint_Loop"])

	var idle_loop: int = int(new_lib.get_animation(idle_key).loop_mode) if new_lib.has_animation(idle_key) else -1
	var walk_loop: int = int(new_lib.get_animation(walk_key).loop_mode) if new_lib.has_animation(walk_key) else -1
	var jog_loop: int = int(new_lib.get_animation(jog_key).loop_mode) if new_lib.has_animation(jog_key) else -1
	var sprint_loop: int = int(new_lib.get_animation(sprint_key).loop_mode) if new_lib.has_animation(sprint_key) else -1

	print(
		"[AnimAudit:%s] skel='%s' (%d bones) root='%s' clips=%d matched=%d/%d remapped=%d resolved(%s=%d %s=%d %s=%d %s=%d)"
		% [
			owner_label,
			expected_skel_path,
			skeleton.get_bone_count(),
			String(anim_root.name),
			new_lib.get_animation_list().size(),
			matched_tracks,
			total_tracks,
			remapped_tracks,
			idle_key, idle_loop,
			walk_key, walk_loop,
			jog_key, jog_loop,
			sprint_key, sprint_loop,
		]
	)


static func resolve_anim_name(anim_player: AnimationPlayer, candidates: Array[String]) -> String:
	if anim_player != null:
		for c in candidates:
			if anim_player.has_animation(c):
				return c
	return candidates[0] if not candidates.is_empty() else ""


static func make_anim_node(
	_anim_player: AnimationPlayer,
	anim_name: String,
	_force_loop: bool
) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = anim_name
	node.use_custom_timeline = false
	return node
