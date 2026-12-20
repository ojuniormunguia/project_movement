extends Node3D
## Manages test gym dev materials, NavMesh baking, enemy spawning, and HUD telemetry.

enum GameMode {
	FREE_ROAM,
	LEVEL_MODE,
}

const ENEMY_SCENE := preload("res://scenes/Enemy.tscn")
const MAX_ENEMIES := 16
const PickupItemScript := preload("res://scripts/pickup_item.gd")
const EuphoriaSDKScript := preload("res://scripts/euphoria_sdk.gd")

var game_mode: GameMode = GameMode.FREE_ROAM
var current_level: int = 1
var _level_total_enemies: int = 0
var _level_reinforcements_left: int = 0
var _level_spawn_cursor: int = 0
var current_round: int = 1
var total_rounds: int = 1
var _level_clear_timer: float = 0.0
var _level_banner_timer: float = 0.0
var _mode_label: Label = null
var _medkit_label: Label = null
var _grenade_label: Label = null
var _level_banner: PanelContainer = null
var _level_banner_label: Label = null
var _meatshield_prompt: Label = null
var _pause_menu: PanelContainer = null
var _pause_hint: Label = null
var _blood_overlay: ColorRect = null
var _hit_indicator: Control = null
var _hit_indicator_rect: TextureRect = null
var _hit_indicator_origin: Vector3 = Vector3.ZERO
var _hit_indicator_timer: float = 0.0
var _hit_splatter_textures: Array[Texture2D] = []
var _hit_splatters: Array[Dictionary] = []
var _hit_splatter_cursor: int = 0
var _blood_hit_flash: float = 0.0
var _heartbeat_timer: float = 0.0
var _grenade_indicator: Label = null
var _gun_juice_overlay: ColorRect = null
var _death_mono_overlay: ColorRect = null
var _minimal_hud: Control = null
var _vitals_hp_fill: ColorRect = null
var _vitals_hp_text: Label = null
var _vitals_armor_fill: ColorRect = null
var _vitals_armor_text: Label = null
var _vitals_bt_fill: ColorRect = null
var _vitals_medkit_pill: Label = null
var _vitals_grenade_pill: Label = null
var _vitals_shoulder_pill: Label = null
var _weapon_mag_label: Label = null
var _weapon_reserve_label: Label = null
var _weapon_name_label: Label = null
var _weapon_reload_bg: ColorRect = null
var _weapon_reload_fill: ColorRect = null
var _weapon_pips: Array[Label] = []
var _top_status_label: Label = null
var _top_stealth_label: Label = null
var _death_title_lbl: Label = null
var _death_sub_lbl: Label = null
var _death_prompt_lbl: Label = null
var _reward_toast: Label = null
var _reward_toast_timer: float = 0.0
var _throw_prompt_label: Label = null
var _desperation_label: Label = null
var last_stage_info: Dictionary = {}
var _stage_build_counter: int = 0

enum FloorPhase {
	FREE_ROAM,
	APARTMENT_HUB,
	CLUB_LIVE,
	ALARM_CINEMATIC,
	BLOODBATH,
	ELEVATOR_READY,
	ELEVATOR_MENU,
	ELEVATOR_TRANSIT,
	EXTRACTED,
	MAIN_MENU,
	LEVEL_EDITOR,
}

var _main_menu_overlay: Control = null
var _main_menu_cam: Camera3D = null
var _main_menu_orbit: float = 0.0
var _level_editor: LevelEditorController = null
var _playtesting_editor_level: bool = false
var _playtest_death_return_timer: float = 0.0
var _playtest_banner: Label = null
var _pause_return_editor_btn: Button = null

var floor_phase: int = FloorPhase.FREE_ROAM
var run_state: AmbrosiaRunState = AmbrosiaRunState.new()
var _music_mgr: ClubMusicManager = null
var _civilians_root: Node3D = null
var _apartment_root: Node3D = null
var _apartment_info: Dictionary = {}
var _current_track_name: String = ""
var _alarm_cinematic_timer: float = 0.0
var _alarm_flash_timer: float = 0.0
var _selected_buff_id: String = ""

var _comms_panel: PanelContainer = null
var _comms_label: Label = null
var _comms_timer: float = 0.0
var _ambrosia_run_label: Label = null
var _interact_prompt_label: Label = null
var _elevator_panel: PanelContainer = null
var _elevator_info_label: Label = null
var _elevator_buff_buttons: Array[Button] = []
var _elevator_buff_ids: Array[String] = []
var _elevator_descend_btn: Button = null
var _elevator_extract_btn: Button = null
var _elevator_transit_timer: float = 0.0
var _elevator_transit_swapped: bool = false
var _transit_stage: int = 0
var _transit_rel_offset: Vector3 = Vector3(0.0, 0.08, 1.55)
var _pending_civ_count: int = 0
var _pending_civ_cursor: int = 0
var _pending_enemy_batch: int = 0
var _pending_enemy_cursor: int = 0
var _nav_bake_in_flight: bool = false
var _nav_rebake_pending: bool = false
var _producer_panel: PanelContainer = null
var _extraction_panel: PanelContainer = null
var _extraction_summary_label: Label = null
var _vendor_used_this_floor: bool = false
var _vendor_panel: PanelContainer = null
var _vendor_info_label: Label = null
var _vendor_armor_btn: Button = null
var _vendor_health_btn: Button = null

var _e_key_held: bool = false
var _e_hold_elapsed: float = 0.0
var _e_consumed_by_station: bool = false
var _weapon_wheel_open: bool = false
var _wheel_cursor: Vector2 = Vector2.ZERO
var _wheel_selected_slot: int = WeaponComponent.WeaponSlot.PISTOL
var _weapon_wheel_root: Control = null
var _wheel_slot_panels: Array[PanelContainer] = []
var _wheel_slot_labels: Array[Label] = []
var _wheel_center_label: Label = null
var _wheel_cursor_dot: ColorRect = null
var current_ai_accuracy_factor: float = 0.60

var _pause_main_box: VBoxContainer = null
var _pause_options_box: Control = null
var _music_vol_slider: HSlider = null
var _music_vol_val_lbl: Label = null
var _sfx_vol_slider: HSlider = null
var _sfx_vol_val_lbl: Label = null
var _music_shake_check: CheckButton = null
var _own_music_check: CheckButton = null
var _own_music_sens_slider: HSlider = null
var _own_music_sens_val_lbl: Label = null
var _own_music_meter_fill: ColorRect = null
var _own_music_status_lbl: Label = null
var music_shake_enabled: bool = true
var own_music_mode_enabled: bool = false
var own_music_sensitivity_pct: float = 100.0
var _music_vol_pct: float = 85.0
var _sfx_vol_pct: float = 90.0
var gfx_preset: int = 2 # 0=LOW, 1=MEDIUM, 2=HIGH
var gfx_shadows_enabled: bool = true
var gfx_rim_enabled: bool = true
var gfx_ao_enabled: bool = true
var gfx_bloom_enabled: bool = true
var gfx_ambient_pct: float = 36.0
var gfx_cull_dist: float = 26.0
var retro_crt_level: int = 2 # 0=OFF, 1=SUBTLE, 2=RETRO TV, 3=HEAVY
var euphoria_preset: int = 0 # 0=GTA IV Classic, 1=Max Payne 3, 2=Hyper Euphoria
var _gfx_crt_opt: OptionButton = null
var _gfx_euphoria_opt: OptionButton = null
var _gfx_preset_opt: OptionButton = null
var _gfx_shadows_chk: CheckButton = null
var _gfx_rim_chk: CheckButton = null
var _gfx_ao_chk: CheckButton = null
var _gfx_bloom_chk: CheckButton = null
var _gfx_ambient_slider: HSlider = null
var _gfx_ambient_lbl: Label = null
var _gfx_cull_slider: HSlider = null
var _gfx_cull_lbl: Label = null
var _fx_cull_timer: float = 0.0
var _hit_chroma_spike: float = 0.0
var current_damage_chroma: float = 0.0
var current_crt_severity: float = 0.08

@onready var nav_region: NavigationRegion3D = $NavigationRegion3D
@onready var level_geometry: Node3D = $NavigationRegion3D/LevelGeometry
@onready var spawn_points_root: Node3D = $EnemySpawnPoints
@onready var cover_spots_root: Node3D = $CoverSpots
@onready var physics_props_root: Node3D = $PhysicsProps
@onready var enemies_root: Node3D = $Enemies
@onready var squad_coordinator: SquadCoordinator = $SquadCoordinator
@onready var player: PlayerController = $Player

@onready var bullet_time_overlay: ColorRect = $HUD/BulletTimeOverlay
@onready var health_label: Label = $HUD/TelemetryPanel/VBox/HealthLabel
@onready var bullet_time_label: Label = $HUD/TelemetryPanel/VBox/BulletTimeLabel
@onready var state_label: Label = $HUD/TelemetryPanel/VBox/StateLabel
@onready var speed_label: Label = $HUD/TelemetryPanel/VBox/SpeedLabel
@onready var flags_label: Label = $HUD/TelemetryPanel/VBox/FlagsLabel
@onready var enemy_count_label: Label = $HUD/TelemetryPanel/VBox/EnemyCountLabel
@onready var weapon_label: Label = $HUD/TelemetryPanel/VBox/WeaponLabel
@onready var respawn_banner: Control = $HUD/RespawnBanner
@onready var spawn_button: Button = $HUD/ControlsPanel/VBox/SpawnEnemyButton

@onready var crosshair_root: Control = $HUD/Crosshair
@onready var cross_top: ColorRect = $HUD/Crosshair/Top
@onready var cross_bottom: ColorRect = $HUD/Crosshair/Bottom
@onready var cross_left: ColorRect = $HUD/Crosshair/Left
@onready var cross_right: ColorRect = $HUD/Crosshair/Right

var _crosshair_hit_timer: float = 0.0
var _crosshair_is_headshot: bool = false
var _spawn_index: int = 0
var _scope_overlay: Control = null
var _obstruction_x: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("level_manager")
	_music_mgr = ClubMusicManager.new()
	_music_mgr.name = "ClubMusicManager"
	_music_mgr.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_music_mgr)
	_civilians_root = Node3D.new()
	_civilians_root.name = "ClubCivilians"
	_civilians_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_civilians_root)
	_apartment_root = Node3D.new()
	_apartment_root.name = "ApartmentHubRoot"
	_apartment_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_apartment_root)
	# Ensure all gameplay world subtrees actually pause when get_tree().paused == true
	for gp_n in [player, enemies_root, nav_region, level_geometry, physics_props_root, squad_coordinator]:
		if gp_n != null:
			gp_n.process_mode = Node.PROCESS_MODE_PAUSABLE
	_apartment_info = ApartmentBuilder.build_rundown_apartment(_apartment_root, Vector3(0.0, 0.0, 56.0))
	last_stage_info = NightclubArenaBuilder.build_procedural_nightclub(level_geometry, cover_spots_root, spawn_points_root, physics_props_root, 1, 42)
	_upgrade_graphics_environment()
	_apply_club_theme_lighting()
	_apply_gym_materials()
	_setup_cover_spots()
	_setup_bullet_time_shader()
	_setup_sniper_scope_overlay()
	_setup_mode_and_meatshield_hud()
	_setup_pause_and_combat_hud()
	_load_audio_settings()
	_setup_minimal_hud()
	_setup_ambrosia_hud()
	_setup_weapon_wheel_hud()
	_setup_death_monochrome_ui()
	BloodVFX.prewarm()
	NightclubArenaBuilder.prewarm_fx()
	CustomAssetManager.ensure_loaded()
	CustomLevelData.ensure_starter_rooms()
	_setup_main_menu_ui()
	_setup_level_editor()
	call_deferred("_bake_navigation")
	_current_track_name = _music_mgr.play_floor_track(1, false)
	call_deferred("open_main_menu")

	if spawn_button != null:
		spawn_button.pressed.connect(spawn_enemy_in_front_of_player)

	if player != null and player.weapon != null:
		player.weapon.hit_confirmed.connect(_on_player_hit_confirmed)
	if player != null and player.has_signal("player_damaged"):
		player.player_damaged.connect(_on_player_damaged)
	if player != null and player.has_signal("takedown_rewarded"):
		player.takedown_rewarded.connect(_on_takedown_rewarded)


func _setup_cover_spots() -> void:
	if cover_spots_root == null:
		return
	for child in cover_spots_root.get_children():
		child.add_to_group("cover_spots")


func _setup_bullet_time_shader() -> void:
	if bullet_time_overlay == null:
		return
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv) * 1.414;
	float vig = smoothstep(0.35, 1.15, dist);
	vec3 tint = mix(vec3(0.18, 0.24, 0.34), vec3(0.03, 0.05, 0.09), vig);
	float alpha = intensity * (0.16 + vig * 0.42);
	COLOR = vec4(tint, alpha);
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = shader
	smat.set_shader_parameter("intensity", 0.0)
	bullet_time_overlay.material = smat


func _setup_sniper_scope_overlay() -> void:
	var hud: CanvasLayer = get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		return
	_scope_overlay = Control.new()
	_scope_overlay.name = "SniperScopeOverlay"
	_scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_overlay.visible = false
	hud.add_child(_scope_overlay)

	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	uv.x *= 1.777;
	float r = length(uv);
	float mask = smoothstep(0.38, 0.44, r);
	COLOR = vec4(0.02, 0.02, 0.03, mask * 0.88);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	vig.material = mat
	_scope_overlay.add_child(vig)

	var h_line := ColorRect.new()
	h_line.set_anchors_preset(Control.PRESET_CENTER)
	h_line.offset_left = -380.0
	h_line.offset_right = 380.0
	h_line.offset_top = -0.5
	h_line.offset_bottom = 0.5
	h_line.color = Color(0.05, 0.05, 0.05, 0.82)
	h_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_overlay.add_child(h_line)

	var v_line := ColorRect.new()
	v_line.set_anchors_preset(Control.PRESET_CENTER)
	v_line.offset_left = -0.5
	v_line.offset_right = 0.5
	v_line.offset_top = -380.0
	v_line.offset_bottom = 380.0
	v_line.color = Color(0.05, 0.05, 0.05, 0.82)
	v_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_overlay.add_child(v_line)

	var dot := ColorRect.new()
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -2.0
	dot.offset_right = 2.0
	dot.offset_top = -2.0
	dot.offset_bottom = 2.0
	dot.color = Color(1.0, 0.15, 0.15, 0.95)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_overlay.add_child(dot)

	_obstruction_x = Label.new()
	_obstruction_x.name = "MuzzleObstructionX"
	_obstruction_x.text = "X"
	_obstruction_x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_obstruction_x.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_obstruction_x.add_theme_font_size_override("font_size", 22)
	_obstruction_x.add_theme_color_override("font_color", Color(1.0, 0.22, 0.16, 0.95))
	_obstruction_x.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_obstruction_x.add_theme_constant_override("outline_size", 3)
	_obstruction_x.size = Vector2(28, 28)
	_obstruction_x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obstruction_x.visible = false
	hud.add_child(_obstruction_x)


func _apply_gym_materials() -> void:
	if level_geometry == null or bool(last_stage_info.get("custom_level", false)):
		return
	_set_group_material(level_geometry.get_node_or_null("Ground"), DevMaterials.ground())
	_set_group_material(level_geometry.get_node_or_null("VaultCourse"), DevMaterials.vault_wall())
	_set_group_material(level_geometry.get_node_or_null("LedgePlatforms"), DevMaterials.climb_platform())
	_set_group_material(level_geometry.get_node_or_null("StairsAndRamps"), DevMaterials.stairs_ramp())
	_set_group_material(level_geometry.get_node_or_null("WallPressTestZone"), DevMaterials.wall_press_surface())
	_set_group_material(level_geometry.get_node_or_null("TacticalCover"), DevMaterials.vault_wall())


func _set_group_material(node: Node, mat: Material) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_set_group_material(child, mat)


func _bake_navigation_smart() -> void:
	if DisplayServer.get_name() == "headless":
		_bake_navigation()
	else:
		_bake_navigation_async()


func request_nav_rebake() -> void:
	if _nav_bake_in_flight:
		_nav_rebake_pending = true
		return
	_bake_navigation_smart()


func _parse_nav_source_geometry(nav_mesh: NavigationMesh) -> NavigationMeshSourceGeometryData3D:
	var source_geo := NavigationMeshSourceGeometryData3D.new()
	if nav_region != null:
		NavigationServer3D.parse_source_geometry_data(nav_mesh, source_geo, nav_region)
	if physics_props_root != null and is_instance_valid(physics_props_root):
		var props_geo := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(nav_mesh, props_geo, physics_props_root)
		source_geo.merge(props_geo)
	return source_geo


func _bake_navigation_async() -> void:
	if nav_region == null:
		return
	if _nav_bake_in_flight:
		_nav_rebake_pending = true
		return
	_nav_bake_in_flight = true
	_nav_rebake_pending = false
	var nav_mesh := NavigationMesh.new()
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	nav_mesh.border_size = 0.5
	nav_mesh.agent_radius = 0.50
	nav_mesh.agent_height = 1.75
	nav_mesh.agent_max_climb = 0.50
	nav_mesh.agent_max_slope = 48.0
	nav_mesh.region_min_size = 2.0
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = 1
	var source_geo := _parse_nav_source_geometry(nav_mesh)
	NavigationServer3D.bake_from_source_geometry_data_async(nav_mesh, source_geo, func() -> void:
		_nav_bake_in_flight = false
		if not is_instance_valid(nav_region):
			return
		nav_region.navigation_mesh = nav_mesh
		var reg_rid: RID = nav_region.get_region_rid()
		if reg_rid.is_valid():
			NavigationServer3D.region_set_navigation_mesh(reg_rid, nav_mesh)
		var nav_map: RID = nav_region.get_navigation_map()
		if nav_map.is_valid():
			NavigationServer3D.map_force_update(nav_map)
		if _nav_rebake_pending:
			_nav_rebake_pending = false
			_bake_navigation_async()
	)


func _bake_navigation() -> void:
	if nav_region == null:
		return
	var nav_mesh := NavigationMesh.new()
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	nav_mesh.border_size = 0.5
	nav_mesh.agent_radius = 0.50
	nav_mesh.agent_height = 1.75
	nav_mesh.agent_max_climb = 0.50
	nav_mesh.agent_max_slope = 48.0
	nav_mesh.region_min_size = 2.0
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = 1
	var source_geo := _parse_nav_source_geometry(nav_mesh)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source_geo)
	nav_region.navigation_mesh = nav_mesh
	var reg_rid: RID = nav_region.get_region_rid()
	if reg_rid.is_valid():
		NavigationServer3D.region_set_navigation_mesh(reg_rid, nav_mesh)
	var nav_map: RID = nav_region.get_navigation_map()
	if nav_map.is_valid():
		NavigationServer3D.map_force_update(nav_map)


func _upgrade_graphics_environment() -> void:
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env: Environment = we.environment
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.08
		env.tonemap_white = 6.0
		env.glow_enabled = true
		env.glow_intensity = 0.45
		env.glow_bloom = 0.12
		env.glow_hdr_threshold = 1.15
		env.fog_enabled = true
		env.fog_light_color = Color(0.55, 0.65, 0.78)
		env.fog_density = 0.0075
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.08
		env.adjustment_saturation = 1.12
	var dl := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if dl != null:
		dl.light_color = Color(1.0, 0.96, 0.90)
		dl.light_energy = 1.15
		dl.shadow_blur = 1.4
		dl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS


func _unhandled_input(event: InputEvent) -> void:
	if _playtesting_editor_level and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_F5:
		return_to_level_editor()
		get_viewport().set_input_as_handled()
		return
	if floor_phase == FloorPhase.MAIN_MENU or floor_phase == FloorPhase.LEVEL_EDITOR:
		return
	if event.is_action_pressed("pause_game") or event.is_action_pressed("toggle_mouse"):
		toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if get_tree().paused:
		return
	if _weapon_wheel_open:
		if event is InputEventMouseMotion:
			update_weapon_wheel_cursor((event as InputEventMouseMotion).relative)
			get_viewport().set_input_as_handled()
			return
		elif event.is_action_pressed("fire"):
			_e_key_held = false
			close_weapon_wheel(true)
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("heal_item", false, false) and not event.is_echo() and player != null:
		if floor_phase == FloorPhase.APARTMENT_HUB:
			var prod_p: Vector3 = _apartment_info.get("producer_pos", Vector3(-1.6, 0.0, 53.4)) as Vector3
			if player.global_position.distance_to(prod_p) <= 3.3:
				_e_consumed_by_station = true
				open_producer_menu()
				get_viewport().set_input_as_handled()
				return
			var apt_elev: Vector3 = _apartment_info.get("elevator_door_pos", Vector3(0.0, 0.0, 51.8)) as Vector3
			if player.global_position.distance_to(apt_elev) <= 3.4:
				_e_consumed_by_station = true
				show_producer_comms("PRODUCER: Over here, Rina! Talk to me first before we head down.", 3.5)
				get_viewport().set_input_as_handled()
				return
		if bool(last_stage_info.get("has_atm", false)):
			var atm_p: Vector3 = last_stage_info.get("atm_pos", Vector3(9999.0, 0.0, 9999.0)) as Vector3
			if player.global_position.distance_to(atm_p) <= 3.2:
				_e_consumed_by_station = true
				use_club_atm()
				get_viewport().set_input_as_handled()
				return
		if floor_phase == FloorPhase.CLUB_LIVE:
			var a_pos: Vector3 = last_stage_info.get("alarm_pos", Vector3.ZERO) as Vector3
			if player.global_position.distance_to(a_pos) <= 3.1:
				_e_consumed_by_station = true
				trigger_emergency_alarm()
				get_viewport().set_input_as_handled()
				return
		elif floor_phase == FloorPhase.ELEVATOR_READY:
			var e_pos: Vector3 = last_stage_info.get("elevator_pos", Vector3.ZERO) as Vector3
			if player.global_position.distance_to(e_pos) <= 3.8:
				_e_consumed_by_station = true
				_enter_club_elevator()
				get_viewport().set_input_as_handled()
				return
		if player.state == PlayerController.State.SEATED:
			_e_consumed_by_station = true
			player.stand_up_from_seat()
			get_viewport().set_input_as_handled()
			return
		_e_key_held = true
		_e_hold_elapsed = 0.0
		_e_consumed_by_station = false
		get_viewport().set_input_as_handled()
		return

	if event.is_action_released("heal_item") and player != null:
		if _e_consumed_by_station:
			_e_consumed_by_station = false
			get_viewport().set_input_as_handled()
			return
		if _e_key_held:
			_e_key_held = false
			if _weapon_wheel_open:
				close_weapon_wheel(true)
			else:
				var near_seat: FurnitureProp = _find_nearest_seat(1.95)
				if near_seat != null and (floor_phase != FloorPhase.BLOODBATH or player.health >= 80.0):
					if player.try_sit_on(near_seat):
						get_viewport().set_input_as_handled()
						return
				var used: String = player.trigger_smart_consumable()
				if used == "HEAL" and _reward_toast != null:
					_reward_toast.text = "USED MEDKIT (+50 HP)"
					_reward_toast.modulate = Color(0.42, 1.0, 0.58, 1.0)
					_reward_toast.visible = true
					_reward_toast_timer = 1.6
				elif used == "ARMOR" and _reward_toast != null:
					_reward_toast.text = "EQUIPPED ARMOR PLATE (+50 SHD)"
					_reward_toast.modulate = Color(0.38, 0.85, 1.0, 1.0)
					_reward_toast.visible = true
					_reward_toast_timer = 1.6
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("spawn_enemy"):
		spawn_enemy_in_front_of_player()
	elif event.is_action_pressed("toggle_level_mode"):
		start_level_mode(1, false)
	elif event.is_action_pressed("free_roam_mode"):
		start_free_roam_mode()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F4:
		start_apartment_hub()


func toggle_pause() -> void:
	if floor_phase == FloorPhase.MAIN_MENU or floor_phase == FloorPhase.LEVEL_EDITOR:
		return
	var next_paused: bool = not get_tree().paused
	get_tree().paused = next_paused
	if _pause_menu != null:
		_pause_menu.visible = next_paused
	if _pause_main_box != null:
		_pause_main_box.visible = true
	if _pause_options_box != null:
		_pause_options_box.visible = false
	if _pause_return_editor_btn != null:
		_pause_return_editor_btn.visible = _playtesting_editor_level
	if player != null:
		player._mouse_captured = not next_paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if next_paused else Input.MOUSE_MODE_CAPTURED
	SFXManager.play_2d(get_tree(), "pause_toggle", -3.0, 0.02)


