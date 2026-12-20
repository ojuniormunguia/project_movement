class_name DismembermentHelper
extends RefCounted
## Handles limb and head dismemberment on Skeleton3D via bone-scale collapse,
## bloody stump BoneAttachment3D + arterial spray, and physical severed gib RigidBody3D spawning.

const REGION_SPECS: Dictionary = {
	"HEAD": {
		"root": "DEF-head",
		"parent": "DEF-neck",
		"pbones": ["DEF-head"],
		"shape": "sphere",
		"radius": 0.11,
		"height": 0.22,
	},
	"ARM_L": {
		"root": "DEF-upper_arm.L",
		"parent": "DEF-shoulder.L",
		"pbones": ["DEF-upper_arm.L", "DEF-forearm.L"],
		"shape": "capsule",
		"radius": 0.055,
		"height": 0.42,
	},
	"ARM_R": {
		"root": "DEF-upper_arm.R",
		"parent": "DEF-shoulder.R",
		"pbones": ["DEF-upper_arm.R", "DEF-forearm.R"],
		"shape": "capsule",
		"radius": 0.055,
		"height": 0.42,
	},
	"LEG_L": {
		"root": "DEF-thigh.L",
		"parent": "DEF-hips",
		"pbones": ["DEF-thigh.L", "DEF-shin.L", "DEF-foot.L"],
		"shape": "capsule",
		"radius": 0.072,
		"height": 0.54,
	},
	"LEG_R": {
		"root": "DEF-thigh.R",
		"parent": "DEF-hips",
		"pbones": ["DEF-thigh.R", "DEF-shin.R", "DEF-foot.R"],
		"shape": "capsule",
		"radius": 0.072,
		"height": 0.54,
	},
}

var _skeleton: Skeleton3D = null
var _ragdoll: SoftRagdollController = null
var _gib_color: Color = Color(0.82, 0.18, 0.20)
var _modifier: ProceduralPoseModifier = null
var _severed_regions: Dictionary = {}
var _collapsed_bone_indices: Array[int] = []
var _stump_attachments: Array[Node] = []


func setup(skeleton: Skeleton3D, ragdoll: SoftRagdollController, gib_color: Color) -> void:
	_skeleton = skeleton
	_ragdoll = ragdoll
	_gib_color = gib_color
	if _skeleton == null:
		return

	var existing := _skeleton.get_node_or_null("DismemberModifier")
	if existing != null:
		existing.queue_free()

	_modifier = ProceduralPoseModifier.new()
	_modifier.name = "DismemberModifier"
	_modifier.callback = Callable(self, "_on_dismember_modify")
	_modifier.active = false
	_modifier.influence = 1.0
	_skeleton.add_child(_modifier)


func is_region_severed(region: String) -> bool:
	return _severed_regions.has(region)


func get_severed_count() -> int:
	return _severed_regions.size()


func has_missing_leg() -> bool:
	return _severed_regions.has("LEG_L") or _severed_regions.has("LEG_R")


func has_both_legs_severed() -> bool:
	return _severed_regions.has("LEG_L") and _severed_regions.has("LEG_R")


func get_modifier() -> ProceduralPoseModifier:
	return _modifier


func reset() -> void:
	_severed_regions.clear()
	_collapsed_bone_indices.clear()
	if _modifier != null:
		_modifier.active = false
	for st in _stump_attachments:
		if is_instance_valid(st):
			st.queue_free()
	_stump_attachments.clear()
	if _skeleton != null:
		for i in range(_skeleton.get_bone_count()):
			_skeleton.set_bone_pose_scale(i, Vector3.ONE)
		_skeleton.force_update_all_bone_transforms()
	if _ragdoll != null and _ragdoll.has_method("reset_dismembered_bones"):
		_ragdoll.reset_dismembered_bones()


func resolve_region(bone_name: String) -> String:
	if bone_name in ["DEF-head", "DEF-neck"]:
		return "HEAD"
	if bone_name in ["DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", "DEF-shoulder.L"]:
		return "ARM_L"
	if bone_name in ["DEF-upper_arm.R", "DEF-forearm.R", "DEF-hand.R", "DEF-shoulder.R"]:
		return "ARM_R"
	if bone_name in ["DEF-thigh.L", "DEF-shin.L", "DEF-foot.L"]:
		return "LEG_L"
	if bone_name in ["DEF-thigh.R", "DEF-shin.R", "DEF-foot.R"]:
		return "LEG_R"
	return ""


