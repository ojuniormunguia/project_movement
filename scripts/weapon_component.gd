class_name WeaponComponent
extends Node
## Modular weapon system attached to DEF-hand.R with 5-weapon arsenal (Pistol, SMG, Shotgun, Sniper, Grenade),
## magazine reload with infinite reserve, parabolic grenade arc, blood VFX, synthesized SFX, and prop physics.

enum HitTier { LIGHT = 1, MEDIUM = 2, HEAVY = 3 }
enum WeaponSlot { UNARMED = 0, PISTOL = 1, SMG = 2, SHOTGUN = 3, SNIPER = 4, GRENADE = 5, KNIFE = 6, BAT = 7 }

signal fired(recoil_kick: float)
signal hit_confirmed(is_headshot: bool)
signal weapon_tier_changed(tier: int, label: String)
signal reload_started
signal reload_finished
signal attachment_equipped(slot: int, att_id: String, att_name: String)

const WeaponCatalogScript := preload("res://scripts/weapon_catalog.gd")

const TIER_PRESETS: Dictionary = {
	WeaponSlot.UNARMED: {
		"label": "0: FISTS",
		"damage": 18.0,
		"impulse": 5.5,
		"cooldown": 0.30,
		"recoil": 0.0,
		"mag_size": 1,
		"pellets": 0,
		"spread": 0.0,
		"auto": false,
		"hit_tier": HitTier.LIGHT,
		"sfx": "flesh_hit",
		"reload_dur": 0.1,
	},
	WeaponSlot.PISTOL: {
		"label": "1: PISTOL",
		"damage": 22.0,
		"impulse": 4.8,
		"cooldown": 0.20,
		"recoil": 0.018,
		"mag_size": 12,
		"pellets": 1,
		"spread": 0.010,
		"auto": false,
		"hit_tier": HitTier.LIGHT,
		"sfx": "pistol",
		"reload_dur": 1.2,
	},
	WeaponSlot.SMG: {
		"label": "2: SMG",
		"damage": 16.0,
		"impulse": 8.0,
		"cooldown": 0.085,
		"recoil": 0.014,
		"mag_size": 30,
		"pellets": 1,
		"spread": 0.026,
		"auto": true,
		"hit_tier": HitTier.MEDIUM,
		"sfx": "smg",
		"reload_dur": 1.2,
	},
	WeaponSlot.SHOTGUN: {
		"label": "3: SHOTGUN",
		"damage": 16.0,
		"impulse": 4.5,
		"cooldown": 0.78,
		"recoil": 0.072,
		"mag_size": 6,
		"pellets": 10,
		"spread": deg_to_rad(3.25),
		"auto": false,
		"hit_tier": HitTier.HEAVY,
		"sfx": "shotgun",
		"reload_dur": 1.35,
	},
	WeaponSlot.SNIPER: {
		"label": "4: SNIPER RIFLE",
		"damage": 135.0,
		"impulse": 24.0,
		"cooldown": 1.15,
		"recoil": 0.085,
		"mag_size": 5,
		"pellets": 1,
		"spread": 0.0005,
		"auto": false,
		"hit_tier": HitTier.HEAVY,
		"sfx": "sniper",
		"reload_dur": 1.5,
	},
	WeaponSlot.GRENADE: {
		"label": "5: FRAG GRENADE",
		"damage": 140.0,
		"impulse": 36.0,
		"cooldown": 0.55,
		"recoil": 0.020,
		"mag_size": 1,
		"pellets": 0,
		"spread": 0.0,
		"auto": false,
		"hit_tier": HitTier.HEAVY,
		"sfx": "grenade_pin",
		"reload_dur": 0.5,
	},
	WeaponSlot.KNIFE: {
		"label": "6: KNIFE",
		"damage": 32.0,
		"impulse": 5.0,
		"cooldown": 0.28,
		"recoil": 0.0,
		"mag_size": 1,
		"pellets": 0,
		"spread": 0.0,
		"auto": false,
		"hit_tier": HitTier.LIGHT,
		"sfx": "flesh_hit",
		"reload_dur": 0.1,
	},
	WeaponSlot.BAT: {
		"label": "7: BASEBALL BAT",
		"damage": 38.0,
		"impulse": 8.5,
		"cooldown": 0.42,
		"recoil": 0.0,
		"mag_size": 1,
		"pellets": 0,
		"spread": 0.0,
		"auto": false,
		"hit_tier": HitTier.MEDIUM,
		"sfx": "takedown_impact",
		"reload_dur": 0.1,
	},
}

@export var current_tier: int = WeaponSlot.PISTOL
@export var fire_cooldown: float = 0.20
@export var weapon_range: float = 140.0
@export var base_damage: float = 22.0
@export var hit_impulse: float = 4.8
@export var recoil_kick: float = 0.018
var damage_multiplier: float = 1.0
var reload_speed_multiplier: float = 1.0
var headshot_damage_mult: float = 1.0
var fire_rate_mult: float = 1.0
var ammo_pickup_mult: float = 1.0
var grenade_cd_mult: float = 1.0
@export var torque_scale: float = 3.5
@export var reload_duration: float = 1.2
@export var grenade_cooldown_duration: float = 12.0

var current_slot: int = WeaponSlot.PISTOL
var current_hit_tier: int = HitTier.LIGHT
var current_mag_size: int = 12
var current_pellets: int = 1
var current_spread: float = 0.010
var current_auto: bool = false
var current_sfx: String = "pistol"
var is_reloading: bool = false
var level_economy_active: bool = false
var _grenade_cooldown: float = 0.0

var _unlocked_weapons: Dictionary = {
	WeaponSlot.UNARMED: true,
	WeaponSlot.PISTOL: true,
	WeaponSlot.SMG: true,
	WeaponSlot.SHOTGUN: true,
	WeaponSlot.SNIPER: true,
	WeaponSlot.GRENADE: true,
	WeaponSlot.KNIFE: true,
	WeaponSlot.BAT: true,
}

var _reserve_ammo: Dictionary = {
	WeaponSlot.PISTOL: 36,
	WeaponSlot.SMG: 120,
	WeaponSlot.SHOTGUN: 18,
	WeaponSlot.SNIPER: 12,
	WeaponSlot.GRENADE: -1,
}

var _mag_ammo: Dictionary = {
	WeaponSlot.PISTOL: 12,
	WeaponSlot.SMG: 30,
	WeaponSlot.SHOTGUN: 6,
	WeaponSlot.SNIPER: 5,
	WeaponSlot.GRENADE: 1,
}

var _skeleton: Skeleton3D
var _camera: Camera3D
var _owner_body: CharacterBody3D

var _hand_attachment: BoneAttachment3D
var _weapon_root: Node3D
var _gun_visual: Node3D
var _gun_slot_meshes: Dictionary = {}
var _knife_visual: Node3D
var _bat_visual: Node3D
var _left_hand_grip: Marker3D
var _muzzle_point: Marker3D
var _muzzle_light: OmniLight3D

var _equipped_weapon_ids: Dictionary = {
	WeaponSlot.PISTOL: "charter_c19_civic",
	WeaponSlot.SMG: "valkyr_mp8_taktik",
	WeaponSlot.SHOTGUN: "charter_870_janitor",
	WeaponSlot.SNIPER: "charter_m700_needle",
}
var _equipped_attachments: Dictionary = {
	WeaponSlot.PISTOL: {"muzzle": "", "optic": "iron_sights", "stock": "", "magazine": "standard_mag"},
	WeaponSlot.SMG: {"muzzle": "", "optic": "iron_sights", "stock": "", "magazine": "standard_mag"},
	WeaponSlot.SHOTGUN: {"muzzle": "", "optic": "iron_sights", "stock": "", "magazine": "standard_mag"},
	WeaponSlot.SNIPER: {"muzzle": "", "optic": "iron_sights", "stock": "", "magazine": "standard_mag"},
}
var _att_noise_mult: float = 1.0
var _att_flash_mult: float = 1.0
var _att_move_mult: float = 1.0
var _att_ads_fov: float = 52.0
var _att_reload_mult: float = 1.0
var _att_armor_piercing: bool = false
var _att_hollow_point: bool = false

var _cooldown_timer: float = 0.0
var _flash_timer: float = 0.0
var _reload_timer: float = 0.0
var _dropped_prop: RigidBody3D = null
var _is_detached: bool = false
var _laser_beam: MeshInstance3D = null
var _laser_dot: MeshInstance3D = null


