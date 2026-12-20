class_name ObjectRegistry
extends RefCounted
## Standardized JSON manifest loader & model/texture/sizing helper for res://assets/objects/.
## Reads throwables.json and furniture.json, supports .obj/.glb/.gltf/.tscn + runtime .obj fallback,
## and automatically centers + scales any mesh to the requested height_m, size, or scale.

const OBJECTS_DIR: String = "res://assets/objects"
const THROWABLES_JSON: String = "res://assets/objects/throwables.json"
const FURNITURE_JSON: String = "res://assets/objects/furniture.json"

static var _loaded: bool = false
static var _throwables: Array[Dictionary] = []
static var _furniture: Array[Dictionary] = []
static var _mesh_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func ensure_loaded() -> void:
	if _loaded:
		return
	reload_manifests()


static func reload_manifests() -> void:
	_loaded = true
	_throwables = _load_manifest_items(THROWABLES_JSON)
	_furniture = _load_manifest_items(FURNITURE_JSON)


static func clear_caches() -> void:
	_mesh_cache.clear()
	_tex_cache.clear()
	_loaded = false
	reload_manifests()


static func save_manifest_items(json_path: String, items: Array[Dictionary], schema_notes: Dictionary = {}) -> bool:
	var existing_notes: Dictionary = schema_notes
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
	var dir_path: String = json_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir_path)):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var wf: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	if wf == null:
		return false
	wf.store_string(JSON.stringify(payload, "\t"))
	wf.close()
	_loaded = false
	reload_manifests()
	return true


