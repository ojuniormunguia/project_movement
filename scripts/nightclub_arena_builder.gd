class_name NightclubArenaBuilder
extends RefCounted

const UIPixelIconsScript := preload("res://scripts/ui_pixel_icons.gd")

static var _smoke_tex: Texture2D = null
static var _light_ray_shader: Shader = null
## Procedural low-verticality underground Nightclub generator for THE AMBROSIA.
## Keeps dev textures while generating 5 distinct, dynamic club architectures inspired by
## real-world neon/velvet/rave venues, growing larger every floor, with flush zero-clip steps
## and a Black-Market Vendor booth.

enum ClubTheme {
	NEON_CYBER = 0,
	CLASSY_VELVET = 1,
	DISGUSTING_GRIME = 2,
	DARK_RAVE = 3,
	BRIGHT_OVERDRIVE = 4,
}

enum ClubStyle {
	MIRRORBALL_STAGE = 0,    # Concentric stepped round stage + disco ball + volumetric lasers + neon bar
	SUNBURST_VELVET = 1,     # 24-spoke golden radial sunburst + drum chandelier + U-shaped VIP sofa pits
	NEON_RIBBON_LOUNGE = 2,  # Wavy neon ceiling ribbons + hex chandeliers + under-lit white bar & alcoves
	OCEAN_TRUSS_RAVE = 3,    # Electric cyan ocean-grid floor + overhead steel truss pipes + angled VIP pods
	BOILER_CATWALK = 4,      # Gritty industrial rave + ONE low open VIP overlook terrace (1.9m) + flush steps
}

const STYLE_NAMES: Dictionary = {
	ClubStyle.MIRRORBALL_STAGE: "MIRRORBALL STAGE",
	ClubStyle.SUNBURST_VELVET: "SUNBURST VELVET",
	ClubStyle.NEON_RIBBON_LOUNGE: "NEON RIBBON LOUNGE",
	ClubStyle.OCEAN_TRUSS_RAVE: "OCEAN TRUSS RAVE",
	ClubStyle.BOILER_CATWALK: "BOILER OVERLOOK",
}

const STAGE_SHAPES: Array[String] = [
	"OCTAGONAL ARENA",
	"CIRCULAR ROTUNDA",
	"L-SHAPED LOUNGE",
	"T-SHAPED CATHEDRAL",
	"U-SHAPED COURTYARD",
	"CROSS HALL",
	"TWIN-HALL BRIDGE",
	"SPIRAL TIERED CLUB",
	"SPLIT-LEVEL MEZZANINE",
	"FASHION RUNWAY",
	"NEON LABYRINTH",
	"TRIPLE-STAGE FESTIVAL",
	"DIAMOND ATRIUM",
	"CATWALK GALLERY",
	"SUNKEN DANCE PIT",
	"VIP BALCONY RING",
	"INDUSTRIAL CRUCIBLE",
	"ARCADE CONCOURSE",
	"UNDERGROUND VAULT",
	"BOILER OVERLOOK MEZZ",
]

const THEME_CONFIGS: Dictionary = {
	ClubTheme.NEON_CYBER: {
		"name": "NEON OVERDRIVE",
		"dir_color": Color(0.55, 0.72, 1.0),
		"dir_energy": 0.48,
		"fog_color": Color(0.14, 0.05, 0.24),
		"fog_density": 0.022,
		"exposure": 1.12,
		"bloom": 0.26,
		"glow": 0.72,
		"primary": Color(0.98, 0.16, 0.82),
		"secondary": Color(0.12, 0.90, 1.0),
		"accent": Color(0.55, 0.20, 1.0),
		"tile_a": Color(0.95, 0.15, 0.78),
		"tile_b": Color(0.10, 0.88, 1.0),
		"ambient_energy": 2.4,
	},
	ClubTheme.CLASSY_VELVET: {
		"name": "VELVET LOUNGE",
		"dir_color": Color(1.0, 0.84, 0.62),
		"dir_energy": 0.55,
		"fog_color": Color(0.16, 0.07, 0.06),
		"fog_density": 0.018,
		"exposure": 1.06,
		"bloom": 0.18,
		"glow": 0.52,
		"primary": Color(1.0, 0.72, 0.24),
		"secondary": Color(0.85, 0.16, 0.24),
		"accent": Color(1.0, 0.88, 0.58),
		"tile_a": Color(0.96, 0.68, 0.20),
		"tile_b": Color(0.75, 0.14, 0.22),
		"ambient_energy": 2.1,
	},
	ClubTheme.DISGUSTING_GRIME: {
		"name": "TOXIC SUBLEVEL",
		"dir_color": Color(0.72, 0.88, 0.45),
		"dir_energy": 0.42,
		"fog_color": Color(0.10, 0.15, 0.06),
		"fog_density": 0.028,
		"exposure": 0.96,
		"bloom": 0.22,
		"glow": 0.55,
		"primary": Color(0.45, 0.95, 0.16),
		"secondary": Color(0.88, 0.72, 0.12),
		"accent": Color(0.32, 0.78, 0.24),
		"tile_a": Color(0.42, 0.90, 0.14),
		"tile_b": Color(0.78, 0.62, 0.10),
		"ambient_energy": 1.9,
	},
	ClubTheme.DARK_RAVE: {
		"name": "BLACKOUT RAVE",
		"dir_color": Color(0.35, 0.48, 0.85),
		"dir_energy": 0.26,
		"fog_color": Color(0.03, 0.04, 0.08),
		"fog_density": 0.024,
		"exposure": 0.96,
		"bloom": 0.30,
		"glow": 0.85,
		"primary": Color(0.92, 0.96, 1.0),
		"secondary": Color(0.18, 0.52, 1.0),
		"accent": Color(0.85, 0.22, 0.98),
		"tile_a": Color(0.90, 0.95, 1.0),
		"tile_b": Color(0.18, 0.52, 1.0),
		"ambient_energy": 2.8,
	},
	ClubTheme.BRIGHT_OVERDRIVE: {
		"name": "WHITE-OUT VIP",
		"dir_color": Color(1.0, 0.98, 0.96),
		"dir_energy": 1.32,
		"fog_color": Color(0.72, 0.78, 0.88),
		"fog_density": 0.011,
		"exposure": 1.16,
		"bloom": 0.20,
		"glow": 0.55,
		"primary": Color(1.0, 0.96, 0.92),
		"secondary": Color(0.28, 0.86, 1.0),
		"accent": Color(1.0, 0.42, 0.68),
		"tile_a": Color(0.96, 0.96, 1.0),
		"tile_b": Color(0.32, 0.88, 1.0),
		"ambient_energy": 2.6,
	},
}


static func _pick_theme_and_style(level_num: int, seed_val: int) -> Vector2i:
	if level_num <= 5:
		return Vector2i((level_num - 1) % 5, (level_num - 1) % 5)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + level_num * 313
	return Vector2i(rng.randi_range(0, 4), (level_num + rng.randi_range(0, 3)) % 5)


