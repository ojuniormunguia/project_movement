class_name ThrowableProp
extends Node
## Active physics-impact tracker & procedural spawner for throwable Bats, Knives, Office Props,
## and Empty-Mag desperation hurls. Fast projectiles sweep ahead each physics tick to prevent tunneling.

enum Kind {
	PROP = 0,
	BAT = 1,
	KNIFE = 2,
	EMPTY_MAG = 3,
	BOTTLE = 4,
	EXPLOSIVE = 5,
	FLASH_STUN = 6,
	SHATTER_DECOY = 7,
	HEAVY_BRICK = 8,
}

const THROWABLE_TYPE_MAP: Dictionary = {
	"heavy_prop": Kind.PROP,
	"prop": Kind.PROP,
	"blunt": Kind.BAT,
	"bat": Kind.BAT,
	"blade": Kind.KNIFE,
	"knife": Kind.KNIFE,
	"empty_mag": Kind.EMPTY_MAG,
	"bottle": Kind.BOTTLE,
	"explosive": Kind.EXPLOSIVE,
	"flash_stun": Kind.FLASH_STUN,
	"shatter_decoy": Kind.SHATTER_DECOY,
	"heavy_brick": Kind.HEAVY_BRICK,
}

const BOTTLE_VARIANTS: Array[Dictionary] = [
	{"name": "CLASSIC_BREW", "label": "CLUB BOTTLE", "tint": Color(1.0, 1.0, 1.0), "scale": 1.00, "roughness": 0.16, "metallic": 0.08, "emit": Color(0.0, 0.0, 0.0), "emit_e": 0.0},
	{"name": "AMBER_WHISKEY", "label": "WHISKEY BOTTLE", "tint": Color(1.0, 0.68, 0.30), "scale": 1.08, "roughness": 0.14, "metallic": 0.12, "emit": Color(0.45, 0.22, 0.04), "emit_e": 0.18},
	{"name": "EMERALD_BEER", "label": "EMERALD BEER", "tint": Color(0.48, 0.96, 0.56), "scale": 0.96, "roughness": 0.15, "metallic": 0.10, "emit": Color(0.08, 0.35, 0.14), "emit_e": 0.15},
	{"name": "NEON_VODKA", "label": "NEON VODKA", "tint": Color(0.45, 0.88, 1.0), "scale": 1.12, "roughness": 0.10, "metallic": 0.22, "emit": Color(0.10, 0.55, 0.85), "emit_e": 0.42},
	{"name": "CRIMSON_WINE", "label": "CRIMSON WINE", "tint": Color(0.92, 0.28, 0.38), "scale": 1.15, "roughness": 0.14, "metallic": 0.10, "emit": Color(0.38, 0.04, 0.08), "emit_e": 0.20},
	{"name": "GOLD_CHAMPAGNE", "label": "CHAMPAGNE BOTTLE", "tint": Color(1.0, 0.90, 0.45), "scale": 1.22, "roughness": 0.12, "metallic": 0.35, "emit": Color(0.55, 0.42, 0.10), "emit_e": 0.28},
]

static var _bottle_mesh: Mesh = null
static var _bottle_tex: Texture2D = null
static var _bottle_assets_loaded: bool = false

var _rb: RigidBody3D = null
var _kind: int = Kind.PROP
var _thrower: Node3D = null
var _active_flight: bool = false
var _flight_timer: float = 0.0
var _elapsed: float = 0.0
var _has_struck_enemy: bool = false
var _auto_free: bool = false
var _auto_free_timer: float = 0.0


static func spawn_throwable_bat(parent: Node3D, pos: Vector3, yaw: float = 0.0) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "ThrowableBat_%d" % (randi() % 100000)
	rb.mass = 1.8
	rb.collision_layer = 16
	rb.collision_mask = 1 | 4 | 16
	rb.contact_monitor = false
	rb.max_contacts_reported = 4
	rb.continuous_cd = false
	rb.sleeping = true
	rb.add_to_group("throwables")
	rb.add_to_group("physics_props")
	rb.set_meta("throw_kind", Kind.BAT)
	rb.set_meta("throw_label", "BASEBALL BAT")
	rb.set_meta("grabbable", true)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.055
	cap.height = 0.78
	col.shape = cap
	col.rotation.z = PI * 0.5
	rb.add_child(col)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.76, 0.52, 0.26)
	wood_mat.roughness = 0.55
	wood_mat.emission_enabled = true
	wood_mat.emission = Color(0.45, 0.28, 0.10)
	wood_mat.emission_energy_multiplier = 0.35

	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.12, 0.12, 0.14)
	grip_mat.roughness = 0.85

	var barrel := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.044
	bm.bottom_radius = 0.022
	bm.height = 0.52
	barrel.mesh = bm
	barrel.material_override = wood_mat
	barrel.rotation.z = PI * 0.5
	barrel.position.x = 0.12
	rb.add_child(barrel)

	var handle := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.022
	hm.bottom_radius = 0.024
	hm.height = 0.26
	handle.mesh = hm
	handle.material_override = grip_mat
	handle.rotation.z = PI * 0.5
	handle.position.x = -0.24
	rb.add_child(handle)

	parent.add_child(rb)
	rb.global_position = pos
	rb.rotation.y = yaw
	_apply_cull(rb, 26.0)
	return rb


