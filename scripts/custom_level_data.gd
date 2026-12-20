class_name CustomLevelData
extends RefCounted
## Portal 2-style voxel + door-stitched room level schema, JSON persistence,
## validation, and 3D scene compiler for THE AMBROSIA Level Editor & Campaign.

const LEVELS_DIR: String = "res://levels"
const ROOMS_DIR: String = "res://levels/rooms"
const LIBRARY_DIR: String = "res://levels/library"
const CELL_SIZE: float = 2.0
const LAYER_HEIGHT: float = 1.5
const MICRO_GRID_DIV: int = 16
const PICK_FACE_LAYER: int = 1 << 20
const PICK_ENTITY_LAYER: int = 1 << 21

const STAMP_DEFAULT_SIZES: Dictionary = {
	"low_cover": Vector3(2.2, 1.02, 0.72),
	"wall_block": Vector3(2.0, 3.0, 0.40),
	"pillar": Vector3(0.95, 4.5, 0.95),
	"destructible_wall": Vector3(2.2, 2.6, 0.35),
	"stairs": Vector3(2.0, 1.5, 2.0),
	"stage_riser": Vector3(2.0, 1.5, 2.0),
}


static func get_default_stamp_size(kind: String) -> Vector3:
	return STAMP_DEFAULT_SIZES.get(kind, Vector3(2.0, 1.5, 2.0)) as Vector3

const MIN_CELL := Vector3i(-48, -16, -48)
const MAX_CELL := Vector3i(48, 40, 48)

const CARDINALS: Array[Vector3i] = [
	Vector3i(1, 0, 0),
	Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0),
	Vector3i(0, -1, 0),
	Vector3i(0, 0, 1),
	Vector3i(0, 0, -1),
]

const HORIZ_DIRS: Array[Vector3i] = [
	Vector3i(0, 0, -1),
	Vector3i(1, 0, 0),
	Vector3i(0, 0, 1),
	Vector3i(-1, 0, 0),
]


static func voxel_key(v: Vector3i) -> String:
	return "%d,%d,%d" % [v.x, v.y, v.z]


static func parse_voxel_key(k: String) -> Vector3i:
	var p: PackedStringArray = k.split(",")
	if p.size() < 3:
		return Vector3i.ZERO
	return Vector3i(int(p[0]), int(p[1]), int(p[2]))


static func face_key(v: Vector3i, n: Vector3i) -> String:
	return "%d,%d,%d|%d,%d,%d" % [v.x, v.y, v.z, n.x, n.y, n.z]


static func parse_vec3i(val: Variant, fallback: Vector3i = Vector3i.ZERO) -> Vector3i:
	if val is Vector3i:
		return val as Vector3i
	if val is Array:
		var a: Array = val as Array
		if a.size() >= 3:
			return Vector3i(int(a[0]), int(a[1]), int(a[2]))
	return fallback


static func vec3i_to_arr(v: Vector3i) -> Array[int]:
	return [v.x, v.y, v.z]


static func vec3_to_arr(v: Vector3) -> Array[float]:
	return [v.x, v.y, v.z]


static func arr_to_vec3(val: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	return ObjectRegistry.parse_vec3(val, fallback)


static func cell_to_world_center(c: Vector3i) -> Vector3:
	return Vector3((float(c.x) + 0.5) * CELL_SIZE, float(c.y) * LAYER_HEIGHT, (float(c.z) + 0.5) * CELL_SIZE)


static func _ensure_dirs() -> void:
	for d in [LEVELS_DIR, ROOMS_DIR, LIBRARY_DIR]:
		var abs_d: String = ProjectSettings.globalize_path(d)
		if not DirAccess.dir_exists_absolute(abs_d):
			DirAccess.make_dir_recursive_absolute(abs_d)


static func library_path(lib_id: String) -> String:
	var clean: String = lib_id.strip_edges().to_lower().replace(" ", "_")
	return "%s/%s.json" % [LIBRARY_DIR, clean]


static func level_path(level_num: int) -> String:
	return "%s/level_%d.json" % [LEVELS_DIR, maxi(level_num, 1)]


static func room_path(room_id: String) -> String:
	var clean: String = room_id.strip_edges().to_lower().replace(" ", "_")
	return "%s/%s.json" % [ROOMS_DIR, clean]


static func has_custom_level(level_num: int) -> bool:
	return FileAccess.file_exists(level_path(level_num))


static func create_default_level(level_num: int = 1, name_str: String = "") -> Dictionary:
	var voxels: Array[String] = []
	for y in range(0, 3):
		for z in range(-6, 6):
			for x in range(-6, 6):
				voxels.append(voxel_key(Vector3i(x, y, z)))
	return {
		"version": 1,
		"kind": "level",
		"level_num": maxi(level_num, 1),
		"rounds_count": 1,
		"name": name_str if name_str != "" else ("AMBROSIA B%dF (CUSTOM)" % maxi(level_num, 1)),
		"theme_id": (maxi(level_num, 1) - 1) % 5,
		"default_floor_mat": "dev_floor",
		"default_wall_mat": "dev_wall",
		"default_ceiling_mat": "dev_wall",
		"open_voxels": voxels,
		"face_materials": {},
		"doors": [],
		"stamps": [
			{"id": "stamp_cover_1", "kind": "low_cover", "pos": [-3.0, 0.0, 1.0], "yaw_deg": 0.0, "size": [2.2, 1.02, 0.72], "mat_id": "dev_cover"},
			{"id": "stamp_cover_2", "kind": "low_cover", "pos": [3.0, 0.0, 1.0], "yaw_deg": 0.0, "size": [2.2, 1.02, 0.72], "mat_id": "dev_cover"},
		],
		"entities": [
			{"id": "ent_spawn_p", "kind": "spawn_player", "pos": [0.0, 0.08, 9.0], "yaw_deg": 0.0, "scale": 1.0},
			{"id": "ent_alarm", "kind": "alarm", "pos": [4.5, 0.0, 7.5], "yaw_deg": 0.0, "scale": 1.0},
			{"id": "ent_elev", "kind": "elevator", "pos": [0.0, 0.0, 11.4], "yaw_deg": 0.0, "scale": 1.0},
			{"id": "ent_enemy_1", "kind": "spawn_enemy", "pos": [-5.0, 0.1, -6.0], "yaw_deg": 0.0, "scale": 1.0, "archetype": "auto"},
			{"id": "ent_enemy_2", "kind": "spawn_enemy", "pos": [5.0, 0.1, -6.0], "yaw_deg": 0.0, "scale": 1.0, "archetype": "auto"},
			{"id": "ent_light_1", "kind": "light", "pos": [0.0, 3.8, 0.0], "yaw_deg": 0.0, "scale": 1.0, "color": [0.95, 0.25, 0.85], "energy": 3.2, "range": 18.0},
			{"id": "ent_light_2", "kind": "light", "pos": [0.0, 3.8, -6.0], "yaw_deg": 0.0, "scale": 1.0, "color": [0.15, 0.88, 1.0], "energy": 2.8, "range": 16.0},
			{"id": "ent_smoke_1", "kind": "smoke", "pos": [-4.0, 0.35, -2.0], "yaw_deg": 0.0, "scale": 1.0, "color": [0.95, 0.22, 0.85]},
			{"id": "ent_smoke_2", "kind": "smoke", "pos": [4.0, 0.35, -2.0], "yaw_deg": 0.0, "scale": 1.0, "color": [0.15, 0.88, 1.0]},
		],
	}


static func create_default_room(room_id: String, name_str: String, w_cells: int = 5, d_cells: int = 5, h_layers: int = 3) -> Dictionary:
	var cw: int = clampi(w_cells, 3, 12)
	var cd: int = clampi(d_cells, 3, 12)
	var ch: int = clampi(h_layers, 2, 5)
	var min_x: int = -int(cw / 2)
	var max_x: int = min_x + cw - 1
	var min_z: int = -(cd - 1)
	var max_z: int = 0
	var voxels: Array[String] = []
	for y in range(0, ch):
		for z in range(min_z, max_z + 1):
			for x in range(min_x, max_x + 1):
				voxels.append(voxel_key(Vector3i(x, y, z)))
	return {
		"version": 1,
		"kind": "room",
		"room_id": room_id.strip_edges().to_lower().replace(" ", "_"),
		"name": name_str if name_str != "" else room_id.to_upper(),
		"theme_id": 0,
		"default_floor_mat": "dev_floor",
		"default_wall_mat": "dev_wall",
		"default_ceiling_mat": "dev_wall",
		"open_voxels": voxels,
		"face_materials": {},
		"entry_door": {"cell": [0, 0, max_z], "normal": [0, 0, 1], "door_style": "club_neon_door"},
		"doors": [],
		"stamps": [],
		"entities": [
			{"id": "room_light_1", "kind": "light", "pos": [1.0, float(ch) * LAYER_HEIGHT - 0.5, -float(cd) * 0.5 * CELL_SIZE + 1.0], "yaw_deg": 0.0, "scale": 1.0, "color": [0.22, 0.88, 1.0], "energy": 2.4, "range": 14.0},
			{"id": "room_enemy_1", "kind": "spawn_enemy", "pos": [1.0, 0.1, -float(cd - 2) * CELL_SIZE], "yaw_deg": 0.0, "scale": 1.0, "archetype": "auto"},
		],
	}


static func ensure_starter_rooms() -> void:
	_ensure_dirs()
	if not list_saved_rooms().is_empty():
		return
	var r1: Dictionary = create_default_room("vip_lounge_room", "VIP LOUNGE ROOM", 5, 5, 3)
	r1["default_floor_mat"] = "neon_velvet"
	r1["default_wall_mat"] = "gold_marble"
	(r1["stamps"] as Array).append({"id": "vip_cov_1", "kind": "low_cover", "pos": [1.0, 0.0, -3.5], "yaw_deg": 0.0, "mat_id": "dev_cover"})
	(r1["entities"] as Array).append({"id": "vip_couch", "kind": "furniture", "asset_id": "vip_lounge_couch", "pos": [-2.2, 0.0, -5.0], "yaw_deg": 90.0, "scale": 1.0})
	(r1["entities"] as Array).append({"id": "vip_table", "kind": "furniture", "asset_id": "cocktail_glass_table", "pos": [1.0, 0.0, -5.0], "yaw_deg": 0.0, "scale": 1.0})
	(r1["entities"] as Array).append({"id": "vip_smoke", "kind": "smoke", "pos": [1.0, 0.35, -3.5], "yaw_deg": 0.0, "scale": 1.0, "color": [1.0, 0.28, 0.72]})
	save_room(r1, "vip_lounge_room")

	var r2: Dictionary = create_default_room("security_armory_room", "SECURITY ARMORY", 4, 5, 3)
	r2["default_floor_mat"] = "dark_steel"
	r2["default_wall_mat"] = "club_concrete"
	(r2["stamps"] as Array).append({"id": "arm_cov", "kind": "destructible_wall", "pos": [1.0, 0.0, -3.0], "yaw_deg": 0.0, "mat_id": "dev_cover"})
	(r2["entities"] as Array).append({"id": "arm_med", "kind": "medkit", "pos": [2.2, 0.25, -6.5], "yaw_deg": 0.0, "scale": 1.0})
	(r2["entities"] as Array).append({"id": "arm_arm", "kind": "armor", "pos": [-0.5, 0.25, -6.5], "yaw_deg": 0.0, "scale": 1.0})
	save_room(r2, "security_armory_room")

	var r3: Dictionary = create_default_room("backstage_storage_room", "BACKSTAGE STORAGE", 5, 4, 3)
	r3["default_floor_mat"] = "club_concrete"
	r3["default_wall_mat"] = "dev_wall"
	(r3["entities"] as Array).append({"id": "bs_spk", "kind": "prop", "asset_id": "speaker_stack", "pos": [-2.5, 0.0, -4.5], "yaw_deg": 25.0, "scale": 1.0})
	(r3["entities"] as Array).append({"id": "bs_bot", "kind": "throwable", "asset_id": "bottle_neon_vodka", "pos": [1.5, 0.3, -3.5], "yaw_deg": 0.0, "scale": 1.0})
	save_room(r3, "backstage_storage_room")


static func save_level(data: Dictionary, level_num: int) -> bool:
	_ensure_dirs()
	var copy: Dictionary = data.duplicate(true)
	copy["kind"] = "level"
	copy["level_num"] = maxi(level_num, 1)
	var f: FileAccess = FileAccess.open(level_path(level_num), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(copy, "\t"))
	f.close()
	return true


static func load_level(level_num: int) -> Dictionary:
	var p: String = level_path(level_num)
	if not FileAccess.file_exists(p):
		return {}
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}


static func list_saved_levels() -> Array[int]:
	_ensure_dirs()
	var out: Array[int] = []
	var da := DirAccess.open(LEVELS_DIR)
	if da == null:
		return out
	for fn in da.get_files():
		if fn.begins_with("level_") and fn.ends_with(".json"):
			var num_str: String = fn.trim_prefix("level_").trim_suffix(".json")
			if num_str.is_valid_int():
				out.append(int(num_str))
	out.sort()
	return out


static func delete_level(level_num: int) -> bool:
	var abs_p: String = ProjectSettings.globalize_path(level_path(level_num))
	if FileAccess.file_exists(abs_p):
		return DirAccess.remove_absolute(abs_p) == OK
	return false


static func sync_campaign_levels_into_library() -> void:
	_ensure_dirs()
	var existing_slots: Dictionary = {}
	var da := DirAccess.open(LIBRARY_DIR)
	if da != null:
		for fn in da.get_files():
			if fn.ends_with(".json"):
				var f := FileAccess.open(LIBRARY_DIR + "/" + fn, FileAccess.READ)
				if f != null:
					var parsed: Variant = JSON.parse_string(f.get_as_text())
					f.close()
					if parsed is Dictionary:
						var slot: int = int((parsed as Dictionary).get("campaign_slot", 0))
						if slot > 0:
							existing_slots[slot] = fn.trim_suffix(".json")
	for lvl_n in list_saved_levels():
		if not existing_slots.has(lvl_n):
			var d: Dictionary = load_level(lvl_n)
			if not d.is_empty():
				var lib_id: String = "campaign_level_%d" % lvl_n
				d["library_id"] = lib_id
				d["campaign_slot"] = lvl_n
				if str(d.get("name", "")) == "":
					d["name"] = "FLOOR B%dF (CAMPAIGN)" % lvl_n
				var wf := FileAccess.open(library_path(lib_id), FileAccess.WRITE)
				if wf != null:
					wf.store_string(JSON.stringify(d, "\t"))
					wf.close()


static func list_library_levels() -> Array[Dictionary]:
	sync_campaign_levels_into_library()
	var out: Array[Dictionary] = []
	var da := DirAccess.open(LIBRARY_DIR)
	if da == null:
		return out
	var files: PackedStringArray = da.get_files()
	files.sort()
	for fn in files:
		if not fn.ends_with(".json"):
			continue
		var lid: String = fn.trim_suffix(".json")
		var d: Dictionary = load_library_level(lid)
		if d.is_empty():
			continue
		out.append({
			"id": lid,
			"name": str(d.get("name", lid.to_upper())),
			"theme_id": int(d.get("theme_id", 0)),
			"campaign_slot": int(d.get("campaign_slot", 0)),
			"voxel_count": (d.get("open_voxels", []) as Array).size(),
			"door_count": (d.get("doors", []) as Array).size(),
			"entity_count": (d.get("entities", []) as Array).size(),
			"path": library_path(lid),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a["campaign_slot"])
		var sb: int = int(b["campaign_slot"])
		if sa > 0 and sb > 0:
			return sa < sb
		if sa > 0:
			return true
		if sb > 0:
			return false
		return str(a["name"]).naturalnocasecmp_to(str(b["name"])) < 0
	)
	return out


static func create_library_level(name_str: String = "Untitled Club") -> Dictionary:
	_ensure_dirs()
	var clean_name: String = name_str.strip_edges()
	if clean_name == "":
		clean_name = "Untitled Club"
	var lid: String = "map_%d_%d" % [Time.get_ticks_usec() % 1000000, randi_range(100, 999)]
	var data: Dictionary = create_default_level(1, clean_name)
	data["library_id"] = lid
	data["campaign_slot"] = 0
	save_library_level(data, lid)
	return data