func _setup_pause_and_combat_hud() -> void:
	var tel_vbox := get_node_or_null("HUD/TelemetryPanel/VBox") as VBoxContainer
	if tel_vbox != null:
		_medkit_label = Label.new()
		_medkit_label.name = "MedkitLabel"
		_medkit_label.text = "MEDKITS: 3"
		tel_vbox.add_child(_medkit_label)

		_grenade_label = Label.new()
		_grenade_label.name = "GrenadeLabel"
		_grenade_label.text = "GRENADE: READY"
		tel_vbox.add_child(_grenade_label)

	var ctrl_panel := get_node_or_null("HUD/ControlsPanel") as Control
	if ctrl_panel != null:
		ctrl_panel.visible = false

	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		return

	_pause_hint = Label.new()
	_pause_hint.name = "PauseHintLabel"
	_pause_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_hint.offset_left = -260.0
	_pause_hint.offset_right = -16.0
	_pause_hint.offset_top = 16.0
	_pause_hint.offset_bottom = 42.0
	_pause_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pause_hint.text = "[ESC / P] PAUSE & CONTROLS"
	_pause_hint.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 0.90))
	_pause_hint.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_pause_hint.add_theme_constant_override("outline_size", 3)
	_pause_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_pause_hint)

	# Bloodied low-HP screen overlay
	_blood_overlay = ColorRect.new()
	_blood_overlay.name = "BloodScreenOverlay"
	_blood_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blood_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsh := Shader.new()
	bsh.code = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	uv.x *= 1.35;
	float r = length(uv) * 1.414;
	float ang = atan(uv.y, uv.x);
	float vein = 0.86 + 0.14 * sin(ang * 11.0 + TIME * 2.2) * cos(ang * 7.0);
	float edge = smoothstep(0.45, 1.05, r * vein);
	float pulse = 0.88 + 0.12 * sin(TIME * 6.5);
	float a = clamp(edge * intensity * 0.82 * pulse, 0.0, 0.88);
	COLOR = vec4(0.58, 0.01, 0.02, a);
}
"""
	var bmat := ShaderMaterial.new()
	bmat.shader = bsh
	bmat.set_shader_parameter("intensity", 0.0)
	_blood_overlay.material = bmat
	hud.add_child(_blood_overlay)
	hud.move_child(_blood_overlay, 1)

	# Gunfire + Damage-Escalating Chromatic Aberration & Music-Video Beat Punch Overlay
	_gun_juice_overlay = ColorRect.new()
	_gun_juice_overlay.name = "GunJuiceOverlay"
	_gun_juice_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gun_juice_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gj_sh := Shader.new()
	gj_sh.code = """
shader_type canvas_item;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float damage_chroma : hint_range(0.0, 1.0) = 0.0;
uniform float hit_aberration : hint_range(0.0, 1.0) = 0.0;
uniform float crt_severity : hint_range(0.0, 1.0) = 0.08;
uniform float beat_chroma : hint_range(0.0, 1.0) = 0.0;
uniform float retro_tv : hint_range(0.0, 1.5) = 1.0;

vec3 sample_crt_blur(vec2 uv, vec2 px, float blur_amt, float chroma_shift, vec2 dir, float tear) {
	// 5-tap horizontal analog composite softness + subtle R/B convergence bleed
	vec2 r_uv = uv + dir * chroma_shift + vec2(tear + px.x * (0.45 * blur_amt), 0.0);
	vec2 g_uv = uv;
	vec2 b_uv = uv - dir * chroma_shift - vec2(tear + px.x * (0.45 * blur_amt), 0.0);
	if (blur_amt <= 0.01) {
		return vec3(texture(SCREEN_TEXTURE, r_uv).r, texture(SCREEN_TEXTURE, g_uv).g, texture(SCREEN_TEXTURE, b_uv).b);
	}
	float dx1 = px.x * (1.15 * blur_amt);
	float dx2 = px.x * (2.35 * blur_amt);
	float dy1 = px.y * (0.45 * blur_amt);
	float cr = texture(SCREEN_TEXTURE, r_uv).r * 0.44
		+ (texture(SCREEN_TEXTURE, r_uv + vec2(dx1, 0.0)).r + texture(SCREEN_TEXTURE, r_uv - vec2(dx1, 0.0)).r) * 0.20
		+ (texture(SCREEN_TEXTURE, r_uv + vec2(dx2, 0.0)).r + texture(SCREEN_TEXTURE, r_uv - vec2(dx2, 0.0)).r) * 0.08;
	float cg = texture(SCREEN_TEXTURE, g_uv).g * 0.48
		+ (texture(SCREEN_TEXTURE, g_uv + vec2(dx1, 0.0)).g + texture(SCREEN_TEXTURE, g_uv - vec2(dx1, 0.0)).g) * 0.19
		+ (texture(SCREEN_TEXTURE, g_uv + vec2(0.0, dy1)).g + texture(SCREEN_TEXTURE, g_uv - vec2(0.0, dy1)).g) * 0.07;
	float cb = texture(SCREEN_TEXTURE, b_uv).b * 0.44
		+ (texture(SCREEN_TEXTURE, b_uv + vec2(dx1, 0.0)).b + texture(SCREEN_TEXTURE, b_uv - vec2(dx1, 0.0)).b) * 0.20
		+ (texture(SCREEN_TEXTURE, b_uv + vec2(dx2, 0.0)).b + texture(SCREEN_TEXTURE, b_uv - vec2(dx2, 0.0)).b) * 0.08;
	return vec3(cr, cg, cb);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float r2 = dot(centered, centered);
	float warp_amt = crt_severity * 0.075 + retro_tv * 0.055;
	vec2 uv_crt = centered * (1.0 + r2 * warp_amt) + vec2(0.5);
	if (uv_crt.x < 0.0 || uv_crt.x > 1.0 || uv_crt.y < 0.0 || uv_crt.y > 1.0) {
		COLOR = vec4(0.01, 0.01, 0.015, 0.96);
	} else {
		float r = length(uv_crt - vec2(0.5));
		vec2 dir = (r > 0.0001) ? ((uv_crt - vec2(0.5)) / r) : vec2(0.0);
		float tear = (crt_severity > 0.40) ? sin(uv_crt.y * 165.0 + TIME * 34.0) * 0.0042 * (crt_severity - 0.35) : 0.0;
		float shift = (intensity * 0.004 + damage_chroma * 0.015 + hit_aberration * 0.024 + beat_chroma * 0.0022 + retro_tv * 0.0014) * r + abs(tear) + hit_aberration * 0.011;
		vec3 col = sample_crt_blur(uv_crt, SCREEN_PIXEL_SIZE, retro_tv, shift, dir, tear);

		// Authentic CRT RGB Phosphor Triad / Aperture Grille Subpixels
		if (retro_tv > 0.01) {
			float sub_x = mod(floor(FRAGCOORD.x), 3.0);
			float triad_col = floor(FRAGCOORD.x / 3.0);
			float slot_y = mod(FRAGCOORD.y + mod(triad_col, 2.0) * 1.5, 3.0);
			float slot_mask = mix(1.0, 0.86, step(2.2, slot_y));
			vec3 rgb_mask = vec3(
				sub_x < 0.5 ? 1.24 : 0.72,
				(sub_x >= 0.5 && sub_x < 1.5) ? 1.24 : 0.72,
				sub_x >= 1.5 ? 1.24 : 0.72
			) * slot_mask;
			float mask_amt = clamp(retro_tv * 0.55, 0.0, 0.82);
			col *= mix(vec3(1.0), rgb_mask * 1.09, mask_amt);
			// Warm vintage phosphor halation & subtle analog lift
			vec3 warm = vec3(col.r * 1.03, col.g * 1.00, col.b * 0.96);
			col = mix(col, warm + col * col * 0.06, clamp(retro_tv * 0.5, 0.0, 0.65));
		}

		float crt_on = max(smoothstep(0.0, 0.015, crt_severity), clamp(retro_tv, 0.0, 1.0));
		float px_y = mod(FRAGCOORD.y + TIME * 4.0, 3.0);
		float is_line = 1.0 - smoothstep(0.55, 1.15, px_y);
		float scan_strength = mix(0.10 + retro_tv * 0.08, 0.30, crt_severity) * crt_on;
		float roll_bar = smoothstep(0.16, 0.0, abs(fract(uv_crt.y - TIME * 0.14) - 0.5));
		col *= (1.0 - is_line * scan_strength + (1.0 - is_line) * (scan_strength * 0.30) + roll_bar * 0.06 * crt_severity);
		float vig = smoothstep(0.46, 0.96, r) * (0.04 * crt_on + retro_tv * 0.10 + crt_severity * 0.28 + hit_aberration * 0.14);
		col *= (1.0 - vig);
		COLOR = vec4(col, 1.0);
	}
}
"""
	var gj_mat := ShaderMaterial.new()
	gj_mat.shader = gj_sh
	gj_mat.set_shader_parameter("intensity", 0.0)
	gj_mat.set_shader_parameter("damage_chroma", 0.0)
	gj_mat.set_shader_parameter("hit_aberration", 0.0)
	gj_mat.set_shader_parameter("crt_severity", 0.08)
	gj_mat.set_shader_parameter("beat_chroma", 0.0)
	gj_mat.set_shader_parameter("retro_tv", 1.0)
	_gun_juice_overlay.material = gj_mat
	hud.add_child(_gun_juice_overlay)
	hud.move_child(_gun_juice_overlay, 2)

	# Directional Screen-Edge Bloodfx Splatter Pool (replaces old bar indicator)
	_hit_splatter_textures.clear()
	for s_path in [
		"res://assets/Bloodfx/Hit_direction_1.png",
		"res://assets/Bloodfx/Hit_direction_2.png",
		"res://assets/Bloodfx/Hit_direction_3.png",
	]:
		var s_tex: Texture2D = null
		if ResourceLoader.exists(s_path + ".import"):
			s_tex = ResourceLoader.load(s_path) as Texture2D
		if s_tex == null:
			var abs_s: String = ProjectSettings.globalize_path(s_path)
			if FileAccess.file_exists(abs_s):
				var s_img := Image.load_from_file(abs_s)
				if s_img != null and not s_img.is_empty():
					s_tex = ImageTexture.create_from_image(s_img)
		if s_tex != null:
			_hit_splatter_textures.append(s_tex)

	_hit_indicator = Control.new()
	_hit_indicator.name = "HitIndicator"
	_hit_indicator.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hit_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_indicator.visible = false
	hud.add_child(_hit_indicator)
	if crosshair_root != null and crosshair_root.get_parent() == hud:
		hud.move_child(_hit_indicator, crosshair_root.get_index())

	_hit_splatters.clear()
	_hit_indicator_rect = null
	for si in range(6):
		var tr := TextureRect.new()
		tr.name = "BloodSplatter_%d" % si
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.visible = false
		_hit_indicator.add_child(tr)
		if _hit_indicator_rect == null:
			_hit_indicator_rect = tr
		_hit_splatters.append({
			"rect": tr,
			"origin": Vector3.ZERO,
			"timer": 0.0,
			"max_time": 1.15,
			"scale_mult": 1.0,
		})

	# Enemy Grenade Warning Arrow
	_grenade_indicator = Label.new()
	_grenade_indicator.name = "GrenadeIndicator"
	_grenade_indicator.text = "^ ! GRENADE !"
	_grenade_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grenade_indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_grenade_indicator.size = Vector2(150, 30)
	_grenade_indicator.pivot_offset = Vector2(75, 15)
	_grenade_indicator.add_theme_font_size_override("font_size", 16)
	_grenade_indicator.add_theme_color_override("font_color", Color(1.0, 0.25, 0.14, 0.98))
	_grenade_indicator.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_grenade_indicator.add_theme_constant_override("outline_size", 4)
	_grenade_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grenade_indicator.visible = false
	hud.add_child(_grenade_indicator)

	# Pause Menu with Controls Tutorial
	_pause_menu = PanelContainer.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_menu.set_anchors_preset(Control.PRESET_CENTER)
	_pause_menu.offset_left = -310.0
	_pause_menu.offset_right = 310.0
	_pause_menu.offset_top = -290.0
	_pause_menu.offset_bottom = 290.0
	_pause_menu.visible = false
	var pm_root := VBoxContainer.new()
	pm_root.add_theme_constant_override("separation", 6)
	_pause_menu.add_child(pm_root)

	var pm_vbox := VBoxContainer.new()
	pm_vbox.name = "PauseMainBox"
	pm_vbox.add_theme_constant_override("separation", 8)
	pm_root.add_child(pm_vbox)
	_pause_main_box = pm_vbox

	var pm_title := Label.new()
	pm_title.text = "PAUSED"
	pm_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pm_title.add_theme_font_size_override("font_size", 26)
	pm_vbox.add_child(pm_title)

	var btn_resume := Button.new()
	btn_resume.text = "Resume (ESC / P)"
	btn_resume.pressed.connect(toggle_pause)
	pm_vbox.add_child(btn_resume)

	var mode_row := HBoxContainer.new()
	var btn_lvl := Button.new()
	btn_lvl.text = "Start Level Mode (F2)"
	btn_lvl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_lvl.pressed.connect(func() -> void:
		toggle_pause()
		start_level_mode(1, false)
	)
	var btn_free := Button.new()
	btn_free.text = "Free Roam Mode (F3)"
	btn_free.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_free.pressed.connect(func() -> void:
		toggle_pause()
		start_free_roam_mode()
	)
	mode_row.add_child(btn_lvl)
	mode_row.add_child(btn_free)
	pm_vbox.add_child(mode_row)

	var btn_row2 := HBoxContainer.new()
	var btn_sp := Button.new()
	btn_sp.text = "Spawn Enemy (T)"
	btn_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_sp.pressed.connect(func() -> void:
		toggle_pause()
		spawn_enemy_in_front_of_player()
	)
	var btn_opts := Button.new()
	btn_opts.name = "AudioOptionsButton"
	btn_opts.text = "Options (Music & SFX)"
	btn_opts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_opts.pressed.connect(func() -> void:
		if _pause_main_box != null:
			_pause_main_box.visible = false
		if _pause_options_box != null:
			_pause_options_box.visible = true
	)
	btn_row2.add_child(btn_sp)
	btn_row2.add_child(btn_opts)
	pm_vbox.add_child(btn_row2)

	var btn_row3 := HBoxContainer.new()
	var btn_ed := Button.new()
	btn_ed.text = "Level Editor"
	btn_ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ed.pressed.connect(func() -> void:
		toggle_pause()
		open_level_editor(current_level)
	)
	var btn_mm := Button.new()
	btn_mm.text = "Main Menu"
	btn_mm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_mm.pressed.connect(func() -> void:
		toggle_pause()
		open_main_menu()
	)
	btn_row3.add_child(btn_ed)
	btn_row3.add_child(btn_mm)
	pm_vbox.add_child(btn_row3)

	_pause_return_editor_btn = Button.new()
	_pause_return_editor_btn.text = "Return to Level Editor (F5)"
	_pause_return_editor_btn.visible = false
	_pause_return_editor_btn.pressed.connect(func() -> void:
		toggle_pause()
		return_to_level_editor()
	)
	pm_vbox.add_child(_pause_return_editor_btn)

	var pm_ctrl := Label.new()
	pm_ctrl.name = "PauseControlsLabel"
	pm_ctrl.text = """CONTROLS
WASD + Shift : Walk / Sprint
Space : Jump / Vault / Mantle
C (In Air) : Shootdodge Dive -> Floor Shoot
Crouch + Walk to Wall : Auto-Cover (Pull Away to Exit)
Shift + Tap C : Combat Roll | Shift + Hold C : Slide -> Crawl
Double-Tap RMB : Swap Shoulder (L / R)
Q / Tab : COOL (Slow-Mo + Enemy X-Ray | Kills Refill)
V : Grab / Throw Bat, Knife & Props | Tap E : Smart Heal / Armor | Hold E : Weapon Wheel
1-5 : Firearms / Frag | LMB : Fire / Throw Held / Hurl Empty Mag (0 Ammo)
R : Reload | MMB : Quick Grenade | Scroll : Zoom
F : Grab Meatshield (<=80 HP) / Hold F : Choke
C (Holding Shield) : Neck Snap | G : Throw / Takedown (Low HP)
F2 : Start Level Mode | F3 : Free Roam | F4 : Rina's Apartment | T : Spawn Enemy"""
	pm_vbox.add_child(pm_ctrl)

	var opt_scroll := ScrollContainer.new()
	opt_scroll.name = "PauseOptionsScroll"
	opt_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	opt_scroll.custom_minimum_size = Vector2(560.0, 480.0)
	opt_scroll.visible = false
	pm_root.add_child(opt_scroll)

	var opt_vbox := VBoxContainer.new()
	opt_vbox.name = "PauseOptionsBox"
	opt_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_vbox.add_theme_constant_override("separation", 8)
	opt_scroll.add_child(opt_vbox)
	_pause_options_box = opt_scroll as Control

	var opt_title := Label.new()
	opt_title.text = "AUDIO & GRAPHICS OPTIONS"
	opt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	opt_title.add_theme_font_size_override("font_size", 22)
	opt_vbox.add_child(opt_title)

	var m_row := HBoxContainer.new()
	var m_lbl := Label.new()
	m_lbl.text = "Music Volume"
	m_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	_music_vol_slider = HSlider.new()
	_music_vol_slider.name = "MusicVolumeSlider"
	_music_vol_slider.min_value = 0.0
	_music_vol_slider.max_value = 100.0
	_music_vol_slider.step = 1.0
	_music_vol_slider.value = _music_vol_pct
	_music_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_music_vol_val_lbl = Label.new()
	_music_vol_val_lbl.custom_minimum_size = Vector2(52.0, 0.0)
	_music_vol_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_music_vol_val_lbl.text = "%d%%" % int(_music_vol_pct)
	_music_vol_slider.value_changed.connect(func(v: float) -> void: set_music_volume_percent(v))
	m_row.add_child(m_lbl)
	m_row.add_child(_music_vol_slider)
	m_row.add_child(_music_vol_val_lbl)
	opt_vbox.add_child(m_row)

	var s_row := HBoxContainer.new()
	var s_lbl := Label.new()
	s_lbl.text = "Sounds (SFX) Volume"
	s_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	_sfx_vol_slider = HSlider.new()
	_sfx_vol_slider.name = "SFXVolumeSlider"
	_sfx_vol_slider.min_value = 0.0
	_sfx_vol_slider.max_value = 100.0
	_sfx_vol_slider.step = 1.0
	_sfx_vol_slider.value = _sfx_vol_pct
	_sfx_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx_vol_val_lbl = Label.new()
	_sfx_vol_val_lbl.custom_minimum_size = Vector2(52.0, 0.0)
	_sfx_vol_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sfx_vol_val_lbl.text = "%d%%" % int(_sfx_vol_pct)
	_sfx_vol_slider.value_changed.connect(func(v: float) -> void: set_sfx_volume_percent(v))
	_sfx_vol_slider.drag_ended.connect(func(_changed: bool) -> void: SFXManager.play_2d(get_tree(), "pause_toggle", -3.0, 0.02))
	s_row.add_child(s_lbl)
	s_row.add_child(_sfx_vol_slider)
	s_row.add_child(_sfx_vol_val_lbl)
	opt_vbox.add_child(s_row)

	_music_shake_check = CheckButton.new()
	_music_shake_check.name = "MusicShakeCheck"
	_music_shake_check.text = "Music-Synced Camera Shake"
	_music_shake_check.button_pressed = music_shake_enabled
	_music_shake_check.toggled.connect(func(on: bool) -> void:
		music_shake_enabled = on
		_save_audio_settings()
	)
	opt_vbox.add_child(_music_shake_check)

	_own_music_check = CheckButton.new()
	_own_music_check.name = "OwnMusicModeCheck"
	_own_music_check.text = "Own Music Mode (Sync Lights to Background Audio)"
	_own_music_check.button_pressed = own_music_mode_enabled
	_own_music_check.toggled.connect(func(on: bool) -> void: set_own_music_mode(on))
	opt_vbox.add_child(_own_music_check)

	var om_row := HBoxContainer.new()
	var om_lbl := Label.new()
	om_lbl.text = "Own Music Sync Gain"
	om_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	_own_music_sens_slider = HSlider.new()
	_own_music_sens_slider.name = "OwnMusicSensitivitySlider"
	_own_music_sens_slider.min_value = 50.0
	_own_music_sens_slider.max_value = 250.0
	_own_music_sens_slider.step = 5.0
	_own_music_sens_slider.value = own_music_sensitivity_pct
	_own_music_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_own_music_sens_val_lbl = Label.new()
	_own_music_sens_val_lbl.custom_minimum_size = Vector2(52.0, 0.0)
	_own_music_sens_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_own_music_sens_val_lbl.text = "%d%%" % int(own_music_sensitivity_pct)
	_own_music_sens_slider.value_changed.connect(func(v: float) -> void: set_own_music_sensitivity_percent(v))
	om_row.add_child(om_lbl); om_row.add_child(_own_music_sens_slider); om_row.add_child(_own_music_sens_val_lbl)
	opt_vbox.add_child(om_row)

	var om_stat_row := HBoxContainer.new()
	_own_music_status_lbl = Label.new()
	_own_music_status_lbl.text = "BG Audio: OFF"
	_own_music_status_lbl.custom_minimum_size = Vector2(150.0, 0.0)
	_own_music_status_lbl.add_theme_font_size_override("font_size", 12)
	var om_bg := ColorRect.new()
	om_bg.color = Color(0.10, 0.12, 0.18, 0.95)
	om_bg.custom_minimum_size = Vector2(0.0, 14.0)
	om_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	om_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_own_music_meter_fill = ColorRect.new()
	_own_music_meter_fill.color = Color(0.20, 0.95, 1.0, 1.0)
	_own_music_meter_fill.anchor_top = 0.0; _own_music_meter_fill.anchor_bottom = 1.0
	_own_music_meter_fill.anchor_left = 0.0; _own_music_meter_fill.anchor_right = 0.0
	om_bg.add_child(_own_music_meter_fill)
	om_stat_row.add_child(_own_music_status_lbl); om_stat_row.add_child(om_bg)
	opt_vbox.add_child(om_stat_row)

	var gfx_hdr := Label.new()
	gfx_hdr.text = "── GRAPHICS & PERFORMANCE ──"
	gfx_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gfx_hdr.add_theme_font_size_override("font_size", 16)
	gfx_hdr.add_theme_color_override("font_color", Color(0.35, 0.90, 1.0))
	opt_vbox.add_child(gfx_hdr)

	var pre_row := HBoxContainer.new()
	var pre_lbl := Label.new()
	pre_lbl.text = "Quality Preset"
	pre_lbl.custom_minimum_size = Vector2(165.0, 0.0)
	_gfx_preset_opt = OptionButton.new()
	_gfx_preset_opt.name = "GraphicsPresetOption"
	_gfx_preset_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gfx_preset_opt.add_item("LOW (Max FPS)", 0)
	_gfx_preset_opt.add_item("MEDIUM (Balanced)", 1)
	_gfx_preset_opt.add_item("HIGH (Shadows + Rim + AO)", 2)
	_gfx_preset_opt.selected = gfx_preset
	_gfx_preset_opt.item_selected.connect(func(idx: int) -> void: set_graphics_preset(idx))
	pre_row.add_child(pre_lbl); pre_row.add_child(_gfx_preset_opt)
	opt_vbox.add_child(pre_row)

	var crt_row := HBoxContainer.new()
	var crt_lbl := Label.new()
	crt_lbl.text = "Retro CRT TV Look"
	crt_lbl.custom_minimum_size = Vector2(165.0, 0.0)
	_gfx_crt_opt = OptionButton.new()
	_gfx_crt_opt.name = "RetroCRTOption"
	_gfx_crt_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gfx_crt_opt.add_item("OFF (Clean Digital)", 0)
	_gfx_crt_opt.add_item("SUBTLE (Soft RGB)", 1)
	_gfx_crt_opt.add_item("RETRO TV (RGB + Blur)", 2)
	_gfx_crt_opt.add_item("HEAVY VHS / CRT", 3)
	_gfx_crt_opt.selected = retro_crt_level
	_gfx_crt_opt.item_selected.connect(func(idx: int) -> void:
		retro_crt_level = clampi(idx, 0, 3)
		_save_audio_settings()
	)
	crt_row.add_child(crt_lbl); crt_row.add_child(_gfx_crt_opt)
	opt_vbox.add_child(crt_row)

	var euph_row := HBoxContainer.new()
	var euph_lbl := Label.new()
	euph_lbl.text = "Euphoria Physics SDK"
	euph_lbl.custom_minimum_size = Vector2(165.0, 0.0)
	_gfx_euphoria_opt = OptionButton.new()
	_gfx_euphoria_opt.name = "EuphoriaPresetOption"
	_gfx_euphoria_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gfx_euphoria_opt.add_item("GTA IV Classic (Heavy Balance)", 0)
	_gfx_euphoria_opt.add_item("Max Payne 3 (Snap Shootdodge)", 1)
	_gfx_euphoria_opt.add_item("Hyper Euphoria (Dramatic Grab/Flail)", 2)
	_gfx_euphoria_opt.selected = euphoria_preset
	_gfx_euphoria_opt.item_selected.connect(func(idx: int) -> void:
		euphoria_preset = clampi(idx, 0, 2)
		EuphoriaSDKScript.set_active_preset(euphoria_preset)
		_save_audio_settings()
	)
	euph_row.add_child(euph_lbl); euph_row.add_child(_gfx_euphoria_opt)
	opt_vbox.add_child(euph_row)

	_gfx_shadows_chk = CheckButton.new()
	_gfx_shadows_chk.name = "ShadowsCheck"
	_gfx_shadows_chk.text = "Dynamic Shadows (Wall Light Culling)"
	_gfx_shadows_chk.button_pressed = gfx_shadows_enabled
	_gfx_shadows_chk.toggled.connect(func(on: bool) -> void:
		gfx_shadows_enabled = on; apply_graphics_settings(); _save_audio_settings()
	)
	opt_vbox.add_child(_gfx_shadows_chk)

	_gfx_rim_chk = CheckButton.new()
	_gfx_rim_chk.name = "RimLightingCheck"
	_gfx_rim_chk.text = "Rim Lighting (Characters & Architecture)"
	_gfx_rim_chk.button_pressed = gfx_rim_enabled
	_gfx_rim_chk.toggled.connect(func(on: bool) -> void:
		gfx_rim_enabled = on; apply_graphics_settings(); _save_audio_settings()
	)
	opt_vbox.add_child(_gfx_rim_chk)

	_gfx_ao_chk = CheckButton.new()
	_gfx_ao_chk.name = "AmbientOcclusionCheck"
	_gfx_ao_chk.text = "Ambient Occlusion (SSAO)"
	_gfx_ao_chk.button_pressed = gfx_ao_enabled
	_gfx_ao_chk.toggled.connect(func(on: bool) -> void:
		gfx_ao_enabled = on; apply_graphics_settings(); _save_audio_settings()
	)
	opt_vbox.add_child(_gfx_ao_chk)

	_gfx_bloom_chk = CheckButton.new()
	_gfx_bloom_chk.name = "BloomGlowCheck"
	_gfx_bloom_chk.text = "Neon Bloom & Glow"
	_gfx_bloom_chk.button_pressed = gfx_bloom_enabled
	_gfx_bloom_chk.toggled.connect(func(on: bool) -> void:
		gfx_bloom_enabled = on; apply_graphics_settings(); _save_audio_settings()
	)
	opt_vbox.add_child(_gfx_bloom_chk)

	var amb_row := HBoxContainer.new()
	var amb_lbl := Label.new()
	amb_lbl.text = "Ambient Lighting"
	amb_lbl.custom_minimum_size = Vector2(165.0, 0.0)
	_gfx_ambient_slider = HSlider.new()
	_gfx_ambient_slider.name = "AmbientSlider"
	_gfx_ambient_slider.min_value = 10.0; _gfx_ambient_slider.max_value = 100.0; _gfx_ambient_slider.step = 2.0
	_gfx_ambient_slider.value = gfx_ambient_pct
	_gfx_ambient_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gfx_ambient_lbl = Label.new()
	_gfx_ambient_lbl.custom_minimum_size = Vector2(52.0, 0.0)
	_gfx_ambient_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gfx_ambient_lbl.text = "%d%%" % int(gfx_ambient_pct)
	_gfx_ambient_slider.value_changed.connect(func(v: float) -> void:
		gfx_ambient_pct = v
		if _gfx_ambient_lbl != null: _gfx_ambient_lbl.text = "%d%%" % roundi(v)
		apply_graphics_settings(); _save_audio_settings()
	)
	amb_row.add_child(amb_lbl); amb_row.add_child(_gfx_ambient_slider); amb_row.add_child(_gfx_ambient_lbl)
	opt_vbox.add_child(amb_row)

	var cul_row := HBoxContainer.new()
	var cul_lbl := Label.new()
	cul_lbl.text = "Item & FX Cull Dist"
	cul_lbl.custom_minimum_size = Vector2(165.0, 0.0)
	_gfx_cull_slider = HSlider.new()
	_gfx_cull_slider.name = "CullDistanceSlider"
	_gfx_cull_slider.min_value = 12.0; _gfx_cull_slider.max_value = 48.0; _gfx_cull_slider.step = 2.0
	_gfx_cull_slider.value = gfx_cull_dist
	_gfx_cull_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gfx_cull_lbl = Label.new()
	_gfx_cull_lbl.custom_minimum_size = Vector2(52.0, 0.0)
	_gfx_cull_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gfx_cull_lbl.text = "%dm" % int(gfx_cull_dist)
	_gfx_cull_slider.value_changed.connect(func(v: float) -> void:
		gfx_cull_dist = v
		if _gfx_cull_lbl != null: _gfx_cull_lbl.text = "%dm" % roundi(v)
		apply_graphics_settings(); _save_audio_settings()
	)
	cul_row.add_child(cul_lbl); cul_row.add_child(_gfx_cull_slider); cul_row.add_child(_gfx_cull_lbl)
	opt_vbox.add_child(cul_row)

	var btn_back := Button.new()
	btn_back.text = "Back"
	btn_back.pressed.connect(func() -> void:
		if _pause_options_box != null:
			_pause_options_box.visible = false
		if _pause_main_box != null:
			_pause_main_box.visible = true
	)
	opt_vbox.add_child(btn_back)

	hud.add_child(_pause_menu)


