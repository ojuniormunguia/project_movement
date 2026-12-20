class_name DestructibleWall
extends StaticBody3D
## Breakable drywall partition or glass divider that fractures into physics debris chunks when destroyed.

enum WallKind {
	DRYWALL,
	GLASS,
}

@export var wall_kind: WallKind = WallKind.DRYWALL
@export var max_health: float = 65.0

var health: float = 65.0
var _broken: bool = false
var _wall_size: Vector3 = Vector3(2.4, 2.4, 0.32)
var _mesh: MeshInstance3D = null
var _mat: StandardMaterial3D = null


func configure(size: Vector3, kind: WallKind, base_mat: Material = null) -> void:
	wall_kind = kind
	_wall_size = size
	collision_layer = 1
	collision_mask = 0
	add_to_group("destructible_walls")

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	add_child(col)

	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	_mesh.mesh = bm

	if kind == WallKind.GLASS:
		max_health = 20.0
		health = 20.0
		_mat = StandardMaterial3D.new()
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_color = Color(0.56, 0.84, 0.94, 0.34)
		_mat.roughness = 0.08
		_mat.metallic = 0.25
		_mat.rim_enabled = true
		_mat.rim = 0.5
	else:
		max_health = 65.0
		health = 65.0
		if base_mat is StandardMaterial3D:
			_mat = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			_mat.albedo_color = Color(0.76, 0.72, 0.66)
		else:
			_mat = StandardMaterial3D.new()
			_mat.albedo_color = Color(0.74, 0.72, 0.68)
			_mat.roughness = 0.82
	_mesh.material_override = _mat
	add_child(_mesh)


func damage_wall(dmg: float, hit_point: Vector3, shot_dir: Vector3, impulse: float = 8.0) -> void:
	if _broken:
		return
	health = maxf(0.0, health - dmg)
	var ratio: float = clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
	if _mat != null:
		if wall_kind == WallKind.GLASS:
			_mat.albedo_color = Color(lerpf(0.85, 0.56, ratio), lerpf(0.95, 0.84, ratio), 0.96, lerpf(0.55, 0.34, ratio))
		else:
			_mat.albedo_color = Color(0.76, 0.72, 0.66).darkened((1.0 - ratio) * 0.38)

	if health <= 0.0:
		_shatter(hit_point, shot_dir, impulse)


func _shatter(hit_point: Vector3, shot_dir: Vector3, impulse: float) -> void:
	if _broken:
		return
	_broken = true
	var tree: SceneTree = get_tree()
	var parent_node: Node = get_parent()
	var sfx_key: String = "glass_break" if wall_kind == WallKind.GLASS else "wall_break"
	SFXManager.play_3d(tree, sfx_key, hit_point, -1.0, 0.08)

	var chunk_count: int = 8 if wall_kind == WallKind.GLASS else 7
	var push_dir: Vector3 = shot_dir.normalized() if shot_dir.length_squared() > 0.001 else Vector3.FORWARD
	var launch_spd: float = clampf(impulse * 0.60, 3.5, 14.0)

	if parent_node != null:
		for i in range(chunk_count):
			var rb := RigidBody3D.new()
			rb.name = "WallDebris_%d" % i
			rb.mass = 1.6 if wall_kind == WallKind.GLASS else 3.2
			rb.collision_layer = 8
			rb.collision_mask = 1 | 8
			rb.add_to_group("physics_props")

			var chunk_sz := Vector3(
				randf_range(0.22, 0.52),
				randf_range(0.20, 0.48),
				randf_range(0.06, 0.22)
			)
			var col := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = chunk_sz
			col.shape = bs
			rb.add_child(col)

			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = chunk_sz
			mi.mesh = bm
			if _mat != null:
				mi.material_override = _mat
			rb.add_child(mi)

			parent_node.add_child(rb)
			var jitter := Vector3(
				randf_range(-_wall_size.x * 0.35, _wall_size.x * 0.35),
				randf_range(-_wall_size.y * 0.35, _wall_size.y * 0.35),
				randf_range(-0.15, 0.15)
			)
			rb.global_position = global_position + jitter
			rb.linear_velocity = push_dir * launch_spd + Vector3(randf_range(-2.8, 2.8), randf_range(1.2, 4.2), randf_range(-2.8, 2.8))
			rb.angular_velocity = Vector3(randf_range(-7.0, 7.0), randf_range(-7.0, 7.0), randf_range(-7.0, 7.0))

			if tree != null:
				var c_wr: WeakRef = weakref(rb)
				tree.create_timer(12.0).timeout.connect(func() -> void:
					var c_obj: Variant = c_wr.get_ref()
					if c_obj != null and is_instance_valid(c_obj):
						(c_obj as Node).queue_free()
				)
	queue_free()
