class_name ClubSideRooms
extends RefCounted
## 20 distinct neighboring rooms attached via open doorways off the main club hall.

const ROOM_NAMES: Array[String] = [
	"WAITING LIST LOUNGE",
	"CLUB BATHROOMS",
	"SECURITY GUN ROOM",
	"VIP GREEN ROOM",
	"COAT CHECK ALCOVE",
	"MONEY COUNTING VAULT",
	"KITCHEN PREP GALLEY",
	"PACHINKO PARLOR",
	"PRIVATE DANCE SUITE",
	"SERVER SECURITY HUB",
	"BOILER UTILITY ROOM",
	"LIQUOR STORAGE CELLAR",
	"SMOKING TERRACE ALCOVE",
	"CHEM LAB BACKROOM",
	"FIGHT PIT DEN",
	"KARAOKE BOX SUITE",
	"IDOL DRESSING ROOM",
	"LOADING DOCK BAY",
	"SURVEILLANCE ROOM",
	"BLACK MARKET STASH",
]


static func build_side_room(
	room_id: int,
	side_dir: Vector3,
	portal_pos: Vector3,
	ceil_h: float,
	ground_grp: Node3D,
	wall_grp: Node3D,
	cover_grp: Node3D,
	tac_grp: Node3D,
	fx_grp: Node3D,
	prim_c: Color,
	sec_c: Color,
	mat_floor: Material,
	mat_wall: Material,
	mat_cover: Material,
	cover_pts: Array[Vector3],
	spawn_pts: Array[Vector3],
	loot_spots: Array[Vector3],
	prop_spots: Array[Vector3]
) -> Dictionary:
	var idx: int = posmod(room_id, ROOM_NAMES.size())
	var rw: float = 9.0
	var rd: float = 8.4
	var sign_x: float = signf(side_dir.x) if absf(side_dir.x) > 0.1 else 1.0
	var center: Vector3 = portal_pos + Vector3(sign_x * (rw * 0.5 + 0.55), 0.0, 0.0)

	OfficeArenaBuilder._add_box(ground_grp, "SideFloor_%d" % idx, Vector3(rw + 1.4, 1.0, rd + 0.6), center + Vector3(0.0, -0.5, 0.0), mat_floor)
	OfficeArenaBuilder._add_box(wall_grp, "SideCeil_%d" % idx, Vector3(rw + 1.4, 0.6, rd + 0.6), center + Vector3(0.0, ceil_h + 0.3, 0.0), mat_wall)

	# Outer back wall + North/South walls enclosing the side room
	OfficeArenaBuilder._add_box(wall_grp, "SideOuter_%d" % idx, Vector3(0.8, ceil_h, rd + 0.6), center + Vector3(sign_x * (rw * 0.5 + 0.3), ceil_h * 0.5, 0.0), mat_wall)
	OfficeArenaBuilder._add_box(wall_grp, "SideWallN_%d" % idx, Vector3(rw + 1.2, ceil_h, 0.7), center + Vector3(0.0, ceil_h * 0.5, -rd * 0.5), mat_wall)
	OfficeArenaBuilder._add_box(wall_grp, "SideWallS_%d" % idx, Vector3(rw + 1.2, ceil_h, 0.7), center + Vector3(0.0, ceil_h * 0.5, rd * 0.5), mat_wall)

	# Room Light + Sign
	var rl := OmniLight3D.new()
	rl.position = center + Vector3(0.0, ceil_h - 0.8, 0.0)
	rl.light_color = sec_c if idx % 2 == 0 else prim_c
	rl.light_energy = 1.85
	rl.omni_range = 11.0
	rl.set_meta("base_energy", 1.85)
	rl.add_to_group("club_beat_lights")
	fx_grp.add_child(rl)

	var sign_lbl := Label3D.new()
	sign_lbl.text = ROOM_NAMES[idx]
	sign_lbl.font_size = 34
	sign_lbl.outline_size = 7
	sign_lbl.modulate = sec_c if idx % 2 == 0 else prim_c
	sign_lbl.position = portal_pos + Vector3(sign_x * 0.35, 3.35, 0.0)
	sign_lbl.rotation.y = -PI * 0.5 * sign_x
	fx_grp.add_child(sign_lbl)

	# Room-specific cover & props
	match idx % 5:
		0: # Lounge / Waiting List / VIP / Karaoke / Dressing
			OfficeArenaBuilder._add_box(cover_grp, "SideDesk_%d" % idx, Vector3(1.1, 1.04, 3.4), center + Vector3(sign_x * 1.4, 0.52, 0.0), mat_cover)
			OfficeArenaBuilder._add_box(cover_grp, "SideSofa_%d" % idx, Vector3(2.8, 0.95, 0.9), center + Vector3(0.0, 0.475, -2.5), mat_cover)
		1: # Bathrooms / Utility / Kitchen / Lab
			OfficeArenaBuilder._add_box(wall_grp, "SideStall1_%d" % idx, Vector3(2.2, 2.2, 0.35), center + Vector3(sign_x * 1.6, 1.1, -1.6), mat_wall)
			OfficeArenaBuilder._add_box(wall_grp, "SideStall2_%d" % idx, Vector3(2.2, 2.2, 0.35), center + Vector3(sign_x * 1.6, 1.1, 1.6), mat_wall)
			OfficeArenaBuilder._add_box(cover_grp, "SideIsland_%d" % idx, Vector3(1.2, 1.0, 2.4), center + Vector3(-sign_x * 1.1, 0.5, 0.0), mat_cover)
		2: # Gun Room / Security / Vault / Surveillance
			OfficeArenaBuilder._add_box(tac_grp, "GunRack_%d" % idx, Vector3(1.0, 2.1, 3.8), center + Vector3(sign_x * 2.5, 1.05, 0.0), mat_wall)
			OfficeArenaBuilder._add_box(cover_grp, "TacTable_%d" % idx, Vector3(1.6, 0.98, 2.2), center + Vector3(-sign_x * 0.4, 0.49, 1.2), mat_cover)
		3: # Pachinko / Dance / Fight Pit
			OfficeArenaBuilder._add_box(cover_grp, "CabRow_%d" % idx, Vector3(1.1, 1.65, 3.8), center + Vector3(sign_x * 1.2, 0.825, 0.0), mat_wall)
			OfficeArenaBuilder._add_box(cover_grp, "Bench_%d" % idx, Vector3(2.4, 0.95, 0.9), center + Vector3(-sign_x * 0.8, 0.475, -2.2), mat_cover)
		_: # Storage / Dock / Backroom / Stash
			OfficeArenaBuilder._add_box(cover_grp, "CargoA_%d" % idx, Vector3(1.8, 1.2, 1.8), center + Vector3(sign_x * 1.5, 0.6, -1.7), mat_cover)
			OfficeArenaBuilder._add_box(cover_grp, "CargoB_%d" % idx, Vector3(1.8, 1.2, 1.8), center + Vector3(sign_x * 1.5, 0.6, 1.7), mat_cover)

	cover_pts.append(center + Vector3(-sign_x * 1.4, 0.0, 0.0))
	cover_pts.append(center + Vector3(sign_x * 0.2, 0.0, -2.0))
	spawn_pts.append(center + Vector3(sign_x * 1.8, 0.15, -2.0))
	spawn_pts.append(center + Vector3(sign_x * 1.8, 0.15, 2.0))
	loot_spots.append(center + Vector3(sign_x * 2.4, 0.25, 0.0))
	prop_spots.append(center + Vector3(-sign_x * 1.5, 0.0, 2.2))

	# Smoky side-room haze (3 colored smoke emitters per attached room)
	var room_smoke_zs: Array[float] = [-2.0, 0.0, 2.0]
	for rsi in range(room_smoke_zs.size()):
		var rcol: Color = (prim_c if rsi % 2 == 0 else sec_c).lerp(Color.WHITE, 0.35)
		var rsm: CPUParticles3D = NightclubArenaBuilder.create_smoke_emitter(
			"RoomSmoke_%d_%d" % [idx, rsi],
			center + Vector3(0.0, 0.30, room_smoke_zs[rsi]),
			rcol,
			idx * 3 + rsi,
			3.6,
			18
		)
		fx_grp.add_child(rsm)

	return {
		"name": ROOM_NAMES[idx],
		"center": center,
		"min_x": center.x - rw * 0.5,
		"max_x": center.x + rw * 0.5,
	}
