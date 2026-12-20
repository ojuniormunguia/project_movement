class_name EuphoriaSDK
extends RefCounted
## Native Godot 4 + Jolt Euphoria-style procedural character physics SDK.
## Mirrors NaturalMotion Euphoria / Delirium SDK message-driven architecture:
##   configureBalance, stayUpright, bodyBalance, staggerFall, shot,
##   reachForWound, catchFall, grab, highFall, pedalLegs, bodyWrithe, headLook.
## Outputs desired per-bone target Eulers, blend weights, regional muscle tones,
## and bounded world forces/angular nudges for SoftRagdollController's motor solver.

enum Preset {
	GTA_IV = 0,
	MAX_PAYNE_3 = 1,
	HYPER_EUPHORIA = 2,
}

static var active_preset: int = Preset.GTA_IV

const PRESET_CONFIGS: Dictionary = {
	Preset.GTA_IV: {
		"name": "GTA IV Classic",
		"balance_time": 1.35,
		"max_steps": 6,
		"fail_tilt_deg": 54.0,
		"leg_stiffness": 1.08,
		"arm_windmill": 1.15,
		"writhe_dur": 2.1,
		"grab_strength": 1.0,
		"crouch_scale": 1.0,
		"stumble_impulse_scale": 1.0,
	},
	Preset.MAX_PAYNE_3: {
		"name": "Max Payne 3",
		"balance_time": 0.85,
		"max_steps": 4,
		"fail_tilt_deg": 48.0,
		"leg_stiffness": 0.92,
		"arm_windmill": 0.85,
		"writhe_dur": 1.4,
		"grab_strength": 0.75,
		"crouch_scale": 1.25,
		"stumble_impulse_scale": 1.18,
	},
	Preset.HYPER_EUPHORIA: {
		"name": "Hyper Euphoria",
		"balance_time": 1.75,
		"max_steps": 8,
		"fail_tilt_deg": 60.0,
		"leg_stiffness": 1.18,
		"arm_windmill": 1.45,
		"writhe_dur": 2.6,
		"grab_strength": 1.35,
		"crouch_scale": 1.20,
		"stumble_impulse_scale": 1.05,
	},
}

const KNOWN_MESSAGES: Array[String] = [
	"configureBalance",
	"stayUpright",
	"bodyBalance",
	"staggerFall",
	"shot",
	"reachForWound",
	"catchFall",
	"grab",
	"highFall",
	"pedalLegs",
	"bodyWrithe",
	"headLook",
	"stopAllBehaviors",
]

var _behaviors: Dictionary = {} # msg_name -> Dictionary state
var _bone_muscle_scales: Dictionary = {} # bone_name -> float (0.1..1.5)
var _bone_buckle_timers: Dictionary = {} # bone_name -> float

# ConfigureBalance state
var _cfg_max_steps: int = 6
var _cfg_max_balance_time: float = 1.35
var _cfg_fail_tilt_deg: float = 54.0
var _cfg_give_up_height: float = 0.44
var _cfg_leg_stiffness: float = 1.08
var _cfg_step_clamp_scale: float = 1.0

# Dynamic stepping & ICP balance telemetry
var _balance_elapsed: float = 0.0
var _step_phase: float = 0.0
var _step_sign: float = 1.0
var _prev_step_half: int = 0
var _steps_taken: int = 0
var _balance_failed: bool = false
var _last_icp_pos: Vector3 = Vector3.ZERO
var _last_com_pos: Vector3 = Vector3.ZERO
var _last_com_vel: Vector3 = Vector3.ZERO
var _last_tilt_deg: float = 0.0
var _last_balance_score: float = 1.0

# Shot / flinch / gut fold internal timers
var _shot_elapsed: float = 0.0
var _shot_region: String = "torso"
var _shot_side: float = 0.0 # -1 left, +1 right, 0 center
var _shot_spine_fold: float = 0.0
var _shot_twist_deg: float = 0.0
var _shot_fling_timer: float = 0.0
var _shot_head_whip_timer: float = 0.0
var _shot_looseness: float = 0.0
var _shot_crouch_drop: float = 0.0

# ReachForWound local tracking
var _wound_bone: String = "DEF-spine.003"
var _wound_local_offset: Vector3 = Vector3.ZERO
var _wound_pending_world: Vector3 = Vector3.ZERO
var _wound_needs_local_capture: bool = false
var _wound_delay_timer: float = 0.0
var _wound_elapsed: float = 0.0
var _wound_duration: float = 1.8
var _wound_strength: float = 1.0
var _wound_two_handed: bool = false

# Grab internal state
var _grab_active: bool = false
var _grab_world_point: Vector3 = Vector3.ZERO
var _grab_arm_bone: String = "DEF-forearm.L"
var _grab_elapsed: float = 0.0
var _grab_scan_timer: float = 0.0
var _grab_cooldown: float = 0.0

# HeadLook internal state
var _head_look_target: Vector3 = Vector3.ZERO
var _head_look_timer: float = 0.0
var _head_look_weight: float = 0.75

# CatchFall ray cache
var _catch_fall_dir_world: Vector3 = Vector3.DOWN
var _catch_fall_has_surface: bool = false
var _catch_fall_surface_pos: Vector3 = Vector3.ZERO


static func set_active_preset(idx: int) -> void:
	active_preset = clampi(idx, Preset.GTA_IV, Preset.HYPER_EUPHORIA)


static func get_preset_config(idx: int = -1) -> Dictionary:
	var key: int = active_preset if idx < 0 else clampi(idx, Preset.GTA_IV, Preset.HYPER_EUPHORIA)
	return (PRESET_CONFIGS.get(key, PRESET_CONFIGS[Preset.GTA_IV]) as Dictionary).duplicate(true)