func setup(skeleton: Skeleton3D, camera: Camera3D, owner_body: CharacterBody3D) -> void:
	_skeleton = skeleton
	_camera = camera
	_owner_body = owner_body
	set_tier(current_tier)
	if _skeleton == null:
		return
	_build_weapon_attachment()


func configure_for_mode(is_level_mode: bool, reset_loadout: bool = true, _level_num: int = 1) -> void:
	level_economy_active = is_level_mode
	_grenade_cooldown = 0.0
	if is_level_mode:
		if reset_loadout:
			_unlocked_weapons = {
				WeaponSlot.UNARMED: false,
				WeaponSlot.PISTOL: true,
				WeaponSlot.SMG: false,
				WeaponSlot.SHOTGUN: false,
				WeaponSlot.SNIPER: false,
				WeaponSlot.GRENADE: true,
				WeaponSlot.KNIFE: false,
				WeaponSlot.BAT: false,
			}
			_reserve_ammo = {
				WeaponSlot.PISTOL: 18,
				WeaponSlot.SMG: 0,
				WeaponSlot.SHOTGUN: 0,
				WeaponSlot.SNIPER: 0,
				WeaponSlot.GRENADE: -1,
			}
			_mag_ammo = {
				WeaponSlot.PISTOL: 12,
				WeaponSlot.SMG: 0,
				WeaponSlot.SHOTGUN: 0,
				WeaponSlot.SNIPER: 0,
				WeaponSlot.GRENADE: 1,
			}
			set_tier(WeaponSlot.PISTOL)
		else:
			_unlocked_weapons[WeaponSlot.PISTOL] = true
			_unlocked_weapons[WeaponSlot.GRENADE] = true
			if current_slot in [WeaponSlot.UNARMED, WeaponSlot.KNIFE, WeaponSlot.BAT]:
				set_tier(WeaponSlot.PISTOL)
	else:
		_unlocked_weapons = {
			WeaponSlot.UNARMED: false,
			WeaponSlot.PISTOL: true,
			WeaponSlot.SMG: true,
			WeaponSlot.SHOTGUN: true,
			WeaponSlot.SNIPER: true,
			WeaponSlot.GRENADE: true,
			WeaponSlot.KNIFE: false,
			WeaponSlot.BAT: false,
		}
		_reserve_ammo = {
			WeaponSlot.PISTOL: 36,
			WeaponSlot.SMG: 90,
			WeaponSlot.SHOTGUN: 12,
			WeaponSlot.SNIPER: 10,
			WeaponSlot.GRENADE: -1,
		}
		_mag_ammo = {
			WeaponSlot.PISTOL: 12,
			WeaponSlot.SMG: 30,
			WeaponSlot.SHOTGUN: 6,
			WeaponSlot.SNIPER: 5,
			WeaponSlot.GRENADE: 1,
		}
		if current_slot in [WeaponSlot.UNARMED, WeaponSlot.KNIFE, WeaponSlot.BAT]:
			set_tier(WeaponSlot.PISTOL)


func is_slot_unlocked(slot: int) -> bool:
	if _owner_body is PlayerController and slot in [WeaponSlot.UNARMED, WeaponSlot.KNIFE, WeaponSlot.BAT]:
		return false
	if not level_economy_active:
		return true
	return bool(_unlocked_weapons.get(slot, false))


func pickup_weapon_or_ammo(slot: int, ammo_amount: int) -> bool:
	if slot in [WeaponSlot.KNIFE, WeaponSlot.BAT]:
		var was_melee: bool = is_slot_unlocked(slot)
		_unlocked_weapons[slot] = true
		return not was_melee
	var s: int = clampi(slot, WeaponSlot.PISTOL, WeaponSlot.SNIPER)
	ammo_amount = maxi(1, int(round(float(ammo_amount) * ammo_pickup_mult)))
	var was_unlocked: bool = is_slot_unlocked(s)
	_unlocked_weapons[s] = true
	if s == WeaponSlot.PISTOL:
		var prev_p_total: int = int(_mag_ammo.get(s, 0)) + int(_reserve_ammo.get(s, 0))
		var p_cap_r: int = 72
		var p_cur_r: int = int(_reserve_ammo.get(s, 0))
		var p_rem: int = ammo_amount
		if int(_mag_ammo.get(s, 0)) <= 0:
			var p_fill: int = mini(12, p_rem)
			_mag_ammo[s] = p_fill
			p_rem -= p_fill
		_reserve_ammo[s] = mini(p_cap_r, maxi(0, p_cur_r) + maxi(0, p_rem))
		return prev_p_total <= 0
	var preset: Dictionary = TIER_PRESETS.get(s, TIER_PRESETS[WeaponSlot.SMG])
	var cap: int = int(preset["mag_size"])
	var cur_mag: int = int(_mag_ammo.get(s, 0))
	var rem: int = ammo_amount
	if not was_unlocked or cur_mag <= 0:
		var fill: int = mini(cap - cur_mag, rem)
		_mag_ammo[s] = cur_mag + fill
		rem -= fill
	_reserve_ammo[s] = int(_reserve_ammo.get(s, 0)) + maxi(rem, 0)
	return not was_unlocked


func get_total_firearm_ammo() -> int:
	var total: int = 0
	for s in [WeaponSlot.PISTOL, WeaponSlot.SMG, WeaponSlot.SHOTGUN, WeaponSlot.SNIPER]:
		if is_slot_unlocked(s):
			total += maxi(0, int(_mag_ammo.get(s, 0))) + maxi(0, int(_reserve_ammo.get(s, 0)))
	return total


func is_current_gun_completely_dry() -> bool:
	if current_slot not in [WeaponSlot.PISTOL, WeaponSlot.SMG, WeaponSlot.SHOTGUN, WeaponSlot.SNIPER]:
		return false
	return get_current_mag() <= 0 and maxi(0, int(_reserve_ammo.get(current_slot, 0))) <= 0


func set_weapon_mesh_hidden(hidden: bool) -> void:
	if _weapon_root != null and not _is_detached:
		_weapon_root.visible = not hidden