func _setup_mode_and_meatshield_hud() -> void:
	var tel_vbox := get_node_or_null("HUD/TelemetryPanel/VBox") as VBoxContainer
	if tel_vbox != null:
		_mode_label = Label.new()
		_mode_label.name = "ModeLabel"
		_mode_label.text = "MODE: FREE ROAM"
		tel_vbox.add_child(_mode_label)
		tel_vbox.move_child(_mode_label, 0)

	var ctrl_vbox := get_node_or_null("HUD/ControlsPanel/VBox") as VBoxContainer
	if ctrl_vbox != null:
		var btn_row := HBoxContainer.new()
		btn_row.name = "ModeButtons"
		var start_btn := Button.new()
		start_btn.text = "Start Level (F2)"
		start_btn.focus_mode = Control.FOCUS_NONE
		start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		start_btn.pressed.connect(func() -> void: start_level_mode(1))
		var free_btn := Button.new()
		free_btn.text = "Free Roam (F3)"
		free_btn.focus_mode = Control.FOCUS_NONE
		free_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		free_btn.pressed.connect(start_free_roam_mode)
		btn_row.add_child(start_btn)
		btn_row.add_child(free_btn)
		ctrl_vbox.add_child(btn_row)

	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		_level_banner = PanelContainer.new()
		_level_banner.name = "LevelBanner"
		_level_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_level_banner.offset_left = -260.0
		_level_banner.offset_right = 260.0
		_level_banner.offset_top = 24.0
		_level_banner.offset_bottom = 84.0
		_level_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_level_banner.visible = false
		_level_banner_label = Label.new()
		_level_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_level_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_level_banner_label.add_theme_font_size_override("font_size", 22)
		_level_banner.add_child(_level_banner_label)
		hud.add_child(_level_banner)

		_meatshield_prompt = Label.new()
		_meatshield_prompt.name = "MeatshieldPrompt"
		_meatshield_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_meatshield_prompt.offset_left = -320.0
		_meatshield_prompt.offset_right = 320.0
		_meatshield_prompt.offset_top = -78.0
		_meatshield_prompt.offset_bottom = -38.0
		_meatshield_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_meatshield_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_meatshield_prompt.add_theme_font_size_override("font_size", 18)
		_meatshield_prompt.add_theme_color_override("font_color", Color(1.0, 0.90, 0.35, 0.98))
		_meatshield_prompt.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
		_meatshield_prompt.add_theme_constant_override("outline_size", 4)
		_meatshield_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_meatshield_prompt.visible = false
		hud.add_child(_meatshield_prompt)


func _make_hud_panel_style(bg_alpha: float = 0.58) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.09, bg_alpha)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.14)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func _setup_minimal_hud() -> void:
	var tel_panel := get_node_or_null("HUD/TelemetryPanel") as Control
	if tel_panel != null:
		tel_panel.visible = false
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		return

	_minimal_hud = Control.new()
	_minimal_hud.name = "MinimalHUD"
	_minimal_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_minimal_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_minimal_hud)

	# 1. Top-Center Minimal Status Pill
	var top_pill := PanelContainer.new()
	top_pill.name = "TopStatusPill"
	top_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_pill.offset_left = -160.0
	top_pill.offset_right = 160.0
	top_pill.offset_top = 14.0
	top_pill.offset_bottom = 44.0
	top_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_pill.add_theme_stylebox_override("panel", _make_hud_panel_style(0.48))
	_minimal_hud.add_child(top_pill)

	var top_hbox := HBoxContainer.new()
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hbox.add_theme_constant_override("separation", 10)
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_pill.add_child(top_hbox)

	_top_status_label = Label.new()
	_top_status_label.text = "FREE ROAM  â€¢  0 HOSTILES"
	_top_status_label.add_theme_font_size_override("font_size", 13)
	_top_status_label.add_theme_color_override("font_color", Color(0.92, 0.95, 0.99, 0.92))
	top_hbox.add_child(_top_status_label)

	_top_stealth_label = Label.new()
	_top_stealth_label.text = ""
	_top_stealth_label.add_theme_font_size_override("font_size", 12)
	_top_stealth_label.visible = false
	top_hbox.add_child(_top_stealth_label)

	# 2. Bottom-Left Vitals Cluster
	var vitals := PanelContainer.new()
	vitals.name = "VitalsHUD"
	vitals.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	vitals.offset_left = 22.0
	vitals.offset_right = 266.0
	vitals.offset_top = -94.0
	vitals.offset_bottom = -20.0
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.add_theme_stylebox_override("panel", _make_hud_panel_style(0.56))
	_minimal_hud.add_child(vitals)

	var v_col := VBoxContainer.new()
	v_col.add_theme_constant_override("separation", 5)
	v_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.add_child(v_col)

	var arm_row := HBoxContainer.new()
	arm_row.add_theme_constant_override("separation", 8)
	arm_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_col.add_child(arm_row)

	var arm_bg := ColorRect.new()
	arm_bg.custom_minimum_size = Vector2(168.0, 7.0)
	arm_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arm_bg.color = Color(1.0, 1.0, 1.0, 0.14)
	arm_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arm_row.add_child(arm_bg)

	_vitals_armor_fill = ColorRect.new()
	_vitals_armor_fill.size = Vector2(0.0, 7.0)
	_vitals_armor_fill.color = Color(0.24, 0.72, 1.0, 0.96)
	_vitals_armor_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arm_bg.add_child(_vitals_armor_fill)

	_vitals_armor_text = Label.new()
	_vitals_armor_text.text = "SHD 0"
	_vitals_armor_text.add_theme_font_size_override("font_size", 11)
	_vitals_armor_text.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0, 0.95))
	arm_row.add_child(_vitals_armor_text)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_col.add_child(hp_row)

	var hp_bg := ColorRect.new()
	hp_bg.custom_minimum_size = Vector2(168.0, 9.0)
	hp_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_bg.color = Color(1.0, 1.0, 1.0, 0.14)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(hp_bg)

	_vitals_hp_fill = ColorRect.new()
	_vitals_hp_fill.size = Vector2(168.0, 9.0)
	_vitals_hp_fill.color = Color(0.94, 0.96, 0.98, 0.95)
	_vitals_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(_vitals_hp_fill)

	_vitals_hp_text = Label.new()
	_vitals_hp_text.text = "100"
	_vitals_hp_text.custom_minimum_size = Vector2(36.0, 0.0)
	_vitals_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vitals_hp_text.add_theme_font_size_override("font_size", 15)
	_vitals_hp_text.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.95))
	hp_row.add_child(_vitals_hp_text)

	var bt_bg := ColorRect.new()
	bt_bg.custom_minimum_size = Vector2(216.0, 4.0)
	bt_bg.color = Color(0.25, 0.65, 0.95, 0.16)
	bt_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_col.add_child(bt_bg)

	_vitals_bt_fill = ColorRect.new()
	_vitals_bt_fill.size = Vector2(216.0, 4.0)
	_vitals_bt_fill.color = Color(0.32, 0.82, 1.0, 0.92)
	_vitals_bt_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bt_bg.add_child(_vitals_bt_fill)

	var pill_row := HBoxContainer.new()
	pill_row.add_theme_constant_override("separation", 12)
	pill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_col.add_child(pill_row)

	_vitals_medkit_pill = Label.new()
	_vitals_medkit_pill.text = "[E] +3"
	_vitals_medkit_pill.add_theme_font_size_override("font_size", 12)
	_vitals_medkit_pill.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68, 0.92))
	pill_row.add_child(_vitals_medkit_pill)

	_vitals_grenade_pill = Label.new()
	_vitals_grenade_pill.text = "FRAG RDY"
	_vitals_grenade_pill.add_theme_font_size_override("font_size", 12)
	_vitals_grenade_pill.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42, 0.92))
	pill_row.add_child(_vitals_grenade_pill)

	_vitals_shoulder_pill = Label.new()
	_vitals_shoulder_pill.text = "SH: R"
	_vitals_shoulder_pill.add_theme_font_size_override("font_size", 12)
	_vitals_shoulder_pill.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92, 0.78))
	pill_row.add_child(_vitals_shoulder_pill)

	# 3. Bottom-Right Weapon Cluster
	var w_panel := PanelContainer.new()
	w_panel.name = "WeaponHUD"
	w_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	w_panel.offset_left = -258.0
	w_panel.offset_right = -22.0
	w_panel.offset_top = -98.0
	w_panel.offset_bottom = -20.0
	w_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_panel.add_theme_stylebox_override("panel", _make_hud_panel_style(0.56))
	_minimal_hud.add_child(w_panel)

	var w_col := VBoxContainer.new()
	w_col.add_theme_constant_override("separation", 4)
	w_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_panel.add_child(w_col)

	var ammo_row := HBoxContainer.new()
	ammo_row.alignment = BoxContainer.ALIGNMENT_END
	ammo_row.add_theme_constant_override("separation", 8)
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_col.add_child(ammo_row)

	_weapon_name_label = Label.new()
	_weapon_name_label.text = "PISTOL"
	_weapon_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_weapon_name_label.add_theme_font_size_override("font_size", 13)
	_weapon_name_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92, 0.88))
	ammo_row.add_child(_weapon_name_label)

	_weapon_mag_label = Label.new()
	_weapon_mag_label.text = "12"
	_weapon_mag_label.add_theme_font_size_override("font_size", 24)
	_weapon_mag_label.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0, 0.98))
	ammo_row.add_child(_weapon_mag_label)

	_weapon_reserve_label = Label.new()
	_weapon_reserve_label.text = "/ âˆž"
	_weapon_reserve_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_weapon_reserve_label.add_theme_font_size_override("font_size", 14)
	_weapon_reserve_label.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82, 0.82))
	ammo_row.add_child(_weapon_reserve_label)

	_weapon_reload_bg = ColorRect.new()
	_weapon_reload_bg.custom_minimum_size = Vector2(210.0, 3.0)
	_weapon_reload_bg.color = Color(1.0, 1.0, 1.0, 0.16)
	_weapon_reload_bg.visible = false
	_weapon_reload_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_col.add_child(_weapon_reload_bg)

	_weapon_reload_fill = ColorRect.new()
	_weapon_reload_fill.size = Vector2(0.0, 3.0)
	_weapon_reload_fill.color = Color(1.0, 0.82, 0.28, 0.96)
	_weapon_reload_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_reload_bg.add_child(_weapon_reload_fill)

	var pips_row := HBoxContainer.new()
	pips_row.alignment = BoxContainer.ALIGNMENT_END
	pips_row.add_theme_constant_override("separation", 10)
	pips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_col.add_child(pips_row)
	_weapon_pips.clear()
	for i in range(1, 6):
		var pip := Label.new()
		pip.text = str(i)
		pip.add_theme_font_size_override("font_size", 12)
		pip.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88, 0.8))
		pips_row.add_child(pip)
		_weapon_pips.append(pip)

	# 4. Minimal Takedown / Neck-Snap Reward Toast
	_reward_toast = Label.new()
	_reward_toast.name = "RewardToast"
	_reward_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_reward_toast.offset_left = -260.0
	_reward_toast.offset_right = 260.0
	_reward_toast.offset_top = -124.0
	_reward_toast.offset_bottom = -94.0
	_reward_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reward_toast.add_theme_font_size_override("font_size", 15)
	_reward_toast.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68, 0.98))
	_reward_toast.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	_reward_toast.add_theme_constant_override("outline_size", 3)
	_reward_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_toast.visible = false
	_minimal_hud.add_child(_reward_toast)

	_throw_prompt_label = Label.new()
	_throw_prompt_label.name = "ThrowPromptLabel"
	_throw_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_throw_prompt_label.offset_left = -260.0
	_throw_prompt_label.offset_right = 260.0
	_throw_prompt_label.offset_top = -164.0
	_throw_prompt_label.offset_bottom = -134.0
	_throw_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_throw_prompt_label.add_theme_font_size_override("font_size", 16)
	_throw_prompt_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.36, 0.98))
	_throw_prompt_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.94))
	_throw_prompt_label.add_theme_constant_override("outline_size", 3)
	_throw_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_throw_prompt_label.visible = false
	_minimal_hud.add_child(_throw_prompt_label)

	_desperation_label = Label.new()
	_desperation_label.name = "DesperationLabel"
	_desperation_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_desperation_label.offset_left = -360.0
	_desperation_label.offset_right = 360.0
	_desperation_label.offset_top = 62.0
	_desperation_label.offset_bottom = 94.0
	_desperation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desperation_label.text = "âš  NO AMMO â€” [LMB] HURL EMPTY MAG / [V] THROW PROP / SLIDE -> [G] TAKEDOWN!"
	_desperation_label.add_theme_font_size_override("font_size", 15)
	_desperation_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.18, 1.0))
	_desperation_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.96))
	_desperation_label.add_theme_constant_override("outline_size", 4)
	_desperation_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desperation_label.visible = false
	_minimal_hud.add_child(_desperation_label)


func _setup_death_monochrome_ui() -> void:
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		return

	_death_mono_overlay = ColorRect.new()
	_death_mono_overlay.name = "DeathMonochromeOverlay"
	_death_mono_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_mono_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dsh := Shader.new()
	dsh.code = """
shader_type canvas_item;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	if (intensity <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec3 src = texture(SCREEN_TEXTURE, UV).rgb;
		float lum = dot(src, vec3(0.299, 0.587, 0.114));
		float contrast_lum = clamp((lum - 0.5) * 1.24 + 0.44, 0.0, 1.0);
		vec3 mono = vec3(contrast_lum);
		vec2 d = UV - vec2(0.5);
		float vig = smoothstep(0.22, 0.88, length(d) * 1.25);
		mono *= (1.0 - vig * 0.55 * intensity);
		vec3 out_col = mix(src, mono, intensity);
		COLOR = vec4(out_col, intensity);
	}
}
"""
	var dmat := ShaderMaterial.new()
	dmat.shader = dsh
	dmat.set_shader_parameter("intensity", 0.0)
	_death_mono_overlay.material = dmat
	hud.add_child(_death_mono_overlay)
	if respawn_banner != null:
		hud.move_child(_death_mono_overlay, maxi(0, respawn_banner.get_index()))

	if respawn_banner != null:
		var old_lbl := respawn_banner.get_node_or_null("Label") as Label
		if old_lbl != null:
			old_lbl.visible = false
		respawn_banner.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
		respawn_banner.anchor_top = 0.5
		respawn_banner.anchor_bottom = 0.5
		respawn_banner.offset_left = 0.0
		respawn_banner.offset_right = 0.0
		respawn_banner.offset_top = -105.0
		respawn_banner.offset_bottom = 105.0
		if respawn_banner is PanelContainer:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.02, 0.02, 0.03, 0.78)
			sb.border_color = Color(0.65, 0.06, 0.08, 0.55)
			sb.border_width_top = 1
			sb.border_width_bottom = 1
			(respawn_banner as PanelContainer).add_theme_stylebox_override("panel", sb)

		var d_vbox := VBoxContainer.new()
		d_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		d_vbox.add_theme_constant_override("separation", 10)
		d_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		respawn_banner.add_child(d_vbox)

		_death_title_lbl = Label.new()
		_death_title_lbl.name = "DeathTitle"
		_death_title_lbl.text = "Y O U   D I E D"
		_death_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_death_title_lbl.add_theme_font_size_override("font_size", 52)
		_death_title_lbl.add_theme_color_override("font_color", Color(0.84, 0.10, 0.12, 0.98))
		_death_title_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		_death_title_lbl.add_theme_constant_override("outline_size", 5)
		d_vbox.add_child(_death_title_lbl)

		var line := ColorRect.new()
		line.custom_minimum_size = Vector2(360.0, 2.0)
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		line.color = Color(0.75, 0.10, 0.12, 0.75)
		d_vbox.add_child(line)

		_death_sub_lbl = Label.new()
		_death_sub_lbl.name = "DeathSub"
		_death_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_death_sub_lbl.add_theme_font_size_override("font_size", 14)
		_death_sub_lbl.add_theme_color_override("font_color", Color(0.82, 0.82, 0.84, 0.82))
		d_vbox.add_child(_death_sub_lbl)

		_death_prompt_lbl = Label.new()
		_death_prompt_lbl.name = "DeathPrompt"
		_death_prompt_lbl.text = "[R]  OR  [SPACE]   RESPAWN"
		_death_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_death_prompt_lbl.add_theme_font_size_override("font_size", 17)
		_death_prompt_lbl.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95, 0.92))
		d_vbox.add_child(_death_prompt_lbl)


func _clear_all_enemies_and_gibs() -> void:
	if enemies_root != null:
		for child in enemies_root.get_children().duplicate():
			if child is EnemyAI and squad_coordinator != null:
				squad_coordinator.unregister_enemy(child)
			child.queue_free()
	for prop in get_tree().get_nodes_in_group("physics_props"):
		var pn: String = String(prop.name)
		if "SeveredGib_" in pn or "GoreChunk_" in pn:
			prop.queue_free()
	for pk in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(pk):
			pk.queue_free()
	if _civilians_root != null:
		for civ in _civilians_root.get_children().duplicate():
			_civilians_root.remove_child(civ)
			civ.queue_free()
	BloodVFX.clear_decals()


func _spawn_map_medkits(count: int = 5) -> void:
	var pts: Array[Vector3] = []
	for m in get_tree().get_nodes_in_group("medkit_spawns"):
		if m is Node3D:
			pts.append((m as Node3D).global_position)
	if pts.is_empty():
		for p in last_stage_info.get("medkit_spots", []):
			pts.append(p as Vector3)
	for i in range(mini(count, pts.size())):
		var pk := PickupItemScript.new()
		pk.pickup_type = PickupItemScript.PickupType.MEDKIT
		pk.medkit_amount = 1
		add_child(pk)
		pk.global_position = pts[i]


func _spawn_map_armor_pickups(count: int = 2) -> void:
	var pts: Array = last_stage_info.get("armor_spots", [])
	for i in range(mini(count, pts.size())):
		var pk := PickupItemScript.new()
		pk.pickup_type = PickupItemScript.PickupType.ARMOR
		pk.armor_amount = 35
		add_child(pk)
		pk.global_position = pts[i] as Vector3


func is_position_in_bounds(pos: Vector3, margin: float = 0.0) -> bool:
	var b_min: Vector3 = last_stage_info.get("bounds_min", Vector3(-32.0, -2.0, -32.0))
	var b_max: Vector3 = last_stage_info.get("bounds_max", Vector3(32.0, 24.0, 32.0))
	return (
		pos.x >= b_min.x - margin and pos.x <= b_max.x + margin
		and pos.y >= b_min.y - margin and pos.y <= b_max.y + margin
		and pos.z >= b_min.z - margin and pos.z <= b_max.z + margin
	)


func clamp_spawn_to_arena(pos: Vector3) -> Vector3:
	var b_min: Vector3 = last_stage_info.get("bounds_min", Vector3(-32.0, -2.0, -32.0))
	var b_max: Vector3 = last_stage_info.get("bounds_max", Vector3(32.0, 16.0, 32.0))
	var is_custom: bool = bool(last_stage_info.get("custom_level", false))
	var pad_xz: float = 0.55 if is_custom else 1.5
	var res := Vector3(
		clampf(pos.x, b_min.x + pad_xz, b_max.x - pad_xz),
		clampf(pos.y, b_min.y + 0.04, b_max.y - 0.5) if is_custom else maxf(pos.y, 0.08),
		clampf(pos.z, b_min.z + pad_xz, b_max.z - pad_xz)
	)
	if is_custom:
		var space := get_world_3d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(res + Vector3(0.0, 0.65, 0.0), res + Vector3(0.0, -1.8, 0.0), 1)
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				return (hit["position"] as Vector3) + Vector3(0.0, 0.04, 0.0)
		return res
	if nav_region != null:
		var nav_map: RID = nav_region.get_navigation_map()
		if NavigationServer3D.map_get_iteration_id(nav_map) != 0:
			var np: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, res)
			if is_position_in_bounds(np, -0.8) and Vector2(np.x - res.x, np.z - res.z).length() <= 4.0:
				res = np + Vector3(0.0, 0.05, 0.0)
	return res


func _get_round_spawn_markers(round_num: int) -> Array[Marker3D]:
	var matched: Array[Marker3D] = []
	var all_m: Array[Marker3D] = []
	if spawn_points_root == null:
		return matched
	for ch in spawn_points_root.get_children():
		if ch is Marker3D:
			var mk := ch as Marker3D
			all_m.append(mk)
			var mr: int = maxi(0, int(mk.get_meta("round", 0)))
			if mr == 0 or mr == round_num:
				matched.append(mk)
	return matched if not matched.is_empty() else all_m


func _spawn_round_wave(round_num: int, is_custom: bool) -> void:
	if is_custom:
		var markers: Array[Marker3D] = _get_round_spawn_markers(round_num)
		var target_c: int = markers.size()
		_level_total_enemies = target_c
		var init_b: int = mini(target_c, MAX_ENEMIES)
		_level_reinforcements_left = maxi(0, target_c - init_b)
		_level_spawn_cursor = init_b
		for i in range(init_b):
			_spawn_level_enemy_at_index(i)
	else:
		var target_count: int = 4 + current_level * 2
		_level_total_enemies = target_count
		var initial_batch: int = mini(target_count, MAX_ENEMIES)
		_level_reinforcements_left = maxi(0, target_count - initial_batch)
		_level_spawn_cursor = initial_batch
		for i in range(initial_batch):
			_spawn_level_enemy_at_index(i)


