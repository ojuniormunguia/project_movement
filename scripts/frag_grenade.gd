class_name FragGrenade
extends RigidBody3D

@export var fuse_time: float = 2.5
@export var blast_radius: float = 8.5
@export var lethal_core_radius: float = 3.5
@export var blast_damage: float = 140.0
@export var blast_impulse: float = 36.0

var thrower: Node = null
var is_enemy_grenade: bool = false
var _fuse_remaining: float = 2.5
var _detonated: bool = false
var _blink_light: OmniLight3D = null
var _beep_timer: float = 0.0

func _ready() -> void:
	if is_enemy_grenade:
		fuse_time = 3.8
		add_to_group("active_enemy_grenades")
	_fuse_remaining = fuse_time
	mass = 0.45
	gravity_scale = 1.6
	collision_layer = 8
	collision_mask = 1 | 8
	continuous_cd = true

	var phys_mat: PhysicsMaterial = PhysicsMaterial.new()
	phys_mat.bounce = 0.35
	phys_mat.friction = 0.65
	physics_material_override = phys_mat

	var col: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.07
	col.shape = sphere
	add_child(col)

	var body_mi: MeshInstance3D = MeshInstance3D.new()
	var body_mesh: SphereMesh = SphereMesh.new()
	body_mesh.radius = 0.065
	body_mesh.height = 0.13
	body_mi.mesh = body_mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.28, 0.16)
	mat.roughness = 0.55
	body_mi.material_override = mat
	add_child(body_mi)

	var cap_mi: MeshInstance3D = MeshInstance3D.new()
	var cap_mesh: CylinderMesh = CylinderMesh.new()
	cap_mesh.top_radius = 0.024
	cap_mesh.bottom_radius = 0.028
	cap_mesh.height = 0.03
	cap_mi.mesh = cap_mesh
	cap_mi.position = Vector3(0.0, 0.07, 0.0)
	var cap_mat: StandardMaterial3D = StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.65, 0.66, 0.68)
	cap_mat.metallic = 0.7
	cap_mi.material_override = cap_mat
	add_child(cap_mi)

	_blink_light = OmniLight3D.new()
	_blink_light.light_color = Color(1.0, 0.25, 0.08)
	_blink_light.light_energy = 1.6
	_blink_light.omni_range = 1.6
	_blink_light.position = Vector3(0.0, 0.09, 0.0)
	add_child(_blink_light)

func _physics_process(delta: float) -> void:
	if _detonated:
		return
	_fuse_remaining -= delta
	var progress: float = 1.0 - clampf(_fuse_remaining / maxf(fuse_time, 0.1), 0.0, 1.0)
	if _blink_light != null:
		var freq: float = lerpf(4.0, 18.0, progress)
		_blink_light.visible = sin(_fuse_remaining * TAU * freq) > 0.0
		if is_enemy_grenade:
			_blink_light.light_energy = 5.5
	if is_enemy_grenade:
		_beep_timer -= delta
		if _beep_timer <= 0.0:
			SFXManager.play_3d(get_tree(), "grenade_beep", global_position, -4.0, 0.04)
			_beep_timer = lerpf(0.55, 0.14, progress)
	if _fuse_remaining <= 0.0:
		_detonate()

func _detonate() -> void:
	if _detonated:
		return
	_detonated = true
	var center: Vector3 = global_position
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		SFXManager.play_3d(tree, "explosion", center, 3.0, 0.06)
		_spawn_explosion_vfx(tree, tree.current_scene, center)
		_apply_blast_forces(tree, center)
		var squad := tree.get_first_node_in_group("squad_coordinator") as SquadCoordinator
		if squad != null:
			squad.broadcast_noise(center, 34.0)
	queue_free()

func _compute_los_attenuation(space: PhysicsDirectSpaceState3D, center: Vector3, target_pos: Vector3) -> float:
	if space == null:
		return 1.0
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.25, target_pos, 1)
	if not space.intersect_ray(q).is_empty():
		return 0.38
	return 1.0