func grant_takedown_ammo(slot_override: int = -1) -> Dictionary:
	var was_completely_dry: bool = (get_total_firearm_ammo() <= 0)
	if was_completely_dry:
		_unlocked_weapons[WeaponSlot.PISTOL] = true
		_mag_ammo[WeaponSlot.PISTOL] = 12
		_reserve_ammo[WeaponSlot.PISTOL] = mini(72, maxi(0, int(_reserve_ammo.get(WeaponSlot.PISTOL, 0))) + 12)
		if current_slot in [WeaponSlot.SMG, WeaponSlot.SHOTGUN, WeaponSlot.SNIPER] and is_slot_unlocked(current_slot):
			var half_m: int = 15 if current_slot == WeaponSlot.SMG else (3 if current_slot == WeaponSlot.SHOTGUN else 2)
			_mag_ammo[current_slot] = mini(current_mag_size, get_current_mag() + half_m)
		return {"slot": WeaponSlot.PISTOL, "added": 24, "guaranteed": true, "label": "+24 AMMO (DESPERATION REFILL!)"}

	var s: int = current_slot if slot_override == -1 else slot_override
	if s == WeaponSlot.GRENADE:
		_grenade_cooldown = maxf(0.0, _grenade_cooldown - 5.0)
		var p_cur: int = int(_mag_ammo.get(WeaponSlot.PISTOL, 0))
		var p_add: int = mini(6, 12 - p_cur)
		_mag_ammo[WeaponSlot.PISTOL] = p_cur + p_add
		_reserve_ammo[WeaponSlot.PISTOL] = mini(72, maxi(0, int(_reserve_ammo.get(WeaponSlot.PISTOL, 0))) + (6 - p_add))
		return {"slot": WeaponSlot.GRENADE, "added": 6, "guaranteed": false, "label": "FRAG -5s | +6 PISTOL"}

	if s in [WeaponSlot.UNARMED, WeaponSlot.KNIFE, WeaponSlot.BAT]:
		s = WeaponSlot.PISTOL

	if s == WeaponSlot.PISTOL:
		var p_cur: int = int(_mag_ammo.get(WeaponSlot.PISTOL, 0))
		var p_mag_add: int = mini(6, 12 - p_cur)
		_mag_ammo[WeaponSlot.PISTOL] = p_cur + p_mag_add
		var p_res_cur: int = maxi(0, int(_reserve_ammo.get(WeaponSlot.PISTOL, 0)))
		var p_res_add: int = mini(12 - p_mag_add, maxi(0, 72 - p_res_cur))
		_reserve_ammo[WeaponSlot.PISTOL] = p_res_cur + p_res_add
		var p_total_added: int = p_mag_add + p_res_add
		if p_total_added > 0:
			return {"slot": WeaponSlot.PISTOL, "added": p_total_added, "guaranteed": false, "label": "+%d PISTOL" % p_total_added}

		var best_slot: int = -1
		var lowest_frac: float = 2.0
		var finite_caps: Dictionary = {
			WeaponSlot.SMG: 180,
			WeaponSlot.SHOTGUN: 24,
			WeaponSlot.SNIPER: 16,
		}
		for fs in [WeaponSlot.SMG, WeaponSlot.SHOTGUN, WeaponSlot.SNIPER]:
			if bool(_unlocked_weapons.get(fs, false)):
				var cap_r: float = float(finite_caps[fs])
				var frac: float = float(int(_reserve_ammo.get(fs, 0))) / cap_r
				if frac < lowest_frac:
					lowest_frac = frac
					best_slot = fs
		if best_slot != -1:
			var grant_amt: int = 12 if best_slot == WeaponSlot.SMG else 2
			var max_res: int = int(finite_caps[best_slot])
			var cur_res: int = int(_reserve_ammo.get(best_slot, 0))
			var added_res: int = mini(grant_amt, maxi(0, max_res - cur_res))
			_reserve_ammo[best_slot] = cur_res + added_res
			var lbl_name: String = "SMG" if best_slot == WeaponSlot.SMG else ("SHELLS" if best_slot == WeaponSlot.SHOTGUN else "SNIPER")
			if added_res > 0:
				return {"slot": best_slot, "added": added_res, "guaranteed": false, "label": "+%d %s" % [added_res, lbl_name]}
		return {"slot": WeaponSlot.PISTOL, "added": 0, "guaranteed": false, "label": "PISTOL FULL"}

	var preset: Dictionary = TIER_PRESETS.get(s, TIER_PRESETS[WeaponSlot.PISTOL])
	var mag_cap: int = int(preset["mag_size"])
	var cur_mag: int = int(_mag_ammo.get(s, 0))
	var total_grant: int = 15 if s == WeaponSlot.SMG else (3 if s == WeaponSlot.SHOTGUN else 2)
	var direct_mag_cap: int = 10 if s == WeaponSlot.SMG else (2 if s == WeaponSlot.SHOTGUN else 1)
	var res_cap: int = 180 if s == WeaponSlot.SMG else (24 if s == WeaponSlot.SHOTGUN else 16)
	var mag_fill: int = mini(direct_mag_cap, mini(mag_cap - cur_mag, total_grant))
	_mag_ammo[s] = cur_mag + mag_fill
	var rem_grant: int = total_grant - mag_fill
	var cur_r: int = int(_reserve_ammo.get(s, 0))
	var res_fill: int = mini(rem_grant, maxi(0, res_cap - cur_r))
	_reserve_ammo[s] = cur_r + res_fill
	var total_added: int = mag_fill + res_fill
	var w_lbl: String = "SMG" if s == WeaponSlot.SMG else ("SHELLS" if s == WeaponSlot.SHOTGUN else "SNIPER")
	return {"slot": s, "added": total_added, "guaranteed": false, "label": "+%d %s" % [total_added, w_lbl]}


func get_reserve_ammo(slot: int = -1) -> int:
	var s: int = current_slot if slot == -1 else slot
	if s == WeaponSlot.GRENADE:
		return -1
	return maxi(0, int(_reserve_ammo.get(s, 0)))


func get_grenade_cooldown() -> float:
	return _grenade_cooldown


func set_tier(tier: int) -> void:
	var clamped_slot: int = clampi(tier, WeaponSlot.UNARMED, WeaponSlot.BAT)
	if _owner_body is PlayerController and clamped_slot in [WeaponSlot.UNARMED, WeaponSlot.KNIFE, WeaponSlot.BAT]:
		return
	if level_economy_active and not is_slot_unlocked(clamped_slot):
		return
	if clamped_slot != current_slot and is_reloading:
		cancel_reload()
	current_slot = clamped_slot
	var preset: Dictionary = TIER_PRESETS.get(clamped_slot, TIER_PRESETS[WeaponSlot.PISTOL])
	var w_label: String = str(preset["label"])
	if is_firearm_selected():
		var wid: String = get_equipped_weapon_id(clamped_slot)
		var wdef: Dictionary = WeaponCatalogScript.get_weapon_def(wid)
		current_hit_tier = int(wdef.get("hit_tier", preset["hit_tier"]))
		current_tier = current_hit_tier
		base_damage = float(wdef.get("damage", preset["damage"]))
		hit_impulse = float(wdef.get("impulse", preset["impulse"]))
		fire_cooldown = float(wdef.get("cooldown", preset["cooldown"]))
		recoil_kick = float(wdef.get("recoil", preset["recoil"]))
		current_mag_size = int(wdef.get("mag_size", preset["mag_size"]))
		current_pellets = int(wdef.get("pellets", preset["pellets"]))
		current_spread = float(wdef.get("spread", preset["spread"]))
		current_auto = bool(wdef.get("auto", preset["auto"]))
		current_sfx = str(wdef.get("sfx", preset["sfx"]))
		weapon_range = float(wdef.get("range", 140.0))
		reload_duration = float(wdef.get("reload_dur", preset.get("reload_dur", 1.2)))
		w_label = "%d: %s" % [clamped_slot, str(wdef.get("short", preset["label"]))]
		_apply_attachment_modifiers(clamped_slot)
	else:
		current_hit_tier = int(preset["hit_tier"])
		current_tier = current_hit_tier
		base_damage = float(preset["damage"])
		hit_impulse = float(preset["impulse"])
		fire_cooldown = float(preset["cooldown"])
		recoil_kick = float(preset["recoil"])
		current_mag_size = int(preset["mag_size"])
		current_pellets = int(preset["pellets"])
		current_spread = float(preset["spread"])
		current_auto = bool(preset["auto"])
		current_sfx = str(preset["sfx"])
		reload_duration = float(preset.get("reload_dur", 1.2))
		_att_noise_mult = 1.0
		_att_flash_mult = 1.0
		_att_move_mult = 1.0
		_att_ads_fov = 52.0
		_att_reload_mult = 1.0
		_att_armor_piercing = false
		_att_hollow_point = false
	_update_weapon_visuals()
	weapon_tier_changed.emit(current_slot, w_label)


func _apply_attachment_modifiers(slot: int) -> void:
	var atts: Dictionary = _equipped_attachments.get(slot, {})
	var dmg_m: float = 1.0
	var rec_m: float = 1.0
	var spr_m: float = 1.0
	var mag_m: float = 1.0
	var rel_m: float = 1.0
	var mov_m: float = 1.0
	var noi_m: float = 1.0
	var fls_m: float = 1.0
	var ads_f: float = 24.0 if slot == WeaponSlot.SNIPER else 52.0
	var ap: bool = false
	var hp: bool = false
	for stype in ["muzzle", "optic", "stock", "magazine"]:
		var aid: String = str(atts.get(stype, ""))
		if aid.is_empty():
			continue
		var adef: Dictionary = WeaponCatalogScript.get_attachment_def(aid)
		if adef.is_empty():
			continue
		dmg_m *= float(adef.get("damage_mult", 1.0))
		rec_m *= float(adef.get("recoil_mult", 1.0))
		spr_m *= float(adef.get("spread_mult", 1.0))
		mag_m *= float(adef.get("mag_mult", 1.0))
		rel_m *= float(adef.get("reload_speed_mult", 1.0))
		mov_m *= float(adef.get("move_mult", 1.0))
		noi_m *= float(adef.get("noise_mult", 1.0))
		fls_m *= float(adef.get("flash_mult", 1.0))
		if stype == "optic" and aid != "iron_sights":
			ads_f = float(adef.get("ads_fov", ads_f))
		if bool(adef.get("armor_piercing", false)):
			ap = true
		if bool(adef.get("hollow_point", false)):
			hp = true
	base_damage *= dmg_m
	recoil_kick *= rec_m
	current_spread *= spr_m
	current_mag_size = maxi(2, int(round(float(current_mag_size) * mag_m)))
	reload_duration = maxf(0.35, reload_duration / maxf(rel_m, 0.35))
	_att_reload_mult = rel_m
	_att_noise_mult = noi_m
	_att_flash_mult = fls_m
	_att_move_mult = mov_m
	_att_ads_fov = ads_f
	_att_armor_piercing = ap
	_att_hollow_point = hp
	if _muzzle_light != null:
		_muzzle_light.light_energy = 3.5 * _att_flash_mult