func _spawn_level_enemy_at_index(idx: int) -> void:
	if enemies_root == null or spawn_points_root == null or spawn_points_root.get_child_count() == 0:
		return
	var is_custom: bool = bool(last_stage_info.get("custom_level", false))
	var sp: Marker3D = null
	var sp_count: int = spawn_points_root.get_child_count()
	if is_custom:
		var r_markers: Array[Marker3D] = _get_round_spawn_markers(current_round)
		if not r_markers.is_empty():
			sp = r_markers[idx % r_markers.size()]
	else:
		sp = spawn_points_root.get_child((idx * 3 + current_level) % sp_count) as Marker3D
	var enemy := ENEMY_SCENE.instantiate() as EnemyAI
	enemies_root.add_child(enemy)
	var chosen_pos: Vector3 = sp.global_position if sp != null else Vector3(0.0, 0.1, -6.0)
	if not is_custom and enemy.weapon_archetype == SquadCoordinator.WeaponArchetype.SNIPER_MARKSMAN and sp_count >= 12:
		var hi_sp := spawn_points_root.get_child(8 + (idx % (sp_count - 8))) as Marker3D
		if hi_sp != null:
			chosen_pos = hi_sp.global_position
	enemy.global_position = clamp_spawn_to_arena(chosen_pos)
	if is_custom and sp != null:
		var arch_str: String = str(sp.get_meta("archetype", "auto")).to_lower()
		var arch_map := {
			"pistol": SquadCoordinator.WeaponArchetype.PISTOL_SCOUT,
			"rifle": SquadCoordinator.WeaponArchetype.SMG_ASSAULT,
			"smg": SquadCoordinator.WeaponArchetype.SMG_ASSAULT,
			"shotgun": SquadCoordinator.WeaponArchetype.SHOTGUN_BREACHER,
			"sniper": SquadCoordinator.WeaponArchetype.SNIPER_MARKSMAN,
			"melee": SquadCoordinator.WeaponArchetype.BAT_BRUISER,
		}
		if arch_map.has(arch_str):
			enemy.apply_archetype(int(arch_map[arch_str]))
	var is_standby_phase: bool = floor_phase in [FloorPhase.CLUB_LIVE, FloorPhase.ALARM_CINEMATIC, FloorPhase.ELEVATOR_TRANSIT]
	enemy.detection_level = 0.0 if is_standby_phase else 0.35
	enemy.current_floor_num = current_level
	enemy.club_standby = is_standby_phase


func start_free_roam_mode() -> void:
	_exit_menu_and_editor_states()
	game_mode = GameMode.FREE_ROAM
	floor_phase = FloorPhase.FREE_ROAM
	_level_total_enemies = 0
	_level_reinforcements_left = 0
	current_round = 1
	total_rounds = 1
	_level_clear_timer = 0.0
	_alarm_cinematic_timer = 0.0
	_alarm_flash_timer = 0.0
	_vendor_used_this_floor = false
	_close_elevator_and_extraction_ui()
	_clear_all_enemies_and_gibs()
	if squad_coordinator != null:
		squad_coordinator.melee_only_mode = false
	last_stage_info = NightclubArenaBuilder.build_procedural_nightclub(level_geometry, cover_spots_root, spawn_points_root, physics_props_root, 1, 42)
	_apply_club_theme_lighting()
	_apply_gym_materials()
	_setup_cover_spots()
	_bake_navigation_smart()
	if _music_mgr != null:
		_current_track_name = _music_mgr.play_floor_track(1, true)
	if player != null and player.weapon != null:
		player.weapon.configure_for_mode(false, false, 3)
	if player != null:
		player.combat_locked_pre_alarm = false
		player.medkit_count = 3
		player.armor_plate_count = 2
		if player.has_method("reset_for_new_level"):
			player.reset_for_new_level(last_stage_info.get("player_spawn", Vector3(0.0, 0.05, 12.0)), false, false)
	_spawn_map_medkits(4)
	_spawn_map_armor_pickups(2)
	if _level_banner != null and _level_banner_label != null:
		_level_banner_label.text = "FREE ROAM - PRESS [F2] TO ENTER THE AMBROSIA | [T] SPAWN"
		_level_banner.visible = true
		_level_banner_timer = 2.6


func start_level_mode(level_num: int = 1, keep_loadout: bool = false, force_procedural: bool = false) -> void:
	_exit_menu_and_editor_states()
	game_mode = GameMode.LEVEL_MODE
	current_level = maxi(level_num, 1)
	_level_clear_timer = 0.0
	_alarm_cinematic_timer = 0.0
	_alarm_flash_timer = 0.0
	_vendor_used_this_floor = false
	_close_elevator_and_extraction_ui()
	_clear_all_enemies_and_gibs()
	_stage_build_counter += 1
	var stage_seed: int = int(Time.get_ticks_usec()) + current_level * 7919 + _stage_build_counter * 104729
	if not keep_loadout:
		run_state.start_new_run()
	run_state.record_floor_reached(current_level)
	if squad_coordinator != null:
		squad_coordinator.melee_only_mode = false
	floor_phase = FloorPhase.CLUB_LIVE
	if not force_procedural and CustomLevelData.has_custom_level(current_level):
		var cdata: Dictionary = CustomLevelData.load_level(current_level)
		last_stage_info = CustomLevelData.build_level_into_scene(cdata, level_geometry, cover_spots_root, spawn_points_root, physics_props_root, stage_seed, {"hide_ceiling": false, "editor_mode": false, "stitch_rooms": true})
	else:
		last_stage_info = NightclubArenaBuilder.build_procedural_nightclub(level_geometry, cover_spots_root, spawn_points_root, physics_props_root, current_level, stage_seed)
	_apply_club_theme_lighting()
	_apply_gym_materials()
	_setup_cover_spots()
	_bake_navigation_smart()
	if _music_mgr != null:
		_music_mgr.set_elevator_mode(false)
		_current_track_name = _music_mgr.play_floor_track(current_level, false)
	if player != null and player.weapon != null:
		player.weapon.configure_for_mode(true, not keep_loadout, current_level)
	if player != null:
		_sync_player_run_buffs(not keep_loadout)
		player.combat_locked_pre_alarm = true
		if not keep_loadout:
			player.medkit_count = 1
			player.armor_plate_count = 1
		if player.has_method("reset_for_new_level"):
			player.reset_for_new_level(last_stage_info.get("player_spawn", Vector3(0.0, 0.05, 12.0)), keep_loadout, keep_loadout)

	var custom_civ_count: int = (last_stage_info.get("dance_floor_spots", []) as Array).size() * 3 if bool(last_stage_info.get("custom_level", false)) else (14 + mini(current_level * 2, 8))
	_spawn_club_civilians(custom_civ_count)
	_spawn_club_loot_stashes()

	current_round = 1
	total_rounds = clampi(int(last_stage_info.get("rounds_count", 1)), 1, 10)
	_spawn_round_wave(1, bool(last_stage_info.get("custom_level", false)))
	_spawn_map_medkits(3)
	_spawn_map_armor_pickups(2)

	var theme_name: String = str(last_stage_info.get("theme_name", "NEON OVERDRIVE"))
	if _level_banner != null and _level_banner_label != null:
		var fp: Vector2 = last_stage_info.get("footprint", Vector2(36.0, 36.0))
		_level_banner_label.text = "AMBROSIA B%dF - %s (%dx%dm) - TRIGGER ALARM [E]" % [current_level, theme_name, int(fp.x), int(fp.y)]
		_level_banner.visible = true
		_level_banner_timer = 3.2
	show_producer_comms(_get_floor_intro_comms(current_level, theme_name), 6.5)


func on_player_died_in_level() -> void:
	if _playtesting_editor_level:
		return_to_level_editor()
		return
	if game_mode == GameMode.LEVEL_MODE:
		var lost: Dictionary = run_state.on_run_death()
		if _reward_toast != null:
			_reward_toast.text = "LOST $%d & %d PARTS IN THE AMBROSIA!" % [int(lost["lost_money"]), int(lost["lost_parts"])]
			_reward_toast.modulate = Color(1.0, 0.28, 0.24, 1.0)
			_reward_toast.visible = true
			_reward_toast_timer = 3.0
		start_level_mode(1, false)


func spawn_enemy_in_front_of_player() -> void:
	if enemies_root == null:
		return

	# Cap ONLY living enemies; never despawn dead corpses so they remain persistent & interactable.
	var living: Array[EnemyAI] = []
	for child in enemies_root.get_children():
		if child is EnemyAI and (child as EnemyAI).ai_state != EnemyAI.AIState.DEAD:
			living.append(child as EnemyAI)
	if living.size() >= MAX_ENEMIES:
		living[0].queue_free()

	var spawn_pos := clamp_spawn_to_arena(_compute_spawn_position())
	var enemy := ENEMY_SCENE.instantiate() as EnemyAI
	enemies_root.add_child(enemy)
	enemy.global_position = spawn_pos


func _compute_spawn_position() -> Vector3:
	if player != null and player.camera != null:
		var fwd := -player.camera.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() > 0.01:
			fwd = fwd.normalized()
			var candidate := player.global_position + fwd * 8.0 + Vector3(randf_range(-1.5, 1.5), 2.0, randf_range(-1.5, 1.5))
			var space := get_world_3d().direct_space_state
			if space != null:
				var q := PhysicsRayQueryParameters3D.create(candidate, candidate + Vector3(0.0, -8.0, 0.0), 1)
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					return (hit["position"] as Vector3) + Vector3(0.0, 0.05, 0.0)

	if spawn_points_root != null and spawn_points_root.get_child_count() > 0:
		var marker := spawn_points_root.get_child(_spawn_index % spawn_points_root.get_child_count()) as Marker3D
		_spawn_index += 1
		if marker != null:
			return marker.global_position

	return Vector3(0.0, 0.1, -6.0)


func _on_player_hit_confirmed(is_headshot: bool) -> void:
	_crosshair_hit_timer = 0.14
	_crosshair_is_headshot = is_headshot


func _on_player_damaged(dmg: float, hit_origin: Vector3) -> void:
	_hit_indicator_origin = hit_origin
	_hit_indicator_timer = 1.15
	if not _hit_splatters.is_empty():
		var slot: Dictionary = _hit_splatters[_hit_splatter_cursor % _hit_splatters.size()]
		_hit_splatter_cursor += 1
		var tr := slot.get("rect", null) as TextureRect
		if tr != null and not _hit_splatter_textures.is_empty():
			tr.texture = _hit_splatter_textures[randi() % _hit_splatter_textures.size()]
			tr.flip_h = (randf() < 0.5)
		slot["origin"] = hit_origin
		slot["timer"] = 1.15
		slot["max_time"] = 1.15
		slot["scale_mult"] = clampf(0.82 + dmg * 0.014, 0.82, 1.28)
	_blood_hit_flash = 0.45
	_hit_chroma_spike = clampf(_hit_chroma_spike + 0.36 + dmg * 0.012, 0.0, 1.0)
	SFXManager.play_2d(get_tree(), "player_hit", -3.0, 0.05)


func _on_takedown_rewarded(source_label: String, hp_gained: int, ammo_text: String) -> void:
	if _reward_toast == null:
		return
	var parts: Array[String] = [source_label]
	if hp_gained > 0:
		parts.append("+%d HP" % hp_gained)
	if not ammo_text.is_empty():
		parts.append(ammo_text)
	_reward_toast.text = "  â€¢  ".join(parts)
	_reward_toast.modulate.a = 1.0
	_reward_toast.visible = true
	_reward_toast_timer = 1.9


func _process(delta: float) -> void:
	if player == null:
		return
	if get_tree().paused:
		if _music_mgr != null and _music_mgr.own_music_mode:
			_music_mgr.poll_own_music_preview(delta)
		_update_own_music_options_meter()
		return
	_update_own_music_options_meter()

	_update_beat_synced_lights(delta)
	_tick_fx_culling(delta)
	if floor_phase == FloorPhase.MAIN_MENU:
		if _main_menu_cam != null:
			_main_menu_orbit += delta * 0.14
			_main_menu_cam.global_position = Vector3(sin(_main_menu_orbit) * 14.5, 4.6, cos(_main_menu_orbit) * 14.5)
			_main_menu_cam.look_at(Vector3(0.0, 1.3, 0.0), Vector3.UP)
		return
	if floor_phase == FloorPhase.LEVEL_EDITOR:
		return
	_tick_club_civilians(delta)
	current_ai_accuracy_factor = get_ai_accuracy_factor()
	if _e_key_held and not _weapon_wheel_open:
		var unscaled_dt: float = delta / maxf(Engine.time_scale, 0.05)
		_e_hold_elapsed += unscaled_dt
		if _e_hold_elapsed >= 0.20:
			open_weapon_wheel()
	if _weapon_wheel_open:
		_refresh_weapon_wheel_visuals()
	if _comms_timer > 0.0 and _comms_panel != null:
		_comms_timer -= delta
		if _comms_timer <= 0.0:
			_comms_panel.visible = false

	if floor_phase == FloorPhase.ALARM_CINEMATIC:
		_tick_alarm_cinematic(delta)

	if squad_coordinator != null:
		squad_coordinator.update_player_threat(player, Input.is_action_pressed("fire"))

	var st := player.get_status_dict()
	if health_label != null:
		var regen_tag: String = " [REGEN -> 50]" if bool(st.get("regen_active", false)) else ""
		var heal_tag: String = " [HEALING]" if bool(st.get("healing", false)) else ""
		health_label.text = "HP: %d / %d%s%s" % [ceili(float(st["health"])), ceili(float(st["max_health"])), regen_tag, heal_tag]
	if bullet_time_label != null:
		bullet_time_label.text = "COOL: %d%% (%.2fx)" % [roundi(float(st["bullet_time_pct"])), Engine.time_scale]
	if state_label != null:
		state_label.text = "STATE: %s" % st["state"]
	if respawn_banner != null:
		var is_dead_now: bool = bool(st["is_dead"])
		var death_fade: float = float(st.get("death_fade", 0.0))
		respawn_banner.visible = is_dead_now
		respawn_banner.modulate.a = clampf(death_fade * 1.25, 0.0, 1.0)
		if _death_sub_lbl != null:
			_death_sub_lbl.visible = (game_mode == GameMode.LEVEL_MODE)
			_death_sub_lbl.text = "PLAYTEST FAILED — RETURNING TO LEVEL EDITOR" if _playtesting_editor_level else "LEVEL PROGRESS RESET TO LEVEL 1"
		if _death_prompt_lbl != null:
			_death_prompt_lbl.text = "[R] / [SPACE]  RETURN TO EDITOR" if _playtesting_editor_level else "[R]  OR  [SPACE]   RESPAWN"
			_death_prompt_lbl.visible = bool(st.get("can_respawn", false))
	if _playtesting_editor_level and bool(st["is_dead"]):
		_playtest_death_return_timer += delta / maxf(Engine.time_scale, 0.05)
		if _playtest_death_return_timer >= 0.85:
			_playtest_death_return_timer = 0.0
			return_to_level_editor()
			return
	else:
		_playtest_death_return_timer = 0.0
	if _death_mono_overlay != null and _death_mono_overlay.material is ShaderMaterial:
		(_death_mono_overlay.material as ShaderMaterial).set_shader_parameter("intensity", float(st.get("death_fade", 0.0)))
	if _minimal_hud != null:
		_minimal_hud.visible = not bool(st["is_dead"]) and not bool(st.get("in_takedown", false))
	if _reward_toast != null and _reward_toast_timer > 0.0:
		_reward_toast_timer -= delta
		_reward_toast.modulate.a = clampf(_reward_toast_timer / 0.45, 0.0, 1.0)
		if _reward_toast_timer <= 0.0:
			_reward_toast.visible = false
	if _pause_hint != null:
		_pause_hint.visible = not bool(st["is_dead"]) and not bool(st.get("in_takedown", false))
	if bullet_time_overlay != null and bullet_time_overlay.material is ShaderMaterial:
		(bullet_time_overlay.material as ShaderMaterial).set_shader_parameter("intensity", float(st["bullet_time_intensity"]))
	if speed_label != null:
		speed_label.text = "SPEED: %.1f m/s" % st["speed"]
	if flags_label != null:
		var aim_txt: String = "AIM" if bool(st["aiming"]) else "HIP"
		var sh_txt: String = "R" if float(st.get("shoulder_side", 1.0)) >= 0.0 else "L"
		var stealth_txt: String = squad_coordinator.get_stealth_state() if squad_coordinator != null else "HIDDEN"
		var mouse_txt: String = "CAPTURED" if bool(st["mouse_captured"]) else "FREE (ESC)"
		flags_label.text = "%s (%s) | %s | %s" % [aim_txt, sh_txt, stealth_txt, mouse_txt]
	if enemy_count_label != null and enemies_root != null:
		var alive_cnt: int = 0
		var dead_cnt: int = 0
		for child in enemies_root.get_children():
			if child is EnemyAI:
				var e_node := child as EnemyAI
				if e_node.ai_state != EnemyAI.AIState.DEAD and e_node.ai_state not in [EnemyAI.AIState.MEATSHIELD_HELD, EnemyAI.AIState.MEATSHIELD_SNAP]:
					var p_chk: Vector3 = e_node.ragdoll.get_pelvis_world_position() if e_node.ai_state == EnemyAI.AIState.RAGDOLL else e_node.global_position
					if not is_position_in_bounds(p_chk, 1.0):
						e_node.force_kill_out_of_bounds()
				if e_node.ai_state == EnemyAI.AIState.DEAD:
					dead_cnt += 1
				else:
					alive_cnt += 1
		enemy_count_label.text = "ENEMIES: %d ALIVE | %d DEAD" % [alive_cnt, dead_cnt]
		if _mode_label != null:
			if game_mode == GameMode.LEVEL_MODE:
				var r_tag: String = (" | ROUND %d/%d" % [current_round, total_rounds]) if total_rounds > 1 else ""
				_mode_label.text = "MODE: LEVEL %d%s | REMAINING: %d / %d" % [current_level, r_tag, alive_cnt + _level_reinforcements_left, _level_total_enemies]
			else:
				_mode_label.text = "MODE: FREE ROAM"
		if game_mode == GameMode.LEVEL_MODE and _level_total_enemies > 0 and floor_phase == FloorPhase.BLOODBATH:
			while _level_reinforcements_left > 0 and alive_cnt < MAX_ENEMIES:
				_spawn_level_enemy_at_index(_level_spawn_cursor)
				_level_spawn_cursor += 1
				_level_reinforcements_left -= 1
				alive_cnt += 1
			if alive_cnt == 0 and _level_reinforcements_left == 0:
				if current_round < total_rounds:
					current_round += 1
					_spawn_round_wave(current_round, bool(last_stage_info.get("custom_level", false)))
					SFXManager.play_2d(get_tree(), "alarm_siren", -6.0, 0.0)
					if _level_banner != null and _level_banner_label != null:
						_level_banner_label.text = "ROUND %d / %d  —  NEXT WAVE INBOUND!" % [current_round, total_rounds]
						_level_banner.visible = true
						_level_banner_timer = 2.8
					show_producer_comms("Wave %d of %d incoming! Stay sharp, Rina!" % [current_round, total_rounds], 4.0)
				else:
					floor_phase = FloorPhase.ELEVATOR_READY
					var cab_ready: Variant = last_stage_info.get("elevator_cabin", null)
					if cab_ready is ElevatorCabin and is_instance_valid(cab_ready):
						(cab_ready as ElevatorCabin).open_doors()
					SFXManager.play_2d(get_tree(), "elevator_ding", -1.0, 0.0)
					SFXManager.play_2d(get_tree(), "level_clear", -3.0, 0.0)
					if _level_banner != null and _level_banner_label != null:
						_level_banner_label.text = "B%dF CLEAR! WALK INTO THE SERVICE ELEVATOR" % current_level
						_level_banner.visible = true
						_level_banner_timer = 3.5
					show_producer_comms("Nice work, Rina! Step inside the Service Elevator — check the broken mirror, pick a buff, and go deeper or head up.", 6.0)
		elif floor_phase == FloorPhase.ELEVATOR_READY:
			var cab_in: Variant = last_stage_info.get("elevator_cabin", null)
			if cab_in is ElevatorCabin and is_instance_valid(cab_in) and player != null:
				if (cab_in as ElevatorCabin).is_point_inside(player.global_position):
					_enter_club_elevator()
		elif floor_phase == FloorPhase.ELEVATOR_TRANSIT:
			_elevator_transit_timer += delta
			if DisplayServer.get_name() == "headless":
				if not _elevator_transit_swapped and _elevator_transit_timer >= 0.65:
					_elevator_transit_swapped = true
					_transition_next_floor_inside_elevator()
				elif _elevator_transit_swapped and _elevator_transit_timer >= 1.55:
					_finish_elevator_transit()
			else:
				_step_staged_elevator_transit()
		elif floor_phase != FloorPhase.BLOODBATH:
			_level_clear_timer = 0.0
	if _medkit_label != null:
		_medkit_label.text = "MEDKITS: %d [E]" % int(st.get("medkit_count", 0))
	if _grenade_label != null:
		var g_cd: float = float(st.get("grenade_cooldown", 0.0))
		_grenade_label.text = "GRENADE: READY" if g_cd <= 0.0 else "GRENADE: %.1fs" % g_cd
	if _blood_hit_flash > 0.0:
		_blood_hit_flash = maxf(0.0, _blood_hit_flash - delta * 1.4)
	if _blood_overlay != null and _blood_overlay.material is ShaderMaterial:
		var hp_val: float = float(st["health"])
		var low_hp_int: float = clampf((55.0 - hp_val) / 40.0, 0.0, 1.0)
		(_blood_overlay.material as ShaderMaterial).set_shader_parameter("intensity", clampf(maxf(low_hp_int, _blood_hit_flash), 0.0, 1.0))
		if hp_val > 0.0 and hp_val <= 30.0:
			_heartbeat_timer -= delta
			if _heartbeat_timer <= 0.0:
				_heartbeat_timer = 1.0
				SFXManager.play_2d(get_tree(), "heartbeat", -4.0, 0.02)
		else:
			_heartbeat_timer = 0.0
	if _hit_chroma_spike > 0.0:
		_hit_chroma_spike = maxf(0.0, _hit_chroma_spike - delta * 1.45)
	var hp_for_chroma: float = float(st["health"])
	var low_hp_chroma: float = clampf((85.0 - hp_for_chroma) / 75.0, 0.0, 1.0)
	var low_hp_crt: float = pow(clampf((88.0 - hp_for_chroma) / 76.0, 0.0, 1.0), 1.45)
	current_crt_severity = 0.0 if bool(st["is_dead"]) else clampf(0.035 + low_hp_crt * 0.92 + _hit_chroma_spike * 0.22, 0.0, 1.0)
	current_damage_chroma = 0.0 if bool(st["is_dead"]) else clampf(maxf(low_hp_chroma * 0.88, _hit_chroma_spike) + _hit_chroma_spike * 0.42, 0.0, 1.0)
	if _gun_juice_overlay != null and _gun_juice_overlay.material is ShaderMaterial:
		var gjm := _gun_juice_overlay.material as ShaderMaterial
		gjm.set_shader_parameter("intensity", clampf(float(st.get("gun_juice", 0.0)), 0.0, 1.0))
		gjm.set_shader_parameter("damage_chroma", current_damage_chroma)
		gjm.set_shader_parameter("hit_aberration", 0.0 if bool(st["is_dead"]) else clampf(_hit_chroma_spike, 0.0, 1.0))
		gjm.set_shader_parameter("crt_severity", current_crt_severity)
		var rtv_map: Array[float] = [0.0, 0.55, 1.0, 1.45]
		gjm.set_shader_parameter("retro_tv", rtv_map[clampi(retro_crt_level, 0, 3)])
		var b_chr: float = (_music_mgr.beat_pulse * 0.45 + _music_mgr.bass_energy * 0.18) if (_music_mgr != null and not bool(st["is_dead"])) else 0.0
		gjm.set_shader_parameter("beat_chroma", clampf(b_chr, 0.0, 1.0))
	if _hit_indicator != null:
		var any_active: bool = false
		if player.camera != null and not _hit_splatters.is_empty():
			_hit_indicator_timer = maxf(0.0, _hit_indicator_timer - delta)
			var vp_sz: Vector2 = get_viewport().get_visible_rect().size
			var half: Vector2 = vp_sz * 0.5
			var base_dim: float = clampf(vp_sz.y * 0.44, 240.0, 480.0)
			var cam_fwd: Vector3 = -player.camera.global_transform.basis.z
			cam_fwd.y = 0.0
			cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() > 0.001 else Vector3.FORWARD
			var cam_right: Vector3 = Vector3(-cam_fwd.z, 0.0, cam_fwd.x)
			for slot in _hit_splatters:
				var tr := slot.get("rect", null) as TextureRect
				var t_rem: float = float(slot.get("timer", 0.0))
				if t_rem <= 0.0 or tr == null:
					if tr != null:
						tr.visible = false
					continue
				t_rem -= delta
				slot["timer"] = t_rem
				if t_rem <= 0.0:
					tr.visible = false
					continue
				var max_t: float = maxf(0.01, float(slot.get("max_time", 1.15)))
				var h_origin: Vector3 = slot.get("origin", Vector3.ZERO) as Vector3
				var to_hit: Vector3 = h_origin - player.global_position
				to_hit.y = 0.0
				var d_hit: Vector3 = to_hit.normalized() if to_hit.length_squared() > 0.001 else cam_fwd
				var v_edge := Vector2(d_hit.dot(cam_right), -d_hit.dot(cam_fwd))
				if v_edge.length_squared() < 0.0001:
					v_edge = Vector2(0.0, 1.0)
				else:
					v_edge = v_edge.normalized()
				var t_edge: float = minf(half.x / maxf(absf(v_edge.x), 0.0001), half.y / maxf(absf(v_edge.y), 0.0001))
				var edge_pt: Vector2 = half + v_edge * (t_edge + 10.0)
				var sz := Vector2(base_dim, base_dim) * float(slot.get("scale_mult", 1.0))
				tr.size = sz
				tr.pivot_offset = Vector2(sz.x * 0.5, sz.y)
				tr.position = edge_pt - tr.pivot_offset
				tr.rotation = atan2(-v_edge.x, v_edge.y)
				var elapsed: float = max_t - t_rem
				var pop: float = lerpf(0.84, 1.0, clampf(elapsed / 0.07, 0.0, 1.0))
				tr.scale = Vector2(pop, pop)
				var t_norm: float = clampf(t_rem / max_t, 0.0, 1.0)
				tr.modulate = Color(1.0, 1.0, 1.0, pow(t_norm, 0.65) * 0.94)
				tr.visible = true
				any_active = true
		_hit_indicator.visible = any_active
	if _grenade_indicator != null and player.camera != null:
		var nearest_g: Node3D = null
		var best_gd2: float = 14.0 * 14.0
		for gn in get_tree().get_nodes_in_group("active_enemy_grenades"):
			if is_instance_valid(gn) and gn is Node3D:
				var d2: float = player.global_position.distance_squared_to((gn as Node3D).global_position)
				if d2 < best_gd2:
					best_gd2 = d2
					nearest_g = gn as Node3D
		if nearest_g != null:
			var dist_g: float = sqrt(best_gd2)
			_grenade_indicator.text = "! GRENADE %.1fm !" % dist_g
			var vp_sz: Vector2 = get_viewport().get_visible_rect().size
			var center_vp: Vector2 = vp_sz * 0.5
			if not player.camera.is_position_behind(nearest_g.global_position):
				var gp: Vector2 = player.camera.unproject_position(nearest_g.global_position)
				var dir_2d: Vector2 = gp - center_vp
				if dir_2d.length() > 140.0:
					dir_2d = dir_2d.normalized() * 140.0
				_grenade_indicator.position = center_vp + dir_2d - _grenade_indicator.size * 0.5
			else:
				var to_g: Vector3 = nearest_g.global_position - player.global_position
				to_g.y = 0.0
				var cf: Vector3 = -player.camera.global_transform.basis.z
				cf.y = 0.0
				var cr: Vector3 = Vector3(-cf.z, 0.0, cf.x).normalized()
				var ang_g: float = atan2(to_g.normalized().dot(cr), to_g.normalized().dot(cf.normalized()))
				_grenade_indicator.position = center_vp + Vector2(sin(ang_g), -cos(ang_g)) * 130.0 - _grenade_indicator.size * 0.5
			_grenade_indicator.visible = true
		else:
			_grenade_indicator.visible = false
	if _level_banner != null and _level_banner_timer > 0.0:
		_level_banner_timer -= delta
		if _level_banner_timer <= 0.0:
			_level_banner.visible = false
	if _meatshield_prompt != null:
		if bool(st.get("in_takedown", false)):
			_meatshield_prompt.visible = false
		elif bool(st.get("holding_meatshield", false)):
			var hp_m: int = ceili(float(st.get("meatshield_hp", 0.0)))
			var ch_m: int = int(float(st.get("meatshield_choke_pct", 0.0)) * 100.0)
			if ch_m > 2:
				_meatshield_prompt.text = "CHOKING (%d%%)  |  [C] NECK SNAP  |  [G] THROW" % ch_m
			else:
				_meatshield_prompt.text = "MEATSHIELD (HP %d)  |  [HOLD F] CHOKE  |  [C] SNAP  |  [G] THROW" % hp_m
			_meatshield_prompt.add_theme_color_override("font_color", Color(1.0, 0.90, 0.35, 0.98))
			_meatshield_prompt.visible = true
		elif bool(st.get("can_takedown", false)):
			_meatshield_prompt.text = "[G]  TAKEDOWN (%s)" % str(st.get("takedown_weapon", "PISTOL")).to_upper()
			_meatshield_prompt.add_theme_color_override("font_color", Color(1.0, 0.36, 0.24, 0.98))
			_meatshield_prompt.visible = true
		elif bool(st.get("can_grab_meatshield", false)):
			_meatshield_prompt.text = "[F]  GRAB MEATSHIELD"
			_meatshield_prompt.add_theme_color_override("font_color", Color(1.0, 0.90, 0.35, 0.98))
			_meatshield_prompt.visible = true
		else:
			_meatshield_prompt.visible = false
	if weapon_label != null and player.weapon != null:
		weapon_label.text = "WEAPON: %s  [%s]" % [str(st.get("weapon_label", "1: PISTOL")), str(st.get("ammo_text", "12 / INF"))]

	var xray_on: bool = (player.bullet_time_active or Engine.time_scale < 0.72) and not _weapon_wheel_open and not bool(st["is_dead"])
	var smoke_nodes: Array = get_tree().get_nodes_in_group("club_smoke_emitters")
	if player != null and player.has_method("set_smoke_silhouette_active"):
		var p_in_smoke: bool = false
		for sn in smoke_nodes:
			if sn is Node3D and is_instance_valid(sn) and player.global_position.distance_squared_to((sn as Node3D).global_position) <= 9.0:
				p_in_smoke = true
				break
		player.set_smoke_silhouette_active(p_in_smoke)
	if enemies_root != null:
		for ch_x in enemies_root.get_children():
			if ch_x is EnemyAI:
				var ex := ch_x as EnemyAI
				ex.set_xray_active(xray_on)
				if not xray_on:
					var e_in_smoke: bool = false
					for sn in smoke_nodes:
						if sn is Node3D and is_instance_valid(sn) and ex.global_position.distance_squared_to((sn as Node3D).global_position) <= 9.0:
							e_in_smoke = true
							break
					ex.set_smoke_silhouette_active(e_in_smoke)

	for fl in get_tree().get_nodes_in_group("apartment_flicker_lights"):
		if fl is OmniLight3D:
			var l_f := fl as OmniLight3D
			var base_fe: float = float(l_f.get_meta("base_energy", 1.65))
			var t_f: float = float(Time.get_ticks_msec()) * 0.001
			l_f.light_energy = base_fe * (0.35 if sin(t_f * 23.0) * sin(t_f * 7.3) > 0.78 else 1.0)

	_update_minimal_hud(delta, st)

	var is_scoped: bool = bool(st.get("sniper_scoped", false))
	if _scope_overlay != null:
		_scope_overlay.visible = is_scoped
	if crosshair_root != null:
		crosshair_root.visible = (not is_scoped) and (not bool(st["is_dead"])) and (not bool(st.get("in_takedown", false)))
	if _obstruction_x != null:
		var obs_active: bool = bool(st.get("muzzle_obstructed", false)) and player.camera != null
		if obs_active:
			var obs_pt: Vector3 = st["obstruction_point"] as Vector3
			if not player.camera.is_position_behind(obs_pt):
				var sp: Vector2 = player.camera.unproject_position(obs_pt)
				var vp_sz: Vector2 = get_viewport().get_visible_rect().size
				_obstruction_x.position = Vector2(clampf(sp.x - 14.0, 8.0, vp_sz.x - 36.0), clampf(sp.y - 14.0, 8.0, vp_sz.y - 36.0))
				_obstruction_x.visible = true
			else:
				_obstruction_x.visible = false
		else:
			_obstruction_x.visible = false
	_update_crosshair(delta, bool(st["aiming"]))