static func _apply_cull(root: Node, dist: float) -> void:
	for ch in root.find_children("*", "MeshInstance3D", true, false):
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			mi.visibility_range_end = dist
			mi.visibility_range_end_margin = 4.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func spawn_throwable_knife(parent: Node3D, pos: Vector3, yaw: float = 0.0) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "ThrowableKnife_%d" % (randi() % 100000)
	rb.mass = 0.65
	rb.collision_layer = 16
	rb.collision_mask = 1 | 4 | 16
	rb.contact_monitor = false
	rb.max_contacts_reported = 4
	rb.continuous_cd = false
	rb.sleeping = true
	rb.add_to_group("throwables")
	rb.add_to_group("physics_props")
	rb.set_meta("throw_kind", Kind.KNIFE)
	rb.set_meta("throw_label", "THROWING KNIFE")
	rb.set_meta("grabbable", true)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.42, 0.06, 0.09)
	col.shape = box
	rb.add_child(col)

	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.84, 0.90, 0.96)
	blade_mat.metallic = 0.92
	blade_mat.roughness = 0.18
	blade_mat.emission_enabled = true
	blade_mat.emission = Color(0.28, 0.65, 0.92)
	blade_mat.emission_energy_multiplier = 0.45

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.14, 0.14, 0.16)
	dark_mat.roughness = 0.7

	var blade := MeshInstance3D.new()
	var blm := BoxMesh.new()
	blm.size = Vector3(0.24, 0.014, 0.045)
	blade.mesh = blm
	blade.material_override = blade_mat
	blade.position.x = 0.08
	rb.add_child(blade)

	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.02, 0.025, 0.085)
	guard.mesh = gm
	guard.material_override = dark_mat
	guard.position.x = -0.04
	rb.add_child(guard)

	var grip := MeshInstance3D.new()
	var grm := BoxMesh.new()
	grm.size = Vector3(0.13, 0.022, 0.036)
	grip.mesh = grm
	grip.material_override = dark_mat
	grip.position.x = -0.115
	rb.add_child(grip)

	parent.add_child(rb)
	rb.global_position = pos
	rb.rotation.y = yaw
	_apply_cull(rb, 26.0)
	return rb


static func _ensure_bottle_assets() -> void:
	if _bottle_assets_loaded:
		return
	_bottle_assets_loaded = true
	if ResourceLoader.exists("res://assets/objects/bottle_1.obj"):
		var res: Resource = ResourceLoader.load("res://assets/objects/bottle_1.obj")
		if res is Mesh:
			_bottle_mesh = res as Mesh
		elif res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is MeshInstance3D:
				_bottle_mesh = (inst as MeshInstance3D).mesh
			else:
				for c in inst.get_children():
					if c is MeshInstance3D:
						_bottle_mesh = (c as MeshInstance3D).mesh
						break
			inst.free()
	if ResourceLoader.exists("res://assets/objects/bottle_tex.png"):
		var tres: Resource = ResourceLoader.load("res://assets/objects/bottle_tex.png")
		if tres is Texture2D:
			_bottle_tex = tres as Texture2D
	if _bottle_tex == null:
		var abs_path: String = ProjectSettings.globalize_path("res://assets/objects/bottle_tex.png")
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				_bottle_tex = ImageTexture.create_from_image(img)


static func kind_from_type_name(type_str: String) -> int:
	var key: String = type_str.strip_edges().to_lower()
	return int(THROWABLE_TYPE_MAP.get(key, Kind.PROP))