func equip_weapon_id(slot: int, weapon_id: String) -> bool:
	if slot not in [WeaponSlot.PISTOL, WeaponSlot.SMG, WeaponSlot.SHOTGUN, WeaponSlot.SNIPER]:
		return false
	if not WeaponCatalogScript.WEAPONS.has(weapon_id):
		return false
	_equipped_weapon_ids[slot] = weapon_id
	if _gun_visual != null:
		_rebuild_gun_slot_mesh(slot)
	if current_slot == slot:
		set_tier(slot)
	return true


func equip_attachment(slot: int, att_id: String) -> bool:
	if slot not in [WeaponSlot.PISTOL, WeaponSlot.SMG, WeaponSlot.SHOTGUN, WeaponSlot.SNIPER]:
		return false
	var adef: Dictionary = WeaponCatalogScript.get_attachment_def(att_id)
	if adef.is_empty():
		return false
	var only_s: int = int(adef.get("only_weapon_slot", -1))
	if only_s != -1 and only_s != slot:
		return false
	var stype: String = str(adef.get("slot_type", ""))
	if stype.is_empty():
		return false
	var atts: Dictionary = _equipped_attachments.get(slot, {"muzzle": "", "optic": "iron_sights", "stock": "", "magazine": "standard_mag"})
	atts[stype] = att_id
	_equipped_attachments[slot] = atts
	if current_slot == slot:
		set_tier(slot)
	attachment_equipped.emit(slot, att_id, str(adef.get("name", att_id)))
	return true


func get_equipped_weapon_id(slot: int = -1) -> String:
	var s: int = current_slot if slot == -1 else slot
	return str(_equipped_weapon_ids.get(s, WeaponCatalogScript.get_default_weapon_id(s)))


func get_equipped_weapon_name(slot: int = -1) -> String:
	var s: int = current_slot if slot == -1 else slot
	if s in [WeaponSlot.PISTOL, WeaponSlot.SMG, WeaponSlot.SHOTGUN, WeaponSlot.SNIPER]:
		return str(WeaponCatalogScript.get_weapon_def(get_equipped_weapon_id(s)).get("short", "GUN"))
	return str((TIER_PRESETS.get(s, TIER_PRESETS[WeaponSlot.PISTOL]) as Dictionary).get("label", "GUN"))


func get_equipped_attachments(slot: int = -1) -> Dictionary:
	var s: int = current_slot if slot == -1 else slot
	return (_equipped_attachments.get(s, {}) as Dictionary).duplicate()


func get_attachment_summary(slot: int = -1) -> String:
	var atts: Dictionary = get_equipped_attachments(slot)
	var parts: Array[String] = []
	for stype in ["muzzle", "optic", "stock", "magazine"]:
		var aid: String = str(atts.get(stype, ""))
		if aid.is_empty() or aid in ["iron_sights", "standard_mag"]:
			continue
		var adef: Dictionary = WeaponCatalogScript.get_attachment_def(aid)
		parts.append(str(adef.get("name", aid)))
	return " + ".join(parts)


func get_noise_radius() -> float:
	return 28.0 * _att_noise_mult


func get_mobility_multiplier() -> float:
	return _att_move_mult


func get_optic_fov() -> float:
	return _att_ads_fov


func is_armor_piercing() -> bool:
	return _att_armor_piercing


func is_hollow_point() -> bool:
	return _att_hollow_point


func _update_weapon_visuals() -> void:
	if _weapon_root != null and not _is_detached:
		_weapon_root.visible = (current_slot not in [WeaponSlot.UNARMED, WeaponSlot.GRENADE])
	if _gun_visual != null:
		_gun_visual.visible = is_firearm_selected()
		for sl in _gun_slot_meshes.keys():
			var mi: Node3D = _gun_slot_meshes[sl]
			if is_instance_valid(mi):
				mi.visible = (int(sl) == current_slot)
	if is_firearm_selected():
		var wdef: Dictionary = WeaponCatalogScript.get_weapon_def(get_equipped_weapon_id(current_slot))
		var mid: String = str(wdef.get("model_id", "charter_c19_civic"))
		var spec: Dictionary = WeaponCatalogScript.MODEL_SPECS.get(mid, {}) as Dictionary
		if _muzzle_point != null and spec.has("muzzle"):
			_muzzle_point.position = spec["muzzle"] as Vector3
		if _left_hand_grip != null and spec.has("left_grip"):
			_left_hand_grip.position = spec["left_grip"] as Vector3
	if _knife_visual != null:
		_knife_visual.visible = (current_slot == WeaponSlot.KNIFE)
	if _bat_visual != null:
		_bat_visual.visible = (current_slot == WeaponSlot.BAT)


func is_melee_selected() -> bool:
	return current_slot in [WeaponSlot.UNARMED, WeaponSlot.KNIFE, WeaponSlot.BAT]


func is_unarmed_selected() -> bool:
	return current_slot == WeaponSlot.UNARMED


func is_firearm_selected() -> bool:
	return current_slot in [WeaponSlot.PISTOL, WeaponSlot.SMG, WeaponSlot.SHOTGUN, WeaponSlot.SNIPER]


func cycle_weapon(dir: int) -> void:
	var order: Array[int] = [
		WeaponSlot.UNARMED, WeaponSlot.PISTOL, WeaponSlot.SMG,
		WeaponSlot.SHOTGUN, WeaponSlot.SNIPER, WeaponSlot.GRENADE,
		WeaponSlot.KNIFE, WeaponSlot.BAT,
	]
	var cur_idx: int = order.find(current_slot)
	if cur_idx == -1:
		cur_idx = 0
	for step in range(1, order.size() + 1):
		var cand: int = order[(cur_idx + dir * step + order.size() * 4) % order.size()]
		if is_slot_unlocked(cand):
			set_tier(cand)
			return


func is_automatic() -> bool:
	return current_auto


func is_sniper_selected() -> bool:
	return current_slot == WeaponSlot.SNIPER


func is_grenade_selected() -> bool:
	return current_slot == WeaponSlot.GRENADE


func get_left_hand_grip_world_pos() -> Vector3:
	if _skeleton != null and _weapon_root != null and _left_hand_grip != null:
		var hand_r_idx: int = _skeleton.find_bone("DEF-hand.R")
		if hand_r_idx != -1:
			var hand_world: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(hand_r_idx)
			return (hand_world * _weapon_root.transform * _left_hand_grip.transform).origin
	if _left_hand_grip != null and is_instance_valid(_left_hand_grip):
		return _left_hand_grip.global_position
	if _weapon_root != null and is_instance_valid(_weapon_root):
		return _weapon_root.global_position
	if _owner_body != null:
		return _owner_body.global_position + Vector3(0.0, 1.25, 0.25)
	return Vector3.ZERO


func get_current_mag() -> int:
	return int(_mag_ammo.get(current_slot, current_mag_size))


func get_reload_progress() -> float:
	if not is_reloading or reload_duration <= 0.01:
		return 0.0
	return clampf(1.0 - (_reload_timer / reload_duration), 0.0, 1.0)


func get_ammo_text() -> String:
	if is_melee_selected():
		return "MELEE"
	if current_slot == WeaponSlot.GRENADE:
		return "READY" if _grenade_cooldown <= 0.0 else "RECHARGE %.1fs" % _grenade_cooldown
	if is_reloading:
		return "RELOADING..."
	return "%d / %d" % [get_current_mag(), maxi(0, int(_reserve_ammo.get(current_slot, 0)))]


func get_tier_info() -> Dictionary:
	var preset: Dictionary = TIER_PRESETS.get(current_slot, TIER_PRESETS[WeaponSlot.PISTOL])
	return {
		"slot": current_slot,
		"tier": current_hit_tier,
		"label": str(preset["label"]),
		"damage": base_damage,
		"impulse": hit_impulse,
		"cooldown": fire_cooldown,
		"recoil": recoil_kick,
		"mag": get_current_mag(),
		"mag_size": current_mag_size,
		"reloading": is_reloading,
	}


