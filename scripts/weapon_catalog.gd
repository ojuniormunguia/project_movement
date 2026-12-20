class_name WeaponCatalog
extends RefCounted
## In-universe firearms & collectible attachments catalog for The Ambrosia.
## Loads the 4 custom low-poly pixel-art .obj + PBR texture sets from res://assets/guns/
## and defines all 20 lore weapons + 4 attachment slots from GUN IDEAS.MD.

const ObjectRegistryScript := preload("res://scripts/object_registry.gd")

const DEFAULT_WEAPON_BY_SLOT: Dictionary = {
	1: "charter_c19_civic",    # WeaponSlot.PISTOL
	2: "valkyr_mp8_taktik",    # WeaponSlot.SMG
	3: "charter_870_janitor",  # WeaponSlot.SHOTGUN
	4: "charter_m700_needle",  # WeaponSlot.SNIPER
}

const MODEL_SPECS: Dictionary = {
	"charter_c19_civic": {
		"obj": "res://assets/guns/The Civic Duty/glock_19_gen_5_uv_atlas.obj",
		"albedo": "res://assets/guns/The Civic Duty/glock_19_gen_5_pixel_art_albedo.png",
		"normal": "res://assets/guns/The Civic Duty/glock_19_gen_5_pixel_art_normal.png",
		"roughness": "res://assets/guns/The Civic Duty/glock_19_gen_5_pixel_art_roughness.png",
		"orm": "res://assets/guns/The Civic Duty/glock_19_gen_5_pixel_art_orm.png",
		"scale": 0.145,
		"offset": Vector3(0.0, -0.025, 0.055),
		"muzzle": Vector3(0.0, 0.058, 0.18),
		"left_grip": Vector3(0.0, -0.015, -0.01),
	},
	"valkyr_mp8_taktik": {
		"obj": "res://assets/guns/TAKTIK/hk_mp5a3_smg_uv_atlas.obj",
		"albedo": "res://assets/guns/TAKTIK/hk_mp5a3_smg_pixel_art_albedo.png",
		"normal": "res://assets/guns/TAKTIK/hk_mp5a3_smg_pixel_art_normal.png",
		"roughness": "res://assets/guns/TAKTIK/hk_mp5a3_smg_pixel_art_roughness.png",
		"orm": "res://assets/guns/TAKTIK/hk_mp5a3_smg_pixel_art_orm.png",
		"scale": 0.275,
		"offset": Vector3(0.0, -0.045, 0.12),
		"muzzle": Vector3(0.0, 0.055, 0.40),
		"left_grip": Vector3(0.0, 0.015, 0.16),
	},
	"charter_870_janitor": {
		"obj": "res://assets/guns/Janitor/remington_870_shotgun_uv_atlas.obj",
		"albedo": "res://assets/guns/Janitor/remington_870_shotgun_pixel_art_albedo.png",
		"normal": "res://assets/guns/Janitor/remington_870_shotgun_pixel_art_normal.png",
		"roughness": "res://assets/guns/Janitor/remington_870_shotgun_pixel_art_roughness.png",
		"orm": "res://assets/guns/Janitor/remington_870_shotgun_pixel_art_orm.png",
		"scale": 0.365,
		"offset": Vector3(0.0, -0.025, 0.20),
		"muzzle": Vector3(0.0, 0.055, 0.60),
		"left_grip": Vector3(0.0, 0.015, 0.24),
	},
	"charter_m700_needle": {
		"obj": "res://assets/guns/Needle/remington_700_sniper_uv_atlas.obj",
		"albedo": "res://assets/guns/Needle/remington_700_sniper_pixel_art_albedo.png",
		"normal": "res://assets/guns/Needle/remington_700_sniper_pixel_art_normal.png",
		"roughness": "res://assets/guns/Needle/remington_700_sniper_pixel_art_roughness.png",
		"orm": "res://assets/guns/Needle/remington_700_sniper_pixel_art_orm.png",
		"scale": 0.380,
		"offset": Vector3(0.0, -0.035, 0.24),
		"muzzle": Vector3(0.0, 0.062, 0.72),
		"left_grip": Vector3(0.0, 0.015, 0.26),
	},
}

