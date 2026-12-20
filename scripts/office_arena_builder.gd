class_name OfficeArenaBuilder
extends RefCounted

const DestructibleWallScript := preload("res://scripts/destructible_wall.gd")
const CELL: float = 8.0
const FLOOR_H: float = 3.6

enum CellType {
	SOLID = 0,
	STAIR_RUN = 1,
	STAIR_OPEN = 2,
	ATRIUM_VOID = 3,
	ENTRY_SAFE = 4,
	STAIR_LANDING = 5,
}


static func build_office_arena(
	level_geometry: Node3D,
	cover_spots_root: Node3D,
	spawn_points_root: Node3D,
	physics_props_root: Node3D
) -> void:
	build_procedural_office(level_geometry, cover_spots_root, spawn_points_root, physics_props_root, 3, 42)


static func _cell_x(gx: int, half_w: float) -> float:
	return -half_w + (float(gx) + 0.5) * CELL


static func _cell_z(gz: int, half_d: float) -> float:
	return -half_d + (float(gz) + 0.5) * CELL


static func build_procedural_office(
	level_geometry: Node3D,
	cover_spots_root: Node3D,
	spawn_points_root: Node3D,
	physics_props_root: Node3D,
	level_num: int = 1,
	seed_val: int = 0
) -> Dictionary:
	if level_geometry == null:
		return {}

	for child in level_geometry.get_children().duplicate():
		level_geometry.remove_child(child)
		child.queue_free()
	if cover_spots_root != null:
		for child in cover_spots_root.get_children().duplicate():
			cover_spots_root.remove_child(child)
			child.queue_free()
	if spawn_points_root != null:
		for child in spawn_points_root.get_children().duplicate():
			spawn_points_root.remove_child(child)
			child.queue_free()
	if physics_props_root != null:
		for child in physics_props_root.get_children().duplicate():
			physics_props_root.remove_child(child)
			child.queue_free()

	var lvl: int = maxi(level_num, 1)
	var cols: int = clampi(4 + int(lvl / 2), 4, 8)
	var rows: int = clampi(4 + int((lvl - 1) / 2), 4, 7)
	var num_floors: int = 2 if lvl <= 2 else 3
	var full_w: float = float(cols) * CELL
	var full_d: float = float(rows) * CELL
	var half_w: float = full_w * 0.5
	var half_d: float = full_d * 0.5
	var total_h: float = float(num_floors) * FLOOR_H + 0.4

	var rng := RandomNumberGenerator.new()
	var used_seed: int = seed_val if seed_val != 0 else (int(Time.get_ticks_usec()) ^ (lvl * 2654435761))
	rng.seed = used_seed
	var layout_style: int = rng.randi_range(0, 3) if seed_val == 0 else (lvl % 4)

	var mat_floor: Material = DevMaterials.ground()
	var mat_wall: Material = DevMaterials.wall_press_surface()
	var mat_cover: Material = DevMaterials.vault_wall()
	var mat_mezz: Material = DevMaterials.climb_platform()
	var mat_stair: Material = DevMaterials.stairs_ramp()

	var ground_grp := Node3D.new()
	ground_grp.name = "Ground"
	level_geometry.add_child(ground_grp)

	var walls_grp := Node3D.new()
	walls_grp.name = "WallPressTestZone"
	level_geometry.add_child(walls_grp)

	var cover_grp := Node3D.new()
	cover_grp.name = "TacticalCover"
	level_geometry.add_child(cover_grp)

	var mezz_grp := Node3D.new()
	mezz_grp.name = "LedgePlatforms"
	level_geometry.add_child(mezz_grp)

	var stair_grp := Node3D.new()
	stair_grp.name = "StairsAndRamps"
	level_geometry.add_child(stair_grp)

	var lights_grp := Node3D.new()
	lights_grp.name = "Lights"
	level_geometry.add_child(lights_grp)

	# 1. Initialize Cell-Type Ownership Matrix: grid[f][gx][gz]
	var grid: Array = []
	for f in range(num_floors):
		var floor_cols: Array = []
		for gx in range(cols):
			var col_rows: Array = []
			for gz in range(rows):
				col_rows.append(CellType.SOLID)
			floor_cols.append(col_rows)
		grid.append(floor_cols)

	# Player Entry Cell (South Center on Floor 0)
	var entry_gx: int = int(cols / 2)
	var entry_gz: int = rows - 1
	grid[0][entry_gx][entry_gz] = CellType.ENTRY_SAFE
	var player_spawn := Vector3(_cell_x(entry_gx, half_w), 0.08, _cell_z(entry_gz, half_d))

	# Stairwells Floor 0 -> Floor 1 (gx = 0 and gx = cols - 1)
	var stair_z: int = clampi(rows - 2, 1, rows - 2)
	for sx_idx in [0, cols - 1]:
		grid[0][sx_idx][stair_z + 1] = CellType.STAIR_LANDING
		grid[0][sx_idx][stair_z] = CellType.STAIR_RUN
		grid[1][sx_idx][stair_z] = CellType.STAIR_OPEN
		grid[1][sx_idx][stair_z - 1] = CellType.STAIR_LANDING
		var st_name: String = "Stair_South_West" if sx_idx == 0 else "Stair_South_East"
		var sx_w: float = _cell_x(sx_idx, half_w)
		var sz_w: float = _cell_z(stair_z, half_d)
		_build_staircase(stair_grp, st_name, Vector3(sx_w, 0.0, sz_w + 4.0), Vector3(sx_w, FLOOR_H, sz_w - 4.0), 3.2, 16, mat_stair)

	# Stairwells Floor 1 -> Floor 2 (when 3 floors, rows >= 5)
	if num_floors >= 3:
		var up_z: int = 1
		for ux_idx in [0, cols - 1]:
			grid[1][ux_idx][up_z - 1] = CellType.STAIR_LANDING
			grid[1][ux_idx][up_z] = CellType.STAIR_RUN
			grid[2][ux_idx][up_z] = CellType.STAIR_OPEN
			grid[2][ux_idx][up_z + 1] = CellType.STAIR_LANDING
			var ust_name: String = "Stair_Upper_West" if ux_idx == 0 else "Stair_Upper_East"
			var ux_w: float = _cell_x(ux_idx, half_w)
			var uz_w: float = _cell_z(up_z, half_d)
			_build_staircase(stair_grp, ust_name, Vector3(ux_w, FLOOR_H, uz_w - 4.0), Vector3(ux_w, FLOOR_H * 2.0, uz_w + 4.0), 3.2, 16, mat_stair)

	# Atrium Void Carving on Floor 1+ (centered, never touching perimeter stairwells)
	if layout_style == 2 or (cols >= 5 and rows >= 5 and rng.randf() < 0.65):
		for f in range(1, num_floors):
			for gx in range(1, cols - 1):
				for gz in range(1, rows - 1):
					if grid[f][gx][gz] == CellType.SOLID:
						if gx >= 1 and gx <= cols - 2 and gz >= 1 and gz <= rows - 2:
							if layout_style == 2 or (gx == int(cols / 2) and gz == int(rows / 2)):
								grid[f][gx][gz] = CellType.ATRIUM_VOID

	# 2. Ground Floor & Outer Perimeter Walls
	_add_box(ground_grp, "LobbyFloor", Vector3(full_w, 1.0, full_d), Vector3(0.0, -0.5, 0.0), mat_floor)
	_add_box(walls_grp, "OuterWall_N", Vector3(full_w + 2.0, total_h, 1.0), Vector3(0.0, total_h * 0.5, -(half_d + 0.5)), mat_wall)
	_add_box(walls_grp, "OuterWall_S", Vector3(full_w + 2.0, total_h, 1.0), Vector3(0.0, total_h * 0.5, half_d + 0.5), mat_wall)
	_add_box(walls_grp, "OuterWall_W", Vector3(1.0, total_h, full_d), Vector3(-(half_w + 0.5), total_h * 0.5, 0.0), mat_wall)
	_add_box(walls_grp, "OuterWall_E", Vector3(1.0, total_h, full_d), Vector3(half_w + 0.5, total_h * 0.5, 0.0), mat_wall)

	# 3. Upper Floor Slabs, Stair Shaft Side Strips & Atrium Railings
	for f in range(1, num_floors):
		var slab_y: float = float(f) * FLOOR_H - 0.18
		for gx in range(cols):
			for gz in range(rows):
				var ct: int = int(grid[f][gx][gz])
				var cx: float = _cell_x(gx, half_w)
				var cz: float = _cell_z(gz, half_d)
				if ct == CellType.SOLID or ct == CellType.STAIR_LANDING or ct == CellType.STAIR_RUN:
					_add_box(mezz_grp, "Slab_F%d_%d_%d" % [f, gx, gz], Vector3(CELL, 0.36, CELL), Vector3(cx, slab_y, cz), mat_mezz)
				elif ct == CellType.STAIR_OPEN:
					_add_box(mezz_grp, "ShaftStripL_F%d_%d_%d" % [f, gx, gz], Vector3(2.2, 0.36, CELL), Vector3(cx - 2.9, slab_y, cz), mat_mezz)
					_add_box(mezz_grp, "ShaftStripR_F%d_%d_%d" % [f, gx, gz], Vector3(2.2, 0.36, CELL), Vector3(cx + 2.9, slab_y, cz), mat_mezz)
					_add_box(cover_grp, "ShaftRailL_F%d_%d_%d" % [f, gx, gz], Vector3(0.24, 1.0, CELL - 0.4), Vector3(cx - 1.85, float(f) * FLOOR_H + 0.5, cz), mat_cover)
					_add_box(cover_grp, "ShaftRailR_F%d_%d_%d" % [f, gx, gz], Vector3(0.24, 1.0, CELL - 0.4), Vector3(cx + 1.85, float(f) * FLOOR_H + 0.5, cz), mat_cover)

				# Add railings along any edge bordering ATRIUM_VOID
				if ct in [CellType.SOLID, CellType.STAIR_LANDING, CellType.STAIR_RUN]:
					if gx + 1 < cols and int(grid[f][gx + 1][gz]) == CellType.ATRIUM_VOID:
						_add_box(cover_grp, "AtriumRailE_F%d_%d_%d" % [f, gx, gz], Vector3(0.26, 1.0, CELL - 0.3), Vector3(cx + CELL * 0.5 - 0.15, float(f) * FLOOR_H + 0.5, cz), mat_cover)
					if gx - 1 >= 0 and int(grid[f][gx - 1][gz]) == CellType.ATRIUM_VOID:
						_add_box(cover_grp, "AtriumRailW_F%d_%d_%d" % [f, gx, gz], Vector3(0.26, 1.0, CELL - 0.3), Vector3(cx - CELL * 0.5 + 0.15, float(f) * FLOOR_H + 0.5, cz), mat_cover)
					if gz + 1 < rows and int(grid[f][gx][gz + 1]) == CellType.ATRIUM_VOID:
						_add_box(cover_grp, "AtriumRailS_F%d_%d_%d" % [f, gx, gz], Vector3(CELL - 0.3, 1.0, 0.26), Vector3(cx, float(f) * FLOOR_H + 0.5, cz + CELL * 0.5 - 0.15), mat_cover)
					if gz - 1 >= 0 and int(grid[f][gx][gz - 1]) == CellType.ATRIUM_VOID:
						_add_box(cover_grp, "AtriumRailN_F%d_%d_%d" % [f, gx, gz], Vector3(CELL - 0.3, 1.0, 0.26), Vector3(cx, float(f) * FLOOR_H + 0.5, cz - CELL * 0.5 + 0.15), mat_cover)

	# Perimeter Roof Overhangs (leaving central skylight open)
	var roof_y: float = float(num_floors) * FLOOR_H + 0.2
	_add_box(walls_grp, "Roof_N", Vector3(full_w, 0.4, CELL), Vector3(0.0, roof_y, -half_d + CELL * 0.5), mat_wall)
	_add_box(walls_grp, "Roof_S", Vector3(full_w, 0.4, CELL), Vector3(0.0, roof_y, half_d - CELL * 0.5), mat_wall)

	# Parkour climbable crate adjacent to Entry Safe cell
	var climb_gx: int = maxi(entry_gx - 1, 1)
	if int(grid[0][climb_gx][entry_gz]) == CellType.SOLID:
		_add_box(mezz_grp, "ClimbStep_1", Vector3(2.6, 1.8, 2.6), Vector3(_cell_x(climb_gx, half_w), 0.9, _cell_z(entry_gz, half_d)), mat_mezz)

	# 4. Interior Partitions, Furniture, Cover Spots, Enemy Spawns & Props
	var cover_spots: Array[Vector3] = []
	var enemy_spawns: Array[Vector3] = []
	var prop_spots: Array[Vector3] = []
	var light_idx: int = 0

	for f in range(num_floors):
		var fy: float = float(f) * FLOOR_H
		for gx in range(cols):
			for gz in range(rows):
				var ct: int = int(grid[f][gx][gz])
				if ct != CellType.SOLID:
					continue
				var cx: float = _cell_x(gx, half_w)
				var cz: float = _cell_z(gz, half_d)
				var cell_center := Vector3(cx, fy, cz)

				# Overhead ceiling light on every 2nd solid cell (always includes OfficeLight_0)
				if (gx + gz + f) % 2 == 0 or light_idx == 0:
					_add_ceiling_light(lights_grp, "OfficeLight_%d" % light_idx, Vector3(cx, fy + FLOOR_H - 0.42, cz))
					light_idx += 1

				# Keep climb_crate cell free of furniture
				if f == 0 and gx == climb_gx and gz == entry_gz:
					cover_spots.append(cell_center + Vector3(2.0, 0.0, 0.0))
					continue

				# Doorway-gapped partition walls (including destructible drywall & breakable glass panels)
				if gx > 0 and gx < cols - 1 and int(grid[f][gx + 1][gz]) == CellType.SOLID and ((gx + gz + f + layout_style) % 3 == 0):
					if (gx + f) % 2 == 0:
						_add_destructible_wall(walls_grp, "DestrE_A_F%d_%d_%d" % [f, gx, gz], Vector3(0.28, 2.8, 2.3), Vector3(cx + CELL * 0.5, fy + 1.4, cz - 2.85), DestructibleWallScript.WallKind.DRYWALL, mat_wall)
						_add_destructible_wall(walls_grp, "DestrE_B_F%d_%d_%d" % [f, gx, gz], Vector3(0.14, 2.6, 2.3), Vector3(cx + CELL * 0.5, fy + 1.3, cz + 2.85), DestructibleWallScript.WallKind.GLASS, mat_wall)
					else:
						_add_box(walls_grp, "PartE_A_F%d_%d_%d" % [f, gx, gz], Vector3(0.35, 3.2, 2.3), Vector3(cx + CELL * 0.5, fy + 1.6, cz - 2.85), mat_wall)
						_add_destructible_wall(walls_grp, "DestrE_C_F%d_%d_%d" % [f, gx, gz], Vector3(0.28, 2.8, 2.3), Vector3(cx + CELL * 0.5, fy + 1.4, cz + 2.85), DestructibleWallScript.WallKind.DRYWALL, mat_wall)
				if gz > 0 and gz < rows - 1 and int(grid[f][gx][gz + 1]) == CellType.SOLID and ((gx * 2 + gz + f + layout_style) % 4 == 1):
					_add_box(walls_grp, "PartS_A_F%d_%d_%d" % [f, gx, gz], Vector3(2.3, 3.2, 0.35), Vector3(cx - 2.85, fy + 1.6, cz + CELL * 0.5), mat_wall)
					_add_destructible_wall(walls_grp, "DestrS_B_F%d_%d_%d" % [f, gx, gz], Vector3(2.3, 2.6, 0.14), Vector3(cx + 2.85, fy + 1.3, cz + CELL * 0.5), DestructibleWallScript.WallKind.GLASS, mat_wall)

				# Interior cover module strictly inside cell's inner 4.8m x 4.8m core (>= 1.6m walkway around)
				var mod_kind: int = (gx + gz * 2 + f + layout_style + rng.randi_range(0, 1)) % 4
				match mod_kind:
					0:
						# L-shaped cubicle desk
						_add_box(cover_grp, "CubDesk_F%d_%d_%d" % [f, gx, gz], Vector3(3.0, 0.98, 0.75), cell_center + Vector3(0.0, 0.49, -0.5), mat_cover)
						_add_box(cover_grp, "CubSide_F%d_%d_%d" % [f, gx, gz], Vector3(0.75, 1.05, 2.2), cell_center + Vector3(-1.12, 0.525, 0.3), mat_cover)
						cover_spots.append(cell_center + Vector3(0.0, 0.0, -1.6))
						cover_spots.append(cell_center + Vector3(0.2, 0.0, 0.8))
						prop_spots.append(cell_center + Vector3(0.4, 0.0, 0.6))
					1:
						# Server rack / high pillar pair
						_add_box(walls_grp, "RackA_F%d_%d_%d" % [f, gx, gz], Vector3(1.1, 2.35, 1.6), cell_center + Vector3(-1.2, 1.175, 0.0), mat_wall)
						_add_box(walls_grp, "RackB_F%d_%d_%d" % [f, gx, gz], Vector3(1.1, 2.35, 1.6), cell_center + Vector3(1.2, 1.175, 0.0), mat_wall)
						cover_spots.append(cell_center + Vector3(-2.3, 0.0, 0.0))
						cover_spots.append(cell_center + Vector3(2.3, 0.0, 0.0))
						prop_spots.append(cell_center + Vector3(0.0, 0.0, 1.4))
					2:
						# Double waist-high tactical barriers
						_add_box(cover_grp, "BarA_F%d_%d_%d" % [f, gx, gz], Vector3(2.8, 1.02, 0.55), cell_center + Vector3(0.0, 0.51, -1.1), mat_cover)
						_add_box(cover_grp, "BarB_F%d_%d_%d" % [f, gx, gz], Vector3(2.8, 1.02, 0.55), cell_center + Vector3(0.0, 0.51, 1.1), mat_cover)
						cover_spots.append(cell_center + Vector3(0.0, 0.0, -2.0))
						cover_spots.append(cell_center + Vector3(0.0, 0.0, 2.0))
						prop_spots.append(cell_center)
					_:
						# Conference table + corner screen
						_add_box(cover_grp, "ConfTbl_F%d_%d_%d" % [f, gx, gz], Vector3(2.8, 0.92, 1.4), cell_center + Vector3(0.0, 0.46, 0.0), mat_cover)
						cover_spots.append(cell_center + Vector3(0.0, 0.0, -1.6))
						cover_spots.append(cell_center + Vector3(0.0, 0.0, 1.6))
						prop_spots.append(cell_center + Vector3(0.0, 0.0, 1.3))

				# Register Enemy Spawn strictly inside bounds and well away from player_spawn
				var sp_pos := Vector3(clampf(cx + 2.2, -(half_w - 1.8), half_w - 1.8), fy + 0.08, clampf(cz - 2.2, -(half_d - 1.8), half_d - 1.8))
				if sp_pos.distance_to(player_spawn) >= 9.5:
					enemy_spawns.append(sp_pos)

	# Ensure at least 20 spawns even on compact grids by adding safe perimeter walkway spawns
	for f in range(num_floors):
		var fy: float = float(f) * FLOOR_H
		for gx in range(cols):
			for gz in range(rows):
				if enemy_spawns.size() >= 22:
					break
				if int(grid[f][gx][gz]) == CellType.SOLID:
					var sp_alt := Vector3(_cell_x(gx, half_w) - 2.2, fy + 0.08, _cell_z(gz, half_d) + 2.2)
					if sp_alt.distance_to(player_spawn) >= 9.5 and not (f == 0 and gx == climb_gx and gz == entry_gz):
						enemy_spawns.append(sp_alt)

	if cover_spots_root != null:
		for si in range(cover_spots.size()):
			var m := Marker3D.new()
			m.name = "CoverSpot_%d" % si
			m.position = cover_spots[si]
			m.add_to_group("cover_spots")
			cover_spots_root.add_child(m)

	if spawn_points_root != null:
		for ei in range(enemy_spawns.size()):
			var em := Marker3D.new()
			em.name = "EnemySpawn_%d" % ei
			em.position = enemy_spawns[ei]
			em.add_to_group("enemy_spawns")
			spawn_points_root.add_child(em)

	# 5. Medkit Spawns across valid SOLID cells
	var med_root := Node3D.new()
	med_root.name = "MedkitSpawnPoints"
	level_geometry.add_child(med_root)
	var med_count: int = 0
	for f in range(num_floors):
		for gx in range(cols):
			for gz in range(rows):
				if med_count >= 6:
					break
				if int(grid[f][gx][gz]) == CellType.SOLID and not (f == 0 and gx == climb_gx and gz == entry_gz):
					if (gx + gz + f) % 3 == 1:
						var mm := Marker3D.new()
						mm.name = "MedkitSpawn_%d" % med_count
						mm.position = Vector3(_cell_x(gx, half_w) + 2.3, float(f) * FLOOR_H + 0.08, _cell_z(gz, half_d) + 2.3)
						mm.add_to_group("medkit_spawns")
						med_root.add_child(mm)
						med_count += 1

	# 6. Interactable Physics Props strictly inside valid cells
	if physics_props_root != null:
		_populate_physics_props(physics_props_root, prop_spots)

	return {
		"player_spawn": player_spawn,
		"footprint": Vector2(full_w, full_d),
		"floors": num_floors,
		"seed": used_seed,
		"layout_style": layout_style,
		"bounds_min": Vector3(-half_w + 0.4, -2.0, -half_d + 0.4),
		"bounds_max": Vector3(half_w - 0.4, total_h + 2.5, half_d - 0.4),
	}