static func _build_fallback_mesh(kind: int, def: Dictionary) -> Mesh:
	var sz: Vector3 = ObjectRegistry.parse_vec3(def.get("size", [0.22, 0.32, 0.22]), Vector3(0.22, 0.32, 0.22))
	var h: float = float(def.get("height_m", sz.y))
	match kind:
		Kind.BOTTLE:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.024
			cm.bottom_radius = 0.050
			cm.height = h
			return cm
		Kind.BAT:
			var bm := CylinderMesh.new()
			bm.top_radius = 0.044
			bm.bottom_radius = 0.022
			bm.height = maxf(sz.x, 0.65)
			return bm
		Kind.KNIFE:
			var km := BoxMesh.new()
			km.size = Vector3(maxf(sz.x, 0.36), 0.022, 0.055)
			return km
		Kind.EXPLOSIVE:
			var em := CylinderMesh.new()
			em.top_radius = 0.085
			em.bottom_radius = 0.095
			em.height = h
			return em
		Kind.FLASH_STUN, Kind.HEAVY_BRICK:
			var sm := SphereMesh.new()
			sm.radius = h * 0.5
			sm.height = h
			return sm
		Kind.SHATTER_DECOY:
			var dm := CylinderMesh.new()
			dm.top_radius = 0.058
			dm.bottom_radius = 0.032
			dm.height = h
			return dm
		_:
			var pm := BoxMesh.new()
			pm.size = sz
			return pm


static func spawn_from_def(parent: Node3D, def: Dictionary, pos: Vector3, tipped: bool = false, yaw: float = 0.0) -> RigidBody3D:
	var type_name: String = str(def.get("type", "heavy_prop"))
	var kind: int = kind_from_type_name(type_name)
	var item_id: String = str(def.get("id", type_name))
	var label: String = str(def.get("label", item_id.to_upper()))

	var rb := RigidBody3D.new()
	rb.name = "Throwable_%s_%d" % [item_id, randi() % 100000]
	rb.mass = maxf(0.15, float(def.get("mass", 0.65)))
	rb.collision_layer = 16
	rb.collision_mask = 1 | 4 | 16
	rb.contact_monitor = false
	rb.max_contacts_reported = 6
	rb.continuous_cd = false
	rb.sleeping = true
	rb.linear_damp = 0.14
	rb.angular_damp = 0.24
	rb.add_to_group("throwables")
	rb.add_to_group("physics_props")
	if kind == Kind.BOTTLE:
		rb.add_to_group("club_bottles")

	var tint: Color = ObjectRegistry.parse_color(def.get("tint", [1.0, 1.0, 1.0]), Color.WHITE)
	rb.set_meta("throw_kind", kind)
	rb.set_meta("throw_id", item_id)
	rb.set_meta("throw_type", type_name)
	rb.set_meta("throw_label", label)
	rb.set_meta("throw_speed", float(def.get("throw_speed", 24.0)))
	rb.set_meta("throw_damage", float(def.get("damage", 26.0)))
	rb.set_meta("shatter_on_impact", bool(def.get("shatter_on_impact", kind in [Kind.BOTTLE, Kind.SHATTER_DECOY])))
	rb.set_meta("grabbable", true)
	rb.set_meta("bottle_variant", item_id)
	rb.set_meta("bottle_tint", tint)

	var vis: Dictionary = ObjectRegistry.build_mesh_visual(def, _build_fallback_mesh(kind, def), false)
	var mi := vis["mesh_instance"] as MeshInstance3D
	mi.name = "BottleMesh" if kind == Kind.BOTTLE else "ThrowableMesh"
	var wsz: Vector3 = vis["world_size"] as Vector3
	rb.add_child(mi)

	var col := CollisionShape3D.new()
	if kind in [Kind.BOTTLE, Kind.EXPLOSIVE, Kind.SHATTER_DECOY]:
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(0.042, maxf(wsz.x, wsz.z) * 0.48)
		cyl.height = maxf(0.12, wsz.y)
		col.shape = cyl
	elif kind == Kind.BAT:
		var cap := CapsuleShape3D.new()
		cap.radius = maxf(0.045, maxf(wsz.y, wsz.z) * 0.5)
		cap.height = maxf(0.45, wsz.x)
		col.shape = cap
		col.rotation.z = PI * 0.5
		mi.rotation.z = PI * 0.5
	elif kind in [Kind.FLASH_STUN, Kind.HEAVY_BRICK]:
		var sph := SphereShape3D.new()
		sph.radius = maxf(0.06, wsz.y * 0.5)
		col.shape = sph
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(0.08, wsz.x), maxf(0.06, wsz.y), maxf(0.08, wsz.z))
		col.shape = box
	rb.add_child(col)

	parent.add_child(rb)
	var half_h: float = maxf(0.05, wsz.y * 0.5)
	var half_r: float = maxf(0.045, maxf(wsz.x, wsz.z) * 0.5)
	var can_tip: bool = tipped and bool(def.get("can_tip", kind in [Kind.BOTTLE, Kind.SHATTER_DECOY]))
	rb.global_position = pos + Vector3(0.0, (half_r + 0.01) if can_tip else (half_h + 0.01), 0.0)
	if can_tip:
		rb.rotation = Vector3(PI * 0.5, yaw, 0.0)
	else:
		rb.rotation = Vector3(0.0, yaw, 0.0)
	return rb


