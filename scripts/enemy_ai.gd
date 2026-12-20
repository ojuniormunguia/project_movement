class_name EnemyAI
extends CharacterBody3D
## Spawnable patrol/chase enemy using Quaternius_Mannequin.glb and SoftRagdollController.

const PickupItemScript := preload("res://scripts/pickup_item.gd")
const UIPixelIconsScript := preload("res://scripts/ui_pixel_icons.gd")
const MAX_STEP_HEIGHT: float = 0.45

enum AIState {
	PATROL,
	SEARCHING,
	CHASE,
	TAKE_COVER,
	RETREAT_SNIPE,
	ATTACK,
	EVADE_ROLL,
	WRITHING_DOWNED,
	BEING_CARRIED,
	MEATSHIELD_HELD,
	MEATSHIELD_SNAP,
	TAKEDOWN_VICTIM,
	RESCUE_APPROACH,
	RESCUE_CARRY,
	RESCUE_HEAL,
	RAGDOLL,
	DOWNED_SHOOT,
	RAG2N_RECOVERY,
	DEAD,
}

@export var max_health: float = 120.0
@export var patrol_speed: float = 2.0
@export var chase_speed: float = 4.6
@export var detection_range: float = 22.0
@export var fire_range: float = 19.0
@export var attack_range: float = 2.1
@export var patrol_radius: float = 10.0
@export var gravity: float = 20.0
@export var fall_gravity_mult: float = 1.2

@onready var visual_root: Node3D = $VisualRoot
@onready var character_model: Node3D = $VisualRoot/CharacterModel
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var anim_tree: AnimationTree = $AnimationTree
@onready var ragdoll: SoftRagdollController = $SoftRagdollController
@onready var weapon: WeaponComponent = $WeaponComponent
@onready var status_label: Label3D = $StatusLabel

var ai_state: AIState = AIState.PATROL
var squad_role: int = SquadCoordinator.SquadRole.SUPPRESS
var health: float = 100.0

var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _mesh: MeshInstance3D
var _playback: AnimationNodeStateMachinePlayback

var _spawn_origin: Vector3 = Vector3.ZERO
var _patrol_wait: float = 0.0
var _attack_cooldown: float = 0.0
var _hit_flash_timer: float = 0.0
var _move_blend: float = 0.0
var _requested_anim_state: String = ""

var _pose_modifier: ProceduralPoseModifier
var _hitboxes: Array[Area3D] = []
var _flinch_timer: float = 0.0
var _flinch_duration: float = 0.35
var _flinch_deltas: Dictionary = {} # bone_name -> Vector3 euler rad
var _stumble_timer: float = 0.0

var _aim_weight: float = 0.0
var _aim_target_point: Vector3 = Vector3.ZERO
var _recoil_kick: float = 0.0
var _burst_shots_left: int = 0
var _burst_cooldown: float = 1.2
var _telegraph_timer: float = 0.0
var _cover_repath_timer: float = 0.0
var _has_cover_target: bool = false
var _cover_target_pos: Vector3 = Vector3.ZERO
var _in_cover: bool = false
var _is_peeking: bool = false
var _peek_blend: float = 0.0
var _cover_cycle_timer: float = 0.0
var _cover_wall_normal: Vector3 = Vector3.FORWARD
var _force_flank_cover: bool = false
var _evade_timer: float = 0.0
var _evade_cooldown: float = 0.0
var _evade_dir: Vector3 = Vector3.RIGHT
var _takedown_weapon_slot: int = 1
var _takedown_t: float = 0.0
var _takedown_attacker: Node3D = null
var _enemy_melee_swing_timer: float = 0.0
var _squad: SquadCoordinator = null
var club_standby: bool = false
var current_floor_num: int = 1

var _armor_mat: StandardMaterial3D
var _joint_mat: StandardMaterial3D
var _base_armor_color: Color = Color(0.82, 0.18, 0.20)
var _wound_helper: WoundReactionHelper = WoundReactionHelper.new()
var _dismember: DismembermentHelper = DismembermentHelper.new()

var weapon_archetype: int = SquadCoordinator.WeaponArchetype.SMG_ASSAULT
var archetype_label: String = "SMG"
var detection_level: float = 0.0
var last_known_pos: Vector3 = Vector3.ZERO
var _los_lost_timer: float = 0.0
var _search_timer: float = 0.0
var _writhe_phase: float = 0.0
var _writhe_shoot_timer: float = 2.6

var rescuer: Node = null
var _rescue_target: EnemyAI = null
var _rescue_cover_pos: Vector3 = Vector3.ZERO
var _rescue_heal_timer: float = 0.0
var _rescue_carry_timer: float = 0.0
var _knockdown_cooldown: float = 0.0
var _nav_repath_timer: float = 0.0
var _nav_last_target: Vector3 = Vector3(INF, INF, INF)
var _stuck_timer: float = 0.0
var _last_progress_pos: Vector3 = Vector3.ZERO
var _model_y_offset: float = 0.0
var _is_crouching_anim: bool = false
var _is_moving_anim: bool = false

enum EnemyModifier {
	NONE,
	SHIELD,
	GRENADIER,
	STIM,
	CLOAK,
	NECROMANCER,
}

var meatshield_holder: Node3D = null
var _choke_progress: float = 0.0
var _struggle_phase: float = 0.0
var _is_choking_now: bool = false
var _is_thrown_projectile: bool = false
var _thrown_timer: float = 0.0
var _exploded: bool = false

var enemy_modifier: int = EnemyModifier.NONE
var modifier_label: String = ""
var shield_hp: float = 160.0
var max_shield_hp: float = 160.0
var _shield_node: Area3D = null
var _shield_mat: StandardMaterial3D = null
var _enemy_grenade_cooldown: float = 6.0
var _stim_used: bool = false
var _stim_inject_timer: float = 0.0
var _stim_invuln_timer: float = 0.0
var _stim_speed_active: bool = false
var _meatshield_area: Area3D = null
var _hitbox_base_scales: Dictionary = {}
var limb_immobilized: bool = false
var _bloody_footsteps_left: int = 0
var _footstep_left_toggle: bool = false
var _step_fx_timer: float = 0.0
var _loot_spawned: bool = false
var _neck_snap_anim_t: float = 0.0
var _shield_deployed: bool = false
var _cloak_reveal_timer: float = 0.0
var _necro_cooldown: float = 8.0
var _necro_channel_timer: float = 0.0
var _necro_target_corpse: EnemyAI = null
var _necro_beam: MeshInstance3D = null
var is_kamikaze_zombie: bool = false
var _was_revived_zombie: bool = false
var _zombie_groan_timer: float = 1.5
static var _xray_shader: Shader = null
var _xray_mat: ShaderMaterial = null
var _smoke_sil_mat: ShaderMaterial = null
const RESCUE_PLAYER_ABORT_DIST: float = 8.0

var _xray_active: bool = false
var _overhead_root: Node3D = null
var _hp_tri_sprite: Sprite3D = null
var _action_excl_sprite: Sprite3D = null
var rescue_blocked_timer: float = 0.0


func _ready() -> void:
	health = max_health
	floor_max_angle = deg_to_rad(56.0)
	floor_snap_length = 0.35
	_spawn_origin = global_position

	_skeleton = DevMaterials.find_skeleton(character_model)
	_anim_player = DevMaterials.find_animation_player(character_model)
	_mesh = DevMaterials.find_mesh_instance(character_model)
	DevMaterials.prepare_and_audit_animations(_anim_player, _skeleton, String(name))

	_apply_enemy_materials()
	_build_animation_tree()
	_setup_pose_modifier()
	_build_hitboxes()
	ragdoll.setup(_skeleton, self, visual_root, anim_tree)
	_dismember.setup(_skeleton, ragdoll, _base_armor_color)
	weapon.setup(_skeleton, null, self)
	weapon.set_tier(WeaponComponent.WeaponSlot.SMG)
	weapon.base_damage = 12.0
	weapon.hit_impulse = 4.0
	weapon.fire_cooldown = 0.24
	ragdoll.downed_shooting_started.connect(_on_downed_shooting_started)
	ragdoll.ragdoll_recovery_started.connect(_on_ragdoll_recovery_started)
	ragdoll.ragdoll_recovery_finished.connect(_on_ragdoll_recovery_finished)
	ragdoll.standing_recovery_finished.connect(_on_ragdoll_recovery_finished)
	ragdoll.cannot_stand_missing_leg.connect(_on_cannot_stand_missing_leg)

	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(56.0)
	floor_constant_speed = true
	floor_stop_on_slope = true
	if nav_agent != null:
		nav_agent.path_desired_distance = 0.85
		nav_agent.target_desired_distance = 1.0
		nav_agent.path_height_offset = 0.1
	_evade_cooldown = randf_range(3.0, 6.5)
	_last_progress_pos = global_position

	_squad = get_tree().get_first_node_in_group("squad_coordinator") as SquadCoordinator
	if _squad != null:
		_squad.register_enemy(self)

	var mod_roll: float = randf()
	if mod_roll < 0.40:
		apply_modifier(EnemyModifier.NONE)
	elif mod_roll < 0.62:
		apply_modifier(EnemyModifier.SHIELD)
	elif mod_roll < 0.82:
		apply_modifier(EnemyModifier.GRENADIER)
	else:
		apply_modifier(EnemyModifier.CLOAK)

	if status_label != null:
		status_label.visible = false
		status_label.text = ""
	_setup_overhead_markers()

	call_deferred("_pick_new_patrol_point")


func _setup_overhead_markers() -> void:
	if _overhead_root != null:
		return
	_overhead_root = Node3D.new()
	_overhead_root.name = "OverheadMarkers"
	add_child(_overhead_root)

	_hp_tri_sprite = Sprite3D.new()
	_hp_tri_sprite.name = "HealthTriangleMarker"
	_hp_tri_sprite.texture = UIPixelIconsScript.get_enemy_triangle_texture()
	_hp_tri_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_tri_sprite.no_depth_test = true
	_hp_tri_sprite.shaded = false
	_hp_tri_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_hp_tri_sprite.pixel_size = 0.016
	_overhead_root.add_child(_hp_tri_sprite)

	_action_excl_sprite = Sprite3D.new()
	_action_excl_sprite.name = "ActionExclamationMarker"
	_action_excl_sprite.texture = UIPixelIconsScript.get_exclamation_texture()
	_action_excl_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_action_excl_sprite.no_depth_test = true
	_action_excl_sprite.shaded = false
	_action_excl_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_action_excl_sprite.pixel_size = 0.017
	_action_excl_sprite.position = Vector3(0.0, 0.34, 0.0)
	_action_excl_sprite.visible = false
	_overhead_root.add_child(_action_excl_sprite)


func _get_level_manager_node() -> Node:
	var p := get_parent()
	if p != null and p.get_parent() != null and "floor_phase" in p.get_parent():
		return p.get_parent()
	if get_tree() != null and get_tree().current_scene != null and "floor_phase" in get_tree().current_scene:
		return get_tree().current_scene
	return null


func _is_below_arena_floor(y_val: float) -> bool:
	var min_y: float = -32.0
	var root := _get_level_manager_node()
	if root != null and "last_stage_info" in root:
		var info: Variant = root.get("last_stage_info")
		if info is Dictionary:
			var b_min: Variant = (info as Dictionary).get("bounds_min", null)
			if b_min is Vector3:
				min_y = (b_min as Vector3).y - 2.0
	return y_val < min_y


func _is_non_combat_standby() -> bool:
	if club_standby:
		return true
	var root := _get_level_manager_node()
	if root != null and "floor_phase" in root:
		var fp: int = int(root.get("floor_phase"))
		# FloorPhase.BLOODBATH == 4, FloorPhase.FREE_ROAM == 0
		if fp != 0 and fp != 4:
			return true
	return false


func is_melee_archetype() -> bool:
	return weapon_archetype in [
		SquadCoordinator.WeaponArchetype.UNARMED_BRAWLER,
		SquadCoordinator.WeaponArchetype.BAT_BRUISER,
		SquadCoordinator.WeaponArchetype.KNIFE_STALKER,
	]


func apply_archetype(arch: int) -> void:
	weapon_archetype = arch
	match arch:
		SquadCoordinator.WeaponArchetype.UNARMED_BRAWLER:
			archetype_label = "BRAWLER"
			weapon.set_tier(WeaponComponent.WeaponSlot.UNARMED)
			weapon.base_damage = 10.0
			weapon.hit_impulse = 3.0
			chase_speed = 5.0
			fire_range = 2.0
			_base_armor_color = Color(0.74, 0.56, 0.32)
		SquadCoordinator.WeaponArchetype.BAT_BRUISER:
			archetype_label = "BAT"
			weapon.set_tier(WeaponComponent.WeaponSlot.BAT)
			weapon.base_damage = 20.0
			weapon.hit_impulse = 4.5
			chase_speed = 4.8
			fire_range = 2.2
			_base_armor_color = Color(0.66, 0.38, 0.16)
		SquadCoordinator.WeaponArchetype.KNIFE_STALKER:
			archetype_label = "KNIFE"
			weapon.set_tier(WeaponComponent.WeaponSlot.KNIFE)
			weapon.base_damage = 16.0
			weapon.hit_impulse = 2.8
			chase_speed = 5.4
			fire_range = 2.0
			_base_armor_color = Color(0.24, 0.52, 0.62)
		SquadCoordinator.WeaponArchetype.PISTOL_SCOUT:
			archetype_label = "PISTOL"
			weapon.set_tier(WeaponComponent.WeaponSlot.PISTOL)
			weapon.base_damage = 10.0
			weapon.hit_impulse = 3.5
			weapon.fire_cooldown = 0.28
			chase_speed = 5.2
			fire_range = 17.0
			_base_armor_color = Color(0.92, 0.36, 0.14)
		SquadCoordinator.WeaponArchetype.SHOTGUN_BREACHER:
			archetype_label = "SHOTGUN"
			weapon.set_tier(WeaponComponent.WeaponSlot.SHOTGUN)
			weapon.base_damage = 6.0
			weapon.hit_impulse = 2.5
			weapon.fire_cooldown = 0.95
			chase_speed = 5.4
			fire_range = 13.0
			_base_armor_color = Color(0.55, 0.10, 0.16)
		SquadCoordinator.WeaponArchetype.SNIPER_MARKSMAN:
			archetype_label = "SNIPER"
			weapon.set_tier(WeaponComponent.WeaponSlot.SNIPER)
			weapon.base_damage = 28.0
			weapon.hit_impulse = 10.0
			weapon.fire_cooldown = 1.45
			chase_speed = 3.8
			fire_range = 48.0
			detection_range = 48.0
			_base_armor_color = Color(0.32, 0.18, 0.26)
		_:
			archetype_label = "SMG"
			weapon.set_tier(WeaponComponent.WeaponSlot.SMG)
			weapon.base_damage = 8.0
			weapon.hit_impulse = 3.8
			weapon.fire_cooldown = 0.13
			chase_speed = 4.5
			fire_range = 19.0
			_base_armor_color = Color(0.82, 0.18, 0.20)
	if _armor_mat != null:
		_armor_mat.albedo_color = _base_armor_color
	_dismember._gib_color = _base_armor_color


func apply_modifier(mod: int) -> void:
	if mod == EnemyModifier.STIM or mod == EnemyModifier.NECROMANCER:
		mod = EnemyModifier.NONE
	enemy_modifier = mod
	if _shield_node != null and is_instance_valid(_shield_node):
		_shield_node.queue_free()
		_shield_node = null
		_shield_mat = null
	if _necro_beam != null and is_instance_valid(_necro_beam):
		_necro_beam.visible = false
	if ai_state not in [AIState.MEATSHIELD_HELD, AIState.MEATSHIELD_SNAP]:
		var oob_pos: Vector3 = ragdoll.get_pelvis_world_position() if ai_state == AIState.RAGDOLL else global_position
		if _is_below_arena_floor(oob_pos.y):
			force_kill_out_of_bounds()
			return
	_shield_deployed = false
	_cloak_reveal_timer = 0.0
	_necro_channel_timer = 0.0
	_necro_target_corpse = null
	_stim_used = false
	_stim_inject_timer = 0.0
	_stim_invuln_timer = 0.0
	_stim_speed_active = false
	if _armor_mat != null:
		_armor_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		_armor_mat.albedo_color = _base_armor_color
		_armor_mat.emission_enabled = false
		_armor_mat.rim_enabled = false
		_armor_mat.roughness = 0.65
		_armor_mat.metallic = 0.1
	if _joint_mat != null:
		_joint_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		_joint_mat.albedo_color = Color(0.24, 0.26, 0.30, 1.0)
	match mod:
		EnemyModifier.SHIELD:
			modifier_label = "SHIELD"
			shield_hp = max_shield_hp
			_build_shield_node()
		EnemyModifier.GRENADIER:
			modifier_label = "GREN"
			_enemy_grenade_cooldown = randf_range(10.0, 15.0)
		EnemyModifier.STIM:
			modifier_label = "STIM"
		EnemyModifier.CLOAK:
			modifier_label = "CLOAK"
			if _armor_mat != null:
				_armor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_armor_mat.albedo_color = Color(0.56, 0.78, 0.88, 0.20)
				_armor_mat.roughness = 0.14
				_armor_mat.metallic = 0.45
				_armor_mat.rim_enabled = true
				_armor_mat.rim = 0.65
			if _joint_mat != null:
				_joint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_joint_mat.albedo_color = Color(0.32, 0.45, 0.55, 0.18)
		EnemyModifier.NECROMANCER:
			modifier_label = "NECRO"
			_necro_cooldown = randf_range(6.0, 9.0)
			if _armor_mat != null:
				_armor_mat.albedo_color = Color(0.46, 0.14, 0.68)
				_armor_mat.emission_enabled = true
				_armor_mat.emission = Color(0.55, 0.15, 0.90)
				_armor_mat.emission_energy_multiplier = 0.45
		_:
			modifier_label = ""


func _build_shield_node() -> void:
	_shield_node = Area3D.new()
	_shield_node.name = "TacticalShield"
	_shield_node.monitoring = false
	_shield_node.monitorable = false
	_shield_node.collision_layer = 0
	_shield_node.collision_mask = 0
	_shield_node.visible = false
	_shield_node.set_meta("enemy_shield", true)
	_shield_node.set_meta("shield_owner", self)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.95, 1.55, 0.14)
	col.shape = box
	_shield_node.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.95, 1.55, 0.10)
	mi.mesh = bm
	_shield_mat = StandardMaterial3D.new()
	_shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_mat.albedo_color = Color(0.18, 0.72, 0.98, 0.48)
	_shield_mat.emission_enabled = true
	_shield_mat.emission = Color(0.15, 0.65, 0.95)
	_shield_mat.emission_energy_multiplier = 0.85
	_shield_mat.roughness = 0.25
	mi.material_override = _shield_mat
	_shield_node.add_child(mi)
	add_child(_shield_node)
	_shield_node.position = Vector3(0.0, 1.05, 0.62)


