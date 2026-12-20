class_name BloodVFX
extends RefCounted

const MAX_DECALS: int = 420
static var max_decals_limit: int = 160
static var decal_cull_dist: float = 24.0

static var _decals: Array[Node] = []


static func configure_quality(max_d: int, cull_d: float) -> void:
	max_decals_limit = clampi(max_d, 30, MAX_DECALS)
	decal_cull_dist = clampf(cull_d, 10.0, 60.0)
	while _decals.size() > max_decals_limit:
		var old: Node = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	for d in _decals:
		if is_instance_valid(d) and d is GeometryInstance3D:
			var gi := d as GeometryInstance3D
			gi.visibility_range_end = decal_cull_dist
			gi.visibility_range_end_margin = 4.0
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
static var _splat_variants: Array[Texture2D] = []
static var _spill_tex: Texture2D = null
static var _pool_tex: Texture2D = null
static var _droplet_tex: Texture2D = null
static var _footprint_tex: Texture2D = null
static var _scorch_tex: Texture2D = null
static var _noise_tex: Texture2D = null
static var _blood_particle_shader: Shader = null
static var _blood_surface_shader: Shader = null
static var _splash_grad: Gradient = null


static func prewarm() -> void:
	_get_noise_texture()
	_get_blood_splat_texture()
	_get_blood_spill_texture()
	_get_blood_pool_texture()
	_get_droplet_texture()
	_get_footprint_texture()
	get_scorch_texture()
	_get_blood_particle_shader()
	_get_blood_surface_shader()


static func _get_noise_texture() -> Texture2D:
	if _noise_tex != null:
		return _noise_tex
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 1337
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.frequency = 0.055
	for y in range(sz):
		for x in range(sz):
			var v: float = clampf(0.5 + 0.5 * noise.get_noise_2d(float(x), float(y)), 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	_noise_tex = ImageTexture.create_from_image(img)
	return _noise_tex


static func _get_blood_particle_shader() -> Shader:
	if _blood_particle_shader != null:
		return _blood_particle_shader
	_blood_particle_shader = Shader.new()
	_blood_particle_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 base_color : source_color = vec4(0.68, 0.02, 0.025, 1.0);
uniform vec4 rim_color : source_color = vec4(0.98, 0.09, 0.08, 1.0);
void fragment() {
	vec2 nuv = UV * 1.4 + vec2(0.0, TIME * 0.65);
	float n = texture(noise_tex, nuv).r;
	float erosion = mix(0.18, 0.62, 1.0 - COLOR.a);
	float alpha_mask = smoothstep(erosion, erosion + 0.16, n * 0.92 + 0.25);
	if (alpha_mask < 0.05) {
		discard;
	}
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	vec3 col = mix(base_color.rgb, rim_color.rgb, fres * 0.85);
	ALBEDO = col;
	ROUGHNESS = 0.05;
	METALLIC = 0.05;
	SPECULAR = 0.94;
	EMISSION = col * 0.34;
	ALPHA = alpha_mask * COLOR.a;
}
"""
	return _blood_particle_shader


static func _get_blood_surface_shader() -> Shader:
	if _blood_surface_shader != null:
		return _blood_surface_shader
	_blood_surface_shader = Shader.new()
	_blood_surface_shader.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D mask_tex : source_color, filter_linear_mipmap;
uniform sampler2D noise_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.88, 0.045, 0.05, 0.96);
uniform float spread_progress : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	float m = texture(mask_tex, UV).a;
	float n = texture(noise_tex, UV * 2.2).r;
	float thresh = mix(0.75, 0.14, spread_progress);
	float liquid = smoothstep(thresh, thresh + 0.10, m + (n - 0.5) * 0.24);
	if (liquid < 0.02) {
		discard;
	}
	vec3 deep_red = tint.rgb * 0.68;
	vec3 bright_red = tint.rgb * 1.04;
	vec3 col = mix(deep_red, bright_red, clamp(n * 0.55 + m * 0.35, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = mix(0.18, 0.34, n);
	METALLIC = 0.02;
	SPECULAR = 0.36;
	EMISSION = col * 0.14;
	ALPHA = liquid * tint.a;
}
"""
	return _blood_surface_shader

static func clear_decals() -> void:
	for d in _decals:
		if is_instance_valid(d):
			d.queue_free()
	_decals.clear()

static func _resolve_scene_root(tree: SceneTree) -> Node:
	if tree == null:
		return null
	if tree.current_scene != null:
		return tree.current_scene
	if tree.root != null and tree.root.get_child_count() > 0:
		return tree.root.get_child(tree.root.get_child_count() - 1)
	return null


static func spawn_blood_impact(tree: SceneTree, hit_pos: Vector3, hit_dir: Vector3, hit_normal: Vector3, is_heavy: bool = false) -> void:
	var root: Node = _resolve_scene_root(tree)
	if root == null:
		return
	_spawn_mist_particles(tree, root, hit_pos, hit_dir, hit_normal, is_heavy)
	_spawn_blood_mist_cloud(tree, root, hit_pos, hit_dir, is_heavy)
	_project_blood_stains(root, hit_pos, hit_dir, is_heavy)

static func _spawn_mist_particles(tree: SceneTree, root: Node, hit_pos: Vector3, hit_dir: Vector3, hit_normal: Vector3, is_heavy: bool) -> void:
	var cpu: CPUParticles3D = CPUParticles3D.new()
	cpu.one_shot = true
	cpu.explosiveness = 0.92
	cpu.amount = 78 if is_heavy else 46
	cpu.lifetime = 0.68 if is_heavy else 0.54
	cpu.emitting = true
	cpu.particle_flag_align_y = true

	var dir: Vector3 = (hit_dir * 0.72 + hit_normal * 0.48).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector3.UP
	cpu.direction = dir
	cpu.spread = 48.0 if is_heavy else 38.0
	cpu.initial_velocity_min = 3.5 if is_heavy else 2.8
	cpu.initial_velocity_max = 9.4 if is_heavy else 6.4
	cpu.gravity = Vector3(0.0, -14.0, 0.0)
	cpu.scale_amount_min = 0.75
	cpu.scale_amount_max = 1.65 if is_heavy else 1.25
	cpu.color = Color(0.92, 0.05, 0.06, 0.96)
	if _splash_grad == null:
		_splash_grad = Gradient.new()
		_splash_grad.offsets = PackedFloat32Array([0.0, 0.2, 0.78, 1.0])
		_splash_grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.0)])
	cpu.color_ramp = _splash_grad

	var drop_mesh := SphereMesh.new()
	drop_mesh.radial_segments = 6
	drop_mesh.rings = 4
	drop_mesh.radius = 0.042
	drop_mesh.height = 0.20
	var p_mat := ShaderMaterial.new()
	p_mat.shader = _get_blood_particle_shader()
	p_mat.set_shader_parameter("noise_tex", _get_noise_texture())
	drop_mesh.material = p_mat
	cpu.mesh = drop_mesh

	root.add_child(cpu)
	cpu.global_position = hit_pos
	var wr_cpu: WeakRef = weakref(cpu)
	var timer: SceneTreeTimer = tree.create_timer(0.85)
	timer.timeout.connect(func() -> void:
		var obj: Variant = wr_cpu.get_ref()
		if obj != null and is_instance_valid(obj):
			(obj as Node).queue_free()
	)