static func save_library_level(data: Dictionary, lib_id: String) -> bool:
	_ensure_dirs()
	var clean_id: String = lib_id.strip_edges().to_lower().replace(" ", "_")
	if clean_id == "":
		return false
	var copy: Dictionary = data.duplicate(true)
	copy["kind"] = "level"
	copy["library_id"] = clean_id
	var slot: int = int(copy.get("campaign_slot", 0))
	var wf: FileAccess = FileAccess.open(library_path(clean_id), FileAccess.WRITE)
	if wf == null:
		return false
	wf.store_string(JSON.stringify(copy, "\t"))
	wf.close()
	if slot > 0:
		save_level(copy, slot)
	return true


static func load_library_level(lib_id: String) -> Dictionary:
	var p: String = library_path(lib_id)
	if not FileAccess.file_exists(p):
		return {}
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}


static func rename_library_level(lib_id: String, new_name: String) -> bool:
	var d: Dictionary = load_library_level(lib_id)
	if d.is_empty():
		return false
	var clean: String = new_name.strip_edges()
	if clean == "":
		return false
	d["name"] = clean
	return save_library_level(d, lib_id)


static func duplicate_library_level(lib_id: String) -> String:
	var d: Dictionary = load_library_level(lib_id)
	if d.is_empty():
		return ""
	var new_id: String = "map_%d_%d" % [Time.get_ticks_usec() % 1000000, randi_range(100, 999)]
	d["library_id"] = new_id
	d["campaign_slot"] = 0
	d["name"] = "%s (Copy)" % str(d.get("name", lib_id))
	if save_library_level(d, new_id):
		return new_id
	return ""


static func delete_library_level(lib_id: String) -> bool:
	var d: Dictionary = load_library_level(lib_id)
	var slot: int = int(d.get("campaign_slot", 0))
	if slot > 0:
		delete_level(slot)
	var abs_p: String = ProjectSettings.globalize_path(library_path(lib_id))
	if FileAccess.file_exists(abs_p):
		return DirAccess.remove_absolute(abs_p) == OK
	return false


static func assign_library_level_to_campaign(lib_id: String, floor_num: int) -> bool:
	var slot: int = maxi(floor_num, 1)
	var target: Dictionary = load_library_level(lib_id)
	if target.is_empty():
		return false
	# Clear same campaign_slot from any other library entry
	var da := DirAccess.open(LIBRARY_DIR)
	if da != null:
		for fn in da.get_files():
			if fn.ends_with(".json"):
				var other_id: String = fn.trim_suffix(".json")
				if other_id == lib_id:
					continue
				var od: Dictionary = load_library_level(other_id)
				if not od.is_empty() and int(od.get("campaign_slot", 0)) == slot:
					od["campaign_slot"] = 0
					var wf_o := FileAccess.open(library_path(other_id), FileAccess.WRITE)
					if wf_o != null:
						wf_o.store_string(JSON.stringify(od, "\t"))
						wf_o.close()
	var old_slot: int = int(target.get("campaign_slot", 0))
	if old_slot > 0 and old_slot != slot:
		delete_level(old_slot)
	target["campaign_slot"] = slot
	target["level_num"] = slot
	return save_library_level(target, lib_id)


static func unassign_library_level_from_campaign(lib_id: String) -> bool:
	var d: Dictionary = load_library_level(lib_id)
	if d.is_empty():
		return false
	var old_slot: int = int(d.get("campaign_slot", 0))
	if old_slot > 0:
		delete_level(old_slot)
	d["campaign_slot"] = 0
	return save_library_level(d, lib_id)


static func save_room(data: Dictionary, room_id: String) -> bool:
	_ensure_dirs()
	var clean_id: String = room_id.strip_edges().to_lower().replace(" ", "_")
	if clean_id == "":
		return false
	var copy: Dictionary = data.duplicate(true)
	copy["kind"] = "room"
	copy["room_id"] = clean_id
	var f: FileAccess = FileAccess.open(room_path(clean_id), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(copy, "\t"))
	f.close()
	return true


static func load_room(room_id: String) -> Dictionary:
	var p: String = room_path(room_id)
	if not FileAccess.file_exists(p):
		return {}
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}


static func list_saved_rooms() -> Array[Dictionary]:
	_ensure_dirs()
	var out: Array[Dictionary] = []
	var da := DirAccess.open(ROOMS_DIR)
	if da == null:
		return out
	var files: PackedStringArray = da.get_files()
	files.sort()
	for fn in files:
		if fn.ends_with(".json"):
			var rid: String = fn.trim_suffix(".json")
			var rd: Dictionary = load_room(rid)
			out.append({"id": rid, "name": str(rd.get("name", rid.to_upper())), "path": room_path(rid)})
	return out


static func delete_room(room_id: String) -> bool:
	var abs_p: String = ProjectSettings.globalize_path(room_path(room_id))
	if FileAccess.file_exists(abs_p):
		return DirAccess.remove_absolute(abs_p) == OK
	return false


static func build_open_set(data: Dictionary) -> Dictionary:
	var open_set: Dictionary = {}
	var raw: Variant = data.get("open_voxels", [])
	if raw is Array:
		for k in (raw as Array):
			var v: Vector3i = parse_voxel_key(str(k))
			open_set[voxel_key(v)] = v
	return open_set


static func _write_open_set(data: Dictionary, open_set: Dictionary) -> void:
	var arr: Array[String] = []
	for k in open_set.keys():
		arr.append(str(k))
	arr.sort()
	data["open_voxels"] = arr


static func get_face_offset_steps(data: Dictionary, cell: Vector3i, norm: Vector3i) -> int:
	var offs: Variant = data.get("face_offsets", {})
	if offs is Dictionary:
		return int((offs as Dictionary).get(face_key(cell, norm), 0))
	return 0


static func get_face_offset_world(norm: Vector3i, steps: int) -> Vector3:
	if steps == 0:
		return Vector3.ZERO
	var axis_len: float = LAYER_HEIGHT if norm.y != 0 else CELL_SIZE
	return Vector3(norm) * ((float(steps) / float(MICRO_GRID_DIV)) * axis_len)


static func micro_extrude_faces(data: Dictionary, faces: Array[Dictionary], pull_outward: bool, step_count: int = 1) -> Dictionary:
	if not data.has("face_offsets") or not (data["face_offsets"] is Dictionary):
		data["face_offsets"] = {}
	var face_offs: Dictionary = data["face_offsets"] as Dictionary
	var face_ramps: Variant = data.get("face_ramps", {})
	var open_set: Dictionary = build_open_set(data)
	var changed: bool = false
	var vox_changed: bool = false
	var next_faces: Array[Dictionary] = []
	var seen_next := {}
	var last_steps: int = 0

	for f in faces:
		var cell: Vector3i = f.get("cell", Vector3i.ZERO) as Vector3i
		var norm: Vector3i = f.get("normal", Vector3i.ZERO) as Vector3i
		var fk: String = face_key(cell, norm)
		if face_ramps is Dictionary:
			(face_ramps as Dictionary).erase(fk)
		var cur: int = int(face_offs.get(fk, 0))
		var nxt: int = cur + (step_count if pull_outward else -step_count)
		var out_cell: Vector3i = cell

		if nxt >= MICRO_GRID_DIV:
			var adj: Vector3i = cell + norm
			var adj_in_bounds: bool = (adj.x >= MIN_CELL.x and adj.x <= MAX_CELL.x and adj.y >= MIN_CELL.y and adj.y <= MAX_CELL.y and adj.z >= MIN_CELL.z and adj.z <= MAX_CELL.z)
			if adj_in_bounds and not open_set.has(voxel_key(adj)):
				open_set[voxel_key(adj)] = adj
				vox_changed = true
				face_offs.erase(fk)
				var rem_out: int = nxt - MICRO_GRID_DIV
				out_cell = adj
				if rem_out != 0 and not open_set.has(voxel_key(out_cell + norm)):
					face_offs[face_key(out_cell, norm)] = rem_out
				changed = true
				last_steps = rem_out if not open_set.has(voxel_key(out_cell + norm)) else 0
			else:
				var clamped_hi: int = MICRO_GRID_DIV - 1
				if cur != clamped_hi:
					face_offs[fk] = clamped_hi
					changed = true
				last_steps = int(face_offs.get(fk, clamped_hi))
		elif nxt <= -MICRO_GRID_DIV:
			if open_set.size() > 1 and open_set.has(voxel_key(cell)):
				open_set.erase(voxel_key(cell))
				vox_changed = true
				for cn in CARDINALS:
					var cfk: String = face_key(cell, cn)
					face_offs.erase(cfk)
					if face_ramps is Dictionary:
						(face_ramps as Dictionary).erase(cfk)
				var rem_in: int = nxt + MICRO_GRID_DIV
				out_cell = cell - norm
				if rem_in != 0 and open_set.has(voxel_key(out_cell)):
					face_offs[face_key(out_cell, norm)] = rem_in
				changed = true
				last_steps = rem_in if open_set.has(voxel_key(out_cell)) else 0
			else:
				var clamped_lo: int = -(MICRO_GRID_DIV - 1)
				if cur != clamped_lo:
					face_offs[fk] = clamped_lo
					changed = true
				last_steps = int(face_offs.get(fk, clamped_lo))
		else:
			if nxt == 0:
				if face_offs.has(fk):
					face_offs.erase(fk)
					changed = true
			else:
				face_offs[fk] = nxt
				changed = true
			last_steps = nxt

		var nfk: String = face_key(out_cell, norm)
		if not seen_next.has(nfk):
			seen_next[nfk] = true
			next_faces.append({"cell": out_cell, "normal": norm})

	var valid_next: Array[Dictionary] = []
	for nf in next_faces:
		var nc: Vector3i = nf["cell"] as Vector3i
		var nn: Vector3i = nf["normal"] as Vector3i
		if open_set.has(voxel_key(nc)) and not open_set.has(voxel_key(nc + nn)):
			valid_next.append(nf)
		else:
			face_offs.erase(face_key(nc, nn))

	if vox_changed:
		_write_open_set(data, open_set)
	return {"changed": changed, "next_faces": valid_next, "steps": last_steps}


static func extrude_faces(data: Dictionary, faces: Array[Dictionary], pull_outward: bool) -> bool:
	var open_set: Dictionary = build_open_set(data)
	var face_offs: Variant = data.get("face_offsets", {})
	var face_ramps: Variant = data.get("face_ramps", {})
	var changed: bool = false
	if pull_outward:
		for f in faces:
			var cell: Vector3i = f.get("cell", Vector3i.ZERO) as Vector3i
			var norm: Vector3i = f.get("normal", Vector3i.ZERO) as Vector3i
			var fk: String = face_key(cell, norm)
			if face_offs is Dictionary:
				(face_offs as Dictionary).erase(fk)
			if face_ramps is Dictionary:
				(face_ramps as Dictionary).erase(fk)
			var nxt: Vector3i = cell + norm
			if nxt.x < MIN_CELL.x or nxt.x > MAX_CELL.x or nxt.y < MIN_CELL.y or nxt.y > MAX_CELL.y or nxt.z < MIN_CELL.z or nxt.z > MAX_CELL.z:
				continue
			var nk: String = voxel_key(nxt)
			if not open_set.has(nk):
				open_set[nk] = nxt
				changed = true
	else:
		var to_remove: Dictionary = {}
		for f in faces:
			var cell: Vector3i = f.get("cell", Vector3i.ZERO) as Vector3i
			var norm: Vector3i = f.get("normal", Vector3i.ZERO) as Vector3i
			var fk: String = face_key(cell, norm)
			if face_offs is Dictionary:
				(face_offs as Dictionary).erase(fk)
			if face_ramps is Dictionary:
				(face_ramps as Dictionary).erase(fk)
			var ck: String = voxel_key(cell)
			if open_set.has(ck):
				to_remove[ck] = true
		if open_set.size() - to_remove.size() >= 1 and not to_remove.is_empty():
			for rk in to_remove.keys():
				open_set.erase(rk)
				changed = true
	if changed:
		_write_open_set(data, open_set)
	return changed


static func paint_faces(data: Dictionary, faces: Array[Dictionary], mat_id: String) -> void:
	if not data.has("face_materials") or not (data["face_materials"] is Dictionary):
		data["face_materials"] = {}
	var fm: Dictionary = data["face_materials"] as Dictionary
	for f in faces:
		var cell: Vector3i = f.get("cell", Vector3i.ZERO) as Vector3i
		var norm: Vector3i = f.get("normal", Vector3i.ZERO) as Vector3i
		fm[face_key(cell, norm)] = mat_id


static func get_face_ramp(data: Dictionary, cell: Vector3i, norm: Vector3i) -> Dictionary:
	if norm != Vector3i(0, -1, 0):
		return {}
	var raw: Variant = data.get("face_ramps", {})
	if raw is Dictionary:
		var val: Variant = (raw as Dictionary).get(face_key(cell, norm), {})
		if val is Dictionary:
			return val as Dictionary
	return {}


static func _dir_label(d: Vector3i) -> String:
	if d.x > 0:
		return "+X East"
	if d.x < 0:
		return "-X West"
	if d.z > 0:
		return "+Z South"
	return "-Z North"


static func _find_column_floor_y(data: Dictionary, open_set: Dictionary, cx: int, cz: int, ref_y: float) -> Dictionary:
	var best_y: float = 0.0
	var best_cell := Vector3i.ZERO
	var best_diff: float = 99999.0
	var found: bool = false
	for cy in range(MIN_CELL.y, MAX_CELL.y + 1):
		var c := Vector3i(cx, cy, cz)
		if open_set.has(voxel_key(c)) and not open_set.has(voxel_key(c + Vector3i(0, -1, 0))):
			var off_s: int = get_face_offset_steps(data, c, Vector3i(0, -1, 0))
			var fy: float = float(cy) * LAYER_HEIGHT + get_face_offset_world(Vector3i(0, -1, 0), off_s).y
			var diff: float = absf(fy - ref_y)
			if not found or diff < best_diff:
				found = true
				best_diff = diff
				best_y = fy
				best_cell = c
	return {"found": found, "y": best_y, "cell": best_cell}


static func detect_floor_height_neighbors(data: Dictionary, faces: Array[Dictionary]) -> Array[Dictionary]:
	var floor_faces: Array[Dictionary] = []
	for f in faces:
		if (f.get("normal", Vector3i.ZERO) as Vector3i) == Vector3i(0, -1, 0):
			floor_faces.append(f)
	if floor_faces.is_empty():
		return []
	var open_set: Dictionary = build_open_set(data)
	var sel_cols := {}
	var sum_y: float = 0.0
	for ff in floor_faces:
		var c: Vector3i = ff["cell"] as Vector3i
		sel_cols["%d,%d" % [c.x, c.z]] = true
		var off_s: int = get_face_offset_steps(data, c, Vector3i(0, -1, 0))
		sum_y += float(c.y) * LAYER_HEIGHT + get_face_offset_world(Vector3i(0, -1, 0), off_s).y
	var sel_y: float = sum_y / float(floor_faces.size())

	var out: Array[Dictionary] = []
	var seen_dirs := {}
	var dirs: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for ff in floor_faces:
		var c: Vector3i = ff["cell"] as Vector3i
		for d in dirs:
			var nx: int = c.x + d.x
			var nz: int = c.z + d.z
			if sel_cols.has("%d,%d" % [nx, nz]):
				continue
			var nb: Dictionary = _find_column_floor_y(data, open_set, nx, nz, sel_y)
			if not bool(nb.get("found", false)):
				continue
			var ny: float = float(nb["y"])
			var diff: float = absf(ny - sel_y)
			if diff <= 0.02 or diff > LAYER_HEIGHT * 2.0 + 0.05:
				continue
			var ramp_dir: Vector3i = -d if ny < sel_y else d
			var low_y: float = minf(ny, sel_y)
			var high_y: float = maxf(ny, sel_y)
			var dkey: String = "%d,%d" % [ramp_dir.x, ramp_dir.z]
			if not seen_dirs.has(dkey):
				seen_dirs[dkey] = true
				out.append({
					"dir": ramp_dir,
					"low_y": low_y,
					"high_y": high_y,
					"label": "Up " + _dir_label(ramp_dir),
				})
	return out