func _deploy_shield() -> void:
	if enemy_modifier != EnemyModifier.SHIELD or _shield_deployed or shield_hp <= 0.0:
		return
	_shield_deployed = true
	SFXManager.play_3d(get_tree(), "shield_deploy", global_position + Vector3.UP, -1.0, 0.04)


func has_active_shield() -> bool:
	return _shield_deployed and enemy_modifier == EnemyModifier.SHIELD and shield_hp > 0.0 and ai_state not in [
		AIState.DEAD,
		AIState.RAGDOLL,
		AIState.MEATSHIELD_HELD,
		AIState.MEATSHIELD_SNAP,
		AIState.WRITHING_DOWNED,
		AIState.BEING_CARRIED,
	]


func damage_shield(dmg: float, hit_point: Vector3, _hit_normal: Vector3 = Vector3.UP) -> void:
	if not has_active_shield():
		return
	shield_hp = maxf(0.0, shield_hp - dmg)
	if _shield_mat != null:
		var ratio: float = clampf(shield_hp / maxf(max_shield_hp, 1.0), 0.0, 1.0)
		_shield_mat.albedo_color = Color(lerpf(0.95, 0.18, ratio), lerpf(0.25, 0.72, ratio), lerpf(0.20, 0.98, ratio), 0.48)
	if shield_hp <= 0.0:
		SFXManager.play_3d(get_tree(), "shield_break", hit_point, 0.0, 0.05)
		if _shield_node != null and is_instance_valid(_shield_node):
			_shield_node.visible = false
			_shield_node.collision_layer = 0
			_shield_node.monitorable = false
	else:
		SFXManager.play_3d(get_tree(), "shield_hit", hit_point, -2.0, 0.06)


func _trigger_stim_boost() -> void:
	if _stim_used:
		return
	_stim_used = true
	_stim_inject_timer = 1.4
	_stim_invuln_timer = 1.4
	if not _stim_speed_active:
		_stim_speed_active = true
		chase_speed *= 1.20
		patrol_speed *= 1.20
	SFXManager.play_3d(get_tree(), "stim_inject", global_position + Vector3(0.0, 1.2, 0.0), -1.0, 0.04)
	if _pose_modifier != null:
		_pose_modifier.active = true


func _spawn_death_loot() -> void:
	if _loot_spawned:
		return
	_loot_spawned = true
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var lvl_mgr: Node = get_tree().get_first_node_in_group("level_manager")
	var in_level: bool = (lvl_mgr != null and int(lvl_mgr.get("game_mode")) == 1)
	if not in_level:
		return
	var drop_pos: Vector3 = global_position + Vector3(0.0, 0.45, 0.0)
	var item: Area3D = null
	match weapon_archetype:
		SquadCoordinator.WeaponArchetype.SMG_ASSAULT:
			item = PickupItemScript.new()
			item.pickup_type = PickupItemScript.PickupType.WEAPON_AMMO
			item.weapon_slot = WeaponComponent.WeaponSlot.SMG
			item.ammo_amount = 42
		SquadCoordinator.WeaponArchetype.SHOTGUN_BREACHER:
			if randf() <= 0.65:
				item = PickupItemScript.new()
				item.pickup_type = PickupItemScript.PickupType.WEAPON_AMMO
				item.weapon_slot = WeaponComponent.WeaponSlot.SHOTGUN
				item.ammo_amount = 10
		SquadCoordinator.WeaponArchetype.SNIPER_MARKSMAN:
			if randf() <= 0.65:
				item = PickupItemScript.new()
				item.pickup_type = PickupItemScript.PickupType.WEAPON_AMMO
				item.weapon_slot = WeaponComponent.WeaponSlot.SNIPER
				item.ammo_amount = 8
		SquadCoordinator.WeaponArchetype.PISTOL_SCOUT:
			if randf() <= 0.65:
				item = PickupItemScript.new()
				item.pickup_type = PickupItemScript.PickupType.WEAPON_AMMO
				item.weapon_slot = WeaponComponent.WeaponSlot.PISTOL
				item.ammo_amount = 10
			elif randf() <= 0.50:
				item = PickupItemScript.new()
				item.pickup_type = PickupItemScript.PickupType.MEDKIT
		SquadCoordinator.WeaponArchetype.BAT_BRUISER:
			ThrowableProp.spawn_throwable_bat(parent_node, drop_pos, randf_range(0.0, TAU))
		SquadCoordinator.WeaponArchetype.KNIFE_STALKER:
			ThrowableProp.spawn_throwable_knife(parent_node, drop_pos, randf_range(0.0, TAU))
	if item != null:
		parent_node.add_child(item)
		item.global_position = drop_pos
	if randf() <= 0.22 and weapon != null and weapon.is_firearm_selected():
		var att_item: Area3D = PickupItemScript.new()
		att_item.pickup_type = PickupItemScript.PickupType.ATTACHMENT
		att_item.weapon_slot = weapon.current_slot
		parent_node.add_child(att_item)
		att_item.global_position = drop_pos + Vector3(0.45, 0.0, 0.25)

	if randf() <= 0.75:
		var cash_p := PickupItemScript.new()
		cash_p.pickup_type = PickupItemScript.PickupType.MONEY
		cash_p.cash_amount = randi_range(40, 85) + current_floor_num * 20
		parent_node.add_child(cash_p)
		cash_p.global_position = drop_pos + Vector3(0.55, 0.0, 0.25)

	if randf() <= 0.45:
		var part_p := PickupItemScript.new()
		part_p.pickup_type = PickupItemScript.PickupType.WEAPON_PART
		var varieties: Array[String] = AmbrosiaRunState.PART_VARIETIES
		var p_idx: int = randi() % (varieties.size() if current_floor_num >= 2 else (varieties.size() - 1))
		part_p.part_variety = varieties[p_idx]
		parent_node.add_child(part_p)
		part_p.global_position = drop_pos + Vector3(-0.55, 0.0, -0.25)

	if (weapon_archetype == SquadCoordinator.WeaponArchetype.SHOTGUN_BREACHER or enemy_modifier == EnemyModifier.SHIELD) and randf() <= 0.40:
		var arm_p := PickupItemScript.new()
		arm_p.pickup_type = PickupItemScript.PickupType.ARMOR
		arm_p.armor_amount = 25
		parent_node.add_child(arm_p)
		arm_p.global_position = drop_pos + Vector3(0.0, 0.0, 0.55)


func _exit_tree() -> void:
	if _squad != null and is_instance_valid(_squad):
		_squad.unregister_enemy(self)


func on_aim_threat(is_firing: bool) -> void:
	if not is_firing or _evade_cooldown > 0.0 or not is_on_floor():
		return
	if get_floor_normal().y < 0.96:
		return
	if ai_state in [AIState.DEAD, AIState.RAGDOLL, AIState.DOWNED_SHOOT, AIState.RAG2N_RECOVERY, AIState.EVADE_ROLL, AIState.RETREAT_SNIPE, AIState.WRITHING_DOWNED, AIState.BEING_CARRIED, AIState.RESCUE_APPROACH, AIState.RESCUE_CARRY, AIState.RESCUE_HEAL]:
		return
	if _in_cover or weapon_archetype == SquadCoordinator.WeaponArchetype.SNIPER_MARKSMAN:
		return

	_evade_cooldown = randf_range(9.5, 14.0)
	if randf() > 0.18:
		_force_flank_cover = true
		return

	var player := get_tree().get_first_node_in_group("player") as Node3D
	var to_p: Vector3 = (player.global_position - global_position) if player != null else Vector3.FORWARD
	to_p.y = 0.0
	if to_p.length_squared() < 0.01:
		to_p = Vector3.FORWARD
	var side: Vector3 = Vector3.UP.cross(to_p.normalized()).normalized()
	_evade_dir = side * (1.0 if randf() > 0.5 else -1.0)

	var space := get_world_3d().direct_space_state
	if space != null:
		var wall_q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.75, 0.0), global_position + Vector3(0.0, 0.75, 0.0) + _evade_dir * 1.6, 1)
		wall_q.exclude = [get_rid()]
		if not space.intersect_ray(wall_q).is_empty():
			_evade_dir = -_evade_dir
			wall_q = PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.75, 0.0), global_position + Vector3(0.0, 0.75, 0.0) + _evade_dir * 1.6, 1)
			wall_q.exclude = [get_rid()]
			if not space.intersect_ray(wall_q).is_empty():
				_force_flank_cover = true
				return
		var ledge_check_start: Vector3 = global_position + _evade_dir * 1.6 + Vector3(0.0, 0.5, 0.0)
		var ledge_q := PhysicsRayQueryParameters3D.create(ledge_check_start, ledge_check_start + Vector3(0.0, -1.4, 0.0), 1)
		ledge_q.exclude = [get_rid()]
		if space.intersect_ray(ledge_q).is_empty():
			_force_flank_cover = true
			return

	_evade_timer = 0.44
	_in_cover = false
	_is_peeking = false
	ai_state = AIState.EVADE_ROLL
	visual_root.rotation.y = atan2(_evade_dir.x, _evade_dir.z)
	if _playback != null:
		_requested_anim_state = "Roll"
		_playback.travel("Roll")


func can_stand_up() -> bool:
	return not limb_immobilized and not _dismember.has_missing_leg()


func _on_cannot_stand_missing_leg() -> void:
	if ai_state == AIState.DEAD:
		return
	var saved_dmg: Dictionary = ragdoll._damage_by_bone.duplicate()
	var saved_most: String = ragdoll._most_damaged_bone
	var saved_dism: Dictionary = ragdoll._dismembered_bones.duplicate()
	ragdoll.force_reset_from_ragdoll()
	ragdoll._damage_by_bone = saved_dmg
	ragdoll._most_damaged_bone = saved_most
	ragdoll._dismembered_bones = saved_dism
	var pb_list: Array[String] = []
	for k in saved_dism.keys():
		pb_list.append(String(k))
	if not pb_list.is_empty():
		ragdoll.disable_dismembered_bones(pb_list)
	if health <= 0.0 or _dismember.has_both_legs_severed():
		health = 0.0
		set_xray_active(false)
		ai_state = AIState.DEAD
		add_to_group("dead_bodies")
		if _squad != null and is_instance_valid(_squad):
			_squad.unregister_enemy(self)
		ragdoll.activate_dead_ragdoll(velocity * 0.35)
		weapon.detach_as_physics_prop(velocity * 0.4)
	else:
		health = minf(health, 30.0)
		_enter_writhing_downed()


func _on_downed_shooting_started() -> void:
	if ai_state == AIState.DEAD:
		return
	if not can_stand_up():
		_on_cannot_stand_missing_leg()
		return
	ai_state = AIState.DOWNED_SHOOT
	if _pose_modifier != null:
		_pose_modifier.active = true


func _on_ragdoll_recovery_started() -> void:
	if ai_state == AIState.DEAD:
		return
	if not can_stand_up():
		_on_cannot_stand_missing_leg()
		return
	ai_state = AIState.RAG2N_RECOVERY
	if _pose_modifier != null:
		_pose_modifier.active = true
	if _playback != null:
		var getup_st: String = "GetUpBack" if ragdoll.is_supine() else "GetUpFront"
		_requested_anim_state = getup_st
		_playback.travel(getup_st)


func _on_ragdoll_recovery_finished() -> void:
	if ai_state == AIState.RAG2N_RECOVERY:
		if not can_stand_up():
			_enter_writhing_downed()
			return
		_knockdown_cooldown = maxf(_knockdown_cooldown, 3.5)
		ai_state = AIState.CHASE
		for hb in _hitboxes:
			hb.monitorable = true
		if _pose_modifier != null and _flinch_timer <= 0.0 and _aim_weight <= 0.01:
			_pose_modifier.active = false


func _setup_pose_modifier() -> void:
	if _skeleton == null:
		return
	_pose_modifier = ProceduralPoseModifier.new()
	_pose_modifier.name = "ProceduralPoseModifier"
	_pose_modifier.callback = Callable(self, "_on_skeleton_modify")
	_pose_modifier.active = false
	_pose_modifier.influence = 1.0
	_skeleton.add_child(_pose_modifier)


func _build_hitboxes() -> void:
	if _skeleton == null:
		return
	_hitboxes.clear()
	var specs: Array[Dictionary] = [
		{"bone": "DEF-head", "r": 0.12, "h": 0.22, "len": 0.18},
		{"bone": "DEF-spine.003", "r": 0.16, "h": 0.28, "len": 0.20},
		{"bone": "DEF-spine.001", "r": 0.15, "h": 0.22, "len": 0.15},
		{"bone": "DEF-upper_arm.L", "r": 0.065, "h": 0.26, "len": 0.26},
		{"bone": "DEF-forearm.L", "r": 0.055, "h": 0.26, "len": 0.27},
		{"bone": "DEF-upper_arm.R", "r": 0.065, "h": 0.26, "len": 0.26},
		{"bone": "DEF-forearm.R", "r": 0.055, "h": 0.26, "len": 0.27},
		{"bone": "DEF-thigh.L", "r": 0.09, "h": 0.36, "len": 0.38},
		{"bone": "DEF-shin.L", "r": 0.07, "h": 0.38, "len": 0.40},
		{"bone": "DEF-thigh.R", "r": 0.09, "h": 0.36, "len": 0.38},
		{"bone": "DEF-shin.R", "r": 0.07, "h": 0.38, "len": 0.40},
	]
	for sp in specs:
		var bone_name: String = sp["bone"]
		if _skeleton.find_bone(bone_name) == -1:
			continue
		var attach := BoneAttachment3D.new()
		attach.name = "HitAttach_" + bone_name
		attach.bone_name = bone_name
		_skeleton.add_child(attach)

		var area := Area3D.new()
		area.name = "Hitbox_" + bone_name
		area.collision_layer = 16 # Layer 5: Hitbox
		area.collision_mask = 0
		area.monitoring = false
		area.monitorable = true
		area.set_meta("hit_bone", bone_name)
		area.set_meta("enemy_owner", self)
		attach.add_child(area)

		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = sp["r"]
		cap.height = sp["h"]
		col.shape = cap
		col.position = Vector3(0.0, float(sp["len"]) * 0.5, 0.0)
		area.add_child(col)
		_hitboxes.append(area)
		_hitbox_base_scales[area] = col.scale

	var ms_area := Area3D.new()
	ms_area.name = "MeatshieldHitbox"
	ms_area.collision_layer = 16
	ms_area.collision_mask = 0
	ms_area.monitoring = false
	ms_area.monitorable = false
	ms_area.set_meta("hit_bone", "DEF-spine.002")
	ms_area.set_meta("enemy_owner", self)
	var ms_col := CollisionShape3D.new()
	var ms_box := BoxShape3D.new()
	ms_box.size = Vector3(0.95, 1.55, 0.55)
	ms_col.shape = ms_box
	ms_col.position = Vector3(0.0, 0.98, 0.0)
	ms_area.add_child(ms_col)
	add_child(ms_area)
	_meatshield_area = ms_area