static func _project_blood_stains(root: Node, hit_pos: Vector3, hit_dir: Vector3, is_heavy: bool) -> void:
	if not (root is Node3D):
		return
	var space: PhysicsDirectSpaceState3D = (root as Node3D).get_world_3d().direct_space_state
	if space == null:
		return

	# Floor splatter + directional spill + secondary cast-off splatter under impact
	var q_down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(hit_pos + Vector3.UP * 0.25, hit_pos + Vector3.DOWN * 3.5, 1)
	var res_down: Dictionary = space.intersect_ray(q_down)
	if not res_down.is_empty():
		var p_down: Vector3 = res_down["position"]
		var n_down: Vector3 = res_down["normal"]
		_add_fitted_surface_stain(space, root, p_down, n_down, randf_range(1.65, 2.35) if is_heavy else randf_range(1.05, 1.55), _get_blood_splat_texture())
		_add_fitted_surface_stain(space, root, p_down + hit_dir.normalized() * 0.38, n_down, randf_range(1.40, 2.10) if is_heavy else randf_range(0.90, 1.35), _get_blood_spill_texture())
		_add_fitted_surface_stain(space, root, p_down + Vector3(randf_range(-0.65, 0.65), 0.002, randf_range(-0.65, 0.65)), n_down, randf_range(0.85, 1.40), _get_blood_splat_texture())
		if is_heavy:
			spawn_blood_pool(root, p_down, randf_range(2.2, 3.0))

	# Wall/cover directional arterial spill cone behind struck character (surface-fitted to prevent overhangs)
	if hit_dir.length_squared() > 0.01:
		var fwd: Vector3 = hit_dir.normalized()
		var ray_count: int = 6 if is_heavy else 4
		for ri in range(ray_count):
			var jitter: Vector3 = Vector3.ZERO if ri == 0 else Vector3(randf_range(-0.46, 0.46), randf_range(-0.30, 0.30), randf_range(-0.46, 0.46))
			var ray_dir: Vector3 = (fwd + jitter).normalized()
			var q_wall: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(hit_pos + ray_dir * 0.12, hit_pos + ray_dir * 4.8, 1)
			var res_wall: Dictionary = space.intersect_ray(q_wall)
			if not res_wall.is_empty():
				var p_wall: Vector3 = res_wall["position"]
				var n_wall: Vector3 = res_wall["normal"]
				var wall_tex: Texture2D = _get_blood_spill_texture() if ri % 2 == 0 else _get_blood_splat_texture()
				var sz_w: float = randf_range(1.15, 1.85) if is_heavy else randf_range(0.78, 1.30)
				_add_fitted_surface_stain(space, root, p_wall, n_wall, sz_w, wall_tex)