const WEAPONS: Dictionary = {
	# --- 1. PISTOLS ---
	"charter_c19_civic": {
		"name": "Charter C-19 \"Civic\"", "short": "C-19 CIVIC", "brand": "Charter Armory",
		"slot": 1, "model_id": "charter_c19_civic",
		"damage": 22.0, "impulse": 4.8, "cooldown": 0.20, "recoil": 0.018,
		"mag_size": 15, "pellets": 1, "spread": 0.010, "auto": false, "range": 110.0,
		"hit_tier": 1, "sfx": "pistol", "reload_dur": 1.15,
	},
	"charter_m97_sovereign": {
		"name": "Charter M97 \"Old Sovereign\"", "short": "M97 SOVEREIGN", "brand": "Charter Armory",
		"slot": 1, "model_id": "charter_c19_civic",
		"damage": 34.0, "impulse": 7.5, "cooldown": 0.28, "recoil": 0.028,
		"mag_size": 7, "pellets": 1, "spread": 0.009, "auto": false, "range": 115.0,
		"hit_tier": 2, "sfx": "pistol", "reload_dur": 1.25,
	},
	"manzana_k75_wasp": {
		"name": "Manzana K-75 \"Wasp\"", "short": "K-75 WASP", "brand": "Manzana Scrapworks",
		"slot": 1, "model_id": "charter_c19_civic",
		"damage": 15.0, "impulse": 3.8, "cooldown": 0.075, "recoil": 0.034,
		"mag_size": 20, "pellets": 1, "spread": 0.032, "auto": true, "range": 85.0,
		"hit_tier": 1, "sfx": "smg", "reload_dur": 1.25,
	},
	"stanford_gilded_judge": {
		"name": "Stanford \"Gilded Judge\" .50", "short": "GILDED JUDGE", "brand": "Stanford Industries",
		"slot": 1, "model_id": "charter_c19_civic",
		"damage": 68.0, "impulse": 16.0, "cooldown": 0.48, "recoil": 0.058,
		"mag_size": 7, "pellets": 1, "spread": 0.008, "auto": false, "range": 135.0,
		"hit_tier": 3, "sfx": "sniper", "reload_dur": 1.45,
	},
	# --- 2. SMGS ---
	"valkyr_mp8_taktik": {
		"name": "Valkyr-Krupp MP-8 \"Taktik\"", "short": "MP-8 TAKTIK", "brand": "Valkyr-Krupp",
		"slot": 2, "model_id": "valkyr_mp8_taktik",
		"damage": 16.0, "impulse": 8.0, "cooldown": 0.085, "recoil": 0.014,
		"mag_size": 30, "pellets": 1, "spread": 0.022, "auto": true, "range": 120.0,
		"hit_tier": 2, "sfx": "smg", "reload_dur": 1.20,
	},
	"manzana_g10_shredder": {
		"name": "Manzana G-10 \"Shredder\"", "short": "G-10 SHREDDER", "brand": "Manzana Scrapworks",
		"slot": 2, "model_id": "valkyr_mp8_taktik",
		"damage": 13.0, "impulse": 6.5, "cooldown": 0.058, "recoil": 0.030,
		"mag_size": 32, "pellets": 1, "spread": 0.042, "auto": true, "range": 80.0,
		"hit_tier": 2, "sfx": "smg", "reload_dur": 1.25,
	},
	"stanford_v45_pulse": {
		"name": "Stanford V-45 \"Pulse\"", "short": "V-45 PULSE", "brand": "Stanford Industries",
		"slot": 2, "model_id": "valkyr_mp8_taktik",
		"damage": 18.0, "impulse": 8.2, "cooldown": 0.062, "recoil": 0.016,
		"mag_size": 25, "pellets": 1, "spread": 0.020, "auto": true, "range": 110.0,
		"hit_tier": 2, "sfx": "smg", "reload_dur": 1.15,
	},
	"valkyr_pd50_swarm": {
		"name": "Valkyr-Krupp PD-50 \"Swarm\"", "short": "PD-50 SWARM", "brand": "Valkyr-Krupp",
		"slot": 2, "model_id": "valkyr_mp8_taktik",
		"damage": 17.0, "impulse": 7.5, "cooldown": 0.074, "recoil": 0.020,
		"mag_size": 50, "pellets": 1, "spread": 0.024, "auto": true, "range": 125.0,
		"hit_tier": 2, "sfx": "smg", "reload_dur": 1.45,
	},
	# --- 3. SHOTGUNS ---
	"charter_870_janitor": {
		"name": "Charter 870 \"Janitor\"", "short": "870 JANITOR", "brand": "Charter Armory",
		"slot": 3, "model_id": "charter_870_janitor",
		"damage": 16.0, "impulse": 4.5, "cooldown": 0.78, "recoil": 0.072,
		"mag_size": 6, "pellets": 10, "spread": 0.0567, "auto": false, "range": 95.0,
		"hit_tier": 3, "sfx": "shotgun", "reload_dur": 1.35,
	},
	"manzana_twin_kiss": {
		"name": "Manzana \"Twin Kiss\"", "short": "TWIN KISS", "brand": "Manzana Scrapworks",
		"slot": 3, "model_id": "charter_870_janitor",
		"damage": 20.0, "impulse": 6.2, "cooldown": 0.22, "recoil": 0.095,
		"mag_size": 2, "pellets": 12, "spread": 0.082, "auto": false, "range": 65.0,
		"hit_tier": 3, "sfx": "shotgun", "reload_dur": 1.65,
	},
	"stanford_m4_vesper": {
		"name": "Stanford M4 \"Vesper\"", "short": "M4 VESPER", "brand": "Stanford Industries",
		"slot": 3, "model_id": "charter_870_janitor",
		"damage": 14.0, "impulse": 4.2, "cooldown": 0.34, "recoil": 0.058,
		"mag_size": 7, "pellets": 9, "spread": 0.050, "auto": false, "range": 105.0,
		"hit_tier": 3, "sfx": "shotgun", "reload_dur": 1.30,
	},
	"uralmash_s12_butcher": {
		"name": "Uralmash S-12 \"Butcher\"", "short": "S-12 BUTCHER", "brand": "Uralmash Arms",
		"slot": 3, "model_id": "charter_870_janitor",
		"damage": 12.5, "impulse": 4.0, "cooldown": 0.24, "recoil": 0.068,
		"mag_size": 10, "pellets": 8, "spread": 0.062, "auto": true, "range": 90.0,
		"hit_tier": 3, "sfx": "shotgun", "reload_dur": 1.50,
	},
	# --- 4. SNIPERS ---
	"charter_m700_needle": {
		"name": "Charter M700 \"Needle\"", "short": "M700 NEEDLE", "brand": "Charter Armory",
		"slot": 4, "model_id": "charter_m700_needle",
		"damage": 135.0, "impulse": 24.0, "cooldown": 1.05, "recoil": 0.080,
		"mag_size": 5, "pellets": 1, "spread": 0.0005, "auto": false, "range": 180.0,
		"hit_tier": 3, "sfx": "sniper", "reload_dur": 1.45,
	},
	"uralmash_63_long_watch": {
		"name": "Uralmash-63 \"Long Watch\"", "short": "LONG WATCH", "brand": "Uralmash Arms",
		"slot": 4, "model_id": "charter_m700_needle",
		"damage": 85.0, "impulse": 16.0, "cooldown": 0.38, "recoil": 0.055,
		"mag_size": 10, "pellets": 1, "spread": 0.002, "auto": false, "range": 165.0,
		"hit_tier": 3, "sfx": "sniper", "reload_dur": 1.40,
	},
	"valkyr_338_whiteout": {
		"name": "Valkyr-Krupp .338 \"Whiteout\"", "short": "WHITEOUT .338", "brand": "Valkyr-Krupp",
		"slot": 4, "model_id": "charter_m700_needle",
		"damage": 180.0, "impulse": 30.0, "cooldown": 1.40, "recoil": 0.095,
		"mag_size": 5, "pellets": 1, "spread": 0.0002, "auto": false, "range": 220.0,
		"hit_tier": 3, "sfx": "sniper", "reload_dur": 1.65,
	},
	"stanford_m82_ceiling_breaker": {
		"name": "Stanford M82 \"Ceiling Breaker\"", "short": "CEILING BREAKER", "brand": "Stanford Industries",
		"slot": 4, "model_id": "charter_m700_needle",
		"damage": 210.0, "impulse": 38.0, "cooldown": 1.25, "recoil": 0.115,
		"mag_size": 10, "pellets": 1, "spread": 0.0004, "auto": false, "range": 240.0,
		"hit_tier": 3, "sfx": "sniper", "reload_dur": 1.90,
	},
}