func _update_crosshair(delta: float, is_aiming: bool) -> void:
	if crosshair_root == null:
		return
	var spread := 7.0 if is_aiming else 13.0
	cross_top.position = Vector2(-1.0, -spread - 8.0)
	cross_bottom.position = Vector2(-1.0, spread)
	cross_left.position = Vector2(-spread - 8.0, -1.0)
	cross_right.position = Vector2(spread, -1.0)

	var col := Color(0.95, 0.95, 0.95, 0.85)
	if _crosshair_hit_timer > 0.0:
		_crosshair_hit_timer -= delta
		col = Color(1.0, 0.25, 0.25, 1.0) if _crosshair_is_headshot else Color(1.0, 0.82, 0.25, 1.0)

	for rect in [cross_top, cross_bottom, cross_left, cross_right]:
		rect.color = col


func _update_minimal_hud(delta: float, st: Dictionary) -> void:
	if _minimal_hud == null or player == null:
		return

	var hp_val: float = float(st.get("health", 100.0))
	var hp_max: float = maxf(float(st.get("max_health", 100.0)), 1.0)
	var arm_val: float = float(st.get("armor", 0.0))
	var arm_max: float = maxf(float(st.get("max_armor", 100.0)), 1.0)
	if _vitals_armor_fill != null:
		_vitals_armor_fill.size.x = lerpf(_vitals_armor_fill.size.x, 168.0 * clampf(arm_val / arm_max, 0.0, 1.0), clampf(14.0 * delta, 0.0, 1.0))
	if _vitals_armor_text != null:
		_vitals_armor_text.text = "SHD %d" % ceili(arm_val)
		_vitals_armor_text.modulate.a = 1.0 if arm_val > 0.0 else 0.45
	var hp_frac: float = clampf(hp_val / hp_max, 0.0, 1.0)
	if _vitals_hp_fill != null:
		_vitals_hp_fill.size.x = lerpf(_vitals_hp_fill.size.x, 168.0 * hp_frac, clampf(14.0 * delta, 0.0, 1.0))
		if hp_val <= 30.0:
			_vitals_hp_fill.color = Color(0.95, 0.22, 0.20, 0.96)
		elif hp_val <= 55.0:
			_vitals_hp_fill.color = Color(0.96, 0.72, 0.22, 0.96)
		else:
			_vitals_hp_fill.color = Color(0.94, 0.96, 0.98, 0.95)
	if _vitals_hp_text != null:
		_vitals_hp_text.text = "%d" % ceili(hp_val)

	if _vitals_bt_fill != null:
		var bt_frac: float = clampf(float(st.get("bullet_time_pct", 100.0)) / 100.0, 0.0, 1.0)
		_vitals_bt_fill.size.x = 216.0 * bt_frac

	if _vitals_medkit_pill != null:
		var m_cnt: int = int(st.get("medkit_count", 0))
		var p_cnt: int = int(st.get("armor_plate_count", 0))
		if hp_val < 80.0:
			_vitals_medkit_pill.text = "[E] HEAL:%d | PLT:%d" % [m_cnt, p_cnt]
			_vitals_medkit_pill.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68, 0.94))
			_vitals_medkit_pill.modulate.a = 1.0 if m_cnt > 0 else 0.72
		else:
			_vitals_medkit_pill.text = "[E] PLT:%d | MED:%d" % [p_cnt, m_cnt]
			_vitals_medkit_pill.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0, 0.94))
			_vitals_medkit_pill.modulate.a = 1.0 if (p_cnt > 0 or m_cnt > 0) else 0.72

	if _vitals_grenade_pill != null:
		var g_cd: float = float(st.get("grenade_cooldown", 0.0))
		_vitals_grenade_pill.text = "FRAG RDY" if g_cd <= 0.0 else "FRAG %.1fs" % g_cd
		_vitals_grenade_pill.modulate.a = 1.0 if g_cd <= 0.0 else 0.55

	if _vitals_shoulder_pill != null:
		var sh_txt: String = "R" if float(st.get("shoulder_side", 1.0)) >= 0.0 else "L"
		_vitals_shoulder_pill.text = "SH:%s" % sh_txt

	if player.weapon != null:
		var slot_names: Dictionary = {
			WeaponComponent.WeaponSlot.UNARMED: "FISTS",
			WeaponComponent.WeaponSlot.PISTOL: "PISTOL",
			WeaponComponent.WeaponSlot.SMG: "SMG",
			WeaponComponent.WeaponSlot.SHOTGUN: "SHOTGUN",
			WeaponComponent.WeaponSlot.SNIPER: "SNIPER",
			WeaponComponent.WeaponSlot.GRENADE: "FRAG",
			WeaponComponent.WeaponSlot.KNIFE: "KNIFE",
			WeaponComponent.WeaponSlot.BAT: "BASEBALL BAT",
		}
		var cur_slot: int = player.weapon.current_slot
		if _weapon_name_label != null:
			var w_disp: String = player.weapon.get_equipped_weapon_name(cur_slot) if player.weapon.is_firearm_selected() else str(slot_names.get(cur_slot, "WEAPON"))
			var att_sum: String = player.weapon.get_attachment_summary(cur_slot) if player.weapon.is_firearm_selected() else ""
			_weapon_name_label.text = ("%s  [%s]" % [w_disp, att_sum]) if not att_sum.is_empty() else w_disp
		var ammo_txt: String = str(st.get("ammo_text", "12 / INF"))
		if _weapon_mag_label != null and _weapon_reserve_label != null:
			if player.weapon.is_melee_selected():
				_weapon_mag_label.text = "MELEE"
				_weapon_reserve_label.text = "LMB:HIT  RMB:KICK"
			elif cur_slot == WeaponComponent.WeaponSlot.GRENADE:
				_weapon_mag_label.text = "G"
				_weapon_reserve_label.text = ammo_txt
			elif ammo_txt.find("/") != -1:
				var parts: PackedStringArray = ammo_txt.split("/")
				_weapon_mag_label.text = parts[0].strip_edges()
				var res_str: String = parts[1].strip_edges()
				_weapon_reserve_label.text = "/ %s" % ("âˆž" if res_str == "INF" else res_str)
			else:
				_weapon_mag_label.text = ammo_txt
				_weapon_reserve_label.text = ""

		if _weapon_reload_bg != null and _weapon_reload_fill != null:
			var rel_on: bool = player.weapon.is_reloading
			_weapon_reload_bg.visible = rel_on
			if rel_on:
				_weapon_reload_fill.size.x = 210.0 * player.weapon.get_reload_progress()

		for i in range(_weapon_pips.size()):
			var slot_idx: int = i + 1
			var pip: Label = _weapon_pips[i]
			var unlocked: bool = player.weapon.is_slot_unlocked(slot_idx)
			if slot_idx == cur_slot:
				pip.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28, 1.0))
			elif unlocked:
				pip.add_theme_color_override("font_color", Color(0.82, 0.87, 0.94, 0.78))
			else:
				pip.add_theme_color_override("font_color", Color(0.45, 0.50, 0.58, 0.34))

	if _top_status_label != null and enemies_root != null:
		var alive_cnt: int = 0
		for child in enemies_root.get_children():
			if child is EnemyAI and (child as EnemyAI).ai_state != EnemyAI.AIState.DEAD:
				alive_cnt += 1
		if game_mode == GameMode.LEVEL_MODE:
			var theme_n: String = str(last_stage_info.get("theme_name", "CLUB"))
			if floor_phase == FloorPhase.CLUB_LIVE:
				_top_status_label.text = "AMBROSIA B%dF • %s • TRIGGER ALARM [E]" % [current_level, theme_n]
			elif floor_phase == FloorPhase.ELEVATOR_READY:
				_top_status_label.text = "AMBROSIA B%dF CLEAR • REACH ELEVATOR [E]" % current_level
			else:
				_top_status_label.text = "AMBROSIA B%dF (%s) • %d HOSTILES" % [current_level, theme_n, alive_cnt + _level_reinforcements_left]
		else:
			_top_status_label.text = "FREE ROAM • %d HOSTILES • [F2] ENTER AMBROSIA" % alive_cnt

	_update_ambrosia_hud_values()

	if _top_stealth_label != null and squad_coordinator != null:
		var stealth_txt: String = squad_coordinator.get_stealth_state()
		if stealth_txt == "HIDDEN" or stealth_txt == "CLEAR":
			_top_stealth_label.visible = false
		else:
			_top_stealth_label.visible = true
			_top_stealth_label.text = "â€¢ %s" % stealth_txt
			if "COMBAT" in stealth_txt or "ALERT" in stealth_txt:
				_top_stealth_label.add_theme_color_override("font_color", Color(1.0, 0.32, 0.26, 0.95))
			else:
				_top_stealth_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.28, 0.95))

	if _throw_prompt_label != null:
		if bool(st.get("holding_throwable", false)):
			_throw_prompt_label.text = "HOLDING %s â€” [LMB / V] THROW | [RMB] AIM" % str(st.get("held_throw_label", "PROP"))
			_throw_prompt_label.visible = true
		else:
			var near_lbl: String = str(st.get("nearby_throw_label", ""))
			if not near_lbl.is_empty():
				_throw_prompt_label.text = "[V] GRAB %s (THROW)" % near_lbl
				_throw_prompt_label.visible = true
			else:
				_throw_prompt_label.visible = false

	if _desperation_label != null:
		var show_desp: bool = bool(st.get("out_of_ammo", false)) or bool(st.get("desperation_prompt", false))
		_desperation_label.visible = show_desp and (not bool(st.get("is_dead", false)))
		if _desperation_label.visible:
			var pulse_a: float = 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.016)
			_desperation_label.modulate = Color(1.0, 1.0, 1.0, pulse_a)


func _apply_club_theme_lighting() -> void:
	var cfg: Dictionary = last_stage_info.get("theme_config", {})
	if cfg.is_empty():
		return
	var is_custom: bool = bool(last_stage_info.get("custom_level", false))
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env: Environment = we.environment
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.14, 0.15, 0.21)
		env.ambient_light_energy = clampf(gfx_ambient_pct / 100.0, 0.10, 1.0)
		var is_fwd: bool = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "forward_plus"
		if is_fwd:
			env.ssao_enabled = gfx_ao_enabled
			env.ssao_radius = 1.2
			env.ssao_intensity = 1.8
			env.ssao_power = 1.5
		env.adjustment_enabled = gfx_ao_enabled
		env.adjustment_contrast = 1.07 if gfx_ao_enabled else 1.0
		env.fog_enabled = true
		env.fog_light_color = cfg.get("fog_color", Color(0.14, 0.05, 0.24)) as Color
		env.fog_density = float(cfg.get("fog_density", 0.014))
		env.tonemap_exposure = float(cfg.get("exposure", 1.08))
		env.glow_enabled = gfx_bloom_enabled
		env.glow_bloom = float(cfg.get("bloom", 0.22))
		env.glow_intensity = float(cfg.get("glow", 0.65))
	var dl := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if dl != null:
		dl.light_color = cfg.get("dir_color", Color(0.7, 0.8, 1.0)) as Color
		var base_dir_e: float = float(cfg.get("dir_energy", 0.6))
		dl.light_energy = minf(base_dir_e * 0.28, 0.18) if is_custom else base_dir_e
		dl.shadow_enabled = gfx_shadows_enabled
	apply_graphics_settings()


func set_graphics_preset(preset_idx: int) -> void:
	gfx_preset = clampi(preset_idx, 0, 2)
	match gfx_preset:
		0: # LOW
			gfx_shadows_enabled = false
			gfx_rim_enabled = false
			gfx_ao_enabled = false
			gfx_bloom_enabled = false
			gfx_ambient_pct = 42.0
			gfx_cull_dist = 16.0
		1: # MEDIUM
			gfx_shadows_enabled = true
			gfx_rim_enabled = true
			gfx_ao_enabled = false
			gfx_bloom_enabled = true
			gfx_ambient_pct = 36.0
			gfx_cull_dist = 24.0
		_: # HIGH
			gfx_shadows_enabled = true
			gfx_rim_enabled = true
			gfx_ao_enabled = true
			gfx_bloom_enabled = true
			gfx_ambient_pct = 36.0
			gfx_cull_dist = 32.0
	_sync_graphics_ui()
	apply_graphics_settings()
	_save_audio_settings()


func _sync_graphics_ui() -> void:
	if _gfx_preset_opt != null:
		_gfx_preset_opt.selected = gfx_preset
	if _gfx_shadows_chk != null:
		_gfx_shadows_chk.set_pressed_no_signal(gfx_shadows_enabled)
	if _gfx_rim_chk != null:
		_gfx_rim_chk.set_pressed_no_signal(gfx_rim_enabled)
	if _gfx_ao_chk != null:
		_gfx_ao_chk.set_pressed_no_signal(gfx_ao_enabled)
	if _gfx_bloom_chk != null:
		_gfx_bloom_chk.set_pressed_no_signal(gfx_bloom_enabled)
	if _gfx_ambient_slider != null:
		_gfx_ambient_slider.set_value_no_signal(gfx_ambient_pct)
	if _gfx_ambient_lbl != null:
		_gfx_ambient_lbl.text = "%d%%" % roundi(gfx_ambient_pct)
	if _gfx_cull_slider != null:
		_gfx_cull_slider.set_value_no_signal(gfx_cull_dist)
	if _gfx_cull_lbl != null:
		_gfx_cull_lbl.text = "%dm" % roundi(gfx_cull_dist)


func apply_graphics_settings() -> void:
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env: Environment = we.environment
		if floor_phase != FloorPhase.LEVEL_EDITOR or (_level_editor != null and _level_editor.editor_mode == LevelEditorController.EditorMode.FREEROAM):
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.14, 0.15, 0.21)
			env.ambient_light_energy = clampf(gfx_ambient_pct / 100.0, 0.10, 1.0)
		var is_fwd2: bool = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "forward_plus"
		if is_fwd2:
			env.ssao_enabled = gfx_ao_enabled
			env.ssao_radius = 1.2
			env.ssao_intensity = 1.8
			env.ssao_power = 1.5
		env.adjustment_enabled = gfx_ao_enabled
		env.adjustment_contrast = 1.07 if gfx_ao_enabled else 1.0
		env.glow_enabled = gfx_bloom_enabled

	var dl := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if dl != null:
		dl.shadow_enabled = gfx_shadows_enabled

	var max_decals: int = 60 if gfx_preset == 0 else (140 if gfx_preset == 1 else 240)
	BloodVFX.configure_quality(max_decals, gfx_cull_dist)

	var shadow_fade: float = clampf(gfx_cull_dist * 0.62, 8.0, 26.0)
	if level_geometry != null:
		for ln in level_geometry.find_children("*", "Light3D", true, false):
			if ln is OmniLight3D and (ln as Node).name.begins_with("CustomLight_"):
				var ol := ln as OmniLight3D
				ol.shadow_enabled = gfx_shadows_enabled
				ol.distance_fade_enabled = true
				ol.distance_fade_begin = gfx_cull_dist
				ol.distance_fade_shadow = shadow_fade
			elif ln is SpotLight3D and (ln as Node).name == "NeonStripLight":
				var sl := ln as SpotLight3D
				sl.shadow_enabled = gfx_shadows_enabled
				sl.distance_fade_enabled = true
				sl.distance_fade_begin = gfx_cull_dist
				sl.distance_fade_shadow = shadow_fade

	# Apply Rim Lighting live across cached custom materials, level geometry, player, and enemies
	for mk in CustomAssetManager._mat_cache.keys():
		var cm: Variant = CustomAssetManager._mat_cache[mk]
		if cm is StandardMaterial3D:
			var sm := cm as StandardMaterial3D
			sm.rim_enabled = gfx_rim_enabled
			sm.rim = 0.40
			sm.rim_tint = 0.55
			if sm.ao_texture != null:
				sm.ao_enabled = gfx_ao_enabled
	for r_root in [player, enemies_root, level_geometry, physics_props_root]:
		if r_root == null:
			continue
		for mi in r_root.find_children("*", "MeshInstance3D", true, false):
			if mi is MeshInstance3D:
				var m_inst := mi as MeshInstance3D
				if m_inst.material_override is StandardMaterial3D:
					var mo := m_inst.material_override as StandardMaterial3D
					if mo.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and mo.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
						mo.rim_enabled = gfx_rim_enabled
						mo.rim = 0.42
						mo.rim_tint = 0.55
						if mo.ao_texture != null:
							mo.ao_enabled = gfx_ao_enabled
				elif m_inst.mesh != null:
					for si in range(m_inst.mesh.get_surface_count()):
						var smat: Material = m_inst.get_active_material(si)
						if smat is StandardMaterial3D:
							var s3 := smat as StandardMaterial3D
							if s3.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and s3.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
								s3.rim_enabled = gfx_rim_enabled
								s3.rim = 0.42
								s3.rim_tint = 0.55

	# Apply item & effect distance culling across furniture, throwables, smoke, and light rays
	if get_tree() != null:
		for f_n in get_tree().get_nodes_in_group("club_furniture"):
			if is_instance_valid(f_n):
				for fmi in (f_n as Node).find_children("*", "MeshInstance3D", true, false):
					if fmi is MeshInstance3D:
						(fmi as MeshInstance3D).visibility_range_end = gfx_cull_dist + 6.0
		for t_n in get_tree().get_nodes_in_group("throwables"):
			if is_instance_valid(t_n):
				for tmi in (t_n as Node).find_children("*", "MeshInstance3D", true, false):
					if tmi is MeshInstance3D:
						(tmi as MeshInstance3D).visibility_range_end = gfx_cull_dist
		for s_n in get_tree().get_nodes_in_group("club_smoke_emitters"):
			if is_instance_valid(s_n) and s_n is GeometryInstance3D:
				(s_n as GeometryInstance3D).visibility_range_end = gfx_cull_dist