static func build_procedural_nightclub(
	level_geometry: Node3D,
	cover_spots_root: Node3D,
	spawn_points_root: Node3D,
	physics_props_root: Node3D,
	level_num: int,
	seed_val: int
) -> Dictionary:
	for root in [level_geometry, cover_spots_root, spawn_points_root, physics_props_root]:
		if root == null:
			continue
		for child in root.get_children().duplicate():
			root.remove_child(child)
			child.queue_free()

	var ts: Vector2i = _pick_theme_and_style(level_num, seed_val)
	var theme_id: int = ts.x
	var style_id: int = ts.y
	var theme_cfg: Dictionary = THEME_CONFIGS.get(theme_id, THEME_CONFIGS[ClubTheme.NEON_CYBER])
	var shape_id: int = 19 if style_id == ClubStyle.BOILER_CATWALK else posmod(level_num * 3 + seed_val, STAGE_SHAPES.size() - 1)
	var shape_name: String = STAGE_SHAPES[shape_id]

	var half_w: float = clampf(18.0 + float(level_num - 1) * 4.0, 18.0, 34.0)
	var half_d: float = clampf(18.0 + float(level_num - 1) * 4.0, 18.0, 34.0)
	var ceil_h: float = 5.4
	var num_floors: int = 2 if (style_id == ClubStyle.BOILER_CATWALK or (shape_id % 3 == 1)) else 1
	var max_walkable_y: float = 1.90 if style_id == ClubStyle.BOILER_CATWALK else (1.55 if num_floors >= 2 else 0.85)

	var ground_grp := Node3D.new()
	ground_grp.name = "Ground"
	level_geometry.add_child(ground_grp)
	var cover_grp := Node3D.new()
	cover_grp.name = "VaultCourse"
	level_geometry.add_child(cover_grp)
	var plat_grp := Node3D.new()
	plat_grp.name = "LedgePlatforms"
	level_geometry.add_child(plat_grp)
	var stair_grp := Node3D.new()
	stair_grp.name = "StairsAndRamps"
	level_geometry.add_child(stair_grp)
	var wall_grp := Node3D.new()
	wall_grp.name = "WallPressTestZone"
	level_geometry.add_child(wall_grp)
	var tac_grp := Node3D.new()
	tac_grp.name = "TacticalCover"
	level_geometry.add_child(tac_grp)
	var club_fx_grp := Node3D.new()
	club_fx_grp.name = "ClubFX"
	level_geometry.add_child(club_fx_grp)

	var mat_floor: StandardMaterial3D = DevMaterials.ground()
	var mat_cover: StandardMaterial3D = DevMaterials.vault_wall()
	var mat_plat: StandardMaterial3D = DevMaterials.climb_platform()
	var mat_stair: StandardMaterial3D = DevMaterials.stairs_ramp()
	var mat_wall: StandardMaterial3D = DevMaterials.wall_press_surface()

	# 1. Main Floor Slab, High Club Ceiling & Perimeter Walls with Open Side-Room Portals
	_add_box(ground_grp, "Floor_0", Vector3(half_w * 2.0 + 4.0, 1.0, half_d * 2.0 + 4.0), Vector3(0.0, -0.5, 0.0), mat_floor)
	_add_box(wall_grp, "CeilingSlab", Vector3(half_w * 2.0 + 4.0, 0.8, half_d * 2.0 + 4.0), Vector3(0.0, ceil_h + 0.4, 0.0), mat_wall)
	_add_box(wall_grp, "NorthWall", Vector3(half_w * 2.0 + 4.0, ceil_h, 1.2), Vector3(0.0, ceil_h * 0.5, -half_d - 0.6), mat_wall)
	var sw_side_w: float = maxf(2.0, (half_w + 2.0) - 1.55)
	_add_box(wall_grp, "SouthWall_W", Vector3(sw_side_w, ceil_h, 1.2), Vector3(-1.55 - sw_side_w * 0.5, ceil_h * 0.5, half_d + 0.6), mat_wall)
	_add_box(wall_grp, "SouthWall_E", Vector3(sw_side_w, ceil_h, 1.2), Vector3(1.55 + sw_side_w * 0.5, ceil_h * 0.5, half_d + 0.6), mat_wall)
	_add_box(wall_grp, "SouthWall_Header", Vector3(3.2, maxf(0.5, ceil_h - 2.95), 1.2), Vector3(0.0, 2.95 + maxf(0.5, ceil_h - 2.95) * 0.5, half_d + 0.6), mat_wall)
	_build_wall_with_portals(wall_grp, "WestWall", -half_w - 0.6, half_d, ceil_h, [-7.0, 2.0], mat_wall)
	_build_wall_with_portals(wall_grp, "EastWall", half_w + 0.6, half_d, ceil_h, [-7.0, 2.0] if level_num >= 2 else [-7.0], mat_wall)

	# 2. Portal-Style Walk-In Service Elevator Cabin (South) + Alarm Console (SE entry)
	var elev_pos := Vector3(0.0, 0.0, half_d + 0.15)
	var player_spawn := Vector3(0.0, 0.08, half_d - 5.8)
	var exit_door_pos := Vector3(0.0, 0.0, half_d - 1.2)
	var elev_cabin: ElevatorCabin = ElevatorCabin.build_at(tac_grp, elev_pos, level_num, mat_wall)

	var alarm_pos := Vector3(4.5, 0.0, half_d - 7.0)
	_build_alarm_console(tac_grp, club_fx_grp, alarm_pos, mat_wall)

	# 3. Overhead Club Lighting & Alarm Strobes
	var prim_c: Color = theme_cfg["primary"] as Color
	var sec_c: Color = theme_cfg["secondary"] as Color
	var acc_c: Color = theme_cfg["accent"] as Color
	var amb_e: float = float(theme_cfg["ambient_energy"])
	_spawn_beat_light(club_fx_grp, "BeatLight_Center", Vector3(0.0, ceil_h - 0.7, -1.0), prim_c, amb_e * 1.45, 24.0)
	_spawn_beat_light(club_fx_grp, "BeatLight_NW", Vector3(-half_w * 0.48, ceil_h - 0.8, -half_d * 0.45), sec_c, amb_e * 1.15, 20.0)
	_spawn_beat_light(club_fx_grp, "BeatLight_NE", Vector3(half_w * 0.48, ceil_h - 0.8, -half_d * 0.45), acc_c, amb_e * 1.15, 20.0)
	_spawn_beat_light(club_fx_grp, "BeatLight_SW", Vector3(-half_w * 0.48, ceil_h - 0.8, half_d * 0.35), prim_c, amb_e, 19.0)
	_spawn_beat_light(club_fx_grp, "BeatLight_SE", Vector3(half_w * 0.48, ceil_h - 0.8, half_d * 0.35), sec_c, amb_e, 19.0)
	_spawn_alarm_strobe(club_fx_grp, "AlarmStrobe_1", Vector3(-4.5, ceil_h - 0.6, -2.5))
	_spawn_alarm_strobe(club_fx_grp, "AlarmStrobe_2", Vector3(4.5, ceil_h - 0.6, -2.5))
	_spawn_alarm_strobe(club_fx_grp, "AlarmStrobe_3", Vector3(0.0, ceil_h - 0.6, 4.5))
	_build_club_atmosphere_fx(club_fx_grp, half_w, half_d, ceil_h, prim_c, sec_c, acc_c)

	# 4. Shared Spot Arrays Populated by Each Dynamic Club Architecture
	var dance_spots: Array[Vector3] = []
	var lounge_spots: Array[Vector3] = []
	var prop_spots: Array[Vector3] = []
	var loot_spots: Array[Vector3] = []
	var medkit_spots: Array[Vector3] = [
		Vector3(-half_w * 0.70, 0.0, half_d * 0.40),
		Vector3(half_w * 0.70, 0.0, -half_d * 0.42),
		Vector3(0.0, 0.0, -half_d + 4.8),
	]
	var armor_spots: Array[Vector3] = [
		Vector3(half_w * 0.68, 0.0, half_d * 0.38),
		Vector3(-half_w * 0.68, 0.0, -half_d * 0.40),
	]
	var cover_pts: Array[Vector3] = []
	var spawn_pts: Array[Vector3] = []

	var tile_a: Color = theme_cfg["tile_a"] as Color
	var tile_b: Color = theme_cfg["tile_b"] as Color

	match style_id:
		ClubStyle.MIRRORBALL_STAGE:
			_build_style_mirrorball(plat_grp, cover_grp, tac_grp, wall_grp, stair_grp, club_fx_grp, half_w, half_d, ceil_h, prim_c, sec_c, tile_a, tile_b, mat_plat, mat_cover, mat_stair, mat_wall, dance_spots, lounge_spots, prop_spots, loot_spots, cover_pts, spawn_pts)
		ClubStyle.SUNBURST_VELVET:
			_build_style_sunburst_velvet(plat_grp, cover_grp, tac_grp, wall_grp, club_fx_grp, half_w, half_d, ceil_h, prim_c, sec_c, tile_a, tile_b, mat_plat, mat_cover, mat_wall, dance_spots, lounge_spots, prop_spots, loot_spots, cover_pts, spawn_pts)
		ClubStyle.NEON_RIBBON_LOUNGE:
			_build_style_neon_ribbon(plat_grp, cover_grp, tac_grp, wall_grp, club_fx_grp, half_w, half_d, ceil_h, prim_c, sec_c, acc_c, tile_a, tile_b, mat_plat, mat_cover, mat_wall, dance_spots, lounge_spots, prop_spots, loot_spots, cover_pts, spawn_pts)
		ClubStyle.OCEAN_TRUSS_RAVE:
			_build_style_ocean_truss(plat_grp, cover_grp, tac_grp, wall_grp, stair_grp, club_fx_grp, half_w, half_d, ceil_h, prim_c, sec_c, tile_a, tile_b, mat_plat, mat_cover, mat_stair, mat_wall, dance_spots, lounge_spots, prop_spots, loot_spots, cover_pts, spawn_pts)
		_:
			_build_style_boiler_catwalk(plat_grp, cover_grp, tac_grp, wall_grp, stair_grp, club_fx_grp, half_w, half_d, ceil_h, prim_c, sec_c, tile_a, tile_b, mat_plat, mat_cover, mat_stair, mat_wall, dance_spots, lounge_spots, prop_spots, loot_spots, cover_pts, spawn_pts)

	# 4b. Dense Tactical Cover, Sightline-Breaking Walls & Pillars
	_add_tactical_club_cover_layer(cover_grp, tac_grp, wall_grp, club_fx_grp, half_w, half_d, ceil_h, level_num, prim_c, sec_c, mat_cover, mat_wall, cover_pts)

	# 4c. Stage Shape Architectural Variations + Extra Low-Verticality Overlook Mezzanines
	var vertical_spawns: Array[Vector3] = []
	if style_id != ClubStyle.BOILER_CATWALK and num_floors >= 2:
		var m_y: float = 1.55
		_add_box(plat_grp, "ShapeOverlook_NW", Vector3(6.2, 0.38, 4.4), Vector3(-half_w * 0.46, m_y - 0.19, -half_d + 4.4), mat_plat)
		_add_box(cover_grp, "ShapeOverlookRail_NW", Vector3(4.6, 0.92, 0.28), Vector3(-half_w * 0.46, m_y + 0.46, -half_d + 6.45), mat_cover)
		_build_flush_steps(stair_grp, "ShapeOverlookSteps_NW", Vector3(-half_w * 0.46 + 4.8, 0.0, -half_d + 4.4), Vector3(-half_w * 0.46 + 3.0, m_y, -half_d + 4.4), 2.4, 7, mat_stair)
		vertical_spawns.append(Vector3(-half_w * 0.46, m_y + 0.15, -half_d + 4.2))
		cover_pts.append(Vector3(-half_w * 0.46, m_y, -half_d + 5.6))

	# Additional interior partition walls for tactical flanking
	_add_box(wall_grp, "ShapeDivWall_N", Vector3(3.6, 2.9, 0.55), Vector3(0.0, 1.45, -half_d * 0.52), mat_wall)
	_add_neon_strip(club_fx_grp, Vector3(0.0, 2.94, -half_d * 0.52), Vector3(3.4, 0.08, 0.14), acc_c)
	cover_pts.append(Vector3(0.0, 0.0, -half_d * 0.52 + 1.1))

	# 4d. Neighboring Side Rooms (3-4 per floor from 20 variations)
	var side_room_spawns: Array[Vector3] = []
	var side_room_names: Array[String] = []
	var room_rng := RandomNumberGenerator.new()
	room_rng.seed = seed_val + level_num * 977
	var portal_defs: Array[Dictionary] = [
		{"dir": Vector3(-1, 0, 0), "pos": Vector3(-half_w, 0.0, -7.0)},
		{"dir": Vector3(-1, 0, 0), "pos": Vector3(-half_w, 0.0, 2.0)},
		{"dir": Vector3(1, 0, 0), "pos": Vector3(half_w, 0.0, -7.0)},
	]
	if level_num >= 2:
		portal_defs.append({"dir": Vector3(1, 0, 0), "pos": Vector3(half_w, 0.0, 2.0)})
	var room_min_x: float = -half_w
	var room_max_x: float = half_w
	var atm_room_center: Vector3 = Vector3.ZERO
	for pd_idx in range(portal_defs.size()):
		var pdef: Dictionary = portal_defs[pd_idx]
		var r_id: int = posmod(level_num * 4 + pd_idx * 5 + room_rng.randi_range(0, 19), ClubSideRooms.ROOM_NAMES.size())
		var r_res: Dictionary = ClubSideRooms.build_side_room(
			r_id, pdef["dir"] as Vector3, pdef["pos"] as Vector3, ceil_h,
			ground_grp, wall_grp, cover_grp, tac_grp, club_fx_grp,
			prim_c, sec_c, mat_floor, mat_wall, mat_cover,
			cover_pts, side_room_spawns, loot_spots, prop_spots
		)
		side_room_names.append(str(r_res.get("name", "")))
		room_min_x = minf(room_min_x, float(r_res.get("min_x", -half_w)))
		room_max_x = maxf(room_max_x, float(r_res.get("max_x", half_w)))
		if pd_idx == 0:
			atm_room_center = r_res.get("center", Vector3.ZERO) as Vector3

	# 4e. Scattered Modular Prefabs (6-9 from 20 variations)
	var prefab_spawns: Array[Vector3] = []
	var prefab_names: Array[String] = []
	var prefab_spots: Array[Vector3] = [
		Vector3(-half_w * 0.62, 0.0, -half_d * 0.56),
		Vector3(half_w * 0.62, 0.0, -half_d * 0.56),
		Vector3(-half_w * 0.25, 0.0, -half_d * 0.24),
		Vector3(half_w * 0.25, 0.0, -half_d * 0.24),
		Vector3(-half_w * 0.65, 0.0, half_d * 0.24),
		Vector3(half_w * 0.65, 0.0, half_d * 0.24),
		Vector3(-half_w * 0.28, 0.0, half_d * 0.58),
		Vector3(half_w * 0.28, 0.0, half_d * 0.58),
	]
	var num_prefabs: int = mini(prefab_spots.size(), 6 + mini(level_num, 2))
	for pfi in range(num_prefabs):
		var pf_id: int = posmod(shape_id * 3 + pfi * 3 + room_rng.randi_range(0, 19), ClubPrefabs.PREFAB_NAMES.size())
		prefab_names.append(ClubPrefabs.PREFAB_NAMES[pf_id])
		ClubPrefabs.spawn_prefab(
			pf_id, cover_grp, tac_grp, plat_grp, club_fx_grp,
			prefab_spots[pfi], float(pfi % 4) * PI * 0.5,
			prim_c, sec_c, acc_c, mat_cover, mat_plat, mat_wall,
			cover_pts, prop_spots, prefab_spawns
		)

	# 4f. Rare ATM Kiosk (32% chance or every 3rd floor; $1,000 max deposit per run)
	var has_atm: bool = (level_num % 3 == 0) or (room_rng.randf() < 0.32)
	var atm_pos := Vector3(9999.0, 0.0, 9999.0)
	if has_atm:
		atm_pos = (atm_room_center + Vector3(0.0, 0.0, -2.6)) if atm_room_center.length_squared() > 1.0 else Vector3(-half_w + 2.2, 0.0, -half_d + 3.2)
		_build_club_atm(tac_grp, club_fx_grp, atm_pos, mat_wall)

	# 5. Dynamic Outer Expansion Wings as Clubs Grow Larger on Deeper Floors (B2F+)
	if level_num >= 2:
		var wing_x: float = half_w - 4.2
		_add_box(tac_grp, "WingBar_W", Vector3(1.0, 1.05, 5.2), Vector3(-wing_x, 0.525, 0.0), mat_cover)
		_add_box(tac_grp, "WingBar_E", Vector3(1.0, 1.05, 5.2), Vector3(wing_x, 0.525, 0.0), mat_cover)
		_add_box(wall_grp, "OuterWall_WS", Vector3(0.55, 2.8, 4.2), Vector3(-wing_x + 2.2, 1.4, half_d * 0.42), mat_wall)
		_add_box(wall_grp, "OuterWall_ES", Vector3(0.55, 2.8, 4.2), Vector3(wing_x - 2.2, 1.4, half_d * 0.42), mat_wall)
		_add_box(cover_grp, "OuterBooth_SW", Vector3(3.0, 1.02, 0.90), Vector3(-half_w * 0.56, 0.51, half_d * 0.56), mat_cover)
		_add_box(cover_grp, "OuterBooth_SE", Vector3(3.0, 1.02, 0.90), Vector3(half_w * 0.56, 0.51, half_d * 0.56), mat_cover)
		_add_destructible_wall(tac_grp, "WingGlass_W", Vector3(0.42, 2.4, 3.0), Vector3(-wing_x + 2.4, 1.2, -5.0), 1, mat_cover)
		_add_destructible_wall(tac_grp, "WingGlass_E", Vector3(0.42, 2.4, 3.0), Vector3(wing_x - 2.4, 1.2, -5.0), 0, mat_cover)
		cover_pts.append_array([
			Vector3(-wing_x + 1.1, 0.0, 0.0), Vector3(wing_x - 1.1, 0.0, 0.0),
			Vector3(-wing_x + 3.0, 0.0, half_d * 0.42), Vector3(wing_x - 3.0, 0.0, half_d * 0.42),
			Vector3(-half_w * 0.56, 0.0, half_d * 0.56 - 1.1), Vector3(half_w * 0.56, 0.0, half_d * 0.56 - 1.1),
		])
		spawn_pts.append(Vector3(-wing_x - 1.2, 0.15, -3.5))
		spawn_pts.append(Vector3(wing_x + 1.2, 0.15, -3.5))
		loot_spots.append(Vector3(-wing_x - 1.0, 0.25, 2.5))
		loot_spots.append(Vector3(wing_x + 1.0, 0.25, 2.5))
	if level_num >= 3:
		for ox in [-half_w * 0.78, half_w * 0.78]:
			for oz in [-half_d * 0.58, half_d * 0.58]:
				_add_box(wall_grp, "OuterPillar_%d_%d" % [int(ox), int(oz)], Vector3(1.15, ceil_h, 1.15), Vector3(ox, ceil_h * 0.5, oz), mat_wall)
				_add_neon_strip(club_fx_grp, Vector3(ox, 1.8, oz + 0.62), Vector3(0.10, 2.2, 0.08), sec_c)
				cover_pts.append(Vector3(ox, 0.0, oz - signf(oz) * 1.2))

	# Equal round-robin distribution of enemy spawns across main hall, vertical overlooks, side rooms & prefabs
	var interleaved_spawns: Array[Vector3] = []
	var buckets: Array = [spawn_pts, side_room_spawns, prefab_spawns, vertical_spawns]
	var max_b: int = 0
	for b in buckets:
		max_b = maxi(max_b, (b as Array).size())
	for bi in range(max_b):
		for b in buckets:
			var arr := b as Array
			if bi < arr.size():
				interleaved_spawns.append(arr[bi] as Vector3)

	if spawn_points_root != null:
		for i in range(interleaved_spawns.size()):
			var m := Marker3D.new()
			m.name = "ClubSpawn_%d" % i
			m.position = interleaved_spawns[i]
			spawn_points_root.add_child(m)

	if cover_spots_root != null:
		for i in range(cover_pts.size()):
			var cm := Marker3D.new()
			cm.name = "ClubCover_%d" % i
			cm.position = cover_pts[i]
			cm.add_to_group("cover_spots")
			cover_spots_root.add_child(cm)

	if physics_props_root != null:
		OfficeArenaBuilder._populate_physics_props(physics_props_root, prop_spots)
		if not lounge_spots.is_empty():
			for bi in range(mini(6, lounge_spots.size())):
				var l_pos: Vector3 = lounge_spots[(bi * 2) % lounge_spots.size()] + Vector3(0.32 if bi % 2 == 0 else -0.32, 0.0, 0.25)
				if absf(l_pos.x) < 1.8 and l_pos.z >= 5.5 and l_pos.z <= 8.5:
					continue
				ThrowableProp.spawn_throwable_bottle(physics_props_root, l_pos, bi + 1, bi % 3 == 0, float(bi) * 0.9)

	# 7. Standardized JSON Furniture (seats, couches, glass tables, dividers, cabinets, decor)
	var furn_defs: Array[Dictionary] = ObjectRegistry.get_furniture()
	if not furn_defs.is_empty():
		var f_spots: Array[Vector3] = []
		for ls in lounge_spots:
			if absf(ls.x) >= 2.3 or ls.z < 5.0 or ls.z > 9.0:
				f_spots.append(ls)
		var fallback_f: Array[Vector3] = [
			Vector3(-5.2, 0.0, -3.2),
			Vector3(5.2, 0.0, -3.2),
			Vector3(-6.2, 0.0, 1.8),
			Vector3(6.2, 0.0, 1.8),
			Vector3(-4.6, 0.0, 6.2),
			Vector3(4.6, 0.0, 6.2),
			Vector3(-7.0, 0.0, -6.0),
			Vector3(7.0, 0.0, -6.0),
		]
		for ff in fallback_f:
			f_spots.append(ff)
		var placed_f: int = 0
		for fi in range(mini(8, f_spots.size())):
			var fp_pos: Vector3 = f_spots[fi]
			if fp_pos.distance_to(Vector3(0.0, 0.0, 8.0)) < 2.6:
				continue
			var f_def: Dictionary = furn_defs[placed_f % furn_defs.size()]
			var f_yaw: float = 0.0 if fp_pos.z < 0.0 else PI
			FurnitureProp.spawn_from_def(tac_grp, f_def, fp_pos, f_yaw)
			placed_f += 1

	return {
		"bounds_min": Vector3(room_min_x + 0.5, -1.0, -half_d + 0.8),
		"bounds_max": Vector3(room_max_x - 0.5, ceil_h + 1.0, half_d - 0.8),
		"footprint": Vector2(half_w * 2.0, half_d * 2.0),
		"floors": num_floors,
		"max_walkable_y": max_walkable_y,
		"player_spawn": player_spawn,
		"elevator_pos": elev_pos,
		"elevator_cabin": elev_cabin,
		"elevator_interior_pos": elev_cabin.get_interior_center_world(),
		"alarm_pos": alarm_pos,
		"has_vendor": false,
		"has_atm": has_atm,
		"atm_pos": atm_pos,
		"exit_door_pos": exit_door_pos,
		"dance_floor_spots": dance_spots,
		"lounge_spots": lounge_spots,
		"loot_spots": loot_spots,
		"medkit_spots": medkit_spots,
		"armor_spots": armor_spots,
		"theme_id": theme_id,
		"theme_name": str(theme_cfg["name"]),
		"theme_config": theme_cfg,
		"style_id": style_id,
		"style_name": str(STYLE_NAMES.get(style_id, "NIGHTCLUB")),
		"stage_shape_id": shape_id,
		"stage_shape_name": shape_name,
		"side_room_names": side_room_names,
		"prefab_names": prefab_names,
	}