const ATTACHMENTS: Dictionary = {
	# --- MUZZLES ---
	"flash_hider": {
		"name": "Flash Hider", "slot_type": "muzzle", "only_weapon_slot": -1,
		"recoil_mult": 0.92, "noise_mult": 0.95, "flash_mult": 0.25, "damage_mult": 1.0, "spread_mult": 1.0,
	},
	"compensator": {
		"name": "Compensator", "slot_type": "muzzle", "only_weapon_slot": -1,
		"recoil_mult": 0.75, "noise_mult": 1.10, "flash_mult": 1.10, "damage_mult": 1.0, "spread_mult": 0.95,
	},
	"suppressor": {
		"name": "Suppressor", "slot_type": "muzzle", "only_weapon_slot": -1,
		"recoil_mult": 0.95, "noise_mult": 0.30, "flash_mult": 0.15, "damage_mult": 0.95, "spread_mult": 0.96,
	},
	"muzzle_brake": {
		"name": "Muzzle Brake", "slot_type": "muzzle", "only_weapon_slot": -1,
		"recoil_mult": 0.80, "noise_mult": 1.25, "flash_mult": 1.40, "damage_mult": 1.0, "spread_mult": 0.92,
	},
	"choke": {
		"name": "Shotgun Choke", "slot_type": "muzzle", "only_weapon_slot": 3,
		"recoil_mult": 1.0, "noise_mult": 1.0, "flash_mult": 1.0, "damage_mult": 1.05, "spread_mult": 0.65,
	},
	# --- OPTICS ---
	"iron_sights": {
		"name": "Iron Sights", "slot_type": "optic", "only_weapon_slot": -1,
		"ads_fov": 52.0, "spread_mult": 1.0, "move_mult": 1.0,
	},
	"red_dot": {
		"name": "Red Dot / Reflex", "slot_type": "optic", "only_weapon_slot": -1,
		"ads_fov": 48.0, "spread_mult": 0.90, "move_mult": 1.0,
	},
	"holo": {
		"name": "Holographic Sight", "slot_type": "optic", "only_weapon_slot": -1,
		"ads_fov": 45.0, "spread_mult": 0.88, "move_mult": 0.98,
	},
	"acog_4x": {
		"name": "ACOG 4x Scope", "slot_type": "optic", "only_weapon_slot": -1,
		"ads_fov": 34.0, "spread_mult": 0.80, "move_mult": 0.95,
	},
	"scope_8x": {
		"name": "8x Variable Scope", "slot_type": "optic", "only_weapon_slot": 4,
		"ads_fov": 16.0, "spread_mult": 0.65, "move_mult": 0.88,
	},
	# --- STOCKS ---
	"no_stock": {
		"name": "No Stock", "slot_type": "stock", "only_weapon_slot": -1,
		"move_mult": 1.12, "recoil_mult": 1.25,
	},
	"skeleton_stock": {
		"name": "Skeleton Stock", "slot_type": "stock", "only_weapon_slot": -1,
		"move_mult": 1.06, "recoil_mult": 0.90,
	},
	"tactical_stock": {
		"name": "Tactical Polymer Stock", "slot_type": "stock", "only_weapon_slot": -1,
		"move_mult": 1.0, "recoil_mult": 0.80,
	},
	"heavy_precision": {
		"name": "Heavy Precision Stock", "slot_type": "stock", "only_weapon_slot": -1,
		"move_mult": 0.92, "recoil_mult": 0.65,
	},
	# --- MAGAZINES ---
	"standard_mag": {
		"name": "Standard Mag", "slot_type": "magazine", "only_weapon_slot": -1,
		"mag_mult": 1.0, "reload_speed_mult": 1.0, "damage_mult": 1.0, "move_mult": 1.0,
		"armor_piercing": false, "hollow_point": false,
	},
	"quickdraw_mag": {
		"name": "Quickdraw Mag", "slot_type": "magazine", "only_weapon_slot": -1,
		"mag_mult": 1.0, "reload_speed_mult": 1.30, "damage_mult": 1.0, "move_mult": 1.0,
		"armor_piercing": false, "hollow_point": false,
	},
	"extended_mag": {
		"name": "Extended Mag", "slot_type": "magazine", "only_weapon_slot": -1,
		"mag_mult": 1.40, "reload_speed_mult": 0.85, "damage_mult": 1.0, "move_mult": 0.99,
		"armor_piercing": false, "hollow_point": false,
	},
	"drum_mag": {
		"name": "Drum Mag", "slot_type": "magazine", "only_weapon_slot": -1,
		"mag_mult": 2.0, "reload_speed_mult": 0.75, "damage_mult": 1.0, "move_mult": 0.95,
		"armor_piercing": false, "hollow_point": false,
	},
	"ap_mag": {
		"name": "AP Mag", "slot_type": "magazine", "only_weapon_slot": -1,
		"mag_mult": 0.80, "reload_speed_mult": 1.0, "damage_mult": 1.12, "move_mult": 1.0,
		"armor_piercing": true, "hollow_point": false,
	},
	"hp_mag": {
		"name": "Hollow-Point Mag", "slot_type": "magazine", "only_weapon_slot": -1,
		"mag_mult": 0.80, "reload_speed_mult": 1.0, "damage_mult": 1.25, "move_mult": 1.0,
		"armor_piercing": false, "hollow_point": true,
	},
}