static func spawn_death_blood_pool(tree: SceneTree, origin: Vector3, impact_dir: Vector3 = Vector3.FORWARD) -> void:
	var root: Node = _resolve_scene_root(tree)
	if root == null:
		return
	var dir_n: Vector3 = impact_dir.normalized() if impact_dir.length_squared() > 0.01 else Vector3.FORWARD
	_spawn_mist_particles(tree, root, origin, dir_n, Vector3.UP, true)
	_spawn_blood_mist_cloud(tree, root, origin, dir_n, true)
	if not (root is Node3D):
		return
	var space: PhysicsDirectSpaceState3D = (root as Node3D).get_world_3d().direct_space_state
	if space == null:
		return

	# Huge expanding blood pool + overlapping satellite pools beneath the corpse
	var q_floor: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin + Vector3(0.0, 0.4, 0.0), origin + Vector3(0.0, -3.5, 0.0), 1)
	var hit_floor: Dictionary = space.intersect_ray(q_floor)
	if not hit_floor.is_empty():
		var fp: Vector3 = hit_floor["position"]
		var fn: Vector3 = hit_floor["normal"]
		spawn_blood_pool(root, fp, randf_range(3.8, 5.4))
		for _sat in range(4):
			var ang_s: float = randf_range(0.0, TAU)
			var dist_s: float = randf_range(0.65, 1.65)
			spawn_blood_pool(root, fp + Vector3(cos(ang_s) * dist_s, 0.002 * (_sat + 1), sin(ang_s) * dist_s), randf_range(1.9, 3.2))
		_add_surface_stain(root, fp, fn, randf_range(1.75, 2.45), _get_blood_splat_texture())
		_add_surface_stain(root, fp + dir_n * 0.55, fn, randf_range(1.65, 2.35), _get_blood_spill_texture())

	# Multi-directional arterial death splatter decals on surrounding floors & walls
	var side: Vector3 = Vector3.UP.cross(dir_n)
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var probe_dirs: Array[Vector3] = [
		(dir_n + Vector3(0.0, -0.35, 0.0)).normalized(),
		(dir_n + side * 0.45 + Vector3(0.0, -0.25, 0.0)).normalized(),
		(dir_n - side * 0.45 + Vector3(0.0, -0.25, 0.0)).normalized(),
		(side + Vector3(0.0, -0.55, 0.0)).normalized(),
		(-side + Vector3(0.0, -0.55, 0.0)).normalized(),
		(-dir_n * 0.4 + Vector3(0.0, -0.75, 0.0)).normalized(),
		(dir_n + side * 0.78 + Vector3(0.0, -0.18, 0.0)).normalized(),
		(dir_n - side * 0.78 + Vector3(0.0, -0.18, 0.0)).normalized(),
	]
	for pd in probe_dirs:
		var q_splat: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + pd * 4.4, 1)
		var res: Dictionary = space.intersect_ray(q_splat)
		if not res.is_empty():
			var sp_pos: Vector3 = res["position"]
			var sp_nrm: Vector3 = res["normal"]
			_add_fitted_surface_stain(space, root, sp_pos, sp_nrm, randf_range(1.35, 2.25), _get_blood_splat_texture())