func post_message(msg_name: String, params: Dictionary = {}) -> void:
	if msg_name == "stopAllBehaviors":
		stop_all_behaviors()
		return
	if not KNOWN_MESSAGES.has(msg_name):
		return

	var cfg: Dictionary = get_preset_config()
	match msg_name:
		"configureBalance":
			_cfg_max_steps = int(params.get("max_steps", int(cfg["max_steps"])))
			_cfg_max_balance_time = float(params.get("max_balance_time", float(cfg["balance_time"])))
			_cfg_fail_tilt_deg = float(params.get("fail_tilt_deg", float(cfg["fail_tilt_deg"])))
			_cfg_give_up_height = float(params.get("give_up_height", 0.44))
			_cfg_leg_stiffness = float(params.get("leg_stiffness", float(cfg["leg_stiffness"])))
			_cfg_step_clamp_scale = float(params.get("step_clamp_scale", 1.0))
			_behaviors[msg_name] = params.duplicate(true)
			return
		"stayUpright":
			_behaviors[msg_name] = {
				"force_strength": float(params.get("force_strength", 11.5 * float(cfg["leg_stiffness"]))),
				"force_damping": float(params.get("force_damping", 0.65)),
				"turn_toward_velocity": bool(params.get("turn_toward_velocity", true)),
				"use_forces": bool(params.get("use_forces", true)),
			}
			return
		"bodyBalance":
			_balance_elapsed = 0.0
			_step_phase = 0.0
			_prev_step_half = 0
			_steps_taken = 0
			_balance_failed = false
			_step_sign = 1.0 if randf() >= 0.5 else -1.0
			_behaviors[msg_name] = {
				"use_body_turn": bool(params.get("use_body_turn", true)),
				"arm_windmill": float(params.get("arm_windmill", float(cfg["arm_windmill"]))),
				"step_freq": float(params.get("step_freq", 4.8)),
			}
			return
		"staggerFall":
			_behaviors[msg_name] = {
				"duration": float(params.get("duration", float(cfg["balance_time"]))),
				"lean_hunch": float(params.get("lean_hunch", 16.0)),
				"step_boost": float(params.get("step_boost", 1.25)),
				"elapsed": 0.0,
			}
			return
		"shot":
			_handle_shot_message(params, cfg)
			return
		"reachForWound":
			_wound_bone = String(params.get("body_part", "DEF-spine.003"))
			_wound_delay_timer = maxf(float(params.get("delay", 0.08)), 0.0)
			_wound_elapsed = 0.0
			_wound_duration = maxf(float(params.get("duration", 1.9)), 0.2)
			_wound_strength = clampf(float(params.get("strength", 1.0)), 0.1, 2.0)
			_wound_two_handed = bool(params.get("two_handed", false))
			if params.has("local_offset") and params["local_offset"] is Vector3:
				_wound_local_offset = params["local_offset"]
				_wound_needs_local_capture = false
			else:
				_wound_pending_world = params.get("hit_point", Vector3.ZERO) as Vector3
				_wound_local_offset = Vector3.ZERO
				_wound_needs_local_capture = (_wound_pending_world != Vector3.ZERO)
			_behaviors[msg_name] = params.duplicate(true)
			return
		"catchFall":
			_behaviors[msg_name] = {
				"arms_strength": float(params.get("arms_strength", 1.0)),
				"torso_twist": float(params.get("torso_twist", 1.0)),
				"head_tuck": float(params.get("head_tuck", 1.0)),
				"probe_distance": float(params.get("probe_distance", 1.65)),
			}
			return
		"grab":
			_grab_cooldown = 0.0
			_behaviors[msg_name] = {
				"max_distance": float(params.get("max_distance", 0.90)),
				"grip_strength": float(params.get("grip_strength", float(cfg["grab_strength"]))),
				"max_duration": float(params.get("max_duration", 1.25)),
				"break_distance": float(params.get("break_distance", 0.84)),
			}
			return
		"highFall":
			_behaviors[msg_name] = {
				"arms_flail": float(params.get("arms_flail", 1.0)),
				"duration": float(params.get("duration", 2.2)),
				"elapsed": 0.0,
			}
			return
		"pedalLegs":
			_behaviors[msg_name] = {
				"frequency": float(params.get("frequency", 11.5)),
				"amplitude": float(params.get("amplitude", 1.0)),
				"duration": float(params.get("duration", 1.8)),
				"elapsed": 0.0,
			}
			return
		"bodyWrithe":
			_behaviors[msg_name] = {
				"duration": float(params.get("duration", float(cfg["writhe_dur"]))),
				"intensity": float(params.get("intensity", 1.0)),
				"roll_bias": float(params.get("roll_bias", -1.0 if randf() < 0.5 else 1.0)),
				"clutch_wound": bool(params.get("clutch_wound", true)),
				"elapsed": 0.0,
			}
			return
		"headLook":
			var tgt: Variant = params.get("target_pos", Vector3.ZERO)
			if tgt is Vector3 and (tgt as Vector3) != Vector3.ZERO:
				_head_look_target = tgt as Vector3
				_head_look_timer = maxf(float(params.get("duration", 1.35)), 0.1)
				_head_look_weight = clampf(float(params.get("weight", 0.78)), 0.0, 1.0)
				_behaviors[msg_name] = params.duplicate(true)
			return


func stop_behavior(msg_name: String) -> void:
	_behaviors.erase(msg_name)
	if msg_name == "grab":
		_grab_active = false
		_grab_elapsed = 0.0


func stop_all_behaviors() -> void:
	_behaviors.clear()
	_bone_muscle_scales.clear()
	_bone_buckle_timers.clear()
	_balance_elapsed = 0.0
	_step_phase = 0.0
	_prev_step_half = 0
	_steps_taken = 0
	_balance_failed = false
	_shot_elapsed = 0.0
	_shot_spine_fold = 0.0
	_shot_twist_deg = 0.0
	_shot_fling_timer = 0.0
	_shot_head_whip_timer = 0.0
	_shot_looseness = 0.0
	_shot_crouch_drop = 0.0
	_wound_elapsed = 0.0
	_wound_needs_local_capture = false
	_grab_active = false
	_grab_elapsed = 0.0
	_grab_scan_timer = 0.0
	_grab_cooldown = 0.0
	_head_look_timer = 0.0
	_catch_fall_has_surface = false


func is_behavior_active(msg_name: String) -> bool:
	return _behaviors.has(msg_name)


func get_active_behaviors() -> Array[String]:
	var out: Array[String] = []
	for k in _behaviors.keys():
		out.append(String(k))
	out.sort()
	return out


func get_telemetry() -> Dictionary:
	return {
		"preset": active_preset,
		"preset_name": String(get_preset_config().get("name", "GTA IV Classic")),
		"com_pos": _last_com_pos,
		"com_vel": _last_com_vel,
		"icp_pos": _last_icp_pos,
		"tilt_deg": _last_tilt_deg,
		"balance_score": _last_balance_score,
		"steps_taken": _steps_taken,
		"balance_failed": _balance_failed,
		"is_grabbing": _grab_active,
		"grab_arm": _grab_arm_bone if _grab_active else "",
		"wound_bone": _wound_bone,
		"active_behaviors": get_active_behaviors(),
	}