static func set_faces_as_ramp(data: Dictionary, faces: Array[Dictionary], ramp_dir: Vector3i, low_y: float, high_y: float) -> bool:
	var floor_faces: Array[Dictionary] = []
	for f in faces:
		if (f.get("normal", Vector3i.ZERO) as Vector3i) == Vector3i(0, -1, 0):
			floor_faces.append(f)
	if floor_faces.is_empty() or (ramp_dir.x == 0 and ramp_dir.z == 0):
		return false
	if not data.has("face_ramps") or not (data["face_ramps"] is Dictionary):
		data["face_ramps"] = {}
	var ramps: Dictionary = data["face_ramps"] as Dictionary
	var min_p: int = 999999
	var max_p: int = -999999
	for ff in floor_faces:
		var c: Vector3i = ff["cell"] as Vector3i
		var p: int = c.x * ramp_dir.x + c.z * ramp_dir.z
		min_p = mini(min_p, p)
		max_p = maxi(max_p, p)
	var span: int = maxi(1, max_p - min_p + 1)
	for ff in floor_faces:
		var c: Vector3i = ff["cell"] as Vector3i
		var n: Vector3i = ff["normal"] as Vector3i
		var p: int = c.x * ramp_dir.x + c.z * ramp_dir.z
		var t0: float = float(p - min_p) / float(span)
		var t1: float = float(p - min_p + 1) / float(span)
		ramps[face_key(c, n)] = {
			"dir": [ramp_dir.x, ramp_dir.z],
			"low_y": lerpf(low_y, high_y, t0),
			"high_y": lerpf(low_y, high_y, t1),
		}
	return true


static func clear_faces_ramp(data: Dictionary, faces: Array[Dictionary]) -> bool:
	var raw: Variant = data.get("face_ramps", {})
	if not (raw is Dictionary):
		return false
	var ramps: Dictionary = raw as Dictionary
	var changed: bool = false
	for f in faces:
		var fk: String = face_key(f.get("cell", Vector3i.ZERO) as Vector3i, f.get("normal", Vector3i.ZERO) as Vector3i)
		if ramps.has(fk):
			ramps.erase(fk)
			changed = true
	return changed


