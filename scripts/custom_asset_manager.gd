class_name CustomAssetManager
extends RefCounted
## Unified catalog & runtime importer for Level Editor assets:
## 1) Throwables/Models (throwables.json)
## 2) Furniture (furniture.json)
## 3) Wall & Floor Materials with Albedo + Normal Maps (materials.json)
## 4) Doors (doors.json)
## 5) Decorations & Props (props.json)

const MATERIALS_DIR: String = "res://assets/materials"
const MATERIALS_JSON: String = "res://assets/materials/materials.json"
const DOORS_JSON: String = "res://assets/objects/doors.json"
const PROPS_JSON: String = "res://assets/objects/props.json"

static var _loaded: bool = false
static var _materials: Array[Dictionary] = []
static var _doors: Array[Dictionary] = []
static var _props: Array[Dictionary] = []
static var _mat_cache: Dictionary = {}


static func ensure_loaded() -> void:
	if _loaded:
		return
	reload_all()


static func reload_all() -> void:
	_loaded = true
	ObjectRegistry.ensure_loaded()
	_ensure_default_manifests()
	_materials = _load_json_items(MATERIALS_JSON)
	_doors = _load_json_items(DOORS_JSON)
	_props = _load_json_items(PROPS_JSON)
	_mat_cache.clear()


static func clear_all_caches() -> void:
	ObjectRegistry.clear_caches()
	_mat_cache.clear()
	_loaded = false
	reload_all()