func _handle_shot_message(params: Dictionary, cfg: Dictionary) -> void:
	var bpart: String = String(params.get("body_part", "DEF-spine.003"))
	var imp_mag: float = float(params.get("impulse_mag", 10.0)) * float(cfg["stumble_impulse_scale"])
	var is_lethal: bool = bool(params.get("is_lethal", false))
	var crouching: bool = bool(params.get("crouching", false))
	var do_reach: bool = bool(params.get("reach_for_wound", true))
	var do_fling: bool = bool(params.get("fling", true))
	var do_head_look: bool = bool(params.get("head_look", true))
	var looseness: float = float(params.get("looseness_amount", 0.35))
	var reach_delay: float = float(params.get("time_before_reach", 0.10))
	var crouch_scale: float = float(cfg["crouch_scale"]) * (1.2 if crouching else 1.0)

	_shot_elapsed = 0.0
	_shot_side = -1.0 if ".L" in bpart else (1.0 if ".R" in bpart else 0.0)
	_shot_looseness = clampf(looseness + imp_mag * 0.015, 0.1, 0.85)
	_shot_fling_timer = 0.28 if do_fling else 0.0
	_shot_crouch_drop = clampf(imp_mag * 0.04 * crouch_scale, 0.0, 0.65)
	_behaviors["shot"] = params.duplicate(true)

	# Localized muscle relaxation (buckling) & anatomical reactions by body part
	if bpart in ["DEF-thigh.L", "DEF-shin.L", "DEF-foot.L"]:
		_shot_region = "leg_l"
		_set_bone_buckle("DEF-thigh.L", 0.14, 0.78)
		_set_bone_buckle("DEF-shin.L", 0.12, 0.85)
		_shot_spine_fold = 12.0 * crouch_scale
		post_message("staggerFall", {"duration": float(cfg["balance_time"]), "lean_hunch": 18.0, "step_boost": 1.35})
	elif bpart in ["DEF-thigh.R", "DEF-shin.R", "DEF-foot.R"]:
		_shot_region = "leg_r"
		_set_bone_buckle("DEF-thigh.R", 0.14, 0.78)
		_set_bone_buckle("DEF-shin.R", 0.12, 0.85)
		_shot_spine_fold = 12.0 * crouch_scale
		post_message("staggerFall", {"duration": float(cfg["balance_time"]), "lean_hunch": 18.0, "step_boost": 1.35})
	elif bpart in ["DEF-hips", "DEF-spine.001", "DEF-spine.002"]:
		_shot_region = "gut"
		_set_bone_buckle(bpart, 0.25, 0.55)
		_shot_spine_fold = clampf(24.0 * crouch_scale, 12.0, 34.0)
		_shot_twist_deg = _shot_side * 12.0
		post_message("staggerFall", {"duration": float(cfg["balance_time"]) * 0.9, "lean_hunch": 24.0, "step_boost": 1.15})
	elif bpart == "DEF-spine.003":
		_shot_region = "chest"
		_set_bone_buckle("DEF-spine.003", 0.30, 0.45)
		_shot_spine_fold = 10.0 * crouch_scale
		var hit_pt: Vector3 = params.get("hit_point", Vector3.ZERO) as Vector3
		var torso_axis_side: float = 1.0 if hit_pt.x >= 0.0 else -1.0
		_shot_twist_deg = clampf(20.0 * ( _shot_side if _shot_side != 0.0 else torso_axis_side), -28.0, 28.0)
		post_message("staggerFall", {"duration": float(cfg["balance_time"]), "lean_hunch": 14.0, "step_boost": 1.25})
	elif bpart in ["DEF-upper_arm.L", "DEF-forearm.L"]:
		_shot_region = "arm_l"
		_set_bone_buckle("DEF-upper_arm.L", 0.14, 0.90)
		_set_bone_buckle("DEF-forearm.L", 0.14, 0.90)
		_shot_twist_deg = -22.0
	elif bpart in ["DEF-upper_arm.R", "DEF-forearm.R"]:
		_shot_region = "arm_r"
		_set_bone_buckle("DEF-upper_arm.R", 0.14, 0.90)
		_set_bone_buckle("DEF-forearm.R", 0.14, 0.90)
		_shot_twist_deg = 22.0
	elif bpart in ["DEF-head", "DEF-neck"]:
		_shot_region = "head"
		_set_bone_buckle("DEF-head", 0.16, 0.80)
		_set_bone_buckle("DEF-neck", 0.16, 0.80)
		_shot_head_whip_timer = 0.55
		_shot_looseness = maxf(_shot_looseness, 0.55)
	else:
		_shot_region = "torso"
		_shot_spine_fold = 14.0

	if do_reach and (not is_lethal or not (bpart == "DEF-head")):
		post_message("reachForWound", {
			"body_part": bpart,
			"hit_point": params.get("hit_point", Vector3.ZERO),
			"delay": reach_delay,
			"duration": float(cfg["writhe_dur"]) if is_lethal else 1.65,
			"strength": 1.15 if is_lethal else 0.95,
			"two_handed": is_lethal and (_shot_region in ["gut", "chest", "head"]),
		})

	if do_head_look and not is_lethal:
		var shooter_pos: Variant = params.get("shooter_pos", Vector3.ZERO)
		if shooter_pos is Vector3 and (shooter_pos as Vector3) != Vector3.ZERO:
			post_message("headLook", {"target_pos": shooter_pos, "duration": 1.25, "weight": 0.72})


func _set_bone_buckle(bone_name: String, scale_val: float, dur: float) -> void:
	_bone_muscle_scales[bone_name] = clampf(scale_val, 0.08, 1.5)
	_bone_buckle_timers[bone_name] = maxf(float(_bone_buckle_timers.get(bone_name, 0.0)), dur)