func try_dismember(bone_name: String, hit_world_pos: Vector3, launch_dir: Vector3, launch_speed: float, tree: SceneTree) -> String:
	if _skeleton == null:
		return ""
	var region: String = resolve_region(bone_name)
	if region.is_empty() or _severed_regions.has(region):
		return ""
	var spec: Dictionary = REGION_SPECS.get(region, {})
	if spec.is_empty():
		return ""

	var root_bone_name: String = str(spec["root"])
	var root_idx: int = _skeleton.find_bone(root_bone_name)
	if root_idx == -1:
		return ""

	_severed_regions[region] = true
	var chain_indices: Array[int] = []
	_collect_descendant_indices(root_idx, chain_indices)
	for idx in chain_indices:
		if not _collapsed_bone_indices.has(idx):
			_collapsed_bone_indices.append(idx)

	# Ensure DismemberModifier stays the last child of Skeleton3D (runs after PhysicalBoneSimulator3D).
	if _modifier != null:
		_skeleton.move_child(_modifier, _skeleton.get_child_count() - 1)
		_modifier.active = true
		_on_dismember_modify(_skeleton)

	if _ragdoll != null:
		var pb_list: Array[String] = []
		for pb_n in spec["pbones"]:
			pb_list.append(str(pb_n))
		_ragdoll.disable_dismembered_bones(pb_list)

	var joint_world_pos: Vector3 = (_skeleton.global_transform * _skeleton.get_bone_global_pose(root_idx)).origin
	var spawn_pos: Vector3 = hit_world_pos if hit_world_pos.length_squared() > 0.01 else joint_world_pos
	_attach_stump(str(spec["parent"]), root_bone_name, float(spec["radius"]), tree)
	_spawn_severed_gib(spec, spawn_pos, launch_dir, launch_speed, tree)
	if tree != null:
		BloodVFX.spawn_blood_impact(tree, spawn_pos, launch_dir, Vector3.UP, true)
	return region


func _collect_descendant_indices(bone_idx: int, out: Array[int]) -> void:
	out.append(bone_idx)
	for child_idx in _skeleton.get_bone_children(bone_idx):
		_collect_descendant_indices(child_idx, out)


func _on_dismember_modify(skel: Skeleton3D) -> void:
	if skel == null or _collapsed_bone_indices.is_empty():
		return
	var tiny := Vector3(0.0001, 0.0001, 0.0001)
	for idx in _collapsed_bone_indices:
		skel.set_bone_pose_scale(idx, tiny)


func explode_into_gibs(center_pos: Vector3, mesh: MeshInstance3D, tree: SceneTree) -> void:
	if _skeleton != null:
		for reg in REGION_SPECS.keys():
			var region: String = String(reg)
			var spec: Dictionary = REGION_SPECS[region]
			if not _severed_regions.has(region):
				_severed_regions[region] = true
				var root_idx: int = _skeleton.find_bone(str(spec["root"]))
				if root_idx != -1:
					var chain: Array[int] = []
					_collect_descendant_indices(root_idx, chain)
					for idx in chain:
						if not _collapsed_bone_indices.has(idx):
							_collapsed_bone_indices.append(idx)
				var launch_dir: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(0.35, 0.95), randf_range(-1.0, 1.0)).normalized()
				_spawn_severed_gib(spec, center_pos + launch_dir * 0.25, launch_dir, randf_range(8.5, 15.5), tree)
			if _ragdoll != null:
				var pb_list: Array[String] = []
				for pb_n in spec["pbones"]:
					pb_list.append(str(pb_n))
				_ragdoll.disable_dismembered_bones(pb_list)
		if _modifier != null:
			_skeleton.move_child(_modifier, _skeleton.get_child_count() - 1)
			_modifier.active = true
			_on_dismember_modify(_skeleton)

	for st in _stump_attachments:
		if is_instance_valid(st):
			st.queue_free()
	_stump_attachments.clear()
	if mesh != null:
		mesh.visible = false
	BloodVFX.spawn_gore_explosion(tree, center_pos, _gib_color)