func start_reload() -> bool:
	if is_reloading or _is_detached or current_slot == WeaponSlot.GRENADE:
		return false
	if get_current_mag() >= current_mag_size:
		return false
	if int(_reserve_ammo.get(current_slot, 0)) <= 0:
		return false
	is_reloading = true
	_reload_timer = reload_duration
	if _owner_body != null:
		var sfx_name: String = "reload"
		match current_slot:
			WeaponSlot.PISTOL:
				sfx_name = "pistol_reload"
			WeaponSlot.SMG:
				sfx_name = "smg_reload"
			WeaponSlot.SHOTGUN:
				sfx_name = "shotgun_reload"
			WeaponSlot.SNIPER:
				sfx_name = "sniper_reload"
		SFXManager.play_3d(_owner_body.get_tree(), sfx_name, _owner_body.global_position + Vector3.UP * 1.2, -3.0, 0.04)
	reload_started.emit()
	return true


func cancel_reload() -> void:
	is_reloading = false
	_reload_timer = 0.0


func trigger_muzzle_flash() -> void:
	if _muzzle_light != null:
		_muzzle_light.visible = true
		_flash_timer = 0.06


func get_aim_target_point() -> Vector3:
	if _camera == null or _owner_body == null:
		return Vector3.ZERO
	var viewport: Viewport = _camera.get_viewport()
	if viewport == null:
		return _camera.global_position - _camera.global_transform.basis.z * 50.0
	var center: Vector2 = viewport.get_visible_rect().size * 0.5
	var ray_origin: Vector3 = _camera.project_ray_origin(center)
	var ray_dir: Vector3 = _camera.project_ray_normal(center)
	var space: PhysicsDirectSpaceState3D = _owner_body.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_origin + ray_dir * weapon_range,
		1 | 8 | 16
	)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = _build_self_exclude_rids()
	var result: Dictionary = space.intersect_ray(query)
	if not result.is_empty():
		return result["position"]
	return ray_origin + ray_dir * 50.0


func get_muzzle_world_pos() -> Vector3:
	if _muzzle_point != null and is_instance_valid(_muzzle_point):
		return _muzzle_point.global_position
	if _owner_body != null:
		return _owner_body.global_position + Vector3(0.0, 1.38, 0.0)
	return Vector3.ZERO


func check_muzzle_obstruction(aim_target_point: Vector3) -> Dictionary:
	if _is_detached or _owner_body == null or aim_target_point == Vector3.ZERO:
		return {"obstructed": false, "point": aim_target_point}
	var muzzle_pos: Vector3 = get_muzzle_world_pos()
	var total_dist: float = muzzle_pos.distance_to(aim_target_point)
	if total_dist < 0.45:
		return {"obstructed": false, "point": aim_target_point}
	var space: PhysicsDirectSpaceState3D = _owner_body.get_world_3d().direct_space_state
	if space == null:
		return {"obstructed": false, "point": aim_target_point}
	var q := PhysicsRayQueryParameters3D.create(muzzle_pos, aim_target_point, 1 | 8 | 16)
	q.collide_with_areas = true
	q.collide_with_bodies = true
	q.exclude = _build_self_exclude_rids()
	var res: Dictionary = space.intersect_ray(q)
	if res.is_empty():
		return {"obstructed": false, "point": aim_target_point}
	var hit_pt: Vector3 = res["position"]
	var hit_dist: float = muzzle_pos.distance_to(hit_pt)
	var col: Object = res["collider"]
	var is_character: bool = (col is Area3D and (col as Area3D).has_meta("hit_bone")) or (col is PhysicalBone3D) or (col is Node and (col as Node).has_method("take_hit"))
	if not is_character and hit_dist < total_dist - 0.35:
		return {"obstructed": true, "point": hit_pt}
	return {"obstructed": false, "point": aim_target_point}


func update_laser_sight(enabled: bool, target_world_pos: Vector3, hit_mask: int = 1 | 2) -> void:
	if not enabled or _is_detached or _owner_body == null or target_world_pos == Vector3.ZERO:
		if _laser_beam != null:
			_laser_beam.visible = false
		if _laser_dot != null:
			_laser_dot.visible = false
		return
	var scene_root: Node = _owner_body.get_tree().current_scene
	if scene_root == null:
		return
	if _laser_beam == null:
		_laser_beam = MeshInstance3D.new()
		_laser_beam.name = "SniperLaserBeam"
		_laser_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bm := BoxMesh.new()
		bm.size = Vector3(0.008, 0.008, 1.0)
		_laser_beam.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.06, 0.06, 0.85)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_laser_beam.material_override = mat
		scene_root.add_child(_laser_beam)
	if _laser_dot == null:
		_laser_dot = MeshInstance3D.new()
		_laser_dot.name = "SniperLaserDot"
		_laser_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := SphereMesh.new()
		sm.radius = 0.035
		sm.height = 0.07
		_laser_dot.mesh = sm
		var dmat := StandardMaterial3D.new()
		dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dmat.albedo_color = Color(1.0, 0.15, 0.10, 0.95)
		dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_laser_dot.material_override = dmat
		scene_root.add_child(_laser_dot)

	var muzzle_pos: Vector3 = get_muzzle_world_pos()
	var dir: Vector3 = (target_world_pos - muzzle_pos).normalized()
	if dir.length_squared() < 0.001:
		return
	var end_pt: Vector3 = muzzle_pos + dir * 45.0
	var space: PhysicsDirectSpaceState3D = _owner_body.get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(muzzle_pos, end_pt, hit_mask)
		q.exclude = _build_self_exclude_rids()
		var res: Dictionary = space.intersect_ray(q)
		if not res.is_empty():
			end_pt = res["position"]
	var dist: float = maxf(muzzle_pos.distance_to(end_pt), 0.05)
	_laser_beam.visible = true
	_laser_beam.global_position = muzzle_pos.lerp(end_pt, 0.5)
	_laser_beam.look_at(end_pt, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	_laser_beam.scale = Vector3(1.0, 1.0, dist)
	_laser_dot.visible = true
	_laser_dot.global_position = end_pt - dir * 0.02


func _build_self_exclude_rids() -> Array[RID]:
	var exclude_rids: Array[RID] = []
	if _owner_body != null:
		exclude_rids.append(_owner_body.get_rid())
	if _skeleton != null:
		for child in _skeleton.get_children():
			if child is PhysicalBoneSimulator3D:
				for pb in child.get_children():
					if pb is PhysicalBone3D:
						exclude_rids.append(pb.get_rid())
			elif child is BoneAttachment3D:
				for sub in child.get_children():
					if sub is Area3D:
						exclude_rids.append((sub as Area3D).get_rid())
	return exclude_rids


func _build_weapon_attachment() -> void:
	var existing := _skeleton.get_node_or_null("RightHandWeapon")
	if existing != null:
		existing.queue_free()

	_hand_attachment = BoneAttachment3D.new()
	_hand_attachment.name = "RightHandWeapon"
	_hand_attachment.bone_name = "DEF-hand.R"
	_skeleton.add_child(_hand_attachment)

	_weapon_root = Node3D.new()
	_weapon_root.name = "PlaceholderCarbine"
	_weapon_root.position = Vector3(0.0, 0.06, 0.03)
	_weapon_root.rotation_degrees = Vector3(-90.0, 180.0, 0.0)
	_hand_attachment.add_child(_weapon_root)

	_gun_visual = Node3D.new()
	_gun_visual.name = "GunVisual"
	_weapon_root.add_child(_gun_visual)

	var gunmetal := StandardMaterial3D.new()
	gunmetal.albedo_color = Color(0.16, 0.18, 0.21)
	gunmetal.metallic = 0.65
	gunmetal.roughness = 0.38

	var polymer := StandardMaterial3D.new()
	polymer.albedo_color = Color(0.08, 0.09, 0.10)
	polymer.roughness = 0.8

	_gun_slot_meshes.clear()
	for slot_id in [WeaponSlot.PISTOL, WeaponSlot.SMG, WeaponSlot.SHOTGUN, WeaponSlot.SNIPER]:
		_rebuild_gun_slot_mesh(slot_id)

	_knife_visual = Node3D.new()
	_knife_visual.name = "KnifeVisual"
	_weapon_root.add_child(_knife_visual)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.76, 0.80, 0.85)
	steel.metallic = 0.88
	steel.roughness = 0.22
	var k_handle := _make_box(Vector3(0.024, 0.032, 0.11), Vector3(0.0, 0.0, -0.02), polymer)
	var k_guard := _make_box(Vector3(0.042, 0.052, 0.014), Vector3(0.0, 0.004, 0.04), gunmetal)
	var k_blade := _make_box(Vector3(0.010, 0.028, 0.18), Vector3(0.0, 0.008, 0.135), steel)
	_knife_visual.add_child(k_handle)
	_knife_visual.add_child(k_guard)
	_knife_visual.add_child(k_blade)

	_bat_visual = Node3D.new()
	_bat_visual.name = "BatVisual"
	_weapon_root.add_child(_bat_visual)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.62, 0.41, 0.21)
	wood.roughness = 0.55
	var b_grip := _make_box(Vector3(0.032, 0.032, 0.22), Vector3(0.0, 0.0, 0.02), polymer)
	var b_barrel := MeshInstance3D.new()
	var b_cyl := CylinderMesh.new()
	b_cyl.top_radius = 0.034
	b_cyl.bottom_radius = 0.018
	b_cyl.height = 0.54
	b_barrel.mesh = b_cyl
	b_barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	b_barrel.position = Vector3(0.0, 0.0, 0.38)
	b_barrel.material_override = wood
	_bat_visual.add_child(b_grip)
	_bat_visual.add_child(b_barrel)

	_muzzle_point = Marker3D.new()
	_muzzle_point.name = "MuzzlePoint"
	_muzzle_point.position = Vector3(0.0, 0.042, 0.36)
	_weapon_root.add_child(_muzzle_point)

	_left_hand_grip = Marker3D.new()
	_left_hand_grip.name = "LeftHandGrip"
	_left_hand_grip.position = Vector3(0.0, -0.02, -0.01) if current_slot == WeaponSlot.PISTOL else Vector3(0.0, 0.015, 0.14)
	_weapon_root.add_child(_left_hand_grip)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.72, 0.28)
	_muzzle_light.light_energy = 3.5
	_muzzle_light.omni_range = 3.5
	_muzzle_light.visible = false
	_muzzle_point.add_child(_muzzle_light)

	_update_weapon_visuals()