func step(
	delta: float,
	bones: Dictionary,
	_skeleton: Skeleton3D,
	space: PhysicsDirectSpaceState3D,
	dismembered_bones: Dictionary,
	context: Dictionary
) -> Dictionary:
	var target_euler: Dictionary = {}
	var target_weight: Dictionary = {}
	var tone_scale: Dictionary = {}
	var world_forces: Dictionary = {}
	var world_ang_nudges: Dictionary = {}

	var is_dead_mode: bool = bool(context.get("is_dead", false))
	var ragdoll_elapsed: float = float(context.get("ragdoll_elapsed", 0.0))
	var ground_dist: float = float(context.get("ground_dist", 0.9))
	var last_wound_bone: String = String(context.get("last_wound_bone", "DEF-spine.003"))

	# Decay localized muscle buckles smoothly back to 1.0 unless dead
	var decayed_keys: Array[String] = []
	for bn in _bone_buckle_timers.keys():
		var rem: float = float(_bone_buckle_timers[bn]) - delta
		if rem <= 0.0:
			decayed_keys.append(String(bn))
		else:
			_bone_buckle_timers[bn] = rem
			var cur_s: float = float(_bone_muscle_scales.get(bn, 1.0))
			if not is_dead_mode:
				_bone_muscle_scales[bn] = move_toward(cur_s, 1.0, delta * 0.95)
	for dk in decayed_keys:
		_bone_buckle_timers.erase(dk)
		if not is_dead_mode:
			_bone_muscle_scales.erase(dk)

	for bn in bones.keys():
		tone_scale[bn] = float(_bone_muscle_scales.get(bn, 1.0))

	# 1. Mass-weighted Center of Mass (COM) & COM velocity
	var com_pos := Vector3.ZERO
	var com_vel := Vector3.ZERO
	var total_mass := 0.0
	for bn in bones.keys():
		if dismembered_bones.has(bn):
			continue
		var pb: PhysicalBone3D = bones[bn]
		var m: float = maxf(pb.mass, 0.25)
		var v_var: Variant = PhysicsServer3D.body_get_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
		var bvel: Vector3 = v_var if v_var is Vector3 and (v_var as Vector3).is_finite() else Vector3.ZERO
		com_pos += pb.global_position * m
		com_vel += bvel * m
		total_mass += m
	if total_mass > 0.01:
		com_pos /= total_mass
		com_vel /= total_mass
	elif bones.has("DEF-hips"):
		com_pos = (bones["DEF-hips"] as PhysicalBone3D).global_position
	_last_com_pos = com_pos
	_last_com_vel = com_vel

	# Hips orientation & tilt
	var hips_pb: PhysicalBone3D = bones.get("DEF-hips", null)
	var hips_basis := Basis.IDENTITY
	var hips_pos := com_pos
	var hips_vel := com_vel
	if hips_pb != null:
		hips_basis = hips_pb.global_transform.basis.orthonormalized()
		hips_pos = hips_pb.global_position
		var hv: Variant = PhysicsServer3D.body_get_state(hips_pb.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
		if hv is Vector3 and (hv as Vector3).is_finite():
			hips_vel = hv as Vector3
	var up_dot: float = clampf(hips_basis.y.dot(Vector3.UP), -1.0, 1.0)
	_last_tilt_deg = rad_to_deg(acos(up_dot))

	# Instantaneous Capture Point (linearized inverted pendulum model)
	var com_h: float = clampf(ground_dist, 0.45, 1.35)
	var omega_inv: float = sqrt(com_h / 19.6)
	var icp_pos := Vector3(com_pos.x + com_vel.x * omega_inv, com_pos.y - ground_dist, com_pos.z + com_vel.z * omega_inv)
	_last_icp_pos = icp_pos

	# Support center between non-dismembered feet (or thighs)
	var foot_positions: Array[Vector3] = []
	for fname in ["DEF-foot.L", "DEF-foot.R"]:
		var thigh_n: String = "DEF-thigh.L" if fname.ends_with(".L") else "DEF-thigh.R"
		if bones.has(fname) and not dismembered_bones.has(fname) and not dismembered_bones.has(thigh_n):
			foot_positions.append((bones[fname] as PhysicalBone3D).global_position)
	var support_center := com_pos
	if foot_positions.size() == 2:
		support_center = (foot_positions[0] + foot_positions[1]) * 0.5
	elif foot_positions.size() == 1:
		support_center = foot_positions[0]

	var missing_leg_l: bool = dismembered_bones.has("DEF-thigh.L") or dismembered_bones.has("DEF-shin.L")
	var missing_leg_r: bool = dismembered_bones.has("DEF-thigh.R") or dismembered_bones.has("DEF-shin.R")
	var both_legs_gone: bool = missing_leg_l and missing_leg_r

	# Global muscle tone modulation from shot looseness
	if _shot_elapsed < 0.75:
		_shot_elapsed += delta
		var loose_k: float = (1.0 - clampf(_shot_elapsed / 0.75, 0.0, 1.0)) * _shot_looseness
		for bn in tone_scale.keys():
			tone_scale[bn] = maxf(float(tone_scale[bn]) * (1.0 - loose_k * 0.45), 0.12)

	# Auto-detect HighFall & Falling CatchFall transitions
	if not is_dead_mode:
		if ground_dist > 1.38 and not is_behavior_active("highFall"):
			post_message("highFall", {"arms_flail": 1.0, "duration": 2.2})
			if not is_behavior_active("pedalLegs"):
				post_message("pedalLegs", {"frequency": 11.5, "amplitude": 1.0, "duration": 1.8})
		if (_last_tilt_deg > 42.0 or hips_vel.y < -1.6 or ground_dist > 0.75) and not is_behavior_active("catchFall"):
			post_message("catchFall", {})

	# 2. BodyBalance + StaggerFall + StayUpright (when upright / stumbling)
	if is_behavior_active("bodyBalance") and not is_dead_mode and not _balance_failed:
		_balance_elapsed += delta
		var bb: Dictionary = _behaviors["bodyBalance"]
		var sf_boost: float = 1.0
		var sf_hunch: float = 0.0
		if is_behavior_active("staggerFall"):
			var sf: Dictionary = _behaviors["staggerFall"]
			sf["elapsed"] = float(sf["elapsed"]) + delta
			sf_boost = float(sf.get("step_boost", 1.25))
			sf_hunch = float(sf.get("lean_hunch", 16.0))
			if float(sf["elapsed"]) >= float(sf.get("duration", 1.35)):
				_behaviors.erase("staggerFall")

		var lean_world := Vector3(icp_pos.x - support_center.x, 0.0, icp_pos.z - support_center.z)
		var hips_fwd := hips_basis.z
		hips_fwd.y = 0.0
		hips_fwd = hips_fwd.normalized() if hips_fwd.length_squared() > 0.001 else Vector3.FORWARD
		var hips_right := Vector3.UP.cross(hips_fwd).normalized()
		var fwd_lean: float = lean_world.dot(hips_fwd)
		var side_lean: float = lean_world.dot(hips_right)
		var lean_mag: float = lean_world.length()

		var freq: float = float(bb.get("step_freq", 4.8)) * sf_boost
		_step_phase += delta * (freq + clampf(lean_mag * 2.2, 0.0, 5.5))
		var cur_half: int = int(floorf(_step_phase / PI))
		if cur_half > _prev_step_half:
			_steps_taken += (cur_half - _prev_step_half)
			_prev_step_half = cur_half

		_last_balance_score = clampf(1.0 - maxf((_last_tilt_deg - 18.0) / maxf(_cfg_fail_tilt_deg - 18.0, 10.0), 0.0), 0.0, 1.0)
		if both_legs_gone or _last_tilt_deg >= _cfg_fail_tilt_deg or _steps_taken > _cfg_max_steps or _balance_elapsed >= _cfg_max_balance_time or ground_dist < _cfg_give_up_height:
			_balance_failed = true
			_last_balance_score = 0.0
		else:
			# Step direction & swing-leg stepping
			var sp: float = _step_phase * _step_sign
			var stride_amp: float = clampf((0.45 + lean_mag * 1.15) * _cfg_step_clamp_scale, 0.35, 1.25)
			var swing_l: float = sin(sp)
			var swing_r: float = sin(sp + PI)
			var fwd_bias: float = clampf(fwd_lean * 32.0, -34.0, 38.0)
			var side_bias: float = clampf(side_lean * 22.0, -20.0, 20.0)
			var crotch_lift: float = -18.0 * _shot_crouch_drop

			if not missing_leg_l:
				var thigh_l_deg := Vector3(clampf(-12.0 - fwd_bias - swing_l * 34.0 * stride_amp + crotch_lift, -78.0, 28.0), 0.0, clampf(6.0 + side_bias * 0.5, -18.0, 28.0))
				var shin_l_deg := Vector3(clampf(20.0 + maxf(-swing_l, 0.0) * 58.0 * stride_amp + _shot_crouch_drop * 34.0, 4.0, 110.0), 0.0, 0.0)
				_merge_target(target_euler, target_weight, "DEF-thigh.L", thigh_l_deg, 0.95)
				_merge_target(target_euler, target_weight, "DEF-shin.L", shin_l_deg, 0.95)
				_merge_target(target_euler, target_weight, "DEF-foot.L", Vector3(clampf(-swing_l * 14.0, -24.0, 24.0), 0.0, 0.0), 0.70)
			if not missing_leg_r:
				var thigh_r_deg := Vector3(clampf(-12.0 - fwd_bias - swing_r * 34.0 * stride_amp + crotch_lift, -78.0, 28.0), 0.0, clampf(-6.0 + side_bias * 0.5, -28.0, 18.0))
				var shin_r_deg := Vector3(clampf(20.0 + maxf(-swing_r, 0.0) * 58.0 * stride_amp + _shot_crouch_drop * 34.0, 4.0, 110.0), 0.0, 0.0)
				_merge_target(target_euler, target_weight, "DEF-thigh.R", thigh_r_deg, 0.95)
				_merge_target(target_euler, target_weight, "DEF-shin.R", shin_r_deg, 0.95)
				_merge_target(target_euler, target_weight, "DEF-foot.R", Vector3(clampf(-swing_r * 14.0, -24.0, 24.0), 0.0, 0.0), 0.70)

			# Leg muscle stiffness scaling from ConfigureBalance + missing-leg limp safety
			for lbone in ["DEF-thigh.L", "DEF-shin.L", "DEF-foot.L", "DEF-thigh.R", "DEF-shin.R", "DEF-foot.R"]:
				if not _bone_buckle_timers.has(lbone):
					tone_scale[lbone] = float(tone_scale.get(lbone, 1.0)) * _cfg_leg_stiffness

			# Torso counter-balance & arm windmilling
			var windmill: float = float(bb.get("arm_windmill", 1.15)) * clampf(lean_mag * 1.4 + (_last_tilt_deg / 36.0), 0.25, 1.35)
			var spine_counter: float = clampf(-fwd_lean * 22.0 + sf_hunch * 0.45, -20.0, 24.0)
			_merge_target(target_euler, target_weight, "DEF-spine.001", Vector3(spine_counter * 0.35, 0.0, clampf(-side_lean * 12.0, -14.0, 14.0)), 0.75)
			_merge_target(target_euler, target_weight, "DEF-spine.002", Vector3(spine_counter * 0.35, 0.0, clampf(-side_lean * 12.0, -14.0, 14.0)), 0.75)
			_merge_target(target_euler, target_weight, "DEF-spine.003", Vector3(spine_counter * 0.30, 0.0, clampf(-side_lean * 10.0, -14.0, 14.0)), 0.75)

			if not dismembered_bones.has("DEF-upper_arm.L"):
				var arm_l_spin: float = sin(_step_phase * 1.65) * 42.0 * windmill
				_merge_target(target_euler, target_weight, "DEF-upper_arm.L", Vector3(clampf(36.0 + arm_l_spin, -25.0, 105.0), 18.0, clampf(-42.0 + windmill * 24.0, -90.0, 10.0)), 0.72)
				_merge_target(target_euler, target_weight, "DEF-forearm.L", Vector3(clampf(52.0 + absf(sin(_step_phase)) * 35.0, 15.0, 110.0), 0.0, 0.0), 0.65)
			if not dismembered_bones.has("DEF-upper_arm.R"):
				var arm_r_spin: float = cos(_step_phase * 1.65) * 42.0 * windmill
				_merge_target(target_euler, target_weight, "DEF-upper_arm.R", Vector3(clampf(36.0 + arm_r_spin, -25.0, 105.0), -18.0, clampf(42.0 - windmill * 24.0, -10.0, 90.0)), 0.72)
				_merge_target(target_euler, target_weight, "DEF-forearm.R", Vector3(clampf(48.0 + absf(cos(_step_phase)) * 30.0, 15.0, 110.0), 0.0, 0.0), 0.65)

			# StayUpright angular torque + stance foot buoyancy
			if is_behavior_active("stayUpright") and hips_pb != null:
				var su: Dictionary = _behaviors["stayUpright"]
				var up_corr: Vector3 = hips_basis.y.cross(Vector3.UP)
				var gain: float = float(su.get("force_strength", 12.0)) * _last_balance_score
				for sbone in ["DEF-hips", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003"]:
					if bones.has(sbone):
						var bgain: float = gain if sbone == "DEF-hips" else gain * 0.60
						_add_vec(world_ang_nudges, sbone, (up_corr * bgain * delta).limit_length(4.5))
				if bool(su.get("use_forces", true)):
					var has_stance_foot: bool = (not missing_leg_l and not _bone_buckle_timers.has("DEF-shin.L")) or (not missing_leg_r and not _bone_buckle_timers.has("DEF-shin.R"))
					if has_stance_foot:
						var target_h: float = 0.88 - _shot_crouch_drop * 0.25
						var h_err: float = clampf(target_h - ground_dist, 0.0, 0.36)
						if h_err > 0.01:
							_add_vec(world_forces, "DEF-hips", Vector3.UP * (h_err * 140.0 * delta * _last_balance_score))

	# 3. Shot torso fold, twist & brief fling
	if is_behavior_active("shot") and _shot_elapsed < 0.70:
		var shot_fade: float = clampf(1.0 - (_shot_elapsed / 0.70), 0.0, 1.0)
		if absf(_shot_spine_fold) > 0.5 or absf(_shot_twist_deg) > 0.5:
			var sp_x: float = _shot_spine_fold * shot_fade
			var sp_y: float = _shot_twist_deg * shot_fade
			_merge_target(target_euler, target_weight, "DEF-spine.001", Vector3(sp_x * 0.30, sp_y * 0.25, 0.0), 0.68 * shot_fade)
			_merge_target(target_euler, target_weight, "DEF-spine.002", Vector3(sp_x * 0.35, sp_y * 0.35, 0.0), 0.72 * shot_fade)
			_merge_target(target_euler, target_weight, "DEF-spine.003", Vector3(sp_x * 0.35, sp_y * 0.40, 0.0), 0.75 * shot_fade)
		if _shot_head_whip_timer > 0.0:
			_shot_head_whip_timer -= delta
			var hw: float = clampf(_shot_head_whip_timer / 0.55, 0.0, 1.0)
			_merge_target(target_euler, target_weight, "DEF-neck", Vector3(-22.0 * hw, _shot_side * 24.0 * hw, 0.0), 0.75)
			_merge_target(target_euler, target_weight, "DEF-head", Vector3(-28.0 * hw, _shot_side * 30.0 * hw, 0.0), 0.78)
		if _shot_fling_timer > 0.0 and not is_dead_mode:
			_shot_fling_timer -= delta
			var fl: float = clampf(_shot_fling_timer / 0.28, 0.0, 1.0)
			if not dismembered_bones.has("DEF-upper_arm.L") and _shot_region != "arm_l":
				_merge_target(target_euler, target_weight, "DEF-upper_arm.L", Vector3(12.0, -18.0, -35.0), 0.45 * fl)
			if not dismembered_bones.has("DEF-upper_arm.R") and _shot_region != "arm_r":
				_merge_target(target_euler, target_weight, "DEF-upper_arm.R", Vector3(12.0, 18.0, 35.0), 0.45 * fl)

	# 4. HeadLook toward attacker
	if is_behavior_active("headLook") and not is_dead_mode:
		_head_look_timer -= delta
		if _head_look_timer <= 0.0:
			_behaviors.erase("headLook")
		elif bones.has("DEF-spine.003"):
			var chest_pb: PhysicalBone3D = bones["DEF-spine.003"]
			var c_basis: Basis = chest_pb.global_transform.basis.orthonormalized()
			var to_tgt: Vector3 = (_head_look_target - chest_pb.global_position)
			if to_tgt.length_squared() > 0.04:
				var loc: Vector3 = (c_basis.inverse() * to_tgt.normalized()).normalized()
				var yaw_deg: float = clampf(rad_to_deg(atan2(loc.x, loc.z)), -36.0, 36.0)
				var pitch_deg: float = clampf(rad_to_deg(asin(clampf(-loc.y, -0.7, 0.7))), -24.0, 28.0)
				var w_hl: float = clampf(_head_look_timer / 0.5, 0.0, 1.0) * _head_look_weight
				_merge_target(target_euler, target_weight, "DEF-neck", Vector3(pitch_deg * 0.45, yaw_deg * 0.45, 0.0), 0.55 * w_hl)
				_merge_target(target_euler, target_weight, "DEF-head", Vector3(pitch_deg * 0.55, yaw_deg * 0.55, 0.0), 0.65 * w_hl)

	# 5. Wall / Cover Grabbing (nearest non-dismembered forearm latches briefly onto nearby surface)
	if is_behavior_active("grab") and not is_dead_mode and ground_dist > 0.45:
		_step_grab_behavior(delta, bones, space, dismembered_bones, world_forces, target_euler, target_weight)
	elif _grab_active:
		_grab_active = false
		_grab_elapsed = 0.0

	# 6. HighFall + PedalLegs (triggered in airborne falls / blasts)
	if is_behavior_active("highFall") and not is_dead_mode:
		var hf: Dictionary = _behaviors["highFall"]
		hf["elapsed"] = float(hf["elapsed"]) + delta
		var hf_el: float = float(hf["elapsed"])
		if (hf_el >= 0.25 and hips_vel.y <= 0.5 and ground_dist < 1.15) or hf_el >= float(hf.get("duration", 2.2)):
			_behaviors.erase("highFall")
		else:
			var flail: float = float(hf.get("arms_flail", 1.0))
			var t_hf: float = float(hf["elapsed"])
			if not dismembered_bones.has("DEF-upper_arm.L"):
				_merge_target(target_euler, target_weight, "DEF-upper_arm.L", Vector3(clampf(85.0 + sin(t_hf * 11.0) * 30.0 * flail, 10.0, 115.0), 18.0, -32.0), 0.72)
				_merge_target(target_euler, target_weight, "DEF-forearm.L", Vector3(45.0, 0.0, 0.0), 0.55)
			if not dismembered_bones.has("DEF-upper_arm.R"):
				_merge_target(target_euler, target_weight, "DEF-upper_arm.R", Vector3(clampf(85.0 + cos(t_hf * 11.0) * 30.0 * flail, 10.0, 115.0), -18.0, 32.0), 0.72)
				_merge_target(target_euler, target_weight, "DEF-forearm.R", Vector3(45.0, 0.0, 0.0), 0.55)

	if is_behavior_active("pedalLegs") and not is_dead_mode:
		var pl: Dictionary = _behaviors["pedalLegs"]
		pl["elapsed"] = float(pl["elapsed"]) + delta
		var pl_el: float = float(pl["elapsed"])
		if (pl_el >= 0.22 and hips_vel.y <= 0.5 and ground_dist < 0.75) or pl_el >= float(pl.get("duration", 1.8)):
			_behaviors.erase("pedalLegs")
		else:
			var ph: float = float(pl["elapsed"]) * float(pl.get("frequency", 11.5))
			var amp: float = float(pl.get("amplitude", 1.0))
			if not missing_leg_l:
				_merge_target(target_euler, target_weight, "DEF-thigh.L", Vector3(clampf(-34.0 + sin(ph) * 42.0 * amp, -85.0, 20.0), 0.0, 6.0), 0.75)
				_merge_target(target_euler, target_weight, "DEF-shin.L", Vector3(clampf(52.0 + cos(ph) * 44.0 * amp, 10.0, 115.0), 0.0, 0.0), 0.75)
			if not missing_leg_r:
				_merge_target(target_euler, target_weight, "DEF-thigh.R", Vector3(clampf(-34.0 + sin(ph + PI) * 42.0 * amp, -85.0, 20.0), 0.0, -6.0), 0.75)
				_merge_target(target_euler, target_weight, "DEF-shin.R", Vector3(clampf(52.0 + cos(ph + PI) * 44.0 * amp, 10.0, 115.0), 0.0, 0.0), 0.75)

	# 7. CatchFall (predictive surface raycast + hands-out brace or supine chin tuck)
	if is_behavior_active("catchFall"):
		_step_catch_fall(bones, space, dismembered_bones, hips_vel, ground_dist, is_dead_mode, ragdoll_elapsed, world_forces, target_euler, target_weight)

	# 8. ReachForWound (local-bone wound tracking + hand pull)
	if is_behavior_active("reachForWound"):
		_step_reach_for_wound(delta, bones, dismembered_bones, is_dead_mode, last_wound_bone, world_forces, target_euler, target_weight)

	# 9. BodyWrithe (downed/dying agony curl & twist, smoothly decaying to deadweight)
	if is_behavior_active("bodyWrithe"):
		var bw: Dictionary = _behaviors["bodyWrithe"]
		bw["elapsed"] = float(bw["elapsed"]) + delta
		var bw_dur: float = maxf(float(bw.get("duration", 2.0)), 0.1)
		var bw_el: float = float(bw["elapsed"])
		if bw_el >= bw_dur:
			_behaviors.erase("bodyWrithe")
		else:
			var env: float = (1.0 - clampf(bw_el / bw_dur, 0.0, 1.0)) * float(bw.get("intensity", 1.0))
			if is_dead_mode:
				env *= 0.65
			var rb: float = float(bw.get("roll_bias", 1.0))
			var wr: float = sin(bw_el * 4.4)
			_merge_target(target_euler, target_weight, "DEF-spine.001", Vector3(14.0 * env, wr * 14.0 * env * rb, wr * 8.0 * env), 0.68 * env)
			_merge_target(target_euler, target_weight, "DEF-spine.002", Vector3(16.0 * env, wr * 16.0 * env * rb, 0.0), 0.72 * env)
			_merge_target(target_euler, target_weight, "DEF-spine.003", Vector3(14.0 * env, wr * 12.0 * env * rb, 0.0), 0.68 * env)
			if not missing_leg_l:
				_merge_target(target_euler, target_weight, "DEF-thigh.L", Vector3(-34.0 + wr * 18.0, 0.0, 8.0), 0.55 * env)
				_merge_target(target_euler, target_weight, "DEF-shin.L", Vector3(58.0 + sin(bw_el * 3.8 + 1.0) * 28.0, 0.0, 0.0), 0.55 * env)
			if not missing_leg_r:
				_merge_target(target_euler, target_weight, "DEF-thigh.R", Vector3(-30.0 - wr * 16.0, 0.0, -8.0), 0.55 * env)
				_merge_target(target_euler, target_weight, "DEF-shin.R", Vector3(50.0 + cos(bw_el * 3.8) * 24.0, 0.0, 0.0), 0.55 * env)

	return {
		"bone_target_euler": target_euler,
		"bone_target_weight": target_weight,
		"bone_tone_scale": tone_scale,
		"world_forces": world_forces,
		"world_ang_nudges": world_ang_nudges,
		"balance_failed": _balance_failed,
		"tilt_deg": _last_tilt_deg,
		"balance_score": _last_balance_score,
		"steps_taken": _steps_taken,
		"is_grabbing": _grab_active,
		"active_behaviors": get_active_behaviors(),
	}


func _step_grab_behavior(
	delta: float,
	bones: Dictionary,
	space: PhysicsDirectSpaceState3D,
	dismembered_bones: Dictionary,
	world_forces: Dictionary,
	target_euler: Dictionary,
	target_weight: Dictionary
) -> void:
	var gb: Dictionary = _behaviors["grab"]
	var max_dist: float = float(gb.get("max_distance", 0.90))
	var grip_str: float = float(gb.get("grip_strength", 1.0))
	var max_dur: float = float(gb.get("max_duration", 1.25))
	var break_dist: float = float(gb.get("break_distance", 0.84))

	if _grab_cooldown > 0.0:
		_grab_cooldown -= delta

	if _grab_active:
		_grab_elapsed += delta
		var upper_n: String = "DEF-upper_arm.L" if _grab_arm_bone.ends_with(".L") else "DEF-upper_arm.R"
		if _grab_elapsed >= max_dur or dismembered_bones.has(upper_n) or not bones.has(_grab_arm_bone) or not bones.has(upper_n):
			_grab_active = false
			_grab_elapsed = 0.0
			_grab_cooldown = 0.65
			return
		var shoulder_pb: PhysicalBone3D = bones[upper_n]
		if shoulder_pb.global_position.distance_to(_grab_world_point) > break_dist:
			_grab_active = false
			_grab_elapsed = 0.0
			_grab_cooldown = 0.55
			return
		var fa_pb: PhysicalBone3D = bones[_grab_arm_bone]
		var fa_vel: Variant = PhysicsServer3D.body_get_state(fa_pb.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
		var v_fa: Vector3 = fa_vel if fa_vel is Vector3 and (fa_vel as Vector3).is_finite() else Vector3.ZERO
		var to_anchor: Vector3 = _grab_world_point - fa_pb.global_position
		var imp: Vector3 = (to_anchor * (26.0 * grip_str) - v_fa * 4.2) * delta
		_add_vec(world_forces, _grab_arm_bone, imp.limit_length(1.8))
		_add_vec(world_forces, upper_n, (imp * 0.45).limit_length(0.9))
		var side_s: float = -1.0 if _grab_arm_bone.ends_with(".L") else 1.0
		_merge_target(target_euler, target_weight, upper_n, Vector3(68.0, -18.0 * side_s, 36.0 * side_s), 0.78)
		_merge_target(target_euler, target_weight, _grab_arm_bone, Vector3(38.0, 0.0, 0.0), 0.75)
		return

	if _grab_cooldown > 0.0 or space == null or not bones.has("DEF-spine.003"):
		return
	_grab_scan_timer += delta
	if _grab_scan_timer < 0.06:
		return
	_grab_scan_timer = 0.0

	var chest_pb: PhysicalBone3D = bones["DEF-spine.003"]
	var c_pos: Vector3 = chest_pb.global_position
	var c_basis: Basis = chest_pb.global_transform.basis.orthonormalized()
	var probes: Array[Vector3] = [
		(c_basis.x).normalized(),
		(-c_basis.x).normalized(),
		(c_basis.z * 0.65 + c_basis.x * 0.75).normalized(),
		(c_basis.z * 0.65 - c_basis.x * 0.75).normalized(),
	]
	var best_hit_pos := Vector3.ZERO
	var best_d2 := INF
	for pdir in probes:
		var q := PhysicsRayQueryParameters3D.create(c_pos, c_pos + pdir * max_dist, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.04
			var d2: float = c_pos.distance_squared_to(hp)
			if d2 < best_d2:
				best_d2 = d2
				best_hit_pos = hp
	if best_d2 < INF:
		var candidates: Array[String] = []
		if not dismembered_bones.has("DEF-upper_arm.L") and bones.has("DEF-forearm.L"):
			candidates.append("DEF-forearm.L")
		if not dismembered_bones.has("DEF-upper_arm.R") and bones.has("DEF-forearm.R"):
			candidates.append("DEF-forearm.R")
		if not candidates.is_empty():
			var chosen: String = candidates[0]
			if candidates.size() == 2:
				var d0: float = (bones[candidates[0]] as PhysicalBone3D).global_position.distance_squared_to(best_hit_pos)
				var d1: float = (bones[candidates[1]] as PhysicalBone3D).global_position.distance_squared_to(best_hit_pos)
				if d1 < d0:
					chosen = candidates[1]
			_grab_arm_bone = chosen
			_grab_world_point = best_hit_pos
			_grab_active = true
			_grab_elapsed = 0.0


func _step_catch_fall(
	bones: Dictionary,
	space: PhysicsDirectSpaceState3D,
	dismembered_bones: Dictionary,
	hips_vel: Vector3,
	ground_dist: float,
	is_dead_mode: bool,
	ragdoll_elapsed: float,
	world_forces: Dictionary,
	target_euler: Dictionary,
	target_weight: Dictionary
) -> void:
	if is_dead_mode and ragdoll_elapsed > 0.45:
		return
	var cf: Dictionary = _behaviors["catchFall"]
	var arms_str: float = float(cf.get("arms_strength", 1.0)) * (0.45 if is_dead_mode else 1.0)
	var probe_dist: float = float(cf.get("probe_distance", 1.65))
	var chest_pb: PhysicalBone3D = bones.get("DEF-spine.003", bones.get("DEF-hips", null))
	if chest_pb == null:
		return

	var c_basis: Basis = chest_pb.global_transform.basis.orthonormalized()
	var fall_dir: Vector3 = (hips_vel.normalized() * 0.65 + Vector3.DOWN * 0.75)
	if fall_dir.length_squared() < 0.01:
		fall_dir = Vector3.DOWN
	_catch_fall_dir_world = fall_dir.normalized()
	_catch_fall_has_surface = false

	if space != null and (hips_vel.y < -0.9 or ground_dist > 0.48):
		var q := PhysicsRayQueryParameters3D.create(chest_pb.global_position, chest_pb.global_position + _catch_fall_dir_world * probe_dist, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			_catch_fall_has_surface = true
			_catch_fall_surface_pos = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.06

	var falling_forward: bool = (c_basis.z.y < 0.15) or (c_basis.z.dot(Vector3(hips_vel.x, 0.0, hips_vel.z)) > 0.25)
	var brace_w: float = clampf((1.0 if _catch_fall_has_surface or ground_dist > 0.60 else 0.55) * arms_str, 0.0, 1.0)
	if falling_forward:
		if not dismembered_bones.has("DEF-upper_arm.L") and not (_grab_active and _grab_arm_bone == "DEF-forearm.L"):
			_merge_target(target_euler, target_weight, "DEF-upper_arm.L", Vector3(92.0, 14.0, -24.0), brace_w * 0.85)
			_merge_target(target_euler, target_weight, "DEF-forearm.L", Vector3(30.0, 0.0, 0.0), brace_w * 0.80)
		if not dismembered_bones.has("DEF-upper_arm.R") and not (_grab_active and _grab_arm_bone == "DEF-forearm.R"):
			_merge_target(target_euler, target_weight, "DEF-upper_arm.R", Vector3(92.0, -14.0, 24.0), brace_w * 0.85)
			_merge_target(target_euler, target_weight, "DEF-forearm.R", Vector3(30.0, 0.0, 0.0), brace_w * 0.80)
		if _catch_fall_has_surface and not is_dead_mode:
			for fname in ["DEF-forearm.L", "DEF-forearm.R"]:
				var u_name: String = "DEF-upper_arm.L" if fname.ends_with(".L") else "DEF-upper_arm.R"
				if bones.has(fname) and not dismembered_bones.has(u_name) and not (_grab_active and _grab_arm_bone == fname):
					var fpb: PhysicalBone3D = bones[fname]
					var to_surf: Vector3 = _catch_fall_surface_pos - fpb.global_position
					if to_surf.length() > 0.10:
						_add_vec(world_forces, fname, (to_surf.normalized() * (0.28 * arms_str)).limit_length(0.55))
	else:
		# Backward fall: chin tuck + protective guard in front of face/chest
		_merge_target(target_euler, target_weight, "DEF-neck", Vector3(16.0, 0.0, 0.0), brace_w * 0.70)
		_merge_target(target_euler, target_weight, "DEF-head", Vector3(22.0, 0.0, 0.0), brace_w * 0.75)
		if not dismembered_bones.has("DEF-upper_arm.L"):
			_merge_target(target_euler, target_weight, "DEF-upper_arm.L", Vector3(68.0, 28.0, -28.0), brace_w * 0.75)
			_merge_target(target_euler, target_weight, "DEF-forearm.L", Vector3(92.0, 0.0, 0.0), brace_w * 0.75)
		if not dismembered_bones.has("DEF-upper_arm.R"):
			_merge_target(target_euler, target_weight, "DEF-upper_arm.R", Vector3(68.0, -28.0, 28.0), brace_w * 0.75)
			_merge_target(target_euler, target_weight, "DEF-forearm.R", Vector3(92.0, 0.0, 0.0), brace_w * 0.75)


func _step_reach_for_wound(
	delta: float,
	bones: Dictionary,
	dismembered_bones: Dictionary,
	is_dead_mode: bool,
	last_wound_bone: String,
	world_forces: Dictionary,
	target_euler: Dictionary,
	target_weight: Dictionary
) -> void:
	var target_b: String = _wound_bone if bones.has(_wound_bone) else (last_wound_bone if bones.has(last_wound_bone) else "DEF-spine.003")
	if not bones.has(target_b):
		return
	var wound_pb: PhysicalBone3D = bones[target_b]
	if _wound_needs_local_capture:
		_wound_local_offset = wound_pb.global_transform.affine_inverse() * _wound_pending_world
		if _wound_local_offset.length() > 0.35:
			_wound_local_offset = _wound_local_offset.normalized() * 0.35
		_wound_needs_local_capture = false

	_wound_elapsed += delta
	if _wound_elapsed < _wound_delay_timer:
		return
	var active_el: float = _wound_elapsed - _wound_delay_timer
	if active_el >= _wound_duration:
		_behaviors.erase("reachForWound")
		return

	var fade: float = clampf(1.0 - (active_el / maxf(_wound_duration, 0.1)), 0.0, 1.0) * _wound_strength
	if is_dead_mode:
		fade *= clampf(1.0 - (_wound_elapsed / 1.75), 0.0, 1.0)
	if fade <= 0.02:
		return

	var wound_world: Vector3 = wound_pb.global_transform * _wound_local_offset
	var arms: Array[String] = []
	if not dismembered_bones.has("DEF-upper_arm.L") and bones.has("DEF-forearm.L") and not (_grab_active and _grab_arm_bone == "DEF-forearm.L"):
		arms.append("DEF-forearm.L")
	if not dismembered_bones.has("DEF-upper_arm.R") and bones.has("DEF-forearm.R") and not (_grab_active and _grab_arm_bone == "DEF-forearm.R"):
		arms.append("DEF-forearm.R")
	if arms.is_empty():
		return

	var primary: String = arms[0]
	if arms.size() == 2:
		if ".L" in target_b:
			primary = "DEF-forearm.R" # Opposite hand reaches cleanly across for shoulder/arm shots
		elif ".R" in target_b:
			primary = "DEF-forearm.L"
		else:
			var d0: float = (bones[arms[0]] as PhysicalBone3D).global_position.distance_squared_to(wound_world)
			var d1: float = (bones[arms[1]] as PhysicalBone3D).global_position.distance_squared_to(wound_world)
			if d1 < d0:
				primary = arms[1]

	for arm_name in arms:
		var is_primary: bool = (arm_name == primary)
		if not is_primary and not _wound_two_handed:
			continue
		var fa: PhysicalBone3D = bones[arm_name]
		var to_w: Vector3 = wound_world - fa.global_position
		var dist: float = to_w.length()
		if dist > 0.05:
			var pull: float = (17.5 if is_primary else 8.5) * fade * clampf(dist * 2.4, 0.25, 1.0)
			_add_vec(world_forces, arm_name, (to_w.normalized() * pull * delta).limit_length(2.0))
			var up_n: String = "DEF-upper_arm.L" if arm_name.ends_with(".L") else "DEF-upper_arm.R"
			if bones.has(up_n):
				var to_u: Vector3 = wound_world - (bones[up_n] as PhysicalBone3D).global_position
				if to_u.length() > 0.06:
					_add_vec(world_forces, up_n, (to_u.normalized() * (pull * 0.42) * delta).limit_length(1.0))
				var side_s: float = -1.0 if arm_name.ends_with(".L") else 1.0
				var reach_pitch: float = 84.0 if "head" in target_b or "neck" in target_b else 58.0
				_merge_target(target_euler, target_weight, up_n, Vector3(reach_pitch, -32.0 * side_s, 22.0 * side_s), clampf(0.55 * fade, 0.0, 0.85))
				_merge_target(target_euler, target_weight, arm_name, Vector3(102.0, 0.0, 0.0), clampf(0.55 * fade, 0.0, 0.85))


func _merge_target(target_euler: Dictionary, target_weight: Dictionary, bone_name: String, euler_deg: Vector3, weight: float) -> void:
	var w: float = clampf(weight, 0.0, 1.0)
	if w <= 0.001:
		return
	if not target_euler.has(bone_name):
		target_euler[bone_name] = euler_deg
		target_weight[bone_name] = w
	else:
		var prev_e: Vector3 = target_euler[bone_name]
		var prev_w: float = float(target_weight.get(bone_name, 0.0))
		var tot: float = prev_w + w
		target_euler[bone_name] = (prev_e * prev_w + euler_deg * w) / maxf(tot, 0.001)
		target_weight[bone_name] = clampf(maxf(prev_w, w), 0.0, 1.0)


func _add_vec(dict: Dictionary, key: String, vec: Vector3) -> void:
	if not vec.is_finite() or vec.length_squared() <= 0.000001:
		return
	if dict.has(key):
		dict[key] = (dict[key] as Vector3) + vec
	else:
		dict[key] = vec