func _apply_blast_forces(tree: SceneTree, center: Vector3) -> void:
	var r2: float = blast_radius * blast_radius
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

	for grp in ["enemies", "player"]:
		for n in tree.get_nodes_in_group(grp):
			if n is Node3D and n.has_method("take_hit"):
				var pos: Vector3 = (n as Node3D).global_position + Vector3(0.0, 0.9, 0.0)
				var d2: float = center.distance_squared_to(pos)
				if d2 <= r2:
					var dist: float = sqrt(d2)
					var los_mult: float = _compute_los_attenuation(space, center, pos)
					var falloff: float = pow(clampf(1.0 - dist / blast_radius, 0.0, 1.0), 1.35) * los_mult
					var imp_mag: float = lerpf(8.0, 38.0, falloff)
					var dmg: float = (999.0 if (dist <= lethal_core_radius and los_mult > 0.5) else lerpf(18.0, 82.0, falloff))
					var dir: Vector3 = ((pos - center) + Vector3.UP * 0.55).normalized()
					var torque: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized() * (6.0 * maxf(falloff, 0.25))
					var can_dismember: bool = (dist <= 6.5 and los_mult > 0.5)
					var sever_candidates: Array[String] = ["DEF-head", "DEF-upper_arm.L", "DEF-upper_arm.R", "DEF-thigh.L", "DEF-thigh.R"]
					var hit_bone: String = sever_candidates[randi() % sever_candidates.size()] if can_dismember else "DEF-spine.002"
					n.take_hit(dmg, pos, dir, hit_bone, imp_mag, torque, 3, can_dismember)
					if dist <= 2.4 and los_mult > 0.5 and n is EnemyAI:
						var extra_bone: String = sever_candidates[(randi() + 1) % sever_candidates.size()]
						n.take_hit(40.0, pos, dir, extra_bone, imp_mag * 0.6, torque, 3, true)
					var rag_var: Variant = n.get("ragdoll")
					if rag_var is SoftRagdollController:
						(rag_var as SoftRagdollController).apply_explosion_launch(center, imp_mag)
				elif n is PlayerController and d2 <= 18.0 * 18.0:
					var p_dist: float = sqrt(d2)
					if (n as Node).has_method("add_camera_shake"):
						(n as PlayerController).add_camera_shake(clampf(1.0 - p_dist / 18.0, 0.0, 1.0) * 0.85)
				if n is PlayerController and d2 <= r2:
					if (n as Node).has_method("add_camera_shake"):
						(n as PlayerController).add_camera_shake(0.85)

	# Massive radial push on office RigidBody3D props & dead ragdoll corpses with LOS & off-center torque
	if space != null:
		var shape: SphereShape3D = SphereShape3D.new()
		shape.radius = blast_radius
		var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis.IDENTITY, center)
		q.collision_mask = 1 | 8
		var hits: Array[Dictionary] = space.intersect_shape(q, 96)
		for h in hits:
			var col: Object = h["collider"]
			if col == self:
				continue
			if col is PhysicalBone3D:
				var pb: PhysicalBone3D = col as PhysicalBone3D
				var d: Vector3 = pb.global_position - center
				var dist: float = d.length()
				var los_m: float = _compute_los_attenuation(space, center, pb.global_position)
				var t_pb: float = pow(clampf(1.0 - dist / blast_radius, 0.0, 1.0), 1.3) * los_m
				var dir: Vector3 = (d + Vector3.UP * 0.65).normalized()
				PhysicsServer3D.body_set_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)
				pb.apply_central_impulse(dir * lerpf(6.0, 26.0, t_pb))
			elif col is RigidBody3D:
				var rb: RigidBody3D = col as RigidBody3D
				var d: Vector3 = rb.global_position - center
				var dist: float = d.length()
				var los_m: float = _compute_los_attenuation(space, center, rb.global_position)
				var t_rb: float = pow(clampf(1.0 - dist / blast_radius, 0.0, 1.0), 1.35) * los_m
				var dir: Vector3 = (d + Vector3.UP * 0.62).normalized()
				var imp: float = lerpf(8.0, 34.0, t_rb) * clampf(rb.mass / 4.5, 0.70, 2.2)
				var off_center: Vector3 = Vector3(randf_range(-0.18, 0.18), randf_range(-0.18, 0.18), randf_range(-0.18, 0.18))
				rb.sleeping = false
				rb.apply_impulse(dir * imp, off_center)
				rb.angular_velocity += Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)) * maxf(t_rb, 0.2)

	for dw in tree.get_nodes_in_group("destructible_walls"):
		if dw is DestructibleWall:
			var dw_node := dw as DestructibleWall
			var d_dw: Vector3 = dw_node.global_position - center
			if d_dw.length() <= blast_radius:
				dw_node.damage_wall(120.0, dw_node.global_position, d_dw.normalized(), 24.0)

	for df in tree.get_nodes_in_group("destructible_furniture"):
		if df.has_method("damage_furniture"):
			var d_df: Vector3 = (df as Node3D).global_position - center
			if d_df.length() <= blast_radius:
				df.damage_furniture(120.0, (df as Node3D).global_position, d_df.normalized(), 24.0)