static func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	sb.collision_layer = 1
	sb.collision_mask = 0
	parent.add_child(sb)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	sb.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)


static func _add_ceiling_light(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var panel := MeshInstance3D.new()
	panel.name = node_name
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 0.08, 0.65)
	panel.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.98, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.88, 0.94, 1.0)
	mat.emission_energy_multiplier = 2.2
	panel.material_override = mat
	panel.position = pos
	parent.add_child(panel)

	var omni := OmniLight3D.new()
	omni.light_color = Color(0.92, 0.95, 1.0)
	omni.light_energy = 1.6
	omni.omni_range = 12.0
	omni.shadow_enabled = false
	omni.position = Vector3(0.0, -0.35, 0.0)
	panel.add_child(omni)


static func _build_staircase(parent: Node3D, stair_name: String, start_pos: Vector3, end_pos: Vector3, width: float, steps: int, mat: Material) -> void:
	var root := Node3D.new()
	root.name = stair_name
	parent.add_child(root)

	var delta_v: Vector3 = end_pos - start_pos
	var run_len: float = Vector2(delta_v.x, delta_v.z).length()
	var total_len: float = delta_v.length()
	var step_h: float = delta_v.y / float(steps)
	var step_d: float = run_len / float(steps)
	var horiz_yaw: float = atan2(-delta_v.x, -delta_v.z)

	var sb := StaticBody3D.new()
	sb.name = stair_name + "_Collider"
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = start_pos.lerp(end_pos, 0.5) - Vector3(0.0, 0.14, 0.0)
	sb.basis = Basis(Vector3.UP, horiz_yaw) * Basis(Vector3.RIGHT, atan2(delta_v.y, run_len))
	root.add_child(sb)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width + 0.25, 0.28, total_len + 1.4)
	col.shape = bs
	sb.add_child(col)

	var dir_horiz := Vector3(delta_v.x, 0.0, delta_v.z).normalized()
	var top_bridge := StaticBody3D.new()
	top_bridge.name = stair_name + "_TopBridge"
	top_bridge.collision_layer = 1
	top_bridge.collision_mask = 0
	top_bridge.position = end_pos + dir_horiz * 0.12 - Vector3(0.0, 0.18, 0.0)
	top_bridge.rotation.y = horiz_yaw
	root.add_child(top_bridge)
	var tb_col := CollisionShape3D.new()
	var tb_bs := BoxShape3D.new()
	tb_bs.size = Vector3(width + 0.30, 0.36, 0.90)
	tb_col.shape = tb_bs
	top_bridge.add_child(tb_col)
	var tb_mi := MeshInstance3D.new()
	var tb_bm := BoxMesh.new()
	tb_bm.size = Vector3(width + 0.20, 0.36, 0.85)
	tb_mi.mesh = tb_bm
	tb_mi.material_override = mat
	top_bridge.add_child(tb_mi)

	var bot_lip := StaticBody3D.new()
	bot_lip.name = stair_name + "_BotLip"
	bot_lip.collision_layer = 1
	bot_lip.collision_mask = 0
	bot_lip.position = start_pos - dir_horiz * 0.12 - Vector3(0.0, 0.12, 0.0)
	bot_lip.rotation.y = horiz_yaw
	root.add_child(bot_lip)
	var bl_col := CollisionShape3D.new()
	var bl_bs := BoxShape3D.new()
	bl_bs.size = Vector3(width + 0.30, 0.24, 0.80)
	bl_col.shape = bl_bs
	bot_lip.add_child(bl_col)

	for i in range(steps):
		var u: float = (float(i) + 0.5) / float(steps)
		var pos: Vector3 = start_pos.lerp(end_pos, u)
		pos.y = start_pos.y + (float(i) + 0.5) * step_h
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width, step_h, step_d + 0.06)
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		mi.rotation.y = horiz_yaw
		root.add_child(mi)