static func _spawn_blood_mist_cloud(tree: SceneTree, root: Node, hit_pos: Vector3, hit_dir: Vector3, is_heavy: bool) -> void:
	var cloud: CPUParticles3D = CPUParticles3D.new()
	cloud.one_shot = true
	cloud.explosiveness = 0.88
	cloud.amount = 22 if is_heavy else 12
	cloud.lifetime = 0.48 if is_heavy else 0.36
	cloud.emitting = true
	var d: Vector3 = hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3.UP
	cloud.direction = d
	cloud.spread = 55.0
	cloud.initial_velocity_min = 0.8
	cloud.initial_velocity_max = 2.6 if is_heavy else 1.8
	cloud.gravity = Vector3(0.0, -2.5, 0.0)
	cloud.scale_amount_min = 0.9
	cloud.scale_amount_max = 1.9 if is_heavy else 1.4
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.32, 0.32)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _get_droplet_texture()
	m.albedo_color = Color(0.55, 0.02, 0.03, 0.46)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = m
	cloud.mesh = q
	root.add_child(cloud)
	cloud.global_position = hit_pos
	var wr_cloud: WeakRef = weakref(cloud)
	tree.create_timer(0.75).timeout.connect(func() -> void:
		var obj: Variant = wr_cloud.get_ref()
		if obj != null and is_instance_valid(obj):
			(obj as Node).queue_free()
	)

static func spawn_blood_pool(root: Node, pos: Vector3, max_size: float = 1.65) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(max_size, max_size)
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = decal_cull_dist
	mi.visibility_range_end_margin = 4.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.set_meta("pool_size", max_size)
	mi.add_to_group("blood_pools")
	var mat := ShaderMaterial.new()
	mat.shader = _get_blood_surface_shader()
	mat.set_shader_parameter("mask_tex", _get_blood_pool_texture())
	mat.set_shader_parameter("noise_tex", _get_noise_texture())
	mat.set_shader_parameter("tint", Color(0.56, 0.016, 0.020, 0.95))
	mat.set_shader_parameter("spread_progress", 0.35)
	mi.material_override = mat
	root.add_child(mi)
	mi.global_position = pos + Vector3(0.0, 0.015, 0.0)
	mi.global_transform.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP).rotated(Vector3.UP, randf_range(0.0, TAU))
	mi.scale = Vector3(0.28, 0.28, 0.28)
	var target_scale := Vector3(randf_range(0.92, 1.22), 1.0, randf_range(0.92, 1.22))
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", target_scale, 3.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "shader_parameter/spread_progress", 1.0, 2.8)
	_decals.append(mi)
	while _decals.size() > max_decals_limit:
		var old: Node = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()