func _on_skeleton_modify(skel: Skeleton3D) -> void:
	if ai_state == AIState.DEAD or ai_state == AIState.RAGDOLL:
		return
	if ai_state == AIState.DOWNED_SHOOT:
		ragdoll.apply_downed_shoot_pose(skel, _aim_target_point, _recoil_kick)
		return
	if ai_state == AIState.RAG2N_RECOVERY:
		ragdoll.apply_recovery_blend(skel)
		return
	if ai_state == AIState.TAKEDOWN_VICTIM:
		_apply_takedown_victim_pose(skel)
		return
	if ai_state == AIState.MEATSHIELD_SNAP:
		character_model.position.y = 0.0
		var snap_w: float = clampf(_neck_snap_anim_t, 0.0, 1.0)
		var snap_curve: float = sin(snap_w * PI * 0.5)
		_blend_bone_from_rest(skel, "DEF-neck", Vector3(deg_to_rad(14.0) * snap_curve, deg_to_rad(68.0) * snap_curve, deg_to_rad(28.0) * snap_curve), 0.95)
		_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(22.0) * snap_curve, deg_to_rad(78.0) * snap_curve, deg_to_rad(32.0) * snap_curve), 0.95)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(16.0) * snap_curve, 0.0, 0.0), 0.80)
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(12.0), 0.0, deg_to_rad(-70.0)), 0.80)
		_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(12.0), 0.0, deg_to_rad(70.0)), 0.80)
		return
	if ai_state == AIState.MEATSHIELD_HELD:
		character_model.position.y = 0.0
		if health <= 0.0:
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(18.0), 0.0, 0.0), 0.85)
			_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(28.0), 0.0, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(16.0), 0.0, deg_to_rad(-76.0)), 0.85)
			_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(16.0), 0.0, deg_to_rad(76.0)), 0.85)
		else:
			var squirm: float = sin(_struggle_phase) * 0.14
			var choke_pull: float = _choke_progress * 0.25
			_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(-8.0), squirm * 0.6, 0.0), 0.85)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(-10.0), -squirm * 0.5, 0.0), 0.85)
			_blend_bone_from_rest(skel, "DEF-neck", Vector3(deg_to_rad(-18.0) - choke_pull, squirm * 0.4, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(-22.0) - choke_pull, squirm * 0.5, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-14.0), 0.0, deg_to_rad(6.0)), 0.65)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(-14.0), 0.0, deg_to_rad(-6.0)), 0.65)
			_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(24.0), 0.0, 0.0), 0.65)
			_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(24.0), 0.0, 0.0), 0.65)
			skel.force_update_all_bone_transforms()
			if meatshield_holder != null and is_instance_valid(meatshield_holder) and meatshield_holder.has_method("get_meatshield_arm_world_pos"):
				var arm_target: Vector3 = meatshield_holder.get_meatshield_arm_world_pos()
				var vis_b: Basis = visual_root.global_transform.basis.orthonormalized()
				var pull_l: float = sin(_struggle_phase * 1.4) * 0.05
				var pull_r: float = -pull_l
				if not _dismember.is_region_severed("ARM_L"):
					var pole_l: Vector3 = global_position + Vector3(0.0, 1.1, 0.0) - vis_b.x * 0.45 + vis_b.z * 0.25
					TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", arm_target - vis_b.x * 0.08 + Vector3(0.0, pull_l, 0.0), pole_l, 0.88)
				if not _dismember.is_region_severed("ARM_R"):
					var pole_r: Vector3 = global_position + Vector3(0.0, 1.1, 0.0) + vis_b.x * 0.45 + vis_b.z * 0.25
					TwoBoneIK.solve_limb(skel, "DEF-upper_arm.R", "DEF-forearm.R", "DEF-hand.R", arm_target + vis_b.x * 0.08 + Vector3(0.0, pull_r, 0.0), pole_r, 0.88)
		return
	if ai_state == AIState.WRITHING_DOWNED or ai_state == AIState.BEING_CARRIED:
		character_model.position.y = -0.76
		var curl: float = sin(_writhe_phase) * 0.22
		_blend_bone_from_rest(skel, "DEF-hips", Vector3(deg_to_rad(-72.0), deg_to_rad(14.0 * sin(_writhe_phase * 0.7)), 0.0), 0.94)
		_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-44.0) + curl, 0.0, deg_to_rad(10.0)), 0.92)
		_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(-34.0) - curl, 0.0, deg_to_rad(-10.0)), 0.92)
		_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(78.0), 0.0, 0.0), 0.92)
		_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(68.0), 0.0, 0.0), 0.92)
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(20.0) + curl * 0.4, 0.0, 0.0), 0.90)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(18.0), 0.0, 0.0), 0.90)
		if _aim_weight > 0.15 and not _dismember.is_region_severed("ARM_R"):
			_apply_upper_body_aim(skel, _aim_weight)
		elif _wound_helper.is_active():
			var c_fwd: Vector3 = visual_root.global_transform.basis.z.normalized()
			var c_right: Vector3 = visual_root.global_transform.basis.x.normalized()
			_wound_helper.apply_ik(skel, c_fwd, c_right, false)
		return
	if ai_state == AIState.RESCUE_HEAL:
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(0.24, 0.0, 0.0), 0.78)
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(0.85, 0.25, -0.20), 0.82)
		_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(0.85, -0.25, 0.20), 0.82)
		return
	if _in_cover and _peek_blend < 0.95:
		var tuck: float = clampf(1.0 - _peek_blend, 0.0, 1.0)
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(0.16, 0.0, 0.0), tuck * 0.55)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(0.14, 0.0, 0.0), tuck * 0.55)
	if _aim_weight > 0.01:
		_apply_upper_body_aim(skel, _aim_weight)
	if _flinch_timer <= 0.0 or _flinch_deltas.is_empty():
		pass
	else:
		var t := 1.0 - clampf(_flinch_timer / maxf(_flinch_duration, 0.05), 0.0, 1.0)
		var envelope := pow(1.0 - t, 1.4) * cos(t * PI * 1.2)
		for bname in _flinch_deltas:
			var idx := skel.find_bone(String(bname))
			if idx == -1:
				continue
			var euler: Vector3 = _flinch_deltas[bname] * envelope
			var cur := skel.get_bone_pose_rotation(idx)
			skel.set_bone_pose_rotation(idx, (cur * Quaternion.from_euler(euler)).normalized())

	if _stim_inject_timer > 0.0:
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(0.18, -0.22, 0.0), 0.72)
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(1.15, 0.45, -0.35), 0.88)
		_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(1.25, 0.0, 0.35), 0.88)
	if _necro_channel_timer > 0.0:
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(-0.18, 0.0, 0.0), 0.78)
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(1.55, 0.25, -0.25), 0.88)
		_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(1.55, -0.25, 0.25), 0.88)
	if is_kamikaze_zombie:
		_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(0.28, 0.0, 0.0), 0.82)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(0.22, 0.0, 0.0), 0.82)
		_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(1.38, 0.12, -0.10), 0.90)
		_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(1.38, -0.12, 0.10), 0.90)
	if _enemy_melee_swing_timer > 0.0:
		var sw_p: float = 1.0 - (_enemy_melee_swing_timer / 0.32)
		var sw_b: float = sin(clampf(sw_p, 0.0, 1.0) * PI)
		var sw_y: float = lerpf(-0.75, 0.75, sw_p)
		_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(14.0) * sw_b, sw_y * 0.75, 0.0), 0.86)
		_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-84.0) * sw_b, sw_y * 0.75, deg_to_rad(18.0)), 0.90)
		_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-24.0) * sw_b, 0.0, 0.0), 0.88)
	if _wound_helper.is_active():
		var c_fwd: Vector3 = visual_root.global_transform.basis.z.normalized()
		var c_right: Vector3 = visual_root.global_transform.basis.x.normalized()
		_wound_helper.apply_ik(skel, c_fwd, c_right, _aim_weight > 0.25)


func _apply_upper_body_aim(skel: Skeleton3D, weight: float) -> void:
	var chest_world: Vector3 = global_position + Vector3(0.0, 1.38, 0.0)
	var world_dir: Vector3 = (_aim_target_point - chest_world).normalized()
	if world_dir.length_squared() < 0.001:
		return

	var local_dir: Vector3 = (visual_root.global_transform.basis.inverse() * world_dir).normalized()
	var local_yaw: float = clampf(atan2(local_dir.x, local_dir.z), deg_to_rad(-85.0), deg_to_rad(85.0))
	var local_pitch: float = clampf(-asin(clampf(local_dir.y, -0.95, 0.95)), deg_to_rad(-55.0), deg_to_rad(55.0))
	var rec: float = _recoil_kick * 0.16

	_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(local_pitch * 0.25, local_yaw * 0.30, 0.0), weight * 0.85)
	_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(local_pitch * 0.30 - rec * 0.35, local_yaw * 0.30, 0.0), weight * 0.90)
	_blend_bone_from_rest(skel, "DEF-neck", Vector3(local_pitch * 0.20, local_yaw * 0.20, 0.0), weight * 0.85)
	_blend_bone_from_rest(skel, "DEF-head", Vector3(local_pitch * 0.20, local_yaw * 0.25, 0.0), weight * 0.85)

	var arm_pitch: float = deg_to_rad(86.0) - local_pitch * 0.55 - rec
	var arm_yaw_side: float = local_yaw * 0.25
	_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(arm_pitch, arm_yaw_side + deg_to_rad(18.0), deg_to_rad(16.0)), weight)
	_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(48.0) - rec * 0.6, 0.0, deg_to_rad(-10.0)), weight)
	_blend_bone_from_rest(skel, "DEF-hand.R", Vector3(-rec * 1.4, 0.0, 0.0), weight)
	for b_upd in ["DEF-spine.002", "DEF-spine.003", "DEF-shoulder.L", "DEF-shoulder.R", "DEF-upper_arm.R", "DEF-forearm.R", "DEF-hand.R"]:
		var u_i: int = skel.find_bone(b_upd)
		if u_i != -1:
			skel.force_update_bone_child_transform(u_i)
	if not _wound_helper.is_active():
		var vis_basis: Basis = visual_root.global_transform.basis.orthonormalized()
		var grip_world: Vector3 = weapon.get_left_hand_grip_world_pos()
		var pole_world: Vector3 = chest_world + vis_basis.x * 0.45 + Vector3.DOWN * 0.35 + vis_basis.z * 0.12
		TwoBoneIK.solve_limb(skel, "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", grip_world, pole_world, weight * 0.90)


func _blend_bone_from_rest(skel: Skeleton3D, bone_name: String, euler_rad: Vector3, weight: float) -> void:
	var idx: int = skel.find_bone(bone_name)
	if idx == -1:
		return
	var cur: Quaternion = skel.get_bone_pose_rotation(idx)
	var rest_rot: Quaternion = skel.get_bone_rest(idx).basis.orthonormalized().get_rotation_quaternion()
	var target: Quaternion = rest_rot * Quaternion.from_euler(euler_rad)
	skel.set_bone_pose_rotation(idx, cur.slerp(target, clampf(weight, 0.0, 1.0)))


func _apply_enemy_materials() -> void:
	if _mesh == null:
		return
	_armor_mat = DevMaterials.enemy_armor()
	_joint_mat = DevMaterials.enemy_joints()
	var surf_count := _mesh.get_surface_override_material_count()
	if surf_count >= 1:
		_mesh.set_surface_override_material(0, _armor_mat)
	if surf_count >= 2:
		_mesh.set_surface_override_material(1, _joint_mat)


func _build_animation_tree() -> void:
	if _anim_player == null:
		return

	var sm := AnimationNodeStateMachine.new()

	_add_anim_node(sm, "Idle", ["Idle", "Idle_Loop"], Vector2(100, 100))

	var move_bt := AnimationNodeBlendTree.new()
	var move_bs := AnimationNodeBlendSpace1D.new()
	move_bs.min_space = 0.0
	move_bs.max_space = 1.0
	move_bs.sync = true
	_add_bs1d_point(move_bs, ["Walk", "Walk_Loop"], 0.0)
	_add_bs1d_point(move_bs, ["Jog_Fwd", "Jog_Fwd_Loop"], 0.55)
	_add_bs1d_point(move_bs, ["Sprint", "Sprint_Loop", "Jog_Fwd", "Jog_Fwd_Loop"], 1.0)
	var move_ts := AnimationNodeTimeScale.new()
	move_bt.add_node("MoveBS", move_bs, Vector2(0, 0))
	move_bt.add_node("TimeScale", move_ts, Vector2(180, 0))
	move_bt.connect_node("TimeScale", 0, "MoveBS")
	move_bt.connect_node("output", 0, "TimeScale")
	sm.add_node("Move", move_bt, Vector2(260, 100))

	_add_anim_node(sm, "CrouchIdle", ["Crouch_Idle", "Crouch_Idle_Loop"], Vector2(100, 20))
	_add_anim_node(sm, "CrouchMove", ["Crouch_Fwd", "Crouch_Fwd_Loop"], Vector2(260, 20))
	_add_anim_node(sm, "AimIdle", ["Pistol_Idle", "Pistol_Idle_Loop", "Idle", "Idle_Loop"], Vector2(100, 180))
	_add_anim_node(sm, "HitChest", ["Hit_Chest"], Vector2(440, 40))
	_add_anim_node(sm, "HitHead", ["Hit_Head"], Vector2(440, 140))
	_add_anim_node(sm, "Punch", ["Punch_Jab"], Vector2(440, 240))
	_add_anim_node(sm, "PunchCross", ["Punch_Cross", "Punch_Jab"], Vector2(580, 240))
	_add_anim_node(sm, "WeaponSlash", ["Sword_Attack", "Sword_Attack_RM", "Punch_Cross", "Punch_Jab"], Vector2(580, 140))
	_add_anim_node(sm, "Roll", ["Roll", "Roll_RM", "Crouch_Fwd", "Crouch_Fwd_Loop"], Vector2(260, 240))

	var gf_bt := AnimationNodeBlendTree.new()
	var gf_anim := DevMaterials.make_anim_node(_anim_player, DevMaterials.resolve_anim_name(_anim_player, ["GetUp_Front", "Idle", "Idle_Loop"]), false)
	var gf_ts := AnimationNodeTimeScale.new()
	gf_bt.add_node("Clip", gf_anim, Vector2(0, 0))
	gf_bt.add_node("TimeScale", gf_ts, Vector2(180, 0))
	gf_bt.connect_node("TimeScale", 0, "Clip")
	gf_bt.connect_node("output", 0, "TimeScale")
	sm.add_node("GetUpFront", gf_bt, Vector2(100, 260))

	var gb_bt := AnimationNodeBlendTree.new()
	var gb_anim := DevMaterials.make_anim_node(_anim_player, DevMaterials.resolve_anim_name(_anim_player, ["GetUp_Back", "Idle", "Idle_Loop"]), false)
	var gb_ts := AnimationNodeTimeScale.new()
	gb_bt.add_node("Clip", gb_anim, Vector2(0, 0))
	gb_bt.add_node("TimeScale", gb_ts, Vector2(180, 0))
	gb_bt.connect_node("TimeScale", 0, "Clip")
	gb_bt.connect_node("output", 0, "TimeScale")
	sm.add_node("GetUpBack", gb_bt, Vector2(100, 340))

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "Idle", start_tr)

	for base_a in ["Idle", "Move", "CrouchIdle", "CrouchMove", "AimIdle"]:
		for base_b in ["Idle", "Move", "CrouchIdle", "CrouchMove", "AimIdle"]:
			if base_a == base_b:
				continue
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = 0.18
			sm.add_transition(base_a, base_b, tr)

	var ease_curve := Curve.new()
	ease_curve.add_point(Vector2(0.0, 0.0))
	ease_curve.add_point(Vector2(0.5, 0.5))
	ease_curve.add_point(Vector2(1.0, 1.0))
	ease_curve.set_point_right_mode(0, Curve.TANGENT_FREE)
	ease_curve.set_point_left_mode(2, Curve.TANGENT_FREE)
	ease_curve.set_point_right_tangent(0, 0.0)
	ease_curve.set_point_left_tangent(2, 0.0)

	for extra_st in ["Roll", "GetUpFront", "GetUpBack"]:
		for base_st in ["Idle", "Move", "CrouchIdle", "AimIdle"]:
			var e_to := AnimationNodeStateMachineTransition.new()
			e_to.xfade_time = 0.16
			e_to.xfade_curve = ease_curve
			sm.add_transition(base_st, extra_st, e_to)
			var e_back := AnimationNodeStateMachineTransition.new()
			e_back.xfade_time = 0.22
			e_back.xfade_curve = ease_curve
			sm.add_transition(extra_st, base_st, e_back)

	for st in ["HitChest", "HitHead", "Punch", "PunchCross", "WeaponSlash"]:
		for src_st in ["Idle", "Move", "CrouchIdle", "AimIdle"]:
			var to_tr := AnimationNodeStateMachineTransition.new()
			to_tr.xfade_time = 0.10
			sm.add_transition(src_st, st, to_tr)

		var back_tr := AnimationNodeStateMachineTransition.new()
		back_tr.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
		back_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
		back_tr.xfade_time = 0.16
		sm.add_transition(st, "Idle", back_tr)

	for hit_st in ["HitChest", "HitHead"]:
		var punch_hit_tr := AnimationNodeStateMachineTransition.new()
		punch_hit_tr.xfade_time = 0.08
		sm.add_transition("Punch", hit_st, punch_hit_tr)

		var hit_punch_tr := AnimationNodeStateMachineTransition.new()
		hit_punch_tr.xfade_time = 0.12
		sm.add_transition(hit_st, "Punch", hit_punch_tr)

	if anim_tree.get_parent() != character_model:
		anim_tree.reparent(character_model, false)

	anim_tree.tree_root = sm
	anim_tree.root_motion_track = NodePath("")
	anim_tree.root_node = NodePath("..")
	anim_tree.anim_player = NodePath("../" + String(_anim_player.name))
	anim_tree.callback_mode_process = AnimationTree.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	anim_tree.deterministic = true
	anim_tree.active = true
	anim_tree.set("parameters/Move/TimeScale/scale", 1.0)
	anim_tree.set("parameters/GetUpFront/TimeScale/scale", 1.0)
	anim_tree.set("parameters/GetUpBack/TimeScale/scale", 1.75)
	_playback = anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if _playback != null:
		_playback.start("Idle")
		_requested_anim_state = "Idle"


func _add_bs1d_point(bs: AnimationNodeBlendSpace1D, candidates: Array[String], pos: float) -> void:
	var resolved := DevMaterials.resolve_anim_name(_anim_player, candidates)
	var node := DevMaterials.make_anim_node(_anim_player, resolved, true)
	bs.add_blend_point(node, pos)


func _add_anim_node(sm: AnimationNodeStateMachine, state_name: String, candidates: Array[String], pos: Vector2) -> void:
	var resolved := DevMaterials.resolve_anim_name(_anim_player, candidates)
	var node := DevMaterials.make_anim_node(_anim_player, resolved, true)
	sm.add_node(state_name, node, pos)