static func _populate_physics_props(props_root: Node3D, prop_spots: Array[Vector3]) -> void:
	var chair_mat := StandardMaterial3D.new()
	chair_mat.albedo_color = Color(0.18, 0.34, 0.56)
	chair_mat.roughness = 0.7

	var box_mat := StandardMaterial3D.new()
	box_mat.albedo_color = Color(0.68, 0.52, 0.34)
	box_mat.roughness = 0.85

	var monitor_mat := StandardMaterial3D.new()
	monitor_mat.albedo_color = Color(0.12, 0.14, 0.17)
	monitor_mat.roughness = 0.45

	var cooler_mat := StandardMaterial3D.new()
	cooler_mat.albedo_color = Color(0.86, 0.89, 0.92)
	cooler_mat.roughness = 0.35

	var jug_mat := StandardMaterial3D.new()
	jug_mat.albedo_color = Color(0.25, 0.68, 0.92, 0.85)
	jug_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jug_mat.roughness = 0.2

	var plant_pot_mat := StandardMaterial3D.new()
	plant_pot_mat.albedo_color = Color(0.55, 0.32, 0.20)
	plant_pot_mat.roughness = 0.8

	var plant_leaf_mat := StandardMaterial3D.new()
	plant_leaf_mat.albedo_color = Color(0.18, 0.56, 0.24)
	plant_leaf_mat.roughness = 0.72

	var cabinet_mat := StandardMaterial3D.new()
	cabinet_mat.albedo_color = Color(0.42, 0.46, 0.50)
	cabinet_mat.metallic = 0.35
	cabinet_mat.roughness = 0.52

	var printer_mat := StandardMaterial3D.new()
	printer_mat.albedo_color = Color(0.78, 0.80, 0.84)
	printer_mat.roughness = 0.45

	var limit: int = mini(prop_spots.size(), 30)
	for i in range(limit):
		var cp: Vector3 = prop_spots[i]
		match i % 8:
			0:
				_spawn_office_chair(props_root, "Chair_%d" % i, cp, chair_mat)
			1:
				_spawn_crate(props_root, "OfficeBox_%d" % i, cp + Vector3(0.0, 0.25, 0.0), Vector3(0.48, 0.48, 0.48), box_mat)
			2:
				_spawn_monitor(props_root, "Monitor_%d" % i, cp + Vector3(0.0, 0.05, 0.0), monitor_mat)
			3:
				_spawn_water_cooler(props_root, "WaterCooler_%d" % i, cp, cooler_mat, jug_mat)
			4:
				_spawn_printer(props_root, "Printer_%d" % i, cp, printer_mat, monitor_mat)
			5:
				_spawn_filing_cabinet(props_root, "FilingCabinet_%d" % i, cp, cabinet_mat)
			6:
				_spawn_potted_plant(props_root, "Plant_%d" % i, cp, plant_pot_mat, plant_leaf_mat)
			_:
				_spawn_desk_lamp(props_root, "DeskLamp_%d" % i, cp, cabinet_mat)

	_spawn_floor1_throwables(props_root, prop_spots)
	_spawn_ground_bottles(props_root, prop_spots)