static func spawn_gore_explosion(tree: SceneTree, center: Vector3, gib_color: Color = Color(0.82, 0.18, 0.20)) -> void:
	var root: Node = _resolve_scene_root(tree)
	if root == null:
		return
	SFXManager.play_3d(tree, "gore_explode", center, 2.5, 0.08)

	# Massive radial arterial spray + crimson mist cloud
	var spray: CPUParticles3D = CPUParticles3D.new()
	spray.one_shot = true
	spray.explosiveness = 0.95
	spray.amount = 56
	spray.lifetime = 0.72
	spray.emitting = true
	spray.direction = Vector3.UP
	spray.spread = 155.0
	spray.initial_velocity_min = 4.0
	spray.initial_velocity_max = 11.5
	spray.gravity = Vector3(0.0, -15.0, 0.0)
	spray.scale_amount_min = 0.9
	spray.scale_amount_max = 2.0
	var sq: QuadMesh = QuadMesh.new()
	sq.size = Vector2(0.22, 0.22)
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_texture = _get_droplet_texture()
	sm.albedo_color = Color(0.82, 0.03, 0.03, 0.96)
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.billboard_keep_scale = true
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sq.material = sm
	spray.mesh = sq
	root.add_child(spray)
	spray.global_position = center
	var wr_spray: WeakRef = weakref(spray)
	tree.create_timer(1.2).timeout.connect(func() -> void:
		var obj: Variant = wr_spray.get_ref()
		if obj != null and is_instance_valid(obj):
			(obj as Node).queue_free()
	)
	_spawn_blood_mist_cloud(tree, root, center, Vector3.UP, true)

	# Radial wall/floor/ceiling blood spatters + expanding pool
	if root is Node3D:
		var space: PhysicsDirectSpaceState3D = (root as Node3D).get_world_3d().direct_space_state
		if space != null:
			var dirs: Array[Vector3] = [
				Vector3.DOWN, Vector3.UP,
				Vector3(1, -0.2, 0).normalized(), Vector3(-1, -0.2, 0).normalized(),
				Vector3(0, -0.2, 1).normalized(), Vector3(0, -0.2, -1).normalized(),
				Vector3(1, 0.2, 1).normalized(), Vector3(-1, 0.2, 1).normalized(),
				Vector3(1, 0.2, -1).normalized(), Vector3(-1, 0.2, -1).normalized(),
			]
			for d in dirs:
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(center, center + d * 4.5, 1)
				var hit: Dictionary = space.intersect_ray(q)
				if not hit.is_empty():
					var p: Vector3 = hit["position"]
					var n: Vector3 = hit["normal"]
					_add_surface_stain(root, p, n, randf_range(1.25, 1.95), _get_blood_splat_texture())
					if d == Vector3.DOWN:
						spawn_blood_pool(root, p, randf_range(4.2, 5.4))
						for _gs in range(2):
							var g_ang: float = randf_range(0.0, TAU)
							var g_dist: float = randf_range(0.85, 1.65)
							spawn_blood_pool(root, p + Vector3(cos(g_ang) * g_dist, 0.002 * (_gs + 1), sin(g_ang) * g_dist), randf_range(2.2, 3.0))

	# Physical flying gore/bone chunks
	for i in range(9):
		var rb := RigidBody3D.new()
		rb.name = "GoreChunk_%d" % i
		rb.mass = randf_range(0.7, 1.4)
		rb.gravity_scale = 1.8
		rb.collision_layer = 8
		rb.collision_mask = 1 | 8
		rb.add_to_group("physics_props")
		root.add_child(rb)
		rb.global_position = center + Vector3(randf_range(-0.22, 0.22), randf_range(-0.15, 0.28), randf_range(-0.22, 0.22))

		var col := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.08
		col.shape = sp
		rb.add_child(col)

		var meat := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(0.08, 0.16), randf_range(0.07, 0.14), randf_range(0.09, 0.18))
		meat.mesh = bm
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.45, 0.02, 0.03).lerp(gib_color, 0.28)
		mm.roughness = 0.28
		meat.material_override = mm
		rb.add_child(meat)

		if i % 2 == 0:
			var bone_tip := MeshInstance3D.new()
			var bmesh := CylinderMesh.new()
			bmesh.top_radius = 0.018
			bmesh.bottom_radius = 0.024
			bmesh.height = 0.10
			bone_tip.mesh = bmesh
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.90, 0.86, 0.78)
			bmat.roughness = 0.5
			bone_tip.material_override = bmat
			bone_tip.position = Vector3(0.0, 0.05, 0.0)
			rb.add_child(bone_tip)

		var launch: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(0.25, 0.95), randf_range(-1.0, 1.0)).normalized()
		rb.linear_velocity = launch * randf_range(6.0, 15.0)
		rb.angular_velocity = Vector3(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		var wr_rb: WeakRef = weakref(rb)
		tree.create_timer(20.0).timeout.connect(func() -> void:
			var obj: Variant = wr_rb.get_ref()
			if obj != null and is_instance_valid(obj):
				(obj as Node).queue_free()
		)

static func spawn_scorch_mark(root: Node, pos: Vector3, normal: Vector3, size_m: float = 2.6) -> void:
	_add_surface_stain(root, pos, normal, size_m, get_scorch_texture())

static func _fit_stain_to_surface(space: PhysicsDirectSpaceState3D, pos: Vector3, normal: Vector3, desired_size: float) -> Dictionary:
	var n: Vector3 = normal.normalized()
	if n.length_squared() < 0.01:
		n = Vector3.UP
	var ref: Vector3 = Vector3.UP if absf(n.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var x_axis: Vector3 = ref.cross(n).normalized()
	var y_axis: Vector3 = n.cross(x_axis).normalized()
	if absf(n.y) < 0.55:
		y_axis = (Vector3.UP - n * Vector3.UP.dot(n)).normalized()
		x_axis = y_axis.cross(n).normalized()

	var half: float = desired_size * 0.48
	var ok_pos_x: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + x_axis * half + n * 0.08, pos + x_axis * half - n * 0.18, 1)).is_empty()
	var ok_neg_x: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(pos - x_axis * half + n * 0.08, pos - x_axis * half - n * 0.18, 1)).is_empty()
	var ok_pos_y: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + y_axis * half + n * 0.08, pos + y_axis * half - n * 0.18, 1)).is_empty()
	var ok_neg_y: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(pos - y_axis * half + n * 0.08, pos - y_axis * half - n * 0.18, 1)).is_empty()

	var center: Vector3 = pos
	var fit_w: float = desired_size
	var fit_h: float = desired_size
	if not ok_pos_x and not ok_neg_x:
		fit_w *= 0.42
	elif not ok_pos_x:
		fit_w *= 0.62
		center -= x_axis * (desired_size * 0.19)
	elif not ok_neg_x:
		fit_w *= 0.62
		center += x_axis * (desired_size * 0.19)

	if not ok_pos_y and not ok_neg_y:
		fit_h *= 0.42
	elif not ok_pos_y:
		fit_h *= 0.62
		center -= y_axis * (desired_size * 0.19)
	elif not ok_neg_y:
		fit_h *= 0.62
		center += y_axis * (desired_size * 0.19)

	return {
		"valid": (fit_w >= 0.24 and fit_h >= 0.24),
		"pos": center,
		"size": Vector2(fit_w, fit_h),
		"x_axis": x_axis,
		"y_axis": y_axis,
		"normal": n,
	}