func _tick_fx_culling(delta: float) -> void:
	_fx_cull_timer += delta
	if _fx_cull_timer < 0.35:
		return
	_fx_cull_timer = 0.0
	var vp := get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return
	var cam_p: Vector3 = cam.global_position
	var sm_max_sq: float = (gfx_cull_dist + 2.0) * (gfx_cull_dist + 2.0)
	var ray_max_sq: float = (gfx_cull_dist + 10.0) * (gfx_cull_dist + 10.0)
	var prop_max_sq: float = (gfx_cull_dist + 6.0) * (gfx_cull_dist + 6.0)

	for s_n in get_tree().get_nodes_in_group("club_smoke_emitters"):
		if is_instance_valid(s_n) and s_n is CPUParticles3D:
			var cp := s_n as CPUParticles3D
			var vis_s: bool = cp.global_position.distance_squared_to(cam_p) <= sm_max_sq
			if cp.visible != vis_s:
				cp.visible = vis_s
				cp.emitting = vis_s

	for r_n in get_tree().get_nodes_in_group("club_light_rays"):
		if is_instance_valid(r_n) and r_n is Node3D:
			var rn := r_n as Node3D
			rn.visible = rn.global_position.distance_squared_to(cam_p) <= ray_max_sq

	for p_n in get_tree().get_nodes_in_group("physics_props"):
		if is_instance_valid(p_n) and p_n is RigidBody3D:
			var rb := p_n as RigidBody3D
			if not rb.sleeping and not rb.freeze and rb.linear_velocity.length_squared() < 0.04 and rb.global_position.distance_squared_to(cam_p) > prop_max_sq:
				rb.sleeping = true


func _update_beat_synced_lights(delta: float) -> void:
	if _music_mgr == null:
		return
	var bass: float = _music_mgr.bass_energy
	var mid: float = _music_mgr.mid_energy
	var high: float = _music_mgr.high_energy
	var pulse: float = _music_mgr.beat_pulse
	var now_s: float = float(Time.get_ticks_msec()) * 0.001

	var is_own: bool = _music_mgr.own_music_mode
	for node in get_tree().get_nodes_in_group("club_beat_lights"):
		if node is Light3D:
			var l := node as Light3D
			var base_e: float = float(l.get_meta("base_energy", 2.0))
			if is_own:
				l.light_energy = base_e * (0.36 + pulse * 1.95 + bass * 0.65)
			else:
				l.light_energy = base_e * (0.68 + pulse * 1.45 + bass * 0.35)

	for node in get_tree().get_nodes_in_group("club_beat_tiles"):
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var mat := mi.material_override as StandardMaterial3D
			if mat != null:
				var ph: float = float(mi.get_meta("phase", 0.0))
				var wave: float = 0.5 + 0.5 * sin(now_s * 4.5 + ph)
				mat.emission_energy_multiplier = 0.65 + pulse * 2.25 + wave * 0.55

	for node in get_tree().get_nodes_in_group("club_eq_bars"):
		if node is MeshInstance3D:
			var bar := node as MeshInstance3D
			var idx: int = int(bar.get_meta("eq_idx", 0))
			var band_e: float = bass if idx <= 2 else (mid if idx <= 5 else high)
			var target_y: float = 0.45 + band_e * 2.6 + pulse * 0.65
			bar.scale.y = lerpf(bar.scale.y, target_y, clampf(18.0 * delta, 0.0, 1.0))

	if _alarm_flash_timer > 0.0:
		_alarm_flash_timer = maxf(0.0, _alarm_flash_timer - delta)
	var alarm_on: bool = (floor_phase == FloorPhase.ALARM_CINEMATIC) or (_alarm_flash_timer > 0.0)
	var strobe_val: float = (0.5 + 0.5 * sin(now_s * 18.0)) * 5.2 if alarm_on else 0.0
	for node in get_tree().get_nodes_in_group("club_alarm_lights"):
		if node is OmniLight3D:
			var al := node as OmniLight3D
			if al.name.begins_with("AlarmStrobe"):
				al.light_energy = strobe_val
			else:
				al.light_energy = 2.0 + 1.4 * sin(now_s * 6.0) if floor_phase == FloorPhase.CLUB_LIVE else strobe_val

	for node in get_tree().get_nodes_in_group("club_alarm_markers"):
		if node is Sprite3D:
			var sp := node as Sprite3D
			var show_m: bool = (floor_phase == FloorPhase.CLUB_LIVE or floor_phase == FloorPhase.LEVEL_EDITOR)
			sp.visible = show_m
			if show_m:
				var base_y: float = float(sp.get_meta("base_y", sp.position.y))
				sp.position.y = base_y + sin(now_s * 4.2) * 0.14
				var m_pulse: float = 0.5 + 0.5 * sin(now_s * 6.0)
				sp.modulate = Color(1.5 + 0.55 * sin(now_s * 6.0), 1.35 + 0.45 * sin(now_s * 6.0), 1.2, 1.0)
				sp.scale = Vector3.ONE * (0.95 + m_pulse * 0.12)

	for node in get_tree().get_nodes_in_group("club_elevator_lights"):
		if node is OmniLight3D:
			var el := node as OmniLight3D
			el.light_energy = (2.8 + 1.6 * sin(now_s * 5.0)) if floor_phase == FloorPhase.ELEVATOR_READY else 0.8

	for node in get_tree().get_nodes_in_group("club_laser_rig"):
		if node is Node3D:
			(node as Node3D).rotation.y += delta * (0.45 + pulse * 1.35)

	for node in get_tree().get_nodes_in_group("club_neon_strips"):
		if node is MeshInstance3D:
			var nmi := node as MeshInstance3D
			var nmat := nmi.material_override as StandardMaterial3D
			if nmat != null:
				var base_em: float = float(nmi.get_meta("base_emission", 2.4))
				nmat.emission_energy_multiplier = base_em * (0.72 + pulse * 1.55 + mid * 0.55)

	for node in get_tree().get_nodes_in_group("club_light_rays"):
		if node is Node3D:
			var piv := node as Node3D
			var bp: float = float(piv.get_meta("base_pitch", 0.0))
			var by: float = float(piv.get_meta("base_yaw", 0.0))
			var spd: float = float(piv.get_meta("sweep_speed", 0.8))
			var amp: float = float(piv.get_meta("sweep_amp", 0.25))
			var b_idx: int = int(piv.get_meta("band_idx", 0))
			var band_v: float = bass if b_idx == 0 else (mid if b_idx == 1 else high)
			piv.rotation.x = bp + sin(now_s * spd + float(b_idx)) * amp
			piv.rotation.y = by + cos(now_s * spd * 0.72 + float(b_idx) * 1.3) * amp * 1.4
			if piv.get_child_count() > 0:
				var cone := piv.get_child(0) as MeshInstance3D
				if cone != null:
					var w_sc: float = 1.0 + bass * 0.28 + pulse * 0.22
					cone.scale = Vector3(w_sc, 1.0, w_sc)
					var smat := cone.material_override as ShaderMaterial
					if smat != null:
						var base_i: float = float(piv.get_meta("base_intensity", 0.28))
						smat.set_shader_parameter("intensity", base_i + band_v * 0.30)
						smat.set_shader_parameter("beat_boost", pulse)

	for node in get_tree().get_nodes_in_group("club_smoke_emitters"):
		if node is CPUParticles3D:
			var sm := node as CPUParticles3D
			if sm.mesh is QuadMesh:
				var qm := sm.mesh as QuadMesh
				if qm.material is StandardMaterial3D:
					var smat := qm.material as StandardMaterial3D
					var bc: Color = sm.get_meta("base_color", Color(0.7, 0.8, 1.0, 0.17)) as Color
					var boost: float = 0.88 + pulse * 0.48 + bass * 0.24
					smat.albedo_color = Color(clampf(bc.r * boost, 0.0, 1.0), clampf(bc.g * boost, 0.0, 1.0), clampf(bc.b * boost, 0.0, 1.0), clampf(bc.a + pulse * 0.04, 0.13, 0.24))
			sm.speed_scale = 0.85 + pulse * 0.65

	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var cfg: Dictionary = last_stage_info.get("theme_config", {})
		var base_glow: float = float(cfg.get("glow", 0.48))
		var base_bloom: float = float(cfg.get("bloom", 0.14))
		we.environment.glow_intensity = base_glow + pulse * 0.35 + bass * 0.15
		we.environment.glow_bloom = base_bloom + pulse * 0.10

	if music_shake_enabled and player != null and pulse > 0.15:
		player.apply_music_beat_pulse(pulse, bass, floor_phase == FloorPhase.BLOODBATH)


func _spawn_club_civilians(count: int) -> void:
	if _civilians_root == null:
		return
	var is_custom: bool = bool(last_stage_info.get("custom_level", false))
	var d_spots: Array = last_stage_info.get("dance_floor_spots", [])
	var l_spots: Array = last_stage_info.get("lounge_spots", [])
	if is_custom and d_spots.is_empty() and l_spots.is_empty():
		return
	var palette: Array[Color] = [
		Color(0.95, 0.24, 0.68),
		Color(0.20, 0.86, 0.98),
		Color(0.98, 0.78, 0.22),
		Color(0.62, 0.34, 0.96),
		Color(0.28, 0.92, 0.52),
	]
	for i in range(count):
		var civ := ClubCivilian.new()
		var is_drinker: bool = (not is_custom) and (i % 3 == 2) and not l_spots.is_empty()
		var pos: Vector3 = Vector3.ZERO
		if is_drinker:
			pos = (l_spots[i % l_spots.size()] as Vector3) + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
		elif not d_spots.is_empty():
			var base_spot: Vector3 = d_spots[i % d_spots.size()] as Vector3
			var jitter_r: float = 0.65 if is_custom else 0.55
			pos = base_spot + Vector3(randf_range(-jitter_r, jitter_r), 0.0, randf_range(-jitter_r, jitter_r))
			if is_custom:
				pos = clamp_spawn_to_arena(pos)
		else:
			pos = Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 2.0))
		civ.setup(ClubCivilian.CivRole.DRINKING if is_drinker else ClubCivilian.CivRole.DANCING, palette[i % palette.size()], float(i) * 0.7)
		_civilians_root.add_child(civ)
		civ.global_position = pos
		civ.rotation.y = randf_range(0.0, TAU)


func _tick_club_civilians(delta: float) -> void:
	if _civilians_root == null or _music_mgr == null:
		return
	var pulse: float = _music_mgr.beat_pulse
	var bass: float = _music_mgr.bass_energy
	for child in _civilians_root.get_children():
		if child is ClubCivilian:
			(child as ClubCivilian).tick_clubber(delta, pulse, bass)


func _spawn_club_loot_stashes() -> void:
	var loot_pts: Array = last_stage_info.get("loot_spots", [])
	for i in range(loot_pts.size()):
		var lp: Vector3 = loot_pts[i] as Vector3
		var cash_pk := PickupItemScript.new()
		cash_pk.pickup_type = PickupItemScript.PickupType.MONEY
		cash_pk.cash_amount = 75 + current_level * 30
		add_child(cash_pk)
		cash_pk.global_position = lp + Vector3(-0.45, 0.0, 0.0)

		var part_pk := PickupItemScript.new()
		part_pk.pickup_type = PickupItemScript.PickupType.WEAPON_PART
		var varieties: Array[String] = AmbrosiaRunState.PART_VARIETIES
		part_pk.part_variety = varieties[(i + current_level) % varieties.size()]
		add_child(part_pk)
		part_pk.global_position = lp + Vector3(0.45, 0.0, 0.0)


func trigger_emergency_alarm() -> void:
	if floor_phase != FloorPhase.CLUB_LIVE:
		return
	floor_phase = FloorPhase.ALARM_CINEMATIC
	_alarm_cinematic_timer = 3.1
	_alarm_flash_timer = 10.0
	SFXManager.play_2d(get_tree(), "alarm_klaxon", -1.0, 0.0)
	SFXManager.play_2d(get_tree(), "crowd_scream", -2.5, 0.04)
	if player != null:
		player.combat_locked_pre_alarm = true
	var exit_pos: Vector3 = last_stage_info.get("exit_door_pos", Vector3(0.0, 0.0, 15.0)) as Vector3
	if _civilians_root != null:
		for child in _civilians_root.get_children():
			if child is ClubCivilian:
				(child as ClubCivilian).trigger_evacuate(exit_pos)
	for node in get_tree().get_nodes_in_group("club_alarm_labels"):
		if node is Node3D:
			(node as Node3D).visible = false
	if _level_banner != null and _level_banner_label != null:
		_level_banner_label.text = "EMERGENCY ALARM TRIGGERED — CIVILIANS EVACUATING!"
		_level_banner.visible = true
		_level_banner_timer = 3.0
	show_producer_comms("PRODUCER: Alarm's live! Wait for the crowd to clear out — then drop the security detail, Rina.", 4.5)


func _tick_alarm_cinematic(delta: float) -> void:
	_alarm_cinematic_timer -= delta
	if player != null and player.camera != null:
		player.camera.top_level = true
		var t_norm: float = clampf(1.0 - (_alarm_cinematic_timer / 3.1), 0.0, 1.0)
		var cam_pos := Vector3(lerpf(-7.5, 7.5, t_norm), 5.8, 10.5)
		var look_pt := Vector3(0.0, 1.2, 2.0)
		player.camera.global_transform = Transform3D(Basis.looking_at((look_pt - cam_pos).normalized(), Vector3.UP), cam_pos)
	if _alarm_cinematic_timer <= 0.0:
		finish_alarm_cinematic()


func finish_alarm_cinematic() -> void:
	if floor_phase != FloorPhase.ALARM_CINEMATIC:
		return
	_alarm_cinematic_timer = 0.0
	floor_phase = FloorPhase.BLOODBATH
	if _civilians_root != null:
		for child in _civilians_root.get_children().duplicate():
			_civilians_root.remove_child(child)
			child.queue_free()
	if player != null:
		player.combat_locked_pre_alarm = false
		if player.camera != null:
			player.camera.top_level = false
			player.camera.position = Vector3.ZERO
			player.camera.rotation = Vector3.ZERO
	if enemies_root != null:
		for child in enemies_root.get_children():
			if child is EnemyAI:
				var en := child as EnemyAI
				en.club_standby = false
				en.detection_level = 1.0
	if _music_mgr != null:
		_music_mgr.set_combat_loud(true)
	if _level_banner != null and _level_banner_label != null:
		_level_banner_label.text = "CROWD CLEARED — WEAPONS HOT! ELIMINATE ALL HOSTILES"
		_level_banner.visible = true
		_level_banner_timer = 2.6


func _enter_club_elevator() -> void:
	if floor_phase != FloorPhase.ELEVATOR_READY:
		return
	var cab: Variant = last_stage_info.get("elevator_cabin", null)
	if cab is ElevatorCabin and is_instance_valid(cab):
		(cab as ElevatorCabin).close_doors()
		if player != null and not (cab as ElevatorCabin).is_point_inside(player.global_position):
			player.global_position = (cab as ElevatorCabin).get_interior_center_world()
			player.velocity = Vector3.ZERO
	if _music_mgr != null:
		_music_mgr.set_elevator_mode(true)
	open_elevator_menu()