static func _spawn_ground_bottles(props_root: Node3D, prop_spots: Array[Vector3]) -> void:
	_spawn_manifest_throwables(props_root, prop_spots)


static func _spawn_manifest_throwables(props_root: Node3D, prop_spots: Array[Vector3]) -> void:
	var spots: Array[Vector3] = []
	for sp in prop_spots:
		# Avoid blocking the center open slide-verification lane
		if absf(sp.x) < 1.8 and sp.z >= 5.5 and sp.z <= 8.5:
			continue
		spots.append(sp)
	var fallback_spots: Array[Vector3] = [
		Vector3(-4.2, 0.0, -3.5),
		Vector3(4.2, 0.0, -3.5),
		Vector3(-6.0, 0.0, 2.5),
		Vector3(6.0, 0.0, 2.5),
		Vector3(-3.0, 0.0, -7.0),
		Vector3(3.0, 0.0, -7.0),
		Vector3(-7.5, 0.0, -1.5),
		Vector3(7.5, 0.0, -1.5),
	]
	for fb in fallback_spots:
		spots.append(fb)

	var bottles: Array[Dictionary] = ObjectRegistry.get_throwables("club_floor", "bottle")
	for i in range(16):
		var base_p: Vector3 = spots[i % spots.size()]
		var ang: float = float(i) * 1.37
		var offset := Vector3(cos(ang) * 0.42, 0.0, sin(ang) * 0.42)
		var b_pos: Vector3 = base_p + offset
		if absf(b_pos.x) < 1.8 and b_pos.z >= 5.5 and b_pos.z <= 8.5:
			b_pos.x = 2.6 if b_pos.x >= 0.0 else -2.6
		var tipped: bool = (i % 2 == 1)
		if not bottles.is_empty():
			ThrowableProp.spawn_from_def(props_root, bottles[i % bottles.size()], b_pos, tipped, ang)
		else:
			ThrowableProp.spawn_throwable_bottle(props_root, b_pos, i, tipped, ang)

	# Also scatter non-bottle manifest throwable examples (explosive, flash_stun, shatter_decoy, heavy_brick, heavy_prop)
	var extra_defs: Array[Dictionary] = []
	for d in ObjectRegistry.get_throwables("club_floor"):
		var t: String = str(d.get("type", ""))
		if t not in ["bottle", "blade", "blunt"]:
			extra_defs.append(d)
	for ei in range(extra_defs.size()):
		var ep: Vector3 = spots[(ei * 3 + 1) % spots.size()] + Vector3(-0.38, 0.0, 0.38)
		if absf(ep.x) < 1.8 and ep.z >= 5.5 and ep.z <= 8.5:
			ep.x = 2.8 if ep.x >= 0.0 else -2.8
		ThrowableProp.spawn_from_def(props_root, extra_defs[ei], ep, false, float(ei) * 0.7)