# =========================================================
# STYLE 0: MIRRORBALL STAGE (Img 0 + Img 3)
# =========================================================
static func _build_style_mirrorball(
	plat_grp: Node3D, cover_grp: Node3D, tac_grp: Node3D, wall_grp: Node3D, stair_grp: Node3D, fx_grp: Node3D,
	half_w: float, half_d: float, ceil_h: float, prim_c: Color, sec_c: Color, tile_a: Color, tile_b: Color,
	mat_plat: Material, mat_cover: Material, mat_stair: Material, mat_wall: Material,
	dance_spots: Array[Vector3], lounge_spots: Array[Vector3], prop_spots: Array[Vector3],
	loot_spots: Array[Vector3], cover_pts: Array[Vector3], spawn_pts: Array[Vector3]
) -> void:
	# Concentric stepped circular/octagonal stage (low 0.40m -> 0.80m) + 12 beat tiles
	_add_cylinder_platform(plat_grp, "StageTier_1", 7.8, 0.40, Vector3(0.0, 0.20, -2.5), mat_plat)
	_add_cylinder_platform(plat_grp, "StageTier_2", 5.2, 0.40, Vector3(0.0, 0.60, -2.5), mat_cover)
	_build_flush_steps(stair_grp, "StageSteps_S", Vector3(0.0, 0.0, 5.8), Vector3(0.0, 0.80, 2.2), 3.4, 4, mat_stair)
	_add_box(tac_grp, "MirrorDJDeck", Vector3(3.0, 1.0, 1.0), Vector3(0.0, 1.30, -3.5), mat_cover)
	_build_eq_row(fx_grp, Vector3(0.0, 1.55, -5.2), prim_c, sec_c)

	# Disco Mirrorball + Volumetric Laser Beams
	_build_mirrorball_lasers(fx_grp, Vector3(0.0, ceil_h - 1.1, -2.5), sec_c)

	# Beat Tiles around the stage
	for ix in range(4):
		for iz in range(3):
			var tx: float = -4.5 + float(ix) * 3.0
			var tz: float = 4.5 + float(iz) * 2.2
			_spawn_beat_tile(fx_grp, "BeatTile_M_%d_%d" % [ix, iz], Vector3(tx, 0.025, tz), Vector2(2.4, 1.8), tile_a if (ix + iz) % 2 == 0 else tile_b, (ix + iz) * 0.4)
			dance_spots.append(Vector3(tx, 0.0, tz))

	# Illuminated Cyan Bar + Hanging Neon Square Frames (Img 3)
	var bar_x: float = half_w * 0.58
	_add_box(tac_grp, "CyanBarCounter", Vector3(1.1, 1.12, 8.8), Vector3(bar_x, 0.56, -1.0), mat_cover)
	_add_neon_strip(fx_grp, Vector3(bar_x - 0.58, 0.55, -1.0), Vector3(0.06, 0.08, 8.6), sec_c)
	for fz in [-4.5, -1.5, 1.5, 4.5]:
		_add_neon_square_frame(fx_grp, Vector3(-bar_x + 1.2, ceil_h - 1.2, fz), 1.8, sec_c)
		lounge_spots.append(Vector3(bar_x - 1.2, 0.0, fz))
		prop_spots.append(Vector3(-bar_x + 1.2, 0.0, fz))

	# VIP Lounge Chairs + Pillars
	for px in [-half_w * 0.42, half_w * 0.42]:
		for pz in [-half_d * 0.45, half_d * 0.35]:
			_add_box(wall_grp, "Pillar_%d_%d" % [int(px), int(pz)], Vector3(1.1, ceil_h, 1.1), Vector3(px, ceil_h * 0.5, pz), mat_wall)
	_add_box(cover_grp, "LoungeBooth_W1", Vector3(2.8, 1.0, 1.0), Vector3(-half_w * 0.50, 0.5, -2.5), mat_cover)
	_add_box(cover_grp, "LoungeBooth_W2", Vector3(2.8, 1.0, 1.0), Vector3(-half_w * 0.50, 0.5, 2.5), mat_cover)
	_add_box(cover_grp, "StageGuard_W", Vector3(2.4, 1.02, 0.75), Vector3(-4.2, 0.51, 3.8), mat_cover)
	_add_box(cover_grp, "StageGuard_E", Vector3(2.4, 1.02, 0.75), Vector3(4.2, 0.51, 3.8), mat_cover)
	_add_box(wall_grp, "AcousticWall_W", Vector3(0.55, 2.8, 3.4), Vector3(-half_w * 0.74, 1.4, -4.2), mat_wall)
	_add_box(wall_grp, "AcousticWall_E", Vector3(0.55, 2.8, 3.4), Vector3(half_w * 0.74, 1.4, -4.2), mat_wall)
	_add_destructible_wall(tac_grp, "ClubGlass_1", Vector3(0.42, 2.4, 3.0), Vector3(-half_w * 0.32, 1.2, 0.0), 1, mat_cover)

	loot_spots.append(Vector3(bar_x + 1.5, 0.25, -1.0))
	loot_spots.append(Vector3(0.0, 1.05, -2.0))
	cover_pts.append_array([Vector3(bar_x - 1.2, 0.0, -2.0), Vector3(bar_x - 1.2, 0.0, 1.5), Vector3(bar_x - 1.2, 0.0, 4.0), Vector3(-half_w * 0.50, 0.0, -3.6), Vector3(-half_w * 0.50, 0.0, 1.4), Vector3(-half_w * 0.50, 0.0, 3.6), Vector3(-half_w * 0.42, 0.0, -half_d * 0.45 + 1.2), Vector3(half_w * 0.42, 0.0, -half_d * 0.45 + 1.2), Vector3(-half_w * 0.42, 0.0, half_d * 0.35 - 1.2), Vector3(half_w * 0.42, 0.0, half_d * 0.35 - 1.2), Vector3(0.0, 0.85, -1.8)])
	spawn_pts.append_array([Vector3(-half_w * 0.65, 0.15, -half_d * 0.65), Vector3(half_w * 0.65, 0.15, -half_d * 0.65), Vector3(0.0, 0.90, -4.2), Vector3(-half_w * 0.68, 0.15, 0.0), Vector3(half_w * 0.72, 0.15, -2.5), Vector3(-4.5, 0.15, -half_d * 0.58), Vector3(4.5, 0.15, -half_d * 0.58), Vector3(half_w * 0.60, 0.15, half_d * 0.35)])