func open_elevator_menu() -> void:
	if floor_phase != FloorPhase.ELEVATOR_READY or _elevator_panel == null:
		return
	floor_phase = FloorPhase.ELEVATOR_MENU
	SFXManager.play_2d(get_tree(), "elevator_ding", -1.0, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player != null:
		player._mouse_captured = false
	var choices: Array[Dictionary] = run_state.get_buff_choices(4)
	_elevator_buff_ids.clear()
	_selected_buff_id = ""
	for i in range(_elevator_buff_buttons.size()):
		var btn: Button = _elevator_buff_buttons[i]
		if i < choices.size():
			var b: Dictionary = choices[i]
			var bid: String = str(b["id"])
			_elevator_buff_ids.append(bid)
			btn.text = "%s\n(%s)" % [str(b["title"]), str(b["desc"])]
			btn.modulate = Color(0.90, 0.95, 1.0, 1.0)
			btn.visible = true
		else:
			btn.visible = false
	if _elevator_descend_btn != null:
		_elevator_descend_btn.disabled = true
	if _elevator_extract_btn != null:
		_elevator_extract_btn.disabled = true
	if _elevator_info_label != null:
		var hp_now: int = ceili(player.health) if player != null else 100
		var hp_max_n: int = ceili(player.max_health) if player != null else 100
		_elevator_info_label.text = "B%dF CLEARED  •  PICK A REFLECTION BUFF IN THE BROKEN MIRROR\nRINA HP: %d / %d  •  AT-RISK LOOT: $%d  •  PARTS: %s" % [
			current_level,
			hp_now,
			hp_max_n,
			run_state.run_money,
			run_state.get_parts_summary(run_state.run_parts),
		]
	if _elevator_descend_btn != null:
		_elevator_descend_btn.text = "▼ GO DOWN TO B%dF" % (current_level + 1)
	_elevator_panel.visible = true


func select_elevator_buff(buff_id: String) -> void:
	_selected_buff_id = buff_id
	for i in range(_elevator_buff_buttons.size()):
		if i < _elevator_buff_ids.size():
			var is_sel: bool = (_elevator_buff_ids[i] == buff_id)
			_elevator_buff_buttons[i].modulate = Color(0.32, 1.0, 0.65, 1.0) if is_sel else Color(0.84, 0.88, 0.94, 0.85)
	if _elevator_descend_btn != null:
		_elevator_descend_btn.disabled = false
	if _elevator_extract_btn != null:
		_elevator_extract_btn.disabled = false


func descend_to_next_floor() -> void:
	if not _selected_buff_id.is_empty():
		run_state.apply_buff(_selected_buff_id)
		if _selected_buff_id == "IDOL_SECOND_WIND" and player != null:
			player.max_health = 100.0 + run_state.bonus_max_hp
			player.health = minf(player.max_health, player.health + 30.0)
	_close_elevator_and_extraction_ui()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if player != null:
		player._mouse_captured = true
	var cab: Variant = last_stage_info.get("elevator_cabin", null)
	if cab is ElevatorCabin and is_instance_valid(cab):
		(cab as ElevatorCabin).close_doors()
		(cab as ElevatorCabin).set_rumble(true)
		floor_phase = FloorPhase.ELEVATOR_TRANSIT
		_elevator_transit_timer = 0.0
		_elevator_transit_swapped = false
		_transit_stage = 0
		_transit_rel_offset = Vector3(0.0, 0.08, 1.55)
		if player != null:
			_transit_rel_offset = (cab as ElevatorCabin).to_local(player.global_position)
			_transit_rel_offset.x = clampf(_transit_rel_offset.x, -1.0, 1.0)
			_transit_rel_offset.z = clampf(_transit_rel_offset.z, 0.85, 2.55)
			_transit_rel_offset.y = 0.08
			player.add_camera_shake(0.18)
	else:
		start_level_mode(current_level + 1, true)


func _step_staged_elevator_transit() -> void:
	match _transit_stage:
		0:
			if _elevator_transit_timer >= 0.15:
				_transit_stage = 1
				_level_clear_timer = 0.0
				_alarm_cinematic_timer = 0.0
				_alarm_flash_timer = 0.0
				_vendor_used_this_floor = false
				_close_elevator_and_extraction_ui()
				_clear_all_enemies_and_gibs()
		1:
			if _elevator_transit_timer >= 0.30:
				_transit_stage = 2
				game_mode = GameMode.LEVEL_MODE
				current_level += 1
				_stage_build_counter += 1
				var stage_seed: int = int(Time.get_ticks_usec()) + current_level * 7919 + _stage_build_counter * 104729
				run_state.record_floor_reached(current_level)
				if squad_coordinator != null:
					squad_coordinator.melee_only_mode = false
				if CustomLevelData.has_custom_level(current_level):
					var cdata2: Dictionary = CustomLevelData.load_level(current_level)
					last_stage_info = CustomLevelData.build_level_into_scene(cdata2, level_geometry, cover_spots_root, spawn_points_root, physics_props_root, stage_seed, {"hide_ceiling": false, "editor_mode": false, "stitch_rooms": true})
				else:
					last_stage_info = NightclubArenaBuilder.build_procedural_nightclub(level_geometry, cover_spots_root, spawn_points_root, physics_props_root, current_level, stage_seed)
				_apply_club_theme_lighting()
				_apply_gym_materials()
				_setup_cover_spots()
				var new_cab: Variant = last_stage_info.get("elevator_cabin", null)
				if new_cab is ElevatorCabin and is_instance_valid(new_cab):
					var nc := new_cab as ElevatorCabin
					nc.set_doors_immediate(false)
					nc.set_rumble(true)
					if player != null:
						player.global_position = nc.to_global(_transit_rel_offset)
						player.velocity = Vector3.ZERO
						player.combat_locked_pre_alarm = true
						_sync_player_run_buffs(false)
				if _music_mgr != null:
					_current_track_name = _music_mgr.play_floor_track(current_level, false)
					_music_mgr.set_elevator_mode(true)
		2:
			if _elevator_transit_timer >= 0.45:
				_transit_stage = 3
				_bake_navigation_async()
				_spawn_club_loot_stashes()
				_spawn_map_medkits(3)
				_spawn_map_armor_pickups(2)
				_pending_civ_count = (last_stage_info.get("dance_floor_spots", []) as Array).size() * 3 if bool(last_stage_info.get("custom_level", false)) else (14 + mini(current_level * 2, 8))
				_pending_civ_cursor = 0
				var target_count: int = 4 + current_level * 2
				_level_total_enemies = target_count
				_pending_enemy_batch = mini(target_count, MAX_ENEMIES)
				_level_reinforcements_left = maxi(0, target_count - _pending_enemy_batch)
				_level_spawn_cursor = _pending_enemy_batch
				_pending_enemy_cursor = 0
		3:
			var civ_batch: int = mini(3, _pending_civ_count - _pending_civ_cursor)
			if civ_batch > 0:
				_spawn_club_civilians(civ_batch)
				_pending_civ_cursor += civ_batch
			var en_step: int = 0
			while en_step < 2 and _pending_enemy_cursor < _pending_enemy_batch:
				_spawn_level_enemy_at_index(_pending_enemy_cursor)
				_pending_enemy_cursor += 1
				en_step += 1
			if _pending_civ_cursor >= _pending_civ_count and _pending_enemy_cursor >= _pending_enemy_batch and not _nav_bake_in_flight and _elevator_transit_timer >= 1.55:
				_transit_stage = 4
				var theme_name: String = str(last_stage_info.get("theme_name", "NEON OVERDRIVE"))
				if _level_banner != null and _level_banner_label != null:
					var fp: Vector2 = last_stage_info.get("footprint", Vector2(36.0, 36.0))
					_level_banner_label.text = "AMBROSIA B%dF - %s (%dx%dm) - TRIGGER ALARM [E]" % [current_level, theme_name, int(fp.x), int(fp.y)]
					_level_banner.visible = true
					_level_banner_timer = 3.2
				show_producer_comms(_get_floor_intro_comms(current_level, theme_name), 6.5)
				_finish_elevator_transit()


func _finish_elevator_transit() -> void:
	var cab_done: Variant = last_stage_info.get("elevator_cabin", null)
	if cab_done is ElevatorCabin and is_instance_valid(cab_done):
		(cab_done as ElevatorCabin).set_rumble(false)
		(cab_done as ElevatorCabin).open_doors()
	if _music_mgr != null:
		_music_mgr.set_elevator_mode(false)
	SFXManager.play_2d(get_tree(), "elevator_ding", -1.0, 0.0)
	floor_phase = FloorPhase.CLUB_LIVE


func _transition_next_floor_inside_elevator() -> void:
	var old_cab: Variant = last_stage_info.get("elevator_cabin", null)
	var rel_offset := Vector3(0.0, 0.08, 1.55)
	if old_cab is ElevatorCabin and is_instance_valid(old_cab) and player != null:
		rel_offset = (old_cab as ElevatorCabin).to_local(player.global_position)
		rel_offset.x = clampf(rel_offset.x, -1.0, 1.0)
		rel_offset.z = clampf(rel_offset.z, 0.85, 2.55)
		rel_offset.y = 0.08
	start_level_mode(current_level + 1, true)
	var new_cab: Variant = last_stage_info.get("elevator_cabin", null)
	if new_cab is ElevatorCabin and is_instance_valid(new_cab):
		var nc := new_cab as ElevatorCabin
		nc.set_doors_immediate(false)
		nc.set_rumble(true)
		if player != null:
			player.global_position = nc.to_global(rel_offset)
			player.velocity = Vector3.ZERO
	if _music_mgr != null:
		_music_mgr.set_elevator_mode(true)
	floor_phase = FloorPhase.ELEVATOR_TRANSIT


func extract_to_surface() -> void:
	if _music_mgr != null:
		_music_mgr.set_elevator_mode(false)
		_music_mgr.set_apartment_quiet(true)
	var summary: Dictionary = run_state.extract_to_surface()
	floor_phase = FloorPhase.EXTRACTED
	if _elevator_panel != null:
		_elevator_panel.visible = false
	if _extraction_summary_label != null:
		_extraction_summary_label.text = "EXTRACTED TO SURFACE!\nBANKED THIS RUN: +$%d  •  +%d WEAPON PARTS (%s)\nTOTAL STASH: $%d  •  %d PARTS  •  DEEPEST: B%dF" % [
			int(summary["extracted_money"]),
			int(summary["extracted_parts"]),
			str(summary["extracted_parts_str"]),
			int(summary["banked_money"]),
			int(summary["banked_parts"]),
			run_state.deepest_floor,
		]
	if _extraction_panel != null:
		_extraction_panel.visible = true
	SFXManager.play_2d(get_tree(), "level_clear", -1.0, 0.0)


func _close_elevator_and_extraction_ui() -> void:
	if _elevator_panel != null:
		_elevator_panel.visible = false
	if _extraction_panel != null:
		_extraction_panel.visible = false
	if _vendor_panel != null:
		_vendor_panel.visible = false
	if _producer_panel != null:
		_producer_panel.visible = false


func open_producer_menu() -> void:
	if floor_phase != FloorPhase.APARTMENT_HUB or _producer_panel == null:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player != null:
		player._mouse_captured = false
	_producer_panel.visible = true


func close_producer_menu() -> void:
	if _producer_panel != null:
		_producer_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if player != null:
		player._mouse_captured = true


func _sync_player_run_buffs(reset_hp_to_max: bool) -> void:
	if player == null:
		return
	player.max_health = 100.0 + run_state.bonus_max_hp
	player.max_armor = 100.0 + run_state.bonus_max_armor
	player.heal_item_amount = 50.0 + run_state.heal_bonus
	if reset_hp_to_max:
		player.health = player.max_health
	player.throw_speed_multiplier = run_state.throw_speed_mult
	player.takedown_bonus_hp = run_state.takedown_hp_bonus
	player.bullet_time_max = 6.0 * run_state.bullet_time_mult
	player.cool_kill_refill_mult = run_state.cool_kill_mult
	player.move_speed_mult = run_state.move_speed_mult
	player.damage_reduction = run_state.damage_reduction
	if run_state.pending_free_plates > 0:
		player.add_armor_plate(run_state.pending_free_plates)
		run_state.pending_free_plates = 0
	if run_state.pending_free_medkits > 0:
		player.add_medkit(run_state.pending_free_medkits)
		run_state.pending_free_medkits = 0
	if player.weapon != null:
		player.weapon.damage_multiplier = run_state.damage_mult
		player.weapon.reload_speed_multiplier = run_state.reload_mult
		player.weapon.headshot_damage_mult = run_state.headshot_mult
		player.weapon.fire_rate_mult = run_state.fire_rate_mult
		player.weapon.ammo_pickup_mult = run_state.ammo_pickup_mult
		player.weapon.grenade_cd_mult = run_state.grenade_cd_mult


func collect_run_money(amount: int) -> void:
	var gained: int = run_state.add_money(amount)
	if _reward_toast != null:
		_reward_toast.text = "+$%d CASH  (AT-RISK: $%d)" % [gained, run_state.run_money]
		_reward_toast.modulate = Color(0.45, 1.0, 0.58, 1.0)
		_reward_toast.visible = true
		_reward_toast_timer = 1.8


func collect_weapon_part(variety: String) -> void:
	run_state.add_part(variety)
	if _reward_toast != null:
		_reward_toast.text = "+1 PART: %s  (TOTAL: %d)" % [variety, run_state.get_total_run_parts()]
		_reward_toast.modulate = Color(0.32, 0.88, 1.0, 1.0)
		_reward_toast.visible = true
		_reward_toast_timer = 2.0


func show_producer_comms(msg: String, duration: float = 5.5) -> void:
	if _comms_panel == null or _comms_label == null:
		return
	_comms_label.text = msg
	_comms_panel.visible = true
	_comms_timer = duration


func _get_floor_intro_comms(flr: int, theme_n: String) -> String:
	match flr:
		1:
			return "PRODUCER: Rina, welcome to THE AMBROSIA (B1F - %s). Hit the red Emergency Alarm [E] to clear the clubbers before you open fire." % theme_n
		2:
			return "PRODUCER: Deeper sublevel (B2F - %s). Security is tighter down here - watch your HP, grab weapon parts, and trigger the Alarm [E]." % theme_n
		_:
			return "PRODUCER: B%dF (%s). Your old crew's signal is still below us. Clear the room via the Alarm [E] or extract at the elevator." % [flr, theme_n]


func _setup_ambrosia_hud() -> void:
	if _minimal_hud == null:
		return

	var run_pill := PanelContainer.new()
	run_pill.name = "AmbrosiaRunPill"
	run_pill.set_anchors_preset(Control.PRESET_TOP_LEFT)
	run_pill.offset_left = 18.0
	run_pill.offset_top = 14.0
	run_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rp_style := StyleBoxFlat.new()
	rp_style.bg_color = Color(0.04, 0.05, 0.09, 0.80)
	rp_style.border_color = Color(0.95, 0.25, 0.72, 0.78)
	rp_style.set_border_width_all(2)
	rp_style.set_corner_radius_all(8)
	rp_style.set_content_margin_all(8)
	run_pill.add_theme_stylebox_override("panel", rp_style)
	_minimal_hud.add_child(run_pill)

	_ambrosia_run_label = Label.new()
	_ambrosia_run_label.name = "AmbrosiaRunLabel"
	_ambrosia_run_label.text = "THE AMBROSIA  •  FREE ROAM"
	_ambrosia_run_label.add_theme_font_size_override("font_size", 13)
	_ambrosia_run_label.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0, 0.96))
	run_pill.add_child(_ambrosia_run_label)

	_comms_panel = PanelContainer.new()
	_comms_panel.name = "ProducerCommsPanel"
	_comms_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_comms_panel.offset_left = -330.0
	_comms_panel.offset_right = 330.0
	_comms_panel.offset_top = 56.0
	_comms_panel.offset_bottom = 114.0
	_comms_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_comms_panel.visible = false
	var cp_style := StyleBoxFlat.new()
	cp_style.bg_color = Color(0.04, 0.06, 0.12, 0.86)
	cp_style.border_color = Color(0.22, 0.88, 1.0, 0.85)
	cp_style.set_border_width_all(2)
	cp_style.set_corner_radius_all(8)
	cp_style.set_content_margin_all(8)
	_comms_panel.add_theme_stylebox_override("panel", cp_style)
	_minimal_hud.add_child(_comms_panel)

	_comms_label = Label.new()
	_comms_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_comms_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_comms_label.add_theme_font_size_override("font_size", 14)
	_comms_label.add_theme_color_override("font_color", Color(0.84, 0.96, 1.0, 1.0))
	_comms_panel.add_child(_comms_label)

	_interact_prompt_label = Label.new()
	_interact_prompt_label.name = "AmbrosiaInteractPrompt"
	_interact_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_interact_prompt_label.offset_left = -280.0
	_interact_prompt_label.offset_right = 280.0
	_interact_prompt_label.offset_top = -196.0
	_interact_prompt_label.offset_bottom = -166.0
	_interact_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_prompt_label.add_theme_font_size_override("font_size", 17)
	_interact_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.34, 0.28, 1.0))
	_interact_prompt_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.96))
	_interact_prompt_label.add_theme_constant_override("outline_size", 4)
	_interact_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_prompt_label.visible = false
	_minimal_hud.add_child(_interact_prompt_label)

	# Elevator Buff + Descend / Extract Panel
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		return

	_elevator_panel = PanelContainer.new()
	_elevator_panel.name = "ElevatorPanel"
	_elevator_panel.set_anchors_preset(Control.PRESET_CENTER)
	_elevator_panel.offset_left = -310.0
	_elevator_panel.offset_right = 310.0
	_elevator_panel.offset_top = -220.0
	_elevator_panel.offset_bottom = 220.0
	_elevator_panel.visible = false
	var ep_style := StyleBoxFlat.new()
	ep_style.bg_color = Color(0.05, 0.06, 0.11, 0.94)
	ep_style.border_color = Color(0.25, 0.90, 1.0, 0.90)
	ep_style.set_border_width_all(2)
	ep_style.set_corner_radius_all(10)
	ep_style.set_content_margin_all(16)
	_elevator_panel.add_theme_stylebox_override("panel", ep_style)
	hud.add_child(_elevator_panel)

	var ev_box := VBoxContainer.new()
	ev_box.add_theme_constant_override("separation", 10)
	_elevator_panel.add_child(ev_box)

	var ev_title := Label.new()
	ev_title.text = "BROKEN MIRROR — CHOOSE YOUR REFLECTION (BUFF)"
	ev_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev_title.add_theme_font_size_override("font_size", 20)
	ev_title.add_theme_color_override("font_color", Color(0.72, 0.94, 1.0, 1.0))
	ev_box.add_child(ev_title)

	_elevator_info_label = Label.new()
	_elevator_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_elevator_info_label.add_theme_font_size_override("font_size", 14)
	ev_box.add_child(_elevator_info_label)

	_elevator_buff_buttons.clear()
	for bi in range(4):
		var b := Button.new()
		b.custom_minimum_size = Vector2(0.0, 52.0)
		var b_idx: int = bi
		b.pressed.connect(func() -> void:
			if b_idx < _elevator_buff_ids.size():
				select_elevator_buff(_elevator_buff_ids[b_idx])
		)
		ev_box.add_child(b)
		_elevator_buff_buttons.append(b)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	ev_box.add_child(act_row)

	_elevator_descend_btn = Button.new()
	_elevator_descend_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_elevator_descend_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_elevator_descend_btn.text = "▼ GO DOWN DEEPER"
	_elevator_descend_btn.pressed.connect(descend_to_next_floor)
	act_row.add_child(_elevator_descend_btn)

	_elevator_extract_btn = Button.new()
	_elevator_extract_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_elevator_extract_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_elevator_extract_btn.text = "▲ GO UP (EXTRACT)"
	_elevator_extract_btn.pressed.connect(extract_to_surface)
	act_row.add_child(_elevator_extract_btn)

	# Producer Apartment Briefing Panel
	_producer_panel = PanelContainer.new()
	_producer_panel.name = "ProducerPanel"
	_producer_panel.set_anchors_preset(Control.PRESET_CENTER)
	_producer_panel.offset_left = -280.0
	_producer_panel.offset_right = 280.0
	_producer_panel.offset_top = -130.0
	_producer_panel.offset_bottom = 130.0
	_producer_panel.visible = false
	_producer_panel.add_theme_stylebox_override("panel", ep_style)
	hud.add_child(_producer_panel)

	var pr_box := VBoxContainer.new()
	pr_box.add_theme_constant_override("separation", 12)
	_producer_panel.add_child(pr_box)

	var pr_title := Label.new()
	pr_title.text = "PRODUCER — APARTMENT BRIEFING"
	pr_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pr_title.add_theme_font_size_override("font_size", 20)
	pr_title.add_theme_color_override("font_color", Color(0.38, 0.96, 1.0, 1.0))
	pr_box.add_child(pr_title)

	var pr_desc := Label.new()
	pr_desc.text = "Everyone in your apartment is gone, Rina.\nThe trace leads straight down into THE AMBROSIA.\nReady for me to drop you into B1F?"
	pr_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pr_desc.add_theme_font_size_override("font_size", 14)
	pr_box.add_child(pr_desc)

	var pr_go := Button.new()
	pr_go.custom_minimum_size = Vector2(0.0, 46.0)
	pr_go.text = "⬇ TAKE ME TO THE AMBROSIA (B1F)"
	pr_go.pressed.connect(func() -> void:
		close_producer_menu()
		start_level_mode(1, false)
	)
	pr_box.add_child(pr_go)

	var pr_leave := Button.new()
	pr_leave.text = "STAY IN APARTMENT"
	pr_leave.pressed.connect(close_producer_menu)
	pr_box.add_child(pr_leave)

	# Surface Extraction Summary Panel
	_extraction_panel = PanelContainer.new()
	_extraction_panel.name = "ExtractionPanel"
	_extraction_panel.set_anchors_preset(Control.PRESET_CENTER)
	_extraction_panel.offset_left = -290.0
	_extraction_panel.offset_right = 290.0
	_extraction_panel.offset_top = -150.0
	_extraction_panel.offset_bottom = 150.0
	_extraction_panel.visible = false
	_extraction_panel.add_theme_stylebox_override("panel", ep_style)
	hud.add_child(_extraction_panel)

	var ex_box := VBoxContainer.new()
	ex_box.add_theme_constant_override("separation", 12)
	_extraction_panel.add_child(ex_box)

	var ex_title := Label.new()
	ex_title.text = "SURFACE EXTRACTION COMPLETE"
	ex_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ex_title.add_theme_font_size_override("font_size", 22)
	ex_title.add_theme_color_override("font_color", Color(0.45, 1.0, 0.58, 1.0))
	ex_box.add_child(ex_title)

	_extraction_summary_label = Label.new()
	_extraction_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_extraction_summary_label.add_theme_font_size_override("font_size", 14)
	ex_box.add_child(_extraction_summary_label)

	var ex_row := HBoxContainer.new()
	ex_row.add_theme_constant_override("separation", 10)
	ex_box.add_child(ex_row)

	var new_run_btn := Button.new()
	new_run_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_run_btn.text = "NEW DESCENT (B1F)"
	new_run_btn.pressed.connect(func() -> void:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if player != null:
			player._mouse_captured = true
		start_level_mode(1, false)
	)
	ex_row.add_child(new_run_btn)

	var free_btn := Button.new()
	free_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	free_btn.text = "FREE ROAM"
	free_btn.pressed.connect(func() -> void:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if player != null:
			player._mouse_captured = true
		start_free_roam_mode()
	)
	ex_row.add_child(free_btn)

	# Black-Market Vendor Panel (1 purchase per floor)
	_vendor_panel = PanelContainer.new()
	_vendor_panel.name = "VendorPanel"
	_vendor_panel.set_anchors_preset(Control.PRESET_CENTER)
	_vendor_panel.offset_left = -280.0
	_vendor_panel.offset_right = 280.0
	_vendor_panel.offset_top = -170.0
	_vendor_panel.offset_bottom = 170.0
	_vendor_panel.visible = false
	var vp_style := StyleBoxFlat.new()
	vp_style.bg_color = Color(0.06, 0.04, 0.12, 0.94)
	vp_style.border_color = Color(0.85, 0.34, 1.0, 0.90)
	vp_style.set_border_width_all(2)
	vp_style.set_corner_radius_all(10)
	vp_style.set_content_margin_all(16)
	_vendor_panel.add_theme_stylebox_override("panel", vp_style)
	hud.add_child(_vendor_panel)

	var v_box := VBoxContainer.new()
	v_box.add_theme_constant_override("separation", 10)
	_vendor_panel.add_child(v_box)

	var v_title := Label.new()
	v_title.text = "BLACK MARKET DEALER (1 PURCHASE / FLOOR)"
	v_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_title.add_theme_font_size_override("font_size", 19)
	v_title.add_theme_color_override("font_color", Color(0.88, 0.48, 1.0, 1.0))
	v_box.add_child(v_title)

	_vendor_info_label = Label.new()
	_vendor_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vendor_info_label.add_theme_font_size_override("font_size", 14)
	v_box.add_child(_vendor_info_label)

	_vendor_armor_btn = Button.new()
	_vendor_armor_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_vendor_armor_btn.text = "BUY BALLISTIC ARMOR (+50 ARMOR, ANTI-KNOCKDOWN) — $100"
	_vendor_armor_btn.pressed.connect(func() -> void: buy_vendor_armor())
	v_box.add_child(_vendor_armor_btn)

	_vendor_health_btn = Button.new()
	_vendor_health_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_vendor_health_btn.text = "BUY TRAUMA PATCH (FULL HP + 1 MEDKIT) — $80"
	_vendor_health_btn.pressed.connect(func() -> void: buy_vendor_health())
	v_box.add_child(_vendor_health_btn)

	var v_close := Button.new()
	v_close.text = "LEAVE"
	v_close.pressed.connect(close_vendor_menu)
	v_box.add_child(v_close)


func open_vendor_menu() -> void:
	return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player != null:
		player._mouse_captured = false
	var cash_avail: int = run_state.get_total_spendable_money()
	if _vendor_info_label != null:
		var hp_n: int = ceili(player.health) if player != null else 100
		var arm_n: int = ceili(player.armor) if player != null else 0
		_vendor_info_label.text = "SPENDABLE CASH: $%d  (RUN: $%d | STASH: $%d)\nRINA HP: %d  •  ARMOR: %d" % [cash_avail, run_state.run_money, run_state.banked_money, hp_n, arm_n]
	if _vendor_armor_btn != null:
		_vendor_armor_btn.disabled = (cash_avail < 100)
	if _vendor_health_btn != null:
		_vendor_health_btn.disabled = (cash_avail < 80)
	_vendor_panel.visible = true


func close_vendor_menu() -> void:
	if _vendor_panel != null:
		_vendor_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if player != null:
		player._mouse_captured = true


func buy_vendor_armor() -> bool:
	if _vendor_used_this_floor or player == null:
		return false
	if not run_state.spend_money(100):
		return false
	player.add_armor(50.0)
	if player.has_method("add_armor_plate"):
		player.add_armor_plate(1)
	_finalize_vendor_purchase("PURCHASED BALLISTIC ARMOR (+50 SHD +1 PLATE)")
	return true


func buy_vendor_health() -> bool:
	if _vendor_used_this_floor or player == null:
		return false
	if not run_state.spend_money(80):
		return false
	player.health = player.max_health
	player.add_medkit(1)
	_finalize_vendor_purchase("PURCHASED TRAUMA PATCH (FULL HP +1 MEDKIT)")
	return true


func _finalize_vendor_purchase(toast_msg: String) -> void:
	_vendor_used_this_floor = true
	SFXManager.play_2d(get_tree(), "cash_pickup", -1.0, 0.04)
	for node in get_tree().get_nodes_in_group("club_vendor_labels"):
		if node is Label3D:
			(node as Label3D).text = "BLACK MARKET — SOLD OUT"
			(node as Label3D).modulate = Color(0.55, 0.55, 0.60, 0.75)
	for node in get_tree().get_nodes_in_group("club_vendor_lights"):
		if node is OmniLight3D:
			(node as OmniLight3D).light_energy = 0.4
	if _reward_toast != null:
		_reward_toast.text = toast_msg
		_reward_toast.modulate = Color(0.86, 0.48, 1.0, 1.0)
		_reward_toast.visible = true
		_reward_toast_timer = 2.4
	close_vendor_menu()


func _update_ambrosia_hud_values() -> void:
	if _ambrosia_run_label != null:
		var theme_n: String = str(last_stage_info.get("theme_name", "CLUB"))
		if game_mode == GameMode.LEVEL_MODE:
			_ambrosia_run_label.text = "AMBROSIA B%dF (%s)  •  ♪ %s\nCASH: $%d  •  PARTS: %d  •  BANKED: $%d" % [
				current_level,
				theme_n,
				_current_track_name,
				run_state.run_money,
				run_state.get_total_run_parts(),
				run_state.banked_money,
			]
		else:
			_ambrosia_run_label.text = "THE AMBROSIA  •  FREE ROAM (%s)  •  ♪ %s\nSTASH: $%d (%d PARTS)  •  PRESS [F2] TO DESCEND" % [
				theme_n,
				_current_track_name,
				run_state.banked_money,
				run_state.get_total_banked_parts(),
			]

	if _interact_prompt_label != null and player != null:
		if player.state == PlayerController.State.SEATED:
			_interact_prompt_label.text = "🪑 [E / WASD] STAND UP"
			_interact_prompt_label.add_theme_color_override("font_color", Color(0.52, 0.92, 1.0, 1.0))
			_interact_prompt_label.visible = true
			return
		if floor_phase == FloorPhase.APARTMENT_HUB:
			var prod_p2: Vector3 = _apartment_info.get("producer_pos", Vector3(-1.6, 0.0, 53.4)) as Vector3
			if player.global_position.distance_to(prod_p2) <= 3.3:
				_interact_prompt_label.text = "🎙 [E] TALK TO PRODUCER (GO TO THE AMBROSIA)"
				_interact_prompt_label.add_theme_color_override("font_color", Color(0.38, 0.96, 1.0, 1.0))
				_interact_prompt_label.visible = true
				return
			var apt_elev: Vector3 = _apartment_info.get("elevator_door_pos", Vector3(0.0, 0.0, 51.8)) as Vector3
			if player.global_position.distance_to(apt_elev) <= 3.4:
				_interact_prompt_label.text = "FREIGHT ACCESS — TALK TO PRODUCER FIRST [E]"
				_interact_prompt_label.add_theme_color_override("font_color", Color(0.75, 0.80, 0.85, 1.0))
				_interact_prompt_label.visible = true
			else:
				var apt_seat: FurnitureProp = _find_nearest_seat(1.95)
				if apt_seat != null:
					_interact_prompt_label.text = "🪑 [E] SIT — %s" % apt_seat.furniture_label
					_interact_prompt_label.add_theme_color_override("font_color", Color(0.52, 0.92, 1.0, 1.0))
					_interact_prompt_label.visible = true
				else:
					_interact_prompt_label.visible = false
			return
		if bool(last_stage_info.get("has_atm", false)):
			var atm_p: Vector3 = last_stage_info.get("atm_pos", Vector3(9999.0, 0.0, 9999.0)) as Vector3
			if player.global_position.distance_to(atm_p) <= 3.2:
				var rem_atm: int = run_state.get_atm_remaining_limit()
				_interact_prompt_label.text = "🏧 [E] SAFE ATM — BANK CASH ($%d / $1000 LIMIT LEFT)" % rem_atm
				_interact_prompt_label.add_theme_color_override("font_color", Color(0.28, 1.0, 0.60, 1.0))
				_interact_prompt_label.visible = true
				return
		if floor_phase == FloorPhase.CLUB_LIVE:
			var a_pos: Vector3 = last_stage_info.get("alarm_pos", Vector3.ZERO) as Vector3
			if player.global_position.distance_to(a_pos) <= 3.1:
				_interact_prompt_label.text = "🚨 [E] TRIGGER EMERGENCY ALARM (START RAID)"
				_interact_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.34, 0.28, 1.0))
				_interact_prompt_label.visible = true
			else:
				_interact_prompt_label.visible = false
		elif floor_phase == FloorPhase.ELEVATOR_READY:
			var e_pos: Vector3 = last_stage_info.get("elevator_pos", Vector3.ZERO) as Vector3
			if player.global_position.distance_to(e_pos) <= 3.8:
				_interact_prompt_label.text = "⬇⬆ WALK IN OR [E] SERVICE ELEVATOR (BROKEN MIRROR)"
				_interact_prompt_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.62, 1.0))
				_interact_prompt_label.visible = true
			else:
				_interact_prompt_label.visible = false
		else:
			var near_seat2: FurnitureProp = _find_nearest_seat(1.95)
			if near_seat2 != null:
				_interact_prompt_label.text = "🪑 [E] SIT — %s" % near_seat2.furniture_label
				_interact_prompt_label.add_theme_color_override("font_color", Color(0.52, 0.92, 1.0, 1.0))
				_interact_prompt_label.visible = true
			else:
				_interact_prompt_label.visible = false


func _find_nearest_seat(max_dist: float = 2.0) -> FurnitureProp:
	if player == null:
		return null
	var best: FurnitureProp = null
	var best_d: float = max_dist
	for node in get_tree().get_nodes_in_group("interactable_seats"):
		if node is FurnitureProp and is_instance_valid(node):
			var fp := node as FurnitureProp
			var d: float = player.global_position.distance_to(fp.global_position)
			if d < best_d:
				best_d = d
				best = fp
	return best


# =========================================================
# HOLD-E RADIAL WEAPON WHEEL & DYNAMIC AI ACCURACY
# =========================================================
const _WHEEL_SLOTS: Array[int] = [
	WeaponComponent.WeaponSlot.PISTOL,
	WeaponComponent.WeaponSlot.SMG,
	WeaponComponent.WeaponSlot.SHOTGUN,
	WeaponComponent.WeaponSlot.SNIPER,
	WeaponComponent.WeaponSlot.GRENADE,
]
const _WHEEL_NAMES: Array[String] = ["PISTOL", "SMG", "SHOTGUN", "SNIPER", "FRAG"]


func _setup_weapon_wheel_hud() -> void:
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		return
	_weapon_wheel_root = Control.new()
	_weapon_wheel_root.name = "WeaponWheelOverlay"
	_weapon_wheel_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_weapon_wheel_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_wheel_root.visible = false
	hud.add_child(_weapon_wheel_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.42)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_wheel_root.add_child(dim)

	var center_box := PanelContainer.new()
	center_box.set_anchors_preset(Control.PRESET_CENTER)
	center_box.offset_left = -95.0
	center_box.offset_right = 95.0
	center_box.offset_top = -36.0
	center_box.offset_bottom = 36.0
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_theme_stylebox_override("panel", _make_hud_panel_style(0.84))
	_weapon_wheel_root.add_child(center_box)

	_wheel_center_label = Label.new()
	_wheel_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wheel_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wheel_center_label.text = "WEAPON WHEEL\nRELEASE [E]"
	_wheel_center_label.add_theme_font_size_override("font_size", 13)
	_wheel_center_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 0.98))
	center_box.add_child(_wheel_center_label)

	_wheel_slot_panels.clear()
	_wheel_slot_labels.clear()
	for i in range(_WHEEL_SLOTS.size()):
		var ang: float = -PI * 0.5 + float(i) * (TAU / float(_WHEEL_SLOTS.size()))
		var offset_v: Vector2 = Vector2(cos(ang), sin(ang)) * 175.0
		var p := PanelContainer.new()
		p.set_anchors_preset(Control.PRESET_CENTER)
		p.offset_left = offset_v.x - 68.0
		p.offset_right = offset_v.x + 68.0
		p.offset_top = offset_v.y - 34.0
		p.offset_bottom = offset_v.y + 34.0
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", _make_hud_panel_style(0.76))
		_weapon_wheel_root.add_child(p)

		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.text = _WHEEL_NAMES[i]
		lbl.add_theme_font_size_override("font_size", 13)
		p.add_child(lbl)

		_wheel_slot_panels.append(p)
		_wheel_slot_labels.append(lbl)

	_wheel_cursor_dot = ColorRect.new()
	_wheel_cursor_dot.set_anchors_preset(Control.PRESET_CENTER)
	_wheel_cursor_dot.size = Vector2(12.0, 12.0)
	_wheel_cursor_dot.color = Color(0.28, 0.92, 1.0, 0.95)
	_wheel_cursor_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_wheel_root.add_child(_wheel_cursor_dot)