static func _spawn_floor1_throwables(props_root: Node3D, prop_spots: Array[Vector3]) -> void:
	var f1_spots: Array[Vector3] = []
	for sp in prop_spots:
		if sp.y < 1.8:
			f1_spots.append(sp)
	var fallback_ring: Array[Vector3] = [
		Vector3(-4.5, 0.35, -5.0),
		Vector3(4.5, 0.35, -5.0),
		Vector3(-5.2, 0.35, 4.5),
		Vector3(5.2, 0.35, 4.5),
		Vector3(0.0, 0.35, 7.5),
		Vector3(-2.5, 0.35, -8.5),
		Vector3(2.5, 0.35, -8.5),
		Vector3(-8.0, 0.35, 0.0),
		Vector3(8.0, 0.35, 0.0),
		Vector3(0.0, 0.35, -2.5),
	]
	for fb in fallback_ring:
		f1_spots.append(fb)

	for i in range(5):
		var bat_p: Vector3 = f1_spots[(i * 2) % f1_spots.size()] + Vector3(0.35, 0.42, 0.15)
		bat_p.y = 0.45
		ThrowableProp.spawn_throwable_bat(props_root, bat_p, float(i) * 0.85)
		var knife_p: Vector3 = f1_spots[(i * 2 + 1) % f1_spots.size()] + Vector3(-0.35, 0.42, -0.15)
		knife_p.y = 0.45
		ThrowableProp.spawn_throwable_knife(props_root, knife_p, float(i) * 1.15)