static func spawn_throwable_bottle(parent: Node3D, pos: Vector3, variant_idx: int = -1, tipped: bool = false, yaw: float = 0.0) -> RigidBody3D:
	var bottles: Array[Dictionary] = ObjectRegistry.get_throwables("", "bottle")
	if not bottles.is_empty():
		var b_idx: int = posmod(variant_idx, bottles.size()) if variant_idx >= 0 else (randi() % bottles.size())
		return spawn_from_def(parent, bottles[b_idx], pos, tipped, yaw)
	_ensure_bottle_assets()
	var v_idx: int = posmod(variant_idx, BOTTLE_VARIANTS.size()) if variant_idx >= 0 else (randi() % BOTTLE_VARIANTS.size())
	var v: Dictionary = BOTTLE_VARIANTS[v_idx]
	var sc: float = float(v.get("scale", 1.0))

	var rb := RigidBody3D.new()
	rb.name = "ClubBottle_%s_%d" % [str(v.get("name", "BREW")), randi() % 100000]
	rb.mass = 0.55
	rb.collision_layer = 16
	rb.collision_mask = 1 | 4 | 16
	rb.contact_monitor = true
	rb.max_contacts_reported = 4
	rb.continuous_cd = true
	rb.linear_damp = 0.15
	rb.angular_damp = 0.25
	rb.add_to_group("throwables")
	rb.add_to_group("physics_props")
	rb.add_to_group("club_bottles")
	rb.set_meta("throw_kind", Kind.BOTTLE)
	rb.set_meta("throw_label", str(v.get("label", "CLUB BOTTLE")))
	rb.set_meta("grabbable", true)
	rb.set_meta("bottle_variant", str(v.get("name", "CLASSIC_BREW")))
	rb.set_meta("bottle_tint", v.get("tint", Color.WHITE))

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.052 * sc
	cyl.height = 0.32 * sc
	col.shape = cyl
	rb.add_child(col)

	var mi := MeshInstance3D.new()
	mi.name = "BottleMesh"
	if _bottle_mesh != null:
		mi.mesh = _bottle_mesh
		mi.scale = Vector3.ONE * (0.20 * sc)
		mi.position = Vector3(0.05, -0.0596, -0.05) * sc
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.022 * sc
		cm.bottom_radius = 0.048 * sc
		cm.height = 0.32 * sc
		mi.mesh = cm

	var mat := StandardMaterial3D.new()
	mat.albedo_color = v.get("tint", Color.WHITE)
	if _bottle_tex != null:
		mat.albedo_texture = _bottle_tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = float(v.get("roughness", 0.16))
	mat.metallic = float(v.get("metallic", 0.08))
	var emit_e: float = float(v.get("emit_e", 0.0))
	if emit_e > 0.0:
		mat.emission_enabled = true
		mat.emission = v.get("emit", Color.BLACK)
		mat.emission_energy_multiplier = emit_e
	mi.material_override = mat
	rb.add_child(mi)

	parent.add_child(rb)
	rb.global_position = pos + Vector3(0.0, 0.06 * sc if tipped else 0.165 * sc, 0.0)
	if tipped:
		rb.rotation = Vector3(PI * 0.5, yaw, 0.0)
	else:
		rb.rotation = Vector3(0.0, yaw, 0.0)
	_apply_cull(rb, 26.0)
	return rb


static func spawn_bottle_shatter(tree: SceneTree, pos: Vector3, tint: Color = Color(0.75, 0.92, 0.78)) -> void:
	if tree == null:
		return
	SFXManager.play_3d(tree, "glass_break", pos, 1.8, 0.08)
	var root: Node = tree.current_scene
	if root == null:
		return
	var shards := CPUParticles3D.new()
	shards.one_shot = true
	shards.explosiveness = 0.96
	shards.amount = 18
	shards.lifetime = 0.65
	shards.emitting = true
	shards.direction = Vector3.UP
	shards.spread = 155.0
	shards.initial_velocity_min = 2.5
	shards.initial_velocity_max = 6.8
	shards.gravity = Vector3(0.0, -14.0, 0.0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.045, 0.025, 0.015)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = tint
	sm.roughness = 0.12
	sm.metallic = 0.25
	bm.material = sm
	shards.mesh = bm
	root.add_child(shards)
	shards.global_position = pos
	var wr: WeakRef = weakref(shards)
	tree.create_timer(0.85).timeout.connect(func() -> void:
		var obj: Variant = wr.get_ref()
		if obj != null and is_instance_valid(obj):
			(obj as Node).queue_free()
	)