static func _add_fitted_surface_stain(space: PhysicsDirectSpaceState3D, root: Node, pos: Vector3, normal: Vector3, desired_size: float, tex: Texture2D) -> void:
	if space == null:
		_add_surface_stain(root, pos, normal, desired_size, tex)
		return
	var fit: Dictionary = _fit_stain_to_surface(space, pos, normal, desired_size)
	if not bool(fit.get("valid", false)):
		return
	_add_surface_stain_ex(root, fit["pos"] as Vector3, fit["normal"] as Vector3, fit["size"] as Vector2, fit["x_axis"] as Vector3, fit["y_axis"] as Vector3, tex)


static func _add_surface_stain(root: Node, pos: Vector3, normal: Vector3, size_m: float, tex: Texture2D) -> void:
	var n: Vector3 = normal.normalized()
	if n.length_squared() < 0.01:
		n = Vector3.UP
	var ref: Vector3 = Vector3.UP if absf(n.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var x_axis: Vector3 = ref.cross(n).normalized()
	var y_axis: Vector3 = n.cross(x_axis).normalized()
	_add_surface_stain_ex(root, pos, n, Vector2(size_m, size_m), x_axis, y_axis, tex)


static func _add_surface_stain_ex(root: Node, pos: Vector3, n: Vector3, size_vec: Vector2, x_axis: Vector3, y_axis: Vector3, tex: Texture2D) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size_vec
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var is_blood_tex: bool = (_splat_variants.has(tex) or tex == _spill_tex or tex == _get_blood_splat_texture() or tex == _get_blood_spill_texture())
	if is_blood_tex:
		var smat := ShaderMaterial.new()
		smat.shader = _get_blood_surface_shader()
		smat.set_shader_parameter("mask_tex", tex)
		smat.set_shader_parameter("noise_tex", _get_noise_texture())
		smat.set_shader_parameter("tint", Color(0.62, 0.018, 0.022, 0.95))
		smat.set_shader_parameter("spread_progress", 0.92)
		mi.material_override = smat
	else:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.94)
		mat.roughness = 0.08
		mat.metallic = 0.08
		mat.metallic_specular = 0.85
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat

	root.add_child(mi)
	mi.global_position = pos + n * 0.018
	var is_drip: bool = (tex == _spill_tex and absf(n.y) < 0.55)
	if is_drip:
		mi.global_transform.basis = Basis(x_axis, y_axis, n)
	else:
		mi.global_transform.basis = Basis(x_axis, y_axis, n).rotated(n, randf_range(0.0, TAU))

	_decals.append(mi)
	while _decals.size() > max_decals_limit:
		var old: Node = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()

static func is_point_in_blood_pool(tree: SceneTree, pos: Vector3) -> bool:
	if tree == null:
		return false
	for bp in tree.get_nodes_in_group("blood_pools"):
		if not is_instance_valid(bp) or not (bp is Node3D):
			continue
		var bp_n := bp as Node3D
		if absf(bp_n.global_position.y - pos.y) > 0.65:
			continue
		var r: float = float(bp_n.get_meta("pool_size", 1.6)) * 0.48
		if Vector2(bp_n.global_position.x - pos.x, bp_n.global_position.z - pos.z).length() <= r:
			return true
	return false


static func spawn_bloody_footprint(root: Node, pos: Vector3, yaw: float, is_left: bool, alpha_strength: float = 0.85) -> void:
	if root == null:
		return
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.32)
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = decal_cull_dist
	mi.visibility_range_end_margin = 4.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.add_to_group("blood_footprints")
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_footprint_texture()
	mat.albedo_color = Color(0.88, 0.05, 0.055, clampf(alpha_strength, 0.14, 0.92))
	mat.roughness = 0.10
	mat.metallic_specular = 0.85
	mat.emission_enabled = true
	mat.emission = Color(0.28, 0.01, 0.012)
	mat.emission_energy_multiplier = 0.40 * clampf(alpha_strength, 0.15, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	root.add_child(mi)
	var lat: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw)) * (-0.11 if is_left else 0.11)
	mi.global_position = pos + lat + Vector3(0.0, 0.017, 0.0)
	mi.global_transform.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP).rotated(Vector3.UP, yaw)
	_decals.append(mi)
	while _decals.size() > max_decals_limit:
		var old: Node = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()


