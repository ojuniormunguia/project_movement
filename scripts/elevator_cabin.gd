class_name ElevatorCabin
extends Node3D
## Portal-style walk-in service elevator cabin with sliding steel doors,
## warm overhead lamp, rumble feedback, and a cracked live-reflective mirror on the back wall.

var _door_l: StaticBody3D = null
var _door_r: StaticBody3D = null
var _door_open_amount: float = 0.0
var _door_target_open: float = 0.0
var _floor_sign: Label3D = null
var _cabin_light: OmniLight3D = null
var _mirror_vp: SubViewport = null
var _mirror_cam: Camera3D = null
var _mirror_mesh: MeshInstance3D = null
var _rumble_active: bool = false
var _rumble_t: float = 0.0
var _cabin_origin: Vector3 = Vector3.ZERO


static func build_at(parent: Node3D, door_pos: Vector3, floor_num: int, wall_mat: Material) -> ElevatorCabin:
	var cab := ElevatorCabin.new()
	cab.name = "ServiceElevatorCabin"
	cab.position = door_pos
	cab._cabin_origin = door_pos
	cab.add_to_group("club_elevator_cabin")
	parent.add_child(cab)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.24, 0.26, 0.30)
	steel_mat.metallic = 0.72
	steel_mat.roughness = 0.34

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.14, 0.14, 0.17)
	floor_mat.metallic = 0.45
	floor_mat.roughness = 0.55

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.85, 0.72, 0.32)
	trim_mat.metallic = 0.85
	trim_mat.roughness = 0.25

	# Door frame on North side of cabin (z = 0, facing -Z into the club)
	# Wide surround trim seals up to a 2-cell (4.0m x 3.0m) carved custom-level voxel opening cleanly.
	OfficeArenaBuilder._add_box(cab, "ElevFrame_L", Vector3(0.72, 3.20, 0.56), Vector3(-1.66, 1.60, 0.04), wall_mat)
	OfficeArenaBuilder._add_box(cab, "ElevFrame_R", Vector3(0.72, 3.20, 0.56), Vector3(1.66, 1.60, 0.04), wall_mat)
	OfficeArenaBuilder._add_box(cab, "ElevHeader", Vector3(4.06, 0.62, 0.62), Vector3(0.0, 3.01, 0.04), wall_mat)

	# Enclosed cabin interior extending South (+Z: 0.2 .. 3.4)
	OfficeArenaBuilder._add_box(cab, "CabinFloor", Vector3(3.4, 0.24, 3.4), Vector3(0.0, -0.10, 1.7), floor_mat)
	OfficeArenaBuilder._add_box(cab, "CabinCeiling", Vector3(3.4, 0.24, 3.4), Vector3(0.0, 3.12, 1.7), steel_mat)
	OfficeArenaBuilder._add_box(cab, "CabinWall_W", Vector3(0.24, 3.1, 3.4), Vector3(-1.62, 1.55, 1.7), steel_mat)
	OfficeArenaBuilder._add_box(cab, "CabinWall_E", Vector3(0.24, 3.1, 3.4), Vector3(1.62, 1.55, 1.7), steel_mat)
	OfficeArenaBuilder._add_box(cab, "CabinWall_Back", Vector3(3.4, 3.1, 0.26), Vector3(0.0, 1.55, 3.32), steel_mat)

	# Brass handrails inside cabin
	OfficeArenaBuilder._add_box(cab, "Rail_W", Vector3(0.08, 0.08, 2.5), Vector3(-1.44, 0.96, 1.75), trim_mat)
	OfficeArenaBuilder._add_box(cab, "Rail_E", Vector3(0.08, 0.08, 2.5), Vector3(1.44, 0.96, 1.75), trim_mat)

	# Two sliding steel doors
	cab._door_l = cab._make_sliding_door("ElevatorDoor_L", Vector3(-0.68, 1.38, 0.05), steel_mat)
	cab._door_r = cab._make_sliding_door("ElevatorDoor_R", Vector3(0.68, 1.38, 0.05), steel_mat)

	# Floor indicator sign above doorway
	cab._floor_sign = Label3D.new()
	cab._floor_sign.name = "ElevatorFloorSign"
	cab._floor_sign.text = "B%dF  •  SERVICE ELEVATOR" % floor_num
	cab._floor_sign.font_size = 40
	cab._floor_sign.outline_size = 8
	cab._floor_sign.modulate = Color(0.32, 1.0, 0.62)
	cab._floor_sign.position = Vector3(0.0, 2.86, -0.34)
	cab._floor_sign.rotation.y = PI
	cab.add_child(cab._floor_sign)

	# Warm interior elevator light
	cab._cabin_light = OmniLight3D.new()
	cab._cabin_light.name = "ElevatorBeacon"
	cab._cabin_light.position = Vector3(0.0, 2.65, 1.6)
	cab._cabin_light.light_color = Color(1.0, 0.90, 0.72)
	cab._cabin_light.light_energy = 2.4
	cab._cabin_light.omni_range = 7.5
	cab._cabin_light.add_to_group("club_elevator_lights")
	cab.add_child(cab._cabin_light)

	# Broken Reflective Mirror on the back wall (z = 3.16, facing -Z toward player)
	cab._build_broken_mirror()
	cab.set_doors_immediate(false)
	return cab