static func handle_bullet_hit(rb: RigidBody3D, hit_point: Vector3, shot_dir: Vector3, shooter: Node3D) -> bool:
	if rb == null or not is_instance_valid(rb):
		return false
	var kind: int = int(rb.get_meta("throw_kind", Kind.PROP))
	var tree: SceneTree = rb.get_tree()
	if kind == Kind.EXPLOSIVE:
		detonate_explosive(tree, rb.global_position, shooter)
		rb.queue_free()
		return true
	elif kind == Kind.FLASH_STUN:
		detonate_flash_stun(tree, rb.global_position, shooter)
		rb.queue_free()
		return true
	elif kind in [Kind.BOTTLE, Kind.SHATTER_DECOY] or bool(rb.get_meta("shatter_on_impact", false)):
		var tint: Color = rb.get_meta("bottle_tint", Color(0.80, 0.94, 0.82))
		spawn_bottle_shatter(tree, hit_point, tint)
		rb.queue_free()
		return true
	if shot_dir.length_squared() > 0.001:
		rb.apply_central_impulse(shot_dir.normalized() * 6.5)
	return false


static func detonate_explosive(tree: SceneTree, center: Vector3, thrower: Node3D = null) -> void:
	if tree == null:
		return
	SFXManager.play_3d(tree, "explosion", center, 4.0, 0.06)
	var root: Node = tree.current_scene
	if root != null:
		BloodVFX.spawn_scorch_mark(root, center, Vector3.UP, 3.2)
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.45
		sm.height = 0.90
		ball.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.55, 0.14, 0.92)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ball.material_override = mat
		root.add_child(ball)
		ball.global_position = center
		var tw: Tween = ball.create_tween()
		tw.tween_property(ball, "scale", Vector3.ONE * 7.5, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.28)
		tw.tween_callback(ball.queue_free)

		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.60, 0.18)
		light.light_energy = 10.0
		light.omni_range = 10.0
		root.add_child(light)
		light.global_position = center + Vector3.UP * 0.4
		var ltw: Tween = light.create_tween()
		ltw.tween_property(light, "light_energy", 0.0, 0.30)
		ltw.tween_callback(light.queue_free)

	var radius: float = 4.8
	for node in tree.get_nodes_in_group("enemies"):
		if node is EnemyAI:
			var en := node as EnemyAI
			var dist: float = en.global_position.distance_to(center)
			if dist <= radius and en.ai_state != EnemyAI.AIState.DEAD:
				var falloff: float = clampf(1.0 - dist / radius, 0.25, 1.0)
				var d: Vector3 = (en.global_position - center)
				d.y = 0.0
				d = d.normalized() if d.length_squared() > 0.001 else Vector3.FORWARD
				en.take_hit(115.0 * falloff, center, d, "DEF-spine.003", 22.0 * falloff, Vector3.UP * 2.5, WeaponComponent.HitTier.HEAVY, false)
	for dw in tree.get_nodes_in_group("destructible_walls"):
		if dw is DestructibleWall and dw.global_position.distance_to(center) <= radius:
			(dw as DestructibleWall).damage_wall(85.0, center, (dw.global_position - center).normalized(), 16.0)
	for df in tree.get_nodes_in_group("destructible_furniture"):
		if df.has_method("damage_furniture") and df.global_position.distance_to(center) <= radius:
			df.damage_furniture(85.0, center, (df.global_position - center).normalized(), 16.0)
	for pp in tree.get_nodes_in_group("physics_props"):
		if pp is RigidBody3D and is_instance_valid(pp):
			var rb := pp as RigidBody3D
			var dist_p: float = rb.global_position.distance_to(center)
			if dist_p > 0.05 and dist_p <= radius:
				var pdir: Vector3 = ((rb.global_position - center) / dist_p + Vector3.UP * 0.55).normalized()
				rb.apply_central_impulse(pdir * 18.0 * clampf(1.0 - dist_p / radius, 0.2, 1.0))
	if thrower != null and is_instance_valid(thrower) and thrower.has_method("add_camera_shake"):
		thrower.add_camera_shake(0.35)