static func get_contiguous_coplanar_faces(open_set: Dictionary, start_cell: Vector3i, normal: Vector3i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var sk: String = voxel_key(start_cell)
	if not open_set.has(sk) or open_set.has(voxel_key(start_cell + normal)):
		return result
	var dirs: Array[Vector3i] = []
	if normal.x == 0:
		dirs.append(Vector3i(1, 0, 0))
		dirs.append(Vector3i(-1, 0, 0))
	if normal.y == 0:
		dirs.append(Vector3i(0, 1, 0))
		dirs.append(Vector3i(0, -1, 0))
	if normal.z == 0:
		dirs.append(Vector3i(0, 0, 1))
		dirs.append(Vector3i(0, 0, -1))
	var queue: Array[Vector3i] = [start_cell]
	var visited: Dictionary = {sk: true}
	while not queue.is_empty() and result.size() < 256:
		var cur: Vector3i = queue.pop_front()
		result.append({"cell": cur, "normal": normal})
		for d in dirs:
			var nb: Vector3i = cur + d
			var nbk: String = voxel_key(nb)
			if visited.has(nbk):
				continue
			if open_set.has(nbk) and not open_set.has(voxel_key(nb + normal)):
				visited[nbk] = true
				queue.append(nb)
	return result


static func get_rect_coplanar_faces(open_set: Dictionary, corner_a: Vector3i, corner_b: Vector3i, normal: Vector3i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if (normal.x != 0 and corner_a.x != corner_b.x) or (normal.y != 0 and corner_a.y != corner_b.y) or (normal.z != 0 and corner_a.z != corner_b.z):
		return result
	for x in range(mini(corner_a.x, corner_b.x), maxi(corner_a.x, corner_b.x) + 1):
		for y in range(mini(corner_a.y, corner_b.y), maxi(corner_a.y, corner_b.y) + 1):
			for z in range(mini(corner_a.z, corner_b.z), maxi(corner_a.z, corner_b.z) + 1):
				var c := Vector3i(x, y, z)
				if open_set.has(voxel_key(c)) and not open_set.has(voxel_key(c + normal)):
					result.append({"cell": c, "normal": normal})
	return result


static func validate_level(data: Dictionary) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	var open_set: Dictionary = build_open_set(data)
	if open_set.is_empty():
		issues.append({"severity": "error", "message": "Level has 0 open voxels.", "focus_pos": Vector3.ZERO})
		return issues

	var is_room: bool = str(data.get("kind", "level")) == "room"
	var ents: Array = data.get("entities", []) as Array
	var has_spawn: bool = false
	var has_alarm: bool = false
	var has_elev: bool = false
	for raw_e in ents:
		if not (raw_e is Dictionary):
			continue
		var ek: String = str((raw_e as Dictionary).get("kind", ""))
		if ek == "spawn_player":
			has_spawn = true
		elif ek == "alarm":
			has_alarm = true
		elif ek == "elevator":
			has_elev = true
	if not is_room:
		if not has_spawn:
			issues.append({"severity": "error", "message": "Missing Player Spawn entity.", "focus_pos": Vector3.ZERO})
		if not has_alarm:
			issues.append({"severity": "warn", "message": "Missing Alarm Console (level starts in Club Live without alarm).", "focus_pos": Vector3.ZERO})
		if not has_elev:
			issues.append({"severity": "warn", "message": "Missing Exit Elevator Cabin.", "focus_pos": Vector3.ZERO})

	var doors: Array = data.get("doors", []) as Array
	for raw_d in doors:
		if not (raw_d is Dictionary):
			continue
		var dd: Dictionary = raw_d as Dictionary
		var d_cell: Vector3i = parse_vec3i(dd.get("cell", [0, 0, 0]))
		var d_norm: Vector3i = parse_vec3i(dd.get("normal", [0, 0, 1]))
		var wp: Vector3 = cell_to_world_center(d_cell) + Vector3(d_norm) * (CELL_SIZE * 0.5)
		if not open_set.has(voxel_key(d_cell)) or open_set.has(voxel_key(d_cell + d_norm)):
			issues.append({"severity": "warn", "message": "Door '%s' is not on a valid wall boundary." % str(dd.get("id", "door")), "focus_pos": wp})
		var dmode: String = str(dd.get("mode", "closed_decor"))
		if dmode == "fixed_room":
			var fr: String = str(dd.get("fixed_room_id", ""))
			if fr == "" or load_room(fr).is_empty():
				issues.append({"severity": "error", "message": "Door '%s' points to missing fixed room '%s'." % [str(dd.get("id", "door")), fr], "focus_pos": wp})
		elif dmode == "random_pool":
			var pool: Array = dd.get("room_pool", []) as Array
			if pool.is_empty() and list_saved_rooms().is_empty():
				issues.append({"severity": "error", "message": "Door '%s' random pool is empty and no rooms exist." % str(dd.get("id", "door")), "focus_pos": wp})
	return issues


static func build_level_into_scene(
	data: Dictionary,
	level_geometry: Node3D,
	cover_spots_root: Node3D,
	spawn_points_root: Node3D,
	physics_props_root: Node3D,
	seed_val: int,
	options: Dictionary = {}
) -> Dictionary:
	for root in [level_geometry, cover_spots_root, spawn_points_root, physics_props_root]:
		if root == null:
			continue
		for child in root.get_children().duplicate():
			root.remove_child(child)
			child.queue_free()

	CustomAssetManager.ensure_loaded()
	ensure_starter_rooms()

	var hide_ceiling: bool = bool(options.get("hide_ceiling", false))
	var editor_mode: bool = bool(options.get("editor_mode", false))
	var stitch_rooms: bool = bool(options.get("stitch_rooms", true))
	var layer_vis: Dictionary = options.get("layer_visibility", {}) as Dictionary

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
	var pick_grp := Node3D.new()
	pick_grp.name = "EditorPickFaces"
	level_geometry.add_child(pick_grp)

	var theme_id: int = clampi(int(data.get("theme_id", 0)), 0, 4)
	var theme_cfg: Dictionary = NightclubArenaBuilder.THEME_CONFIGS.get(theme_id, NightclubArenaBuilder.THEME_CONFIGS[0])
	var prim_c: Color = theme_cfg["primary"] as Color
	var sec_c: Color = theme_cfg["secondary"] as Color

	var ctx: Dictionary = {
		"ground_grp": ground_grp,
		"cover_grp": cover_grp,
		"plat_grp": plat_grp,
		"stair_grp": stair_grp,
		"wall_grp": wall_grp,
		"tac_grp": tac_grp,
		"fx_grp": club_fx_grp,
		"pick_grp": pick_grp,
		"cover_spots_root": cover_spots_root,
		"spawn_points_root": spawn_points_root,
		"physics_props_root": physics_props_root,
		"hide_ceiling": hide_ceiling,
		"editor_mode": editor_mode,
		"stitch_rooms": stitch_rooms,
		"layer_vis": layer_vis,
		"prim_c": prim_c,
		"sec_c": sec_c,
		"rng": RandomNumberGenerator.new(),
		"min_pt": Vector3(9999, 9999, 9999),
		"max_pt": Vector3(-9999, -9999, -9999),
		"player_spawn": Vector3(0.0, 0.08, 6.0),
		"alarm_pos": Vector3(9999.0, 0.0, 9999.0),
		"exit_door_pos": Vector3(0.0, 0.0, 8.0),
		"elevator_cabin": null,
		"dance_spots": [] as Array[Vector3],
		"lounge_spots": [] as Array[Vector3],
		"loot_spots": [] as Array[Vector3],
		"medkit_spots": [] as Array[Vector3],
		"armor_spots": [] as Array[Vector3],
		"has_atm": false,
		"atm_pos": Vector3(9999.0, 0.0, 9999.0),
		"stitched_rooms": [] as Array[String],
		"live_nodes": {} as Dictionary,
	}
	(ctx["rng"] as RandomNumberGenerator).seed = seed_val

	_compile_chunk(data, Transform3D.IDENTITY, 0, Vector3i.ZERO, Vector3i.ZERO, true, ctx)

	var min_pt: Vector3 = ctx["min_pt"] as Vector3
	var max_pt: Vector3 = ctx["max_pt"] as Vector3
	if min_pt.x > max_pt.x:
		min_pt = Vector3(-12, 0, -12)
		max_pt = Vector3(12, 4.5, 12)
	var half_w: float = maxf(8.0, (max_pt.x - min_pt.x) * 0.5)
	var half_d: float = maxf(8.0, (max_pt.z - min_pt.z) * 0.5)

	return {
		"level_num": int(data.get("level_num", 1)),
		"theme_id": theme_id,
		"theme_name": str(theme_cfg["name"]),
		"theme_config": theme_cfg,
		"style_name": "CUSTOM",
		"shape_name": str(data.get("name", "CUSTOM LEVEL")),
		"footprint": Vector2(max_pt.x - min_pt.x, max_pt.z - min_pt.z),
		"half_w": half_w,
		"half_d": half_d,
		"min_x": min_pt.x + 0.6,
		"max_x": max_pt.x - 0.6,
		"min_z": min_pt.z + 0.6,
		"max_z": max_pt.z - 0.6,
		"bounds_min": min_pt - Vector3(1.5, 2.0, 1.5),
		"bounds_max": max_pt + Vector3(1.5, 4.0, 1.5),
		"max_walkable_y": maxf(0.5, max_pt.y - 1.0),
		"player_spawn": ctx["player_spawn"],
		"alarm_pos": ctx["alarm_pos"],
		"exit_door_pos": ctx["exit_door_pos"],
		"elevator_cabin": ctx["elevator_cabin"],
		"dance_floor_spots": ctx["dance_spots"],
		"lounge_spots": ctx["lounge_spots"],
		"loot_spots": ctx["loot_spots"],
		"medkit_spots": ctx["medkit_spots"],
		"armor_spots": ctx["armor_spots"],
		"has_vendor": false,
		"has_atm": ctx["has_atm"],
		"atm_pos": ctx["atm_pos"],
		"custom_level": true,
		"rounds_count": maxi(1, int(data.get("rounds_count", 1))),
		"stitched_rooms": ctx["stitched_rooms"],
		"live_nodes": ctx["live_nodes"],
	}


static func rebuild_voxels_only(data: Dictionary, level_geometry: Node3D, options: Dictionary = {}) -> bool:
	if level_geometry == null:
		return false
	var ground_grp := level_geometry.get_node_or_null("GroundGroup") as Node3D
	var wall_grp := level_geometry.get_node_or_null("WallGroup") as Node3D
	var fx_grp := level_geometry.get_node_or_null("ClubFXGroup") as Node3D
	var pick_grp := level_geometry.get_node_or_null("EditorPickFaces") as Node3D
	if ground_grp == null or wall_grp == null or fx_grp == null or pick_grp == null:
		return false
	var skip_physics: bool = bool(options.get("skip_physics", false))
	var dirty_chunks: Dictionary = options.get("dirty_chunks", {}) as Dictionary
	var use_dirty: bool = skip_physics and not dirty_chunks.is_empty()
	for ch in ground_grp.get_children():
		var nm: String = String(ch.name)
		if nm.begins_with("VoxelMesh_") or nm.begins_with("VoxelSideCaps_"):
			if use_dirty:
				var cpos: int = nm.rfind("_c")
				if cpos >= 0 and not dirty_chunks.has(nm.substr(cpos + 2)):
					continue
			ground_grp.remove_child(ch)
			ch.free()
	if not use_dirty:
		var old_grid := fx_grp.get_node_or_null("ArchitectGridLines")
		if old_grid != null:
			fx_grp.remove_child(old_grid)
			old_grid.free()
	if not skip_physics:
		for ch in wall_grp.get_children():
			if String(ch.name) == "VoxelCol_0":
				wall_grp.remove_child(ch)
				ch.free()
		for ch in pick_grp.get_children():
			pick_grp.remove_child(ch)
			ch.free()
	var theme_id: int = clampi(int(data.get("theme_id", 0)), 0, 4)
	var theme_cfg: Dictionary = NightclubArenaBuilder.THEME_CONFIGS.get(theme_id, NightclubArenaBuilder.THEME_CONFIGS[0]) as Dictionary
	var ctx: Dictionary = {
		"ground_grp": ground_grp,
		"wall_grp": wall_grp,
		"tac_grp": level_geometry.get_node_or_null("TacticalCoverGroup"),
		"fx_grp": fx_grp,
		"pick_grp": pick_grp,
		"cover_spots_root": null,
		"spawn_points_root": null,
		"physics_props_root": null,
		"hide_ceiling": bool(options.get("hide_ceiling", false)),
		"editor_mode": bool(options.get("editor_mode", true)),
		"stitch_rooms": false,
		"voxels_only": true,
		"skip_physics": skip_physics,
		"dirty_chunks": dirty_chunks if use_dirty else {},
		"layer_vis": options.get("layer_visibility", {"lights": true, "props": true, "spawns": true, "doors": true}),
		"prim_c": theme_cfg["primary"],
		"sec_c": theme_cfg["secondary"],
		"rng": RandomNumberGenerator.new(),
		"min_pt": Vector3(9999, 9999, 9999),
		"max_pt": Vector3(-9999, -9999, -9999),
		"live_nodes": {} as Dictionary,
	}
	_compile_chunk(data, Transform3D.IDENTITY, 0, Vector3i.ZERO, Vector3i.ZERO, true, ctx)
	return true


static func _compile_chunk(
	data: Dictionary,
	xform: Transform3D,
	depth: int,
	skip_door_cell: Vector3i,
	skip_door_norm: Vector3i,
	has_skip_door: bool,
	ctx: Dictionary
) -> void:
	var open_set: Dictionary = build_open_set(data)
	var face_mats: Dictionary = data.get("face_materials", {}) as Dictionary
	var def_floor: String = str(data.get("default_floor_mat", "dev_floor"))
	var def_wall: String = str(data.get("default_wall_mat", "dev_wall"))
	var def_ceil: String = str(data.get("default_ceiling_mat", "dev_wall"))
	var hide_ceiling: bool = bool(ctx["hide_ceiling"])
	var editor_mode: bool = bool(ctx["editor_mode"])
	var stitch_rooms: bool = bool(ctx["stitch_rooms"])
	var skip_physics: bool = bool(ctx.get("skip_physics", false))
	var dirty_chunks: Dictionary = ctx.get("dirty_chunks", {}) as Dictionary
	var use_dirty: bool = not dirty_chunks.is_empty()
	var has_offsets: bool = not (data.get("face_offsets", {}) as Dictionary).is_empty()
	var has_ramps: bool = not (data.get("face_ramps", {}) as Dictionary).is_empty()
	var layer_vis: Dictionary = ctx["layer_vis"] as Dictionary

	var doorway_skip: Dictionary = {}
	if has_skip_door:
		doorway_skip[face_key(skip_door_cell, skip_door_norm)] = true
		doorway_skip[face_key(skip_door_cell + Vector3i(0, 1, 0), skip_door_norm)] = true

	var doors: Array = data.get("doors", []) as Array
	var resolved_doors: Array[Dictionary] = []
	for di in range(doors.size()):
		var raw_d: Variant = doors[di]
		if not (raw_d is Dictionary):
			continue
		var dd: Dictionary = raw_d as Dictionary
		var d_cell: Vector3i = parse_vec3i(dd.get("cell", [0, 0, 0]))
		var d_norm: Vector3i = parse_vec3i(dd.get("normal", [0, 0, 1]))
		var d_mode: String = str(dd.get("mode", "closed_decor"))
		var target_room: Dictionary = {}
		if stitch_rooms and depth < 1 and (d_mode == "fixed_room" or d_mode == "random_pool"):
			target_room = _resolve_door_room(dd, ctx["rng"] as RandomNumberGenerator)
			if not target_room.is_empty():
				doorway_skip[face_key(d_cell, d_norm)] = true
				doorway_skip[face_key(d_cell + Vector3i(0, 1, 0), d_norm)] = true
		resolved_doors.append({"def": dd, "cell": d_cell, "norm": d_norm, "target_room": target_room})

	# Auto-carve voxel walls directly behind any placed Service Elevator cabin so players can walk in when doors open
	var elev_xforms: Array[Transform3D] = []
	for raw_e in (data.get("entities", []) as Array):
		if raw_e is Dictionary and str((raw_e as Dictionary).get("kind", "")) == "elevator":
			var ed_el: Dictionary = raw_e as Dictionary
			var ep: Vector3 = arr_to_vec3(ed_el.get("pos", [0.0, 0.0, 0.0]))
			var eyaw: float = deg_to_rad(float(ed_el.get("yaw_deg", 0.0)))
			elev_xforms.append(Transform3D(Basis(Vector3.UP, eyaw), ep))
	if not elev_xforms.is_empty():
		for ek_v in open_set.keys():
			var ec: Vector3i = open_set[ek_v] as Vector3i
			for en in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				if open_set.has(voxel_key(ec + en)):
					continue
				var fq_e: Dictionary = _compute_face_quad(ec, en, get_face_offset_steps(data, ec, en))
				var fc_e: Vector3 = fq_e["center"] as Vector3
				for exf in elev_xforms:
					var lp: Vector3 = exf.affine_inverse() * fc_e
					if absf(lp.x) < 1.55 and lp.z >= -0.35 and lp.z <= 3.25 and lp.y >= -0.1 and lp.y <= 3.05:
						doorway_skip[face_key(ec, en)] = true
						break

	# Group exposed faces and micro-offset return caps by material ID
	var faces_by_mat: Dictionary = {}
	var side_quads_by_mat: Dictionary = {}
	var grid_lines := SurfaceTool.new()
	if editor_mode:
		grid_lines.begin(Mesh.PRIMITIVE_LINES)

	var col_body: StaticBody3D = null
	if not skip_physics:
		col_body = StaticBody3D.new()
		col_body.name = "VoxelCol_%d" % depth
		col_body.collision_layer = 1
		col_body.collision_mask = 0
		(ctx["wall_grp"] as Node3D).add_child(col_body)

	var min_pt: Vector3 = ctx["min_pt"] as Vector3
	var max_pt: Vector3 = ctx["max_pt"] as Vector3

	for k in open_set.keys():
		var c: Vector3i = open_set[k] as Vector3i
		if use_dirty:
			var ctag_chk: String = "%d_%d" % [floori(float(c.x) / 4.0), floori(float(c.z) / 4.0)]
			if not dirty_chunks.has(ctag_chk):
				continue
		var base_p := Vector3(float(c.x) * CELL_SIZE, float(c.y) * LAYER_HEIGHT, float(c.z) * CELL_SIZE)
		min_pt = min_pt.min(base_p)
		max_pt = max_pt.max(base_p + Vector3(CELL_SIZE, LAYER_HEIGHT, CELL_SIZE))
		for n in CARDINALS:
			var nb: Vector3i = c + n
			if open_set.has(voxel_key(nb)):
				continue
			var fk: String = face_key(c, n)
			if doorway_skip.has(fk):
				continue
			if hide_ceiling and n == Vector3i(0, 1, 0):
				continue
			var mat_id: String = str(face_mats.get(fk, ""))
			if mat_id == "":
				if n == Vector3i(0, -1, 0):
					mat_id = def_floor
				elif n == Vector3i(0, 1, 0):
					mat_id = def_ceil
				else:
					mat_id = def_wall
			if not faces_by_mat.has(mat_id):
				faces_by_mat[mat_id] = []
			var ramp_d: Dictionary = get_face_ramp(data, c, n) if has_ramps else {}
			if not ramp_d.is_empty():
				var rq: Dictionary = _compute_ramp_quad(c, ramp_d)
				var rp0: Vector3 = xform * (rq["p0"] as Vector3)
				var rp1: Vector3 = xform * (rq["p1"] as Vector3)
				var rp2: Vector3 = xform * (rq["p2"] as Vector3)
				var rp3: Vector3 = xform * (rq["p3"] as Vector3)
				var r_in_w: Vector3 = (xform.basis * (rq["in_normal"] as Vector3)).normalized()
				if not side_quads_by_mat.has(mat_id):
					side_quads_by_mat[mat_id] = []
				(side_quads_by_mat[mat_id] as Array).append({
					"a": rp0, "b": rp1, "c": rp2, "d": rp3,
					"n": r_in_w, "uw": CELL_SIZE, "uh": CELL_SIZE,
				})
				var r_base_y: float = float(rq["base_y"])
				var cell_floor_y: float = float(c.y) * LAYER_HEIGHT
				var r_bx: float = float(c.x) * CELL_SIZE
				var r_bz: float = float(c.z) * CELL_SIZE
				var skirt_mat: String = def_wall if mat_id == def_floor else mat_id
				if not side_quads_by_mat.has(skirt_mat):
					side_quads_by_mat[skirt_mat] = []
				var r_pts_loc: Array[Vector3] = [
					rq["p0"] as Vector3, rq["p1"] as Vector3, rq["p2"] as Vector3, rq["p3"] as Vector3,
				]
				var skirt_edges := [
					[r_pts_loc[0], r_pts_loc[1], Vector3(-1, 0, 0), Vector3i(-1, 0, 0)],
					[r_pts_loc[1], r_pts_loc[2], Vector3(0, 0, 1), Vector3i(0, 0, 1)],
					[r_pts_loc[2], r_pts_loc[3], Vector3(1, 0, 0), Vector3i(1, 0, 0)],
					[r_pts_loc[3], r_pts_loc[0], Vector3(0, 0, -1), Vector3i(0, 0, -1)],
				]
				for r_edge in skirt_edges:
					var lp_a: Vector3 = r_edge[0] as Vector3
					var lp_b: Vector3 = r_edge[1] as Vector3
					var out_l: Vector3 = r_edge[2] as Vector3
					var step_d: Vector3i = r_edge[3] as Vector3i
					var nb_same: Vector3i = c + step_d
					var nb_same_ramp: Dictionary = get_face_ramp(data, nb_same, n)
					if not nb_same_ramp.is_empty():
						var nby_a: float = _sample_ramp_y_at_xz(nb_same, nb_same_ramp, lp_a.x, lp_a.z)
						var nby_b: float = _sample_ramp_y_at_xz(nb_same, nb_same_ramp, lp_b.x, lp_b.z)
						if absf(nby_a - lp_a.y) < 0.02 and absf(nby_b - lp_b.y) < 0.02:
							continue
					var has_lower_open: bool = false
					for lcy in range(MIN_CELL.y, c.y):
						if open_set.has(voxel_key(Vector3i(c.x + step_d.x, lcy, c.z + step_d.z))):
							has_lower_open = true
							break
					var has_same_floor: bool = open_set.has(voxel_key(nb_same)) and not open_set.has(voxel_key(nb_same + Vector3i(0, -1, 0))) and nb_same_ramp.is_empty()
					# Sub-skirt above base (Type 1 raised pad or ramp > cell_floor_y): faces outward (+step_d)
					var bot_y_out: float = cell_floor_y if has_lower_open else r_base_y
					if lp_a.y > bot_y_out + 0.01 or lp_b.y > bot_y_out + 0.01:
						var ya: float = maxf(lp_a.y, bot_y_out)
						var yb: float = maxf(lp_b.y, bot_y_out)
						var qa_o: Vector3 = xform * Vector3(lp_a.x, bot_y_out, lp_a.z)
						var qb_o: Vector3 = xform * Vector3(lp_b.x, bot_y_out, lp_b.z)
						var qc_o: Vector3 = xform * Vector3(lp_b.x, yb, lp_b.z)
						var qd_o: Vector3 = xform * Vector3(lp_a.x, ya, lp_a.z)
						var sk_mat_out: String = str(face_mats.get(face_key(c, step_d), skirt_mat))
						if not side_quads_by_mat.has(sk_mat_out):
							side_quads_by_mat[sk_mat_out] = []
						(side_quads_by_mat[sk_mat_out] as Array).append({
							"a": qa_o, "b": qb_o, "c": qc_o, "d": qd_o,
							"n": (xform.basis * out_l).normalized(),
							"uw": CELL_SIZE, "uh": maxf(ya - bot_y_out, yb - bot_y_out),
						})
					# Trench wall between sunken ramp (< cell_floor_y) and adjacent raised floor at cell_floor_y: faces inward (-step_d)
					if has_same_floor and (lp_a.y < cell_floor_y - 0.01 or lp_b.y < cell_floor_y - 0.01):
						var nb_off_y: float = cell_floor_y + get_face_offset_world(Vector3i(0, -1, 0), get_face_offset_steps(data, nb_same, Vector3i(0, -1, 0))).y
						var y_top_a: float = maxf(lp_a.y, nb_off_y)
						var y_top_b: float = maxf(lp_b.y, nb_off_y)
						var qa_i: Vector3 = xform * Vector3(lp_a.x, lp_a.y, lp_a.z)
						var qb_i: Vector3 = xform * Vector3(lp_b.x, lp_b.y, lp_b.z)
						var qc_i: Vector3 = xform * Vector3(lp_b.x, y_top_b, lp_b.z)
						var qd_i: Vector3 = xform * Vector3(lp_a.x, y_top_a, lp_a.z)
						if not side_quads_by_mat.has(skirt_mat):
							side_quads_by_mat[skirt_mat] = []
						(side_quads_by_mat[skirt_mat] as Array).append({
							"a": qa_i, "b": qb_i, "c": qc_i, "d": qd_i,
							"n": (xform.basis * (-out_l)).normalized(),
							"uw": CELL_SIZE, "uh": maxf(y_top_a - lp_a.y, y_top_b - lp_b.y),
						})
				if col_body != null:
					var r_pts := PackedVector3Array([
						rp0, rp1, rp2, rp3,
						xform * Vector3(r_bx, r_base_y - 0.14, r_bz),
						xform * Vector3(r_bx, r_base_y - 0.14, r_bz + CELL_SIZE),
						xform * Vector3(r_bx + CELL_SIZE, r_base_y - 0.14, r_bz + CELL_SIZE),
						xform * Vector3(r_bx + CELL_SIZE, r_base_y - 0.14, r_bz),
					])
					var rcs := CollisionShape3D.new()
					var rcp := ConvexPolygonShape3D.new()
					rcp.points = r_pts
					rcs.shape = rcp
					col_body.add_child(rcs)
				if editor_mode and depth == 0:
					if not skip_physics:
						_add_pickable_face(ctx["pick_grp"] as Node3D, c, n, rq, xform)
					grid_lines.add_vertex(rp0 + r_in_w * 0.008); grid_lines.add_vertex(rp1 + r_in_w * 0.008)
					grid_lines.add_vertex(rp1 + r_in_w * 0.008); grid_lines.add_vertex(rp2 + r_in_w * 0.008)
					grid_lines.add_vertex(rp2 + r_in_w * 0.008); grid_lines.add_vertex(rp3 + r_in_w * 0.008)
					grid_lines.add_vertex(rp3 + r_in_w * 0.008); grid_lines.add_vertex(rp0 + r_in_w * 0.008)
				continue

			# Clip lower-layer vertical walls when a raised ramp directly above slopes below this wall's top
			if has_ramps and n.y == 0:
				var ramp_above: Dictionary = _find_ramp_above_solid(data, open_set, c + n)
				if not ramp_above.is_empty():
					var rc: Vector3i = ramp_above["cell"] as Vector3i
					var rd: Dictionary = ramp_above["ramp"] as Dictionary
					var r_low: float = float(rd.get("low_y", float(rc.y) * LAYER_HEIGHT))
					var wq: Dictionary = _compute_face_quad(c, n, 0)
					var wp0: Vector3 = wq["p0"] as Vector3
					var wp1: Vector3 = wq["p1"] as Vector3
					var wp2: Vector3 = wq["p2"] as Vector3
					var wp3: Vector3 = wq["p3"] as Vector3
					var y_bot: float = wp0.y
					var y_top: float = wp3.y
					if r_low < y_top - 0.01:
						var ry0: float = _sample_ramp_y_at_xz(rc, rd, wp0.x, wp0.z)
						var ry1: float = _sample_ramp_y_at_xz(rc, rd, wp1.x, wp1.z)
						var cy0: float = clampf(ry0, y_bot, y_top)
						var cy1: float = clampf(ry1, y_bot, y_top)
						if cy0 <= y_bot + 0.01 and cy1 <= y_bot + 0.01:
							continue
						if cy0 < y_top - 0.01 or cy1 < y_top - 0.01:
							var in_nw: Vector3 = (xform.basis * (wq["in_normal"] as Vector3)).normalized()
							if not side_quads_by_mat.has(mat_id):
								side_quads_by_mat[mat_id] = []
							var poly_pts: Array[Vector3] = []
							if (ry0 - y_top) * (ry1 - y_top) < -0.0001 and absf(ry1 - ry0) > 0.001:
								var t_cross: float = clampf((y_top - ry0) / (ry1 - ry0), 0.001, 0.999)
								var p_mid_b: Vector3 = wp0.lerp(wp1, t_cross)
								var p_mid_t := Vector3(p_mid_b.x, y_top, p_mid_b.z)
								var p_top0 := Vector3(wp0.x, cy0, wp0.z)
								var p_top1 := Vector3(wp1.x, cy1, wp1.z)
								(side_quads_by_mat[mat_id] as Array).append({"a": xform * wp0, "b": xform * p_mid_b, "c": xform * p_mid_t, "d": xform * p_top0, "n": in_nw, "uw": wp0.distance_to(p_mid_b), "uh": LAYER_HEIGHT})
								(side_quads_by_mat[mat_id] as Array).append({"a": xform * p_mid_b, "b": xform * wp1, "c": xform * p_top1, "d": xform * p_mid_t, "n": in_nw, "uw": p_mid_b.distance_to(wp1), "uh": LAYER_HEIGHT})
								poly_pts = [wp0, wp1, p_top1, p_mid_t, p_top0]
							else:
								var p_top0 := Vector3(wp0.x, cy0, wp0.z)
								var p_top1 := Vector3(wp1.x, cy1, wp1.z)
								(side_quads_by_mat[mat_id] as Array).append({"a": xform * wp0, "b": xform * wp1, "c": xform * p_top1, "d": xform * p_top0, "n": in_nw, "uw": CELL_SIZE, "uh": maxf(cy0 - y_bot, cy1 - y_bot)})
								poly_pts = [wp0, wp1]
								if cy1 > y_bot + 0.01:
									poly_pts.append(p_top1)
								if cy0 > y_bot + 0.01:
									poly_pts.append(p_top0)
							if editor_mode and depth == 0 and poly_pts.size() >= 3:
								for pi in range(poly_pts.size()):
									var va_l: Vector3 = xform * poly_pts[pi] + in_nw * 0.004
									var vb_l: Vector3 = xform * poly_pts[(pi + 1) % poly_pts.size()] + in_nw * 0.004
									grid_lines.add_vertex(va_l); grid_lines.add_vertex(vb_l)
							if col_body != null and y_bot < r_low - 0.01:
								var u_nw: Vector3 = (xform.basis * (wq["u_axis"] as Vector3)).normalized()
								var v_nw: Vector3 = (xform.basis * (wq["v_axis"] as Vector3)).normalized()
								var sub_h: float = minf(LAYER_HEIGHT, r_low - y_bot)
								var rcs_l := CollisionShape3D.new()
								var rbs_l := BoxShape3D.new()
								rbs_l.size = Vector3(CELL_SIZE, sub_h, 0.14)
								rcs_l.shape = rbs_l
								var rcent_l: Vector3 = xform * Vector3((wp0.x + wp1.x) * 0.5, y_bot + sub_h * 0.5, (wp0.z + wp1.z) * 0.5)
								rcs_l.transform = Transform3D(Basis(u_nw, v_nw, in_nw).orthonormalized(), rcent_l - in_nw * 0.07)
								col_body.add_child(rcs_l)
							continue

			# Add solid BoxShape3D collision behind the face (accounting for 1/16th micro offsets & edge trimming)
			var off_steps: int = get_face_offset_steps(data, c, n) if has_offsets else 0
			var quad: Dictionary = _compute_face_quad_trimmed(data, open_set, doorway_skip, c, n, off_steps) if has_offsets else _compute_face_quad(c, n, 0)
			if bool(quad.get("degenerate", false)):
				continue
			(faces_by_mat[mat_id] as Array).append({"cell": c, "normal": n, "quad": quad})

			var normal_w: Vector3 = (xform.basis * (quad["in_normal"] as Vector3)).normalized()
			if col_body != null:
				var center_w: Vector3 = xform * (quad["center"] as Vector3)
				var u_w: Vector3 = (xform.basis * (quad["u_axis"] as Vector3))
				var v_w: Vector3 = (xform.basis * (quad["v_axis"] as Vector3))
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				var slab_t: float = 0.14
				bs.size = Vector3(u_w.length(), v_w.length(), slab_t)
				cs.shape = bs
				var basis_col := Basis(u_w.normalized(), v_w.normalized(), normal_w).orthonormalized()
				cs.transform = Transform3D(basis_col, center_w - normal_w * (slab_t * 0.5))
				col_body.add_child(cs)

			# Auto-close return side walls cleanly (handling open passages, corners, and proper materials)
			if has_offsets:
				var u_dir: Vector3i = quad["u_dir"] as Vector3i
				var v_dir: Vector3i = quad["v_dir"] as Vector3i
				var ext_edges: Dictionary = quad.get("ext_edges", {}) as Dictionary
				var base_q: Dictionary = quad if off_steps == 0 else _compute_face_quad_trimmed(data, open_set, doorway_skip, c, n, 0)
				if bool(base_q.get("degenerate", false)):
					base_q = quad
				var sh_c: Vector3 = get_face_offset_world(n, off_steps)
				var bp0: Vector3 = base_q["p0"] as Vector3
				var bp1: Vector3 = base_q["p1"] as Vector3
				var bp2: Vector3 = base_q["p2"] as Vector3
				var bp3: Vector3 = base_q["p3"] as Vector3
				var qp0: Vector3 = (quad["p0"] as Vector3) - sh_c
				var qp1: Vector3 = (quad["p1"] as Vector3) - sh_c
				var qp2: Vector3 = (quad["p2"] as Vector3) - sh_c
				var qp3: Vector3 = (quad["p3"] as Vector3) - sh_c
				var edge_defs := [
					[bp0, bp1, qp0, qp1, -v_dir],
					[bp1, bp2, qp1, qp2, u_dir],
					[bp2, bp3, qp2, qp3, v_dir],
					[bp3, bp0, qp3, qp0, -u_dir],
				]
				for edef in edge_defs:
					var ea_b: Vector3 = edef[0] as Vector3
					var eb_b: Vector3 = edef[1] as Vector3
					var ea_q: Vector3 = edef[2] as Vector3
					var eb_q: Vector3 = edef[3] as Vector3
					var step_d: Vector3i = edef[4] as Vector3i
					var nbor_c: Vector3i = c + step_d
					var nb_has_open: bool = open_set.has(voxel_key(nbor_c))
					var nb_n_open: bool = open_set.has(voxel_key(nbor_c + n))
					var nb_is_passage: bool = nb_has_open and (nb_n_open or doorway_skip.has(face_key(nbor_c, n)))
					var nb_exposed: bool = nb_has_open and not nb_is_passage

					var emit_cap: bool = false
					var nb_steps: int = 0
					var side_in_local := Vector3.ZERO
					var s_mat: String = mat_id

					if nb_exposed:
						if has_ramps and n == Vector3i(0, -1, 0) and not get_face_ramp(data, nbor_c, n).is_empty():
							continue
						nb_steps = get_face_offset_steps(data, nbor_c, n)
						if off_steps > nb_steps:
							emit_cap = true
							side_in_local = -Vector3(step_d)
							if off_steps == 0:
								var nb_m: String = str(face_mats.get(face_key(nbor_c, n), ""))
								if nb_m != "":
									s_mat = nb_m
					elif nb_is_passage:
						# Only protrude into a passage when pushed INWARD (off_steps < 0); never emit phantom wall for +off_steps
						if off_steps < 0:
							emit_cap = true
							nb_steps = 0
							side_in_local = Vector3(step_d)
					else:
						# Solid perimeter / floor / ceiling edge: only outward pull (+off_steps) creates a recess return strip
						if off_steps > 0 and not nb_n_open and not bool(ext_edges.get(step_d, false)):
							if not (hide_ceiling and step_d == Vector3i(0, 1, 0)):
								emit_cap = true
								nb_steps = 0
								side_in_local = -Vector3(step_d)
								if step_d == Vector3i(0, -1, 0):
									s_mat = str(face_mats.get(face_key(c, Vector3i(0, -1, 0)), def_floor))
								elif step_d == Vector3i(0, 1, 0):
									s_mat = str(face_mats.get(face_key(c, Vector3i(0, 1, 0)), def_ceil))
								elif n.y != 0 and step_d.y == 0:
									s_mat = str(face_mats.get(face_key(c, step_d), def_wall))
								else:
									var orth_m: String = str(face_mats.get(face_key(c, step_d), ""))
									if orth_m != "":
										s_mat = orth_m

					if not emit_cap:
						continue

					# Use quad's extended corner points for North/South floor-ceiling strips & wall edges,
					# keeping East/West floor-ceiling strips unextended so corners never overlap twice.
					var use_q_pts: bool = (n.z != 0 and step_d.y != 0) or (step_d.y == 0 and (bool(ext_edges.get(-v_dir, false)) or bool(ext_edges.get(v_dir, false))))
					var ea: Vector3 = ea_q if use_q_pts else ea_b
					var eb: Vector3 = eb_q if use_q_pts else eb_b
					var sh_nb: Vector3 = get_face_offset_world(n, nb_steps)
					if not side_quads_by_mat.has(s_mat):
						side_quads_by_mat[s_mat] = []
					var qa: Vector3 = xform * (ea + sh_nb)
					var qb: Vector3 = xform * (eb + sh_nb)
					var qc: Vector3 = xform * (eb + sh_c)
					var qd: Vector3 = xform * (ea + sh_c)
					var s_in_w: Vector3 = (xform.basis * side_in_local).normalized()
					var edge_u: Vector3 = qb - qa
					var edge_v: Vector3 = qd - qa
					var s_uv_w: float = edge_u.length()
					var s_uv_h: float = edge_v.length()
					if s_uv_w > 0.01 and s_uv_h > 0.01:
						(side_quads_by_mat[s_mat] as Array).append({
							"a": qa, "b": qb, "c": qc, "d": qd,
							"n": s_in_w, "uw": s_uv_w, "uh": s_uv_h,
						})
						if col_body != null:
							var scs := CollisionShape3D.new()
							var sbs := BoxShape3D.new()
							var s_t: float = 0.08
							sbs.size = Vector3(s_uv_w, s_uv_h, s_t)
							scs.shape = sbs
							var eu_n: Vector3 = edge_u.normalized()
							var ev_n: Vector3 = edge_v.normalized()
							if eu_n.cross(ev_n).dot(s_in_w) < 0.0:
								ev_n = -ev_n
							var sc_basis := Basis(eu_n, ev_n, s_in_w).orthonormalized()
							scs.transform = Transform3D(sc_basis, (qa + qc) * 0.5 - s_in_w * (s_t * 0.5))
							col_body.add_child(scs)

			if editor_mode and depth == 0:
				if not skip_physics:
					_add_pickable_face(ctx["pick_grp"] as Node3D, c, n, quad, xform)
				var p0: Vector3 = xform * (quad["p0"] as Vector3) + normal_w * 0.004
				var p1: Vector3 = xform * (quad["p1"] as Vector3) + normal_w * 0.004
				var p2: Vector3 = xform * (quad["p2"] as Vector3) + normal_w * 0.004
				var p3: Vector3 = xform * (quad["p3"] as Vector3) + normal_w * 0.004
				grid_lines.add_vertex(p0); grid_lines.add_vertex(p1)
				grid_lines.add_vertex(p1); grid_lines.add_vertex(p2)
				grid_lines.add_vertex(p2); grid_lines.add_vertex(p3)
				grid_lines.add_vertex(p3); grid_lines.add_vertex(p0)

	ctx["min_pt"] = min_pt
	ctx["max_pt"] = max_pt

	var inv_xform: Transform3D = xform.affine_inverse()
	var chunk_span: float = 4.0 * CELL_SIZE
	for mat_id in faces_by_mat.keys():
		var flist: Array = faces_by_mat[mat_id] as Array
		var chunk_faces: Dictionary = {}
		var chunk_sides: Dictionary = {}
		for fdict in flist:
			var fc_c: Vector3i = fdict["cell"] as Vector3i
			var ctag: String = "%d_%d" % [floori(float(fc_c.x) / 4.0), floori(float(fc_c.z) / 4.0)]
			if not chunk_faces.has(ctag):
				chunk_faces[ctag] = []
			(chunk_faces[ctag] as Array).append(fdict)
		if side_quads_by_mat.has(mat_id):
			for sq in (side_quads_by_mat[mat_id] as Array):
				var mid_l: Vector3 = inv_xform * (((sq["a"] as Vector3) + (sq["c"] as Vector3)) * 0.5)
				var stag: String = "%d_%d" % [floori(mid_l.x / chunk_span), floori(mid_l.z / chunk_span)]
				if not chunk_sides.has(stag):
					chunk_sides[stag] = []
				(chunk_sides[stag] as Array).append(sq)
			side_quads_by_mat.erase(mat_id)
		var all_ctags: Dictionary = {}
		for k_cf in chunk_faces.keys():
			all_ctags[k_cf] = true
		for k_cs in chunk_sides.keys():
			all_ctags[k_cs] = true
		var mat_res: Material = CustomAssetManager.get_material(str(mat_id))
		for ctag in all_ctags.keys():
			if use_dirty and not dirty_chunks.has(str(ctag)):
				continue
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			if chunk_faces.has(ctag):
				for fdict in (chunk_faces[ctag] as Array):
					var quad: Dictionary = fdict["quad"] as Dictionary
					var p0: Vector3 = xform * (quad["p0"] as Vector3)
					var p1: Vector3 = xform * (quad["p1"] as Vector3)
					var p2: Vector3 = xform * (quad["p2"] as Vector3)
					var p3: Vector3 = xform * (quad["p3"] as Vector3)
					var in_n: Vector3 = (xform.basis * (quad["in_normal"] as Vector3)).normalized()
					var uv_w: float = (quad["u_axis"] as Vector3).length()
					var uv_h: float = (quad["v_axis"] as Vector3).length()
					st.set_normal(in_n); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
					st.set_normal(in_n); st.set_uv(Vector2(0.0, uv_h)); st.add_vertex(p3)
					st.set_normal(in_n); st.set_uv(Vector2(uv_w, uv_h)); st.add_vertex(p2)
					st.set_normal(in_n); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
					st.set_normal(in_n); st.set_uv(Vector2(uv_w, uv_h)); st.add_vertex(p2)
					st.set_normal(in_n); st.set_uv(Vector2(uv_w, 0.0)); st.add_vertex(p1)
			if chunk_sides.has(ctag):
				for sq in (chunk_sides[ctag] as Array):
					_add_oriented_quad(st, sq["a"] as Vector3, sq["b"] as Vector3, sq["c"] as Vector3, sq["d"] as Vector3, sq["n"] as Vector3, float(sq["uw"]), float(sq["uh"]))
			var mesh: ArrayMesh = st.commit()
			if mesh.get_surface_count() > 0:
				var mi := MeshInstance3D.new()
				mi.name = "VoxelMesh_%s_%d_c%s" % [str(mat_id), depth, str(ctag)]
				mi.mesh = mesh
				mi.material_override = mat_res
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				(ctx["ground_grp"] as Node3D).add_child(mi)

	for s_mat_id in side_quads_by_mat.keys():
		var schunks: Dictionary = {}
		for sq in (side_quads_by_mat[s_mat_id] as Array):
			var mid_l2: Vector3 = inv_xform * (((sq["a"] as Vector3) + (sq["c"] as Vector3)) * 0.5)
			var stag2: String = "%d_%d" % [floori(mid_l2.x / chunk_span), floori(mid_l2.z / chunk_span)]
			if not schunks.has(stag2):
				schunks[stag2] = []
			(schunks[stag2] as Array).append(sq)
		var smat_res: Material = CustomAssetManager.get_material(str(s_mat_id))
		for stag2 in schunks.keys():
			if use_dirty and not dirty_chunks.has(str(stag2)):
				continue
			var sst := SurfaceTool.new()
			sst.begin(Mesh.PRIMITIVE_TRIANGLES)
			for sq in (schunks[stag2] as Array):
				_add_oriented_quad(sst, sq["a"] as Vector3, sq["b"] as Vector3, sq["c"] as Vector3, sq["d"] as Vector3, sq["n"] as Vector3, float(sq["uw"]), float(sq["uh"]))
			var smesh: ArrayMesh = sst.commit()
			if smesh.get_surface_count() > 0:
				var smi := MeshInstance3D.new()
				smi.name = "VoxelSideCaps_%s_%d_c%s" % [str(s_mat_id), depth, str(stag2)]
				smi.mesh = smesh
				smi.material_override = smat_res
				smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				(ctx["ground_grp"] as Node3D).add_child(smi)

	if editor_mode and depth == 0 and not use_dirty:
		var g_mesh := MeshInstance3D.new()
		g_mesh.name = "ArchitectGridLines"
		g_mesh.mesh = grid_lines.commit()
		var g_mat := StandardMaterial3D.new()
		g_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		g_mat.albedo_color = Color(0.28, 0.72, 0.95, 0.32)
		g_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g_mesh.material_override = g_mat
		(ctx["fx_grp"] as Node3D).add_child(g_mesh)

	if bool(ctx.get("voxels_only", false)):
		return

	# Compile Doors & Stitched Rooms
	if bool(layer_vis.get("doors", true)):
		for rdi in range(resolved_doors.size()):
			var rd: Dictionary = resolved_doors[rdi]
			var dd: Dictionary = rd["def"] as Dictionary
			var d_cell: Vector3i = rd["cell"] as Vector3i
			var d_norm: Vector3i = rd["norm"] as Vector3i
			var target_room: Dictionary = rd["target_room"] as Dictionary
			var door_off: Vector3 = get_face_offset_world(d_norm, get_face_offset_steps(data, d_cell, d_norm))
			var door_local_pos: Vector3 = cell_to_world_center(d_cell) + Vector3(d_norm) * (CELL_SIZE * 0.5) + door_off
			var door_yaw: float = atan2(float(-d_norm.x), float(-d_norm.z))
			var door_xf: Transform3D = xform * Transform3D(Basis(Vector3.UP, door_yaw), door_local_pos)
			_spawn_door_prop(ctx, dd, door_xf, not target_room.is_empty(), editor_mode)
			if not target_room.is_empty():
				var entry_d: Dictionary = target_room.get("entry_door", {"cell": [0, 0, 0], "normal": [0, 0, 1]}) as Dictionary
				var e_cell: Vector3i = parse_vec3i(entry_d.get("cell", [0, 0, 0]))
				var e_norm: Vector3i = parse_vec3i(entry_d.get("normal", [0, 0, 1]))
				var e_off: Vector3 = get_face_offset_world(e_norm, get_face_offset_steps(target_room, e_cell, e_norm))
				var e_local_pos: Vector3 = cell_to_world_center(e_cell) + Vector3(e_norm) * (CELL_SIZE * 0.5) + e_off
				var d_ang: float = atan2(float(d_norm.x), float(d_norm.z))
				var e_ang: float = atan2(float(-e_norm.x), float(-e_norm.z))
				var rot_y: float = d_ang - e_ang
				var rot_b := Basis(Vector3.UP, rot_y)
				var room_offset: Vector3 = door_local_pos - rot_b * e_local_pos
				var room_xf: Transform3D = xform * Transform3D(rot_b, room_offset)
				(ctx["stitched_rooms"] as Array).append(str(target_room.get("room_id", "room")))
				_compile_chunk(target_room, room_xf, depth + 1, e_cell, e_norm, true, ctx)

	# Compile Stamps & Entities
	_compile_stamps(data, xform, ctx, editor_mode and depth == 0)
	_compile_entities(data.get("entities", []) as Array, xform, ctx, editor_mode and depth == 0)


static func _add_oriented_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, desired_normal: Vector3, uv_w: float, uv_h: float) -> void:
	var n1: Vector3 = (c - a).cross(b - a)
	var n2: Vector3 = (d - a).cross(c - a)
	var area_n: Vector3 = n1 + n2
	if area_n.length_squared() <= 1e-8:
		return
	st.set_normal(desired_normal)
	if area_n.dot(desired_normal) >= 0.0:
		if n1.length_squared() > 1e-8:
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
			st.set_uv(Vector2(uv_w, 0.0)); st.add_vertex(b)
			st.set_uv(Vector2(uv_w, uv_h)); st.add_vertex(c)
		if n2.length_squared() > 1e-8:
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
			st.set_uv(Vector2(uv_w, uv_h)); st.add_vertex(c)
			st.set_uv(Vector2(0.0, uv_h)); st.add_vertex(d)
	else:
		if n2.length_squared() > 1e-8:
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
			st.set_uv(Vector2(0.0, uv_h)); st.add_vertex(d)
			st.set_uv(Vector2(uv_w, uv_h)); st.add_vertex(c)
		if n1.length_squared() > 1e-8:
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
			st.set_uv(Vector2(uv_w, uv_h)); st.add_vertex(c)
			st.set_uv(Vector2(uv_w, 0.0)); st.add_vertex(b)


static func _resolve_door_room(dd: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var mode: String = str(dd.get("mode", "closed_decor"))
	if mode == "fixed_room":
		return load_room(str(dd.get("fixed_room_id", "")))
	if mode == "random_pool":
		var pool: Array = dd.get("room_pool", []) as Array
		var candidates: Array[String] = []
		for p in pool:
			var pid: String = str(p)
			if not load_room(pid).is_empty():
				candidates.append(pid)
		if candidates.is_empty():
			for rinfo in list_saved_rooms():
				candidates.append(str(rinfo["id"]))
		if candidates.is_empty():
			return {}
		var pick: String = candidates[rng.randi_range(0, candidates.size() - 1)]
		return load_room(pick)
	return {}


static func _find_ramp_above_solid(data: Dictionary, open_set: Dictionary, solid_c: Vector3i) -> Dictionary:
	var max_scan: int = mini(MAX_CELL.y, solid_c.y + 3)
	for cy in range(solid_c.y + 1, max_scan + 1):
		var check_c := Vector3i(solid_c.x, cy, solid_c.z)
		if open_set.has(voxel_key(check_c)):
			var rd: Dictionary = get_face_ramp(data, check_c, Vector3i(0, -1, 0))
			if not rd.is_empty():
				return {"cell": check_c, "ramp": rd}
			return {}
	return {}


static func _sample_ramp_y_at_xz(ramp_cell: Vector3i, ramp: Dictionary, wx: float, wz: float) -> float:
	var dir_a: Array = ramp.get("dir", [0, -1]) as Array
	var dx: int = int(dir_a[0]) if dir_a.size() >= 2 else 0
	var dz: int = int(dir_a[1]) if dir_a.size() >= 2 else -1
	var low_y: float = float(ramp.get("low_y", float(ramp_cell.y) * LAYER_HEIGHT))
	var high_y: float = float(ramp.get("high_y", low_y + 0.5))
	var fx: float = clampf((wx - float(ramp_cell.x) * CELL_SIZE) / CELL_SIZE, 0.0, 1.0)
	var fz: float = clampf((wz - float(ramp_cell.z) * CELL_SIZE) / CELL_SIZE, 0.0, 1.0)
	var t: float = fx if dx == 1 else (1.0 - fx if dx == -1 else (fz if dz == 1 else 1.0 - fz))
	return lerpf(low_y, high_y, t)


static func _compute_ramp_quad(cell: Vector3i, ramp: Dictionary) -> Dictionary:
	var bx: float = float(cell.x) * CELL_SIZE
	var bz: float = float(cell.z) * CELL_SIZE
	var dir_a: Array = ramp.get("dir", [0, -1]) as Array
	var dx: int = int(dir_a[0]) if dir_a.size() >= 2 else 0
	var dz: int = int(dir_a[1]) if dir_a.size() >= 2 else -1
	var low_y: float = float(ramp.get("low_y", float(cell.y) * LAYER_HEIGHT))
	var high_y: float = float(ramp.get("high_y", low_y + 0.5))
	var corner_y := func(ix: int, iz: int) -> float:
		var t: float = float(ix) if dx == 1 else (float(1 - ix) if dx == -1 else (float(iz) if dz == 1 else float(1 - iz)))
		return lerpf(low_y, high_y, t)
	var p0 := Vector3(bx, corner_y.call(0, 0), bz)
	var p1 := Vector3(bx, corner_y.call(0, 1), bz + CELL_SIZE)
	var p2 := Vector3(bx + CELL_SIZE, corner_y.call(1, 1), bz + CELL_SIZE)
	var p3 := Vector3(bx + CELL_SIZE, corner_y.call(1, 0), bz)
	var u_ax: Vector3 = p1 - p0
	var v_ax: Vector3 = p3 - p0
	var in_n: Vector3 = (p2 - p0).cross(p1 - p0).normalized()
	if in_n.y < 0.0:
		in_n = -in_n
	return {
		"p0": p0, "p1": p1, "p2": p2, "p3": p3,
		"u_axis": u_ax, "v_axis": v_ax, "in_normal": in_n,
		"center": (p0 + p2) * 0.5,
		"low_y": low_y, "high_y": high_y,
		"base_y": minf(low_y, float(cell.y) * LAYER_HEIGHT),
	}


static func _compute_face_quad(cell: Vector3i, n: Vector3i, offset_steps: int = 0) -> Dictionary:
	var bx: float = float(cell.x) * CELL_SIZE
	var by: float = float(cell.y) * LAYER_HEIGHT
	var bz: float = float(cell.z) * CELL_SIZE
	var u_ax := Vector3.ZERO
	var v_ax := Vector3.ZERO
	var p0 := Vector3.ZERO
	if n == Vector3i(0, -1, 0): # Floor (+Y normal)
		p0 = Vector3(bx, by, bz)
		u_ax = Vector3(CELL_SIZE, 0.0, 0.0)
		v_ax = Vector3(0.0, 0.0, CELL_SIZE)
		# Note: swap u/v so u x v = +Y
		u_ax = Vector3(0.0, 0.0, CELL_SIZE)
		v_ax = Vector3(CELL_SIZE, 0.0, 0.0)
	elif n == Vector3i(0, 1, 0): # Ceiling (-Y normal)
		p0 = Vector3(bx, by + LAYER_HEIGHT, bz)
		u_ax = Vector3(CELL_SIZE, 0.0, 0.0)
		v_ax = Vector3(0.0, 0.0, CELL_SIZE)
	elif n == Vector3i(0, 0, -1): # North wall (+Z normal)
		p0 = Vector3(bx, by, bz)
		u_ax = Vector3(CELL_SIZE, 0.0, 0.0)
		v_ax = Vector3(0.0, LAYER_HEIGHT, 0.0)
	elif n == Vector3i(0, 0, 1): # South wall (-Z normal)
		p0 = Vector3(bx + CELL_SIZE, by, bz + CELL_SIZE)
		u_ax = Vector3(-CELL_SIZE, 0.0, 0.0)
		v_ax = Vector3(0.0, LAYER_HEIGHT, 0.0)
	elif n == Vector3i(-1, 0, 0): # West wall (+X normal)
		p0 = Vector3(bx, by, bz + CELL_SIZE)
		u_ax = Vector3(0.0, 0.0, -CELL_SIZE)
		v_ax = Vector3(0.0, LAYER_HEIGHT, 0.0)
	else: # East wall (-X normal)
		p0 = Vector3(bx + CELL_SIZE, by, bz)
		u_ax = Vector3(0.0, 0.0, CELL_SIZE)
		v_ax = Vector3(0.0, LAYER_HEIGHT, 0.0)
	var sh: Vector3 = get_face_offset_world(n, offset_steps)
	p0 += sh
	var p1: Vector3 = p0 + u_ax
	var p2: Vector3 = p0 + u_ax + v_ax
	var p3: Vector3 = p0 + v_ax
	var in_n: Vector3 = -Vector3(n)
	return {
		"p0": p0, "p1": p1, "p2": p2, "p3": p3,
		"u_axis": u_ax, "v_axis": v_ax, "in_normal": in_n,
		"center": (p0 + p2) * 0.5,
	}


static func _compute_edge_trim_steps(data: Dictionary, open_set: Dictionary, doorway_skip: Dictionary, cell: Vector3i, n: Vector3i, d_edge: Vector3i) -> int:
	# Rule A: Neighboring recessed/pulled-out (+off_steps) wall facing across a passage trims protruding alcove walls/ceilings back flush.
	var c_front: Vector3i = cell + d_edge
	var c_wall: Vector3i = c_front + n
	if open_set.has(voxel_key(c_front)) and open_set.has(voxel_key(c_wall)) and not doorway_skip.has(face_key(c_wall, -d_edge)):
		var adj_s: int = get_face_offset_steps(data, c_wall, -d_edge)
		if adj_s > 0:
			return adj_s
	# Rule B: Same-cell inward-pushed (-off_steps) orthogonal face trims this face inward so walls/floors never overhang behind protrusions.
	if not open_set.has(voxel_key(cell + d_edge)) and not doorway_skip.has(face_key(cell, d_edge)):
		var ortho_s: int = get_face_offset_steps(data, cell, d_edge)
		if ortho_s < 0:
			return -ortho_s
	return 0


static func _compute_edge_extend_steps(data: Dictionary, open_set: Dictionary, doorway_skip: Dictionary, cell: Vector3i, _n: Vector3i, off_steps: int, d_edge: Vector3i) -> int:
	if off_steps > 0 and not open_set.has(voxel_key(cell + d_edge)) and not doorway_skip.has(face_key(cell, d_edge)):
		var ortho_s: int = get_face_offset_steps(data, cell, d_edge)
		if ortho_s > 0:
			return ortho_s
	return 0


static func _compute_face_quad_trimmed(data: Dictionary, open_set: Dictionary, doorway_skip: Dictionary, cell: Vector3i, n: Vector3i, offset_steps: int) -> Dictionary:
	var q: Dictionary = _compute_face_quad(cell, n, offset_steps)
	var p0: Vector3 = q["p0"] as Vector3
	var p1: Vector3 = q["p1"] as Vector3
	var p2: Vector3 = q["p2"] as Vector3
	var p3: Vector3 = q["p3"] as Vector3
	var u_ax: Vector3 = q["u_axis"] as Vector3
	var v_ax: Vector3 = q["v_axis"] as Vector3
	var in_n: Vector3 = q["in_normal"] as Vector3
	var u_dir := Vector3i(signi(roundi(u_ax.x)), signi(roundi(u_ax.y)), signi(roundi(u_ax.z)))
	var v_dir := Vector3i(signi(roundi(v_ax.x)), signi(roundi(v_ax.y)), signi(roundi(v_ax.z)))

	var t_u0: int = _compute_edge_trim_steps(data, open_set, doorway_skip, cell, n, -u_dir)
	var t_u1: int = _compute_edge_trim_steps(data, open_set, doorway_skip, cell, n, u_dir)
	var t_v0: int = _compute_edge_trim_steps(data, open_set, doorway_skip, cell, n, -v_dir)
	var t_v1: int = _compute_edge_trim_steps(data, open_set, doorway_skip, cell, n, v_dir)

	var e_u0: int = _compute_edge_extend_steps(data, open_set, doorway_skip, cell, n, offset_steps, -u_dir)
	var e_u1: int = _compute_edge_extend_steps(data, open_set, doorway_skip, cell, n, offset_steps, u_dir)
	var e_v0: int = _compute_edge_extend_steps(data, open_set, doorway_skip, cell, n, offset_steps, -v_dir)
	var e_v1: int = _compute_edge_extend_steps(data, open_set, doorway_skip, cell, n, offset_steps, v_dir)

	var s_u0: int = t_u0 - e_u0
	var s_u1: int = t_u1 - e_u1
	var s_v0: int = t_v0 - e_v0
	var s_v1: int = t_v1 - e_v1
	if s_u0 + s_u1 >= MICRO_GRID_DIV or s_v0 + s_v1 >= MICRO_GRID_DIV:
		return {"degenerate": true}

	var d_u0: Vector3 = get_face_offset_world(u_dir, s_u0)
	var d_u1: Vector3 = get_face_offset_world(-u_dir, s_u1)
	var d_v0: Vector3 = get_face_offset_world(v_dir, s_v0)
	var d_v1: Vector3 = get_face_offset_world(-v_dir, s_v1)

	p0 += d_u0 + d_v0
	p1 += d_u1 + d_v0
	p2 += d_u1 + d_v1
	p3 += d_u0 + d_v1
	return {
		"p0": p0, "p1": p1, "p2": p2, "p3": p3,
		"u_axis": p1 - p0, "v_axis": p3 - p0, "in_normal": in_n,
		"center": (p0 + p2) * 0.5,
		"u_dir": u_dir, "v_dir": v_dir,
		"degenerate": false,
		"ext_edges": {-u_dir: e_u0 > 0, u_dir: e_u1 > 0, -v_dir: e_v0 > 0, v_dir: e_v1 > 0},
	}


static func compute_face_quad_live(data: Dictionary, cell: Vector3i, n: Vector3i, open_set: Dictionary = {}) -> Dictionary:
	var os: Dictionary = open_set if not open_set.is_empty() else build_open_set(data)
	var off_steps: int = get_face_offset_steps(data, cell, n)
	var q: Dictionary = _compute_face_quad_trimmed(data, os, {}, cell, n, off_steps)
	if bool(q.get("degenerate", false)):
		return _compute_face_quad(cell, n, off_steps)
	return q


static func _add_pickable_face(parent: Node3D, c: Vector3i, n: Vector3i, quad: Dictionary, xform: Transform3D) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = PICK_FACE_LAYER
	sb.collision_mask = 0
	var in_n: Vector3 = (xform.basis * (quad["in_normal"] as Vector3)).normalized()
	sb.set_meta("voxel_cell", c)
	sb.set_meta("voxel_normal", n)
	sb.set_meta("in_normal", in_n)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var u_w: float = (quad["u_axis"] as Vector3).length()
	var v_w: float = (quad["v_axis"] as Vector3).length()
	bs.size = Vector3(u_w, v_w, 0.04)
	cs.shape = bs
	var u_n: Vector3 = (xform.basis * (quad["u_axis"] as Vector3)).normalized()
	var v_n: Vector3 = (xform.basis * (quad["v_axis"] as Vector3)).normalized()
	sb.transform = Transform3D(Basis(u_n, v_n, in_n).orthonormalized(), xform * (quad["center"] as Vector3))
	sb.add_child(cs)
	parent.add_child(sb)


static func _spawn_door_prop(ctx: Dictionary, dd: Dictionary, door_xf: Transform3D, is_open_portal: bool, editor_mode: bool) -> void:
	var style_id: String = str(dd.get("door_style", "club_neon_door"))
	var style_def: Dictionary = CustomAssetManager.get_door_def(style_id)
	var dw: float = float(style_def.get("width", 1.9))
	var dh: float = float(style_def.get("height", 2.7))
	var dt: float = float(style_def.get("thickness", 0.18))
	var frame_c: Color = ObjectRegistry.parse_color(style_def.get("frame_color", [0.14, 0.16, 0.22]), Color(0.14, 0.16, 0.22))
	var panel_c: Color = ObjectRegistry.parse_color(style_def.get("panel_color", [0.20, 0.22, 0.30]), Color(0.20, 0.22, 0.30))
	var glow_c: Color = ObjectRegistry.parse_color(style_def.get("glow_color", [0.12, 0.90, 1.0]), Color(0.12, 0.90, 1.0))

	var root := Node3D.new()
	root.name = "Door_%s" % str(dd.get("id", "door"))
	root.transform = door_xf
	(ctx["tac_grp"] as Node3D).add_child(root)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = frame_c
	frame_mat.metallic = 0.55
	frame_mat.roughness = 0.35
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = glow_c
	glow_mat.emission_enabled = true
	glow_mat.emission = glow_c
	glow_mat.emission_energy_multiplier = 1.6

	# Frame pillars & header
	for sx in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, dh, dt + 0.08)
		post.mesh = bm
		post.position = Vector3(sx * (dw * 0.5), dh * 0.5, 0.0)
		post.material_override = frame_mat
		root.add_child(post)
	var hdr := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(dw + 0.18, 0.16, dt + 0.10)
	hdr.mesh = hm
	hdr.position = Vector3(0.0, dh + 0.08, 0.0)
	hdr.material_override = glow_mat
	root.add_child(hdr)

	if not is_open_portal:
		var custom_model: String = str(style_def.get("model", ""))
		if custom_model != "":
			var vis: Dictionary = ObjectRegistry.build_mesh_visual({
				"model": custom_model,
				"texture": str(style_def.get("texture", "")),
				"normal_texture": str(style_def.get("normal_texture", "")),
				"size": [dw - 0.14, dh, dt],
				"tint": [panel_c.r, panel_c.g, panel_c.b, panel_c.a],
			}, BoxMesh.new(), true)
			root.add_child(vis["mesh_instance"] as MeshInstance3D)
		else:
			var leaf := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(dw - 0.14, dh, dt)
			leaf.mesh = lm
			leaf.position = Vector3(0.0, dh * 0.5, 0.0)
			var lmat := StandardMaterial3D.new()
			lmat.albedo_color = panel_c
			if panel_c.a < 0.99:
				lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			lmat.roughness = 0.30
			lmat.metallic = 0.35
			leaf.material_override = lmat
			root.add_child(leaf)
		# Closed door collision
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(dw, dh, dt)
		cs.shape = bs
		cs.position = Vector3(0.0, dh * 0.5, 0.0)
		sb.add_child(cs)
		root.add_child(sb)

	if editor_mode:
		_add_entity_pickbox(root, "door", str(dd.get("id", "")), Vector3(dw, dh, 0.45), Vector3(0.0, dh * 0.5, 0.0))
	(ctx["live_nodes"] as Dictionary)["door:%s" % str(dd.get("id", ""))] = root


static func compute_pillar_height(data: Dictionary, base_pos: Vector3, footprint_xz: Vector2, exclude_stamp_id: String = "") -> float:
	var open_set: Dictionary = build_open_set(data)
	var cx: int = floori(base_pos.x / CELL_SIZE)
	var cz: int = floori(base_pos.z / CELL_SIZE)
	var start_cy: int = floori((base_pos.y + 0.05) / LAYER_HEIGHT)
	var ceiling_y: float = base_pos.y + 4.5
	var found_open: bool = false
	for cy in range(start_cy, MAX_CELL.y + 2):
		if open_set.has(voxel_key(Vector3i(cx, cy, cz))):
			found_open = true
		elif found_open:
			var ceil_cell := Vector3i(cx, cy - 1, cz)
			var ceil_off_y: float = get_face_offset_world(Vector3i(0, 1, 0), get_face_offset_steps(data, ceil_cell, Vector3i(0, 1, 0))).y
			ceiling_y = float(cy) * LAYER_HEIGHT + ceil_off_y
			break

	var half_px: float = maxf(footprint_xz.x * 0.48, 0.15)
	var half_pz: float = maxf(footprint_xz.y * 0.48, 0.15)
	for raw_s in (data.get("stamps", []) as Array):
		if not (raw_s is Dictionary):
			continue
		var sd := raw_s as Dictionary
		var sid: String = str(sd.get("id", ""))
		if exclude_stamp_id != "" and sid == exclude_stamp_id:
			continue
		var sk: String = str(sd.get("kind", "low_cover"))
		var sp: Vector3 = arr_to_vec3(sd.get("pos", [0, 0, 0]))
		var def_ssz: Vector3 = get_default_stamp_size(sk)
		var ssz: Vector3 = arr_to_vec3(sd.get("size", [def_ssz.x, def_ssz.y, def_ssz.z]), def_ssz)
		var syaw: float = deg_to_rad(float(sd.get("yaw_deg", 0.0)))
		var rel: Vector3 = Basis(Vector3.UP, -syaw) * Vector3(base_pos.x - sp.x, 0.0, base_pos.z - sp.z)
		if absf(rel.x) < ssz.x * 0.5 + half_px and absf(rel.z) < ssz.z * 0.5 + half_pz:
			if sk == "stairs":
				var t: float = clampf((ssz.z * 0.5 - rel.z) / maxf(ssz.z, 0.01), 0.0, 1.0)
				var under_y: float = sp.y + maxf(0.0, t * ssz.y - 0.18)
				if under_y > base_pos.y + 0.10:
					ceiling_y = minf(ceiling_y, under_y)
			elif sp.y > base_pos.y + 0.05:
				ceiling_y = minf(ceiling_y, sp.y)

	for raw_e in (data.get("entities", []) as Array):
		if not (raw_e is Dictionary):
			continue
		var ed := raw_e as Dictionary
		if not (str(ed.get("kind", "")) in ["furniture", "prop"]):
			continue
		var ep: Vector3 = arr_to_vec3(ed.get("pos", [0, 0, 0]))
		if ep.y > base_pos.y + 0.10 and Vector2(ep.x - base_pos.x, ep.z - base_pos.z).length() < maxf(footprint_xz.x, footprint_xz.y) * 0.5 + 0.55:
			ceiling_y = minf(ceiling_y, ep.y)

	return maxf(0.25, ceiling_y - base_pos.y)


static func _compile_stamps(data: Dictionary, xform: Transform3D, ctx: Dictionary, pickable: bool) -> void:
	for raw_s in (data.get("stamps", []) as Array):
		if not (raw_s is Dictionary):
			continue
		var sd: Dictionary = raw_s as Dictionary
		var kind: String = str(sd.get("kind", "low_cover"))
		var p: Vector3 = arr_to_vec3(sd.get("pos", [0.0, 0.0, 0.0]))
		var yaw: float = deg_to_rad(float(sd.get("yaw_deg", 0.0)))
		var def_sz: Vector3 = get_default_stamp_size(kind)
		var sz: Vector3 = arr_to_vec3(sd.get("size", [def_sz.x, def_sz.y, def_sz.z]), def_sz)
		sz = Vector3(maxf(sz.x, 0.25), maxf(sz.y, 0.25), maxf(sz.z, 0.25))
		var mat_id: String = str(sd.get("mat_id", "dev_cover"))
		var mat: Material = CustomAssetManager.get_material(mat_id)
		var local_xf := Transform3D(Basis(Vector3.UP, yaw), p)
		var world_xf: Transform3D = xform * local_xf
		var id_str: String = str(sd.get("id", ""))
		var live: Dictionary = ctx["live_nodes"] as Dictionary

		match kind:
			"stairs":
				var stair_root := Node3D.new()
				stair_root.name = "StampStairs_%s" % id_str
				stair_root.transform = world_xf
				(ctx["stair_grp"] as Node3D).add_child(stair_root)
				var steps: int = clampi(roundi(sz.y / 0.24), 2, 24)
				NightclubArenaBuilder._build_flush_steps(stair_root, "Steps", Vector3(0.0, 0.0, sz.z * 0.5), Vector3(0.0, sz.y, -sz.z * 0.5), sz.x, steps, mat)
				if pickable:
					_add_entity_pickbox(stair_root, "stamp", id_str, sz, Vector3(0.0, sz.y * 0.5, 0.0))
					live["stamp:%s" % id_str] = stair_root
			"low_cover":
				var cov_root := Node3D.new()
				cov_root.name = "StampCover_%s" % id_str
				cov_root.transform = world_xf
				(ctx["cover_grp"] as Node3D).add_child(cov_root)
				if bool(sd.get("is_ramp", false)):
					_add_ramp_wedge_box(cov_root, "Body", sz, mat)
				else:
					_add_xform_box(cov_root, "Body", sz, Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5, 0.0)), mat)
				_add_cover_marker(ctx["cover_spots_root"] as Node3D, world_xf * Vector3(0.0, 0.0, sz.z * 0.5 + 0.55))
				if pickable:
					_add_entity_pickbox(cov_root, "stamp", id_str, sz + Vector3(0.05, 0.05, 0.05), Vector3(0.0, sz.y * 0.5, 0.0))
					live["stamp:%s" % id_str] = cov_root
			"wall_block":
				var wb_root := Node3D.new()
				wb_root.name = "StampWall_%s" % id_str
				wb_root.transform = world_xf
				(ctx["wall_grp"] as Node3D).add_child(wb_root)
				if bool(sd.get("is_ramp", false)):
					_add_ramp_wedge_box(wb_root, "Body", sz, mat)
				else:
					_add_xform_box(wb_root, "Body", sz, Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5, 0.0)), mat)
				_add_cover_marker(ctx["cover_spots_root"] as Node3D, world_xf * Vector3(0.0, 0.0, sz.z * 0.5 + 0.6))
				if pickable:
					_add_entity_pickbox(wb_root, "stamp", id_str, sz, Vector3(0.0, sz.y * 0.5, 0.0))
					live["stamp:%s" % id_str] = wb_root
			"pillar":
				var pil_root := Node3D.new()
				pil_root.name = "StampPillar_%s" % id_str
				pil_root.transform = world_xf
				(ctx["wall_grp"] as Node3D).add_child(pil_root)
				if bool(sd.get("auto_ceiling", true)):
					sz.y = compute_pillar_height(data, p, Vector2(sz.x, sz.z), id_str)
				_add_xform_box(pil_root, "Body", sz, Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5, 0.0)), mat)
				_add_cover_marker(ctx["cover_spots_root"] as Node3D, world_xf * Vector3(0.0, 0.0, sz.z * 0.5 + 0.55))
				if pickable:
					_add_entity_pickbox(pil_root, "stamp", id_str, Vector3(sz.x, minf(sz.y, 4.5), sz.z), Vector3(0.0, minf(sz.y, 4.5) * 0.5, 0.0))
					live["stamp:%s" % id_str] = pil_root
			"destructible_wall":
				var dw := DestructibleWall.new()
				dw.name = "StampDestr_%s" % id_str
				dw.position = world_xf.origin + Vector3(0.0, sz.y * 0.5, 0.0)
				dw.rotation.y = world_xf.basis.get_euler().y
				(ctx["cover_grp"] as Node3D).add_child(dw)
				dw.configure(sz, DestructibleWall.WallKind.DRYWALL, mat)
				if pickable:
					_add_entity_pickbox(dw, "stamp", id_str, sz + Vector3(0.05, 0.05, 0.05), Vector3.ZERO)
					live["stamp:%s" % id_str] = dw
			"stage_riser":
				var stg_root := Node3D.new()
				stg_root.name = "StampRiser_%s" % id_str
				stg_root.transform = world_xf
				(ctx["plat_grp"] as Node3D).add_child(stg_root)
				if bool(sd.get("is_ramp", false)):
					_add_ramp_wedge_box(stg_root, "Body", sz, mat)
				else:
					_add_xform_box(stg_root, "Body", sz, Transform3D(Basis.IDENTITY, Vector3(0.0, sz.y * 0.5, 0.0)), mat)
				if pickable:
					_add_entity_pickbox(stg_root, "stamp", id_str, sz, Vector3(0.0, sz.y * 0.5, 0.0))
					live["stamp:%s" % id_str] = stg_root