static func _add_destructible_wall(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, kind: int, mat: Material) -> void:
	var dw := DestructibleWallScript.new()
	dw.name = node_name
	dw.position = pos
	parent.add_child(dw)
	dw.configure(size, kind, mat)


static func _spawn_printer(root: Node3D, n: String, pos: Vector3, body_mat: Material, dark_mat: Material) -> void:
	var rb := _make_prop_rb(n, pos + Vector3(0.0, 0.42, 0.0), 14.0)
	root.add_child(rb)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.68, 0.80, 0.58)
	col.shape = bs
	rb.add_child(col)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.66, 0.62, 0.54)
	base.mesh = bm
	base.material_override = body_mat
	base.position = Vector3(0.0, -0.06, 0.0)
	rb.add_child(base)
	var lid := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.60, 0.14, 0.48)
	lid.mesh = lm
	lid.material_override = dark_mat
	lid.position = Vector3(0.0, 0.32, 0.0)
	rb.add_child(lid)


static func _spawn_filing_cabinet(root: Node3D, n: String, pos: Vector3, mat: Material) -> void:
	var rb := _make_prop_rb(n, pos + Vector3(0.0, 0.64, 0.0), 20.0)
	root.add_child(rb)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.52, 1.26, 0.62)
	col.shape = bs
	rb.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.50, 1.24, 0.60)
	mi.mesh = bm
	mi.material_override = mat
	rb.add_child(mi)