static func detonate_flash_stun(tree: SceneTree, center: Vector3, thrower: Node3D = null) -> void:
	if tree == null:
		return
	SFXManager.play_3d(tree, "glass_break", center, 2.2, 0.05)
	var root: Node = tree.current_scene
	if root != null:
		var flash := OmniLight3D.new()
		flash.light_color = Color(0.55, 0.95, 1.0)
		flash.light_energy = 14.0
		flash.omni_range = 12.0
		root.add_child(flash)
		flash.global_position = center + Vector3.UP * 0.4
		var tw: Tween = flash.create_tween()
		tw.tween_property(flash, "light_energy", 0.0, 0.35)
		tw.tween_callback(flash.queue_free)
	for node in tree.get_nodes_in_group("enemies"):
		if node is EnemyAI:
			var en := node as EnemyAI
			if en.ai_state not in [EnemyAI.AIState.DEAD, EnemyAI.AIState.WRITHING_DOWNED, EnemyAI.AIState.MEATSHIELD_HELD, EnemyAI.AIState.TAKEDOWN_VICTIM]:
				if en.global_position.distance_to(center) <= 6.5:
					var d: Vector3 = (en.global_position - center)
					d.y = 0.0
					d = d.normalized() if d.length_squared() > 0.001 else Vector3.FORWARD
					en.health = maxf(10.0, en.health - 12.0)
					en.enter_knocked_down_nonlethal(d)
					if thrower != null and is_instance_valid(thrower) and thrower.has_method("on_throwable_knockdown_hit"):
						thrower.on_throwable_knockdown_hit(en, Kind.FLASH_STUN)


static func spawn_empty_mag_projectile(parent: Node, pos: Vector3, vel: Vector3, thrower: Node3D) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = "EmptyMagHurl_%d" % (randi() % 100000)
	rb.mass = 0.85
	rb.set_meta("throw_kind", Kind.EMPTY_MAG)
	rb.set_meta("throw_label", "EMPTY MAG")
	rb.set_meta("grabbable", false)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.16, 0.22, 0.09)
	col.shape = box
	rb.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.16, 0.04)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.24, 0.28)
	mat.metallic = 0.85
	mat.roughness = 0.32
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.62, 0.18)
	mat.emission_energy_multiplier = 0.55
	mi.material_override = mat
	rb.add_child(mi)

	parent.add_child(rb)
	rb.global_position = pos
	launch_thrown_body(rb, Kind.EMPTY_MAG, vel, thrower, true)
	return rb


static func launch_thrown_body(rb: RigidBody3D, kind: int, velocity: Vector3, thrower: Node3D, auto_free_later: bool = false) -> void:
	if rb == null or not is_instance_valid(rb):
		return
	rb.freeze = false
	rb.collision_layer = 16
	rb.collision_mask = 1 | 4 | 16
	rb.contact_monitor = true
	rb.max_contacts_reported = 6
	rb.continuous_cd = true
	rb.linear_velocity = velocity
	var right_spin: Vector3 = velocity.normalized().cross(Vector3.UP)
	if right_spin.length_squared() < 0.01:
		right_spin = Vector3.RIGHT
	rb.angular_velocity = right_spin.normalized() * (18.0 if kind == Kind.KNIFE else 12.0) + Vector3(0.0, 6.0, 0.0)

	var tracker: ThrowableProp = null
	for child in rb.get_children():
		if child is ThrowableProp:
			tracker = child as ThrowableProp
			break
	if tracker == null:
		tracker = ThrowableProp.new()
		tracker.name = "ThrowableFlightTracker"
		rb.add_child(tracker)
	tracker._rb = rb
	tracker._kind = kind
	tracker._thrower = thrower
	tracker._active_flight = true
	tracker._flight_timer = 1.65
	tracker._elapsed = 0.0
	tracker._has_struck_enemy = false
	tracker._auto_free = auto_free_later
	tracker._auto_free_timer = 4.5 if auto_free_later else 0.0


