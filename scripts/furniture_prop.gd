class_name FurnitureProp
extends StaticBody3D
## Data-driven furniture prop spawned from res://assets/objects/furniture.json.
## Supports interactable seats/couches, optional destructibility, and automatic clutter placement.

var furniture_id: String = ""
var furniture_label: String = "FURNITURE"
var furniture_type: String = "decor"
var destructible: bool = false
var max_health: float = 40.0
var health: float = 40.0
var break_material: String = "wood"
var interactable: bool = false
var seat_offset: Vector3 = Vector3(0.0, 0.48, 0.0)
var seat_yaw_deg: float = 0.0
var world_size: Vector3 = Vector3(0.8, 0.8, 0.8)

var _broken: bool = false
var _visual_mat: StandardMaterial3D = null
var _base_albedo: Color = Color.WHITE
var _mesh_root: Node3D = null


static func spawn_from_def(parent: Node3D, def: Dictionary, pos: Vector3, yaw: float = 0.0) -> FurnitureProp:
	var fp := FurnitureProp.new()
	fp.furniture_id = str(def.get("id", "furniture"))
	fp.furniture_label = str(def.get("label", fp.furniture_id.to_upper()))
	fp.furniture_type = str(def.get("type", "decor"))
	fp.destructible = bool(def.get("destructible", false))
	fp.max_health = maxf(5.0, float(def.get("health", 40.0)))
	fp.health = fp.max_health
	fp.break_material = str(def.get("break_material", "wood"))
	fp.interactable = bool(def.get("interactable", false))
	fp.seat_offset = ObjectRegistry.parse_vec3(def.get("seat_offset", [0.0, 0.48, 0.0]), Vector3(0.0, 0.48, 0.0))
	fp.seat_yaw_deg = float(def.get("seat_yaw_deg", 0.0))
	fp.name = "Furniture_%s_%d" % [fp.furniture_id, randi() % 100000]

	fp.collision_layer = 1
	fp.collision_mask = 0
	fp.add_to_group("club_furniture")
	if fp.interactable:
		fp.add_to_group("interactable_seats")
	if fp.destructible:
		fp.add_to_group("destructible_furniture")

	fp._mesh_root = Node3D.new()
	fp._mesh_root.name = "VisualRoot"
	fp.add_child(fp._mesh_root)

	var fallback_sz: Vector3 = ObjectRegistry.parse_vec3(def.get("size", [0.8, 0.8, 0.8]), Vector3(0.8, 0.8, 0.8))
	var has_custom_model: bool = str(def.get("model", "")) != "" and ObjectRegistry.load_model_mesh(str(def.get("model", ""))) != null
	if has_custom_model:
		var box_fb := BoxMesh.new()
		box_fb.size = fallback_sz
		var vis: Dictionary = ObjectRegistry.build_mesh_visual(def, box_fb, true)
		var mi := vis["mesh_instance"] as MeshInstance3D
		fp._visual_mat = vis["material"] as StandardMaterial3D
		fp._base_albedo = fp._visual_mat.albedo_color
		fp.world_size = vis["world_size"] as Vector3
		fp._mesh_root.add_child(mi)
	else:
		fp.world_size = Vector3(maxf(fallback_sz.x, 0.2), maxf(fallback_sz.y, 0.2), maxf(fallback_sz.z, 0.2))
		fp._build_procedural_furniture_visual(def)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = fp.world_size
	col.shape = bs
	col.position = Vector3(0.0, fp.world_size.y * 0.5, 0.0)
	fp.add_child(col)

	# Carve out of NavMesh even when thin (e.g. 0.18m privacy glass divider); skip per-frame RVO on static furniture
	var obs := NavigationObstacle3D.new()
	obs.name = "NavObstacle"
	obs.affect_navigation_mesh = true
	obs.carve_navigation_mesh = true
	obs.height = maxf(fp.world_size.y, 1.6)
	obs.avoidance_enabled = false
	obs.radius = maxf(maxf(fp.world_size.x, fp.world_size.z) * 0.5, 0.35)
	var hx: float = maxf(fp.world_size.x * 0.5 + 0.14, 0.30)
	var hz: float = maxf(fp.world_size.z * 0.5 + 0.14, 0.30)
	obs.vertices = PackedVector3Array([
		Vector3(-hx, 0.0, -hz),
		Vector3(hx, 0.0, -hz),
		Vector3(hx, 0.0, hz),
		Vector3(-hx, 0.0, hz),
	])
	fp.add_child(obs)

	parent.add_child(fp)
	fp.global_position = pos
	fp.rotation.y = yaw
	for mc in fp._mesh_root.find_children("*", "MeshInstance3D", true, false):
		if mc is MeshInstance3D:
			var fmi := mc as MeshInstance3D
			fmi.visibility_range_end = 34.0
			fmi.visibility_range_end_margin = 5.0
			fmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	if bool(def.get("spawn_clutter_on_top", false)):
		fp._spawn_top_clutter(parent)

	return fp