# =========================================================
# STYLE 1: SUNBURST VELVET (Img 5)
# =========================================================
static func _build_style_sunburst_velvet(
	plat_grp: Node3D, cover_grp: Node3D, tac_grp: Node3D, wall_grp: Node3D, fx_grp: Node3D,
	half_w: float, half_d: float, ceil_h: float, prim_c: Color, sec_c: Color, tile_a: Color, tile_b: Color,
	mat_plat: Material, mat_cover: Material, mat_wall: Material,
	dance_spots: Array[Vector3], lounge_spots: Array[Vector3], prop_spots: Array[Vector3],
	loot_spots: Array[Vector3], cover_pts: Array[Vector3], spawn_pts: Array[Vector3]
) -> void:
	# North DJ + Giant 24-Spoke Golden Radial Sunburst Backdrop
	var dj_z: float = -half_d + 4.2
	_add_box(plat_grp, "VelvetDJStage", Vector3(8.0, 0.55, 3.6), Vector3(0.0, 0.275, dj_z), mat_plat)
	_add_box(tac_grp, "VelvetDJDesk", Vector3(3.6, 1.05, 1.0), Vector3(0.0, 1.05, dj_z + 0.8), mat_cover)
	_build_eq_row(fx_grp, Vector3(0.0, 1.35, dj_z - 1.1), prim_c, sec_c)
	_build_sunburst_backdrop(fx_grp, Vector3(0.0, 3.0, -half_d + 0.6), prim_c)

	# Glowing Drum Chandelier overhead
	_add_drum_chandelier(fx_grp, Vector3(0.0, ceil_h - 1.2, 0.0), prim_c)

	# 4 Symmetrical U-Shaped Velvet VIP Sofa Pits (waists-high cover!) + Beat Tiles
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cx: float = sx * (half_w * 0.42)
			var cz: float = sz * (half_d * 0.26)
			_add_box(cover_grp, "VelvetSofa_Back_%d_%d" % [int(sx), int(sz)], Vector3(4.2, 1.02, 0.85), Vector3(cx, 0.51, cz + sz * 1.4), mat_cover)
			_add_box(cover_grp, "VelvetSofa_Side_%d_%d" % [int(sx), int(sz)], Vector3(0.85, 1.02, 2.8), Vector3(cx + sx * 1.68, 0.51, cz), mat_cover)
			_add_box(tac_grp, "ChampagneTable_%d_%d" % [int(sx), int(sz)], Vector3(1.4, 0.62, 1.0), Vector3(cx, 0.31, cz), mat_plat)
			lounge_spots.append(Vector3(cx - sx * 0.8, 0.0, cz))
			prop_spots.append(Vector3(cx, 0.0, cz - sz * 1.1))
			cover_pts.append(Vector3(cx, 0.0, cz + sz * 0.3))

	for ix in range(4):
		for iz in range(3):
			var tx: float = -3.6 + float(ix) * 2.4
			var tz: float = -3.0 + float(iz) * 2.5
			_spawn_beat_tile(fx_grp, "BeatTile_V_%d_%d" % [ix, iz], Vector3(tx, 0.025, tz), Vector2(2.0, 2.0), tile_a if (ix + iz) % 2 == 0 else tile_b, (ix + iz) * 0.5)
			dance_spots.append(Vector3(tx, 0.0, tz))

	for px in [-half_w * 0.24, half_w * 0.24]:
		for pz in [-half_d * 0.44, half_d * 0.44]:
			_add_box(wall_grp, "VelvetPillar_%d_%d" % [int(px), int(pz)], Vector3(1.1, ceil_h, 1.1), Vector3(px, ceil_h * 0.5, pz), mat_wall)
			cover_pts.append(Vector3(px, 0.0, pz - signf(pz) * 1.1))
	_add_box(wall_grp, "VelvetScreen_W", Vector3(0.50, 2.8, 3.6), Vector3(-half_w * 0.72, 1.4, 0.0), mat_wall)
	_add_box(wall_grp, "VelvetScreen_E", Vector3(0.50, 2.8, 3.6), Vector3(half_w * 0.72, 1.4, 0.0), mat_wall)

	loot_spots.append(Vector3(-half_w * 0.42, 0.65, -half_d * 0.26))
	loot_spots.append(Vector3(half_w * 0.42, 0.65, -half_d * 0.26))
	spawn_pts.append_array([Vector3(-half_w * 0.65, 0.15, -half_d * 0.62), Vector3(half_w * 0.65, 0.15, -half_d * 0.62), Vector3(0.0, 0.70, dj_z), Vector3(-half_w * 0.68, 0.15, 0.0), Vector3(half_w * 0.68, 0.15, 0.0), Vector3(-5.0, 0.15, -half_d * 0.45), Vector3(5.0, 0.15, -half_d * 0.45), Vector3(0.0, 0.15, -half_d * 0.55)])


# =========================================================
# STYLE 2: NEON RIBBON LOUNGE (Img 2 + Img 4)
# =========================================================
static func _build_style_neon_ribbon(
	plat_grp: Node3D, cover_grp: Node3D, tac_grp: Node3D, wall_grp: Node3D, fx_grp: Node3D,
	half_w: float, half_d: float, ceil_h: float, prim_c: Color, sec_c: Color, acc_c: Color, tile_a: Color, tile_b: Color,
	mat_plat: Material, mat_cover: Material, mat_wall: Material,
	dance_spots: Array[Vector3], lounge_spots: Array[Vector3], prop_spots: Array[Vector3],
	loot_spots: Array[Vector3], cover_pts: Array[Vector3], spawn_pts: Array[Vector3]
) -> void:
	# Sleek under-lit White/Cyan Bar on West Wall + 3 Illuminated Bottle Alcoves (Img 2)
	var bar_x: float = -half_w + 3.2
	_add_box(tac_grp, "UnderLitBar", Vector3(1.2, 1.12, 9.6), Vector3(bar_x, 0.56, -1.5), mat_cover)
	_add_neon_strip(fx_grp, Vector3(bar_x + 0.64, 0.10, -1.5), Vector3(0.08, 0.10, 9.4), sec_c)
	for ai in range(3):
		var az: float = -4.8 + float(ai) * 3.3
		_add_neon_strip(fx_grp, Vector3(-half_w + 0.65, 2.2, az), Vector3(0.08, 1.4, 2.2), prim_c)
		lounge_spots.append(Vector3(bar_x + 1.4, 0.0, az))

	# Wavy Multi-Color Neon Ceiling Ribbons + Hex Chandeliers (Img 2 + Img 4)
	for ri in range(8):
		var rz: float = -8.0 + float(ri) * 2.2
		var rx: float = sin(float(ri) * 0.75) * 3.5
		var r_col: Color = prim_c if ri % 3 == 0 else (sec_c if ri % 3 == 1 else acc_c)
		_add_neon_strip(fx_grp, Vector3(rx, ceil_h - 0.55, rz), Vector3(9.5, 0.10, 0.14), r_col)
	_add_neon_square_frame(fx_grp, Vector3(2.5, ceil_h - 0.9, -2.0), 2.6, sec_c)

	# Round Cocktail Islands + Gold-Trimmed Lounge Booths + LED Floor Strips
	for ix in range(4):
		for iz in range(3):
			var tx: float = -1.5 + float(ix) * 2.6
			var tz: float = -3.8 + float(iz) * 2.6
			_spawn_beat_tile(fx_grp, "BeatTile_N_%d_%d" % [ix, iz], Vector3(tx, 0.025, tz), Vector2(2.1, 2.1), tile_a if (ix + iz) % 2 == 0 else tile_b, (ix + iz) * 0.45)
			dance_spots.append(Vector3(tx, 0.0, tz))

	_add_box(plat_grp, "RibbonDJStage", Vector3(6.8, 0.55, 3.2), Vector3(2.0, 0.275, -half_d + 3.8), mat_plat)
	_build_eq_row(fx_grp, Vector3(2.0, 1.35, -half_d + 2.4), prim_c, sec_c)

	for bi in range(3):
		var bz: float = -5.5 + float(bi) * 4.5
		_add_box(cover_grp, "CocktailIsland_%d" % bi, Vector3(2.6, 1.0, 1.4), Vector3(half_w * 0.48, 0.5, bz), mat_cover)
		_add_neon_strip(fx_grp, Vector3(half_w * 0.48, 0.05, bz), Vector3(2.8, 0.05, 1.6), prim_c)
		prop_spots.append(Vector3(half_w * 0.48 - 1.8, 0.0, bz))
		cover_pts.append(Vector3(half_w * 0.48 - 1.2, 0.0, bz))

	for px in [-half_w * 0.30, half_w * 0.24]:
		for pz in [-half_d * 0.38, half_d * 0.36]:
			_add_box(wall_grp, "RibbonPillar_%d_%d" % [int(px), int(pz)], Vector3(1.1, ceil_h, 1.1), Vector3(px, ceil_h * 0.5, pz), mat_wall)
			cover_pts.append(Vector3(px, 0.0, pz - signf(pz) * 1.1))
	_add_box(wall_grp, "RibbonScreen_Center", Vector3(3.2, 2.7, 0.55), Vector3(-2.4, 1.35, -5.8), mat_wall)

	loot_spots.append(Vector3(bar_x - 1.3, 0.25, -1.5))
	loot_spots.append(Vector3(half_w * 0.48, 0.25, -5.5))
	spawn_pts.append_array([Vector3(-half_w * 0.45, 0.15, -half_d * 0.62), Vector3(half_w * 0.55, 0.15, -half_d * 0.62), Vector3(2.0, 0.70, -half_d + 3.8), Vector3(half_w * 0.68, 0.15, -1.0), Vector3(-2.0, 0.15, -half_d * 0.42), Vector3(half_w * 0.62, 0.15, 4.0), Vector3(-half_w * 0.42, 0.15, 2.0), Vector3(4.5, 0.15, -half_d * 0.48)])