func _physics_process(delta: float) -> void:
	if _auto_free:
		_auto_free_timer -= delta
		if _auto_free_timer <= 0.0 and _rb != null and is_instance_valid(_rb):
			_rb.queue_free()
			return
	if not _active_flight or _rb == null or not is_instance_valid(_rb):
		return

	_elapsed += delta
	_flight_timer -= delta
	if _flight_timer <= 0.0 or (_elapsed > 0.22 and _rb.linear_velocity.length() < 2.6):
		_active_flight = false
		return

	if _has_struck_enemy:
		return

	# 1. Check direct RigidBody3D contact reports
	for body in _rb.get_colliding_bodies():
		if body == _thrower:
			continue
		var en := _resolve_enemy(body)
		if en != null:
			_apply_enemy_impact(en, _rb.global_position)
			return
		elif _elapsed > 0.04:
			if _kind == Kind.EXPLOSIVE:
				detonate_explosive(get_tree(), _rb.global_position, _thrower)
				_active_flight = false
				_rb.queue_free()
				return
			elif _kind == Kind.FLASH_STUN:
				detonate_flash_stun(get_tree(), _rb.global_position, _thrower)
				_active_flight = false
				_rb.queue_free()
				return
			elif _kind in [Kind.BOTTLE, Kind.SHATTER_DECOY] or bool(_rb.get_meta("shatter_on_impact", false)):
				var tint: Color = _rb.get_meta("bottle_tint", Color(0.75, 0.92, 0.78))
				spawn_bottle_shatter(get_tree(), _rb.global_position, tint)
				if _kind == Kind.SHATTER_DECOY:
					_alert_nearby_enemies(_rb.global_position, 10.0)
				_active_flight = false
				_rb.queue_free()
				return

	# 2. Sweep-check ahead along velocity so fast throws never tunnel past EnemyAI capsules
	var vel: Vector3 = _rb.linear_velocity
	var step_dist: float = vel.length() * delta
	if step_dist > 0.01:
		var seg_a: Vector3 = _rb.global_position
		var seg_b: Vector3 = seg_a + vel * delta * 1.15
		var hit_radius: float = 0.88 if _kind == Kind.PROP else 0.78
		for node in get_tree().get_nodes_in_group("enemies"):
			if not (node is EnemyAI):
				continue
			var enemy: EnemyAI = node as EnemyAI
			if enemy.ai_state in [EnemyAI.AIState.DEAD, EnemyAI.AIState.WRITHING_DOWNED, EnemyAI.AIState.MEATSHIELD_HELD, EnemyAI.AIState.TAKEDOWN_VICTIM]:
				continue
			var center_p: Vector3 = enemy.global_position + Vector3(0.0, 1.05, 0.0)
			var closest: Vector3 = Geometry3D.get_closest_point_to_segment(center_p, seg_a, seg_b)
			var horiz_d: float = Vector2(closest.x - center_p.x, closest.z - center_p.z).length()
			var vert_d: float = absf(closest.y - center_p.y)
			if horiz_d <= hit_radius and vert_d <= 1.12:
				_apply_enemy_impact(enemy, closest)
				return


func _resolve_enemy(body: Node) -> EnemyAI:
	var cur: Node = body
	while cur != null:
		if cur is EnemyAI:
			var en: EnemyAI = cur as EnemyAI
			if en.ai_state not in [EnemyAI.AIState.DEAD, EnemyAI.AIState.WRITHING_DOWNED, EnemyAI.AIState.MEATSHIELD_HELD, EnemyAI.AIState.TAKEDOWN_VICTIM]:
				return en
			return null
		cur = cur.get_parent()
	return null


