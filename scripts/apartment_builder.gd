class_name ApartmentBuilder
extends RefCounted
## Builds Rina's cramped, grimy rundown shared apartment hub above THE AMBROSIA.

static func build_rundown_apartment(parent: Node3D, origin: Vector3 = Vector3(0.0, 0.0, 56.0)) -> Dictionary:
	for c in parent.get_children().duplicate():
		parent.remove_child(c)
		c.queue_free()

	var root := Node3D.new()
	root.name = "RinaRundownApartment"
	root.position = origin
	parent.add_child(root)

	var grime_floor := StandardMaterial3D.new()
	grime_floor.albedo_color = Color(0.24, 0.20, 0.17)
	grime_floor.roughness = 0.88

	var peeling_wall := StandardMaterial3D.new()
	peeling_wall.albedo_color = Color(0.32, 0.30, 0.27)
	peeling_wall.roughness = 0.92

	var stained_mat := StandardMaterial3D.new()
	stained_mat.albedo_color = Color(0.42, 0.38, 0.31)
	stained_mat.roughness = 0.95

	var rust_mat := StandardMaterial3D.new()
	rust_mat.albedo_color = Color(0.28, 0.16, 0.12)
	rust_mat.metallic = 0.55
	rust_mat.roughness = 0.72

	var w: float = 12.0
	var d: float = 10.0
	var h: float = 3.2

	# Shell: Floor, Ceiling, 4 Peeling Walls
	OfficeArenaBuilder._add_box(root, "AptFloor", Vector3(w, 0.6, d), Vector3(0.0, -0.3, 0.0), grime_floor)
	OfficeArenaBuilder._add_box(root, "AptCeiling", Vector3(w, 0.4, d), Vector3(0.0, h + 0.2, 0.0), peeling_wall)
	OfficeArenaBuilder._add_box(root, "AptWall_N", Vector3(w, h, 0.5), Vector3(0.0, h * 0.5, -d * 0.5), peeling_wall)
	OfficeArenaBuilder._add_box(root, "AptWall_S", Vector3(w, h, 0.5), Vector3(0.0, h * 0.5, d * 0.5), peeling_wall)
	OfficeArenaBuilder._add_box(root, "AptWall_W", Vector3(0.5, h, d), Vector3(-w * 0.5, h * 0.5, 0.0), peeling_wall)
	OfficeArenaBuilder._add_box(root, "AptWall_E", Vector3(0.5, h, d), Vector3(w * 0.5, h * 0.5, 0.0), peeling_wall)

	# Flickering Buzzing Fluorescent Ceiling Tube
	var tube := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(2.2, 0.08, 0.18)
	tube.mesh = tm
	tube.position = Vector3(-0.6, h - 0.08, 0.4)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.86, 0.94, 0.80)
	tmat.emission_enabled = true
	tmat.emission = Color(0.82, 0.95, 0.76)
	tmat.emission_energy_multiplier = 2.0
	tube.material_override = tmat
	root.add_child(tube)

	var flick := OmniLight3D.new()
	flick.name = "AptFlickerLight"
	flick.position = Vector3(-0.6, h - 0.35, 0.4)
	flick.light_color = Color(0.86, 0.94, 0.78)
	flick.light_energy = 1.65
	flick.omni_range = 12.0
	flick.set_meta("base_energy", 1.65)
	flick.add_to_group("apartment_flicker_lights")
	root.add_child(flick)

	# Stained Floor Mattress + Crooked Pillow (no bedframe)
	OfficeArenaBuilder._add_box(root, "FloorMattress", Vector3(2.1, 0.22, 1.35), Vector3(-3.8, 0.11, 2.4), stained_mat)
	OfficeArenaBuilder._add_box(root, "CrookedPillow", Vector3(0.45, 0.10, 0.65), Vector3(-4.5, 0.26, 2.3), peeling_wall)

	# Leaky Kitchenette Counter + Water Puddle + Trash Bags
	OfficeArenaBuilder._add_box(root, "KitchenCounter", Vector3(3.2, 0.92, 0.85), Vector3(3.8, 0.46, 3.6), rust_mat)
	OfficeArenaBuilder._add_box(root, "TrashBag_1", Vector3(0.55, 0.48, 0.55), Vector3(2.0, 0.24, 3.9), grime_floor)
	OfficeArenaBuilder._add_box(root, "TrashBag_2", Vector3(0.48, 0.42, 0.48), Vector3(2.6, 0.21, 4.1), grime_floor)
	OfficeArenaBuilder._add_box(root, "OverturnedTable", Vector3(1.1, 0.12, 0.85), Vector3(2.5, 0.42, -0.4), rust_mat)

	# Boarded-up Smoggy Window on West Wall
	for bi in range(3):
		OfficeArenaBuilder._add_box(root, "WindowBoard_%d" % bi, Vector3(0.14, 0.22, 2.2), Vector3(-w * 0.5 + 0.32, 1.35 + float(bi) * 0.38, -0.6), stained_mat)

	# Milk-Crate Desk + Producer Laptop + Missing Roommates Note
	OfficeArenaBuilder._add_box(root, "CrateDesk", Vector3(1.4, 0.68, 0.75), Vector3(-4.2, 0.34, -2.0), rust_mat)
	var laptop := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.42, 0.28, 0.04)
	laptop.mesh = lm
	laptop.position = Vector3(-4.2, 0.82, -2.1)
	laptop.rotation = Vector3(-0.22, 0.35, 0.0)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.15, 0.85, 0.95)
	lmat.emission_enabled = true
	lmat.emission = Color(0.15, 0.85, 0.95)
	lmat.emission_energy_multiplier = 2.4
	laptop.material_override = lmat
	root.add_child(laptop)

	var note := Label3D.new()
	note.name = "MissingCrewNote"
	note.text = "THEY'RE ALL GONE...\nTRACE LEADS TO THE AMBROSIA"
	note.font_size = 28
	note.outline_size = 6
	note.modulate = Color(1.0, 0.48, 0.38)
	note.position = Vector3(-4.2, 1.55, -2.2)
	note.rotation.y = PI * 0.35
	root.add_child(note)

	# Scattered empty/tipped bottles (bottle_1 & bottle_2 from throwables.json) + apartment stool
	var apt_bottles: Array[Dictionary] = ObjectRegistry.get_throwables("apartment", "bottle")
	var apt_bottle_spots: Array[Dictionary] = [
		{"pos": Vector3(-2.4, 0.0, 2.2), "tipped": true, "yaw": 0.4},
		{"pos": Vector3(-2.6, 0.0, 2.7), "tipped": false, "yaw": 1.1},
		{"pos": Vector3(-3.3, 0.0, -1.3), "tipped": true, "yaw": 2.3},
		{"pos": Vector3(2.1, 0.0, -0.2), "tipped": true, "yaw": 0.9},
		{"pos": Vector3(3.1, 0.92, 3.5), "tipped": false, "yaw": 1.8},
		{"pos": Vector3(1.5, 0.0, 3.3), "tipped": true, "yaw": 2.7},
	]
	for i in range(apt_bottle_spots.size()):
		var ab: Dictionary = apt_bottle_spots[i]
		if not apt_bottles.is_empty():
			ThrowableProp.spawn_from_def(root, apt_bottles[i % apt_bottles.size()], origin + (ab["pos"] as Vector3), bool(ab["tipped"]), float(ab["yaw"]))
		else:
			ThrowableProp.spawn_throwable_bottle(root, origin + (ab["pos"] as Vector3), i, bool(ab["tipped"]), float(ab["yaw"]))

	var stool_def: Dictionary = ObjectRegistry.get_furniture_by_id("velvet_bar_stool")
	if not stool_def.is_empty():
		FurnitureProp.spawn_from_def(root, stool_def, origin + Vector3(-3.5, 0.0, -1.4), 0.3)

	# Producer NPC in the apartment (talk with [E] to start the descent into THE AMBROSIA)
	var prod_pos := Vector3(-1.6, 0.0, -2.6)
	var prod_scene := load("res://assets/characters/Quaternius_Mannequin.glb") as PackedScene
	if prod_scene != null:
		var prod := prod_scene.instantiate() as Node3D
		prod.name = "ProducerNPC"
		prod.position = prod_pos
		prod.rotation.y = 0.28
		var prod_mat := StandardMaterial3D.new()
		prod_mat.albedo_color = Color(0.18, 0.34, 0.42)
		prod_mat.roughness = 0.65
		for ch in prod.find_children("", "MeshInstance3D", true, false):
			(ch as MeshInstance3D).material_override = prod_mat
		var ap := prod.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.has_animation("Idle"):
			ap.play("Idle")
		root.add_child(prod)

	var prod_lbl := Label3D.new()
	prod_lbl.name = "ProducerPromptSign"
	prod_lbl.text = "🎙 [E] PRODUCER — \"READY FOR THE AMBROSIA?\""
	prod_lbl.font_size = 34
	prod_lbl.outline_size = 8
	prod_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prod_lbl.no_depth_test = true
	prod_lbl.modulate = Color(0.38, 0.96, 1.0)
	prod_lbl.position = prod_pos + Vector3(0.0, 2.25, 0.0)
	root.add_child(prod_lbl)

	# Rusted Freight Elevator Hatch into THE AMBROSIA
	OfficeArenaBuilder._add_box(root, "AptElevFrame_L", Vector3(0.38, 2.7, 0.55), Vector3(-1.35, 1.35, -d * 0.5 + 0.45), rust_mat)
	OfficeArenaBuilder._add_box(root, "AptElevFrame_R", Vector3(0.38, 2.7, 0.55), Vector3(1.35, 1.35, -d * 0.5 + 0.45), rust_mat)
	OfficeArenaBuilder._add_box(root, "AptElevDoor", Vector3(2.3, 2.5, 0.16), Vector3(0.0, 1.25, -d * 0.5 + 0.35), rust_mat)

	var elev_lbl := Label3D.new()
	elev_lbl.name = "AptElevatorSign"
	elev_lbl.text = "FREIGHT ACCESS — TALK TO PRODUCER FIRST"
	elev_lbl.font_size = 30
	elev_lbl.outline_size = 7
	elev_lbl.modulate = Color(0.75, 0.80, 0.85)
	elev_lbl.position = Vector3(0.0, 2.55, -d * 0.5 + 0.65)
	root.add_child(elev_lbl)

	var elev_l := OmniLight3D.new()
	elev_l.position = Vector3(0.0, 2.2, -d * 0.5 + 1.1)
	elev_l.light_color = Color(0.25, 0.88, 1.0)
	elev_l.light_energy = 1.8
	elev_l.omni_range = 6.5
	root.add_child(elev_l)

	return {
		"root": root,
		"spawn_pos": origin + Vector3(0.0, 0.08, 2.4),
		"elevator_door_pos": origin + Vector3(0.0, 0.0, -d * 0.5 + 0.8),
		"producer_pos": origin + prod_pos,
	}