func _build_procedural_furniture_visual(def: Dictionary) -> void:
	var mat := StandardMaterial3D.new()
	var tint: Color = ObjectRegistry.parse_color(def.get("tint", [0.55, 0.55, 0.62]), Color(0.55, 0.55, 0.62))
	if break_material == "glass":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.a = 0.44
	mat.albedo_color = tint
	mat.roughness = float(def.get("roughness", 0.45))
	mat.metallic = float(def.get("metallic", 0.15))
	var emit_e: float = float(def.get("emission_energy", 0.0))
	if emit_e > 0.0:
		mat.emission_enabled = true
		mat.emission = ObjectRegistry.parse_color(def.get("emission", [0.0, 0.0, 0.0]), Color.BLACK)
		mat.emission_energy_multiplier = emit_e
	_visual_mat = mat
	_base_albedo = tint

	var leg_mat := StandardMaterial3D.new()
	leg_mat.albedo_color = Color(0.14, 0.15, 0.18)
	leg_mat.metallic = 0.65
	leg_mat.roughness = 0.35

	var w: float = world_size.x
	var h: float = world_size.y
	var d: float = world_size.z

	match furniture_type:
		"seat":
			var cyl := CylinderMesh.new()
			cyl.top_radius = minf(w, d) * 0.48
			cyl.bottom_radius = minf(w, d) * 0.44
			cyl.height = h * 0.18
			_add_part(cyl, mat, Vector3(0.0, h * 0.64, 0.0))
			var stem := CylinderMesh.new()
			stem.top_radius = 0.045
			stem.bottom_radius = 0.055
			stem.height = h * 0.56
			_add_part(stem, leg_mat, Vector3(0.0, h * 0.28, 0.0))
			var base := CylinderMesh.new()
			base.top_radius = minf(w, d) * 0.36
			base.bottom_radius = minf(w, d) * 0.42
			base.height = 0.04
			_add_part(base, leg_mat, Vector3(0.0, 0.02, 0.0))
		"couch":
			var seat_b := BoxMesh.new()
			seat_b.size = Vector3(w, h * 0.44, d * 0.85)
			_add_part(seat_b, mat, Vector3(0.0, h * 0.22, d * 0.06))
			var back := BoxMesh.new()
			back.size = Vector3(w, h * 0.96, d * 0.24)
			_add_part(back, mat, Vector3(0.0, h * 0.48, -d * 0.36))
			var arm_l := BoxMesh.new()
			arm_l.size = Vector3(w * 0.10, h * 0.62, d * 0.85)
			_add_part(arm_l, mat, Vector3(-w * 0.45, h * 0.31, d * 0.06))
			_add_part(arm_l, mat, Vector3(w * 0.45, h * 0.31, d * 0.06))
		"table":
			var top := BoxMesh.new()
			top.size = Vector3(w, h * 0.12, d)
			_add_part(top, mat, Vector3(0.0, h - h * 0.06, 0.0))
			var ped := CylinderMesh.new()
			ped.top_radius = 0.07
			ped.bottom_radius = minf(w, d) * 0.28
			ped.height = h * 0.88
			_add_part(ped, leg_mat, Vector3(0.0, h * 0.44, 0.0))
		"bar_counter":
			var body := BoxMesh.new()
			body.size = Vector3(w, h * 0.88, d * 0.88)
			_add_part(body, mat, Vector3(0.0, h * 0.44, 0.0))
			var top_b := BoxMesh.new()
			top_b.size = Vector3(w * 1.02, h * 0.12, d)
			_add_part(top_b, leg_mat, Vector3(0.0, h - h * 0.06, 0.0))
		"cabinet":
			var cab := BoxMesh.new()
			cab.size = Vector3(w, h, d)
			_add_part(cab, leg_mat, Vector3(0.0, h * 0.5, 0.0))
			var scr := BoxMesh.new()
			scr.size = Vector3(w * 0.82, h * 0.36, 0.06)
			_add_part(scr, mat, Vector3(0.0, h * 0.64, d * 0.50))
		"decor":
			var pot := CylinderMesh.new()
			pot.top_radius = minf(w, d) * 0.46
			pot.bottom_radius = minf(w, d) * 0.36
			pot.height = h * 0.45
			_add_part(pot, leg_mat, Vector3(0.0, h * 0.225, 0.0))
			var bush := SphereMesh.new()
			bush.radius = minf(w, d) * 0.48
			bush.height = h * 0.60
			_add_part(bush, mat, Vector3(0.0, h * 0.66, 0.0))
		_:
			var panel := BoxMesh.new()
			panel.size = world_size
			_add_part(panel, mat, Vector3(0.0, h * 0.5, 0.0))