static var _mesh_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


static func get_weapon_def(weapon_id: String) -> Dictionary:
	return WEAPONS.get(weapon_id, WEAPONS["charter_c19_civic"]) as Dictionary


static func get_default_weapon_id(slot: int) -> String:
	return str(DEFAULT_WEAPON_BY_SLOT.get(slot, "charter_c19_civic"))


static func get_attachment_def(att_id: String) -> Dictionary:
	return ATTACHMENTS.get(att_id, {}) as Dictionary


static func get_random_collectible_attachment(weapon_slot: int) -> String:
	var pool: Array[String] = []
	for aid in ATTACHMENTS.keys():
		if aid in ["iron_sights", "standard_mag"]:
			continue
		var adef: Dictionary = ATTACHMENTS[aid]
		var only_s: int = int(adef.get("only_weapon_slot", -1))
		if only_s == -1 or only_s == weapon_slot:
			pool.append(String(aid))
	if pool.is_empty():
		return "red_dot"
	return pool[randi() % pool.size()]


static func _load_pixel_tex(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path + ".import"):
		var r: Resource = ResourceLoader.load(res_path)
		if r is Texture2D:
			return r as Texture2D
	var abs_p: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


static func get_gun_mesh(model_id: String) -> Mesh:
	if _mesh_cache.has(model_id):
		return _mesh_cache[model_id] as Mesh
	var spec: Dictionary = MODEL_SPECS.get(model_id, MODEL_SPECS["charter_c19_civic"]) as Dictionary
	var obj_path: String = str(spec.get("obj", ""))
	var mesh: Mesh = null
	if ResourceLoader.exists(obj_path + ".import"):
		var r: Resource = ResourceLoader.load(obj_path)
		if r is Mesh:
			mesh = r as Mesh
	if mesh == null:
		var abs_p: String = ProjectSettings.globalize_path(obj_path)
		if FileAccess.file_exists(abs_p):
			mesh = ObjectRegistryScript._parse_obj_file(abs_p)
	if mesh != null:
		_mesh_cache[model_id] = mesh
	return mesh