static func _compile_entities(entities: Array, xform: Transform3D, ctx: Dictionary, pickable: bool) -> void:
	var layer_vis: Dictionary = ctx["layer_vis"] as Dictionary
	var show_lights: bool = bool(layer_vis.get("lights", true))
	var show_props: bool = bool(layer_vis.get("props", true))
	var show_spawns: bool = bool(layer_vis.get("spawns", true))
	var live: Dictionary = ctx["live_nodes"] as Dictionary

	for raw_e in entities:
		if not (raw_e is Dictionary):
			continue
		var ed: Dictionary = raw_e as Dictionary
		var eid: String = str(ed.get("id", ""))
		var kind: String = str(ed.get("kind", ""))
		var p: Vector3 = arr_to_vec3(ed.get("pos", [0.0, 0.0, 0.0]))
		var yaw: float = deg_to_rad(float(ed.get("yaw_deg", 0.0)))
		var sc: float = maxf(0.15, float(ed.get("scale", 1.0)))
		var sc_vec: Vector3 = arr_to_vec3(ed.get("scale_vec", [sc, sc, sc]), Vector3(sc, sc, sc))
		sc_vec = Vector3(maxf(sc_vec.x, 0.15), maxf(sc_vec.y, 0.15), maxf(sc_vec.z, 0.15))
		var local_xf := Transform3D(Basis(Vector3.UP, yaw), p)
		var world_xf: Transform3D = xform * local_xf
		var world_p: Vector3 = world_xf.origin
		var world_yaw: float = world_xf.basis.get_euler().y

		match kind:
			"spawn_player":
				ctx["player_spawn"] = world_p
				if pickable and show_spawns:
					var b_sp: Node3D = _spawn_editor_badge(ctx["fx_grp"] as Node3D, "entity", eid, world_p + Vector3.UP * 0.9, Color(0.18, 1.0, 0.45), "PLAYER\nSPAWN", 0.9)
					live["entity:%s" % eid] = b_sp
			"spawn_enemy":
				var sp_root := ctx["spawn_points_root"] as Node3D
				var sp_round: int = maxi(0, int(ed.get("round", 0)))
				if sp_root != null:
					var mk := Marker3D.new()
					mk.name = "CustomEnemySpawn_%s" % eid
					mk.position = world_p
					mk.set_meta("archetype", str(ed.get("archetype", "auto")))
					mk.set_meta("round", sp_round)
					sp_root.add_child(mk)
				if pickable and show_spawns:
					var en_lbl: String = ("ENEMY\nR%d" % sp_round) if sp_round > 0 else "ENEMY\nSPAWN"
					var b_en: Node3D = _spawn_editor_badge(ctx["fx_grp"] as Node3D, "entity", eid, world_p + Vector3.UP * 0.9, Color(1.0, 0.25, 0.22), en_lbl, 0.9)
					live["entity:%s" % eid] = b_en
			"spawn_civilian":
				(ctx["dance_spots"] as Array[Vector3]).append(world_p)
				if pickable and show_spawns:
					var b_cv: Node3D = _spawn_editor_badge(ctx["fx_grp"] as Node3D, "entity", eid, world_p + Vector3.UP * 0.9, Color(0.95, 0.72, 0.22), "DANCER\nZONE", 0.9)
					live["entity:%s" % eid] = b_cv
			"alarm":
				ctx["alarm_pos"] = world_p
				var al_wrap := Node3D.new()
				al_wrap.name = "AlarmWrap_%s" % eid
				al_wrap.position = world_p
				al_wrap.rotation.y = world_yaw
				(ctx["tac_grp"] as Node3D).add_child(al_wrap)
				NightclubArenaBuilder._build_alarm_console(al_wrap, al_wrap, Vector3.ZERO, CustomAssetManager.get_material("dev_wall"))
				if pickable:
					_add_entity_pickbox(al_wrap, "entity", eid, Vector3(1.2, 1.8, 1.0), Vector3(0.0, 0.9, 0.0))
					live["entity:%s" % eid] = al_wrap
			"elevator":
				ctx["exit_door_pos"] = world_p - world_xf.basis.z * 1.4
				var cab: ElevatorCabin = ElevatorCabin.build_at(ctx["tac_grp"] as Node3D, world_p, int(ed.get("floor_num", 1)), CustomAssetManager.get_material("dev_wall"))
				cab.rotation.y = world_yaw
				ctx["elevator_cabin"] = cab
				if pickable:
					_add_entity_pickbox(cab, "entity", eid, Vector3(2.8, 3.0, 2.8), Vector3(0.0, 1.5, 0.0))
					live["entity:%s" % eid] = cab
			"atm":
				ctx["has_atm"] = true
				ctx["atm_pos"] = world_p
				var atm_wrap := Node3D.new()
				atm_wrap.name = "ATMWrap_%s" % eid
				atm_wrap.position = world_p
				atm_wrap.rotation.y = world_yaw
				(ctx["tac_grp"] as Node3D).add_child(atm_wrap)
				NightclubArenaBuilder._build_club_atm(atm_wrap, atm_wrap, Vector3.ZERO, CustomAssetManager.get_material("dev_wall"))
				if pickable:
					_add_entity_pickbox(atm_wrap, "entity", eid, Vector3(1.1, 2.0, 0.9), Vector3(0.0, 1.0, 0.0))
					live["entity:%s" % eid] = atm_wrap
			"medkit":
				(ctx["medkit_spots"] as Array[Vector3]).append(world_p)
				if pickable:
					var b_mk: Node3D = _spawn_editor_badge(ctx["fx_grp"] as Node3D, "entity", eid, world_p + Vector3.UP * 0.45, Color(0.2, 1.0, 0.4), "MEDKIT")
					live["entity:%s" % eid] = b_mk
			"armor":
				(ctx["armor_spots"] as Array[Vector3]).append(world_p)
				if pickable:
					var b_ar: Node3D = _spawn_editor_badge(ctx["fx_grp"] as Node3D, "entity", eid, world_p + Vector3.UP * 0.45, Color(0.3, 0.7, 1.0), "ARMOR")
					live["entity:%s" % eid] = b_ar
			"light":
				if show_lights:
					var lcol: Color = ObjectRegistry.parse_color(ed.get("color", [0.9, 0.3, 1.0]), Color(0.9, 0.3, 1.0))
					var le: float = float(ed.get("energy", 2.8))
					var lr: float = float(ed.get("range", 16.0))
					var cast_sh: bool = bool(ed.get("cast_shadows", true))
					var l_wrap := Node3D.new()
					l_wrap.name = "LightWrap_%s" % eid
					l_wrap.position = world_p
					(ctx["fx_grp"] as Node3D).add_child(l_wrap)
					NightclubArenaBuilder._spawn_beat_light(l_wrap, "CustomLight_%s" % eid, Vector3.ZERO, lcol, le, lr)
					for lc in l_wrap.get_children():
						if lc is OmniLight3D:
							var ol := lc as OmniLight3D
							ol.shadow_enabled = cast_sh
							ol.shadow_bias = 0.08
							ol.shadow_normal_bias = 1.2
							ol.omni_attenuation = 1.35
							ol.distance_fade_enabled = true
							ol.distance_fade_begin = 24.0
							ol.distance_fade_shadow = 16.0
							ol.distance_fade_length = 8.0
							ol.set_meta("base_energy", ol.light_energy)
							if not ol.is_in_group("club_beat_lights"):
								ol.add_to_group("club_beat_lights")
					if pickable:
						_spawn_editor_badge(l_wrap, "entity", eid, Vector3.ZERO, lcol, "LIGHT")
						live["entity:%s" % eid] = l_wrap
			"neon_strip":
				if show_lights:
					var ncol: Color = ObjectRegistry.parse_color(ed.get("color", [0.15, 0.90, 1.0]), Color(0.15, 0.90, 1.0))
					var n_en: float = float(ed.get("energy", 3.4))
					var n_rng: float = float(ed.get("range", 9.5))
					var n_sh: bool = bool(ed.get("cast_shadows", true))
					var n_wrap := Node3D.new()
					n_wrap.name = "NeonWrap_%s" % eid
					n_wrap.position = world_p
					n_wrap.rotation.y = world_yaw
					n_wrap.scale = sc_vec
					(ctx["fx_grp"] as Node3D).add_child(n_wrap)
					NightclubArenaBuilder._add_neon_strip(n_wrap, Vector3.ZERO, Vector3(2.2, 0.08, 0.14), ncol)
					var sl := SpotLight3D.new()
					sl.name = "NeonStripLight"
					sl.position = Vector3(0.0, -0.10, 0.0)
					sl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
					sl.light_color = ncol
					sl.light_energy = n_en
					sl.spot_range = n_rng
					sl.spot_angle = 78.0
					sl.spot_attenuation = 1.05
					sl.shadow_enabled = n_sh
					sl.shadow_bias = 0.08
					sl.shadow_normal_bias = 1.2
					sl.distance_fade_enabled = true
					sl.distance_fade_begin = 22.0
					sl.distance_fade_shadow = 15.0
					sl.distance_fade_length = 8.0
					sl.set_meta("base_energy", n_en)
					sl.add_to_group("club_beat_lights")
					n_wrap.add_child(sl)
					if pickable:
						_add_entity_pickbox(n_wrap, "entity", eid, Vector3(2.2, 0.35, 0.35), Vector3.ZERO)
						live["entity:%s" % eid] = n_wrap
			"light_ray":
				if show_lights:
					var rcol: Color = ObjectRegistry.parse_color(ed.get("color", [0.2, 0.85, 1.0]), Color(0.2, 0.85, 1.0))
					var piv := Node3D.new()
					piv.name = "CustomRay_%s" % eid
					piv.position = world_p
					piv.rotation = Vector3(0.25, world_yaw, 0.0)
					piv.set_meta("base_pitch", 0.25)
					piv.set_meta("base_yaw", world_yaw)
					piv.set_meta("sweep_speed", 0.85)
					piv.set_meta("sweep_amp", 0.25)
					piv.set_meta("band_idx", 0)
					piv.set_meta("base_intensity", 0.28)
					piv.add_to_group("club_light_rays")
					var cone := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 0.14
					cm.bottom_radius = 1.65 * sc_vec.x
					cm.height = 5.4 * sc_vec.y
					cm.cap_top = false
					cm.cap_bottom = false
					cone.mesh = cm
					cone.position = Vector3(0.0, -2.7 * sc_vec.y, 0.0)
					var smat := ShaderMaterial.new()
					smat.shader = NightclubArenaBuilder._get_light_ray_shader()
					smat.set_shader_parameter("ray_color", rcol)
					smat.set_shader_parameter("intensity", 0.28)
					cone.material_override = smat
					cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					cone.visibility_range_end = 36.0
					piv.add_child(cone)
					(ctx["fx_grp"] as Node3D).add_child(piv)
					if pickable:
						_spawn_editor_badge(piv, "entity", eid, Vector3.ZERO, rcol, "RAY")
						live["entity:%s" % eid] = piv
			"smoke":
				if show_lights:
					var scol: Color = ObjectRegistry.parse_color(ed.get("color", [0.85, 0.25, 0.95]), Color(0.85, 0.25, 0.95))
					var sm_wrap := Node3D.new()
					sm_wrap.name = "SmokeWrap_%s" % eid
					sm_wrap.position = world_p
					(ctx["fx_grp"] as Node3D).add_child(sm_wrap)
					var sm := NightclubArenaBuilder.create_smoke_emitter("CustomSmoke_%s" % eid, Vector3.ZERO, scol, 0, 3.6 * sc, 10)
					sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					sm.visibility_range_end = 28.0
					sm.visibility_range_end_margin = 6.0
					sm.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
					sm_wrap.add_child(sm)
					if pickable:
						_spawn_editor_badge(sm_wrap, "entity", eid, Vector3.ZERO, scol, "SMOKE")
						live["entity:%s" % eid] = sm_wrap
			"furniture":
				if show_props:
					var fdef: Dictionary = ObjectRegistry.get_furniture_by_id(str(ed.get("asset_id", "")))
					if not fdef.is_empty():
						var fp: FurnitureProp = FurnitureProp.spawn_from_def(ctx["physics_props_root"] as Node3D, fdef, world_p, world_yaw)
						if fp != null:
							fp.scale = sc_vec
							if pickable:
								_add_entity_pickbox(fp, "entity", eid, Vector3(1.4, 1.1, 1.4), Vector3(0.0, 0.55, 0.0))
								live["entity:%s" % eid] = fp
			"throwable":
				if show_props:
					var tdef: Dictionary = ObjectRegistry.get_throwable_by_id(str(ed.get("asset_id", "")))
					if not tdef.is_empty():
						var rb: RigidBody3D = ThrowableProp.spawn_from_def(ctx["physics_props_root"] as Node3D, tdef, world_p, false, world_yaw)
						if rb != null and pickable:
							rb.freeze = true
							rb.scale = sc_vec
							_add_entity_pickbox(rb, "entity", eid, Vector3(0.55, 0.60, 0.55), Vector3.ZERO)
							live["entity:%s" % eid] = rb
			"prop":
				if show_props:
					var pdef: Dictionary = CustomAssetManager.get_prop_def(str(ed.get("asset_id", "")))
					if not pdef.is_empty():
						var pnode := _spawn_custom_prop(ctx["physics_props_root"] as Node3D, pdef, world_p, world_yaw, sc_vec, pickable)
						if pnode != null and pickable:
							_add_entity_pickbox(pnode, "entity", eid, Vector3(1.1, 1.1, 1.1), Vector3(0.0, 0.55, 0.0))
							live["entity:%s" % eid] = pnode