func _spawn_explosion_vfx(tree: SceneTree, root: Node, center: Vector3) -> void:
	# 1. Expanding fiery orange/yellow fireball + white-hot inner core
	var fireball := MeshInstance3D.new()
	var fb_sphere := SphereMesh.new()
	fb_sphere.radius = 0.45
	fb_sphere.height = 0.90
	fireball.mesh = fb_sphere
	var fb_mat := StandardMaterial3D.new()
	fb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fb_mat.albedo_color = Color(1.0, 0.45, 0.08, 0.92)
	fb_mat.emission_enabled = true
	fb_mat.emission = Color(1.0, 0.52, 0.10)
	fb_mat.emission_energy_multiplier = 4.0
	fb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fireball.material_override = fb_mat
	root.add_child(fireball)
	fireball.global_position = center + Vector3.UP * 0.15
	fireball.scale = Vector3.ONE * 0.3
	var tw_fb := fireball.create_tween()
	tw_fb.set_parallel(true)
	tw_fb.tween_property(fireball, "scale", Vector3.ONE * 7.5, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_fb.tween_property(fb_mat, "albedo_color:a", 0.0, 0.26)
	tw_fb.set_parallel(false)
	tw_fb.tween_callback(fireball.queue_free)

	var core := MeshInstance3D.new()
	var core_sphere := SphereMesh.new()
	core_sphere.radius = 0.32
	core_sphere.height = 0.64
	core.mesh = core_sphere
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.96, 0.68, 0.98)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core.material_override = core_mat
	root.add_child(core)
	core.global_position = center + Vector3.UP * 0.15
	core.scale = Vector3.ONE * 0.5
	var tw_core := core.create_tween()
	tw_core.set_parallel(true)
	tw_core.tween_property(core, "scale", Vector3.ONE * 4.5, 0.14)
	tw_core.tween_property(core_mat, "albedo_color:a", 0.0, 0.14)
	tw_core.set_parallel(false)
	tw_core.tween_callback(core.queue_free)

	# 1b. Expanding pressure shockwave ring
	var ring := MeshInstance3D.new()
	ring.name = "BlastShockwaveRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.56
	ring.mesh = torus
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.76, 0.35, 0.85)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rmat
	root.add_child(ring)
	ring.global_position = center + Vector3.UP * 0.12
	ring.scale = Vector3(0.4, 0.25, 0.4)
	var tw_r := ring.create_tween()
	tw_r.set_parallel(true)
	tw_r.tween_property(ring, "scale", Vector3(14.0, 0.25, 14.0), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_r.tween_property(rmat, "albedo_color:a", 0.0, 0.26)
	tw_r.set_parallel(false)
	tw_r.tween_callback(ring.queue_free)

	# 1c. Flying charred debris chunks
	var debris := CPUParticles3D.new()
	debris.one_shot = true
	debris.explosiveness = 0.95
	debris.amount = 22
	debris.lifetime = 0.85
	debris.emitting = true
	debris.direction = Vector3.UP
	debris.spread = 140.0
	debris.initial_velocity_min = 6.5
	debris.initial_velocity_max = 15.0
	debris.gravity = Vector3(0.0, -18.0, 0.0)
	var db_box := BoxMesh.new()
	db_box.size = Vector3(0.10, 0.08, 0.12)
	var db_mat := StandardMaterial3D.new()
	db_mat.albedo_color = Color(0.14, 0.13, 0.12)
	db_box.material = db_mat
	debris.mesh = db_box
	root.add_child(debris)
	debris.global_position = center + Vector3.UP * 0.2
	var wr_db: WeakRef = weakref(debris)
	tree.create_timer(1.4).timeout.connect(func() -> void:
		var obj: Variant = wr_db.get_ref()
		if obj != null and is_instance_valid(obj):
			(obj as Node).queue_free()
	)

	# 2. Bright OmniLight3D flash
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.20)
	light.light_energy = 12.0
	light.omni_range = 16.0
	root.add_child(light)
	light.global_position = center + Vector3.UP * 0.45
	var tw_l: Tween = light.create_tween()
	tw_l.tween_property(light, "light_energy", 0.0, 0.30)
	tw_l.tween_callback(light.queue_free)

	# 3. Billowing dark smoke CPUParticles3D
	var smoke := CPUParticles3D.new()
	smoke.one_shot = true
	smoke.explosiveness = 0.85
	smoke.amount = 24
	smoke.lifetime = 1.25
	smoke.emitting = true
	smoke.direction = Vector3.UP
	smoke.spread = 110.0
	smoke.initial_velocity_min = 1.8
	smoke.initial_velocity_max = 5.2
	smoke.gravity = Vector3(0.0, 2.2, 0.0)
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 2.0
	var smoke_quad := QuadMesh.new()
	smoke_quad.size = Vector2(0.65, 0.65)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.albedo_texture = BloodVFX.get_scorch_texture()
	smoke_mat.albedo_color = Color(0.16, 0.15, 0.14, 0.68)
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_mat.billboard_keep_scale = true
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smoke_quad.material = smoke_mat
	smoke.mesh = smoke_quad
	root.add_child(smoke)
	smoke.global_position = center + Vector3.UP * 0.25

	# 4. Glowing flying sparks CPUParticles3D
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.amount = 36
	sparks.lifetime = 0.65
	sparks.emitting = true
	sparks.direction = Vector3.UP
	sparks.spread = 150.0
	sparks.initial_velocity_min = 8.0
	sparks.initial_velocity_max = 18.0
	sparks.gravity = Vector3(0.0, -16.0, 0.0)
	sparks.scale_amount_min = 0.45
	sparks.scale_amount_max = 1.15
	var spark_quad := QuadMesh.new()
	spark_quad.size = Vector2(0.12, 0.12)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(1.0, 0.72, 0.18, 0.98)
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spark_mat.billboard_keep_scale = true
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_quad.material = spark_mat
	sparks.mesh = spark_quad
	root.add_child(sparks)
	sparks.global_position = center + Vector3.UP * 0.2
	tree.create_timer(1.5).timeout.connect(func() -> void:
		if is_instance_valid(smoke):
			smoke.queue_free()
		if is_instance_valid(sparks):
			sparks.queue_free()
	)

	# 5. Floor scorch mark
	if root is Node3D:
		var space := (root as Node3D).get_world_3d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.5, center + Vector3.DOWN * 3.0, 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				BloodVFX.spawn_scorch_mark(root, hit["position"], hit["normal"], 2.8)
