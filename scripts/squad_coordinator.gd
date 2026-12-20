class_name SquadCoordinator
extends Node
## Shared tactical blackboard & role coordinator (SUPPRESS / FLANK / RUSH),
## weapon archetype assignment, stealth/noise alerts, and buddy rescue coordination.

enum SquadRole {
	SUPPRESS,
	FLANK,
	RUSH,
}

enum WeaponArchetype {
	PISTOL_SCOUT,
	SMG_ASSAULT,
	SHOTGUN_BREACHER,
	SNIPER_MARKSMAN,
	UNARMED_BRAWLER,
	BAT_BRUISER,
	KNIFE_STALKER,
}

var squad_members: Array[Node] = []
var player_last_known_pos: Vector3 = Vector3.ZERO
var player_is_downed: bool = false
var player_health_ratio: float = 1.0
var player_aim_origin: Vector3 = Vector3.ZERO
var player_aim_dir: Vector3 = Vector3.FORWARD
var player_is_firing: bool = false

const WEIGHTED_POOL: Array[int] = [
	WeaponArchetype.PISTOL_SCOUT,
	WeaponArchetype.SMG_ASSAULT,
	WeaponArchetype.PISTOL_SCOUT,
	WeaponArchetype.SHOTGUN_BREACHER,
	WeaponArchetype.SMG_ASSAULT,
	WeaponArchetype.PISTOL_SCOUT,
	WeaponArchetype.SNIPER_MARKSMAN,
	WeaponArchetype.SMG_ASSAULT,
	WeaponArchetype.SHOTGUN_BREACHER,
	WeaponArchetype.PISTOL_SCOUT,
	WeaponArchetype.SMG_ASSAULT,
	WeaponArchetype.BAT_BRUISER,
	WeaponArchetype.PISTOL_SCOUT,
	WeaponArchetype.SMG_ASSAULT,
	WeaponArchetype.SHOTGUN_BREACHER,
	WeaponArchetype.PISTOL_SCOUT,
	WeaponArchetype.SNIPER_MARKSMAN,
	WeaponArchetype.SMG_ASSAULT,
	WeaponArchetype.PISTOL_SCOUT,
	WeaponArchetype.SMG_ASSAULT,
	WeaponArchetype.SHOTGUN_BREACHER,
	WeaponArchetype.PISTOL_SCOUT,
	WeaponArchetype.SMG_ASSAULT,
	WeaponArchetype.KNIFE_STALKER,
]

var _rebalance_timer: float = 0.0
var _spawn_archetype_idx: int = 0
var _claimed_cover: Dictionary = {} # int(instance_id) -> Vector3
var melee_only_mode: bool = false


func register_enemy(enemy: Node) -> void:
	if enemy != null and not squad_members.has(enemy):
		squad_members.append(enemy)
		if enemy.has_method("apply_archetype"):
			var arch: int = WEIGHTED_POOL[_spawn_archetype_idx % WEIGHTED_POOL.size()]
			enemy.apply_archetype(arch)
			_spawn_archetype_idx += 1
		_rebalance_roles()


func unregister_enemy(enemy: Node) -> void:
	release_cover_spot(enemy)
	if squad_members.has(enemy):
		squad_members.erase(enemy)
		_rebalance_roles()


func claim_cover_spot(enemy: Node, pos: Vector3) -> void:
	if enemy != null:
		_claimed_cover[enemy.get_instance_id()] = pos


func release_cover_spot(enemy: Node) -> void:
	if enemy != null:
		_claimed_cover.erase(enemy.get_instance_id())


func is_cover_spot_crowded(pos: Vector3, exclude_enemy: Node, min_spacing: float) -> bool:
	var excl_id: int = exclude_enemy.get_instance_id() if exclude_enemy != null else -1
	var min_sq: float = min_spacing * min_spacing
	for key in _claimed_cover.keys():
		if int(key) == excl_id:
			continue
		var cpos: Vector3 = _claimed_cover[key]
		if cpos.distance_squared_to(pos) < min_sq:
			return true
	return false