static func _get_blood_splat_texture() -> Texture2D:
	if _splat_variants.is_empty():
		for seed_i in [101, 202, 303]:
			_splat_variants.append(_generate_organic_splat_texture(seed_i))
	return _splat_variants[randi() % _splat_variants.size()]


static func _generate_organic_splat_texture(seed_val: int) -> Texture2D:
	var sz: int = 256
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.frequency = 0.036
	var fine := FastNoiseLite.new()
	fine.seed = seed_val + 77
	fine.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fine.frequency = 0.14
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 313
	var blotches: Array[Dictionary] = []
	for _bi in range(5):
		var ba: float = rng.randf_range(0.0, TAU)
		var bd: float = rng.randf_range(0.04, 0.28)
		blotches.append({
			"c": Vector2(cos(ba) * bd, sin(ba) * bd),
			"r": rng.randf_range(0.14, 0.28),
		})
	var drops: Array[Dictionary] = []
	for _di in range(44):
		var a: float = rng.randf_range(0.0, TAU)
		var d_r: float = rng.randf_range(0.24, 0.88)
		drops.append({
			"pos": Vector2(cos(a) * d_r, sin(a) * d_r),
			"rad": rng.randf_range(0.008, 0.032),
		})
	var c: Vector2 = Vector2(sz * 0.5, sz * 0.5)
	for y in range(sz):
		for x in range(sz):
			var p: Vector2 = (Vector2(float(x), float(y)) - c) / (sz * 0.48)
			var warp := Vector2(noise.get_noise_2d(float(x), float(y)), noise.get_noise_2d(float(x) + 91.0, float(y) + 47.0)) * 0.18
			var pw: Vector2 = p + warp
			var min_d: float = pw.length() / 0.28
			for bl in blotches:
				min_d = minf(min_d, pw.distance_to(bl["c"] as Vector2) / float(bl["r"]))
			var core_mask: float = clampf((0.95 - min_d) * 7.0, 0.0, 1.0)
			var drop_mask: float = 0.0
			for dr in drops:
				var dd: float = p.distance_to(dr["pos"] as Vector2)
				if dd < float(dr["rad"]):
					drop_mask = maxf(drop_mask, clampf((1.0 - dd / float(dr["rad"])) * 3.5, 0.0, 1.0))
			var alpha: float = maxf(core_mask, drop_mask)
			if alpha > 0.02:
				var fv: float = fine.get_noise_2d(float(x), float(y)) * 0.10
				var red_v: float = clampf(0.68 + fv, 0.45, 0.86)
				img.set_pixel(x, y, Color(red_v, 0.022, 0.026, alpha * 0.95))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(img)


static func _get_blood_spill_texture() -> Texture2D:
	if _spill_tex != null:
		return _spill_tex
	var sz: int = 256
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 777
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.frequency = 0.045
	var rivulets: Array[Dictionary] = [
		{"x": -0.22, "len": 0.78, "w": 0.032},
		{"x": -0.06, "len": 0.88, "w": 0.042},
		{"x": 0.10, "len": 0.82, "w": 0.036},
		{"x": 0.25, "len": 0.68, "w": 0.026},
	]
	for y in range(sz):
		for x in range(sz):
			var u: float = (float(x) / float(sz) - 0.5) * 2.0
			var v: float = float(y) / float(sz)
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.16
			var top_splash: float = clampf((0.36 + n - Vector2(u * 0.72, (v - 0.24) * 1.45).length()) * 7.5, 0.0, 1.0)
			var drip_a: float = 0.0
			if v >= 0.22:
				for rv in rivulets:
					var rx: float = float(rv["x"]) + sin(v * 14.0 + n * 5.0) * 0.035
					var rlen: float = float(rv["len"]) + n * 0.12
					if v <= rlen:
						var rw: float = float(rv["w"]) * (1.0 - clampf((v - 0.22) / maxf(rlen - 0.22, 0.1), 0.0, 0.65))
						drip_a = maxf(drip_a, clampf((rw - absf(u - rx)) * 28.0, 0.0, 1.0))
						var tip_d: float = Vector2(u - rx, (v - rlen) * 1.4).length()
						drip_a = maxf(drip_a, clampf((rw * 1.4 - tip_d) * 24.0, 0.0, 1.0))
			var alpha: float = maxf(top_splash, drip_a)
			if alpha > 0.02:
				var red_v: float = clampf(0.66 + n * 0.22, 0.44, 0.84)
				img.set_pixel(x, y, Color(red_v, 0.022, 0.026, alpha * 0.94))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	_spill_tex = ImageTexture.create_from_image(img)
	return _spill_tex