func _physics_process(delta: float) -> void:
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0 and _armor_mat != null:
			if is_kamikaze_zombie:
				_armor_mat.albedo_color = Color(0.24, 0.86, 0.22, 1.0)
			elif enemy_modifier == EnemyModifier.CLOAK:
				_armor_mat.albedo_color = Color(0.56, 0.78, 0.88, _armor_mat.albedo_color.a)
			elif enemy_modifier == EnemyModifier.NECROMANCER:
				_armor_mat.albedo_color = Color(0.46, 0.14, 0.68, 1.0)
			else:
				_armor_mat.albedo_color = _base_armor_color

	if _recoil_kick > 0.0:
		_recoil_kick = move_toward(_recoil_kick, 0.0, 6.5 * delta)
	if _evade_cooldown > 0.0:
		_evade_cooldown = maxf(0.0, _evade_cooldown - delta)
	if _knockdown_cooldown > 0.0:
		_knockdown_cooldown = maxf(0.0, _knockdown_cooldown - delta)
	if _nav_repath_timer > 0.0:
		_nav_repath_timer = maxf(0.0, _nav_repath_timer - delta)
	if _flinch_timer > 0.0:
		_flinch_timer = maxf(0.0, _flinch_timer - delta)
	if _stumble_timer > 0.0:
		_stumble_timer = maxf(0.0, _stumble_timer - delta)
	if _stim_inject_timer > 0.0:
		_stim_inject_timer = maxf(0.0, _stim_inject_timer - delta)
	if _stim_invuln_timer > 0.0:
		_stim_invuln_timer = maxf(0.0, _stim_invuln_timer - delta)
	if _enemy_grenade_cooldown > 0.0:
		_enemy_grenade_cooldown = maxf(0.0, _enemy_grenade_cooldown - delta)
	if _cloak_reveal_timer > 0.0:
		_cloak_reveal_timer = maxf(0.0, _cloak_reveal_timer - delta)
	if rescue_blocked_timer > 0.0:
		rescue_blocked_timer = maxf(0.0, rescue_blocked_timer - delta)
	if enemy_modifier == EnemyModifier.CLOAK and _armor_mat != null and ai_state != AIState.DEAD:
		var target_a: float = 0.56 if _cloak_reveal_timer > 0.0 else (0.18 + sin(float(Time.get_ticks_msec()) * 0.008) * 0.03)
		_armor_mat.albedo_color.a = lerpf(_armor_mat.albedo_color.a, target_a, clampf(10.0 * delta, 0.0, 1.0))
		if _joint_mat != null:
			_joint_mat.albedo_color.a = _armor_mat.albedo_color.a
	if enemy_modifier == EnemyModifier.SHIELD and not _shield_deployed and shield_hp > 0.0:
		if health <= max_health * 0.50 or ai_state in [AIState.RESCUE_APPROACH, AIState.RESCUE_CARRY, AIState.RESCUE_HEAL]:
			_deploy_shield()

	if _shield_node != null and is_instance_valid(_shield_node):
		var sh_active: bool = has_active_shield()
		_shield_node.visible = sh_active
		_shield_node.collision_layer = 16 if sh_active else 0
		_shield_node.monitorable = sh_active
		if sh_active:
			var sh_dir: Vector3 = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y)).normalized()
			var sh_offset: Vector3 = sh_dir * 0.62
			if ai_state == AIState.RESCUE_CARRY:
				sh_offset = sh_dir * 0.80
			_shield_node.global_position = global_position + sh_offset + Vector3(0.0, 1.02, 0.0)
			_shield_node.rotation = Vector3(0.0, visual_root.rotation.y, 0.0)

	if ai_state not in [AIState.WRITHING_DOWNED, AIState.BEING_CARRIED, AIState.DOWNED_SHOOT]:
		_model_y_offset = lerpf(_model_y_offset, 0.0, 1.0 - exp(-12.0 * delta))
		character_model.position.y = _model_y_offset

	if _is_thrown_projectile and ai_state == AIState.RAGDOLL:
		_thrown_timer -= delta
		if _thrown_timer <= 0.0:
			_is_thrown_projectile = false
		else:
			var p_pos: Vector3 = ragdoll.get_pelvis_world_position()
			for other in get_tree().get_nodes_in_group("enemies"):
				if other != self and other is EnemyAI:
					var oe: EnemyAI = other as EnemyAI
					if oe.ai_state not in [AIState.DEAD, AIState.RAGDOLL, AIState.MEATSHIELD_HELD] and oe.global_position.distance_to(p_pos) < 1.25:
						oe.take_hit(18.0, p_pos, (oe.global_position - p_pos).normalized(), "DEF-spine.002", 12.0, Vector3.ZERO, WeaponComponent.HitTier.HEAVY, false)
						_is_thrown_projectile = false
						break

	if ai_state == AIState.MEATSHIELD_HELD or ai_state == AIState.MEATSHIELD_SNAP:
		if meatshield_holder == null or not is_instance_valid(meatshield_holder) or (meatshield_holder is PlayerController and (meatshield_holder as PlayerController).state != PlayerController.State.MEATSHIELD):
			release_meatshield_interrupted()
			return
		weapon.update_laser_sight(false, Vector3.ZERO)
		if _pose_modifier != null:
			_pose_modifier.active = true
		_update_label()
		return
	if ai_state == AIState.TAKEDOWN_VICTIM:
		weapon.update_laser_sight(false, Vector3.ZERO)
		if _pose_modifier != null:
			_pose_modifier.active = true
		_update_label()
		return

	if ai_state == AIState.DEAD or ai_state == AIState.RAGDOLL:
		weapon.update_laser_sight(false, Vector3.ZERO)
		if _necro_beam != null and is_instance_valid(_necro_beam):
			_necro_beam.visible = false
		if enemy_modifier == EnemyModifier.CLOAK and ai_state == AIState.DEAD and _armor_mat != null:
			_armor_mat.albedo_color.a = 0.85
		if _pose_modifier != null:
			_pose_modifier.active = false
		_update_label()
		return

	ragdoll.record_animated_pose(delta)

	if ai_state == AIState.EVADE_ROLL:
		_evade_timer -= delta
		if not is_on_floor():
			velocity.y -= gravity * delta
		velocity.x = _evade_dir.x * 6.4
		velocity.z = _evade_dir.z * 6.4
		move_and_slide()
		if _evade_timer <= 0.0:
			ai_state = AIState.CHASE
		_update_animations(delta)
		_update_label()
		return

	var player := get_tree().get_first_node_in_group("player") as Node3D
	var player_alive: bool = (player != null and is_instance_valid(player))
	if player_alive and player is PlayerController:
		player_alive = (player as PlayerController).state != PlayerController.State.DEAD

	if ai_state == AIState.DOWNED_SHOOT:
		if player_alive:
			_aim_target_point = player.global_position + Vector3(0.0, 1.15, 0.0)
			if _burst_cooldown > 0.0:
				_burst_cooldown = maxf(0.0, _burst_cooldown - delta)
			else:
				var acc_ds: float = _get_dynamic_accuracy_factor()
				var ds_target: Vector3 = _apply_dynamic_aim_offset(_aim_target_point, acc_ds)
				var ds_spread: float = 0.06 * (1.0 if acc_ds >= 0.99 else 2.15)
				if weapon.fire_at_target(ds_target, ds_spread, 1 | 2):
					_recoil_kick = 0.75
					_burst_cooldown = 0.85
		if _pose_modifier != null:
			_pose_modifier.active = true
		_update_label()
		return

	if ai_state == AIState.RAG2N_RECOVERY:
		if _pose_modifier != null:
			_pose_modifier.active = true
		ragdoll.step_recovery(delta)
		_update_label()
		return

	if ai_state == AIState.WRITHING_DOWNED:
		_process_writhing_downed(delta, player, player_alive)
		return

	if ai_state == AIState.BEING_CARRIED:
		_process_being_carried(delta)
		return

	_wound_helper.tick(delta, ai_state in [AIState.DEAD, AIState.RAGDOLL])
	if not is_on_floor():
		var g: float = gravity * (fall_gravity_mult if velocity.y < 0.0 else 1.0)
		velocity.y -= g * delta

	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	if ai_state in [AIState.RESCUE_APPROACH, AIState.RESCUE_CARRY, AIState.RESCUE_HEAL]:
		weapon.update_laser_sight(false, Vector3.ZERO)
		_process_rescue_states(delta)
		if _pose_modifier != null:
			_pose_modifier.active = (ai_state == AIState.RESCUE_HEAL) or _wound_helper.is_active()
		move_and_slide()
		_update_animations(delta)
		_update_label()
		return

	var dist_to_player := INF
	if player_alive:
		dist_to_player = global_position.distance_to(player.global_position)

	if _is_below_arena_floor(global_position.y):
		force_kill_out_of_bounds()
		return

	if _is_non_combat_standby():
		detection_level = 0.0
		ai_state = AIState.PATROL
		_aim_weight = 0.0
		weapon.update_laser_sight(false, Vector3.ZERO)
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		_update_animations(delta)
		_update_label()
		return

	if is_kamikaze_zombie:
		detection_level = 1.0
		_zombie_groan_timer -= delta
		if _zombie_groan_timer <= 0.0:
			_zombie_groan_timer = randf_range(1.8, 3.2)
			SFXManager.play_3d(get_tree(), "zombie_groan", global_position + Vector3(0.0, 1.4, 0.0), -3.0, 0.12)
		if player_alive and dist_to_player <= 2.15:
			_trigger_kamikaze_detonation()
			return
		ai_state = AIState.CHASE
		if player_alive and NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) != 0:
			_process_chase(delta, player)
		if _pose_modifier != null:
			_pose_modifier.active = true
		move_and_slide()
		_update_animations(delta)
		_update_label()
		return

	if _is_non_combat_standby():
		detection_level = 0.0
		ai_state = AIState.PATROL
		_aim_weight = 0.0
		weapon.update_laser_sight(false, Vector3.ZERO)
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		_update_animations(delta)
		_update_label()
		return

	_update_detection(delta, player if player_alive else null)

	if detection_level >= 1.0 and player_alive:
		if enemy_modifier == EnemyModifier.GRENADIER and _enemy_grenade_cooldown <= 0.0 and dist_to_player >= 7.5 and dist_to_player <= 24.0:
			_throw_enemy_grenade(player)
		if weapon_archetype == SquadCoordinator.WeaponArchetype.SNIPER_MARKSMAN:
			if dist_to_player < 13.5 or (ai_state == AIState.RETREAT_SNIPE and dist_to_player < 16.0):
				_in_cover = false
				_is_peeking = false
				_cover_repath_timer -= delta
				if _cover_repath_timer <= 0.0 or not _has_cover_target or _cover_target_pos.distance_to(player.global_position) < 13.5:
					_cover_repath_timer = 2.0
					_has_cover_target = _pick_tactical_cover_spot(player, true)
				ai_state = AIState.RETREAT_SNIPE
			elif dist_to_player <= maxf(detection_range, fire_range):
				_cover_target_pos = global_position
				_has_cover_target = true
				_in_cover = true
				_is_peeking = true
				ai_state = AIState.TAKE_COVER
			else:
				_in_cover = false
				_is_peeking = false
				ai_state = AIState.SEARCHING
		elif is_melee_archetype():
			_in_cover = false
			_is_peeking = false
			if dist_to_player <= attack_range:
				ai_state = AIState.ATTACK
			else:
				ai_state = AIState.CHASE
		elif weapon_archetype == SquadCoordinator.WeaponArchetype.SHOTGUN_BREACHER:
			if dist_to_player <= attack_range:
				_in_cover = false
				_is_peeking = false
				ai_state = AIState.ATTACK
			elif dist_to_player <= 10.5 and health >= 45.0:
				_in_cover = false
				_is_peeking = false
				if _squad != null:
					_squad.release_cover_spot(self)
				ai_state = AIState.CHASE
			else:
				_cover_repath_timer -= delta
				if _force_flank_cover or _cover_repath_timer <= 0.0 or not _has_cover_target:
					_force_flank_cover = false
					_cover_repath_timer = 2.6
					_has_cover_target = _pick_tactical_cover_spot(player, false)
				ai_state = AIState.TAKE_COVER if _has_cover_target else AIState.CHASE
		elif dist_to_player <= attack_range:
			_in_cover = false
			_is_peeking = false
			ai_state = AIState.ATTACK
		elif dist_to_player <= maxf(detection_range, fire_range):
			var crowd_scatter: bool = (_squad != null and _squad.is_crowd_scatter_active())
			if squad_role == SquadCoordinator.SquadRole.RUSH and not crowd_scatter:
				_in_cover = false
				_is_peeking = false
				ai_state = AIState.CHASE
			else:
				_cover_repath_timer -= delta
				if _force_flank_cover or _cover_repath_timer <= 0.0 or not _has_cover_target:
					_force_flank_cover = false
					_cover_repath_timer = 2.6 if crowd_scatter else 3.2
					_has_cover_target = _pick_tactical_cover_spot(player, false)
				ai_state = AIState.TAKE_COVER if _has_cover_target else AIState.CHASE
		else:
			_in_cover = false
			_is_peeking = false
			ai_state = AIState.SEARCHING
	elif _search_timer > 0.0:
		_in_cover = false
		_is_peeking = false
		ai_state = AIState.SEARCHING
	else:
		_in_cover = false
		_is_peeking = false
		ai_state = AIState.PATROL

	match ai_state:
		AIState.PATROL:
			_aim_weight = move_toward(_aim_weight, 0.0, delta * 3.0)
			weapon.update_laser_sight(false, Vector3.ZERO)
			if NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) == 0:
				return
			_process_patrol(delta)
		AIState.SEARCHING:
			_aim_weight = move_toward(_aim_weight, 0.25, delta * 3.0)
			weapon.update_laser_sight(false, Vector3.ZERO)
			_process_searching(delta)
		AIState.CHASE:
			_in_cover = false
			if NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) == 0:
				return
			_process_chase(delta, player)
			if not is_melee_archetype():
				_update_combat_firing(delta, player, dist_to_player)
			else:
				_aim_weight = move_toward(_aim_weight, 0.0, delta * 5.0)
		AIState.RETREAT_SNIPE:
			_aim_weight = move_toward(_aim_weight, 0.0, delta * 5.0)
			weapon.update_laser_sight(false, Vector3.ZERO)
			if NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) == 0:
				return
			_process_retreat_snipe(delta, player)
		AIState.TAKE_COVER:
			if NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) == 0:
				return
			_process_take_cover(delta, player)
			if not _in_cover or _is_peeking:
				_update_combat_firing(delta, player, dist_to_player)
			else:
				_aim_weight = move_toward(_aim_weight, 0.0, delta * 5.0)
				weapon.update_laser_sight(false, Vector3.ZERO)
		AIState.ATTACK:
			weapon.update_laser_sight(false, Vector3.ZERO)
			_process_attack(delta, player)

	if _enemy_melee_swing_timer > 0.0:
		_enemy_melee_swing_timer = maxf(0.0, _enemy_melee_swing_timer - delta)
	if _stim_inject_timer > 0.0 or _necro_channel_timer > 0.0 or is_kamikaze_zombie or _enemy_melee_swing_timer > 0.0:
		_pose_modifier.active = true
	elif _pose_modifier != null:
		_pose_modifier.active = (_aim_weight > 0.01) or (_flinch_timer > 0.0) or (_in_cover and _peek_blend < 0.95) or _wound_helper.is_active()

	_move_and_slide_with_step_up(delta)
	_update_animations(delta)
	_update_label()


func _move_and_slide_with_step_up(delta: float) -> void:
	var h_vel := Vector3(velocity.x, 0.0, velocity.z)
	if is_on_floor() and h_vel.length_squared() > 0.04:
		var h_dir: Vector3 = h_vel.normalized()
		var step_dist: float = maxf(h_vel.length() * maxf(delta, 0.016), 0.14)
		var step_probe: Vector3 = h_dir * step_dist
		var wall_hit := KinematicCollision3D.new()
		if test_move(global_transform, step_probe, wall_hit) and wall_hit.get_normal().y < 0.5:
			var up_hit := KinematicCollision3D.new()
			var lift_h: float = MAX_STEP_HEIGHT
			if test_move(global_transform, Vector3.UP * MAX_STEP_HEIGHT, up_hit):
				lift_h = maxf(0.0, up_hit.get_travel().y - 0.01)
			if lift_h >= 0.05:
				var raised_xf := global_transform
				raised_xf.origin.y += lift_h
				if not test_move(raised_xf, step_probe):
					var fwd_xf := raised_xf
					fwd_xf.origin += step_probe
					var down_hit := KinematicCollision3D.new()
					if test_move(fwd_xf, Vector3.DOWN * (lift_h + 0.04), down_hit) and down_hit.get_normal().y >= 0.65:
						var step_rise: float = lift_h + down_hit.get_travel().y
						if step_rise > 0.015 and step_rise <= MAX_STEP_HEIGHT + 0.02:
							global_position.y += step_rise + 0.012
	move_and_slide()


func _process_patrol(delta: float) -> void:
	if nav_agent.is_navigation_finished():
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		_patrol_wait -= delta
		if _patrol_wait <= 0.0:
			_pick_new_patrol_point()
		return

	_steer_toward_next_path(delta, patrol_speed)


func _throw_enemy_grenade(player: Node3D) -> void:
	if player == null or get_parent() == null:
		return
	_enemy_grenade_cooldown = randf_range(22.0, 30.0)
	var gren := FragGrenade.new()
	gren.is_enemy_grenade = true
	gren.thrower = self
	get_parent().add_child(gren)
	var start_pos: Vector3 = global_position + Vector3(0.0, 1.65, 0.0)
	gren.global_position = start_pos
	var to_p: Vector3 = player.global_position + Vector3(0.0, 0.5, 0.0) - start_pos
	var horiz := Vector3(to_p.x, 0.0, to_p.z)
	var dist_h: float = clampf(horiz.length(), 2.0, 24.0)
	var dir_h: Vector3 = horiz.normalized() if horiz.length_squared() > 0.01 else Vector3.FORWARD
	var throw_speed: float = clampf(dist_h * 0.65, 6.0, 15.0)
	gren.linear_velocity = dir_h * throw_speed + Vector3(0.0, clampf(dist_h * 0.28 + 3.2, 4.2, 9.5), 0.0)
	SFXManager.play_3d(get_tree(), "grenade_beep", start_pos, -2.0, 0.04)


func _ensure_necro_beam() -> MeshInstance3D:
	if _necro_beam != null and is_instance_valid(_necro_beam):
		return _necro_beam
	_necro_beam = MeshInstance3D.new()
	_necro_beam.name = "NecroBeam"
	var bm := CylinderMesh.new()
	bm.top_radius = 0.035
	bm.bottom_radius = 0.035
	bm.height = 1.0
	_necro_beam.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.20, 1.0, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.75, 0.25, 1.0)
	mat.emission_energy_multiplier = 2.6
	_necro_beam.material_override = mat
	_necro_beam.top_level = true
	_necro_beam.visible = false
	add_child(_necro_beam)
	return _necro_beam


func _update_necromancer(delta: float) -> void:
	if _necro_channel_timer > 0.0:
		if _necro_target_corpse == null or not is_instance_valid(_necro_target_corpse) or _necro_target_corpse._exploded or _necro_target_corpse._was_revived_zombie:
			_necro_channel_timer = 0.0
			_necro_target_corpse = null
			if _necro_beam != null and is_instance_valid(_necro_beam):
				_necro_beam.visible = false
			return
		_necro_channel_timer -= delta
		velocity.x *= 0.70
		velocity.z *= 0.70
		var c_pos: Vector3 = _necro_target_corpse.ragdoll.get_pelvis_world_position()
		var to_c: Vector3 = c_pos - global_position
		to_c.y = 0.0
		if to_c.length_squared() > 0.01:
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(to_c.x, to_c.z), clampf(8.0 * delta, 0.0, 1.0))
		var beam: MeshInstance3D = _ensure_necro_beam()
		var p_start: Vector3 = global_position + Vector3(0.0, 1.35, 0.0)
		var p_mid: Vector3 = (p_start + c_pos) * 0.5
		var span: float = maxf(p_start.distance_to(c_pos), 0.1)
		beam.visible = true
		beam.global_position = p_mid
		beam.scale = Vector3(1.0, span, 1.0)
		var dir_b: Vector3 = (c_pos - p_start).normalized()
		if absf(dir_b.dot(Vector3.UP)) < 0.99:
			beam.look_at(c_pos, Vector3.UP)
			beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		if _necro_channel_timer <= 0.0:
			_necro_target_corpse.revive_as_kamikaze_zombie()
			_necro_target_corpse = null
			_necro_cooldown = 18.0
			beam.visible = false
		return

	if _necro_beam != null and is_instance_valid(_necro_beam):
		_necro_beam.visible = false
	if ai_state not in [AIState.MEATSHIELD_HELD, AIState.MEATSHIELD_SNAP]:
		var oob_pos: Vector3 = ragdoll.get_pelvis_world_position() if ai_state == AIState.RAGDOLL else global_position
		if _is_below_arena_floor(oob_pos.y):
			force_kill_out_of_bounds()
			return
	_necro_cooldown = maxf(0.0, _necro_cooldown - delta)
	if _necro_cooldown > 0.0 or detection_level < 0.4:
		return

	var best_corpse: EnemyAI = null
	var best_d2: float = 26.0 * 26.0
	for n in get_tree().get_nodes_in_group("dead_bodies"):
		if n == self or not (n is EnemyAI):
			continue
		var corpse: EnemyAI = n as EnemyAI
		if corpse._exploded or corpse._was_revived_zombie or corpse.is_kamikaze_zombie or corpse.ai_state != AIState.DEAD:
			continue
		var d2: float = global_position.distance_squared_to(corpse.ragdoll.get_pelvis_world_position())
		if d2 < best_d2:
			best_d2 = d2
			best_corpse = corpse
	if best_corpse != null:
		_necro_target_corpse = best_corpse
		_necro_channel_timer = 1.8
		SFXManager.play_3d(get_tree(), "necro_revive", global_position + Vector3(0.0, 1.2, 0.0), -1.0, 0.04)