static func _spawn_potted_plant(root: Node3D, n: String, pos: Vector3, pot_mat: Material, leaf_mat: Material) -> void:
	var rb := _make_prop_rb(n, pos + Vector3(0.0, 0.48, 0.0), 7.0)
	root.add_child(rb)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.44, 0.92, 0.44)
	col.shape = bs
	rb.add_child(col)
	var pot := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.18
	pm.bottom_radius = 0.14
	pm.height = 0.34
	pot.mesh = pm
	pot.material_override = pot_mat
	pot.position = Vector3(0.0, -0.26, 0.0)
	rb.add_child(pot)
	var bush := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	bush.mesh = sm
	bush.material_override = leaf_mat
	bush.position = Vector3(0.0, 0.16, 0.0)
	rb.add_child(bush)


static func _spawn_desk_lamp(root: Node3D, n: String, pos: Vector3, mat: Material) -> void:
	var rb := _make_prop_rb(n, pos + Vector3(0.0, 0.25, 0.0), 2.5)
	root.add_child(rb)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.24, 0.46, 0.24)
	col.shape = bs
	rb.add_child(col)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.08
	cm.height = 0.44
	mi.mesh = cm
	mi.material_override = mat
	rb.add_child(mi)


static func _make_prop_rb(prop_name: String, pos: Vector3, mass_kg: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = prop_name
	rb.position = pos
	rb.mass = mass_kg
	rb.collision_layer = 8
	rb.collision_mask = 1 | 8
	rb.add_to_group("physics_props")
	rb.set_meta("throw_kind", ThrowableProp.Kind.PROP)
	rb.set_meta("grabbable", mass_kg <= 18.0)
	var lbl: String = "OFFICE PROP"
	if prop_name.begins_with("Chair"):
		lbl = "OFFICE CHAIR"
	elif prop_name.begins_with("OfficeBox"):
		lbl = "CARDBOARD BOX"
	elif prop_name.begins_with("Monitor"):
		lbl = "MONITOR"
	elif prop_name.begins_with("WaterCooler"):
		lbl = "WATER COOLER"
	elif prop_name.begins_with("Printer"):
		lbl = "PRINTER"
	elif prop_name.begins_with("Plant"):
		lbl = "POTTED PLANT"
	elif prop_name.begins_with("DeskLamp"):
		lbl = "DESK LAMP"
	elif prop_name.begins_with("FilingCabinet"):
		lbl = "FILING CABINET"
	rb.set_meta("throw_label", lbl)
	return rb


static func _spawn_office_chair(root: Node3D, n: String, pos: Vector3, mat: Material) -> void:
	var rb := _make_prop_rb(n, pos + Vector3(0.0, 0.48, 0.0), 9.0)
	root.add_child(rb)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.55, 0.92, 0.55)
	col.shape = bs
	rb.add_child(col)

	var seat := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.52, 0.10, 0.50)
	seat.mesh = sm
	seat.material_override = mat
	seat.position = Vector3(0.0, -0.05, 0.0)
	rb.add_child(seat)

	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.48, 0.48, 0.08)
	back.mesh = bm
	back.material_override = mat
	back.position = Vector3(0.0, 0.22, 0.22)
	rb.add_child(back)

	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.24
	cm.height = 0.36
	base.mesh = cm
	base.material_override = mat
	base.position = Vector3(0.0, -0.28, 0.0)
	rb.add_child(base)