# =========================================================
# STYLE 3: OCEAN TRUSS RAVE (Img 1 + Img 3)
# =========================================================
static func _build_style_ocean_truss(
	plat_grp: Node3D, cover_grp: Node3D, tac_grp: Node3D, wall_grp: Node3D, stair_grp: Node3D, fx_grp: Node3D,
	half_w: float, half_d: float, ceil_h: float, prim_c: Color, sec_c: Color, tile_a: Color, tile_b: Color,
	mat_plat: Material, mat_cover: Material, mat_stair: Material, mat_wall: Material,
	dance_spots: Array[Vector3], lounge_spots: Array[Vector3], prop_spots: Array[Vector3],
	loot_spots: Array[Vector3], cover_pts: Array[Vector3], spawn_pts: Array[Vector3]
) -> void:
	# Overhead Neon-Lit Steel Truss Pipes (Img 1)
	for ti in range(4):
		var tz: float = -7.5 + float(ti) * 4.8
		_add_box(wall_grp, "TrussBeam_%d" % ti, Vector3(half_w * 1.4, 0.35, 0.45), Vector3(0.0, ceil_h - 0.65, tz), mat_wall)
		_add_neon_strip(fx_grp, Vector3(0.0, ceil_h - 0.90, tz), Vector3(half_w * 1.35, 0.09, 0.12), sec_c if ti % 2 == 0 else prim_c)

	# Low-Stepped (0.48m) Asymmetric U-Shaped VIP Lounge Pods + Glowing Ocean Grid
	_add_box(plat_grp, "OceanVIP_W", Vector3(6.2, 0.48, 8.8), Vector3(-half_w * 0.50, 0.24, -1.5), mat_plat)
	_build_flush_steps(stair_grp, "OceanSteps_W", Vector3(-half_w * 0.50 + 4.4, 0.0, -1.5), Vector3(-half_w * 0.50 + 3.0, 0.48, -1.5), 3.6, 3, mat_stair)
	_add_box(cover_grp, "OceanBooth_W", Vector3(1.0, 1.0, 6.4), Vector3(-half_w * 0.50 + 2.4, 0.98, -1.5), mat_cover)

	_add_box(plat_grp, "OceanVIP_E", Vector3(6.2, 0.48, 8.8), Vector3(half_w * 0.50, 0.24, -1.5), mat_plat)
	_build_flush_steps(stair_grp, "OceanSteps_E", Vector3(half_w * 0.50 - 4.4, 0.0, -1.5), Vector3(half_w * 0.50 - 3.0, 0.48, -1.5), 3.6, 3, mat_stair)
	_add_box(cover_grp, "OceanBooth_E", Vector3(1.0, 1.0, 6.4), Vector3(half_w * 0.50 - 2.4, 0.98, -1.5), mat_cover)

	_add_box(plat_grp, "OceanDJStage", Vector3(7.6, 0.60, 3.6), Vector3(0.0, 0.30, -half_d + 4.0), mat_plat)
	_build_eq_row(fx_grp, Vector3(0.0, 1.45, -half_d + 2.4), prim_c, sec_c)
	for px in [-3.8, 3.8]:
		for pz in [-half_d * 0.48, 4.2]:
			_add_box(wall_grp, "TrussCol_%d_%d" % [int(px), int(pz)], Vector3(1.05, ceil_h, 1.05), Vector3(px, ceil_h * 0.5, pz), mat_wall)
			cover_pts.append(Vector3(px, 0.0, pz - signf(pz) * 1.1))
	_add_box(cover_grp, "SubStack_W", Vector3(2.4, 1.05, 1.0), Vector3(-4.2, 0.525, -half_d * 0.32), mat_cover)
	_add_box(cover_grp, "SubStack_E", Vector3(2.4, 1.05, 1.0), Vector3(4.2, 0.525, -half_d * 0.32), mat_cover)

	for ix in range(4):
		for iz in range(4):
			var tx: float = -3.9 + float(ix) * 2.6
			var tz: float = -5.2 + float(iz) * 2.6
			_spawn_beat_tile(fx_grp, "BeatTile_O_%d_%d" % [ix, iz], Vector3(tx, 0.025, tz), Vector2(2.3, 2.3), tile_a if (ix + iz) % 2 == 0 else tile_b, (ix + iz) * 0.35)
			dance_spots.append(Vector3(tx, 0.0, tz))

	lounge_spots.append_array([Vector3(-half_w * 0.50, 0.50, -3.2), Vector3(-half_w * 0.50, 0.50, 0.5), Vector3(half_w * 0.50, 0.50, -3.2), Vector3(half_w * 0.50, 0.50, 0.5)])
	prop_spots.append_array([Vector3(-half_w * 0.50 - 1.2, 0.50, -1.5), Vector3(half_w * 0.50 + 1.2, 0.50, -1.5), Vector3(-2.5, 0.0, 5.0), Vector3(2.5, 0.0, 5.0)])
	loot_spots.append_array([Vector3(-half_w * 0.50, 0.72, -1.5), Vector3(half_w * 0.50, 0.72, -1.5)])
	cover_pts.append_array([Vector3(-half_w * 0.50 + 1.2, 0.48, -1.5), Vector3(half_w * 0.50 - 1.2, 0.48, -1.5), Vector3(0.0, 0.0, -half_d + 6.4)])
	spawn_pts.append_array([Vector3(-half_w * 0.52, 0.65, -4.2), Vector3(half_w * 0.52, 0.65, -4.2), Vector3(0.0, 0.75, -half_d + 4.0), Vector3(-half_w * 0.65, 0.15, -half_d * 0.58), Vector3(half_w * 0.65, 0.15, -half_d * 0.58), Vector3(-4.5, 0.15, -half_d * 0.42), Vector3(4.5, 0.15, -half_d * 0.42), Vector3(0.0, 0.15, -6.5)])


# =========================================================
# STYLE 4: BOILER OVERLOOK (1 Low 1.9m Terrace + Flush Steps)
# =========================================================
static func _build_style_boiler_catwalk(
	plat_grp: Node3D, cover_grp: Node3D, tac_grp: Node3D, wall_grp: Node3D, stair_grp: Node3D, fx_grp: Node3D,
	half_w: float, half_d: float, ceil_h: float, prim_c: Color, sec_c: Color, tile_a: Color, tile_b: Color,
	mat_plat: Material, mat_cover: Material, mat_stair: Material, mat_wall: Material,
	dance_spots: Array[Vector3], lounge_spots: Array[Vector3], prop_spots: Array[Vector3],
	loot_spots: Array[Vector3], cover_pts: Array[Vector3], spawn_pts: Array[Vector3]
) -> void:
	# ONE low 1.90m VIP Overlook Terrace along North end + 2 wide flush zero-clip staircases
	var cat_y: float = 1.90
	_add_box(plat_grp, "BoilerTerrace_N", Vector3(half_w * 1.4, 0.45, 5.2), Vector3(0.0, cat_y - 0.225, -half_d + 3.2), mat_plat)
	_add_box(cover_grp, "BoilerRail_N", Vector3(half_w * 0.65, 0.95, 0.30), Vector3(0.0, cat_y + 0.475, -half_d + 5.65), mat_cover)
	_build_flush_steps(stair_grp, "BoilerStair_W", Vector3(-half_w * 0.55, 0.0, -half_d + 9.2), Vector3(-half_w * 0.55, cat_y, -half_d + 5.7), 2.8, 10, mat_stair)
	_build_flush_steps(stair_grp, "BoilerStair_E", Vector3(half_w * 0.55, 0.0, -half_d + 9.2), Vector3(half_w * 0.55, cat_y, -half_d + 5.7), 2.8, 10, mat_stair)

	_add_box(tac_grp, "BoilerDJDeck", Vector3(3.6, 1.0, 1.0), Vector3(0.0, cat_y + 0.5, -half_d + 3.2), mat_cover)
	_build_eq_row(fx_grp, Vector3(0.0, cat_y + 1.2, -half_d + 1.4), prim_c, sec_c)

	for ix in range(4):
		for iz in range(3):
			var tx: float = -4.2 + float(ix) * 2.8
			var tz: float = -3.2 + float(iz) * 2.6
			_spawn_beat_tile(fx_grp, "BeatTile_B_%d_%d" % [ix, iz], Vector3(tx, 0.025, tz), Vector2(2.3, 2.0), tile_a if (ix + iz) % 2 == 0 else tile_b, (ix + iz) * 0.4)
			dance_spots.append(Vector3(tx, 0.0, tz))

	for px in [-half_w * 0.42, half_w * 0.42]:
		for pz in [-2.0, 3.5]:
			_add_box(wall_grp, "BoilerCol_%d_%d" % [int(px), int(pz)], Vector3(1.1, ceil_h, 1.1), Vector3(px, ceil_h * 0.5, pz), mat_wall)
			_add_neon_strip(fx_grp, Vector3(px, 2.0, pz + 0.60), Vector3(0.10, 2.4, 0.08), prim_c)
	_add_box(cover_grp, "IndustrialBar_W", Vector3(1.1, 1.08, 6.8), Vector3(-half_w * 0.62, 0.54, 0.5), mat_cover)
	_add_box(cover_grp, "IndustrialBar_E", Vector3(1.1, 1.08, 6.8), Vector3(half_w * 0.62, 0.54, 0.5), mat_cover)
	_add_box(wall_grp, "BoilerBaffle_W", Vector3(2.8, 2.8, 0.55), Vector3(-half_w * 0.38, 1.4, -5.2), mat_wall)
	_add_box(wall_grp, "BoilerBaffle_E", Vector3(2.8, 2.8, 0.55), Vector3(half_w * 0.38, 1.4, -5.2), mat_wall)
	_add_destructible_wall(tac_grp, "BoilerCrateWall", Vector3(3.0, 2.2, 0.45), Vector3(0.0, 1.1, 4.6), 0, mat_cover)

	lounge_spots.append_array([Vector3(-half_w * 0.62 + 1.2, 0.0, -1.0), Vector3(-half_w * 0.62 + 1.2, 0.0, 2.0), Vector3(half_w * 0.62 - 1.2, 0.0, -1.0), Vector3(half_w * 0.62 - 1.2, 0.0, 2.0)])
	prop_spots.append_array([Vector3(-half_w * 0.62 + 1.5, 0.0, 0.5), Vector3(half_w * 0.62 - 1.5, 0.0, 0.5), Vector3(-2.8, 0.0, 3.2), Vector3(2.8, 0.0, 3.2), Vector3(-5.0, 0.0, -3.5), Vector3(5.0, 0.0, -3.5)])
	loot_spots.append_array([Vector3(0.0, cat_y + 0.25, -half_d + 2.2), Vector3(-half_w * 0.62 - 1.2, 0.25, 0.5)])
	cover_pts.append_array([Vector3(-half_w * 0.62 + 1.1, 0.0, 0.5), Vector3(half_w * 0.62 - 1.1, 0.0, 0.5), Vector3(0.0, cat_y, -half_d + 4.8)])
	spawn_pts.append_array([Vector3(-4.0, cat_y + 0.15, -half_d + 3.2), Vector3(4.0, cat_y + 0.15, -half_d + 3.2), Vector3(0.0, cat_y + 0.15, -half_d + 2.4), Vector3(-half_w * 0.72, 0.15, -4.0), Vector3(half_w * 0.72, 0.15, -4.0), Vector3(-half_w * 0.45, 0.15, -4.5), Vector3(half_w * 0.45, 0.15, -4.5), Vector3(0.0, 0.15, -5.5)])