func revive_as_kamikaze_zombie() -> void:
	if _exploded or _was_revived_zombie:
		return
	_was_revived_zombie = true
	is_kamikaze_zombie = true
	enemy_modifier = EnemyModifier.NONE
	modifier_label = "ZOMBIE"
	archetype_label = "KAMIKAZE"
	if is_in_group("dead_bodies"):
		remove_from_group("dead_bodies")
	var pel_pos: Vector3 = ragdoll.get_pelvis_world_position()
	ragdoll.force_reset_from_ragdoll()
	global_position = Vector3(pel_pos.x, maxf(pel_pos.y, 0.05), pel_pos.z)
	collision_layer = 4
	collision_mask = 1
	_loot_spawned = true
	health = 1.0
	max_health = 1.0
	chase_speed = 6.2
	detection_level = 1.0
	ai_state = AIState.CHASE
	if status_label != null:
		status_label.visible = true
	for hb in _hitboxes:
		hb.monitorable = true
	if weapon != null:
		weapon.update_laser_sight(false, Vector3.ZERO)
		if weapon._weapon_root != null:
			weapon._weapon_root.visible = false
	if _armor_mat != null:
		_armor_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		_armor_mat.albedo_color = Color(0.24, 0.86, 0.22, 1.0)
		_armor_mat.emission_enabled = true
		_armor_mat.emission = Color(0.35, 1.0, 0.20)
		_armor_mat.emission_energy_multiplier = 1.6
	if _joint_mat != null:
		_joint_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		_joint_mat.albedo_color = Color(0.18, 0.35, 0.16, 1.0)
	if _squad != null and is_instance_valid(_squad):
		_squad.register_enemy(self)
	SFXManager.play_3d(get_tree(), "zombie_groan", global_position + Vector3(0.0, 1.4, 0.0), -2.0, 0.10)


func _trigger_kamikaze_detonation() -> void:
	if _exploded or ai_state == AIState.TAKEDOWN_VICTIM:
		return
	_exploded = true
	health = 0.0
	ai_state = AIState.DEAD
	collision_layer = 0
	collision_mask = 0
	add_to_group("dead_bodies")
	if _squad != null and is_instance_valid(_squad):
		_squad.unregister_enemy(self)
	if _pose_modifier != null:
		_pose_modifier.active = false
	_restore_meatshield_hitboxes()
	if status_label != null:
		status_label.visible = false
	if _overhead_root != null:
		_overhead_root.visible = false
	var exp_pos: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
	_dismember.explode_into_gibs(exp_pos, _mesh, get_tree())
	SFXManager.play_3d(get_tree(), "explosion", exp_pos, 1.0, 0.06)

	var blast_r: float = 5.5
	var p := get_tree().get_first_node_in_group("player")
	if p is PlayerController:
		var pc := p as PlayerController
		var d_p: float = pc.global_position.distance_to(exp_pos)
		if d_p <= blast_r:
			var falloff: float = 1.0 - (d_p / blast_r) * 0.65
			var push_dir: Vector3 = (pc.global_position - exp_pos).normalized()
			pc.take_hit(45.0 * falloff, exp_pos, push_dir, "DEF-spine.002", 14.0 * falloff, Vector3.ZERO, WeaponComponent.HitTier.HEAVY, false)
		pc.add_camera_shake(clampf(1.0 - d_p / 14.0, 0.15, 0.85))

	for e_node in get_tree().get_nodes_in_group("enemies"):
		if e_node != self and e_node is EnemyAI:
			var oe := e_node as EnemyAI
			if oe.ai_state != AIState.DEAD and oe.global_position.distance_to(exp_pos) <= blast_r:
				var od: float = oe.global_position.distance_to(exp_pos)
				var falloff_e: float = 1.0 - (od / blast_r) * 0.65
				var dir_e: Vector3 = (oe.global_position - exp_pos).normalized()
				oe.take_hit(45.0 * falloff_e, exp_pos, dir_e, "DEF-spine.002", 18.0 * falloff_e, Vector3(2.0, 1.0, 0.0), WeaponComponent.HitTier.HEAVY, true)

	for dw in get_tree().get_nodes_in_group("destructible_walls"):
		if dw is DestructibleWall:
			var dw_node := dw as DestructibleWall
			var d_dw: Vector3 = dw_node.global_position - exp_pos
			if d_dw.length() <= blast_r:
				dw_node.damage_wall(120.0, dw_node.global_position, d_dw.normalized(), 24.0)

	for df in get_tree().get_nodes_in_group("destructible_furniture"):
		if df.has_method("damage_furniture"):
			var d_df: Vector3 = (df as Node3D).global_position - exp_pos
			if d_df.length() <= blast_r:
				df.damage_furniture(120.0, (df as Node3D).global_position, d_df.normalized(), 24.0)


func _pick_tactical_cover_spot(player: Node3D, prefer_far_sniper: bool = false) -> bool:
	if player == null:
		return false
	var spots: Array[Node] = get_tree().get_nodes_in_group("cover_spots")
	if spots.is_empty():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var p_eye: Vector3 = player.global_position + Vector3(0.0, 1.35, 0.0)
	var all_enemies: Array[Node] = get_tree().get_nodes_in_group("enemies")
	var is_sniper: bool = prefer_far_sniper or (weapon_archetype == SquadCoordinator.WeaponArchetype.SNIPER_MARKSMAN)
	var scatter_active: bool = (_squad != null and _squad.is_crowd_scatter_active())
	var min_spacing: float = 4.2 if scatter_active else 2.2

	var best_pos: Vector3 = Vector3.ZERO
	var best_norm: Vector3 = Vector3.FORWARD
	var best_score: float = INF
	for node in spots:
		if not (node is Node3D):
			continue
		var pos: Vector3 = (node as Node3D).global_position
		var dist_to_player: float = pos.distance_to(player.global_position)
		if is_sniper:
			if dist_to_player < 12.0 or dist_to_player > 38.0:
				continue
		else:
			if dist_to_player < 4.2 or dist_to_player > 22.0:
				continue

		if _squad != null and _squad.is_cover_spot_crowded(pos, self, min_spacing):
			continue

		var nearby_allies: int = 0
		for other in all_enemies:
			if other != self and other is EnemyAI:
				var oe: EnemyAI = other as EnemyAI
				if oe.ai_state == AIState.DEAD:
					continue
				if oe.global_position.distance_to(pos) < 3.6:
					nearby_allies += 1

		var is_shielded: bool = false
		var has_standing_los: bool = false
		var wall_n: Vector3 = (pos - player.global_position).normalized()
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 0.75, 0.0), p_eye, 1)
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				is_shielded = true
				var hn: Vector3 = hit["normal"]
				wall_n = Vector3(-hn.x, 0.0, -hn.z).normalized()
			if is_sniper:
				var sq := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 1.50, 0.0), p_eye, 1)
				has_standing_los = space.intersect_ray(sq).is_empty()

		var ideal_dist: float = 22.0 if is_sniper else 9.5
		var score: float = pos.distance_to(global_position) * 0.55 + absf(dist_to_player - ideal_dist) * 0.75
		score += float(nearby_allies) * 18.0
		if is_shielded:
			score -= 10.0
		if is_sniper:
			if pos.y >= 6.8:
				score -= 18.0
			elif pos.y >= 3.2:
				score -= 14.0
			if has_standing_los:
				score -= 8.0
		else:
			if absf(pos.y - player.global_position.y) <= 4.0:
				score -= 6.0
		if squad_role == SquadCoordinator.SquadRole.FLANK and player is PlayerController:
			var p_vis: Node3D = (player as PlayerController).visual_root
			var p_fwd: Vector3 = Vector3(sin(p_vis.rotation.y), 0.0, cos(p_vis.rotation.y)).normalized()
			var dir_from_p: Vector3 = (pos - player.global_position)
			dir_from_p.y = 0.0
			if dir_from_p.length_squared() > 0.1 and absf(dir_from_p.normalized().dot(p_fwd)) < 0.55:
				score -= 6.5
		if score < best_score:
			best_score = score
			best_pos = pos
			best_norm = wall_n
	if best_score < INF:
		_cover_target_pos = best_pos
		_cover_wall_normal = best_norm
		if _squad != null:
			_squad.claim_cover_spot(self, best_pos)
		return true
	return false


func _process_take_cover(delta: float, player: Node3D) -> void:
	_set_nav_target(_cover_target_pos)
	var dist_to_spot: float = global_position.distance_to(_cover_target_pos)
	if dist_to_spot > 0.85 and not nav_agent.is_navigation_finished():
		_in_cover = false
		_is_peeking = false
		_peek_blend = move_toward(_peek_blend, 1.0, 6.0 * delta)
		_steer_toward_next_path(delta, chase_speed * 1.15)
		return

	_in_cover = true
	velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)

	if player != null:
		var dist_p: float = global_position.distance_to(player.global_position)
		if dist_p < 4.2:
			_force_flank_cover = true
		elif not _is_peeking:
			var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
			if space != null:
				var crouch_q := PhysicsRayQueryParameters3D.create(
					global_position + Vector3(0.0, 0.78, 0.0),
					player.global_position + Vector3(0.0, 1.35, 0.0),
					1
				)
				crouch_q.exclude = [get_rid()]
				if space.intersect_ray(crouch_q).is_empty():
					_force_flank_cover = true

	_cover_cycle_timer -= delta
	if _cover_cycle_timer <= 0.0:
		_is_peeking = not _is_peeking
		_cover_cycle_timer = randf_range(1.4, 1.8) if _is_peeking else randf_range(1.2, 2.0)

	_peek_blend = move_toward(_peek_blend, 1.0 if _is_peeking else 0.0, 5.5 * delta)

	if _is_peeking and player != null:
		var to_player: Vector3 = player.global_position - global_position
		to_player.y = 0.0
		if to_player.length_squared() > 0.01:
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(to_player.x, to_player.z), clampf(10.0 * delta, 0.0, 1.0))
	elif _cover_wall_normal.length_squared() > 0.01:
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(_cover_wall_normal.x, _cover_wall_normal.z), clampf(10.0 * delta, 0.0, 1.0))


func _update_combat_firing(delta: float, player: Node3D, dist_to_player: float) -> void:
	if player == null or dist_to_player > fire_range:
		_aim_weight = move_toward(_aim_weight, 0.0, delta * 3.0)
		return

	var target_pt: Vector3 = player.global_position + Vector3(0.0, 1.15, 0.0)
	if player is PlayerController and (player as PlayerController).state in [PlayerController.State.SLIDE, PlayerController.State.ROLL, PlayerController.State.DOWNED_SHOOT]:
		target_pt = player.global_position + Vector3(0.0, 0.60, 0.0)
	_aim_target_point = target_pt

	var eye_pos: Vector3 = global_position + Vector3(0.0, 1.45, 0.0)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var has_los: bool = false
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(eye_pos, target_pt, 1)
		q.exclude = [get_rid()]
		has_los = space.intersect_ray(q).is_empty()

	if not has_los:
		_aim_weight = move_toward(_aim_weight, 0.35, delta * 3.0)
		weapon.update_laser_sight(false, Vector3.ZERO)
		_telegraph_timer = 0.0
		_burst_shots_left = 0
		return

	_aim_weight = move_toward(_aim_weight, 1.0, delta * 5.0)
	var is_sniper: bool = (weapon_archetype == SquadCoordinator.WeaponArchetype.SNIPER_MARKSMAN)
	weapon.update_laser_sight(is_sniper and _aim_weight > 0.5, _aim_target_point, 1 | 2 | 16)
	var h_spd_now: float = Vector2(velocity.x, velocity.z).length()
	if h_spd_now <= 2.2:
		var to_p: Vector3 = player.global_position - global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.01:
			var turn_r: float = (2.1 if has_active_shield() else 9.0) * delta
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(to_p.x, to_p.z), clampf(turn_r, 0.0, 1.0))

	if _burst_shots_left > 0:
		var acc_factor: float = _get_dynamic_accuracy_factor()
		var base_spread: float = 0.008 if is_sniper else (0.075 if weapon_archetype == SquadCoordinator.WeaponArchetype.SHOTGUN_BREACHER else 0.045)
		var spread_val: float = base_spread * (1.0 if acc_factor >= 0.99 else 2.15)
		var aim_pt: Vector3 = _apply_dynamic_aim_offset(_aim_target_point, acc_factor)
		if weapon.fire_at_target(aim_pt, spread_val, 1 | 2 | 16):
			_recoil_kick = 0.65
			if enemy_modifier == EnemyModifier.CLOAK:
				_cloak_reveal_timer = 0.45
			_burst_shots_left -= 1
			if _burst_shots_left <= 0:
				var base_cd: float = randf_range(1.6, 2.6) if is_sniper else randf_range(1.4, 2.2)
				_burst_cooldown = base_cd * (1.0 if acc_factor >= 0.99 else 1.20)
	elif _burst_cooldown > 0.0:
		_burst_cooldown = maxf(0.0, _burst_cooldown - delta)
	else:
		_telegraph_timer += delta
		var charge_req: float = 1.15 if is_sniper else 0.35
		if _telegraph_timer >= charge_req:
			_telegraph_timer = 0.0
			_burst_shots_left = 1 if is_sniper else (5 if weapon_archetype == SquadCoordinator.WeaponArchetype.SMG_ASSAULT else 3)


func _process_chase(delta: float, player: Node3D) -> void:
	if player == null:
		ai_state = AIState.PATROL
		return
	_set_nav_target(player.global_position)
	_steer_toward_next_path(delta, chase_speed)


func _process_retreat_snipe(delta: float, player: Node3D) -> void:
	if player == null:
		ai_state = AIState.PATROL
		return
	if _has_cover_target:
		_set_nav_target(_cover_target_pos)
		if global_position.distance_to(_cover_target_pos) <= 0.95 or nav_agent.is_navigation_finished():
			_in_cover = true
			ai_state = AIState.TAKE_COVER
			return
		_steer_toward_next_path(delta, 5.2)
	else:
		var away: Vector3 = global_position - player.global_position
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.01 else Vector3.BACK
		var retreat_pt: Vector3 = global_position + away * 10.0
		_set_nav_target(retreat_pt)
		_steer_toward_next_path(delta, 5.2)


func _set_nav_target(world_target: Vector3, force: bool = false) -> void:
	if nav_agent == null:
		return
	if not force and _nav_repath_timer > 0.0 and world_target.distance_to(_nav_last_target) <= 0.65:
		return
	_nav_last_target = world_target
	_nav_repath_timer = 0.28
	var nav_map: RID = nav_agent.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(nav_map) != 0:
		nav_agent.target_position = NavigationServer3D.map_get_closest_point(nav_map, world_target)
	else:
		nav_agent.target_position = world_target


func _process_attack(delta: float, player: Node3D) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	if player != null:
		var to_player := player.global_position - global_position
		to_player.y = 0.0
		if to_player.length_squared() > 0.01:
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(to_player.x, to_player.z), clampf(10.0 * delta, 0.0, 1.0))

	if _attack_cooldown <= 0.0:
		_attack_cooldown = 0.92 if is_melee_archetype() else 1.45
		_enemy_melee_swing_timer = 0.34
		if _playback != null:
			var swing_state: String = "WeaponSlash" if weapon_archetype in [SquadCoordinator.WeaponArchetype.BAT_BRUISER, SquadCoordinator.WeaponArchetype.KNIFE_STALKER] else "PunchCross"
			_requested_anim_state = swing_state
			_playback.travel(swing_state)
		if player != null and is_instance_valid(player) and global_position.distance_to(player.global_position) <= attack_range + 0.45:
			var hit_dir: Vector3 = (player.global_position - global_position)
			hit_dir.y = 0.0
			hit_dir = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector3.FORWARD
			var dmg: float = 10.0
			var tier_hit: int = WeaponComponent.HitTier.LIGHT
			var imp_hit: float = 3.2
			if weapon_archetype == SquadCoordinator.WeaponArchetype.BAT_BRUISER:
				dmg = 20.0
				tier_hit = WeaponComponent.HitTier.MEDIUM
				imp_hit = 4.6
			elif weapon_archetype == SquadCoordinator.WeaponArchetype.KNIFE_STALKER:
				dmg = 16.0
				tier_hit = WeaponComponent.HitTier.LIGHT
				imp_hit = 2.8
				BloodVFX.spawn_blood_impact(get_tree(), player.global_position + Vector3(0.0, 1.15, 0.0), hit_dir, -hit_dir, false)
			SFXManager.play_3d(get_tree(), "flesh_hit" if weapon_archetype != SquadCoordinator.WeaponArchetype.BAT_BRUISER else "takedown_impact", player.global_position + Vector3.UP * 1.1, -2.0, 0.08)
			if player.has_method("take_hit"):
				# Melee enemies never knock down or disarm the player (max HitTier.MEDIUM).
				player.take_hit(dmg, player.global_position + Vector3(0.0, 1.15, 0.0), hit_dir, "DEF-spine.003", imp_hit, Vector3.ZERO, tier_hit, false)


func _steer_toward_next_path(delta: float, move_speed: float) -> void:
	var next_pos := nav_agent.get_next_path_position()
	var dir := next_pos - global_position
	var dy: float = dir.y
	dir.y = 0.0
	if dir.length_squared() < 0.02:
		velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
		if absf(velocity.x) < 0.08:
			velocity.x = 0.0
		if absf(velocity.z) < 0.08:
			velocity.z = 0.0
		_stuck_timer = 0.0
		return

	var speed_mult := 0.45 if _stumble_timer > 0.0 else 1.0
	var actual_speed := move_speed * speed_mult
	dir = dir.normalized()
	velocity.x = lerpf(velocity.x, dir.x * actual_speed, clampf(10.0 * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, dir.z * actual_speed, clampf(10.0 * delta, 0.0, 1.0))
	if dy > 0.12 and is_on_wall():
		velocity.y = maxf(velocity.y, 2.2)
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(dir.x, dir.z), clampf((2.2 if has_active_shield() else 9.0) * delta, 0.0, 1.0))
	var hs_e: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hs_e > 0.7:
		_step_fx_timer -= hs_e * delta
		if _step_fx_timer <= 0.0:
			_step_fx_timer = 1.05
			if BloodVFX.is_point_in_blood_pool(get_tree(), global_position):
				_bloody_footsteps_left = 7
			elif _bloody_footsteps_left > 0:
				var sc_r: Node = get_tree().current_scene
				if sc_r != null:
					BloodVFX.spawn_bloody_footprint(sc_r, global_position, visual_root.rotation.y, _footstep_left_toggle, float(_bloody_footsteps_left) / 7.0)
				_footstep_left_toggle = not _footstep_left_toggle
				_bloody_footsteps_left -= 1

	if global_position.distance_to(_last_progress_pos) < 0.14:
		_stuck_timer += delta
		if _stuck_timer >= 0.55:
			_stuck_timer = 0.0
			var side: Vector3 = Vector3.UP.cross(dir).normalized() * (1.0 if randf() > 0.5 else -1.0)
			velocity.x += side.x * 2.5
			velocity.z += side.z * 2.5
			_nav_repath_timer = 0.0
			_cover_repath_timer = 0.0
	else:
		_stuck_timer = 0.0
		_last_progress_pos = global_position