static func _load_manifest_items(json_path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(json_path):
		return out
	var f: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	if f == null:
		return out
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("ObjectRegistry: Failed to parse JSON manifest %s" % json_path)
		return out
	var items: Variant = (parsed as Dictionary).get("items", [])
	if not (items is Array):
		return out
	for raw in (items as Array):
		if raw is Dictionary:
			var d: Dictionary = raw as Dictionary
			if bool(d.get("enabled", true)):
				out.append(d)
	return out


static func get_throwables(zone: String = "", type_filter: String = "") -> Array[Dictionary]:
	ensure_loaded()
	return _filter_entries(_throwables, zone, type_filter)


static func get_throwable_by_id(id: String) -> Dictionary:
	ensure_loaded()
	for d in _throwables:
		if str(d.get("id", "")) == id:
			return d
	return {}


static func get_furniture(zone: String = "", type_filter: String = "") -> Array[Dictionary]:
	ensure_loaded()
	return _filter_entries(_furniture, zone, type_filter)


static func get_furniture_by_id(id: String) -> Dictionary:
	ensure_loaded()
	for d in _furniture:
		if str(d.get("id", "")) == id:
			return d
	return {}


static func _filter_entries(src: Array[Dictionary], zone: String, type_filter: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in src:
		if type_filter != "" and str(d.get("type", "")) != type_filter:
			continue
		if zone != "":
			var zones: Variant = d.get("spawn_zones", [])
			if zones is Array and not (zones as Array).is_empty():
				if not (zones as Array).has(zone):
					continue
		out.append(d)
	return out


static func pick_weighted(entries: Array[Dictionary], rng: RandomNumberGenerator = null) -> Dictionary:
	if entries.is_empty():
		return {}
	var total: float = 0.0
	for d in entries:
		total += maxf(0.01, float(d.get("spawn_weight", 1.0)))
	var roll: float = (rng.randf() if rng != null else randf()) * total
	var acc: float = 0.0
	for d in entries:
		acc += maxf(0.01, float(d.get("spawn_weight", 1.0)))
		if roll <= acc:
			return d
	return entries[entries.size() - 1]


static func resolve_asset_path(file_or_path: String) -> String:
	var s: String = file_or_path.strip_edges()
	if s == "":
		return ""
	if s.begins_with("res://") or s.begins_with("user://"):
		return s
	return "%s/%s" % [OBJECTS_DIR, s]


static func load_model_mesh(model_file: String) -> Mesh:
	var path: String = resolve_asset_path(model_file)
	if path == "":
		return null
	if _mesh_cache.has(path):
		return _mesh_cache[path] as Mesh

	var mesh: Mesh = null
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Mesh:
			mesh = res as Mesh
		elif res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			mesh = _extract_first_mesh(inst)
			if inst != null:
				inst.free()

	if mesh == null and path.to_lower().ends_with(".obj"):
		var abs_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			mesh = _parse_obj_file(abs_path)

	if mesh != null:
		_mesh_cache[path] = mesh
	return mesh


static func _extract_first_mesh(node: Node) -> Mesh:
	if node == null:
		return null
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh
	for c in node.get_children():
		var m: Mesh = _extract_first_mesh(c)
		if m != null:
			return m
	return null


static func load_texture(tex_file: String) -> Texture2D:
	var path: String = resolve_asset_path(tex_file)
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[path] = tex
	return tex


static func parse_color(val: Variant, fallback: Color = Color.WHITE) -> Color:
	if val is Color:
		return val as Color
	if val is Array:
		var arr: Array = val as Array
		if arr.size() >= 3:
			var a: float = float(arr[3]) if arr.size() >= 4 else fallback.a
			return Color(float(arr[0]), float(arr[1]), float(arr[2]), a)
	return fallback


static func parse_vec3(val: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if val is Vector3:
		return val as Vector3
	if val is Array:
		var arr: Array = val as Array
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


static func build_mesh_visual(def: Dictionary, fallback_mesh: Mesh, align_bottom_to_zero: bool) -> Dictionary:
	var model_file: String = str(def.get("model", ""))
	var mesh: Mesh = load_model_mesh(model_file) if model_file != "" else null
	var used_custom: bool = (mesh != null)
	if mesh == null:
		mesh = fallback_mesh

	var mi := MeshInstance3D.new()
	mi.mesh = mesh

	var aabb: AABB = mesh.get_aabb() if mesh != null else AABB(Vector3(-0.25, -0.25, -0.25), Vector3(0.5, 0.5, 0.5))
	var raw_size := Vector3(maxf(aabb.size.x, 0.001), maxf(aabb.size.y, 0.001), maxf(aabb.size.z, 0.001))
	var scale_vec := Vector3.ONE
	var target_size: Vector3 = raw_size

	if def.has("size") and def["size"] is Array and (def["size"] as Array).size() >= 3:
		target_size = parse_vec3(def["size"], raw_size)
		target_size = Vector3(maxf(target_size.x, 0.01), maxf(target_size.y, 0.01), maxf(target_size.z, 0.01))
		scale_vec = Vector3(target_size.x / raw_size.x, target_size.y / raw_size.y, target_size.z / raw_size.z)
	elif def.has("height_m") and float(def["height_m"]) > 0.0:
		var u: float = float(def["height_m"]) / raw_size.y
		scale_vec = Vector3(u, u, u)
		target_size = raw_size * u
	elif def.has("scale"):
		var sv: Variant = def["scale"]
		if sv is Array and (sv as Array).size() >= 3:
			scale_vec = parse_vec3(sv, Vector3.ONE)
		else:
			var uf: float = maxf(0.001, float(sv))
			scale_vec = Vector3(uf, uf, uf)
		target_size = raw_size * scale_vec

	mi.scale = scale_vec
	var raw_center: Vector3 = aabb.position + aabb.size * 0.5
	if align_bottom_to_zero:
		mi.position = Vector3(-raw_center.x * scale_vec.x, -aabb.position.y * scale_vec.y, -raw_center.z * scale_vec.z)
	else:
		mi.position = Vector3(-raw_center.x * scale_vec.x, -raw_center.y * scale_vec.y, -raw_center.z * scale_vec.z)

	var mat := StandardMaterial3D.new()
	var tint: Color = parse_color(def.get("tint", [1.0, 1.0, 1.0]), Color.WHITE)
	var tex_file: String = str(def.get("texture", ""))
	var tex: Texture2D = load_texture(tex_file) if tex_file != "" else null
	var is_glass: bool = str(def.get("break_material", "")) == "glass" or str(def.get("type", "")) == "shatter_decoy"
	if tex != null:
		mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if bool(def.get("pixel_art", true)) else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	elif is_glass:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.a = minf(tint.a, 0.42)
	var norm_file: String = str(def.get("normal_texture", ""))
	var norm_tex: Texture2D = load_texture(norm_file) if norm_file != "" else null
	if norm_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = norm_tex
		mat.normal_scale = float(def.get("normal_scale", 1.0))
	mat.albedo_color = tint
	mat.roughness = float(def.get("roughness", 0.35))
	mat.metallic = float(def.get("metallic", 0.10))
	var emit_e: float = float(def.get("emission_energy", 0.0))
	if emit_e > 0.0:
		mat.emission_enabled = true
		mat.emission = parse_color(def.get("emission", [0.0, 0.0, 0.0]), Color.BLACK)
		mat.emission_energy_multiplier = emit_e
	mi.material_override = mat

	return {
		"mesh_instance": mi,
		"material": mat,
		"world_size": target_size,
		"used_custom_mesh": used_custom,
	}


static func _parse_obj_file(abs_path: String) -> ArrayMesh:
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return null
	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var norms: Array[Vector3] = []
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_norms: bool = false
	var tri_count: int = 0

	while not f.eof_reached():
		var line: String = f.get_line().strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var parts: PackedStringArray = line.split(" ", false)
		if parts.is_empty():
			continue
		var tag: String = parts[0]
		if tag == "v" and parts.size() >= 4:
			verts.append(Vector3(float(parts[1]), float(parts[2]), float(parts[3])))
		elif tag == "vt" and parts.size() >= 3:
			uvs.append(Vector2(float(parts[1]), 1.0 - float(parts[2])))
		elif tag == "vn" and parts.size() >= 4:
			norms.append(Vector3(float(parts[1]), float(parts[2]), float(parts[3])).normalized())
			has_norms = true
		elif tag == "f" and parts.size() >= 4:
			var face_v: Array[Dictionary] = []
			for pi in range(1, parts.size()):
				var tok: PackedStringArray = parts[pi].split("/")
				var vi: int = int(tok[0])
				if vi < 0:
					vi = verts.size() + vi
				else:
					vi -= 1
				var ti: int = -1
				if tok.size() >= 2 and tok[1] != "":
					ti = int(tok[1])
					ti = (uvs.size() + ti) if ti < 0 else (ti - 1)
				var ni: int = -1
				if tok.size() >= 3 and tok[2] != "":
					ni = int(tok[2])
					ni = (norms.size() + ni) if ni < 0 else (ni - 1)
				face_v.append({"v": vi, "t": ti, "n": ni})
			for fi in range(1, face_v.size() - 1):
				for corner in [face_v[0], face_v[fi], face_v[fi + 1]]:
					var v_idx: int = int(corner["v"])
					if v_idx < 0 or v_idx >= verts.size():
						continue
					var t_idx: int = int(corner["t"])
					if t_idx >= 0 and t_idx < uvs.size():
						st.set_uv(uvs[t_idx])
					var n_idx: int = int(corner["n"])
					if n_idx >= 0 and n_idx < norms.size():
						st.set_normal(norms[n_idx])
					st.add_vertex(verts[v_idx])
				tri_count += 1
	f.close()
	if tri_count == 0:
		return null
	if not has_norms:
		st.generate_normals()
	return st.commit()