func _add_part(m: Mesh, mat: Material, local_pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = local_pos
	_mesh_root.add_child(mi)


func _spawn_top_clutter(parent: Node3D) -> void:
	var bottles: Array[Dictionary] = ObjectRegistry.get_throwables("", "bottle")
	if bottles.is_empty():
		return
	var count: int = 1 + (randi() % 2)
	for i in range(count):
		var chosen: Dictionary = ObjectRegistry.pick_weighted(bottles)
		var lx: float = randf_range(-world_size.x * 0.26, world_size.x * 0.26)
		var lz: float = randf_range(-world_size.z * 0.22, world_size.z * 0.22)
		var world_p: Vector3 = global_transform * Vector3(lx, world_size.y + 0.01, lz)
		ThrowableProp.spawn_from_def(parent, chosen, world_p, false, randf_range(0.0, TAU))


func get_seat_world_transform() -> Transform3D:
	var local_basis := Basis(Vector3.UP, deg_to_rad(seat_yaw_deg))
	return global_transform * Transform3D(local_basis, seat_offset)


func damage_furniture(dmg: float, hit_point: Vector3, shot_dir: Vector3, impulse: float = 8.0) -> void:
	if not destructible or _broken:
		return
	health = maxf(0.0, health - dmg)
	var ratio: float = clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
	if _visual_mat != null:
		_visual_mat.albedo_color = _base_albedo.darkened((1.0 - ratio) * 0.35)
	if health <= 0.0:
		_shatter(hit_point, shot_dir, impulse)


func _shatter(hit_point: Vector3, shot_dir: Vector3, impulse: float) -> void:
	if _broken:
		return
	_broken = true
	collision_layer = 0
	var nav_obs := get_node_or_null("NavObstacle")
	if nav_obs != null:
		remove_child(nav_obs)
		nav_obs.queue_free()
	var tree: SceneTree = get_tree()
	var parent_node: Node = get_parent()
	if tree != null:
		var sfx_key: String = "glass_break" if break_material == "glass" else "wall_break"
		SFXManager.play_3d(tree, sfx_key, hit_point, -1.0, 0.08)
		for p in tree.get_nodes_in_group("player"):
			if p.has_method("on_seat_destroyed"):
				p.on_seat_destroyed(self)
		var lm: Node = tree.get_first_node_in_group("level_manager")
		if lm == null:
			lm = tree.current_scene
		if lm != null and lm.has_method("request_nav_rebake"):
			lm.call_deferred("request_nav_rebake")

	var push_dir: Vector3 = shot_dir.normalized() if shot_dir.length_squared() > 0.001 else Vector3.FORWARD
	var launch_spd: float = clampf(impulse * 0.55, 3.0, 12.0)
	if parent_node != null:
		var chunk_count: int = 7 if break_material == "glass" else 6
		for i in range(chunk_count):
			var rb := RigidBody3D.new()
			rb.name = "FurnitureDebris_%d" % i
			rb.mass = 1.2 if break_material == "glass" else 2.4
			rb.collision_layer = 8
			rb.collision_mask = 1 | 8
			rb.add_to_group("physics_props")

			var chunk_sz := Vector3(randf_range(0.14, 0.34), randf_range(0.10, 0.28), randf_range(0.08, 0.24))
			var col := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = chunk_sz
			col.shape = bs
			rb.add_child(col)

			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = chunk_sz
			mi.mesh = bm
			if _visual_mat != null:
				mi.material_override = _visual_mat
			rb.add_child(mi)

			parent_node.add_child(rb)
			rb.global_position = global_position + Vector3(
				randf_range(-world_size.x * 0.3, world_size.x * 0.3),
				randf_range(0.15, world_size.y * 0.85),
				randf_range(-world_size.z * 0.3, world_size.z * 0.3)
			)
			var spread_dir: Vector3 = (push_dir + Vector3(randf_range(-0.6, 0.6), randf_range(0.25, 0.85), randf_range(-0.6, 0.6))).normalized()
			rb.linear_velocity = spread_dir * launch_spd * randf_range(0.7, 1.35)
			rb.angular_velocity = Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))

			var wr: WeakRef = weakref(rb)
			if tree != null:
				tree.create_timer(12.0).timeout.connect(func() -> void:
					var obj: Variant = wr.get_ref()
					if obj != null and is_instance_valid(obj):
						(obj as Node).queue_free()
				)
	queue_free()