func _pick_new_patrol_point() -> void:
	_patrol_wait = randf_range(1.2, 2.8)
	var offset := Vector3(
		randf_range(-patrol_radius, patrol_radius),
		0.0,
		randf_range(-patrol_radius, patrol_radius)
	)
	nav_agent.target_position = _spawn_origin + offset


func _update_animations(delta: float) -> void:
	if _playback == null:
		return
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var target_blend := clampf((horiz_speed - patrol_speed) / maxf(chase_speed - patrol_speed, 0.1), 0.0, 1.0)
	_move_blend = lerpf(_move_blend, target_blend, clampf(8.0 * delta, 0.0, 1.0))
	anim_tree.set("parameters/Move/MoveBS/blend_position", _move_blend)
	var clip_stride: float = lerpf(1.60, 4.80, _move_blend)
	anim_tree.set("parameters/Move/TimeScale/scale", clampf(horiz_speed / maxf(clip_stride, 0.35), 0.45, 1.55))
	if ai_state == AIState.EVADE_ROLL:
		if _requested_anim_state != "Roll":
			_requested_anim_state = "Roll"
			_playback.travel("Roll")
		return
	if _playback.get_current_node() not in ["Punch", "HitChest", "HitHead", "Roll", "GetUpFront", "GetUpBack"]:
		if _is_moving_anim:
			if horiz_speed <= 0.18:
				_is_moving_anim = false
		else:
			if horiz_speed >= 0.35:
				_is_moving_anim = true
		var next_st := "Move" if _is_moving_anim else "Idle"
		if (_in_cover and not _is_peeking) or ai_state == AIState.RESCUE_HEAL:
			next_st = "CrouchMove" if horiz_speed >= 0.28 else "CrouchIdle"
		elif not _is_moving_anim and _aim_weight > 0.5:
			next_st = "AimIdle"
		if _requested_anim_state != next_st:
			_requested_anim_state = next_st
			_playback.travel(next_st)


func _update_label() -> void:
	if status_label != null:
		status_label.visible = false
	if _overhead_root == null:
		return
	if _exploded or ai_state in [AIState.DEAD, AIState.MEATSHIELD_HELD, AIState.MEATSHIELD_SNAP, AIState.TAKEDOWN_VICTIM]:
		_overhead_root.visible = false
		return

	_overhead_root.visible = true
	if ai_state == AIState.RAGDOLL:
		_overhead_root.global_position = ragdoll.get_pelvis_world_position() + Vector3(0.0, 1.05, 0.0)
	elif ai_state == AIState.WRITHING_DOWNED:
		_overhead_root.global_position = global_position + Vector3(0.0, 1.05, 0.0)
	elif ai_state in [AIState.DOWNED_SHOOT, AIState.BEING_CARRIED]:
		_overhead_root.global_position = global_position + Vector3(0.0, 1.32, 0.0)
	else:
		_overhead_root.global_position = global_position + Vector3(0.0, 2.02, 0.0)

	var now_ms: float = float(Time.get_ticks_msec())
	if _hp_tri_sprite != null:
		var hp_r: float = clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
		var tri_col := Color(0.50, 0.85, 1.0, 0.82)
		if not _is_non_combat_standby():
			if hp_r >= 0.5:
				tri_col = Color(1.0, 0.84, 0.16).lerp(Color(0.24, 0.96, 0.42), (hp_r - 0.5) * 2.0)
			else:
				tri_col = Color(1.0, 0.14, 0.14).lerp(Color(1.0, 0.84, 0.16), hp_r * 2.0)
		if enemy_modifier == EnemyModifier.CLOAK and _cloak_reveal_timer <= 0.0:
			tri_col.a = 0.28
		_hp_tri_sprite.modulate = tri_col
		_hp_tri_sprite.position.y = sin(now_ms * 0.005 + float(get_instance_id() % 17)) * 0.035

	if _action_excl_sprite != null:
		if _is_non_combat_standby():
			_action_excl_sprite.visible = false
		else:
			var pulse: float = 0.5 + 0.5 * sin(now_ms * 0.011)
			var glow: float = 1.45 + pulse * 0.85
			if is_takedown_eligible():
				_action_excl_sprite.visible = true
				_action_excl_sprite.modulate = Color(1.0 * glow, 0.14 * glow, 0.14 * glow, 1.0)
				_action_excl_sprite.scale = Vector3.ONE * (1.0 + pulse * 0.22)
			elif is_meatshield_grabbable():
				_action_excl_sprite.visible = true
				_action_excl_sprite.modulate = Color(1.0 * glow, 0.52 * glow, 0.06 * glow, 1.0)
				_action_excl_sprite.scale = Vector3.ONE * (0.95 + pulse * 0.18)
			else:
				_action_excl_sprite.visible = false


func resolve_bone_at_point(world_point: Vector3) -> String:
	return ragdoll.find_closest_skeleton_bone(world_point)


func take_hit(
	damage: float,
	hit_point: Vector3,
	shot_dir: Vector3,
	bone_name: String,
	impulse_strength: float,
	rotational_torque: Vector3,
	hit_tier: int = 2,
	can_dismember: bool = false,
	nonlethal_limb_cripple: bool = false
) -> void:
	var target_bone := bone_name if not bone_name.is_empty() else resolve_bone_at_point(hit_point)
	ragdoll.record_bone_damage(target_bone, damage)

	if _armor_mat != null:
		_armor_mat.albedo_color = Color(1.0, 0.85, 0.85)
		_hit_flash_timer = 0.10

	if _stim_invuln_timer > 0.0:
		SFXManager.play_3d(get_tree(), "shield_hit", hit_point, -6.0, 0.06)
		return
	if enemy_modifier == EnemyModifier.CLOAK:
		_cloak_reveal_timer = 0.65

	if ai_state == AIState.DEAD:
		if _exploded:
			return
		if can_dismember:
			_dismember.try_dismember(target_bone, hit_point, shot_dir, impulse_strength * 0.65, get_tree())
		ragdoll.apply_localized_impulse(hit_point, shot_dir * impulse_strength, target_bone, rotational_torque)
		return

	if ai_state == AIState.MEATSHIELD_HELD:
		var ms_dmg := damage * (2.5 if target_bone == "DEF-head" else 1.0)
		health = maxf(0.0, health - ms_dmg)
		if can_dismember:
			var ms_sev: String = _dismember.try_dismember(target_bone, hit_point, shot_dir, impulse_strength * 0.65, get_tree())
			if ms_sev == "ARM_R":
				weapon.detach_as_physics_prop(velocity * 0.5)
		_flinch_duration = 0.24
		_trigger_procedural_flinch(target_bone, shot_dir, 0.9)
		if health <= 0.0:
			trigger_meatshield_explosion()
		return

	var dmg := damage * (2.5 if target_bone == "DEF-head" else 1.0)
	health = maxf(0.0, health - dmg)
	if nonlethal_limb_cripple and ai_state not in [AIState.DEAD, AIState.WRITHING_DOWNED, AIState.BEING_CARRIED]:
		health = maxf(health, 14.0)

	if is_kamikaze_zombie and health <= 0.0:
		_trigger_kamikaze_detonation()
		return
	if health > 0.0 and health <= max_health * 0.50 and enemy_modifier == EnemyModifier.SHIELD:
		_deploy_shield()

	var severed_region: String = ""
	if can_dismember:
		severed_region = _dismember.try_dismember(target_bone, hit_point, shot_dir, impulse_strength * 0.65, get_tree())
		if severed_region == "HEAD" or (not nonlethal_limb_cripple and _dismember.has_both_legs_severed()):
			health = 0.0
		elif severed_region == "ARM_R":
			weapon.detach_as_physics_prop(velocity * 0.5)

	# Release any rescue carry if hit hard
	if ai_state in [AIState.RESCUE_APPROACH, AIState.RESCUE_CARRY, AIState.RESCUE_HEAL] and (health <= 30.0 or hit_tier >= WeaponComponent.HitTier.HEAVY):
		_abort_rescue()

	if ai_state == AIState.RAGDOLL:
		ragdoll.apply_localized_impulse(hit_point, shot_dir * impulse_strength, target_bone, rotational_torque)
		var rag_plr := get_tree().get_first_node_in_group("player") as Node3D
		var rag_spos: Vector3 = rag_plr.global_position if rag_plr != null else (hit_point - shot_dir * 4.0)
		if not ragdoll.is_dead():
			ragdoll.post_euphoria_message("shot", {
				"body_part": target_bone,
				"hit_point": hit_point,
				"impulse_dir": shot_dir,
				"impulse_mag": impulse_strength,
				"shooter_pos": rag_spos,
				"is_lethal": health <= 0.0,
				"reach_for_wound": true,
				"fling": true,
			})
		if health <= 0.0:
			ai_state = AIState.DEAD
			weapon.update_laser_sight(false, Vector3.ZERO)
			add_to_group("dead_bodies")
			if _squad != null and is_instance_valid(_squad):
				_squad.unregister_enemy(self)
			ragdoll.ragdoll_mode = SoftRagdollController.RagdollMode.DEAD
			BloodVFX.spawn_death_blood_pool(get_tree(), global_position + Vector3(0.0, 0.85, 0.0), shot_dir)
			weapon.detach_as_physics_prop(velocity * 0.5)
			_spawn_death_loot()
		elif severed_region in ["LEG_L", "LEG_R"]:
			health = minf(health, 30.0)
			_on_cannot_stand_missing_leg()
		return

	if health <= 0.0:
		weapon.update_laser_sight(false, Vector3.ZERO)
		if target_bone != "DEF-head" and severed_region.is_empty() and impulse_strength < 28.0 and ai_state not in [AIState.RAGDOLL, AIState.DOWNED_SHOOT, AIState.WRITHING_DOWNED, AIState.BEING_CARRIED]:
			set_xray_active(false)
			ai_state = AIState.DEAD
			add_to_group("dead_bodies")
			if _squad != null and is_instance_valid(_squad):
				_squad.unregister_enemy(self)
			if _pose_modifier != null:
				_pose_modifier.active = false
			for hb in _hitboxes:
				hb.monitorable = false
			var kill_plr := get_tree().get_first_node_in_group("player") as Node3D
			var kill_spos: Vector3 = kill_plr.global_position if kill_plr != null else (hit_point - shot_dir * 4.0)
			ragdoll.activate_euphoria_stumble(velocity * 0.65, hit_point, shot_dir, target_bone, impulse_strength * 1.15, true, kill_spos)
			BloodVFX.spawn_death_blood_pool(get_tree(), global_position + Vector3(0.0, 0.85, 0.0), shot_dir)
			weapon.detach_as_physics_prop(velocity * 0.5)
			_spawn_death_loot()
			return
		set_xray_active(false)
		ai_state = AIState.DEAD
		add_to_group("dead_bodies")
		if _squad != null and is_instance_valid(_squad):
			_squad.unregister_enemy(self)
		if _pose_modifier != null:
			_pose_modifier.active = false
		for hb in _hitboxes:
			hb.monitorable = false
		ragdoll.activate_dead_ragdoll(velocity * 0.45)
		BloodVFX.spawn_death_blood_pool(get_tree(), global_position + Vector3(0.0, 0.85, 0.0), shot_dir)
		ragdoll.apply_localized_impulse(
			hit_point,
			shot_dir * (impulse_strength * 1.25) + Vector3(0.0, 2.2, 0.0),
			target_bone,
			rotational_torque * 1.2
		)
		weapon.detach_as_physics_prop(velocity * 0.5)
		_spawn_death_loot()
		return

	detection_level = 1.0
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		last_known_pos = player.global_position
		if _squad != null:
			_squad.report_player_spotted(last_known_pos)

	# Non-lethal takedown: <= 30 HP, leg severed, or Shotgun/Sniper limb cripple -> immobilize on floor
	if (nonlethal_limb_cripple or health <= 30.0 or severed_region in ["LEG_L", "LEG_R"]) and ai_state not in [AIState.WRITHING_DOWNED, AIState.BEING_CARRIED]:
		if nonlethal_limb_cripple:
			limb_immobilized = true
			health = clampf(health, 14.0, 28.0)
			if "arm" in target_bone or "hand" in target_bone:
				weapon.detach_as_physics_prop(velocity * 0.5)
		elif severed_region in ["LEG_L", "LEG_R"]:
			health = minf(health, 30.0)
		_enter_writhing_downed()
		_wound_helper.record_hit(_skeleton, target_bone, hit_point, false)
		return

	if _in_cover:
		_force_flank_cover = true
	ai_state = AIState.CHASE

	var is_leg_shot: bool = target_bone in ["DEF-thigh.L", "DEF-thigh.R", "DEF-shin.L", "DEF-shin.R"]
	if (hit_tier >= WeaponComponent.HitTier.HEAVY or (is_leg_shot and hit_tier >= WeaponComponent.HitTier.MEDIUM)) and _knockdown_cooldown <= 0.0:
		_knockdown_cooldown = 4.5
		ai_state = AIState.RAGDOLL
		if _pose_modifier != null:
			_pose_modifier.active = false
		for hb in _hitboxes:
			hb.monitorable = false
		var st_spos: Vector3 = player.global_position if player != null else (hit_point - shot_dir * 4.0)
		ragdoll.activate_euphoria_stumble(velocity * 0.55, hit_point, shot_dir, target_bone, minf(impulse_strength * 0.72, 14.0), false, st_spos)
	else:
		var effective_tier: int = WeaponComponent.HitTier.MEDIUM if hit_tier >= WeaponComponent.HitTier.HEAVY else hit_tier
		var horiz_shot := Vector3(shot_dir.x, 0.0, shot_dir.z)
		if horiz_shot.length_squared() > 0.001:
			horiz_shot = horiz_shot.normalized()
		if effective_tier == WeaponComponent.HitTier.MEDIUM:
			velocity += horiz_shot * 5.2
			_stumble_timer = 0.65
			_flinch_duration = 0.55
			_trigger_procedural_flinch(target_bone, shot_dir, 1.55)
		else:
			velocity += horiz_shot * 1.5
			_flinch_duration = 0.32
			_trigger_procedural_flinch(target_bone, shot_dir, 0.85)
		_wound_helper.record_hit(_skeleton, target_bone, hit_point, _aim_weight > 0.25)
		if _pose_modifier != null:
			_pose_modifier.active = true
		if _playback != null:
			var hit_st := "HitHead" if target_bone == "DEF-head" else "HitChest"
			_requested_anim_state = hit_st
			_playback.travel(hit_st)


func _trigger_procedural_flinch(target_bone: String, shot_dir: Vector3, intensity: float = 1.0) -> void:
	_flinch_deltas.clear()
	var local_dir := (visual_root.global_transform.basis.inverse() * shot_dir).normalized()
	var back_pitch := clampf(-local_dir.z * 0.45 * intensity, -0.75, 0.75)
	var side_yaw := clampf(local_dir.x * 0.55 * intensity, -0.85, 0.85)

	match target_bone:
		"DEF-head":
			_flinch_deltas["DEF-head"] = Vector3(back_pitch * 1.1, side_yaw * 0.6, 0.0)
			_flinch_deltas["DEF-neck"] = Vector3(back_pitch * 0.6, side_yaw * 0.3, 0.0)
			_flinch_deltas["DEF-spine.003"] = Vector3(back_pitch * 0.3, 0.0, 0.0)
		"DEF-upper_arm.L", "DEF-forearm.L":
			_flinch_deltas["DEF-upper_arm.L"] = Vector3(-0.65 * intensity, -0.35 * intensity, -0.30 * intensity)
			_flinch_deltas["DEF-forearm.L"] = Vector3(-0.35 * intensity, 0.0, 0.0)
			_flinch_deltas["DEF-spine.003"] = Vector3(back_pitch * 0.35, -0.42 * intensity, 0.0)
		"DEF-upper_arm.R", "DEF-forearm.R":
			_flinch_deltas["DEF-upper_arm.R"] = Vector3(-0.65 * intensity, 0.35 * intensity, 0.30 * intensity)
			_flinch_deltas["DEF-forearm.R"] = Vector3(-0.35 * intensity, 0.0, 0.0)
			_flinch_deltas["DEF-spine.003"] = Vector3(back_pitch * 0.35, 0.42 * intensity, 0.0)
		"DEF-thigh.L", "DEF-shin.L":
			_flinch_deltas["DEF-thigh.L"] = Vector3(0.45 * intensity, 0.0, 0.12 * intensity)
			_flinch_deltas["DEF-shin.L"] = Vector3(0.40 * intensity, 0.0, 0.0)
			_flinch_deltas["DEF-spine.001"] = Vector3(0.18 * intensity, -0.15 * intensity, -0.12 * intensity)
			_stumble_timer = 0.65
		"DEF-thigh.R", "DEF-shin.R":
			_flinch_deltas["DEF-thigh.R"] = Vector3(0.45 * intensity, 0.0, -0.12 * intensity)
			_flinch_deltas["DEF-shin.R"] = Vector3(0.40 * intensity, 0.0, 0.0)
			_flinch_deltas["DEF-spine.001"] = Vector3(0.18 * intensity, 0.15 * intensity, 0.12 * intensity)
			_stumble_timer = 0.65
		_:
			_flinch_deltas["DEF-spine.003"] = Vector3(back_pitch * 0.75, side_yaw * 0.4, 0.0)
			_flinch_deltas["DEF-spine.002"] = Vector3(back_pitch * 0.45, 0.0, 0.0)

	_flinch_timer = _flinch_duration
	if _pose_modifier != null:
		_pose_modifier.active = true