static func get_gun_material(model_id: String) -> StandardMaterial3D:
	if _mat_cache.has(model_id):
		return _mat_cache[model_id] as StandardMaterial3D
	var spec: Dictionary = MODEL_SPECS.get(model_id, MODEL_SPECS["charter_c19_civic"]) as Dictionary
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.55
	mat.metallic = 0.25
	var alb := _load_pixel_tex(str(spec.get("albedo", "")))
	if alb != null:
		mat.albedo_texture = alb
	var nrm := _load_pixel_tex(str(spec.get("normal", "")))
	if nrm != null:
		mat.normal_enabled = true
		mat.normal_texture = nrm
		mat.normal_scale = 0.85
	var rgh := _load_pixel_tex(str(spec.get("roughness", "")))
	if rgh != null:
		mat.roughness_texture = rgh
	var orm := _load_pixel_tex(str(spec.get("orm", "")))
	if orm != null:
		mat.ao_enabled = true
		mat.ao_texture = orm
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.metallic_texture = orm
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	_mat_cache[model_id] = mat
	return mat


static func build_gun_mesh_instance(weapon_id: String) -> MeshInstance3D:
	var wdef: Dictionary = get_weapon_def(weapon_id)
	var mid: String = str(wdef.get("model_id", "charter_c19_civic"))
	var spec: Dictionary = MODEL_SPECS.get(mid, MODEL_SPECS["charter_c19_civic"]) as Dictionary
	var mesh: Mesh = get_gun_mesh(mid)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "GunModel_" + mid
	mi.mesh = mesh
	var mat := get_gun_material(mid) as BaseMaterial3D
	if mat != null:
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	var s: float = float(spec.get("scale", 0.25))
	mi.scale = Vector3(s, s, s)
	mi.position = spec.get("offset", Vector3.ZERO) as Vector3
	return mi