# =========================================================
# FLUSH ZERO-CLIP STEPS (NEVER DIPS INTO FLOOR)
# =========================================================
static func _build_flush_steps(parent: Node3D, stair_name: String, start_pos: Vector3, end_pos: Vector3, width: float, steps: int, mat: Material) -> void:
	var root := Node3D.new()
	root.name = stair_name
	parent.add_child(root)

	var delta_v: Vector3 = end_pos - start_pos
	var run_len: float = maxf(0.2, Vector2(delta_v.x, delta_v.z).length())
	var total_len: float = delta_v.length()
	var step_h: float = delta_v.y / float(steps)
	var step_d: float = run_len / float(steps)
	var horiz_yaw: float = atan2(-delta_v.x, -delta_v.z)

	var horiz_delta := Vector3(delta_v.x, 0.0, delta_v.z)
	var horiz_dir: Vector3 = horiz_delta.normalized() if horiz_delta.length_squared() > 0.0001 else Vector3.FORWARD
	var right_dir := Vector3(-horiz_dir.z, 0.0, horiz_dir.x)
	var hw: float = width * 0.5
	var back_bot := Vector3(end_pos.x, start_pos.y, end_pos.z)

	# Flush 6-vertex solid right-triangle wedge collider strictly within [start_pos, end_pos] (no protruding lip)
	var sb := StaticBody3D.new()
	sb.name = stair_name + "_Collider"
	sb.collision_layer = 1
	sb.collision_mask = 0
	root.add_child(sb)

	var col := CollisionShape3D.new()
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = PackedVector3Array([
		start_pos - right_dir * hw,
		start_pos + right_dir * hw,
		back_bot - right_dir * hw,
		back_bot + right_dir * hw,
		end_pos - right_dir * hw,
		end_pos + right_dir * hw,
	])
	col.shape = wedge
	sb.add_child(col)

	for i in range(steps):
		var u: float = (float(i) + 0.5) / float(steps)
		var pos: Vector3 = start_pos.lerp(end_pos, u)
		var col_h: float = (float(i) + 1.0) * step_h
		pos.y = start_pos.y + col_h * 0.5
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width, col_h, step_d)
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		mi.rotation.y = horiz_yaw
		root.add_child(mi)


# =========================================================
# VISUAL PROPS & CLUB LIGHTING HELPERS
# =========================================================
static func _build_black_market_vendor(tac_grp: Node3D, fx_grp: Node3D, pos: Vector3, cov_mat: Material) -> void:
	_add_box(tac_grp, "VendorKiosk", Vector3(2.2, 1.08, 0.95), pos + Vector3(0.0, 0.54, 0.0), cov_mat)
	_add_neon_strip(fx_grp, pos + Vector3(0.0, 1.10, 0.48), Vector3(2.1, 0.08, 0.08), Color(0.85, 0.30, 1.0))

	var lbl := Label3D.new()
	lbl.name = "VendorLabel"
	lbl.text = "💊 [E] BLACK MARKET VENDOR (1 BUY)"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 42
	lbl.outline_size = 8
	lbl.modulate = Color(0.86, 0.46, 1.0)
	lbl.position = pos + Vector3(0.0, 2.30, 0.0)
	lbl.add_to_group("club_vendor_labels")
	fx_grp.add_child(lbl)

	var vl := OmniLight3D.new()
	vl.position = pos + Vector3(0.0, 2.0, 0.6)
	vl.light_color = Color(0.80, 0.32, 1.0)
	vl.light_energy = 2.0
	vl.omni_range = 7.5
	vl.add_to_group("club_vendor_lights")
	fx_grp.add_child(vl)

	var npc_scene := load("res://assets/characters/Quaternius_Mannequin.glb") as PackedScene
	if npc_scene != null:
		var npc := npc_scene.instantiate() as Node3D
		npc.name = "VendorNPC"
		npc.position = pos + Vector3(0.0, 0.0, -0.78)
		for ch in npc.find_children("", "MeshInstance3D", true, false):
			if ch is MeshInstance3D:
				var mi := ch as MeshInstance3D
				var m0 := StandardMaterial3D.new()
				m0.albedo_color = Color(0.32, 0.14, 0.48)
				var m1 := StandardMaterial3D.new()
				m1.albedo_color = Color(0.95, 0.78, 0.24)
				if mi.get_surface_override_material_count() >= 1:
					mi.set_surface_override_material(0, m0)
				if mi.get_surface_override_material_count() >= 2:
					mi.set_surface_override_material(1, m1)
				break
		fx_grp.add_child(npc)


static func _build_mirrorball_lasers(fx_grp: Node3D, pos: Vector3, col: Color) -> void:
	var rig := Node3D.new()
	rig.name = "MirrorballRig"
	rig.position = pos
	rig.add_to_group("club_laser_rig")
	fx_grp.add_child(rig)

	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	ball.mesh = sm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.90, 0.94, 1.0)
	bmat.metallic = 0.96
	bmat.roughness = 0.08
	bmat.emission_enabled = true
	bmat.emission = col
	bmat.emission_energy_multiplier = 1.4
	ball.material_override = bmat
	rig.add_child(ball)

	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(col.r, col.g, col.b, 0.24)
	for i in range(10):
		var pivot := Node3D.new()
		pivot.rotation = Vector3(deg_to_rad(32.0 + float(i % 3) * 14.0), float(i) * (TAU / 10.0), 0.0)
		rig.add_child(pivot)
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.14
		cm.height = 11.0
		beam.mesh = cm
		beam.position = Vector3(0.0, -5.5, 0.0)
		beam.material_override = beam_mat
		pivot.add_child(beam)


static func _build_sunburst_backdrop(fx_grp: Node3D, pos: Vector3, col: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.4
	for i in range(24):
		var spoke := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 7.2, 0.08)
		spoke.mesh = bm
		spoke.position = pos
		spoke.rotation.z = float(i) * (PI / 12.0)
		spoke.material_override = mat
		fx_grp.add_child(spoke)