func is_crowd_scatter_active() -> bool:
	return get_living_count() >= 3


func get_living_count() -> int:
	var count: int = 0
	for m in squad_members:
		if is_instance_valid(m) and m is EnemyAI:
			if (m as EnemyAI).ai_state != EnemyAI.AIState.DEAD:
				count += 1
	return count


func report_player_spotted(world_pos: Vector3) -> void:
	player_last_known_pos = world_pos


func broadcast_noise(world_pos: Vector3, radius: float) -> void:
	player_last_known_pos = world_pos
	var r2: float = radius * radius
	for m in squad_members:
		if is_instance_valid(m) and m is EnemyAI:
			var e: EnemyAI = m as EnemyAI
			if e.global_position.distance_squared_to(world_pos) <= r2:
				e.hear_noise(world_pos, radius)


func get_stealth_state() -> String:
	var suspicious: bool = false
	for m in squad_members:
		if not is_instance_valid(m) or not (m is EnemyAI):
			continue
		var e: EnemyAI = m as EnemyAI
		if e.ai_state == EnemyAI.AIState.DEAD:
			continue
		if e.detection_level >= 1.0 or e.ai_state in [EnemyAI.AIState.CHASE, EnemyAI.AIState.TAKE_COVER, EnemyAI.AIState.RETREAT_SNIPE, EnemyAI.AIState.ATTACK, EnemyAI.AIState.EVADE_ROLL]:
			return "DETECTED"
		if e.ai_state == EnemyAI.AIState.SEARCHING or e.detection_level >= 0.25:
			suspicious = true
	return "SUSPICIOUS" if suspicious else "HIDDEN"


func _process(delta: float) -> void:
	_rebalance_timer -= delta
	if _rebalance_timer <= 0.0:
		_rebalance_timer = 0.6
		_rebalance_roles()


func _rebalance_roles() -> void:
	var alive: Array[EnemyAI] = []
	for m in squad_members:
		if is_instance_valid(m) and m is EnemyAI:
			var e: EnemyAI = m as EnemyAI
			if e.ai_state != EnemyAI.AIState.DEAD:
				alive.append(e)

	if alive.is_empty():
		return

	_coordinate_rescues(alive)

	var flankers_assigned: int = 0
	var scatter_candidates: Array[EnemyAI] = []
	for e in alive:
		if e.weapon_archetype == WeaponArchetype.SHOTGUN_BREACHER:
			e.squad_role = SquadRole.FLANK
		elif e.weapon_archetype == WeaponArchetype.SNIPER_MARKSMAN:
			e.squad_role = SquadRole.SUPPRESS
		else:
			scatter_candidates.append(e)

	if player_is_downed or player_health_ratio < 0.40:
		if not scatter_candidates.is_empty():
			var closest_e: EnemyAI = scatter_candidates[0]
			var closest_d: float = closest_e.global_position.distance_squared_to(player_last_known_pos)
			for e in scatter_candidates:
				var d: float = e.global_position.distance_squared_to(player_last_known_pos)
				if d < closest_d:
					closest_d = d
					closest_e = e
			for e in scatter_candidates:
				e.squad_role = SquadRole.RUSH if e == closest_e else SquadRole.SUPPRESS
		return

	if scatter_candidates.size() >= 2:
		for i in range(scatter_candidates.size()):
			var e: EnemyAI = scatter_candidates[i]
			if i == scatter_candidates.size() - 1 or (scatter_candidates.size() >= 4 and i % 2 == 1 and flankers_assigned < 2):
				e.squad_role = SquadRole.FLANK
				flankers_assigned += 1
			else:
				e.squad_role = SquadRole.SUPPRESS
	elif scatter_candidates.size() == 1:
		scatter_candidates[0].squad_role = SquadRole.SUPPRESS