func _apply_enemy_impact(enemy: EnemyAI, impact_pos: Vector3) -> void:
	_has_struck_enemy = true
	_active_flight = false
	var hit_dir: Vector3 = _rb.linear_velocity
	hit_dir.y = 0.0
	if hit_dir.length_squared() < 0.01:
		hit_dir = enemy.global_position - (_thrower.global_position if (_thrower != null and is_instance_valid(_thrower)) else _rb.global_position)
		hit_dir.y = 0.0
	hit_dir = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector3.FORWARD

	if _kind == Kind.KNIFE:
		var is_head: bool = impact_pos.y >= enemy.global_position.y + 1.35
		var dmg: float = 125.0 if is_head else 48.0
		BloodVFX.spawn_blood_impact(get_tree(), impact_pos, hit_dir, -hit_dir, true)
		SFXManager.play_3d(get_tree(), "flesh_hit", impact_pos, 1.0, 0.06)
		if is_head or enemy.health <= dmg:
			enemy.take_hit(dmg, impact_pos, hit_dir, "DEF-head" if is_head else "DEF-spine.003", 12.0, Vector3(0.0, 1.8, 0.0), WeaponComponent.HitTier.HEAVY, is_head)
		else:
			enemy.health = maxf(12.0, enemy.health - dmg)
			enemy.enter_knocked_down_nonlethal(hit_dir)
		_rb.linear_velocity = Vector3(hit_dir.x * 1.2, 0.6, hit_dir.z * 1.2)
	elif _kind == Kind.BAT:
		BloodVFX.spawn_blood_impact(get_tree(), impact_pos, hit_dir, -hit_dir, false)
		SFXManager.play_3d(get_tree(), "takedown_impact", impact_pos, 1.5, 0.05)
		enemy.disarm_to_melee(hit_dir)
		enemy.health = maxf(10.0, enemy.health - 32.0)
		enemy.enter_knocked_down_nonlethal(hit_dir)
		_rb.linear_velocity = -hit_dir * 3.5 + Vector3.UP * 2.5
	elif _kind == Kind.EMPTY_MAG:
		SFXManager.play_3d(get_tree(), "flesh_hit", impact_pos, -1.0, 0.08)
		enemy.health = maxf(8.0, enemy.health - 14.0)
		enemy.enter_knocked_down_nonlethal(hit_dir)
		_rb.linear_velocity = -hit_dir * 2.8 + Vector3.UP * 2.2
	elif _kind == Kind.BOTTLE:
		var tint: Color = _rb.get_meta("bottle_tint", Color(0.8, 0.95, 0.8))
		spawn_bottle_shatter(get_tree(), impact_pos, tint)
		BloodVFX.spawn_blood_impact(get_tree(), impact_pos, hit_dir, -hit_dir, false)
		var b_dmg: float = float(_rb.get_meta("throw_damage", 26.0))
		enemy.health = maxf(10.0, enemy.health - b_dmg)
		enemy.enter_knocked_down_nonlethal(hit_dir)
		if _thrower != null and is_instance_valid(_thrower) and _thrower.has_method("on_throwable_knockdown_hit"):
			_thrower.on_throwable_knockdown_hit(enemy, _kind)
		_rb.queue_free()
		return
	elif _kind == Kind.EXPLOSIVE:
		detonate_explosive(get_tree(), impact_pos, _thrower)
		_rb.queue_free()
		return
	elif _kind == Kind.FLASH_STUN:
		detonate_flash_stun(get_tree(), impact_pos, _thrower)
		_rb.queue_free()
		return
	elif _kind == Kind.SHATTER_DECOY:
		var d_tint: Color = _rb.get_meta("bottle_tint", Color(0.85, 0.95, 1.0))
		spawn_bottle_shatter(get_tree(), impact_pos, d_tint)
		_alert_nearby_enemies(impact_pos, 10.0)
		enemy.health = maxf(10.0, enemy.health - float(_rb.get_meta("throw_damage", 14.0)))
		enemy.enter_knocked_down_nonlethal(hit_dir)
		if _thrower != null and is_instance_valid(_thrower) and _thrower.has_method("on_throwable_knockdown_hit"):
			_thrower.on_throwable_knockdown_hit(enemy, _kind)
		_rb.queue_free()
		return
	elif _kind == Kind.HEAVY_BRICK:
		SFXManager.play_3d(get_tree(), "takedown_impact", impact_pos, 1.8, 0.05)
		BloodVFX.spawn_blood_impact(get_tree(), impact_pos, hit_dir, -hit_dir, false)
		if enemy.has_method("damage_shield"):
			enemy.damage_shield(999.0, impact_pos, -hit_dir)
		enemy.health = maxf(10.0, enemy.health - float(_rb.get_meta("throw_damage", 42.0)))
		enemy.enter_knocked_down_nonlethal(hit_dir)
		_rb.linear_velocity = -hit_dir * 3.0 + Vector3.UP * 2.4
	else:
		# Office Prop (Chair / Monitor / Cooler / Box): AoE bowling knockdown
		SFXManager.play_3d(get_tree(), "takedown_impact", impact_pos, 1.0, 0.07)
		enemy.health = maxf(10.0, enemy.health - 28.0)
		enemy.enter_knocked_down_nonlethal(hit_dir)
		for node in get_tree().get_nodes_in_group("enemies"):
			if node is EnemyAI and node != enemy:
				var adj: EnemyAI = node as EnemyAI
				if adj.ai_state not in [EnemyAI.AIState.DEAD, EnemyAI.AIState.WRITHING_DOWNED, EnemyAI.AIState.MEATSHIELD_HELD, EnemyAI.AIState.TAKEDOWN_VICTIM]:
					if adj.global_position.distance_to(enemy.global_position) <= 1.45:
						var adj_dir: Vector3 = (adj.global_position - impact_pos)
						adj_dir.y = 0.0
						adj_dir = adj_dir.normalized() if adj_dir.length_squared() > 0.001 else hit_dir
						adj.health = maxf(10.0, adj.health - 20.0)
						adj.enter_knocked_down_nonlethal(adj_dir)
		_rb.linear_velocity = -hit_dir * 2.2 + Vector3.UP * 2.0

	if _thrower != null and is_instance_valid(_thrower) and _thrower.has_method("on_throwable_knockdown_hit"):
		_thrower.on_throwable_knockdown_hit(enemy, _kind)


func _alert_nearby_enemies(pos: Vector3, radius: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("enemies"):
		if node is EnemyAI:
			var en := node as EnemyAI
			if en.ai_state not in [EnemyAI.AIState.DEAD, EnemyAI.AIState.WRITHING_DOWNED, EnemyAI.AIState.MEATSHIELD_HELD, EnemyAI.AIState.TAKEDOWN_VICTIM]:
				if en.global_position.distance_to(pos) <= radius and en.has_method("alert_to_sound"):
					en.alert_to_sound(pos)