static func _add_drum_chandelier(fx_grp: Node3D, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.35
	cm.bottom_radius = 1.35
	cm.height = 0.85
	mi.mesh = cm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.2
	mi.material_override = mat
	fx_grp.add_child(mi)


static func _add_neon_square_frame(fx_grp: Node3D, pos: Vector3, sz: float, col: Color) -> void:
	_add_neon_strip(fx_grp, pos + Vector3(0.0, sz * 0.5, 0.0), Vector3(sz, 0.08, 0.08), col)
	_add_neon_strip(fx_grp, pos - Vector3(0.0, sz * 0.5, 0.0), Vector3(sz, 0.08, 0.08), col)
	_add_neon_strip(fx_grp, pos - Vector3(sz * 0.5, 0.0, 0.0), Vector3(0.08, sz, 0.08), col)
	_add_neon_strip(fx_grp, pos + Vector3(sz * 0.5, 0.0, 0.0), Vector3(0.08, sz, 0.08), col)


static func _add_neon_strip(fx_grp: Node3D, pos: Vector3, sz: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.4
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("base_emission", 2.4)
	mi.add_to_group("club_neon_strips")
	fx_grp.add_child(mi)


static func _add_cylinder_platform(parent: Node3D, node_name: String, rad: float, h: float, pos: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	parent.add_child(sb)
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = rad
	cs.height = h
	col.shape = cs
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = h
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = mat
	sb.add_child(mi)


static func _build_eq_row(fx_grp: Node3D, pos: Vector3, prim_c: Color, sec_c: Color) -> void:
	for i in range(8):
		var bar := MeshInstance3D.new()
		bar.name = "EQBar_%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(0.42, 1.0, 0.25)
		bar.mesh = bm
		var t: float = float(i) / 7.0
		var col: Color = prim_c.lerp(sec_c, t)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.6
		bar.material_override = mat
		bar.position = pos + Vector3(-2.1 + float(i) * 0.60, 0.0, 0.0)
		bar.set_meta("eq_idx", i)
		bar.add_to_group("club_eq_bars")
		fx_grp.add_child(bar)


static func _build_service_elevator_bay(tac_grp: Node3D, fx_grp: Node3D, pos: Vector3, floor_num: int, theme_cfg: Dictionary, wall_mat: Material) -> void:
	_add_box(tac_grp, "ElevatorFrame_L", Vector3(0.45, 3.2, 0.8), pos + Vector3(-1.6, 1.6, 0.0), wall_mat)
	_add_box(tac_grp, "ElevatorFrame_R", Vector3(0.45, 3.2, 0.8), pos + Vector3(1.6, 1.6, 0.0), wall_mat)
	_add_box(tac_grp, "ElevatorHeader", Vector3(3.6, 0.6, 0.9), pos + Vector3(0.0, 3.2, 0.0), wall_mat)

	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_color = Color(0.28, 0.32, 0.38)
	door_mat.metallic = 0.72
	door_mat.roughness = 0.32
	_add_box(tac_grp, "ElevatorDoors", Vector3(2.6, 2.8, 0.18), pos + Vector3(0.0, 1.4, 0.32), door_mat)

	var sign_lbl := Label3D.new()
	sign_lbl.name = "ElevatorFloorSign"
	sign_lbl.text = "B%dF  •  SERVICE ELEVATOR" % floor_num
	sign_lbl.font_size = 42
	sign_lbl.outline_size = 8
	sign_lbl.modulate = theme_cfg["secondary"] as Color
	sign_lbl.position = pos + Vector3(0.0, 3.15, -0.52)
	sign_lbl.rotation.y = PI
	fx_grp.add_child(sign_lbl)

	var el_light := OmniLight3D.new()
	el_light.name = "ElevatorBeacon"
	el_light.position = pos + Vector3(0.0, 2.6, -0.8)
	el_light.light_color = Color(0.22, 0.95, 0.55)
	el_light.light_energy = 1.8
	el_light.omni_range = 8.0
	el_light.add_to_group("club_elevator_lights")
	fx_grp.add_child(el_light)


static func _build_alarm_console(tac_grp: Node3D, fx_grp: Node3D, pos: Vector3, wall_mat: Material) -> void:
	_add_box(tac_grp, "AlarmPillar", Vector3(0.75, 1.45, 0.75), pos + Vector3(0.0, 0.725, 0.0), wall_mat)
	_add_neon_strip(fx_grp, pos + Vector3(0.0, 1.32, 0.38), Vector3(0.42, 0.32, 0.14), Color(1.0, 0.18, 0.14))

	var marker := Sprite3D.new()
	marker.name = "AlarmObjectiveMarker"
	marker.texture = UIPixelIconsScript.get_alarm_objective_texture()
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	marker.shaded = false
	marker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	marker.pixel_size = 0.025
	marker.position = pos + Vector3(0.0, 2.22, 0.0)
	marker.set_meta("base_y", pos.y + 2.22)
	marker.add_to_group("club_alarm_markers")
	marker.add_to_group("club_alarm_labels")
	fx_grp.add_child(marker)

	var al := OmniLight3D.new()
	al.position = pos + Vector3(0.0, 1.8, 0.2)
	al.light_color = Color(1.0, 0.18, 0.12)
	al.light_energy = 2.2
	al.omni_range = 7.0
	al.add_to_group("club_alarm_lights")
	fx_grp.add_child(al)


static func _spawn_beat_tile(parent: Node3D, node_name: String, pos: Vector3, sz: Vector2, col: Color, phase: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = Vector3(sz.x, 0.05, sz.y)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col * 0.45
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.1
	mat.roughness = 0.2
	mi.material_override = mat
	mi.position = pos
	mi.set_meta("phase", phase)
	mi.add_to_group("club_beat_tiles")
	parent.add_child(mi)


static func _spawn_beat_light(parent: Node3D, node_name: String, pos: Vector3, col: Color, base_energy: float, rng_m: float) -> void:
	var l := OmniLight3D.new()
	l.name = node_name
	l.position = pos
	l.light_color = col
	l.light_energy = base_energy
	l.omni_range = rng_m
	l.shadow_enabled = false
	l.set_meta("base_energy", base_energy)
	l.add_to_group("club_beat_lights")
	parent.add_child(l)


static func _spawn_alarm_strobe(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var l := OmniLight3D.new()
	l.name = node_name
	l.position = pos
	l.light_color = Color(1.0, 0.10, 0.08)
	l.light_energy = 0.0
	l.omni_range = 24.0
	l.shadow_enabled = false
	l.add_to_group("club_alarm_lights")
	parent.add_child(l)


static func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	OfficeArenaBuilder._add_box(parent, node_name, size, pos, mat)


static var _smoke_grad: Gradient = null
static var _smoke_scale_curve: Curve = null


static func _get_smoke_texture() -> Texture2D:
	if _smoke_tex != null:
		return _smoke_tex
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 616
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.frequency = 0.032
	var center := Vector2(63.5, 63.5)
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x), float(y)).distance_to(center) / 58.0
			if d >= 0.88:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
				continue
			var n: float = 0.5 + 0.5 * noise.get_noise_2d(float(x), float(y))
			var radial: float = smoothstep(0.88, 0.05, d)
			var cloud: float = clampf(radial * radial * (0.58 + n * 0.62), 0.0, 1.0)
			var a: float = clampf(pow(cloud, 1.25) * 0.92, 0.0, 0.92)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_smoke_tex = ImageTexture.create_from_image(img)
	return _smoke_tex


static func _get_smoke_scale_curve() -> Curve:
	if _smoke_scale_curve != null:
		return _smoke_scale_curve
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.65))
	c.add_point(Vector2(0.45, 1.35))
	c.add_point(Vector2(1.0, 1.85))
	_smoke_scale_curve = c
	return _smoke_scale_curve


static func _get_smoke_gradient() -> Gradient:
	if _smoke_grad != null:
		return _smoke_grad
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.72, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.80),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	_smoke_grad = g
	return _smoke_grad


static var _smoke_sil_overlay_shader: Shader = null


static func get_smoke_silhouette_overlay_material(tint: Color = Color(0.65, 0.92, 1.0, 0.24)) -> ShaderMaterial:
	if _smoke_sil_overlay_shader == null:
		_smoke_sil_overlay_shader = Shader.new()
		_smoke_sil_overlay_shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, blend_mix;
uniform vec4 sil_color : source_color = vec4(0.65, 0.92, 1.0, 0.24);
void vertex() {
	VERTEX += NORMAL * 0.004;
}
void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.1);
	ALBEDO = sil_color.rgb;
	ALPHA = clamp((fres * 0.78 + 0.22) * sil_color.a, 0.0, 0.28);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _smoke_sil_overlay_shader
	mat.render_priority = 5
	mat.set_shader_parameter("sil_color", tint)
	return mat


static func prewarm_fx() -> void:
	_get_smoke_texture()
	_get_smoke_gradient()
	_get_smoke_scale_curve()
	get_smoke_silhouette_overlay_material()
	_get_light_ray_shader()