static func _get_blood_pool_texture() -> Texture2D:
	if _pool_tex != null:
		return _pool_tex
	var sz: int = 256
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 404
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.frequency = 0.028
	var lobes: Array[Dictionary] = [
		{"c": Vector2(0.0, 0.0), "r": 0.44},
		{"c": Vector2(0.24, -0.14), "r": 0.30},
		{"c": Vector2(-0.22, 0.18), "r": 0.28},
		{"c": Vector2(0.10, 0.28), "r": 0.24},
	]
	var c: Vector2 = Vector2(sz * 0.5, sz * 0.5)
	for y in range(sz):
		for x in range(sz):
			var p: Vector2 = (Vector2(float(x), float(y)) - c) / (sz * 0.48)
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.24
			var min_d: float = 9.0
			for lb in lobes:
				var ld: float = p.distance_to(lb["c"] as Vector2) / float(lb["r"]) - n
				min_d = minf(min_d, ld)
			var alpha: float = clampf((0.92 - min_d) * 7.5, 0.0, 1.0)
			if alpha > 0.02:
				var edge: float = clampf((0.92 - min_d) * 2.5, 0.0, 1.0)
				var red_v: float = clampf(lerpf(0.84, 0.46, edge) + n * 0.18, 0.38, 0.94)
				img.set_pixel(x, y, Color(red_v, 0.028, 0.032, alpha * 0.96))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	_pool_tex = ImageTexture.create_from_image(img)
	return _pool_tex


static func _get_footprint_texture() -> Texture2D:
	if _footprint_tex != null:
		return _footprint_tex
	var w: int = 64
	var h: int = 128
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var u: float = (float(x) / float(w) - 0.5) * 2.0
			var v: float = float(y) / float(h)
			var sole: float = 0.0
			if v >= 0.08 and v <= 0.58:
				var sw: float = 0.68 * sin(clampf((v - 0.08) / 0.50, 0.0, 1.0) * PI * 0.9 + 0.15)
				if absf(u) <= sw:
					sole = 1.0
			elif v >= 0.66 and v <= 0.92:
				if absf(u) <= 0.48:
					sole = 1.0
			if sole > 0.5 and ((y / 4) % 2 == 0 or absf(u) > 0.2):
				img.set_pixel(x, y, Color(0.88, 0.04, 0.045, 0.92))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	_footprint_tex = ImageTexture.create_from_image(img)
	return _footprint_tex

static func _get_droplet_texture() -> Texture2D:
	if _droplet_tex != null:
		return _droplet_tex
	var sz: int = 32
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: Vector2 = Vector2(sz * 0.5, sz * 0.5)
	for y in range(sz):
		for x in range(sz):
			var d: float = (Vector2(float(x), float(y)) - c).length() / (sz * 0.45)
			var a: float = clampf((1.0 - d) * 2.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.88, 0.06, 0.06, a))
	_droplet_tex = ImageTexture.create_from_image(img)
	return _droplet_tex

static func get_scorch_texture() -> Texture2D:
	if _scorch_tex != null:
		return _scorch_tex
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 910
	var c: Vector2 = Vector2(sz * 0.5, sz * 0.5)
	for y in range(sz):
		for x in range(sz):
			var p: Vector2 = Vector2(float(x), float(y)) - c
			var r: float = p.length() / (sz * 0.46)
			var ang: float = atan2(p.y, p.x)
			var lobe: float = 0.85 + 0.15 * sin(ang * 7.0) + 0.10 * cos(ang * 11.0)
			var d: float = r / lobe
			var alpha: float = clampf((1.0 - d) * 1.8, 0.0, 1.0)
			alpha = alpha * alpha
			if alpha > 0.01:
				var v: float = rng.randf_range(0.03, 0.11)
				img.set_pixel(x, y, Color(v, v * 0.9, v * 0.85, alpha * 0.88))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	_scorch_tex = ImageTexture.create_from_image(img)
	return _scorch_tex