func open_weapon_wheel() -> void:
	if player == null or player.state == PlayerController.State.DEAD:
		return
	_weapon_wheel_open = true
	player.weapon_wheel_open = true
	_wheel_cursor = Vector2.ZERO
	_wheel_selected_slot = player.weapon.current_slot if player.weapon != null else WeaponComponent.WeaponSlot.PISTOL
	if _weapon_wheel_root != null:
		_weapon_wheel_root.visible = true
	_refresh_weapon_wheel_visuals()
	SFXManager.play_2d(get_tree(), "slowmo_in", -6.0, 0.03)


func update_weapon_wheel_cursor(rel_motion: Vector2) -> void:
	_wheel_cursor += rel_motion * 0.95
	if _wheel_cursor.length() > 140.0:
		_wheel_cursor = _wheel_cursor.normalized() * 140.0
	if _wheel_cursor.length() >= 18.0:
		var best_idx: int = 0
		var best_dot: float = -2.0
		var dir_n: Vector2 = _wheel_cursor.normalized()
		for i in range(_WHEEL_SLOTS.size()):
			var ang: float = -PI * 0.5 + float(i) * (TAU / float(_WHEEL_SLOTS.size()))
			var wedge_dir := Vector2(cos(ang), sin(ang))
			var d: float = dir_n.dot(wedge_dir)
			if d > best_dot:
				best_dot = d
				best_idx = i
		_wheel_selected_slot = _WHEEL_SLOTS[best_idx]


func close_weapon_wheel(apply_selection: bool = true) -> void:
	if not _weapon_wheel_open:
		return
	_weapon_wheel_open = false
	if player != null:
		player.weapon_wheel_open = false
		if apply_selection and player.weapon != null:
			if _wheel_selected_slot == WeaponComponent.WeaponSlot.GRENADE or bool(player.weapon._unlocked_weapons.get(_wheel_selected_slot, false)):
				player.weapon.set_tier(_wheel_selected_slot)
	if _weapon_wheel_root != null:
		_weapon_wheel_root.visible = false
	SFXManager.play_2d(get_tree(), "slowmo_out", -6.0, 0.03)


func _refresh_weapon_wheel_visuals() -> void:
	if _weapon_wheel_root == null or player == null or player.weapon == null:
		return
	if _wheel_cursor_dot != null:
		_wheel_cursor_dot.offset_left = _wheel_cursor.x - 6.0
		_wheel_cursor_dot.offset_right = _wheel_cursor.x + 6.0
		_wheel_cursor_dot.offset_top = _wheel_cursor.y - 6.0
		_wheel_cursor_dot.offset_bottom = _wheel_cursor.y + 6.0

	var sel_name: String = "PISTOL"
	for i in range(_WHEEL_SLOTS.size()):
		var sl: int = _WHEEL_SLOTS[i]
		var unlocked: bool = (sl == WeaponComponent.WeaponSlot.GRENADE or bool(player.weapon._unlocked_weapons.get(sl, false)))
		var is_sel: bool = (sl == _wheel_selected_slot)
		if is_sel:
			sel_name = _WHEEL_NAMES[i]
		var ammo_str: String = ""
		if sl == WeaponComponent.WeaponSlot.GRENADE:
			var g_cd: float = player.weapon.get_grenade_cooldown()
			ammo_str = "RDY" if g_cd <= 0.0 else "%.1fs" % g_cd
		elif unlocked:
			var mag_c: int = int(player.weapon._mag_ammo.get(sl, 0))
			var res_c: int = int(player.weapon._reserve_ammo.get(sl, 0))
			ammo_str = "%d / %d" % [mag_c, res_c]
		else:
			ammo_str = "LOCKED"

		if i < _wheel_slot_labels.size():
			_wheel_slot_labels[i].text = "[%d] %s\n%s" % [i + 1, _WHEEL_NAMES[i], ammo_str]
			if not unlocked:
				_wheel_slot_labels[i].add_theme_color_override("font_color", Color(0.55, 0.58, 0.65, 0.55))
			elif is_sel:
				_wheel_slot_labels[i].add_theme_color_override("font_color", Color(0.28, 0.96, 1.0, 1.0))
			else:
				_wheel_slot_labels[i].add_theme_color_override("font_color", Color(0.92, 0.94, 0.98, 0.90))

		if i < _wheel_slot_panels.size():
			_wheel_slot_panels[i].scale = Vector2(1.10, 1.10) if is_sel else Vector2.ONE
			_wheel_slot_panels[i].modulate = Color(1.18, 1.24, 1.32, 1.0) if is_sel else (Color(1.0, 1.0, 1.0, 0.90) if unlocked else Color(0.65, 0.65, 0.72, 0.55))

	if _wheel_center_label != null:
		_wheel_center_label.text = "%s\nRELEASE [E]" % sel_name


func get_remaining_enemy_count() -> int:
	var alive_cnt: int = 0
	if enemies_root != null:
		for child in enemies_root.get_children():
			if child is EnemyAI and (child as EnemyAI).ai_state != EnemyAI.AIState.DEAD:
				alive_cnt += 1
	if game_mode == GameMode.LEVEL_MODE:
		alive_cnt += maxi(_level_reinforcements_left, 0)
	return alive_cnt


func get_ai_accuracy_factor() -> float:
	var rem: int = get_remaining_enemy_count()
	return 1.0 if rem <= 4 else 0.60


func set_music_volume_percent(pct: float) -> void:
	_music_vol_pct = clampf(pct, 0.0, 100.0)
	if _music_mgr != null:
		_music_mgr.set_music_volume(_music_vol_pct / 100.0)
	if _music_vol_val_lbl != null:
		_music_vol_val_lbl.text = "%d%%" % roundi(_music_vol_pct)
	if _music_vol_slider != null and not is_equal_approx(_music_vol_slider.value, _music_vol_pct):
		_music_vol_slider.set_value_no_signal(_music_vol_pct)
	_save_audio_settings()


func set_sfx_volume_percent(pct: float) -> void:
	_sfx_vol_pct = clampf(pct, 0.0, 100.0)
	SFXManager.set_sfx_volume(_sfx_vol_pct / 100.0)
	if _sfx_vol_val_lbl != null:
		_sfx_vol_val_lbl.text = "%d%%" % roundi(_sfx_vol_pct)
	if _sfx_vol_slider != null and not is_equal_approx(_sfx_vol_slider.value, _sfx_vol_pct):
		_sfx_vol_slider.set_value_no_signal(_sfx_vol_pct)
	_save_audio_settings()


func _update_own_music_options_meter() -> void:
	if _own_music_meter_fill == null or _own_music_status_lbl == null or _music_mgr == null:
		return
	if not _music_mgr.own_music_mode:
		_own_music_status_lbl.text = "BG Audio: OFF"
		_own_music_status_lbl.add_theme_color_override("font_color", Color(0.65, 0.70, 0.80))
		_own_music_meter_fill.anchor_right = 0.0
		return
	var lvl: float = clampf(maxf(_music_mgr.beat_pulse, _music_mgr.bass_energy * 0.85), 0.0, 1.0)
	_own_music_meter_fill.anchor_right = lvl
	_own_music_meter_fill.color = Color(1.0, 0.25, 0.78) if _music_mgr.beat_pulse > 0.55 else Color(0.20, 0.95, 1.0)
	if _music_mgr.own_music_connected:
		_own_music_status_lbl.text = "BG Audio: LIVE ●"
		_own_music_status_lbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.65))
	else:
		_own_music_status_lbl.text = "BG Audio: WAITING..."
		_own_music_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))


func set_own_music_mode(enabled: bool) -> void:
	own_music_mode_enabled = enabled
	if _music_mgr != null:
		_music_mgr.set_own_music_mode(enabled)
		_current_track_name = _music_mgr.get_current_track_name()
	if _own_music_check != null:
		_own_music_check.set_pressed_no_signal(enabled)
	_save_audio_settings()


func set_own_music_sensitivity_percent(pct: float) -> void:
	own_music_sensitivity_pct = clampf(pct, 50.0, 250.0)
	if _music_mgr != null:
		_music_mgr.set_own_music_sensitivity(own_music_sensitivity_pct / 100.0)
	if _own_music_sens_slider != null:
		_own_music_sens_slider.set_value_no_signal(own_music_sensitivity_pct)
	if _own_music_sens_val_lbl != null:
		_own_music_sens_val_lbl.text = "%d%%" % roundi(own_music_sensitivity_pct)
	_save_audio_settings()


func _save_audio_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_pct", _music_vol_pct)
	cfg.set_value("audio", "sfx_pct", _sfx_vol_pct)
	cfg.set_value("audio", "music_shake", music_shake_enabled)
	cfg.set_value("audio", "own_music_mode", own_music_mode_enabled)
	cfg.set_value("audio", "own_music_sensitivity_pct", own_music_sensitivity_pct)
	cfg.set_value("graphics", "preset", gfx_preset)
	cfg.set_value("graphics", "shadows", gfx_shadows_enabled)
	cfg.set_value("graphics", "rim_lighting", gfx_rim_enabled)
	cfg.set_value("graphics", "ao", gfx_ao_enabled)
	cfg.set_value("graphics", "bloom", gfx_bloom_enabled)
	cfg.set_value("graphics", "ambient_pct", gfx_ambient_pct)
	cfg.set_value("graphics", "cull_dist", gfx_cull_dist)
	cfg.set_value("graphics", "retro_crt_level", retro_crt_level)
	cfg.set_value("graphics", "euphoria_preset", euphoria_preset)
	cfg.save("user://ambrosia_settings.cfg")


func _load_audio_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://ambrosia_settings.cfg") == OK:
		_music_vol_pct = clampf(float(cfg.get_value("audio", "music_pct", 85.0)), 0.0, 100.0)
		_sfx_vol_pct = clampf(float(cfg.get_value("audio", "sfx_pct", 90.0)), 0.0, 100.0)
		music_shake_enabled = bool(cfg.get_value("audio", "music_shake", true))
		own_music_mode_enabled = bool(cfg.get_value("audio", "own_music_mode", false))
		own_music_sensitivity_pct = clampf(float(cfg.get_value("audio", "own_music_sensitivity_pct", 100.0)), 50.0, 250.0)
		gfx_preset = clampi(int(cfg.get_value("graphics", "preset", 2)), 0, 2)
		gfx_shadows_enabled = bool(cfg.get_value("graphics", "shadows", true))
		gfx_rim_enabled = bool(cfg.get_value("graphics", "rim_lighting", true))
		gfx_ao_enabled = bool(cfg.get_value("graphics", "ao", true))
		gfx_bloom_enabled = bool(cfg.get_value("graphics", "bloom", true))
		gfx_ambient_pct = clampf(float(cfg.get_value("graphics", "ambient_pct", 36.0)), 10.0, 100.0)
		gfx_cull_dist = clampf(float(cfg.get_value("graphics", "cull_dist", 26.0)), 12.0, 48.0)
		retro_crt_level = clampi(int(cfg.get_value("graphics", "retro_crt_level", 2)), 0, 3)
		euphoria_preset = clampi(int(cfg.get_value("graphics", "euphoria_preset", 0)), 0, 2)
	EuphoriaSDKScript.set_active_preset(euphoria_preset)
	if _gfx_crt_opt != null:
		_gfx_crt_opt.selected = retro_crt_level
	if _gfx_euphoria_opt != null:
		_gfx_euphoria_opt.selected = euphoria_preset
	_sync_graphics_ui()
	apply_graphics_settings()
	if _music_mgr != null:
		_music_mgr.set_music_volume(_music_vol_pct / 100.0)
		_music_mgr.set_own_music_sensitivity(own_music_sensitivity_pct / 100.0)
		_music_mgr.set_own_music_mode(own_music_mode_enabled)
	SFXManager.set_sfx_volume(_sfx_vol_pct / 100.0)
	if _own_music_check != null:
		_own_music_check.set_pressed_no_signal(own_music_mode_enabled)
	if _own_music_sens_slider != null:
		_own_music_sens_slider.set_value_no_signal(own_music_sensitivity_pct)
	if _own_music_sens_val_lbl != null:
		_own_music_sens_val_lbl.text = "%d%%" % roundi(own_music_sensitivity_pct)
	if _music_vol_slider != null:
		_music_vol_slider.set_value_no_signal(_music_vol_pct)
	if _music_vol_val_lbl != null:
		_music_vol_val_lbl.text = "%d%%" % roundi(_music_vol_pct)
	if _sfx_vol_slider != null:
		_sfx_vol_slider.set_value_no_signal(_sfx_vol_pct)
	if _sfx_vol_val_lbl != null:
		_sfx_vol_val_lbl.text = "%d%%" % roundi(_sfx_vol_pct)
	if _music_shake_check != null:
		_music_shake_check.set_pressed_no_signal(music_shake_enabled)


func start_apartment_hub() -> void:
	_exit_menu_and_editor_states()
	game_mode = GameMode.FREE_ROAM
	floor_phase = FloorPhase.APARTMENT_HUB
	_close_elevator_and_extraction_ui()
	_clear_all_enemies_and_gibs()
	if _apartment_root != null:
		_apartment_info = ApartmentBuilder.build_rundown_apartment(_apartment_root, Vector3(0.0, 0.0, 56.0))
	if player != null:
		player.combat_locked_pre_alarm = true
		if player.has_method("reset_for_new_level"):
			player.reset_for_new_level(_apartment_info.get("spawn_pos", Vector3(0.0, 0.08, 58.4)) as Vector3, true, true)
	if _music_mgr != null:
		_music_mgr.set_apartment_quiet(true)
	show_producer_comms("PRODUCER: Your shared apartment's trashed, Rina... Everyone's gone. Walk over and talk to me [E] when you're ready for THE AMBROSIA.", 7.0)


func use_club_atm() -> int:
	var dep: int = run_state.deposit_via_atm(-1)
	if dep > 0:
		SFXManager.play_2d(get_tree(), "cash_pickup", -1.5, 0.03)
		if _reward_toast != null:
			_reward_toast.text = "ATM BANKED +$%d  (LIMIT LEFT: $%d)" % [dep, run_state.get_atm_remaining_limit()]
			_reward_toast.modulate = Color(0.32, 1.0, 0.62, 1.0)
			_reward_toast.visible = true
			_reward_toast_timer = 2.4
	else:
		if _reward_toast != null:
			_reward_toast.text = "ATM: NO CASH TO BANK OR $1000 RUN LIMIT REACHED"
			_reward_toast.modulate = Color(1.0, 0.68, 0.25, 1.0)
			_reward_toast.visible = true
			_reward_toast_timer = 2.0
	return dep


# ─── Main Menu & Level Editor Integration ─────────────────────────────────────

func _setup_main_menu_ui() -> void:
	_main_menu_cam = Camera3D.new()
	_main_menu_cam.name = "MainMenuCamera"
	_main_menu_cam.fov = 58.0
	_main_menu_cam.far = 160.0
	add_child(_main_menu_cam)

	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		return
	_main_menu_overlay = Control.new()
	_main_menu_overlay.name = "MainMenuOverlay"
	_main_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_menu_overlay.visible = false
	hud.add_child(_main_menu_overlay)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.03, 0.06, 0.48)
	_main_menu_overlay.add_child(backdrop)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	panel.offset_left = 64.0
	panel.offset_right = 430.0
	panel.offset_top = -220.0
	panel.offset_bottom = 220.0
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.05, 0.05, 0.10, 0.88)
	pstyle.border_color = Color(0.95, 0.22, 0.78, 0.85)
	pstyle.set_border_width_all(2)
	pstyle.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", pstyle)
	_main_menu_overlay.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "THE AMBROSIA"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.98, 0.26, 0.82))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "UNDERGROUND NIGHTCLUB TACTICAL ACTION"
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.32, 0.92, 1.0))
	vb.add_child(sub)

	var b_play := Button.new()
	b_play.name = "MainMenuPlayButton"
	b_play.text = "PLAY CAMPAIGN (APARTMENT)"
	b_play.custom_minimum_size = Vector2(0, 44)
	b_play.pressed.connect(start_apartment_hub)
	vb.add_child(b_play)

	var b_editor := Button.new()
	b_editor.name = "MainMenuEditorButton"
	b_editor.text = "LEVEL EDITOR"
	b_editor.custom_minimum_size = Vector2(0, 44)
	b_editor.pressed.connect(func() -> void: open_level_editor(0))
	vb.add_child(b_editor)

	var b_assets := Button.new()
	b_assets.name = "MainMenuAssetsButton"
	b_assets.text = "ASSET MANAGER (PREVIEW • MAPS • ASEPRITE)"
	b_assets.custom_minimum_size = Vector2(0, 40)
	b_assets.pressed.connect(func() -> void:
		open_level_editor(1)
		if _level_editor != null:
			_level_editor.open_asset_manager("materials")
	)
	vb.add_child(b_assets)

	var b_free := Button.new()
	b_free.name = "MainMenuFreeRoamButton"
	b_free.text = "FREE ROAM SANDBOX"
	b_free.custom_minimum_size = Vector2(0, 40)
	b_free.pressed.connect(start_free_roam_mode)
	vb.add_child(b_free)

	var b_opts := Button.new()
	b_opts.name = "MainMenuOptionsButton"
	b_opts.text = "OPTIONS (AUDIO & SHAKE)"
	b_opts.custom_minimum_size = Vector2(0, 40)
	b_opts.pressed.connect(func() -> void:
		toggle_pause()
		if _pause_main_box != null:
			_pause_main_box.visible = false
		if _pause_options_box != null:
			_pause_options_box.visible = true
	)
	vb.add_child(b_opts)

	var b_quit := Button.new()
	b_quit.name = "MainMenuQuitButton"
	b_quit.text = "QUIT"
	b_quit.custom_minimum_size = Vector2(0, 38)
	b_quit.pressed.connect(func() -> void: get_tree().quit())
	vb.add_child(b_quit)

	_playtest_banner = Label.new()
	_playtest_banner.name = "PlaytestReturnBanner"
	_playtest_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_playtest_banner.offset_top = 8.0
	_playtest_banner.offset_bottom = 32.0
	_playtest_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_playtest_banner.text = "EDITOR PLAYTEST ACTIVE  -  PRESS [F5] TO RETURN TO LEVEL EDITOR"
	_playtest_banner.add_theme_color_override("font_color", Color(0.28, 0.98, 1.0))
	_playtest_banner.visible = false
	hud.add_child(_playtest_banner)


func _setup_level_editor() -> void:
	_level_editor = LevelEditorController.new()
	_level_editor.name = "LevelEditorController"
	add_child(_level_editor)
	_level_editor.setup(self)
	_level_editor.playtest_requested.connect(playtest_custom_level_data)
	_level_editor.exit_to_main_menu_requested.connect(open_main_menu)


func _set_gameplay_hud_visible(vis: bool) -> void:
	if _minimal_hud != null:
		_minimal_hud.visible = vis
	if crosshair_root != null:
		crosshair_root.visible = vis
	if _pause_hint != null:
		_pause_hint.visible = vis
	if _blood_overlay != null:
		_blood_overlay.visible = vis
	if _gun_juice_overlay != null:
		_gun_juice_overlay.visible = vis


func _exit_menu_and_editor_states() -> void:
	if _main_menu_overlay != null:
		_main_menu_overlay.visible = false
	if _main_menu_cam != null:
		_main_menu_cam.current = false
	if _level_editor != null and _level_editor.is_editor_active():
		_level_editor.set_active(false)
	_playtesting_editor_level = false
	if _playtest_banner != null:
		_playtest_banner.visible = false
	_set_gameplay_hud_visible(true)
	if player != null:
		player.visible = true
		player.set_physics_process(true)
		player.set_process(true)
		player._mouse_captured = true
		if player.camera != null:
			player.camera.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func open_main_menu() -> void:
	if get_tree().paused:
		get_tree().paused = false
	if _pause_menu != null:
		_pause_menu.visible = false
	_close_elevator_and_extraction_ui()
	_clear_all_enemies_and_gibs()
	if _level_editor != null:
		_level_editor.set_active(false)
	_playtesting_editor_level = false
	if _playtest_banner != null:
		_playtest_banner.visible = false
	floor_phase = FloorPhase.MAIN_MENU
	_set_gameplay_hud_visible(false)
	if player != null:
		player.visible = false
		player.set_physics_process(false)
		player._mouse_captured = false
	if _main_menu_cam != null:
		_main_menu_cam.current = true
	if _main_menu_overlay != null:
		_main_menu_overlay.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _music_mgr != null:
		_music_mgr.set_elevator_mode(false)
		_music_mgr.set_apartment_quiet(false)
		_music_mgr.play_floor_track(1, false)


func open_level_editor(level_num: int = 0) -> void:
	if get_tree().paused:
		get_tree().paused = false
	if _pause_menu != null:
		_pause_menu.visible = false
	_close_elevator_and_extraction_ui()
	_clear_all_enemies_and_gibs()
	if _main_menu_overlay != null:
		_main_menu_overlay.visible = false
	if _main_menu_cam != null:
		_main_menu_cam.current = false
	_playtesting_editor_level = false
	if _playtest_banner != null:
		_playtest_banner.visible = false
	floor_phase = FloorPhase.LEVEL_EDITOR
	_set_gameplay_hud_visible(false)
	if player != null:
		player.visible = false
		player.set_physics_process(false)
		player._mouse_captured = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _level_editor != null:
		if level_num <= 0:
			_level_editor.open_level_hub()
		else:
			_level_editor.open_editor(level_num)


func playtest_custom_level_data(data: Dictionary) -> void:
	_exit_menu_and_editor_states()
	_playtesting_editor_level = true
	_playtest_death_return_timer = 0.0
	if respawn_banner != null:
		respawn_banner.visible = false
	if _death_mono_overlay != null and _death_mono_overlay.material is ShaderMaterial:
		(_death_mono_overlay.material as ShaderMaterial).set_shader_parameter("intensity", 0.0)
	if _playtest_banner != null:
		_playtest_banner.visible = true
	game_mode = GameMode.LEVEL_MODE
	current_level = maxi(int(data.get("level_num", 1)), 1)
	_clear_all_enemies_and_gibs()
	floor_phase = FloorPhase.CLUB_LIVE
	last_stage_info = CustomLevelData.build_level_into_scene(data, level_geometry, cover_spots_root, spawn_points_root, physics_props_root, int(Time.get_ticks_usec()), {"hide_ceiling": false, "editor_mode": false, "stitch_rooms": true})
	_apply_club_theme_lighting()
	_apply_gym_materials()
	_setup_cover_spots()
	_bake_navigation_smart()
	if _music_mgr != null:
		_music_mgr.set_elevator_mode(false)
		_current_track_name = _music_mgr.play_floor_track(current_level, false)
	if player != null and player.weapon != null:
		player.weapon.configure_for_mode(false, false, 3)
	if player != null:
		player.combat_locked_pre_alarm = (Vector3(last_stage_info.get("alarm_pos", Vector3(9999, 0, 9999))).x < 5000.0)
		player.medkit_count = 2
		player.armor_plate_count = 1
		if player.has_method("reset_for_new_level"):
			player.reset_for_new_level(last_stage_info.get("player_spawn", Vector3(0.0, 0.08, 6.0)), false, false)
		if not player.combat_locked_pre_alarm:
			floor_phase = FloorPhase.BLOODBATH
	var custom_d_spots: Array = last_stage_info.get("dance_floor_spots", []) as Array
	if not custom_d_spots.is_empty():
		_spawn_club_civilians(custom_d_spots.size() * 3)
	current_round = 1
	total_rounds = clampi(int(last_stage_info.get("rounds_count", 1)), 1, 10)
	_spawn_round_wave(1, true)
	_spawn_map_medkits(1)
	_spawn_map_armor_pickups(1)


func return_to_level_editor() -> void:
	if _level_editor == null:
		return
	_playtesting_editor_level = false
	_playtest_death_return_timer = 0.0
	Engine.time_scale = 1.0
	if get_tree().paused:
		get_tree().paused = false
	if _pause_menu != null:
		_pause_menu.visible = false
	if _playtest_banner != null:
		_playtest_banner.visible = false
	if respawn_banner != null:
		respawn_banner.visible = false
	if _death_mono_overlay != null and _death_mono_overlay.material is ShaderMaterial:
		(_death_mono_overlay.material as ShaderMaterial).set_shader_parameter("intensity", 0.0)
	if bullet_time_overlay != null and bullet_time_overlay.material is ShaderMaterial:
		(bullet_time_overlay.material as ShaderMaterial).set_shader_parameter("intensity", 0.0)
	_clear_all_enemies_and_gibs()
	floor_phase = FloorPhase.LEVEL_EDITOR
	_set_gameplay_hud_visible(false)
	if player != null:
		if player.has_method("respawn_player"):
			player.respawn_player(true)
		player.visible = false
		player.set_physics_process(false)
		player._mouse_captured = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_level_editor.resume_after_playtest()
	_level_editor._rebuild_preview()