func _rebuild_gun_slot_mesh(slot_id: int) -> void:
	if _gun_visual == null:
		return
	if _gun_slot_meshes.has(slot_id):
		var old_n: Variant = _gun_slot_meshes[slot_id]
		if old_n is Node and is_instance_valid(old_n):
			(old_n as Node).queue_free()
	var wid: String = get_equipped_weapon_id(slot_id)
	var mi: MeshInstance3D = WeaponCatalogScript.build_gun_mesh_instance(wid)
	if mi == null:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.16, 0.18, 0.21)
		fallback.metallic = 0.65
		fallback.roughness = 0.38
		mi = _make_box(Vector3(0.045, 0.065, 0.28), Vector3(0.0, 0.03, 0.08), fallback)
	mi.visible = (slot_id == current_slot)
	_gun_visual.add_child(mi)
	_gun_slot_meshes[slot_id] = mi


func _make_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	return mi


func _process(delta: float) -> void:
	var unscaled_dt: float = delta / maxf(Engine.time_scale, 0.05)
	if _grenade_cooldown > 0.0:
		_grenade_cooldown = maxf(0.0, _grenade_cooldown - unscaled_dt)
	if _cooldown_timer > 0.0:
		var cd_dt: float = delta
		if _owner_body is PlayerController and Engine.time_scale < 0.99:
			if current_slot in [WeaponSlot.SHOTGUN, WeaponSlot.SNIPER]:
				cd_dt = unscaled_dt
			elif current_slot == WeaponSlot.SMG:
				cd_dt = unscaled_dt * 0.80
			else:
				cd_dt = unscaled_dt * 0.90
		_cooldown_timer = maxf(0.0, _cooldown_timer - cd_dt)
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and _muzzle_light != null:
			_muzzle_light.visible = false
	if is_reloading:
		var rel_dt: float = lerpf(delta, unscaled_dt, 0.65) if (_owner_body is PlayerController and Engine.time_scale < 0.99) else delta
		_reload_timer -= rel_dt * reload_speed_multiplier
		if _reload_timer <= 0.0:
			is_reloading = false
			_reload_timer = 0.0
			var cur_m: int = get_current_mag()
			var need: int = maxi(0, current_mag_size - cur_m)
			var avail: int = maxi(0, int(_reserve_ammo.get(current_slot, 0)))
			var take: int = mini(need, avail)
			_mag_ammo[current_slot] = cur_m + take
			_reserve_ammo[current_slot] = avail - take
			reload_finished.emit()


func detach_as_physics_prop(extra_velocity: Vector3 = Vector3.ZERO) -> RigidBody3D:
	if _is_detached or _weapon_root == null or _owner_body == null:
		return null
	cancel_reload()
	_is_detached = true
	_weapon_root.visible = false
	if _laser_beam != null:
		_laser_beam.visible = false
	if _laser_dot != null:
		_laser_dot.visible = false
	if _muzzle_light != null:
		_muzzle_light.visible = false

	var parent_node: Node = _owner_body.get_tree().current_scene
	if parent_node == null:
		parent_node = _owner_body.get_parent()
	if parent_node == null:
		return null

	var rb := RigidBody3D.new()
	rb.name = "DroppedWeapon_" + String(_owner_body.name)
	rb.mass = 2.4
	rb.collision_layer = 8
	rb.collision_mask = 1
	parent_node.add_child(rb)
	rb.global_transform = _weapon_root.global_transform

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.06, 0.12, 0.42)
	col.shape = box
	col.position = Vector3(0.0, 0.02, 0.10)
	rb.add_child(col)

	var active_vis: Node3D = _gun_visual if is_firearm_selected() else (_knife_visual if current_slot == WeaponSlot.KNIFE else _bat_visual)
	if active_vis != null:
		for child in active_vis.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).visible:
				var dup: MeshInstance3D = (child as MeshInstance3D).duplicate() as MeshInstance3D
				rb.add_child(dup)

	rb.linear_velocity = extra_velocity + Vector3(randf_range(-1.2, 1.2), 1.6, randf_range(-1.2, 1.2))
	rb.angular_velocity = Vector3(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0), randf_range(-4.0, 4.0))
	_dropped_prop = rb

	var tree := _owner_body.get_tree()
	if tree != null:
		var rb_wr: WeakRef = weakref(rb)
		tree.create_timer(18.0).timeout.connect(func() -> void:
			var r_obj: Variant = rb_wr.get_ref()
			if r_obj != null and is_instance_valid(r_obj):
				(r_obj as Node).queue_free()
		)
	return rb


func reattach_weapon() -> void:
	if _dropped_prop != null and is_instance_valid(_dropped_prop):
		_dropped_prop.queue_free()
	_dropped_prop = null
	_is_detached = false
	cancel_reload()
	_mag_ammo[WeaponSlot.PISTOL] = 12
	_mag_ammo[WeaponSlot.SMG] = 30
	_mag_ammo[WeaponSlot.SHOTGUN] = 6
	_mag_ammo[WeaponSlot.SNIPER] = 5
	_update_weapon_visuals()


func compute_grenade_throw_velocity(aim_point: Vector3, from_pos: Vector3) -> Vector3:
	var to_target: Vector3 = aim_point - from_pos
	var horiz: Vector3 = Vector3(to_target.x, 0.0, to_target.z)
	var dist: float = clampf(horiz.length(), 2.0, 22.0)
	var dir: Vector3 = horiz.normalized() if horiz.length_squared() > 0.01 else Vector3.FORWARD
	var speed_h: float = clampf(dist * 0.85, 6.5, 16.5)
	var vy: float = clampf(4.2 + (to_target.y * 0.45) + dist * 0.16, 3.0, 10.5)
	return dir * speed_h + Vector3(0.0, vy, 0.0)


func compute_grenade_arc(from_pos: Vector3, throw_vel: Vector3, steps: int = 24, dt: float = 0.06) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	var g: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * 1.6
	var p: Vector3 = from_pos
	var v: Vector3 = throw_vel
	pts.append(p)
	for i in range(steps):
		v.y -= g * dt
		p += v * dt
		pts.append(p)
		if p.y < 0.05:
			break
	return pts