static func _spawn_custom_prop(parent: Node3D, def: Dictionary, world_p: Vector3, yaw: float, sc_vec: Vector3, freeze_phys: bool) -> Node3D:
	var vis: Dictionary = ObjectRegistry.build_mesh_visual(def, BoxMesh.new(), true)
	var mi := vis["mesh_instance"] as MeshInstance3D
	mi.visibility_range_end = 32.0
	mi.visibility_range_end_margin = 5.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wsize: Vector3 = vis["world_size"] as Vector3
	var use_phys: bool = bool(def.get("physics_body", false))
	var root: Node3D
	if use_phys:
		var rb := RigidBody3D.new()
		rb.mass = 4.0
		rb.freeze = freeze_phys
		rb.sleeping = true
		root = rb
	else:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var obs := NavigationObstacle3D.new()
		obs.name = "NavObstacle"
		obs.affect_navigation_mesh = true
		obs.carve_navigation_mesh = true
		obs.height = maxf(wsize.y, 1.5)
		obs.avoidance_enabled = true
		obs.radius = maxf(maxf(wsize.x, wsize.z) * 0.5, 0.35)
		var hx: float = maxf(wsize.x * 0.5 + 0.14, 0.30)
		var hz: float = maxf(wsize.z * 0.5 + 0.14, 0.30)
		obs.vertices = PackedVector3Array([
			Vector3(-hx, 0.0, -hz),
			Vector3(hx, 0.0, -hz),
			Vector3(hx, 0.0, hz),
			Vector3(-hx, 0.0, hz),
		])
		sb.add_child(obs)
		root = sb
	root.name = "Prop_%s" % str(def.get("id", "prop"))
	root.position = world_p
	root.rotation.y = yaw
	root.scale = sc_vec
	root.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = wsize
	cs.shape = bs
	cs.position = Vector3(0.0, wsize.y * 0.5, 0.0)
	root.add_child(cs)
	parent.add_child(root)
	return root