static func _spawn_monitor(root: Node3D, n: String, pos: Vector3, mat: Material) -> void:
	var rb := _make_prop_rb(n, pos + Vector3(0.0, 0.22, 0.0), 3.5)
	root.add_child(rb)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.56, 0.38, 0.14)
	col.shape = bs
	rb.add_child(col)

	var screen := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.54, 0.34, 0.05)
	screen.mesh = bm
	screen.material_override = mat
	rb.add_child(screen)


static func _spawn_crate(root: Node3D, n: String, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var rb := _make_prop_rb(n, pos, 4.5)
	root.add_child(rb)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	rb.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	rb.add_child(mi)


static func _spawn_water_cooler(root: Node3D, n: String, pos: Vector3, body_mat: Material, jug_mat: Material) -> void:
	var rb := _make_prop_rb(n, pos + Vector3(0.0, 0.65, 0.0), 14.0)
	root.add_child(rb)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.42, 1.30, 0.42)
	col.shape = bs
	rb.add_child(col)

	var stand := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.38, 0.90, 0.38)
	stand.mesh = sm
	stand.material_override = body_mat
	stand.position = Vector3(0.0, -0.20, 0.0)
	rb.add_child(stand)

	var jug := MeshInstance3D.new()
	var jm := CylinderMesh.new()
	jm.top_radius = 0.16
	jm.bottom_radius = 0.16
	jm.height = 0.40
	jug.mesh = jm
	jug.material_override = jug_mat
	jug.position = Vector3(0.0, 0.45, 0.0)
	rb.add_child(jug)