func _update_detection(delta: float, player: Node3D) -> void:
	if player == null:
		detection_level = move_toward(detection_level, 0.0, 0.18 * delta)
		_search_timer = maxf(0.0, _search_timer - delta)
		return

	var p_pos: Vector3 = player.global_position
	var stance_range: float = maxf(detection_range, fire_range)
	var target_h: float = 1.15
	if player is PlayerController:
		var pc := player as PlayerController
		if pc.state in [PlayerController.State.COVER, PlayerController.State.PRONE_CRAWL, PlayerController.State.DIVE_GROUNDED]:
			stance_range *= 0.45
			target_h = 0.60
		elif pc.is_crouching or pc.state in [PlayerController.State.CROUCH, PlayerController.State.SLIDE, PlayerController.State.ROLL]:
			stance_range *= 0.68
			target_h = 0.72

	var eye_pos: Vector3 = global_position + Vector3(0.0, 1.55, 0.0)
	var target_pt: Vector3 = p_pos + Vector3(0.0, target_h, 0.0)
	var to_p: Vector3 = target_pt - eye_pos
	var dist: float = to_p.length()

	var can_see: bool = false
	if dist <= stance_range:
		var fwd: Vector3 = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y)).normalized()
		var flat_dir: Vector3 = Vector3(to_p.x, 0.0, to_p.z).normalized()
		var in_fov: bool = (dist <= 3.2) or (fwd.dot(flat_dir) >= cos(deg_to_rad(62.0)))
		if in_fov:
			var space := get_world_3d().direct_space_state
			if space != null:
				var q := PhysicsRayQueryParameters3D.create(eye_pos, target_pt, 1)
				q.exclude = [get_rid()]
				if space.intersect_ray(q).is_empty():
					can_see = true

	if can_see:
		_los_lost_timer = 0.0
		last_known_pos = p_pos
		var rate: float = 0.85 if dist < 9.0 else 0.48
		detection_level = minf(1.0, detection_level + rate * delta)
		if detection_level >= 1.0:
			_search_timer = 0.0
			if _squad != null:
				_squad.report_player_spotted(p_pos)
	else:
		_los_lost_timer += delta
		if detection_level >= 1.0:
			if _los_lost_timer > 1.2:
				detection_level = 0.72
				_search_timer = 5.0
		elif _search_timer > 0.0:
			_search_timer = maxf(0.0, _search_timer - delta)
			detection_level = move_toward(detection_level, 0.25, 0.14 * delta)
		else:
			detection_level = move_toward(detection_level, 0.0, 0.22 * delta)


func hear_noise(noise_pos: Vector3, _radius: float) -> void:
	if ai_state in [AIState.DEAD, AIState.RAGDOLL, AIState.DOWNED_SHOOT, AIState.WRITHING_DOWNED, AIState.BEING_CARRIED, AIState.RESCUE_CARRY, AIState.RESCUE_HEAL]:
		return
	last_known_pos = noise_pos
	detection_level = maxf(detection_level, 0.65)
	if detection_level < 1.0:
		_search_timer = maxf(_search_timer, 5.0)
	var to_n: Vector3 = noise_pos - global_position
	to_n.y = 0.0
	if to_n.length_squared() > 0.04:
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(to_n.x, to_n.z), 0.35)


func _process_searching(delta: float) -> void:
	if NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) == 0:
		return
	nav_agent.target_position = last_known_pos
	if nav_agent.is_navigation_finished() or global_position.distance_to(last_known_pos) < 1.6:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		visual_root.rotation.y = wrapf(visual_root.rotation.y + sin(_search_timer * 2.2) * 1.1 * delta, -PI, PI)
	else:
		_steer_toward_next_path(delta, patrol_speed * 1.25)


func _enter_writhing_downed() -> void:
	ai_state = AIState.WRITHING_DOWNED
	_in_cover = false
	_is_peeking = false
	_writhe_phase = 0.0
	_writhe_shoot_timer = 2.4
	velocity = Vector3.ZERO
	weapon.update_laser_sight(false, Vector3.ZERO)
	character_model.position.y = -0.76
	if _pose_modifier != null:
		_pose_modifier.active = true


func _process_writhing_downed(delta: float, player: Node3D, player_alive: bool) -> void:
	_writhe_phase += delta * 3.8
	_wound_helper.tick(delta, false)
	_model_y_offset = lerpf(_model_y_offset, -0.76, 1.0 - exp(-10.0 * delta))
	character_model.position.y = _model_y_offset
	if not can_stand_up():
		health = maxf(0.0, health - 3.5 * delta)
		if health <= 0.0:
			ai_state = AIState.DEAD
			weapon.update_laser_sight(false, Vector3.ZERO)
			add_to_group("dead_bodies")
			if _squad != null and is_instance_valid(_squad):
				_squad.unregister_enemy(self)
			if _pose_modifier != null:
				_pose_modifier.active = false
			for hb in _hitboxes:
				hb.monitorable = false
			ragdoll.activate_dead_ragdoll(velocity * 0.25)
			weapon.detach_as_physics_prop(velocity * 0.3)
			_spawn_death_loot()
			_update_label()
			return
	velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()

	_aim_weight = move_toward(_aim_weight, 0.0, delta * 4.0)
	_writhe_shoot_timer -= delta
	if _writhe_shoot_timer <= 0.0:
		_writhe_shoot_timer = randf_range(2.8, 3.8)
		if player_alive and player != null and not _dismember.is_region_severed("ARM_R") and global_position.distance_to(player.global_position) < 16.0:
			var target_pt: Vector3 = player.global_position + Vector3(0.0, 1.0, 0.0)
			var space := get_world_3d().direct_space_state
			if space != null:
				var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.45, 0.0), target_pt, 1)
				q.exclude = [get_rid()]
				if space.intersect_ray(q).is_empty():
					_aim_target_point = target_pt
					_aim_weight = 0.92
					var acc_wr: float = _get_dynamic_accuracy_factor()
					var wr_pt: Vector3 = _apply_dynamic_aim_offset(target_pt, acc_wr)
					var wr_spread: float = 0.09 * (1.0 if acc_wr >= 0.99 else 2.15)
					if weapon.fire_at_target(wr_pt, wr_spread, 1 | 2 | 16):
						_recoil_kick = 0.70


func _get_dynamic_accuracy_factor() -> float:
	var lm := get_tree().get_first_node_in_group("level_manager")
	if lm != null and lm.has_method("get_ai_accuracy_factor"):
		return float(lm.get_ai_accuracy_factor())
	return 1.0


func _apply_dynamic_aim_offset(base_target: Vector3, acc_factor: float) -> Vector3:
	if acc_factor >= 0.99 or randf() <= acc_factor:
		return base_target
	var to_t: Vector3 = base_target - global_position
	to_t.y = 0.0
	var fwd: Vector3 = to_t.normalized() if to_t.length_squared() > 0.001 else Vector3.FORWARD
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
	var side_sign: float = -1.0 if randf() < 0.5 else 1.0
	return base_target + right * (side_sign * randf_range(0.85, 1.55)) + Vector3(0.0, randf_range(-0.15, 0.55), 0.0)

	if _pose_modifier != null:
		_pose_modifier.active = true
	_update_label()


static func _get_xray_shader() -> Shader:
	if _xray_shader != null:
		return _xray_shader
	_xray_shader = Shader.new()
	_xray_shader.code = """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_back, blend_add;
void fragment() {
	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.35);
	float pulse = 0.80 + 0.20 * sin(TIME * 7.5);
	ALBEDO = mix(vec3(1.0, 0.22, 0.08), vec3(1.0, 0.72, 0.18), fres) * (0.95 + fres * 1.45) * pulse;
	ALPHA = clamp(0.28 + fres * 0.68, 0.0, 0.96);
}
"""
	return _xray_shader


func set_xray_active(enabled: bool) -> void:
	var want: bool = enabled and ai_state != AIState.DEAD and _mesh != null
	if want == _xray_active:
		return
	_xray_active = want
	if _mesh == null:
		return
	if want:
		if _xray_mat == null:
			_xray_mat = ShaderMaterial.new()
			_xray_mat.shader = _get_xray_shader()
		_mesh.material_overlay = _xray_mat
	else:
		_mesh.material_overlay = null


func set_smoke_silhouette_active(enabled: bool) -> void:
	if _mesh == null or _xray_active:
		return
	var want: bool = enabled and ai_state != AIState.DEAD
	if want:
		if _smoke_sil_mat == null:
			_smoke_sil_mat = NightclubArenaBuilder.get_smoke_silhouette_overlay_material(Color(1.0, 0.42, 0.34, 0.24))
		if _mesh.material_overlay == null:
			_mesh.material_overlay = _smoke_sil_mat
	elif _mesh.material_overlay != _xray_mat:
		_mesh.material_overlay = null


func _snap_to_floor_safe() -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.55, 0.0), global_position + Vector3(0.0, -3.5, 0.0), 1)
		q.exclude = [get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			global_position.y = (hit["position"] as Vector3).y + 0.02
			return
	global_position.y = maxf(global_position.y, 0.02)


func _process_being_carried(delta: float) -> void:
	_writhe_phase += delta * 2.0
	character_model.position.y = -0.76
	velocity = Vector3.ZERO
	var rescuer_valid: bool = (
		rescuer != null
		and is_instance_valid(rescuer)
		and rescuer is EnemyAI
		and (rescuer as EnemyAI).ai_state in [AIState.RESCUE_APPROACH, AIState.RESCUE_CARRY, AIState.RESCUE_HEAL]
	)
	if not rescuer_valid:
		rescuer = null
		collision_layer = 4
		collision_mask = 1
		for hb in _hitboxes:
			hb.monitorable = true
		_snap_to_floor_safe()
		ai_state = AIState.WRITHING_DOWNED
	if _pose_modifier != null:
		_pose_modifier.active = true
	_update_label()


func assign_rescue_target(downed: EnemyAI) -> void:
	if downed == null or downed == self or _rescue_target != null:
		return
	_rescue_target = downed
	downed.rescuer = self
	ai_state = AIState.RESCUE_APPROACH
	_rescue_carry_timer = 0.0
	_rescue_heal_timer = 0.0
	if enemy_modifier == EnemyModifier.SHIELD:
		_deploy_shield()


func _process_rescue_states(delta: float) -> void:
	if _rescue_target == null or not is_instance_valid(_rescue_target) or _rescue_target.ai_state in [AIState.DEAD, AIState.RAGDOLL]:
		_abort_rescue()
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and is_instance_valid(player):
		var p_alive: bool = not (player is PlayerController and (player as PlayerController).state == PlayerController.State.DEAD)
		if p_alive and (global_position.distance_to(player.global_position) < RESCUE_PLAYER_ABORT_DIST or _rescue_target.global_position.distance_to(player.global_position) < RESCUE_PLAYER_ABORT_DIST):
			_rescue_target.rescue_blocked_timer = 4.0
			detection_level = 1.0
			_abort_rescue()
			return

	if ai_state == AIState.RESCUE_APPROACH:
		if NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) == 0:
			return
		nav_agent.target_position = _rescue_target.global_position
		if global_position.distance_to(_rescue_target.global_position) <= 1.55:
			ai_state = AIState.RESCUE_CARRY
			_rescue_target.ai_state = AIState.BEING_CARRIED
			_rescue_carry_timer = 0.0
			_rescue_cover_pos = _pick_rescue_cover_spot()
		else:
			_steer_toward_next_path(delta, chase_speed * 1.1)
	elif ai_state == AIState.RESCUE_CARRY:
		_rescue_carry_timer += delta
		var back_dir: Vector3 = -Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y)).normalized()
		var carry_pt: Vector3 = global_position + back_dir * 0.55 + Vector3(0.0, 0.35, 0.0)
		_rescue_target.global_position = _rescue_target.global_position.lerp(carry_pt, 1.0 - exp(-14.0 * delta))
		if NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) != 0:
			nav_agent.target_position = _rescue_cover_pos
		if global_position.distance_to(_rescue_cover_pos) <= 1.25 or _rescue_carry_timer >= 5.0:
			ai_state = AIState.RESCUE_HEAL
			_rescue_heal_timer = 3.0
			velocity.x = 0.0
			velocity.z = 0.0
			_rescue_target.global_position = global_position + Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y)) * 0.85
			_rescue_target.global_position.y = global_position.y
		else:
			_steer_toward_next_path(delta, 2.6)
	elif ai_state == AIState.RESCUE_HEAL:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		_rescue_heal_timer -= delta
		if _rescue_heal_timer <= 0.0:
			SFXManager.play_3d(get_tree(), "heal", global_position + Vector3.UP, -2.0, 0.05)
			_rescue_target.revive_from_downed(75.0)
			_rescue_target = null
			ai_state = AIState.CHASE


func _pick_rescue_cover_spot() -> Vector3:
	var spots: Array[Node] = get_tree().get_nodes_in_group("cover_spots")
	var best_pos: Vector3 = global_position
	var best_d2: float = INF
	for node in spots:
		if node is Node3D:
			var p: Vector3 = (node as Node3D).global_position
			var d2: float = p.distance_squared_to(global_position)
			if d2 < best_d2:
				best_d2 = d2
				best_pos = p
	return best_pos


func _abort_rescue() -> void:
	if _rescue_target != null and is_instance_valid(_rescue_target):
		if _rescue_target.ai_state == AIState.BEING_CARRIED:
			_rescue_target.ai_state = AIState.WRITHING_DOWNED
			_rescue_target.collision_layer = 4
			_rescue_target.collision_mask = 1
			for hb in _rescue_target._hitboxes:
				hb.monitorable = true
			_rescue_target._snap_to_floor_safe()
		_rescue_target.rescuer = null
	_rescue_target = null
	if ai_state in [AIState.RESCUE_APPROACH, AIState.RESCUE_CARRY, AIState.RESCUE_HEAL]:
		ai_state = AIState.CHASE


func revive_from_downed(new_hp: float = 75.0) -> void:
	if not can_stand_up():
		rescuer = null
		_enter_writhing_downed()
		return
	health = clampf(new_hp, 40.0, max_health)
	rescuer = null
	_model_y_offset = 0.0
	character_model.position.y = 0.0
	_wound_helper.clear()
	detection_level = 1.0
	ai_state = AIState.CHASE


func is_meatshield_grabbable() -> bool:
	if _exploded or health <= 0.0 or _is_thrown_projectile:
		return false
	if ai_state in [AIState.DEAD, AIState.MEATSHIELD_HELD, AIState.MEATSHIELD_SNAP, AIState.BEING_CARRIED, AIState.TAKEDOWN_VICTIM]:
		return false
	if ai_state in [AIState.WRITHING_DOWNED, AIState.DOWNED_SHOOT] or ai_state == AIState.RAGDOLL:
		return true
	return health <= 80.0


func disarm_to_melee(push_dir: Vector3) -> bool:
	if is_melee_archetype() or ai_state in [AIState.DEAD, AIState.TAKEDOWN_VICTIM, AIState.MEATSHIELD_HELD, AIState.MEATSHIELD_SNAP]:
		return false
	var dir_n: Vector3 = push_dir.normalized() if push_dir.length_squared() > 0.01 else Vector3.FORWARD
	weapon.detach_as_physics_prop(dir_n * 4.2 + Vector3(0.0, 2.4, 0.0))
	weapon._is_detached = false
	weapon.set_tier(WeaponComponent.WeaponSlot.UNARMED)
	weapon.update_laser_sight(false, Vector3.ZERO)
	weapon_archetype = SquadCoordinator.WeaponArchetype.UNARMED_BRAWLER
	archetype_label = "DISARMED"
	_stumble_timer = 0.55
	SFXManager.play_3d(get_tree(), "pickup_weapon", global_position + Vector3.UP * 1.1, -1.0, 0.06)
	return true


func enter_knocked_down_nonlethal(push_dir: Vector3) -> void:
	if ai_state in [AIState.DEAD, AIState.TAKEDOWN_VICTIM, AIState.MEATSHIELD_HELD, AIState.MEATSHIELD_SNAP]:
		return
	disarm_to_melee(push_dir)
	health = maxf(health, 18.0)
	var flat: Vector3 = Vector3(push_dir.x, 0.0, push_dir.z).normalized() if push_dir.length_squared() > 0.01 else Vector3.FORWARD
	velocity = flat * 4.5
	_enter_writhing_downed()
	_snap_to_floor_safe()


func enter_meatshield(holder: Node3D) -> void:
	_abort_rescue()
	if rescuer != null and is_instance_valid(rescuer) and rescuer is EnemyAI:
		(rescuer as EnemyAI)._abort_rescue()
	rescuer = null
	if _squad != null:
		_squad.release_cover_spot(self)
	if ragdoll.is_active():
		ragdoll.force_reset_from_ragdoll()
	_in_cover = false
	_is_peeking = false
	collision_layer = 0
	collision_mask = 0
	for hb in _hitboxes:
		hb.monitorable = true
		if hb.get_child_count() > 0:
			var col: Node = hb.get_child(0)
			if col is CollisionShape3D:
				(col as CollisionShape3D).scale = Vector3(1.35, 1.35, 1.35)
	if _meatshield_area != null:
		_meatshield_area.monitorable = true
	ai_state = AIState.MEATSHIELD_HELD
	meatshield_holder = holder
	_choke_progress = 0.0
	_struggle_phase = 0.0
	_is_choking_now = false
	_model_y_offset = 0.0
	character_model.position.y = 0.0
	velocity = Vector3.ZERO
	weapon.update_laser_sight(false, Vector3.ZERO)
	if _pose_modifier != null:
		_pose_modifier.active = true
	if _playback != null:
		_requested_anim_state = "Idle"
		_playback.travel("Idle")


func update_meatshield_pose(delta: float, target_pos: Vector3, target_yaw: float, holder_speed: float, choking: bool) -> bool:
	if ai_state != AIState.MEATSHIELD_HELD:
		return false
	global_position = global_position.lerp(target_pos, 1.0 - exp(-22.0 * delta))
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, 1.0 - exp(-18.0 * delta))
	_is_choking_now = choking
	_struggle_phase += delta * (11.0 if choking else 5.5)
	if _playback != null:
		anim_tree.set("parameters/Move/MoveBS/blend_position", 0.0)
		anim_tree.set("parameters/Move/TimeScale/scale", clampf(holder_speed / maxf(patrol_speed, 0.4), 0.5, 1.2))
		var target_st: String = "Move" if holder_speed > 0.30 else "Idle"
		if _requested_anim_state != target_st:
			_requested_anim_state = target_st
			_playback.travel(target_st)
	if choking and health > 0.0:
		_choke_progress = minf(1.0, _choke_progress + delta / 1.35)
		if _choke_progress >= 1.0:
			return true
	return false


func _restore_meatshield_hitboxes() -> void:
	if _meatshield_area != null:
		_meatshield_area.monitorable = false
	for hb in _hitboxes:
		hb.monitorable = false
		if hb.get_child_count() > 0:
			var col: Node = hb.get_child(0)
			if col is CollisionShape3D:
				var base_s: Vector3 = _hitbox_base_scales.get(hb, Vector3.ONE)
				(col as CollisionShape3D).scale = base_s