static func _ensure_dir(res_dir: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(res_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)


static func _load_json_items(json_path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(json_path):
		return out
	var f: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	if f == null:
		return out
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var items: Variant = (parsed as Dictionary).get("items", [])
		if items is Array:
			for it in (items as Array):
				if it is Dictionary:
					var d: Dictionary = it as Dictionary
					if bool(d.get("enabled", true)):
						out.append(d)
	return out


static func _save_json_items(json_path: String, items: Array[Dictionary], notes: Dictionary = {}) -> bool:
	_ensure_dir(json_path.get_base_dir())
	var existing_notes: Dictionary = notes
	if existing_notes.is_empty() and FileAccess.file_exists(json_path):
		var rf: FileAccess = FileAccess.open(json_path, FileAccess.READ)
		if rf != null:
			var parsed: Variant = JSON.parse_string(rf.get_as_text())
			rf.close()
			if parsed is Dictionary and (parsed as Dictionary).has("_schema_notes"):
				var sn: Variant = (parsed as Dictionary)["_schema_notes"]
				if sn is Dictionary:
					existing_notes = sn as Dictionary
	var payload: Dictionary = {}
	if not existing_notes.is_empty():
		payload["_schema_notes"] = existing_notes
	payload["items"] = items
	var wf: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	if wf == null:
		return false
	wf.store_string(JSON.stringify(payload, "\t"))
	wf.close()
	return true


static func _ensure_default_manifests() -> void:
	_ensure_dir(MATERIALS_DIR)
	_ensure_dir(ObjectRegistry.OBJECTS_DIR)
	if not FileAccess.file_exists(MATERIALS_JSON):
		var def_mats: Array[Dictionary] = [
			{"id": "dev_floor", "enabled": true, "label": "DEV FLOOR GRID", "use_dev_preset": "ground", "albedo_texture": "", "normal_texture": "", "normal_scale": 1.0, "tint": [0.18, 0.22, 0.28], "roughness": 0.42, "metallic": 0.12, "uv_scale": 0.5, "emission": [0.0, 0.0, 0.0], "emission_energy": 0.0},
			{"id": "dev_wall", "enabled": true, "label": "DEV WALL GRID", "use_dev_preset": "wall_press", "albedo_texture": "", "normal_texture": "", "normal_scale": 1.0, "tint": [0.22, 0.20, 0.30], "roughness": 0.55, "metallic": 0.08, "uv_scale": 0.5, "emission": [0.0, 0.0, 0.0], "emission_energy": 0.0},
			{"id": "dev_cover", "enabled": true, "label": "DEV COVER ORANGE", "use_dev_preset": "vault_wall", "albedo_texture": "", "normal_texture": "", "normal_scale": 1.0, "tint": [0.78, 0.44, 0.16], "roughness": 0.48, "metallic": 0.10, "uv_scale": 0.5, "emission": [0.0, 0.0, 0.0], "emission_energy": 0.0},
			{"id": "dev_platform", "enabled": true, "label": "DEV PLATFORM BLUE", "use_dev_preset": "climb_platform", "albedo_texture": "", "normal_texture": "", "normal_scale": 1.0, "tint": [0.18, 0.48, 0.72], "roughness": 0.45, "metallic": 0.15, "uv_scale": 0.5, "emission": [0.0, 0.0, 0.0], "emission_energy": 0.0},
			{"id": "dev_stairs", "enabled": true, "label": "DEV STAIRS", "use_dev_preset": "stairs_ramp", "albedo_texture": "", "normal_texture": "", "normal_scale": 1.0, "tint": [0.34, 0.38, 0.42], "roughness": 0.60, "metallic": 0.10, "uv_scale": 0.5, "emission": [0.0, 0.0, 0.0], "emission_energy": 0.0},
			{"id": "neon_velvet", "enabled": true, "label": "NEON VELVET", "use_dev_preset": "", "albedo_texture": "", "normal_texture": "", "normal_scale": 1.0, "tint": [0.46, 0.09, 0.28], "roughness": 0.76, "metallic": 0.05, "uv_scale": 0.5, "emission": [0.14, 0.02, 0.10], "emission_energy": 0.35},
			{"id": "club_concrete", "enabled": true, "label": "CLUB CONCRETE", "use_dev_preset": "", "albedo_texture": "", "normal_texture": "", "normal_scale": 1.0, "tint": [0.24, 0.25, 0.29], "roughness": 0.82, "metallic": 0.04, "uv_scale": 0.5, "emission": [0.0, 0.0, 0.0], "emission_energy": 0.0},
			{"id": "dark_steel", "enabled": true, "label": "DARK STEEL", "use_dev_preset": "", "albedo_texture": "", "normal_texture": "", "normal_scale": 1.0, "tint": [0.14, 0.17, 0.22], "roughness": 0.28, "metallic": 0.78, "uv_scale": 0.5, "emission": [0.0, 0.0, 0.0], "emission_energy": 0.0},
			{"id": "neon_tile", "enabled": true, "label": "NEON DANCE TILE", "use_dev_preset": "", "albedo_texture": "", "normal_texture": "", "normal_scale": 1.0, "tint": [0.10, 0.78, 0.96], "roughness": 0.18, "metallic": 0.25, "uv_scale": 0.5, "emission": [0.08, 0.65, 0.90], "emission_energy": 0.65},
			{"id": "gold_marble", "enabled": true, "label": "VIP GOLD MARBLE", "use_dev_preset": "", "albedo_texture": "", "normal_texture": "", "normal_scale": 1.0, "tint": [0.86, 0.68, 0.32], "roughness": 0.22, "metallic": 0.45, "uv_scale": 0.5, "emission": [0.12, 0.08, 0.02], "emission_energy": 0.20},
		]
		_save_json_items(MATERIALS_JSON, def_mats, {"how_to_add": "Add wall/floor materials with optional albedo_texture and normal_texture (.png/.jpg/.webp) in res://assets/materials/."})

	if not FileAccess.file_exists(DOORS_JSON):
		var def_doors: Array[Dictionary] = [
			{"id": "club_neon_door", "enabled": true, "label": "CLUB NEON DOOR", "model": "", "texture": "", "normal_texture": "", "frame_color": [0.12, 0.14, 0.20], "panel_color": [0.16, 0.18, 0.26], "glow_color": [0.12, 0.90, 1.0], "width": 1.9, "height": 2.7, "thickness": 0.18},
			{"id": "steel_security_door", "enabled": true, "label": "STEEL SECURITY DOOR", "model": "", "texture": "", "normal_texture": "", "frame_color": [0.18, 0.20, 0.22], "panel_color": [0.28, 0.30, 0.34], "glow_color": [1.0, 0.35, 0.16], "width": 1.9, "height": 2.7, "thickness": 0.22},
			{"id": "vip_velvet_door", "enabled": true, "label": "VIP VELVET DOOR", "model": "", "texture": "", "normal_texture": "", "frame_color": [0.68, 0.52, 0.18], "panel_color": [0.42, 0.08, 0.22], "glow_color": [1.0, 0.78, 0.28], "width": 1.9, "height": 2.7, "thickness": 0.18},
			{"id": "glass_club_door", "enabled": true, "label": "FROSTED GLASS DOOR", "model": "", "texture": "", "normal_texture": "", "frame_color": [0.22, 0.26, 0.32], "panel_color": [0.55, 0.88, 0.98, 0.42], "glow_color": [0.95, 0.22, 0.82], "width": 1.9, "height": 2.7, "thickness": 0.12},
		]
		_save_json_items(DOORS_JSON, def_doors, {"how_to_add": "Door styles used by the Level Editor for room connectors and decorative closed doors."})

	if not FileAccess.file_exists(PROPS_JSON):
		var def_props: Array[Dictionary] = [
			{"id": "dj_turntable", "enabled": true, "label": "DJ TURNTABLE RIG", "model": "", "texture": "", "normal_texture": "", "size": [1.8, 1.05, 0.85], "tint": [0.16, 0.18, 0.24], "roughness": 0.28, "metallic": 0.55, "emission": [0.12, 0.85, 1.0], "emission_energy": 0.55, "destructible": false, "physics_body": false},
			{"id": "neon_sign_bar", "enabled": true, "label": "NEON BAR SIGN", "model": "", "texture": "", "normal_texture": "", "size": [1.6, 0.55, 0.12], "tint": [1.0, 0.18, 0.78], "roughness": 0.20, "metallic": 0.15, "emission": [1.0, 0.18, 0.78], "emission_energy": 1.80, "destructible": true, "physics_body": false},
			{"id": "disco_mirrorball", "enabled": true, "label": "DISCO MIRRORBALL", "model": "", "texture": "", "normal_texture": "", "size": [0.85, 0.85, 0.85], "tint": [0.92, 0.95, 1.0], "roughness": 0.08, "metallic": 0.95, "emission": [0.45, 0.65, 0.95], "emission_energy": 0.45, "destructible": false, "physics_body": false},
			{"id": "speaker_stack", "enabled": true, "label": "SUBWOOFER STACK", "model": "", "texture": "", "normal_texture": "", "size": [0.95, 1.85, 0.80], "tint": [0.12, 0.12, 0.15], "roughness": 0.62, "metallic": 0.20, "emission": [0.16, 0.42, 0.95], "emission_energy": 0.30, "destructible": false, "physics_body": false},
			{"id": "velvet_rope_post", "enabled": true, "label": "VELVET ROPE STANCHION", "model": "", "texture": "", "normal_texture": "", "size": [0.35, 1.02, 0.35], "tint": [0.86, 0.68, 0.22], "roughness": 0.22, "metallic": 0.82, "emission": [0.0, 0.0, 0.0], "emission_energy": 0.0, "destructible": true, "physics_body": true},
			{"id": "champagne_ice_bucket", "enabled": true, "label": "CHAMPAGNE BUCKET", "model": "", "texture": "", "normal_texture": "", "size": [0.36, 0.42, 0.36], "tint": [0.85, 0.88, 0.94], "roughness": 0.15, "metallic": 0.88, "emission": [0.0, 0.0, 0.0], "emission_energy": 0.0, "destructible": false, "physics_body": true},
			{"id": "neon_pillar_lamp", "enabled": true, "label": "NEON TUBE LAMP", "model": "", "texture": "", "normal_texture": "", "size": [0.22, 2.20, 0.22], "tint": [0.18, 0.95, 0.98], "roughness": 0.15, "metallic": 0.10, "emission": [0.18, 0.95, 0.98], "emission_energy": 2.0, "destructible": true, "physics_body": false},
		]
		_save_json_items(PROPS_JSON, def_props, {"how_to_add": "Decorative props and club dressing placed in Freeroam editor mode."})


static func get_materials() -> Array[Dictionary]:
	ensure_loaded()
	return _materials


static func get_material_def(mat_id: String) -> Dictionary:
	ensure_loaded()
	for d in _materials:
		if str(d.get("id", "")) == mat_id:
			return d
	return _materials[0] if not _materials.is_empty() else {}


static func get_doors() -> Array[Dictionary]:
	ensure_loaded()
	return _doors


static func get_door_def(door_id: String) -> Dictionary:
	ensure_loaded()
	for d in _doors:
		if str(d.get("id", "")) == door_id:
			return d
	return _doors[0] if not _doors.is_empty() else {}


static func get_props() -> Array[Dictionary]:
	ensure_loaded()
	return _props


static func get_prop_def(prop_id: String) -> Dictionary:
	ensure_loaded()
	for d in _props:
		if str(d.get("id", "")) == prop_id:
			return d
	return {}


static func get_material(mat_id: String) -> Material:
	ensure_loaded()
	if _mat_cache.has(mat_id):
		return _mat_cache[mat_id] as Material
	var def: Dictionary = get_material_def(mat_id)
	var preset: String = str(def.get("use_dev_preset", ""))
	var albedo_file: String = str(def.get("albedo_texture", ""))
	var norm_file: String = str(def.get("normal_texture", ""))
	var rough_file: String = str(def.get("roughness_texture", ""))
	if preset != "" and albedo_file == "" and norm_file == "" and rough_file == "":
		var dev_m: StandardMaterial3D = null
		match preset:
			"ground":
				dev_m = DevMaterials.ground()
			"wall_press":
				dev_m = DevMaterials.wall_press_surface()
			"vault_wall":
				dev_m = DevMaterials.vault_wall()
			"climb_platform":
				dev_m = DevMaterials.climb_platform()
			"stairs_ramp":
				dev_m = DevMaterials.stairs_ramp()
		if dev_m != null:
			_mat_cache[mat_id] = dev_m
			return dev_m

	var mat := StandardMaterial3D.new()
	mat.albedo_color = ObjectRegistry.parse_color(def.get("tint", [0.5, 0.5, 0.5]), Color(0.5, 0.5, 0.5))
	mat.roughness = float(def.get("roughness", 0.5))
	mat.metallic = float(def.get("metallic", 0.1))
	mat.rim_enabled = true
	mat.rim = 0.38
	mat.rim_tint = 0.55
	var uv_sc: float = maxf(0.05, float(def.get("uv_scale", 0.5)))
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(uv_sc, uv_sc, uv_sc)
	if albedo_file != "":
		var a_tex: Texture2D = _load_tex_smart(albedo_file)
		if a_tex != null:
			mat.albedo_texture = a_tex
			if bool(def.get("pixel_filter", true)):
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if norm_file != "":
		var n_tex: Texture2D = _load_tex_smart(norm_file)
		if n_tex != null:
			mat.normal_enabled = true
			mat.normal_texture = n_tex
			mat.normal_scale = float(def.get("normal_scale", 1.0))
	if rough_file != "":
		var r_tex: Texture2D = _load_tex_smart(rough_file)
		if r_tex != null:
			mat.roughness_texture = r_tex
			mat.roughness = 1.0
	var emit_e: float = float(def.get("emission_energy", 0.0))
	if emit_e > 0.0:
		mat.emission_enabled = true
		mat.emission = ObjectRegistry.parse_color(def.get("emission", [0.0, 0.0, 0.0]), Color.BLACK)
		mat.emission_energy_multiplier = emit_e
	_mat_cache[mat_id] = mat
	return mat


static func _load_tex_smart(file_or_path: String) -> Texture2D:
	var s: String = file_or_path.strip_edges()
	if s == "":
		return null
	if s.begins_with("res://") or s.begins_with("user://"):
		return ObjectRegistry.load_texture(s)
	var mat_p: String = "%s/%s" % [MATERIALS_DIR, s]
	if FileAccess.file_exists(ProjectSettings.globalize_path(mat_p)):
		return ObjectRegistry.load_texture(mat_p)
	var obj_p: String = "%s/%s" % [ObjectRegistry.OBJECTS_DIR, s]
	if FileAccess.file_exists(ProjectSettings.globalize_path(obj_p)):
		return ObjectRegistry.load_texture(obj_p)
	return ObjectRegistry.load_texture(s)


static func resolve_asset_abs_path(file_or_path: String, preferred_dir: String = MATERIALS_DIR) -> String:
	var s: String = file_or_path.strip_edges()
	if s == "":
		return ""
	if s.begins_with("res://") or s.begins_with("user://"):
		return ProjectSettings.globalize_path(s)
	if FileAccess.file_exists(s):
		return s
	var p1: String = ProjectSettings.globalize_path("%s/%s" % [preferred_dir, s])
	if FileAccess.file_exists(p1):
		return p1
	var p2: String = ProjectSettings.globalize_path("%s/%s" % [MATERIALS_DIR, s])
	if FileAccess.file_exists(p2):
		return p2
	var p3: String = ProjectSettings.globalize_path("%s/%s" % [ObjectRegistry.OBJECTS_DIR, s])
	if FileAccess.file_exists(p3):
		return p3
	return p1


static func _load_image_from_asset(file_or_path: String, preferred_dir: String = MATERIALS_DIR) -> Image:
	var abs_p: String = resolve_asset_abs_path(file_or_path, preferred_dir)
	if abs_p == "" or not FileAccess.file_exists(abs_p):
		return null
	var img := Image.new()
	if img.load(abs_p) != OK or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


static func generate_normal_map(albedo_file: String, target_dir: String = MATERIALS_DIR, strength: float = 2.6, invert_y: bool = false) -> String:
	var src_img: Image = _load_image_from_asset(albedo_file, target_dir)
	if src_img == null:
		return ""
	var w: int = src_img.get_width()
	var h: int = src_img.get_height()
	if w < 2 or h < 2:
		return ""
	var luma := PackedFloat32Array()
	luma.resize(w * h)
	for y in range(h):
		var row_o: int = y * w
		for x in range(w):
			var c: Color = src_img.get_pixel(x, y)
			luma[row_o + x] = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	var out_img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	var str_v: float = clampf(strength, 0.25, 10.0)
	var y_sign: float = -1.0 if invert_y else 1.0
	for y in range(h):
		var ym: int = (y - 1 + h) % h
		var yp: int = (y + 1) % h
		for x in range(w):
			var xm: int = (x - 1 + w) % w
			var xp: int = (x + 1) % w
			var tl: float = luma[ym * w + xm]
			var tc: float = luma[ym * w + x]
			var tr: float = luma[ym * w + xp]
			var ml: float = luma[y * w + xm]
			var mr: float = luma[y * w + xp]
			var bl: float = luma[yp * w + xm]
			var bc: float = luma[yp * w + x]
			var br: float = luma[yp * w + xp]
			var dx: float = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)
			var dy: float = (bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)
			var n := Vector3(-dx * str_v, -dy * str_v * y_sign, 1.0).normalized()
			out_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	_ensure_dir(target_dir)
	var base_n: String = albedo_file.get_file().get_basename()
	var out_fn: String = "%s_normal.png" % base_n
	var out_abs: String = ProjectSettings.globalize_path("%s/%s" % [target_dir, out_fn])
	if out_img.save_png(out_abs) != OK:
		return ""
	clear_all_caches()
	return out_fn


static func generate_roughness_map(albedo_file: String, target_dir: String = MATERIALS_DIR, contrast: float = 1.4, base_rough: float = 0.55, invert: bool = false) -> String:
	var src_img: Image = _load_image_from_asset(albedo_file, target_dir)
	if src_img == null:
		return ""
	var w: int = src_img.get_width()
	var h: int = src_img.get_height()
	if w < 1 or h < 1:
		return ""
	var out_img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			var c: Color = src_img.get_pixel(x, y)
			var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			if invert:
				lum = 1.0 - lum
			var rv: float = clampf((lum - 0.5) * contrast + base_rough, 0.05, 0.98)
			out_img.set_pixel(x, y, Color(rv, rv, rv))
	_ensure_dir(target_dir)
	var base_n: String = albedo_file.get_file().get_basename()
	var out_fn: String = "%s_roughness.png" % base_n
	var out_abs: String = ProjectSettings.globalize_path("%s/%s" % [target_dir, out_fn])
	if out_img.save_png(out_abs) != OK:
		return ""
	clear_all_caches()
	return out_fn


static func create_starter_pixel_texture(base_name: String, target_dir: String = MATERIALS_DIR, size_px: int = 64, tint: Color = Color(0.55, 0.60, 0.72)) -> String:
	_ensure_dir(target_dir)
	var clean: String = base_name.strip_edges().to_lower().replace(" ", "_")
	if clean == "":
		clean = "lowpoly_tex_%d" % (Time.get_ticks_msec() % 100000)
	var fn: String = "%s.png" % clean
	var abs_p: String = ProjectSettings.globalize_path("%s/%s" % [target_dir, fn])
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var dark: Color = tint.darkened(0.28)
	var light: Color = tint.lightened(0.14)
	var edge: Color = tint.darkened(0.55)
	for y in range(size_px):
		for x in range(size_px):
			var border: bool = (x == 0 or y == 0 or x == size_px - 1 or y == size_px - 1)
			var chk: bool = ((int(x / 8) + int(y / 8)) % 2) == 0
			img.set_pixel(x, y, edge if border else (light if chk else dark))
	if img.save_png(abs_p) != OK:
		return ""
	clear_all_caches()
	return fn


static func find_aseprite_executable() -> String:
	var local_app: String = OS.get_environment("LOCALAPPDATA")
	var user_prof: String = OS.get_environment("USERPROFILE")
	var candidates: Array[String] = [
		"C:/Program Files (x86)/Steam/steamapps/common/Aseprite/Aseprite.exe",
		"C:/Program Files/Steam/steamapps/common/Aseprite/Aseprite.exe",
		"C:/Program Files/Aseprite/Aseprite.exe",
		"C:/Program Files (x86)/Aseprite/Aseprite.exe",
	]
	if local_app != "":
		candidates.append(local_app.replace("\\", "/") + "/Programs/Aseprite/Aseprite.exe")
	if user_prof != "":
		candidates.append(user_prof.replace("\\", "/") + "/scoop/apps/aseprite/current/aseprite.exe")
	for c in candidates:
		if FileAccess.file_exists(c):
			return c
	return ""


static func open_in_aseprite(file_or_path: String, target_dir: String = MATERIALS_DIR, create_if_missing_name: String = "") -> Dictionary:
	var fn: String = file_or_path.strip_edges()
	var abs_p: String = resolve_asset_abs_path(fn, target_dir) if fn != "" else ""
	if abs_p == "" or not FileAccess.file_exists(abs_p):
		var new_fn: String = create_starter_pixel_texture(create_if_missing_name, target_dir, 64)
		if new_fn == "":
			return {"ok": false, "file": "", "method": "none"}
		fn = new_fn
		abs_p = resolve_asset_abs_path(fn, target_dir)
	var ase_exe: String = find_aseprite_executable()
	if DisplayServer.get_name() == "headless":
		return {"ok": true, "file": fn, "abs_path": abs_p, "method": "aseprite" if ase_exe != "" else "shell"}
	if ase_exe != "":
		var pid: int = OS.create_process(ase_exe, [abs_p], false)
		return {"ok": pid > 0, "file": fn, "abs_path": abs_p, "method": "aseprite"}
	var err: Error = OS.shell_open(abs_p)
	return {"ok": err == OK, "file": fn, "abs_path": abs_p, "method": "shell"}


static func import_external_file(abs_source_path: String, target_res_dir: String = ObjectRegistry.OBJECTS_DIR) -> String:
	var src: String = abs_source_path.strip_edges()
	if src == "" or not FileAccess.file_exists(src):
		return ""
	_ensure_dir(target_res_dir)
	var fname: String = src.get_file()
	if fname == "":
		return ""
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		return ""
	var dst_res: String = "%s/%s" % [target_res_dir, fname]
	var wf: FileAccess = FileAccess.open(dst_res, FileAccess.WRITE)
	if wf == null:
		return ""
	wf.store_buffer(bytes)
	wf.close()
	clear_all_caches()
	return fname


static func list_category(cat: String) -> Array[Dictionary]:
	ensure_loaded()
	match cat:
		"throwables":
			return ObjectRegistry.get_throwables()
		"furniture":
			return ObjectRegistry.get_furniture()
		"materials":
			return _materials
		"doors":
			return _doors
		"props":
			return _props
	return []


static func upsert_entry(cat: String, entry: Dictionary) -> bool:
	ensure_loaded()
	var eid: String = str(entry.get("id", "")).strip_edges()
	if eid == "":
		return false
	entry["id"] = eid
	if not entry.has("enabled"):
		entry["enabled"] = true
	var arr: Array[Dictionary] = list_category(cat).duplicate(true)
	var replaced: bool = false
	for i in range(arr.size()):
		if str(arr[i].get("id", "")) == eid:
			arr[i] = entry
			replaced = true
			break
	if not replaced:
		arr.append(entry)
	return _commit_category(cat, arr)


static func delete_entry(cat: String, id: String) -> bool:
	ensure_loaded()
	var arr: Array[Dictionary] = list_category(cat).duplicate(true)
	var next_arr: Array[Dictionary] = []
	var removed: bool = false
	for d in arr:
		if str(d.get("id", "")) == id:
			removed = true
			continue
		next_arr.append(d)
	if not removed:
		return false
	return _commit_category(cat, next_arr)


static func _commit_category(cat: String, arr: Array[Dictionary]) -> bool:
	var ok: bool = false
	match cat:
		"throwables":
			ok = ObjectRegistry.save_manifest_items(ObjectRegistry.THROWABLES_JSON, arr)
		"furniture":
			ok = ObjectRegistry.save_manifest_items(ObjectRegistry.FURNITURE_JSON, arr)
		"materials":
			ok = _save_json_items(MATERIALS_JSON, arr)
		"doors":
			ok = _save_json_items(DOORS_JSON, arr)
		"props":
			ok = _save_json_items(PROPS_JSON, arr)
	if ok:
		clear_all_caches()
	return ok