static func _add_xform_box(parent: Node3D, node_name: String, size: Vector3, xf: Transform3D, mat: Material) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.transform = xf
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	parent.add_child(sb)
	return sb


static func _add_ramp_wedge_box(parent: Node3D, node_name: String, size: Vector3, mat: Material) -> StaticBody3D:
	var hx: float = size.x * 0.5
	var hy: float = size.y
	var hz: float = size.z * 0.5
	var bfl := Vector3(-hx, 0.0, hz)
	var bfr := Vector3(hx, 0.0, hz)
	var bbl := Vector3(-hx, 0.0, -hz)
	var bbr := Vector3(hx, 0.0, -hz)
	var tbl := Vector3(-hx, hy, -hz)
	var tbr := Vector3(hx, hy, -hz)

	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cp := ConvexPolygonShape3D.new()
	cp.points = PackedVector3Array([bfl, bfr, bbl, bbr, tbl, tbr])
	cs.shape = cp
	sb.add_child(cs)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slope_n: Vector3 = Vector3(0.0, size.z, size.y).normalized()
	_add_oriented_quad(st, bfl, bfr, tbr, tbl, slope_n, size.x, Vector2(size.z, size.y).length())
	_add_oriented_quad(st, bbl, bbr, tbr, tbl, Vector3.FORWARD, size.x, size.y)
	_add_oriented_quad(st, bbl, bfl, bfr, bbr, Vector3.DOWN, size.x, size.z)
	st.set_normal(Vector3.LEFT)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(bfl)
	st.set_uv(Vector2(size.z, 0.0)); st.add_vertex(tbl)
	st.set_uv(Vector2(size.z, size.y)); st.add_vertex(bbl)
	st.set_normal(Vector3.RIGHT)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(bfr)
	st.set_uv(Vector2(size.z, size.y)); st.add_vertex(bbr)
	st.set_uv(Vector2(size.z, 0.0)); st.add_vertex(tbr)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	sb.add_child(mi)
	parent.add_child(sb)
	return sb


