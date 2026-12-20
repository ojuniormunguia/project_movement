class_name ClubPrefabs
extends RefCounted
## 20 modular nightclub architectural & furniture prefabs scattered across stages.

const PREFAB_NAMES: Array[String] = [
	"DJ_BOOTH_MAIN",
	"NEON_BAR_COUNTER",
	"VIP_BOOTH_TABLE",
	"POLE_DANCE_STAGE",
	"PACHINKO_ARCADE_ROW",
	"BASS_SUBWOOFER_STACK",
	"VELVET_LOUNGE_PIT",
	"GLASS_FISH_TANK_DIVIDER",
	"LASER_TRUSS_ARCH",
	"COCKTAIL_ISLAND_ROUND",
	"HOOKAH_CABANA",
	"SECURITY_CHECKPOINT",
	"CHAMPAGNE_FOUNTAIN_DAIS",
	"VINYL_CRATE_WALL",
	"NEON_CAGE_DANCER_BOX",
	"POOL_TABLE_CLUSTER",
	"SMOKING_PLANTER_BENCH",
	"VENDING_BANK",
	"BACKSTAGE_AMP_RACK",
	"KINETIC_SCULPTURE_PILLAR",
]


static func spawn_prefab(
	prefab_id: int,
	cover_grp: Node3D,
	tac_grp: Node3D,
	plat_grp: Node3D,
	fx_grp: Node3D,
	pos: Vector3,
	yaw: float,
	prim_c: Color,
	sec_c: Color,
	acc_c: Color,
	mat_cover: Material,
	mat_plat: Material,
	mat_wall: Material,
	cover_pts: Array[Vector3],
	prop_spots: Array[Vector3],
	spawn_pts: Array[Vector3]
) -> void:
	var idx: int = posmod(prefab_id, PREFAB_NAMES.size())
	var root := Node3D.new()
	root.name = "Prefab_%s_%d" % [PREFAB_NAMES[idx], randi() % 1000]
	root.position = pos
	root.rotation.y = yaw
	tac_grp.add_child(root)

	match idx:
		0: # DJ_BOOTH_MAIN
			OfficeArenaBuilder._add_box(root, "DJDeck", Vector3(3.2, 1.05, 1.1), Vector3(0.0, 0.525, 0.0), mat_cover)
			_neon(root, Vector3(0.0, 1.08, 0.58), Vector3(3.0, 0.08, 0.08), prim_c)
			_neon(root, Vector3(-0.9, 1.14, 0.0), Vector3(0.75, 0.10, 0.75), sec_c)
			_neon(root, Vector3(0.9, 1.14, 0.0), Vector3(0.75, 0.10, 0.75), acc_c)
		1: # NEON_BAR_COUNTER
			OfficeArenaBuilder._add_box(root, "BarBase", Vector3(4.2, 1.08, 1.05), Vector3(0.0, 0.54, 0.0), mat_cover)
			_neon(root, Vector3(0.0, 0.14, 0.56), Vector3(4.0, 0.09, 0.08), sec_c)
			prop_spots.append(pos + Vector3(0.0, 0.0, 1.2).rotated(Vector3.UP, yaw))
		2: # VIP_BOOTH_TABLE
			OfficeArenaBuilder._add_box(root, "BoothBack", Vector3(3.0, 1.02, 0.65), Vector3(0.0, 0.51, -0.95), mat_cover)
			OfficeArenaBuilder._add_box(root, "BoothTable", Vector3(1.5, 0.62, 0.90), Vector3(0.0, 0.31, 0.15), mat_plat)
			_neon(root, Vector3(0.0, 0.64, 0.15), Vector3(1.4, 0.05, 0.8), prim_c)
			prop_spots.append(pos + Vector3(0.9, 0.0, 0.4).rotated(Vector3.UP, yaw))
		3: # POLE_DANCE_STAGE
			OfficeArenaBuilder._add_box(root, "PoleDais", Vector3(2.8, 0.36, 2.8), Vector3(0.0, 0.18, 0.0), mat_plat)
			_cyl(root, "DancePole", 0.055, 3.6, Vector3(0.0, 2.0, 0.0), acc_c)
			_neon(root, Vector3(0.0, 0.38, 1.38), Vector3(2.7, 0.06, 0.08), prim_c)
		4: # PACHINKO_ARCADE_ROW
			for pi in range(3):
				var px: float = -1.1 + float(pi) * 1.1
				OfficeArenaBuilder._add_box(root, "PachinkoCab_%d" % pi, Vector3(0.92, 1.85, 0.72), Vector3(px, 0.925, 0.0), mat_wall)
				_neon(root, Vector3(px, 1.28, 0.39), Vector3(0.76, 0.82, 0.05), prim_c if pi % 2 == 0 else sec_c)
		5: # BASS_SUBWOOFER_STACK
			OfficeArenaBuilder._add_box(root, "SubL", Vector3(1.1, 1.25, 1.0), Vector3(-0.65, 0.625, 0.0), mat_wall)
			OfficeArenaBuilder._add_box(root, "SubR", Vector3(1.1, 1.25, 1.0), Vector3(0.65, 0.625, 0.0), mat_wall)
			_neon(root, Vector3(-0.65, 0.65, 0.52), Vector3(0.75, 0.75, 0.04), sec_c)
			_neon(root, Vector3(0.65, 0.65, 0.52), Vector3(0.75, 0.75, 0.04), sec_c)
		6: # VELVET_LOUNGE_PIT
			OfficeArenaBuilder._add_box(root, "SofaN", Vector3(2.8, 0.96, 0.70), Vector3(0.0, 0.48, -1.05), mat_cover)
			OfficeArenaBuilder._add_box(root, "SofaW", Vector3(0.70, 0.96, 2.1), Vector3(-1.25, 0.48, 0.0), mat_cover)
			OfficeArenaBuilder._add_box(root, "LowTbl", Vector3(1.1, 0.52, 0.9), Vector3(0.15, 0.26, 0.1), mat_plat)
		7: # GLASS_FISH_TANK_DIVIDER
			OfficeArenaBuilder._add_box(root, "TankBase", Vector3(3.2, 0.85, 0.65), Vector3(0.0, 0.425, 0.0), mat_cover)
			_neon(root, Vector3(0.0, 1.45, 0.0), Vector3(3.0, 1.15, 0.36), Color(0.12, 0.78, 0.96))
		8: # LASER_TRUSS_ARCH
			OfficeArenaBuilder._add_box(root, "TrussPillarL", Vector3(0.45, 3.2, 0.45), Vector3(-1.7, 1.6, 0.0), mat_wall)
			OfficeArenaBuilder._add_box(root, "TrussPillarR", Vector3(0.45, 3.2, 0.45), Vector3(1.7, 1.6, 0.0), mat_wall)
			OfficeArenaBuilder._add_box(root, "TrussTop", Vector3(3.85, 0.35, 0.45), Vector3(0.0, 3.2, 0.0), mat_wall)
			_neon(root, Vector3(0.0, 2.98, 0.0), Vector3(3.2, 0.08, 0.08), acc_c)
		9: # COCKTAIL_ISLAND_ROUND
			OfficeArenaBuilder._add_box(root, "CocktailBar", Vector3(2.2, 1.06, 1.2), Vector3(0.0, 0.53, 0.0), mat_cover)
			_neon(root, Vector3(0.0, 1.09, 0.0), Vector3(2.25, 0.05, 1.25), prim_c)
			prop_spots.append(pos + Vector3(0.0, 0.0, 1.2).rotated(Vector3.UP, yaw))
		10: # HOOKAH_CABANA
			OfficeArenaBuilder._add_box(root, "CabanaBench", Vector3(2.4, 0.95, 0.8), Vector3(0.0, 0.475, -0.7), mat_cover)
			_cyl(root, "HookahCenter", 0.16, 0.95, Vector3(0.0, 0.48, 0.35), acc_c)
		11: # SECURITY_CHECKPOINT
			OfficeArenaBuilder._add_box(root, "SecDesk", Vector3(2.4, 1.08, 0.85), Vector3(0.0, 0.54, 0.0), mat_wall)
			_neon(root, Vector3(0.0, 1.12, 0.44), Vector3(2.2, 0.08, 0.06), Color(1.0, 0.25, 0.20))
		12: # CHAMPAGNE_FOUNTAIN_DAIS
			OfficeArenaBuilder._add_box(root, "ChampDais", Vector3(2.0, 0.85, 2.0), Vector3(0.0, 0.425, 0.0), mat_plat)
			_neon(root, Vector3(0.0, 1.25, 0.0), Vector3(0.85, 0.75, 0.85), Color(1.0, 0.86, 0.35))
		13: # VINYL_CRATE_WALL
			OfficeArenaBuilder._add_box(root, "CrateWallA", Vector3(2.8, 1.05, 0.75), Vector3(0.0, 0.525, 0.0), mat_cover)
			OfficeArenaBuilder._add_box(root, "CrateStackB", Vector3(1.1, 0.95, 0.75), Vector3(-0.85, 1.525, 0.0), mat_plat)
		14: # NEON_CAGE_DANCER_BOX
			OfficeArenaBuilder._add_box(root, "CageBase", Vector3(2.2, 0.42, 2.2), Vector3(0.0, 0.21, 0.0), mat_plat)
			for cx in [-0.95, 0.95]:
				for cz in [-0.95, 0.95]:
					_neon(root, Vector3(cx, 1.55, cz), Vector3(0.06, 2.3, 0.06), prim_c)
		15: # POOL_TABLE_CLUSTER
			OfficeArenaBuilder._add_box(root, "PoolTable", Vector3(2.4, 0.86, 1.35), Vector3(0.0, 0.43, 0.0), mat_cover)
			_neon(root, Vector3(0.0, 0.88, 0.0), Vector3(2.1, 0.04, 1.05), Color(0.16, 0.78, 0.38))
		16: # SMOKING_PLANTER_BENCH
			OfficeArenaBuilder._add_box(root, "PlanterBox", Vector3(2.8, 1.02, 0.95), Vector3(0.0, 0.51, 0.0), mat_cover)
			_neon(root, Vector3(0.0, 1.25, 0.0), Vector3(2.2, 0.42, 0.48), Color(0.18, 0.82, 0.45))
		17: # VENDING_BANK
			OfficeArenaBuilder._add_box(root, "VendA", Vector3(1.15, 2.1, 0.85), Vector3(-0.65, 1.05, 0.0), mat_wall)
			OfficeArenaBuilder._add_box(root, "VendB", Vector3(1.15, 2.1, 0.85), Vector3(0.65, 1.05, 0.0), mat_wall)
			_neon(root, Vector3(-0.65, 1.35, 0.45), Vector3(0.85, 1.1, 0.04), sec_c)
			_neon(root, Vector3(0.65, 1.35, 0.45), Vector3(0.85, 1.1, 0.04), prim_c)
		18: # BACKSTAGE_AMP_RACK
			OfficeArenaBuilder._add_box(root, "AmpRack", Vector3(2.6, 1.9, 0.85), Vector3(0.0, 0.95, 0.0), mat_wall)
			_neon(root, Vector3(0.0, 1.2, 0.45), Vector3(2.2, 0.12, 0.05), acc_c)
		_: # KINETIC_SCULPTURE_PILLAR
			OfficeArenaBuilder._add_box(root, "SculptCore", Vector3(1.1, 2.9, 1.1), Vector3(0.0, 1.45, 0.0), mat_wall)
			_neon(root, Vector3(0.0, 1.5, 0.0), Vector3(1.35, 0.16, 1.35), prim_c)

	var off_f: Vector3 = Vector3(0.0, 0.0, 1.45).rotated(Vector3.UP, yaw)
	var off_b: Vector3 = Vector3(0.0, 0.0, -1.55).rotated(Vector3.UP, yaw)
	cover_pts.append(pos + off_f)
	spawn_pts.append(pos + off_b)


static func _neon(parent: Node3D, pos: Vector3, sz: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.2
	mi.material_override = mat
	mi.set_meta("base_emission", 2.2)
	mi.add_to_group("club_neon_strips")
	parent.add_child(mi)


static func _cyl(parent: Node3D, node_name: String, rad: float, h: float, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = h
	mi.mesh = cm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.6
	mi.material_override = mat
	parent.add_child(mi)