func _make_sliding_door(node_name: String, pos: Vector3, mat: Material) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.36, 2.75, 0.14)
	col.shape = bs
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.36, 2.75, 0.14)
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	add_child(sb)
	return sb


func _build_broken_mirror() -> void:
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.16, 0.16, 0.18)
	frame_mat.metallic = 0.8
	frame_mat.roughness = 0.3
	OfficeArenaBuilder._add_box(self, "MirrorFrame", Vector3(2.02, 1.46, 0.06), Vector3(0.0, 1.56, 3.16), frame_mat)

	_mirror_vp = SubViewport.new()
	_mirror_vp.name = "MirrorSubViewport"
	_mirror_vp.size = Vector2i(256, 192)
	_mirror_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror_vp.own_world_3d = false
	add_child(_mirror_vp)

	_mirror_cam = Camera3D.new()
	_mirror_cam.name = "MirrorCamera"
	_mirror_cam.fov = 56.0
	_mirror_cam.near = 0.1
	_mirror_cam.far = 30.0
	_mirror_vp.add_child(_mirror_cam)

	_mirror_mesh = MeshInstance3D.new()
	_mirror_mesh.name = "BrokenMirrorMesh"
	var qm := QuadMesh.new()
	qm.size = Vector2(1.88, 1.34)
	_mirror_mesh.mesh = qm
	_mirror_mesh.position = Vector3(0.0, 1.56, 3.12)
	_mirror_mesh.rotation.y = PI

	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D mirror_tex : source_color;