func throw_grenade(from_pos: Vector3, throw_vel: Vector3) -> FragGrenade:
	if _owner_body == null or _cooldown_timer > 0.0 or _grenade_cooldown > 0.0:
		return null
	var root: Node = _owner_body.get_tree().current_scene
	if root == null:
		return null
	_cooldown_timer = 0.55
	_grenade_cooldown = grenade_cooldown_duration * grenade_cd_mult
	var g: FragGrenade = FragGrenade.new()
	g.thrower = _owner_body
	root.add_child(g)
	g.global_position = from_pos
	g.linear_velocity = throw_vel
	g.angular_velocity = Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
	SFXManager.play_3d(_owner_body.get_tree(), "grenade_pin", from_pos, -2.0, 0.05)
	fired.emit(0.025)
	return g


func _build_shotgun_cone_dirs(base_dir: Vector3, half_angle_rad: float) -> Array[Vector3]:
	var dirs: Array[Vector3] = []
	var ref: Vector3 = Vector3.UP if absf(base_dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right_v: Vector3 = base_dir.cross(ref).normalized()
	var up_v: Vector3 = right_v.cross(base_dir).normalized()

	# 1 center + 3 inner ring + 6 outer ring = 10 consistent pellets
	dirs.append(base_dir.normalized())
	for i in range(3):
		var a: float = float(i) * (TAU / 3.0) + randf_range(-0.2, 0.2)
		var r: float = half_angle_rad * randf_range(0.32, 0.52)
		var offset: Vector3 = (right_v * cos(a) + up_v * sin(a)) * tan(r)
		dirs.append((base_dir + offset).normalized())
	for j in range(6):
		var a2: float = float(j) * (TAU / 6.0) + randf_range(-0.18, 0.18)
		var r2: float = half_angle_rad * randf_range(0.72, 1.0)
		var offset2: Vector3 = (right_v * cos(a2) + up_v * sin(a2)) * tan(r2)
		dirs.append((base_dir + offset2).normalized())
	return dirs


func fire(is_aiming: bool) -> bool:
	if _is_detached or _cooldown_timer > 0.0 or _camera == null or _owner_body == null:
		return false
	if is_reloading or current_slot == WeaponSlot.GRENADE:
		return false

	var mag: int = get_current_mag()
	if mag <= 0:
		start_reload()
		return false

	_mag_ammo[current_slot] = mag - 1
	_cooldown_timer = fire_cooldown / maxf(fire_rate_mult, 0.5)
	if _muzzle_light != null:
		_muzzle_light.visible = true
		_flash_timer = 0.05

	var viewport := _camera.get_viewport()
	var center := viewport.get_visible_rect().size * 0.5
	var ray_origin := _camera.project_ray_origin(center)
	var base_dir := _camera.project_ray_normal(center)

	var space := _owner_body.get_world_3d().direct_space_state
	var exclude_rids: Array[RID] = _build_self_exclude_rids()
	var muzzle_world := _muzzle_point.global_position if _muzzle_point != null else _owner_body.global_position + Vector3(0.0, 1.4, 0.0)

	var ray_dirs: Array[Vector3] = []
	if current_slot == WeaponSlot.SHOTGUN:
		var cone: float = current_spread * (1.0 if is_aiming else 1.25)
		ray_dirs = _build_shotgun_cone_dirs(base_dir, cone)
	else:
		var spread_amt: float = current_spread * (1.0 if is_aiming else 1.65)
		var d: Vector3 = base_dir
		if spread_amt > 0.0001:
			d = (d + Vector3(
				randf_range(-spread_amt, spread_amt),
				randf_range(-spread_amt, spread_amt),
				randf_range(-spread_amt, spread_amt)
			)).normalized()
		ray_dirs.append(d)

	var is_sniper: bool = (current_slot == WeaponSlot.SNIPER)
	for ray_dir in ray_dirs:
		var query := PhysicsRayQueryParameters3D.create(
			ray_origin,
			ray_origin + ray_dir * weapon_range,
			1 | 8 | 16
		)
		query.collide_with_areas = true
		query.collide_with_bodies = true
		query.exclude = exclude_rids
		var result := space.intersect_ray(query)

		var hit_point := ray_origin + ray_dir * weapon_range
		if not result.is_empty():
			hit_point = result["position"]
			var hit_normal: Vector3 = result.get("normal", Vector3.UP)
			var hit_dist: float = muzzle_world.distance_to(hit_point)
			_spawn_impact_spark(hit_point)
			_handle_hit(result["collider"], hit_point, ray_dir, hit_normal, hit_dist)

		_spawn_tracer(muzzle_world, hit_point, is_sniper)

	_spawn_shell_casing()
	var tree: SceneTree = _owner_body.get_tree()
	var shot_vol_db: float = -8.5 if _att_noise_mult < 0.5 else -2.0
	SFXManager.play_3d(tree, current_sfx, muzzle_world, shot_vol_db, 0.07)
	if get_current_mag() > 0:
		var body_wr: WeakRef = weakref(_owner_body)
		if current_slot == WeaponSlot.SNIPER:
			tree.create_timer(0.32).timeout.connect(func() -> void:
				var b_obj: Variant = body_wr.get_ref()
				if b_obj != null and is_instance_valid(b_obj):
					SFXManager.play_3d(tree, "bolt_cycle", (b_obj as Node3D).global_position + Vector3.UP * 1.3, -4.0, 0.04)
			)
		elif current_slot == WeaponSlot.SHOTGUN:
			tree.create_timer(0.22).timeout.connect(func() -> void:
				var b_obj: Variant = body_wr.get_ref()
				if b_obj != null and is_instance_valid(b_obj):
					SFXManager.play_3d(tree, "shotgun_pump", (b_obj as Node3D).global_position + Vector3.UP * 1.3, -4.0, 0.04)
			)

	fired.emit(recoil_kick)
	if get_current_mag() <= 0:
		start_reload()
	return true


func fire_at_target(target_world_pos: Vector3, spread: float = 0.025, hit_mask: int = 1 | 2) -> bool:
	if _is_detached or _cooldown_timer > 0.0 or _owner_body == null:
		return false

	_cooldown_timer = fire_cooldown
	if _muzzle_light != null:
		_muzzle_light.visible = true
		_flash_timer = 0.05

	var muzzle_world: Vector3 = _muzzle_point.global_position if _muzzle_point != null else _owner_body.global_position + Vector3(0.0, 1.4, 0.0)
	var ray_dir: Vector3 = (target_world_pos - muzzle_world).normalized()
	if spread > 0.0:
		ray_dir = (ray_dir + Vector3(
			randf_range(-spread, spread),
			randf_range(-spread, spread),
			randf_range(-spread, spread)
		)).normalized()

	var space: PhysicsDirectSpaceState3D = _owner_body.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		muzzle_world,
		muzzle_world + ray_dir * weapon_range,
		hit_mask
	)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = _build_self_exclude_rids()
	var result: Dictionary = space.intersect_ray(query)

	var hit_point: Vector3 = muzzle_world + ray_dir * weapon_range
	if not result.is_empty():
		hit_point = result["position"]
		var hit_normal: Vector3 = result.get("normal", Vector3.UP)
		_spawn_impact_spark(hit_point)
		_handle_hit(result["collider"], hit_point, ray_dir, hit_normal, muzzle_world.distance_to(hit_point))

	_spawn_tracer(muzzle_world, hit_point, false)
	_spawn_shell_casing()
	SFXManager.play_3d(_owner_body.get_tree(), current_sfx, muzzle_world, -4.0, 0.08)
	fired.emit(recoil_kick)
	return true