func release_meatshield_interrupted() -> void:
	meatshield_holder = null
	_is_choking_now = false
	collision_layer = 4
	collision_mask = 1
	_restore_meatshield_hitboxes()
	_snap_to_floor_safe()
	velocity = Vector3.ZERO
	if health <= 0.0:
		ai_state = AIState.DEAD
		weapon.update_laser_sight(false, Vector3.ZERO)
		add_to_group("dead_bodies")
		if _squad != null and is_instance_valid(_squad):
			_squad.unregister_enemy(self)
		if _pose_modifier != null:
			_pose_modifier.active = false
		ragdoll.activate_dead_ragdoll(Vector3(0.0, -0.4, 0.0))
		BloodVFX.spawn_death_blood_pool(get_tree(), global_position + Vector3(0.0, 0.85, 0.0), Vector3.FORWARD)
		weapon.detach_as_physics_prop(Vector3(0.0, 0.4, 0.0))
		_spawn_death_loot()
	elif health <= 30.0 or not can_stand_up():
		for hb in _hitboxes:
			hb.monitorable = true
		ai_state = AIState.WRITHING_DOWNED
	else:
		for hb in _hitboxes:
			hb.monitorable = true
		character_model.position.y = 0.0
		_model_y_offset = 0.0
		ai_state = AIState.CHASE


func release_meatshield_throw(throw_vel: Vector3) -> void:
	meatshield_holder = null
	_is_choking_now = false
	collision_layer = 4
	collision_mask = 1
	if _pose_modifier != null:
		_pose_modifier.active = false
	_is_thrown_projectile = true
	_thrown_timer = 0.85
	if health <= 0.0:
		ai_state = AIState.DEAD
		weapon.update_laser_sight(false, Vector3.ZERO)
		add_to_group("dead_bodies")
		if _squad != null and is_instance_valid(_squad):
			_squad.unregister_enemy(self)
		_restore_meatshield_hitboxes()
		ragdoll.activate_dead_ragdoll(throw_vel)
		BloodVFX.spawn_death_blood_pool(get_tree(), global_position + Vector3(0.0, 0.85, 0.0), throw_vel)
		ragdoll.apply_localized_impulse(global_position + Vector3(0.0, 1.0, 0.0), throw_vel * 0.65, "DEF-spine.003", Vector3(2.5, 1.0, 0.0))
		weapon.detach_as_physics_prop(throw_vel * 0.4)
		_spawn_death_loot()
	else:
		ai_state = AIState.RAGDOLL
		_restore_meatshield_hitboxes()
		ragdoll.activate_downed_ragdoll(throw_vel, 1.0)
		ragdoll.apply_localized_impulse(global_position + Vector3(0.0, 1.0, 0.0), throw_vel * 0.55, "DEF-spine.003", Vector3(2.0, 0.8, 0.0))


func release_meatshield_choked_out() -> void:
	meatshield_holder = null
	_is_choking_now = false
	health = 0.0
	ai_state = AIState.DEAD
	collision_layer = 4
	collision_mask = 1
	weapon.update_laser_sight(false, Vector3.ZERO)
	add_to_group("dead_bodies")
	if _squad != null and is_instance_valid(_squad):
		_squad.unregister_enemy(self)
	if _pose_modifier != null:
		_pose_modifier.active = false
	_restore_meatshield_hitboxes()
	var fwd: Vector3 = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y)).normalized()
	ragdoll.activate_dead_ragdoll(fwd * 1.4 + Vector3(0.0, -0.4, 0.0))
	BloodVFX.spawn_death_blood_pool(get_tree(), global_position + Vector3(0.0, 0.85, 0.0), fwd)
	SFXManager.play_2d(get_tree(), "player_killshot", -1.5, 0.03)
	weapon.detach_as_physics_prop(fwd * 0.8)
	_spawn_death_loot()


func start_meatshield_neck_snap() -> void:
	if ai_state != AIState.MEATSHIELD_HELD:
		return
	ai_state = AIState.MEATSHIELD_SNAP
	_neck_snap_anim_t = 0.0
	_is_choking_now = false
	if _pose_modifier != null:
		_pose_modifier.active = true


func update_neck_snap_pose(t: float) -> void:
	_neck_snap_anim_t = clampf(t, 0.0, 1.0)


func finish_meatshield_neck_snap() -> void:
	meatshield_holder = null
	_is_choking_now = false
	health = 0.0
	ai_state = AIState.DEAD
	collision_layer = 4
	collision_mask = 1
	weapon.update_laser_sight(false, Vector3.ZERO)
	add_to_group("dead_bodies")
	if _squad != null and is_instance_valid(_squad):
		_squad.unregister_enemy(self)
	if _pose_modifier != null:
		_pose_modifier.active = false
	_restore_meatshield_hitboxes()
	var fwd: Vector3 = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y)).normalized()
	ragdoll.activate_dead_ragdoll(fwd * 1.2 + Vector3(0.0, -0.5, 0.0))
	BloodVFX.spawn_death_blood_pool(get_tree(), global_position + Vector3(0.0, 0.85, 0.0), fwd)
	SFXManager.play_2d(get_tree(), "player_killshot", -1.5, 0.03)
	ragdoll.apply_localized_impulse(global_position + Vector3(0.0, 1.5, 0.0), fwd * 1.5, "DEF-head", Vector3(0.0, 8.0, 4.0))
	weapon.detach_as_physics_prop(fwd * 0.7)
	_spawn_death_loot()


func force_kill_out_of_bounds() -> void:
	if ai_state == AIState.DEAD:
		return
	health = 0.0
	_exploded = true
	_loot_spawned = true
	ai_state = AIState.DEAD
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	if _shield_node != null and is_instance_valid(_shield_node):
		_shield_node.visible = false
		_shield_node.collision_layer = 0
		_shield_node.monitorable = false
	if _necro_beam != null and is_instance_valid(_necro_beam):
		_necro_beam.visible = false
	weapon.update_laser_sight(false, Vector3.ZERO)
	add_to_group("dead_bodies")
	if _squad != null and is_instance_valid(_squad):
		_squad.unregister_enemy(self)
	if _pose_modifier != null:
		_pose_modifier.active = false
	_restore_meatshield_hitboxes()
	if ragdoll.is_active():
		ragdoll.force_reset_from_ragdoll()
	if _mesh != null:
		_mesh.visible = false
	if status_label != null:
		status_label.visible = false
	if _overhead_root != null:
		_overhead_root.visible = false


func trigger_meatshield_explosion() -> void:
	if _exploded or ai_state == AIState.TAKEDOWN_VICTIM:
		return
	_exploded = true
	var holder_ref: Node3D = meatshield_holder
	meatshield_holder = null
	_is_choking_now = false
	health = 0.0
	ai_state = AIState.DEAD
	collision_layer = 0
	collision_mask = 0
	weapon.update_laser_sight(false, Vector3.ZERO)
	add_to_group("dead_bodies")
	if _squad != null and is_instance_valid(_squad):
		_squad.unregister_enemy(self)
	if _pose_modifier != null:
		_pose_modifier.active = false
	_restore_meatshield_hitboxes()
	if status_label != null:
		status_label.visible = false
	if _overhead_root != null:
		_overhead_root.visible = false
	var exp_pos: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
	_dismember.explode_into_gibs(exp_pos, _mesh, get_tree())
	weapon.detach_as_physics_prop(Vector3(randf_range(-3.0, 3.0), 4.5, randf_range(-3.0, 3.0)))
	_spawn_death_loot()
	if holder_ref != null and is_instance_valid(holder_ref) and holder_ref.has_method("on_meatshield_exploded"):
		holder_ref.on_meatshield_exploded(exp_pos)


func is_takedown_eligible() -> bool:
	if _exploded or health <= 0.0 or _is_thrown_projectile:
		return false
	if ai_state in [AIState.DEAD, AIState.MEATSHIELD_HELD, AIState.MEATSHIELD_SNAP, AIState.TAKEDOWN_VICTIM, AIState.BEING_CARRIED]:
		return false
	if ai_state in [AIState.WRITHING_DOWNED, AIState.DOWNED_SHOOT] or ai_state == AIState.RAGDOLL:
		return true
	return health <= 55.0 or health <= max_health * 0.50


func start_takedown_victim(attacker: Node3D, weapon_slot: int) -> void:
	_abort_rescue()
	if ragdoll.is_active():
		ragdoll.force_reset_from_ragdoll()
	_takedown_attacker = attacker
	_takedown_weapon_slot = weapon_slot
	_takedown_t = 0.0
	ai_state = AIState.TAKEDOWN_VICTIM
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	weapon.update_laser_sight(false, Vector3.ZERO)
	for hb in _hitboxes:
		hb.monitorable = false
	if _meatshield_area != null:
		_meatshield_area.monitorable = false
	if _pose_modifier != null:
		_pose_modifier.active = true
	if _playback != null:
		_playback.travel("Idle")
		_requested_anim_state = "Idle"


func update_takedown_victim(t: float, target_pos: Vector3, face_yaw: float) -> void:
	_takedown_t = clampf(t, 0.0, 1.0)
	global_position = global_position.lerp(target_pos, 0.35)
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, face_yaw, 0.35)


func _td_ss(t: float, a: float, b: float) -> float:
	var x: float = clampf((t - a) / maxf(b - a, 0.001), 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _td_bell(t: float, c: float, w: float) -> float:
	var d: float = absf(t - c) / maxf(w, 0.001)
	if d >= 1.0:
		return 0.0
	var s: float = 1.0 - d * d
	return s * s


func _apply_takedown_victim_pose(skel: Skeleton3D) -> void:
	var t: float = _takedown_t
	match _takedown_weapon_slot:
		WeaponComponent.WeaponSlot.PISTOL:
			var shove_snap: float = _td_bell(t, 0.15, 0.15)
			var drop_w: float = _td_ss(t, 0.14, 0.38)
			var plead_w: float = _td_ss(t, 0.28, 0.48)
			var recoil_w: float = _td_ss(t, 0.52, 0.66)
			character_model.position.y = lerpf(0.0, -0.44, drop_w)
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-72.0) * drop_w, 0.0, deg_to_rad(10.0)), 0.92)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(-72.0) * drop_w, 0.0, deg_to_rad(-10.0)), 0.92)
			_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(118.0) * drop_w, 0.0, 0.0), 0.92)
			_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(118.0) * drop_w, 0.0, 0.0), 0.92)
			_blend_bone_from_rest(skel, "DEF-spine.001", Vector3(deg_to_rad(16.0 * drop_w - 24.0 * shove_snap - 28.0 * recoil_w), 0.0, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(10.0 * drop_w - 22.0 * shove_snap - 26.0 * recoil_w), 0.0, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(-28.0 * plead_w - 28.0 * recoil_w), 0.0, 0.0), 0.92)
			var tremble: float = sin(t * 46.0) * 0.06 * plead_w
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-74.0) * plead_w + tremble, deg_to_rad(24.0), deg_to_rad(-26.0)), 0.88)
			_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(-78.0) * plead_w, 0.0, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-70.0) * plead_w - tremble, deg_to_rad(-24.0), deg_to_rad(26.0)), 0.88)
			_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-74.0) * plead_w, 0.0, 0.0), 0.88)
		WeaponComponent.WeaponSlot.SMG:
			var fold_w: float = _td_bell(t, 0.18, 0.18)
			var stag_w: float = _td_ss(t, 0.20, 0.36)
			var jerk: float = maxf(0.0, sin(maxf(t - 0.25, 0.0) * 38.0)) * 0.24 * stag_w
			character_model.position.y = lerpf(0.0, -0.14, maxf(fold_w * 0.8, stag_w))
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-32.0) * stag_w, 0.0, deg_to_rad(8.0)), 0.85)
			_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(42.0) * stag_w, 0.0, 0.0), 0.85)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(38.0) * fold_w - jerk * 1.1, jerk * 0.5, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(24.0) * fold_w - jerk * 1.8, 0.0, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-44.0) * maxf(fold_w, stag_w), 0.0, deg_to_rad(-46.0)), 0.85)
			_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-44.0) * maxf(fold_w, stag_w), 0.0, deg_to_rad(46.0)), 0.85)
		WeaponComponent.WeaponSlot.SHOTGUN:
			var stumble_w: float = _td_ss(t, 0.06, 0.34)
			var guard_w: float = _td_ss(t, 0.20, 0.46)
			character_model.position.y = lerpf(0.0, -0.10, stumble_w)
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-24.0) * stumble_w, 0.0, deg_to_rad(8.0)), 0.85)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(22.0) * stumble_w, 0.0, deg_to_rad(-8.0)), 0.85)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(-24.0) * stumble_w, 0.0, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(-24.0) * stumble_w, 0.0, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-68.0) * guard_w, deg_to_rad(24.0), deg_to_rad(-32.0)), 0.88)
			_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(-72.0) * guard_w, 0.0, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-68.0) * guard_w, deg_to_rad(-24.0), deg_to_rad(32.0)), 0.88)
			_blend_bone_from_rest(skel, "DEF-forearm.R", Vector3(deg_to_rad(-72.0) * guard_w, 0.0, 0.0), 0.88)
		WeaponComponent.WeaponSlot.UNARMED:
			var h1: float = _td_bell(t, 0.20, 0.15)
			var h2: float = _td_bell(t, 0.38, 0.15)
			var slam_w: float = _td_ss(t, 0.52, 0.70)
			_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(-28.0) * h1, deg_to_rad(42.0) * h1 - deg_to_rad(44.0) * h2, 0.0), 0.92)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(28.0) * h2 - deg_to_rad(24.0) * slam_w, deg_to_rad(22.0) * h1, 0.0), 0.88)
		WeaponComponent.WeaponSlot.BAT:
			var knee_drop: float = _td_ss(t, 0.14, 0.36)
			character_model.position.y = lerpf(0.0, -0.42, knee_drop)
			_blend_bone_from_rest(skel, "DEF-thigh.L", Vector3(deg_to_rad(-70.0) * knee_drop, 0.0, deg_to_rad(10.0)), 0.90)
			_blend_bone_from_rest(skel, "DEF-thigh.R", Vector3(deg_to_rad(-70.0) * knee_drop, 0.0, deg_to_rad(-10.0)), 0.90)
			_blend_bone_from_rest(skel, "DEF-shin.L", Vector3(deg_to_rad(115.0) * knee_drop, 0.0, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-shin.R", Vector3(deg_to_rad(115.0) * knee_drop, 0.0, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-72.0) * knee_drop, 0.0, deg_to_rad(-26.0)), 0.86)
			_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-72.0) * knee_drop, 0.0, deg_to_rad(26.0)), 0.86)
		WeaponComponent.WeaponSlot.KNIFE:
			var gut_w: float = _td_ss(t, 0.16, 0.36)
			var throat_w: float = _td_ss(t, 0.48, 0.66)
			character_model.position.y = lerpf(0.0, -0.14, gut_w)
			_blend_bone_from_rest(skel, "DEF-spine.002", Vector3(deg_to_rad(26.0) * gut_w - deg_to_rad(32.0) * throat_w, 0.0, 0.0), 0.90)
			_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(-34.0) * throat_w, 0.0, 0.0), 0.92)
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-48.0) * gut_w, 0.0, deg_to_rad(-42.0)), 0.86)
		_:
			var jaw_whip: float = _td_ss(t, 0.08, 0.28)
			character_model.position.y = lerpf(0.0, -0.08, jaw_whip)
			_blend_bone_from_rest(skel, "DEF-neck", Vector3(deg_to_rad(-18.0) * jaw_whip, deg_to_rad(56.0) * jaw_whip, deg_to_rad(24.0) * jaw_whip), 0.92)
			_blend_bone_from_rest(skel, "DEF-head", Vector3(deg_to_rad(-22.0) * jaw_whip, deg_to_rad(62.0) * jaw_whip, 0.0), 0.94)
			_blend_bone_from_rest(skel, "DEF-spine.003", Vector3(deg_to_rad(-18.0) * jaw_whip, deg_to_rad(24.0) * jaw_whip, 0.0), 0.88)
			_blend_bone_from_rest(skel, "DEF-upper_arm.L", Vector3(deg_to_rad(-52.0) * jaw_whip, 0.0, deg_to_rad(-42.0)), 0.85)
			_blend_bone_from_rest(skel, "DEF-forearm.L", Vector3(deg_to_rad(-82.0) * jaw_whip, 0.0, 0.0), 0.85)
			_blend_bone_from_rest(skel, "DEF-upper_arm.R", Vector3(deg_to_rad(-32.0) * jaw_whip, 0.0, deg_to_rad(56.0)), 0.82)


func finish_takedown_death(shot_dir: Vector3, _weapon_slot: int, dismember_head: bool, extra_limb: String = "", launch_speed: float = 5.5) -> void:
	_takedown_attacker = null
	health = 0.0
	ai_state = AIState.DEAD
	collision_layer = 4
	collision_mask = 1
	character_model.position.y = 0.0
	weapon.update_laser_sight(false, Vector3.ZERO)
	add_to_group("dead_bodies")
	if _squad != null and is_instance_valid(_squad):
		_squad.unregister_enemy(self)
	if _pose_modifier != null:
		_pose_modifier.active = false
	_restore_meatshield_hitboxes()

	var dir_n: Vector3 = shot_dir.normalized() if shot_dir.length_squared() > 0.001 else Vector3.FORWARD
	var head_pos: Vector3 = global_position + Vector3(0.0, 1.48, 0.0)
	if _skeleton != null:
		var h_idx: int = _skeleton.find_bone("DEF-head")
		if h_idx != -1:
			head_pos = (_skeleton.global_transform * _skeleton.get_bone_global_pose(h_idx)).origin

	if dismember_head:
		_dismember.try_dismember("DEF-head", head_pos, dir_n, 9.5, get_tree())
		BloodVFX.spawn_gore_explosion(get_tree(), head_pos, _base_armor_color)
	if not extra_limb.is_empty():
		_dismember.try_dismember(extra_limb, global_position + Vector3(0.0, 1.08, 0.0), dir_n, 8.5, get_tree())

	BloodVFX.spawn_death_blood_pool(get_tree(), global_position + Vector3(0.0, 0.90, 0.0), dir_n)
	SFXManager.play_2d(get_tree(), "player_killshot", -1.5, 0.03)
	var launch_vel: Vector3 = dir_n * launch_speed + Vector3(0.0, 1.8, 0.0)
	ragdoll.activate_dead_ragdoll(launch_vel * 0.45)
	ragdoll.apply_localized_impulse(head_pos, dir_n * launch_speed + Vector3(0.0, 1.6, 0.0), "DEF-spine.003", Vector3(2.2, 0.8, 0.0))
	weapon.detach_as_physics_prop(dir_n * 2.2)
	_spawn_death_loot()