void fragment() {
	vec2 uv = vec2(1.0 - UV.x, UV.y);
	vec2 impact = vec2(0.74, 0.34);
	vec2 d = uv - impact;
	float dist = length(d);
	float ang = atan(d.y, d.x);
	float shard_id = floor((ang + 3.14159) / 0.48);
	vec2 shard_shift = vec2(sin(shard_id * 12.9898), cos(shard_id * 78.233)) * 0.012 * smoothstep(0.55, 0.02, dist);
	float ring1 = abs(dist - 0.14);
	float ring2 = abs(dist - 0.31);
	float spoke = abs(fract((ang + 3.14159) / 0.48) - 0.5) * max(dist, 0.04);
	float crack = smoothstep(0.011, 0.002, spoke) * step(dist, 0.68)
				+ smoothstep(0.009, 0.002, ring1) * 0.85
				+ smoothstep(0.008, 0.002, ring2) * 0.65
				+ smoothstep(0.032, 0.0, dist);
	crack = clamp(crack, 0.0, 1.0);
	vec3 refl = texture(mirror_tex, clamp(uv + shard_shift, vec2(0.01), vec2(0.99))).rgb;
	refl = mix(refl, vec3(0.76, 0.86, 0.92), 0.14);
	vec2 edge = abs(UV - vec2(0.5)) * 2.0;
	float vig = smoothstep(0.70, 1.05, max(edge.x, edge.y));
	refl *= (1.0 - vig * 0.42);
	ALBEDO = mix(refl, vec3(0.92, 0.96, 1.0), crack * 0.85);
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = sh
	smat.set_shader_parameter("mirror_tex", _mirror_vp.get_texture())
	_mirror_mesh.material_override = smat
	add_child(_mirror_mesh)


func _process(delta: float) -> void:
	_door_open_amount = move_toward(_door_open_amount, _door_target_open, delta * 1.9)
	if _door_l != null and is_instance_valid(_door_l):
		_door_l.position.x = lerpf(-0.68, -1.62, _door_open_amount)
	if _door_r != null and is_instance_valid(_door_r):
		_door_r.position.x = lerpf(0.68, 1.62, _door_open_amount)

	if _rumble_active:
		_rumble_t += delta * 26.0
		position = _cabin_origin + Vector3(sin(_rumble_t * 1.3) * 0.012, cos(_rumble_t * 1.9) * 0.016, 0.0)
	else:
		position = _cabin_origin

	if _mirror_vp != null and is_instance_valid(_mirror_vp) and _mirror_cam != null and is_instance_valid(_mirror_cam) and _mirror_mesh != null:
		var p: Node3D = get_tree().get_first_node_in_group("player") as Node3D if get_tree() != null else null
		var near_elev: bool = (_door_open_amount > 0.05 or _rumble_active) and p != null and is_instance_valid(p) and p.global_position.distance_squared_to(global_position) < 121.0
		if not near_elev:
			if _mirror_vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
				_mirror_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		else:
			if _mirror_vp.render_target_update_mode != SubViewport.UPDATE_WHEN_VISIBLE:
				_mirror_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
			var mirror_world: Vector3 = _mirror_mesh.global_position
			var target_pos: Vector3 = p.global_position + Vector3(0.0, 1.38, 0.0)
			var cam_pos: Vector3 = Vector3(mirror_world.x, mirror_world.y + 0.02, mirror_world.z + 0.35)
			_mirror_cam.global_position = cam_pos
			if cam_pos.distance_squared_to(target_pos) > 0.02:
				_mirror_cam.look_at(target_pos, Vector3.UP)


func open_doors() -> void:
	_door_target_open = 1.0


func close_doors() -> void:
	_door_target_open = 0.0


func set_doors_immediate(is_open: bool) -> void:
	_door_target_open = 1.0 if is_open else 0.0
	_door_open_amount = _door_target_open
	if _door_l != null and is_instance_valid(_door_l):
		_door_l.position.x = -1.62 if is_open else -0.68
	if _door_r != null and is_instance_valid(_door_r):
		_door_r.position.x = 1.62 if is_open else 0.68


func set_floor_number(floor_num: int) -> void:
	if _floor_sign != null:
		_floor_sign.text = "B%dF  •  SERVICE ELEVATOR" % floor_num


func set_rumble(active: bool) -> void:
	_rumble_active = active
	if not active:
		position = _cabin_origin


func is_point_inside(world_pos: Vector3) -> bool:
	var local_p: Vector3 = to_local(world_pos)
	return absf(local_p.x) <= 1.32 and local_p.z >= 0.45 and local_p.z <= 3.05 and absf(local_p.y) <= 2.4


func get_interior_center_world() -> Vector3:
	return to_global(Vector3(0.0, 0.08, 1.55))


func is_doors_open() -> bool:
	return _door_open_amount > 0.75