func _handle_hit(collider: Object, hit_point: Vector3, shot_dir: Vector3, hit_normal: Vector3 = Vector3.UP, hit_dist: float = 5.0) -> void:
	if collider is Area3D and (collider as Area3D).has_meta("enemy_shield"):
		var sh_owner_v: Variant = (collider as Area3D).get_meta("shield_owner")
		if sh_owner_v is EnemyAI and sh_owner_v != _owner_body:
			var sh_enemy := sh_owner_v as EnemyAI
			var sh_fwd: Vector3 = Vector3(sin(sh_enemy.visual_root.rotation.y), 0.0, cos(sh_enemy.visual_root.rotation.y)).normalized()
			var shot_flat := Vector3(shot_dir.x, 0.0, shot_dir.z).normalized()
			if shot_flat.dot(sh_fwd) <= 0.20:
				sh_enemy.damage_shield(base_damage, hit_point, hit_normal)
				return
			# Hit from behind the planar shield: bypass shield and hit enemy body
			collider = sh_enemy
	if collider is DestructibleWall:
		(collider as DestructibleWall).damage_wall(base_damage, hit_point, shot_dir, hit_impulse)
		return
	if collider.has_method("damage_furniture"):
		collider.damage_furniture(base_damage, hit_point, shot_dir, hit_impulse)
		return
	if collider is RigidBody3D and (collider as RigidBody3D).has_meta("throw_kind"):
		if ThrowableProp.handle_bullet_hit(collider as RigidBody3D, hit_point, shot_dir, _owner_body):
			return

	var enemy_node: Node = null
	var struck_bone := ""

	if collider is Area3D and (collider as Area3D).has_meta("hit_bone"):
		var area := collider as Area3D
		struck_bone = str(area.get_meta("hit_bone"))
		var owner_val: Variant = area.get_meta("enemy_owner")
		if owner_val is Node:
			enemy_node = owner_val as Node
	elif collider is PhysicalBone3D:
		var pb := collider as PhysicalBone3D
		struck_bone = pb.bone_name
		var p: Node = pb
		while p != null:
			if p.has_method("take_hit"):
				enemy_node = p
				break
			p = p.get_parent()
	elif collider is Node and collider.has_method("take_hit"):
		enemy_node = collider as Node
	elif collider is RigidBody3D:
		var rb := collider as RigidBody3D
		rb.sleeping = false
		rb.apply_impulse(shot_dir * hit_impulse * 0.55, hit_point - rb.global_position)
		return

	if enemy_node == null or enemy_node == _owner_body:
		return
	if _owner_body is EnemyAI and enemy_node is EnemyAI:
		if (enemy_node as EnemyAI).ai_state != EnemyAI.AIState.MEATSHIELD_HELD:
			return

	if struck_bone.is_empty() and enemy_node.has_method("resolve_bone_at_point"):
		struck_bone = enemy_node.resolve_bone_at_point(hit_point)

	var is_headshot := (struck_bone == "DEF-head")
	var torso_center := (enemy_node as Node3D).global_position + Vector3(0.0, 1.05, 0.0)
	var lever := hit_point - torso_center
	var rot_torque := lever.cross(shot_dir) * torque_scale
	var impulse := hit_impulse * (1.55 if is_headshot else 1.0)
	var applied_tier: int = current_hit_tier
	var is_meatshield_target: bool = (enemy_node is EnemyAI and (enemy_node as EnemyAI).ai_state == EnemyAI.AIState.MEATSHIELD_HELD)
	var can_dismember: bool = false
	match current_slot:
		WeaponSlot.PISTOL:
			can_dismember = (hit_dist <= (14.0 if is_meatshield_target else 4.5)) or (is_headshot and hit_dist <= 9.0)
		WeaponSlot.SMG:
			can_dismember = (hit_dist <= (16.0 if is_meatshield_target else 5.5)) or (is_headshot and hit_dist <= 10.0)
		WeaponSlot.SHOTGUN:
			can_dismember = (hit_dist <= (16.0 if is_meatshield_target else 10.5)) or is_headshot
			if hit_dist < 6.5:
				applied_tier = HitTier.HEAVY
				impulse = maxf(impulse, 7.5)
			else:
				applied_tier = HitTier.MEDIUM
		WeaponSlot.SNIPER:
			can_dismember = true

	var hs_mult: float = (2.25 * headshot_damage_mult) if is_headshot else 1.0
	var is_limb_bone: bool = (
		"arm" in struck_bone or "hand" in struck_bone
		or "thigh" in struck_bone or "shin" in struck_bone or "foot" in struck_bone
	)
	var nonlethal_limb_cripple: bool = (
		is_limb_bone
		and current_slot in [WeaponSlot.SHOTGUN, WeaponSlot.SNIPER]
		and not is_meatshield_target
		and enemy_node is EnemyAI
	)
	var was_alive: bool = (enemy_node is EnemyAI and (enemy_node as EnemyAI).ai_state != EnemyAI.AIState.DEAD)
	if _owner_body != null:
		BloodVFX.spawn_blood_impact(_owner_body.get_tree(), hit_point, shot_dir, hit_normal, applied_tier == HitTier.HEAVY or is_headshot)
		SFXManager.play_3d(_owner_body.get_tree(), "flesh_hit", hit_point, -3.0, 0.1)

	if enemy_node is EnemyAI:
		(enemy_node as EnemyAI).take_hit(base_damage * damage_multiplier * hs_mult, hit_point, shot_dir, struck_bone, impulse, rot_torque, applied_tier, can_dismember, nonlethal_limb_cripple)
	else:
		enemy_node.take_hit(base_damage * damage_multiplier * hs_mult, hit_point, shot_dir, struck_bone, impulse, rot_torque, applied_tier, can_dismember)
	if was_alive and enemy_node is EnemyAI and (enemy_node as EnemyAI).ai_state == EnemyAI.AIState.DEAD and _owner_body is PlayerController:
		SFXManager.play_2d(_owner_body.get_tree(), "player_killshot", -2.0, 0.03)
		if (_owner_body as PlayerController).has_method("refill_cool_on_kill"):
			(_owner_body as PlayerController).refill_cool_on_kill(is_headshot, false)
	hit_confirmed.emit(is_headshot)


func _spawn_tracer(from_pos: Vector3, to_pos: Vector3, is_sniper: bool = false) -> void:
	var dist := from_pos.distance_to(to_pos)
	if dist < 0.05:
		return

	var scene_root := _owner_body.get_tree().current_scene
	if scene_root == null:
		return

	var in_slowmo: bool = Engine.time_scale < 0.75
	var thickness: float = 0.036 if is_sniper else (0.030 if in_slowmo else 0.018)
	var fade_time: float = 0.24 if is_sniper else (0.15 if in_slowmo else 0.07)

	var tracer := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(thickness, thickness, dist)
	tracer.mesh = box

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if is_sniper:
		mat.albedo_color = Color(1.0, 0.96, 0.72, 0.98)
	else:
		mat.albedo_color = Color(1.0, 0.78, 0.25, 0.96) if in_slowmo else Color(1.0, 0.88, 0.38, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tracer.material_override = mat

	scene_root.add_child(tracer)
	tracer.global_position = from_pos.lerp(to_pos, 0.5)
	tracer.look_at(to_pos, Vector3.UP if absf((to_pos - from_pos).normalized().y) < 0.98 else Vector3.RIGHT)

	var tw := tracer.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, fade_time)
	tw.tween_callback(tracer.queue_free)


func _spawn_shell_casing() -> void:
	if _weapon_root == null or _owner_body == null:
		return
	var scene_root := _owner_body.get_tree().current_scene
	if scene_root == null:
		return

	var in_slowmo: bool = Engine.time_scale < 0.75
	var casing := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.008 if in_slowmo else 0.005
	cyl.bottom_radius = 0.008 if in_slowmo else 0.005
	cyl.height = 0.028 if in_slowmo else 0.02
	casing.mesh = cyl

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.75, 0.22)
	mat.metallic = 0.8
	mat.roughness = 0.25
	casing.material_override = mat

	scene_root.add_child(casing)
	casing.global_position = _weapon_root.global_position + _weapon_root.global_transform.basis.x * 0.06
	var eject_vel: Vector3 = (_weapon_root.global_transform.basis.x * randf_range(1.2, 2.2) + Vector3.UP * randf_range(1.4, 2.4))
	var target_pos: Vector3 = casing.global_position + eject_vel * 0.28 + Vector3(0.0, -0.85, 0.0)
	var tw := casing.create_tween()
	tw.set_parallel(true)
	tw.tween_property(casing, "global_position", target_pos, 0.35 if in_slowmo else 0.22)
	tw.tween_property(casing, "rotation_degrees", Vector3(360.0, 220.0, 180.0), 0.35 if in_slowmo else 0.22)
	tw.set_parallel(false)
	tw.tween_callback(casing.queue_free)


func _spawn_impact_spark(pos: Vector3) -> void:
	var scene_root := _owner_body.get_tree().current_scene
	if scene_root == null:
		return

	var spark := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.045
	sphere.height = 0.09
	spark.mesh = sphere

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.15, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark.material_override = mat

	scene_root.add_child(spark)
	spark.global_position = pos

	var tw := spark.create_tween()
	tw.tween_property(spark, "scale", Vector3.ONE * 1.8, 0.09)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.09)
	tw.tween_callback(spark.queue_free)