const RESCUE_PLAYER_MIN_DIST: float = 9.5

func _coordinate_rescues(alive: Array[EnemyAI]) -> void:
	if not is_inside_tree():
		return
	var tr: SceneTree = get_tree()
	var player: Node3D = tr.get_first_node_in_group("player") as Node3D if tr != null else null
	var player_alive: bool = (player != null and is_instance_valid(player) and not (player is PlayerController and (player as PlayerController).state == PlayerController.State.DEAD))
	for downed in alive:
		if downed.ai_state != EnemyAI.AIState.WRITHING_DOWNED or not downed.can_stand_up():
			continue
		if downed.rescue_blocked_timer > 0.0:
			continue
		if player_alive and downed.global_position.distance_to(player.global_position) < RESCUE_PLAYER_MIN_DIST:
			continue
		if downed.rescuer != null and is_instance_valid(downed.rescuer):
			var r: EnemyAI = downed.rescuer as EnemyAI
			if r != null and r.ai_state in [EnemyAI.AIState.RESCUE_APPROACH, EnemyAI.AIState.RESCUE_CARRY, EnemyAI.AIState.RESCUE_HEAL]:
				continue
		downed.rescuer = null

		var best_ally: EnemyAI = null
		var best_score: float = INF
		for cand in alive:
			if cand == downed or cand.health <= 45.0:
				continue
			if player_alive and cand.global_position.distance_to(player.global_position) < 8.0:
				continue
			if cand.ai_state not in [EnemyAI.AIState.PATROL, EnemyAI.AIState.SEARCHING, EnemyAI.AIState.CHASE, EnemyAI.AIState.TAKE_COVER]:
				continue
			var d2: float = cand.global_position.distance_squared_to(downed.global_position)
			var score: float = d2
			if cand.enemy_modifier == EnemyAI.EnemyModifier.SHIELD and cand.shield_hp > 0.0:
				score *= 0.15
			if score < best_score:
				best_score = score
				best_ally = cand
		if best_ally != null:
			best_ally.assign_rescue_target(downed)


func update_player_threat(player: PlayerController, is_firing: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	player_is_downed = player.state in [
		PlayerController.State.DIVE_GROUNDED,
		PlayerController.State.DOWNED_SHOOT,
		PlayerController.State.RAGDOLL,
	]
	player_health_ratio = player.health / maxf(player.max_health, 1.0)
	player_is_firing = is_firing

	if player.camera == null or (not player.is_aiming and not is_firing):
		return

	var vp: Viewport = player.camera.get_viewport()
	if vp == null:
		return
	var center: Vector2 = vp.get_visible_rect().size * 0.5
	player_aim_origin = player.camera.project_ray_origin(center)
	player_aim_dir = player.camera.project_ray_normal(center)

	if not is_firing:
		return

	var thresh: float = 1.65
	for m in squad_members:
		if not is_instance_valid(m) or not (m is EnemyAI):
			continue
		var e: EnemyAI = m as EnemyAI
		if e.ai_state in [EnemyAI.AIState.DEAD, EnemyAI.AIState.RAGDOLL, EnemyAI.AIState.DOWNED_SHOOT, EnemyAI.AIState.RAG2N_RECOVERY, EnemyAI.AIState.WRITHING_DOWNED, EnemyAI.AIState.BEING_CARRIED]:
			continue
		if e.detection_level < 1.0:
			continue
		var to_e: Vector3 = (e.global_position + Vector3(0.0, 1.15, 0.0)) - player_aim_origin
		var proj: float = to_e.dot(player_aim_dir)
		if proj < 1.0 or proj > 35.0:
			continue
		var closest_pt: Vector3 = player_aim_origin + player_aim_dir * proj
		var perp_dist: float = closest_pt.distance_to(e.global_position + Vector3(0.0, 1.15, 0.0))
		if perp_dist <= thresh:
			e.on_aim_threat(is_firing)