func _attach_stump(parent_bone: String, cut_bone: String, rad: float, tree: SceneTree) -> void:
	if _skeleton.find_bone(parent_bone) == -1:
		return
	var ba := BoneAttachment3D.new()
	ba.name = "Stump_" + cut_bone
	ba.bone_name = parent_bone
	_skeleton.add_child(ba)
	_stump_attachments.append(ba)

	var cap := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad * 0.92
	sm.height = rad * 1.35
	cap.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.02, 0.03)
	mat.roughness = 0.25
	cap.material_override = mat
	var cut_idx: int = _skeleton.find_bone(cut_bone)
	var p_idx: int = _skeleton.find_bone(parent_bone)
	if cut_idx != -1 and p_idx != -1:
		var rel: Transform3D = _skeleton.get_bone_global_pose(p_idx).affine_inverse() * _skeleton.get_bone_global_pose(cut_idx)
		cap.position = rel.origin * 0.85
	ba.add_child(cap)

	var marrow := MeshInstance3D.new()
	var bm_tip := CylinderMesh.new()
	bm_tip.top_radius = rad * 0.28
	bm_tip.bottom_radius = rad * 0.32
	bm_tip.height = rad * 0.85
	marrow.mesh = bm_tip
	var marrow_mat := StandardMaterial3D.new()
	marrow_mat.albedo_color = Color(0.90, 0.86, 0.78)
	marrow_mat.roughness = 0.45
	marrow.material_override = marrow_mat
	cap.add_child(marrow)

	var spray := CPUParticles3D.new()
	spray.one_shot = true
	spray.amount = 36
	spray.lifetime = 0.85
	spray.explosiveness = 0.28
	spray.emitting = true
	spray.direction = Vector3.UP
	spray.spread = 45.0
	spray.initial_velocity_min = 1.8
	spray.initial_velocity_max = 4.2
	spray.gravity = Vector3(0.0, -14.0, 0.0)
	spray.scale_amount_min = 0.5
	spray.scale_amount_max = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.12, 0.12)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(0.75, 0.02, 0.03, 0.92)
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = pmat
	spray.mesh = qm
	cap.add_child(spray)
	if tree != null:
		var wr_sp: WeakRef = weakref(spray)
		tree.create_timer(1.6).timeout.connect(func() -> void:
			var obj: Variant = wr_sp.get_ref()
			if obj != null and is_instance_valid(obj):
				(obj as Node).queue_free()
		)


func _spawn_severed_gib(spec: Dictionary, world_pos: Vector3, launch_dir: Vector3, launch_speed: float, tree: SceneTree) -> void:
	if tree == null or tree.current_scene == null:
		return
	var rb := RigidBody3D.new()
	rb.name = "SeveredGib_" + str(spec["root"])
	rb.mass = 2.0
	rb.gravity_scale = 1.8
	rb.collision_layer = 8
	rb.collision_mask = 1 | 8
	rb.add_to_group("physics_props")
	tree.current_scene.add_child(rb)
	rb.global_position = world_pos + Vector3(0.0, 0.08, 0.0)

	var col := CollisionShape3D.new()
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _gib_color
	mat.roughness = 0.55

	var rad: float = float(spec["radius"])
	var h: float = float(spec["height"])
	if str(spec["shape"]) == "sphere":
		var sp := SphereShape3D.new()
		sp.radius = rad
		col.shape = sp
		var sm := SphereMesh.new()
		sm.radius = rad
		sm.height = h
		mi.mesh = sm
	else:
		var cp := CapsuleShape3D.new()
		cp.radius = rad
		cp.height = h
		col.shape = cp
		var cm := CapsuleMesh.new()
		cm.radius = rad
		cm.height = h
		mi.mesh = cm
	mi.material_override = mat
	rb.add_child(col)
	rb.add_child(mi)

	# Bloody meat cap on the severed end
	var meat := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = rad * 0.85
	mm.height = rad * 0.9
	meat.mesh = mm
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.36, 0.02, 0.03)
	mmat.roughness = 0.25
	meat.material_override = mmat
	meat.position = Vector3(0.0, -h * 0.42 if str(spec["shape"]) != "sphere" else -rad * 0.55, 0.0)
	rb.add_child(meat)

	var gib_bone := MeshInstance3D.new()
	var gb_mesh := CylinderMesh.new()
	gb_mesh.top_radius = rad * 0.25
	gb_mesh.bottom_radius = rad * 0.28
	gb_mesh.height = rad * 0.75
	gib_bone.mesh = gb_mesh
	var gb_mat := StandardMaterial3D.new()
	gb_mat.albedo_color = Color(0.90, 0.86, 0.78)
	gb_mat.roughness = 0.45
	gib_bone.material_override = gb_mat
	gib_bone.position = meat.position
	rb.add_child(gib_bone)

	var dir: Vector3 = (launch_dir.normalized() + Vector3.UP * 0.45).normalized()
	rb.linear_velocity = dir * clampf(launch_speed, 5.5, 18.0)
	rb.angular_velocity = Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))

	var wr_gib: WeakRef = weakref(rb)
	tree.create_timer(24.0).timeout.connect(func() -> void:
		var obj: Variant = wr_gib.get_ref()
		if obj != null and is_instance_valid(obj):
			(obj as Node).queue_free()
	)