static func _add_cover_marker(parent: Node3D, pos: Vector3) -> void:
	if parent == null:
		return
	var mk := Marker3D.new()
	mk.position = pos
	mk.add_to_group("cover_spots")
	parent.add_child(mk)


static func _add_entity_pickbox(parent: Node3D, pick_kind: String, pick_id: String, box_size: Vector3, local_pos: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = PICK_ENTITY_LAYER
	sb.collision_mask = 0
	sb.position = local_pos
	sb.set_meta("pick_kind", pick_kind)
	sb.set_meta("pick_id", pick_id)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)


static func _spawn_editor_badge(parent: Node3D, pick_kind: String, pick_id: String, world_pos: Vector3, col: Color, text_str: String, ground_drop_y: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mi.material_override = mat
	root.add_child(mi)
	if ground_drop_y > 0.05:
		var stem := MeshInstance3D.new()
		var stm := CylinderMesh.new()
		stm.top_radius = 0.025; stm.bottom_radius = 0.025; stm.height = ground_drop_y
		stem.mesh = stm
		stem.position = Vector3(0.0, -ground_drop_y * 0.5, 0.0)
		stem.material_override = mat
		root.add_child(stem)
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.42; rm.bottom_radius = 0.42; rm.height = 0.03
		ring.mesh = rm
		ring.position = Vector3(0.0, -ground_drop_y + 0.02, 0.0)
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.albedo_color = Color(col.r, col.g, col.b, 0.65)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = rmat
		root.add_child(ring)
	var lbl := Label3D.new()
	lbl.text = text_str
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 28
	lbl.outline_size = 5
	lbl.modulate = col
	lbl.position = Vector3(0.0, 0.42, 0.0)
	root.add_child(lbl)
	_add_entity_pickbox(root, pick_kind, pick_id, Vector3(0.75, 0.75, 0.75), Vector3.ZERO)
	parent.add_child(root)
	return root