static func create_smoke_emitter(node_name: String, pos: Vector3, base_color: Color, idx: int, quad_size: float = 4.2, amount: int = 24) -> CPUParticles3D:
	var sm := CPUParticles3D.new()
	sm.name = node_name
	sm.amount = amount
	sm.lifetime = 7.0
	sm.preprocess = 4.5
	sm.emitting = true
	sm.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sm.emission_sphere_radius = 1.6
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sm.visibility_range_end = 26.0
	sm.visibility_range_end_margin = 5.0
	sm.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	sm.direction = Vector3(0.0, 1.0, 0.0)
	sm.spread = 64.0
	sm.initial_velocity_min = 0.16
	sm.initial_velocity_max = 0.52
	sm.gravity = Vector3(0.0, 0.04, 0.0)
	sm.angle_min = -180.0
	sm.angle_max = 180.0
	sm.angular_velocity_min = -12.0
	sm.angular_velocity_max = 12.0
	sm.scale_amount_min = 0.95
	sm.scale_amount_max = 1.65
	sm.scale_amount_curve = _get_smoke_scale_curve()
	sm.color_ramp = _get_smoke_gradient()
	var base_c := Color(base_color.r, base_color.g, base_color.b, 0.17)
	var qm := QuadMesh.new()
	qm.size = Vector2(quad_size, quad_size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _get_smoke_texture()
	mat.albedo_color = base_c
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.proximity_fade_enabled = false
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
	qm.material = mat
	sm.mesh = qm
	sm.position = pos
	sm.set_meta("base_color", base_c)
	sm.set_meta("smoke_idx", idx)
	sm.add_to_group("club_smoke_emitters")
	return sm


static func _get_light_ray_shader() -> Shader:
	if _light_ray_shader != null:
		return _light_ray_shader
	_light_ray_shader = Shader.new()
	_light_ray_shader.code = """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec4 ray_color : source_color = vec4(0.2, 0.85, 1.0, 1.0);
uniform float intensity = 0.28;
uniform float beat_boost = 0.0;
void fragment() {
	float fres = pow(abs(dot(NORMAL, VIEW)), 1.55);
	float vfade = smoothstep(0.0, 0.14, UV.y) * smoothstep(1.0, 0.12, UV.y);
	float dust = 0.86 + 0.14 * sin(UV.y * 14.0 - TIME * 1.8 + UV.x * 6.2831);
	float a = clamp(fres * vfade * dust * (intensity + beat_boost * 0.34), 0.0, 0.65);
	ALBEDO = ray_color.rgb * (1.25 + beat_boost * 1.1);
	ALPHA = a;
}
"""
	return _light_ray_shader


static func _build_club_atmosphere_fx(fx_grp: Node3D, half_w: float, half_d: float, ceil_h: float, prim_c: Color, sec_c: Color, acc_c: Color) -> void:
	var smoke_tex: Texture2D = _get_smoke_texture()
	var smoke_cols: Array[Color] = [
		prim_c.lerp(Color.WHITE, 0.35),
		sec_c.lerp(Color.WHITE, 0.35),
		acc_c.lerp(Color.WHITE, 0.35),
		Color(0.88, 0.90, 0.96),
	]
	var smoke_pts: Array[Vector3] = [
		Vector3(-5.5, 0.35, -4.5), Vector3(5.5, 0.35, -4.5),
		Vector3(-5.5, 0.35, 3.8), Vector3(5.5, 0.35, 3.8),
		Vector3(-half_w * 0.55, 0.40, 0.0), Vector3(half_w * 0.55, 0.40, 0.0),
		Vector3(0.0, 0.50, -half_d * 0.48), Vector3(0.0, 0.35, half_d * 0.42),
		Vector3(-2.6, 0.45, -1.5), Vector3(2.6, 0.45, -1.5),
		Vector3(-half_w * 0.78, 0.40, -half_d * 0.52), Vector3(half_w * 0.78, 0.40, -half_d * 0.52),
		Vector3(-half_w * 0.78, 0.40, half_d * 0.48), Vector3(half_w * 0.78, 0.40, half_d * 0.48),
		Vector3(0.0, 0.40, 0.2), Vector3(-3.8, 0.40, -half_d * 0.72),
		Vector3(3.8, 0.40, -half_d * 0.72), Vector3(-3.8, 0.40, half_d * 0.65),
		Vector3(3.8, 0.40, half_d * 0.65), Vector3(0.0, 1.50, -half_d * 0.25),
		Vector3(-half_w * 0.28, 1.45, -half_d * 0.15), Vector3(half_w * 0.28, 1.45, -half_d * 0.15),
		Vector3(-half_w * 0.28, 1.45, half_d * 0.22), Vector3(half_w * 0.28, 1.45, half_d * 0.22),
		Vector3(-half_w * 0.62, 0.45, -half_d * 0.22), Vector3(half_w * 0.62, 0.45, -half_d * 0.22),
		Vector3(-half_w * 0.62, 0.45, half_d * 0.22), Vector3(half_w * 0.62, 0.45, half_d * 0.22),
		Vector3(-2.0, 0.35, half_d * 0.72), Vector3(2.0, 0.35, half_d * 0.72),
		Vector3(0.0, 0.45, -half_d * 0.78), Vector3(0.0, 1.65, 2.5),
	]
	for si in range(smoke_pts.size()):
		var sm: CPUParticles3D = create_smoke_emitter("ClubSmoke_%d" % si, smoke_pts[si], smoke_cols[si % smoke_cols.size()], si, 4.2, 24)
		fx_grp.add_child(sm)

	var ray_shader: Shader = _get_light_ray_shader()
	var ray_cols: Array[Color] = [prim_c, sec_c, acc_c]
	var ray_pts: Array[Vector3] = [
		Vector3(-half_w * 0.44, ceil_h - 0.35, -half_d * 0.44),
		Vector3(half_w * 0.44, ceil_h - 0.35, -half_d * 0.44),
		Vector3(-half_w * 0.32, ceil_h - 0.35, -1.5),
		Vector3(half_w * 0.32, ceil_h - 0.35, -1.5),
		Vector3(0.0, ceil_h - 0.35, -half_d * 0.28),
		Vector3(-half_w * 0.44, ceil_h - 0.35, half_d * 0.26),
		Vector3(half_w * 0.44, ceil_h - 0.35, half_d * 0.26),
		Vector3(-2.8, ceil_h - 0.35, 3.2),
		Vector3(2.8, ceil_h - 0.35, 3.2),
		Vector3(0.0, ceil_h - 0.35, -half_d * 0.62),
	]
	for ri in range(ray_pts.size()):
		var piv := Node3D.new()
		piv.name = "ClubLightRay_%d" % ri
		piv.position = ray_pts[ri]
		var bp: float = randf_range(-0.42, 0.42)
		var by: float = randf_range(0.0, TAU)
		piv.rotation = Vector3(bp, by, randf_range(-0.22, 0.22))
		piv.set_meta("base_pitch", bp)
		piv.set_meta("base_yaw", by)
		piv.set_meta("sweep_speed", randf_range(0.55, 1.15))
		piv.set_meta("sweep_amp", randf_range(0.18, 0.40))
		piv.set_meta("band_idx", ri % 3)
		piv.set_meta("base_intensity", 0.28)
		piv.add_to_group("club_light_rays")

		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16
		cm.bottom_radius = 1.95
		cm.height = 7.4
		cm.radial_segments = 18
		cm.cap_top = false
		cm.cap_bottom = false
		cone.mesh = cm
		cone.position = Vector3(0.0, -3.7, 0.0)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var smat := ShaderMaterial.new()
		smat.shader = ray_shader
		smat.set_shader_parameter("ray_color", ray_cols[ri % ray_cols.size()])
		smat.set_shader_parameter("intensity", 0.28)
		smat.set_shader_parameter("beat_boost", 0.0)
		cone.material_override = smat
		piv.add_child(cone)
		fx_grp.add_child(piv)


static func _add_destructible_wall(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, kind: int, mat: Material) -> void:
	OfficeArenaBuilder._add_destructible_wall(parent, node_name, size, pos, kind, mat)


static func _add_tactical_club_cover_layer(
	cover_grp: Node3D, tac_grp: Node3D, wall_grp: Node3D, fx_grp: Node3D,
	half_w: float, half_d: float, ceil_h: float, level_num: int,
	prim_c: Color, sec_c: Color, mat_cover: Material, mat_wall: Material,
	cover_pts: Array[Vector3]
) -> void:
	# 1. Entry Lobby Protection (keeps center lane x in [-3.8..3.8], alarm & vendor clear)
	var lobby_z: float = half_d - 9.4
	_add_box(cover_grp, "LobbyBarrier_W", Vector3(3.2, 1.05, 0.95), Vector3(-5.4, 0.525, lobby_z), mat_cover)
	_add_box(cover_grp, "LobbyBarrier_E", Vector3(3.2, 1.05, 0.95), Vector3(5.4, 0.525, lobby_z), mat_cover)
	_add_neon_strip(fx_grp, Vector3(-5.4, 1.08, lobby_z), Vector3(3.0, 0.06, 0.12), prim_c)
	_add_neon_strip(fx_grp, Vector3(5.4, 1.08, lobby_z), Vector3(3.0, 0.06, 0.12), sec_c)
	cover_pts.append_array([Vector3(-5.4, 0.0, lobby_z + 1.05), Vector3(5.4, 0.0, lobby_z + 1.05)])

	for sx in [-1.0, 1.0]:
		var lp_x: float = sx * 8.6
		var lp_z: float = half_d - 8.2
		_add_box(wall_grp, "LobbyPillar_%d" % int(sx), Vector3(1.15, ceil_h, 1.15), Vector3(lp_x, ceil_h * 0.5, lp_z), mat_wall)
		_add_neon_strip(fx_grp, Vector3(lp_x, 2.0, lp_z + 0.62), Vector3(0.10, 2.4, 0.08), prim_c if sx < 0.0 else sec_c)
		cover_pts.append(Vector3(lp_x, 0.0, lp_z + 1.15))

	# 2. Mid-Floor Sightline-Breaking Acoustic Partition Walls + Banquettes
	for sx in [-1.0, 1.0]:
		var div_x: float = sx * (half_w * 0.34)
		_add_box(wall_grp, "MidAcousticWall_%d" % int(sx), Vector3(0.55, 2.9, 3.4), Vector3(div_x, 1.45, 4.2), mat_wall)
		_add_neon_strip(fx_grp, Vector3(div_x, 2.94, 4.2), Vector3(0.14, 0.08, 3.2), sec_c if sx < 0.0 else prim_c)
		_add_box(cover_grp, "MidBanquette_%d" % int(sx), Vector3(2.4, 1.02, 0.85), Vector3(div_x + sx * 1.65, 0.51, 4.2), mat_cover)
		cover_pts.append_array([Vector3(div_x - sx * 0.95, 0.0, 4.2), Vector3(div_x + sx * 1.65, 0.0, 5.2)])

	# 3. Outer Aisle Full-Height Columns (4 pillars)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var col_x: float = sx * (half_w * 0.76)
			var col_z: float = sz * (half_d * 0.14)
			_add_box(wall_grp, "AislePillar_%d_%d" % [int(sx), int(sz)], Vector3(1.10, ceil_h, 1.10), Vector3(col_x, ceil_h * 0.5, col_z), mat_wall)
			_add_neon_strip(fx_grp, Vector3(col_x, 1.9, col_z + 0.60), Vector3(0.09, 2.2, 0.08), prim_c if (sx + sz) == 0.0 else sec_c)
			cover_pts.append(Vector3(col_x - sx * 1.1, 0.0, col_z))

	# 4. North-Flank L-Corner Divider Walls (clear of BoilerStair_W/E & OceanVIP_W/E)
	for sx in [-1.0, 1.0]:
		var nf_x: float = sx * (half_w * 0.74)
		var nf_z: float = -half_d * 0.42
		_add_box(wall_grp, "NorthFlankWall_%d" % int(sx), Vector3(3.0, 2.8, 0.55), Vector3(nf_x, 1.4, nf_z), mat_wall)
		_add_box(cover_grp, "NorthFlankReturn_%d" % int(sx), Vector3(0.55, 1.05, 2.4), Vector3(nf_x - sx * 1.25, 0.525, nf_z + 1.45), mat_cover)
		cover_pts.append(Vector3(nf_x, 0.0, nf_z + 1.05))

	# 5. Mid-South Waist-High Lounge Planters (leaves x = 0, z = 6.0..8.5 completely clear)
	for sx in [-1.0, 1.0]:
		var pl_x: float = sx * 4.8
		var pl_z: float = half_d * 0.34
		_add_box(tac_grp, "LoungePlanter_%d" % int(sx), Vector3(2.4, 1.04, 0.90), Vector3(pl_x, 0.52, pl_z), mat_cover)
		cover_pts.append(Vector3(pl_x, 0.0, pl_z + 1.05))

	if level_num >= 2:
		_add_box(cover_grp, "DeepVIPBar_N", Vector3(4.0, 1.05, 0.95), Vector3(0.0, 0.525, -half_d * 0.64), mat_cover)
		cover_pts.append(Vector3(0.0, 0.0, -half_d * 0.64 + 1.1))


static func _build_wall_with_portals(wall_grp: Node3D, base_name: String, wall_x: float, half_d: float, ceil_h: float, portal_zs: Array, mat_wall: Material) -> void:
	var sorted_z: Array = portal_zs.duplicate()
	sorted_z.sort()
	var portal_half: float = 2.2
	var cursor_z: float = -half_d - 2.0
	var seg_idx: int = 0
	for pz_v in sorted_z:
		var pz: float = float(pz_v)
		var gap_start: float = pz - portal_half
		var gap_end: float = pz + portal_half
		if gap_start > cursor_z + 0.1:
			var seg_len: float = gap_start - cursor_z
			_add_box(wall_grp, "%s_Seg_%d" % [base_name, seg_idx], Vector3(1.2, ceil_h, seg_len), Vector3(wall_x, ceil_h * 0.5, cursor_z + seg_len * 0.5), mat_wall)
			seg_idx += 1
		var hdr_h: float = maxf(0.5, ceil_h - 3.6)
		_add_box(wall_grp, "%s_Hdr_%d" % [base_name, seg_idx], Vector3(1.2, hdr_h, portal_half * 2.0), Vector3(wall_x, ceil_h - hdr_h * 0.5, pz), mat_wall)
		cursor_z = gap_end
	var end_z: float = half_d + 2.0
	if end_z > cursor_z + 0.1:
		var tail_len: float = end_z - cursor_z
		_add_box(wall_grp, "%s_Tail" % base_name, Vector3(1.2, ceil_h, tail_len), Vector3(wall_x, ceil_h * 0.5, cursor_z + tail_len * 0.5), mat_wall)


static func _build_club_atm(tac_grp: Node3D, fx_grp: Node3D, pos: Vector3, mat_wall: Material) -> void:
	_add_box(tac_grp, "ClubATMKiosk", Vector3(0.95, 1.85, 0.72), pos + Vector3(0.0, 0.925, 0.0), mat_wall)
	var scr := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.56, 0.42, 0.06)
	scr.mesh = bm
	scr.position = pos + Vector3(0.0, 1.32, 0.37)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.18, 1.0, 0.55)
	smat.emission_enabled = true
	smat.emission = Color(0.18, 1.0, 0.55)
	smat.emission_energy_multiplier = 2.6
	scr.material_override = smat
	fx_grp.add_child(scr)

	var lbl := Label3D.new()
	lbl.name = "ATMSignLabel"
	lbl.text = "🏧 [E] SAFE ATM\nBANK UP TO $1000"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 38
	lbl.outline_size = 7
	lbl.modulate = Color(0.28, 1.0, 0.62)
	lbl.position = pos + Vector3(0.0, 2.35, 0.0)
	lbl.add_to_group("club_atm_labels")
	fx_grp.add_child(lbl)

	var al := OmniLight3D.new()
	al.position = pos + Vector3(0.0, 1.8, 0.8)
	al.light_color = Color(0.22, 1.0, 0.55)
	al.light_energy = 1.9
	al.omni_range = 6.5
	fx_grp.add_child(al)
