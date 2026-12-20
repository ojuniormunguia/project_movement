class_name LevelEditorController
extends Node3D
## AMBROSIA STUDIO — Architect (ceiling cutaway voxel modeling) + 3D Freeroam Level Editor.
## Features screen-projected Push/Pull extrusion, front-face picking, interactive X/Y/Z/Free
## 3D transform gizmos, resizable walls/stairs/props, Door->Room stitching, and Asset Manager.

signal playtest_requested(data: Dictionary)
signal exit_to_main_menu_requested

enum EditorMode { ARCHITECT, FREEROAM }
enum GizmoMode { SELECT, MOVE, ROTATE, SCALE }
enum ArchitectTool {
	SELECT_EXTRUDE,
	PAINT_MATERIAL,
	PLACE_DOOR,
	STAMP_WALL,
	STAMP_STAIRS,
	STAMP_COVER,
	STAMP_DESTR_WALL,
	STAMP_PILLAR,
	STAMP_RISER,
	STAMP_PLAYER_SPAWN,
	STAMP_ALARM,
	STAMP_ELEVATOR,
}

const PICK_GIZMO_LAYER: int = 1 << 22

var _lvl_mgr: Node = null
var _active: bool = false
var editor_mode: int = EditorMode.ARCHITECT
var architect_tool: int = ArchitectTool.SELECT_EXTRUDE
var gizmo_mode: int = GizmoMode.MOVE

var current_level_num: int = 1
var current_library_id: String = ""
var current_data: Dictionary = {}
var _playtest_backup_data: Dictionary = {}
var _editing_room_stack: Array[Dictionary] = []
var _undo_stack: Array[String] = []
var _redo_stack: Array[String] = []

var selected_faces: Array[Dictionary] = []
var _face_area_anchor: Dictionary = {} # {"cell": Vector3i, "normal": Vector3i}
var selected_mat_id: String = "dev_wall"
var stamp_yaw_deg: float = 0.0

var freeroam_category: String = "lights"
var freeroam_place_kind: String = "" # Empty = Select/Gizmo mode by default!
var freeroam_asset_id: String = ""
var selected_entity_kind: String = "" # "entity" | "stamp" | "door"
var selected_entity_id: String = ""
var selected_items: Array[Dictionary] = [] # [{"kind": String, "id": String}]
var _last_synced_primary_key: String = ""
var grid_snap: float = 0.5
var rot_snap_deg: float = 45.0
var walk_on_floor: bool = false
var layer_visibility: Dictionary = {"props": true, "lights": true, "spawns": true, "doors": true}

# Cameras & Gizmos
var _arch_cam: Camera3D = null
var _free_cam: Camera3D = null
var _arch_light: DirectionalLight3D = null
var _orbit_target: Vector3 = Vector3.ZERO
var _orbit_yaw: float = 0.68
var _orbit_pitch: float = -0.68
var _orbit_dist: float = 26.0
var _free_yaw: float = 0.0
var _free_pitch: float = -0.25
var _rmb_orbiting: bool = false
var _mmb_panning: bool = false
var _last_click_msec: int = 0
var _last_click_face_key: String = ""
var _uid_counter: int = 1

var _hover_highlight_mesh: MeshInstance3D = null
var _hover_face_key: String = ""
var _sel_highlight_mesh: MeshInstance3D = null
var _push_pull_handle: Node3D = null
var _push_pull_collider: StaticBody3D = null
var _dragging_handle: bool = false
var _handle_drag_origin_w: Vector3 = Vector3.ZERO
var _handle_out_normal_w: Vector3 = Vector3.UP
var _handle_accum_px: float = 0.0
var _handle_did_edit: bool = false
var _voxel_drag_dirty: bool = false
var _voxel_dirty_chunks: Dictionary = {}

var _ghost_mesh: MeshInstance3D = null
var _gizmo_root: Node3D = null
var _gizmo_axis_meshes: Dictionary = {}
var _gizmo_move_tips: Dictionary = {}
var _gizmo_scale_cubes: Dictionary = {}
var _gizmo_rot_ring: MeshInstance3D = null
var _resize_bounds_mesh: MeshInstance3D = null
var _multi_sel_bounds_mesh: MeshInstance3D = null
var _resize_dim_label: Label3D = null
var _hovered_gizmo_axis: String = ""
var _dragging_gizmo_axis: String = ""
var _gizmo_drag_changed: bool = false
var _gizmo_drag_was_resize: bool = false
var _gizmo_unsnapped_pos: Vector3 = Vector3.ZERO
var _gizmo_unsnapped_size: Vector3 = Vector3.ONE
var _gizmo_drag_start_size: Vector3 = Vector3.ONE
var _gizmo_unsnapped_yaw: float = 0.0
var _gizmo_drag_items: Array[Dictionary] = []
var _gizmo_drag_pivot: Vector3 = Vector3.ZERO
var _gizmo_drag_accum_delta: Vector3 = Vector3.ZERO
var _gizmo_drag_accum_scalar: float = 0.0
var _gizmo_drag_accum_yaw: float = 0.0
var show_ceiling_in_editor: bool = false
var _palette_tab: String = "build"
var _palette_tab_btns: Dictionary = {}

# UI Styling & Controls
var _ui_layer: CanvasLayer = null
var _top_title_lbl: Label = null
var _level_spin: SpinBox = null
var _mode_arch_btn: Button = null
var _mode_free_btn: Button = null
var _ceiling_btn: Button = null
var _rounds_spin: SpinBox = null
var _room_return_btn: Button = null
var _theme_opt: OptionButton = null
var _grid_opt: OptionButton = null
var _gizmo_btns: Dictionary = {}
var _arch_tool_btns: Dictionary = {}
var _mat_btns: Dictionary = {}
var _free_item_btns: Dictionary = {}

var _left_panel: PanelContainer = null
var _arch_tools_box: VBoxContainer = null
var _free_tools_box: VBoxContainer = null
var _mat_list_box: VBoxContainer = null
var _free_items_box: VBoxContainer = null
var _right_panel: PanelContainer = null
var _inspector_title: Label = null
var _inspector_box: VBoxContainer = null
var _val_status_lbl: Label = null
var _hotkey_bar_lbl: Label = null
var _status_toast_lbl: Label = null
var _status_toast_timer: float = 0.0
var _rebuilding_inspector: bool = false

var _door_dim: ColorRect = null
var _door_modal: PanelContainer = null
var _door_edit_id: String = ""
var _door_style_opt: OptionButton = null
var _door_mode_opt: OptionButton = null
var _door_fixed_opt: OptionButton = null
var _door_pool_box: VBoxContainer = null
var _door_new_room_name: LineEdit = null
var _door_new_room_w: SpinBox = null
var _door_new_room_d: SpinBox = null

var _asset_dim: ColorRect = null
var _asset_modal: PanelContainer = null
var _asset_cat: String = "materials"
var _asset_tab_btns: Dictionary = {}
var _asset_list_box: VBoxContainer = null
var _asset_mode_lbl: Label = null
var _asset_save_btn: Button = null
var _asset_is_creating_new: bool = false
var _asset_id_edit: LineEdit = null
var _asset_label_edit: LineEdit = null
var _asset_model_edit: LineEdit = null
var _asset_albedo_edit: LineEdit = null
var _asset_normal_edit: LineEdit = null
var _asset_rough_edit: LineEdit = null
var _asset_norm_str_spin: SpinBox = null
var _asset_rough_con_spin: SpinBox = null
var _asset_rough_inv_chk: CheckBox = null
var _asset_pixel_filter_chk: CheckBox = null
var _asset_prev_mode: String = "3d"
var _asset_prev_tab_btns: Dictionary = {}
var _asset_prev_vp_box: SubViewportContainer = null
var _asset_prev_vp: SubViewport = null
var _asset_prev_pivot: Node3D = null
var _asset_prev_mesh_inst: MeshInstance3D = null
var _asset_prev_tex_rect: TextureRect = null
var _asset_prev_info_lbl: Label = null
var _asset_sx_spin: SpinBox = null
var _asset_sy_spin: SpinBox = null
var _asset_sz_spin: SpinBox = null
var _asset_tint_btn: ColorPickerButton = null
var _asset_destruct_chk: CheckBox = null
var _asset_seat_chk: CheckBox = null
var _file_dialog: FileDialog = null
var _file_dialog_target: LineEdit = null
var _file_dialog_dir: String = ObjectRegistry.OBJECTS_DIR

# Level Library Hub & Radial Add Wheel
var _hub_dim: ColorRect = null
var _hub_modal: PanelContainer = null
var _hub_tab: String = "levels"
var _hub_list_box: VBoxContainer = null
var _hub_rename_modal: PanelContainer = null
var _hub_rename_edit: LineEdit = null
var _hub_rename_target_id: String = ""

var _add_wheel_root: Control = null
var _add_wheel_open: bool = false
var _add_wheel_trigger_key: int = 0
var _add_wheel_sel_idx: int = -1
var _add_wheel_slots: Array[PanelContainer] = []
var _add_wheel_labels: Array[Label] = []
var _add_wheel_center_lbl: Label = null
var _add_wheel_defs: Array[Dictionary] = []

var _style_panel: StyleBoxFlat = null
var _style_card: StyleBoxFlat = null
var _style_btn_normal: StyleBoxFlat = null
var _style_btn_hover: StyleBoxFlat = null
var _style_btn_active: StyleBoxFlat = null
var _style_modal: StyleBoxFlat = null


func setup(level_manager: Node) -> void:
	_lvl_mgr = level_manager
	_init_studio_styles()
	_build_3d_helpers()
	_build_editor_ui()
	set_active(false)


func _exit_tree() -> void:
	if _ui_layer != null and is_instance_valid(_ui_layer):
		_ui_layer.queue_free()
	_ui_layer = null


func is_editor_active() -> bool:
	return _active


func _is_text_input_focused() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var fo: Control = vp.gui_get_focus_owner()
	return fo is LineEdit or fo is TextEdit


func _release_ui_focus() -> void:
	var vp: Viewport = get_viewport()
	if vp != null and vp.gui_get_focus_owner() != null:
		vp.gui_release_focus()


func set_active(on: bool) -> void:
	_active = on
	visible = on
	if _ui_layer != null:
		_ui_layer.visible = on
	if _arch_light != null:
		_arch_light.visible = on and editor_mode == EditorMode.ARCHITECT
	if not on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_dragging_handle = false
		_dragging_gizmo_axis = ""
		_close_hub_modal()
		close_add_wheel(false)
		_release_ui_focus()
		if _resize_bounds_mesh != null:
			_resize_bounds_mesh.visible = false
		if _multi_sel_bounds_mesh != null:
			_multi_sel_bounds_mesh.visible = false
		if _resize_dim_label != null:
			_resize_dim_label.visible = false
		if _arch_cam != null:
			_arch_cam.current = false
		if _free_cam != null:
			_free_cam.current = false


func open_level_hub() -> void:
	CustomAssetManager.ensure_loaded()
	CustomLevelData.ensure_starter_rooms()
	CustomLevelData.sync_campaign_levels_into_library()
	if current_data.is_empty():
		var libs: Array[Dictionary] = CustomLevelData.list_library_levels()
		if not libs.is_empty():
			current_library_id = str(libs[0].get("id", ""))
			current_level_num = maxi(1, int(libs[0].get("campaign_slot", 1)))
			current_data = CustomLevelData.load_library_level(current_library_id)
		else:
			current_data = CustomLevelData.create_default_level(1)
	set_active(true)
	set_editor_mode(EditorMode.ARCHITECT)
	_orbit_target = Vector3(0.0, 1.5, 0.0)
	_orbit_yaw = 0.68
	_orbit_pitch = -0.68
	_orbit_dist = 26.0
	_refresh_material_palette()
	_refresh_freeroam_palette()
	_rebuild_preview()
	_refresh_hub_list()
	if _hub_dim != null:
		_hub_dim.visible = true
	if _hub_modal != null:
		_hub_modal.visible = true
	_release_ui_focus()


func open_library_level(lib_id: String) -> void:
	CustomAssetManager.ensure_loaded()
	CustomLevelData.ensure_starter_rooms()
	var loaded: Dictionary = CustomLevelData.load_library_level(lib_id)
	if loaded.is_empty():
		_show_toast("Failed to load library level!")
		return
	current_library_id = lib_id
	var slot: int = int(loaded.get("campaign_slot", 0))
	current_level_num = slot if slot > 0 else 1
	if _level_spin != null:
		_level_spin.value = current_level_num
	_editing_room_stack.clear()
	_undo_stack.clear()
	_redo_stack.clear()
	selected_faces.clear()
	_face_area_anchor.clear()
	clear_selection()
	current_data = loaded
	_close_hub_modal()
	set_active(true)
	set_editor_mode(EditorMode.ARCHITECT)
	_orbit_target = Vector3(0.0, 1.5, 0.0)
	_orbit_yaw = 0.68
	_orbit_pitch = -0.68
	_orbit_dist = 26.0
	_refresh_material_palette()
	_refresh_freeroam_palette()
	_rebuild_preview()
	_show_toast("Editing '%s'" % str(current_data.get("name", lib_id)))


func open_editor(level_num: int = 1, data_override: Dictionary = {}) -> void:
	CustomAssetManager.ensure_loaded()
	CustomLevelData.ensure_starter_rooms()
	current_level_num = maxi(level_num, 1)
	current_library_id = ""
	if _level_spin != null:
		_level_spin.value = current_level_num
	_editing_room_stack.clear()
	_undo_stack.clear()
	_redo_stack.clear()
	selected_faces.clear()
	_face_area_anchor.clear()
	clear_selection()
	_close_hub_modal()

	if not data_override.is_empty():
		current_data = data_override.duplicate(true)
		current_library_id = str(current_data.get("library_id", ""))
	elif CustomLevelData.has_custom_level(current_level_num):
		current_data = CustomLevelData.load_level(current_level_num)
		current_library_id = str(current_data.get("library_id", ""))
	else:
		current_data = CustomLevelData.create_default_level(current_level_num)

	set_active(true)
	set_editor_mode(EditorMode.ARCHITECT)
	_orbit_target = Vector3(0.0, 1.5, 0.0)
	_orbit_yaw = 0.68
	_orbit_pitch = -0.68
	_orbit_dist = 26.0
	_refresh_material_palette()
	_refresh_freeroam_palette()
	_rebuild_preview()


func set_editor_mode(mode: int) -> void:
	editor_mode = mode
	var is_arch: bool = (editor_mode == EditorMode.ARCHITECT)
	_dragging_handle = false
	_dragging_gizmo_axis = ""
	show_ceiling_in_editor = not is_arch
	if _ceiling_btn != null:
		_ceiling_btn.set_pressed_no_signal(show_ceiling_in_editor)
		_ceiling_btn.text = "Ceil: ON" if show_ceiling_in_editor else "Ceil: OFF"
	if _mode_arch_btn != null:
		_mode_arch_btn.button_pressed = is_arch
	if _mode_free_btn != null:
		_mode_free_btn.button_pressed = not is_arch
	if _arch_light != null:
		_arch_light.visible = _active and is_arch
	if _arch_cam != null:
		_arch_cam.current = _active and is_arch
	if _free_cam != null:
		_free_cam.current = _active and not is_arch
		if not is_arch:
			_free_cam.global_position = _orbit_target + Vector3(0.0, 2.6, 8.5)
			_free_yaw = 0.0
			_free_pitch = -0.18
	if _hover_highlight_mesh != null:
		_hover_highlight_mesh.visible = false
	if _ghost_mesh != null:
		_ghost_mesh.visible = freeroam_place_kind != ""
	_update_hotkey_bar()
	_rebuild_preview()
	_refresh_inspector()
	_show_toast("ORBIT VIEW (All Tools Enabled)" if is_arch else "FREEROAM VIEW (All Tools + Ceiling Editing)")


func set_ceiling_visible_in_editor(vis: bool) -> void:
	show_ceiling_in_editor = vis
	if _ceiling_btn != null:
		_ceiling_btn.set_pressed_no_signal(vis)
		_ceiling_btn.text = "Ceil: ON" if vis else "Ceil: OFF"
	_rebuild_voxels_fast()
	_show_toast("Ceiling Visibility: %s" % ("ON" if vis else "OFF"))


func set_gizmo_mode(gm: int) -> void:
	gizmo_mode = gm
	for k in _gizmo_btns.keys():
		var b := _gizmo_btns[k] as Button
		if b != null:
			b.button_pressed = (int(k) == gm)
	if _gizmo_rot_ring != null:
		_gizmo_rot_ring.visible = true
	_refresh_gizmo_tip_visuals()
	_refresh_selection_visuals()
	var gnames := {GizmoMode.SELECT: "UNIVERSAL", GizmoMode.MOVE: "UNIVERSAL (Move+Rot+Size)", GizmoMode.ROTATE: "ROTATE", GizmoMode.SCALE: "RESIZE"}
	_show_toast("Gizmo: %s" % str(gnames.get(gm, "UNIVERSAL")))


# ─── 3D Viewport Helpers & Clickable Gizmos ───────────────────────────────────

func _build_3d_helpers() -> void:
	_arch_cam = Camera3D.new()
	_arch_cam.name = "ArchitectCamera"
	_arch_cam.fov = 52.0
	_arch_cam.far = 220.0
	add_child(_arch_cam)

	_free_cam = Camera3D.new()
	_free_cam.name = "FreeroamEditorCamera"
	_free_cam.fov = 72.0
	_free_cam.far = 220.0
	add_child(_free_cam)

	_arch_light = DirectionalLight3D.new()
	_arch_light.name = "ArchitectBlueprintLight"
	_arch_light.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	_arch_light.light_energy = 1.25
	_arch_light.light_color = Color(0.95, 0.97, 1.0)
	add_child(_arch_light)

	_hover_highlight_mesh = MeshInstance3D.new()
	_hover_highlight_mesh.name = "HoverFaceHighlight"
	var hv_mat := StandardMaterial3D.new()
	hv_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hv_mat.albedo_color = Color(0.95, 0.95, 1.0, 0.20)
	hv_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hv_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hover_highlight_mesh.material_override = hv_mat
	_hover_highlight_mesh.visible = false
	add_child(_hover_highlight_mesh)

	_sel_highlight_mesh = MeshInstance3D.new()
	_sel_highlight_mesh.name = "SelectionHighlight"
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.albedo_color = Color(0.15, 0.92, 1.0, 0.42)
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sel_highlight_mesh.material_override = hmat
	add_child(_sel_highlight_mesh)

	# Directional Push/Pull Double-Arrow Handle (+Z = Pull Outward / Expand, -Z = Push Inward / Extrude)
	_push_pull_handle = Node3D.new()
	_push_pull_handle.name = "PushPullHandle"
	_push_pull_handle.visible = false
	add_child(_push_pull_handle)
	var out_mat := StandardMaterial3D.new()
	out_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out_mat.albedo_color = Color(0.18, 0.98, 1.0, 0.96)
	out_mat.no_depth_test = true
	var in_mat := StandardMaterial3D.new()
	in_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	in_mat.albedo_color = Color(1.0, 0.65, 0.16, 0.96)
	in_mat.no_depth_test = true
	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.065; sm.bottom_radius = 0.065; sm.height = 0.96
	shaft.mesh = sm
	shaft.rotation_degrees.x = 90.0
	shaft.material_override = out_mat
	_push_pull_handle.add_child(shaft)
	var out_cone := MeshInstance3D.new()
	var cm1 := CylinderMesh.new()
	cm1.top_radius = 0.0; cm1.bottom_radius = 0.19; cm1.height = 0.38
	out_cone.mesh = cm1
	out_cone.position = Vector3(0.0, 0.0, 0.62)
	out_cone.rotation_degrees.x = 90.0
	out_cone.material_override = out_mat
	_push_pull_handle.add_child(out_cone)
	var in_cone := MeshInstance3D.new()
	var cm2 := CylinderMesh.new()
	cm2.top_radius = 0.0; cm2.bottom_radius = 0.19; cm2.height = 0.38
	in_cone.mesh = cm2
	in_cone.position = Vector3(0.0, 0.0, -0.62)
	in_cone.rotation_degrees.x = -90.0
	in_cone.material_override = in_mat
	_push_pull_handle.add_child(in_cone)
	_push_pull_collider = StaticBody3D.new()
	_push_pull_collider.collision_layer = 1 << 23
	_push_pull_collider.collision_mask = 0
	var hcs := CollisionShape3D.new()
	var hbs := BoxShape3D.new()
	hbs.size = Vector3(0.70, 0.70, 1.75)
	hcs.shape = hbs
	_push_pull_collider.add_child(hcs)
	_push_pull_handle.add_child(_push_pull_collider)

	_ghost_mesh = MeshInstance3D.new()
	_ghost_mesh.name = "FreeroamGhost"
	var gm := BoxMesh.new()
	gm.size = Vector3(0.8, 0.8, 0.8)
	_ghost_mesh.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(0.22, 0.95, 1.0, 0.34)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mesh.material_override = gmat
	_ghost_mesh.visible = false
	add_child(_ghost_mesh)

	# Unified Interactive 3D Transform Gizmo (Move Arrows + Resize Cubes + Free-Move Center + Yellow Rotate Ring)
	_gizmo_root = Node3D.new()
	_gizmo_root.name = "InteractiveGizmo"
	_gizmo_root.visible = false
	add_child(_gizmo_root)
	var axis_defs := [
		{"key": "x", "dir": Vector3.RIGHT, "rot": Vector3(0, 0, -90), "col": Color(1.0, 0.24, 0.22)},
		{"key": "y", "dir": Vector3.UP, "rot": Vector3(0, 0, 0), "col": Color(0.24, 1.0, 0.36)},
		{"key": "z", "dir": Vector3.BACK, "rot": Vector3(90, 0, 0), "col": Color(0.24, 0.60, 1.0)},
	]
	for ax in axis_defs:
		var k: String = str(ax["key"])
		var sk: String = "s" + k
		var d: Vector3 = ax["dir"] as Vector3
		var am := StandardMaterial3D.new()
		am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		am.no_depth_test = true
		am.albedo_color = ax["col"] as Color
		am.set_meta("base_color", ax["col"] as Color)

		var sc_mat := StandardMaterial3D.new()
		sc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sc_mat.no_depth_test = true
		sc_mat.albedo_color = (ax["col"] as Color).lightened(0.22)
		sc_mat.set_meta("base_color", (ax["col"] as Color).lightened(0.22))

		var bar := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.036; bm.bottom_radius = 0.036; bm.height = 1.42
		bar.mesh = bm
		bar.position = d * 0.72
		bar.rotation_degrees = ax["rot"] as Vector3
		bar.material_override = am
		_gizmo_root.add_child(bar)

		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.0; tm.bottom_radius = 0.125; tm.height = 0.26
		tip.mesh = tm
		tip.position = d * 1.18
		tip.rotation_degrees = ax["rot"] as Vector3
		tip.material_override = am
		_gizmo_root.add_child(tip)
		_gizmo_move_tips[k] = tip

		var scube := MeshInstance3D.new()
		var scm := BoxMesh.new()
		scm.size = Vector3(0.20, 0.20, 0.20)
		scube.mesh = scm
		scube.position = d * 1.56
		scube.material_override = sc_mat
		scube.visible = true
		_gizmo_root.add_child(scube)
		_gizmo_scale_cubes[k] = scube

		var sb := StaticBody3D.new()
		sb.collision_layer = PICK_GIZMO_LAYER
		sb.collision_mask = 0
		sb.set_meta("gizmo_axis", k)
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.16; cap.height = 1.15
		cs.shape = cap
		cs.position = d * 0.72
		cs.rotation_degrees = ax["rot"] as Vector3
		sb.add_child(cs)
		_gizmo_root.add_child(sb)
		_gizmo_axis_meshes[k] = am

		var ssb := StaticBody3D.new()
		ssb.collision_layer = PICK_GIZMO_LAYER
		ssb.collision_mask = 0
		ssb.set_meta("gizmo_axis", sk)
		var scs := CollisionShape3D.new()
		var sss := SphereShape3D.new(); sss.radius = 0.24
		scs.shape = sss
		scs.position = d * 1.56
		ssb.add_child(scs)
		_gizmo_root.add_child(ssb)
		_gizmo_axis_meshes[sk] = sc_mat

	# Center Free-Surface-Drag Sphere
	var free_mat := StandardMaterial3D.new()
	free_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	free_mat.no_depth_test = true
	free_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.92)
	free_mat.set_meta("base_color", Color(0.95, 0.98, 1.0, 0.92))
	var fsph := MeshInstance3D.new()
	var fsm := SphereMesh.new(); fsm.radius = 0.16; fsm.height = 0.32
	fsph.mesh = fsm
	fsph.material_override = free_mat
	_gizmo_root.add_child(fsph)
	var fsb := StaticBody3D.new()
	fsb.collision_layer = PICK_GIZMO_LAYER
	fsb.collision_mask = 0
	fsb.set_meta("gizmo_axis", "free")
	var fcs := CollisionShape3D.new()
	var fss := SphereShape3D.new(); fss.radius = 0.22
	fcs.shape = fss
	fsb.add_child(fcs)
	_gizmo_root.add_child(fsb)
	_gizmo_axis_meshes["free"] = free_mat

	# Always-visible Pickable Yellow Rotation Yaw Ring
	_gizmo_rot_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.96; torus.outer_radius = 1.04
	_gizmo_rot_ring.mesh = torus
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.no_depth_test = true
	rmat.albedo_color = Color(1.0, 0.85, 0.20, 0.92)
	rmat.set_meta("base_color", Color(1.0, 0.85, 0.20, 0.92))
	_gizmo_rot_ring.material_override = rmat
	_gizmo_rot_ring.visible = true
	_gizmo_root.add_child(_gizmo_rot_ring)
	var rsb := StaticBody3D.new()
	rsb.collision_layer = PICK_GIZMO_LAYER
	rsb.collision_mask = 0
	rsb.set_meta("gizmo_axis", "rot_y")
	for ri in range(12):
		var ang: float = TAU * float(ri) / 12.0
		var rcs := CollisionShape3D.new()
		var rss := SphereShape3D.new(); rss.radius = 0.16
		rcs.shape = rss
		rcs.position = Vector3(cos(ang) * 1.0, 0.0, sin(ang) * 1.0)
		rsb.add_child(rcs)
	_gizmo_root.add_child(rsb)
	_gizmo_axis_meshes["rot_y"] = rmat

	# Visual Resize Bounding Box & Live Dimensions Readout
	_resize_bounds_mesh = MeshInstance3D.new()
	_resize_bounds_mesh.name = "ResizeBoundsWireframe"
	_resize_bounds_mesh.top_level = true
	var rb_mat := StandardMaterial3D.new()
	rb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rb_mat.no_depth_test = true
	rb_mat.albedo_color = Color(0.25, 0.96, 1.0, 0.95)
	_resize_bounds_mesh.material_override = rb_mat
	_resize_bounds_mesh.visible = false
	add_child(_resize_bounds_mesh)

	_multi_sel_bounds_mesh = MeshInstance3D.new()
	_multi_sel_bounds_mesh.name = "MultiSelectBoundsWireframe"
	_multi_sel_bounds_mesh.top_level = true
	var ms_mat := StandardMaterial3D.new()
	ms_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ms_mat.no_depth_test = true
	ms_mat.albedo_color = Color(0.28, 0.96, 1.0, 0.92)
	_multi_sel_bounds_mesh.material_override = ms_mat
	_multi_sel_bounds_mesh.visible = false
	add_child(_multi_sel_bounds_mesh)

	_resize_dim_label = Label3D.new()
	_resize_dim_label.name = "ResizeDimensionsLabel"
	_resize_dim_label.top_level = true
	_resize_dim_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_resize_dim_label.no_depth_test = true
	_resize_dim_label.pixel_size = 0.012
	_resize_dim_label.font_size = 28
	_resize_dim_label.outline_size = 8
	_resize_dim_label.modulate = Color(0.25, 0.98, 1.0)
	_resize_dim_label.visible = false
	add_child(_resize_dim_label)


# ─── Undo / Redo & Preview Compilation ────────────────────────────────────────

func _push_undo() -> void:
	_undo_stack.append(JSON.stringify(current_data))
	if _undo_stack.size() > 45:
		_undo_stack.remove_at(0)
	_redo_stack.clear()


func undo() -> bool:
	if _undo_stack.is_empty():
		return false
	_redo_stack.append(JSON.stringify(current_data))
	var prev: Variant = JSON.parse_string(_undo_stack.pop_back())
	if prev is Dictionary:
		current_data = prev as Dictionary
		selected_faces.clear()
		_rebuild_preview()
		_refresh_inspector()
		_show_toast("UNDO")
		return true
	return false


func redo() -> bool:
	if _redo_stack.is_empty():
		return false
	_undo_stack.append(JSON.stringify(current_data))
	var nxt: Variant = JSON.parse_string(_redo_stack.pop_back())
	if nxt is Dictionary:
		current_data = nxt as Dictionary
		selected_faces.clear()
		_rebuild_preview()
		_refresh_inspector()
		_show_toast("REDO")
		return true
	return false


func _rebuild_preview() -> void:
	if _lvl_mgr == null:
		return
	var opts: Dictionary = {
		"hide_ceiling": not show_ceiling_in_editor,
		"editor_mode": true,
		"stitch_rooms": (editor_mode == EditorMode.FREEROAM),
		"layer_visibility": layer_visibility,
	}
	var info: Dictionary = CustomLevelData.build_level_into_scene(
		current_data,
		_lvl_mgr.level_geometry,
		_lvl_mgr.cover_spots_root,
		_lvl_mgr.spawn_points_root,
		_lvl_mgr.physics_props_root,
		current_level_num * 97 + 13,
		opts
	)
	_lvl_mgr.last_stage_info = info
	var we := _lvl_mgr.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if editor_mode == EditorMode.ARCHITECT:
		if we != null and we.environment != null:
			we.environment.fog_enabled = false
			we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			we.environment.ambient_light_color = Color(0.74, 0.78, 0.88)
			we.environment.ambient_light_energy = 1.15
		var dl_ed := _lvl_mgr.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
		if dl_ed != null:
			dl_ed.light_energy = 0.65
	else:
		if _lvl_mgr.has_method("_apply_club_theme_lighting"):
			_lvl_mgr._apply_club_theme_lighting()
	_refresh_selection_visuals()
	_refresh_validation_badge()
	_update_header_labels()


func _mark_dirty_chunks_for_faces(faces: Array[Dictionary]) -> void:
	for f in faces:
		var c: Vector3i = f["cell"] as Vector3i
		for ox in [-1, 0, 1]:
			for oz in [-1, 0, 1]:
				var ctag: String = "%d_%d" % [floori(float(c.x + ox) / 4.0), floori(float(c.z + oz) / 4.0)]
				_voxel_dirty_chunks[ctag] = true


func _rebuild_voxels_fast(skip_physics: bool = false) -> void:
	if _lvl_mgr == null:
		return
	var opts: Dictionary = {
		"hide_ceiling": not show_ceiling_in_editor,
		"editor_mode": true,
		"skip_physics": skip_physics,
		"layer_visibility": layer_visibility,
	}
	if skip_physics and not _voxel_dirty_chunks.is_empty():
		opts["dirty_chunks"] = _voxel_dirty_chunks.duplicate()
		_voxel_dirty_chunks.clear()
	var ok: bool = CustomLevelData.rebuild_voxels_only(current_data, _lvl_mgr.level_geometry, opts)
	if not ok:
		_rebuild_preview()
		return
	_hover_face_key = ""
	_refresh_selection_visuals()


func _update_header_labels() -> void:
	if _top_title_lbl == null:
		return
	var is_room: bool = str(current_data.get("kind", "level")) == "room"
	if is_room:
		_top_title_lbl.text = "ROOM: %s" % str(current_data.get("name", "ROOM")).to_upper()
		_top_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	elif current_library_id != "":
		var cname: String = str(current_data.get("name", current_library_id)).to_upper()
		var cslot: int = int(current_data.get("campaign_slot", 0))
		_top_title_lbl.text = "%s%s" % [cname, (" [FL %d]" % cslot) if cslot > 0 else " [DRAFT]"]
		_top_title_lbl.add_theme_color_override("font_color", Color(0.28, 0.94, 1.0))
	else:
		_top_title_lbl.text = "AMBROSIA STUDIO  |  LVL %d" % current_level_num
		_top_title_lbl.add_theme_color_override("font_color", Color(0.28, 0.94, 1.0))
	if _room_return_btn != null:
		_room_return_btn.visible = not _editing_room_stack.is_empty()
	if _theme_opt != null:
		_theme_opt.selected = clampi(int(current_data.get("theme_id", 0)), 0, 4)
	if _rounds_spin != null:
		_rounds_spin.set_value_no_signal(clampi(int(current_data.get("rounds_count", 1)), 1, 10))


func _get_face_quad_live(c: Vector3i, n: Vector3i, open_set: Dictionary = {}) -> Dictionary:
	var r: Dictionary = CustomLevelData.get_face_ramp(current_data, c, n)
	if not r.is_empty():
		return CustomLevelData._compute_ramp_quad(c, r)
	return CustomLevelData.compute_face_quad_live(current_data, c, n, open_set)


func _refresh_selection_visuals() -> void:
	if _sel_highlight_mesh == null:
		return
	if not selected_faces.is_empty():
		var os_sel: Dictionary = CustomLevelData.build_open_set(current_data)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sum_c := Vector3.ZERO
		var sum_in := Vector3.ZERO
		for f in selected_faces:
			var c: Vector3i = f["cell"] as Vector3i
			var n: Vector3i = f["normal"] as Vector3i
			var q: Dictionary = _get_face_quad_live(c, n, os_sel)
			var in_n: Vector3 = q["in_normal"] as Vector3
			var off: Vector3 = in_n * 0.018
			CustomLevelData._add_oriented_quad(st, (q["p0"] as Vector3) + off, (q["p1"] as Vector3) + off, (q["p2"] as Vector3) + off, (q["p3"] as Vector3) + off, in_n, 1.0, 1.0)
			sum_c += (q["center"] as Vector3)
			sum_in += in_n
		_sel_highlight_mesh.mesh = st.commit()
		_sel_highlight_mesh.visible = true
		if _push_pull_handle != null:
			var avg_c: Vector3 = sum_c / float(selected_faces.size())
			var avg_in: Vector3 = sum_in.normalized() if sum_in.length_squared() > 0.01 else Vector3.UP
			var out_n: Vector3 = -avg_in
			_handle_drag_origin_w = avg_c
			_handle_out_normal_w = out_n
			_push_pull_handle.global_position = avg_c + avg_in * 0.35
			# look_at(-out_n) aligns +Z with +out_n (Cyan Expand cone) and -Z with +in_n (Amber Extrude cone)
			var up_ref: Vector3 = Vector3.RIGHT if absf(out_n.y) > 0.9 else Vector3.UP
			_push_pull_handle.look_at(_push_pull_handle.global_position - out_n, up_ref)
			_push_pull_handle.visible = true
	else:
		_sel_highlight_mesh.visible = false
		if _push_pull_handle != null:
			_push_pull_handle.visible = false

	if _gizmo_root != null:
		var entries: Array[Dictionary] = get_selected_entries()
		if not entries.is_empty():
			_gizmo_root.global_position = _get_selection_centroid(entries)
			if entries.size() == 1 and str(entries[0].get("kind", "")) != "door":
				var r0 := entries[0].get("rec", {}) as Dictionary
				_gizmo_root.rotation = Vector3(0.0, deg_to_rad(float(r0.get("yaw_deg", 0.0))), 0.0)
			else:
				_gizmo_root.rotation = Vector3.ZERO
			_gizmo_root.visible = true
			_refresh_gizmo_tip_visuals()
			_refresh_multi_bounds_mesh(entries)
			_refresh_resize_visuals_multi(entries)
		else:
			_gizmo_root.visible = false
			if _multi_sel_bounds_mesh != null:
				_multi_sel_bounds_mesh.visible = false
			if _resize_bounds_mesh != null:
				_resize_bounds_mesh.visible = false
			if _resize_dim_label != null:
				_resize_dim_label.visible = false


func _make_sel_key(kind: String, id: String) -> String:
	return ("%s:%s" % [kind, id]) if id != "" else ""


func _sync_selection_from_primary() -> void:
	var cur_key: String = _make_sel_key(selected_entity_kind, selected_entity_id)
	if cur_key != _last_synced_primary_key:
		selected_items.clear()
		if cur_key != "":
			selected_items.append({"kind": selected_entity_kind, "id": selected_entity_id})
		_last_synced_primary_key = cur_key


func clear_selection() -> void:
	selected_items.clear()
	selected_entity_kind = ""
	selected_entity_id = ""
	_last_synced_primary_key = ""


func select_single_item(kind: String, id: String) -> void:
	selected_entity_kind = kind
	selected_entity_id = id
	selected_items.clear()
	if id != "":
		selected_items.append({"kind": kind, "id": id})
	_last_synced_primary_key = _make_sel_key(kind, id)


func toggle_select_item(kind: String, id: String) -> void:
	_sync_selection_from_primary()
	if id == "":
		return
	var found_idx: int = -1
	for i in range(selected_items.size()):
		var it: Dictionary = selected_items[i]
		if str(it.get("kind", "")) == kind and str(it.get("id", "")) == id:
			found_idx = i
			break
	if found_idx >= 0:
		selected_items.remove_at(found_idx)
	else:
		selected_items.append({"kind": kind, "id": id})
	if selected_items.is_empty():
		selected_entity_kind = ""
		selected_entity_id = ""
	else:
		var last: Dictionary = selected_items[selected_items.size() - 1]
		selected_entity_kind = str(last.get("kind", ""))
		selected_entity_id = str(last.get("id", ""))
	_last_synced_primary_key = _make_sel_key(selected_entity_kind, selected_entity_id)


func _find_record_by_kind_id(kind: String, id: String) -> Dictionary:
	if id == "":
		return {}
	var key: String = "entities"
	if kind == "stamp":
		key = "stamps"
	elif kind == "door":
		key = "doors"
	for item in (current_data.get(key, []) as Array):
		if item is Dictionary and str((item as Dictionary).get("id", "")) == id:
			return item as Dictionary
	return {}


func get_selected_entries() -> Array[Dictionary]:
	_sync_selection_from_primary()
	var out: Array[Dictionary] = []
	var valid_items: Array[Dictionary] = []
	for it in selected_items:
		var k: String = str(it.get("kind", ""))
		var id: String = str(it.get("id", ""))
		var rec: Dictionary = _find_record_by_kind_id(k, id)
		if not rec.is_empty():
			out.append({"kind": k, "id": id, "rec": rec})
			valid_items.append({"kind": k, "id": id})
	if valid_items.size() != selected_items.size():
		selected_items = valid_items
		if selected_items.is_empty():
			selected_entity_kind = ""
			selected_entity_id = ""
		else:
			var last: Dictionary = selected_items[selected_items.size() - 1]
			selected_entity_kind = str(last.get("kind", ""))
			selected_entity_id = str(last.get("id", ""))
		_last_synced_primary_key = _make_sel_key(selected_entity_kind, selected_entity_id)
	return out


func _has_stamp_in_entries(entries: Array[Dictionary]) -> bool:
	for e in entries:
		if str(e.get("kind", "")) == "stamp":
			return true
	return false


func _get_selection_centroid(entries: Array[Dictionary]) -> Vector3:
	if entries.is_empty():
		return Vector3.ZERO
	var sum_p := Vector3.ZERO
	for e in entries:
		sum_p += _get_gizmo_anchor_for(str(e.get("kind", "")), e.get("rec", {}) as Dictionary)
	return sum_p / float(entries.size())


func _is_resize_active() -> bool:
	return (
		gizmo_mode == GizmoMode.SCALE
		or Input.is_key_pressed(KEY_SHIFT)
		or _gizmo_drag_was_resize
		or _dragging_gizmo_axis in ["sx", "sy", "sz"]
		or _hovered_gizmo_axis in ["sx", "sy", "sz"]
	)


func _refresh_gizmo_tip_visuals() -> void:
	for k in _gizmo_move_tips.keys():
		var m := _gizmo_move_tips[k] as MeshInstance3D
		if m != null:
			m.visible = true
	for k in _gizmo_scale_cubes.keys():
		var c := _gizmo_scale_cubes[k] as MeshInstance3D
		if c != null:
			c.visible = true
	if _gizmo_rot_ring != null:
		_gizmo_rot_ring.visible = true


func _compute_item_bounds_box(kind: String, rec: Dictionary) -> Dictionary:
	if kind == "door":
		var d_cell: Vector3i = CustomLevelData.parse_vec3i(rec.get("cell", [0, 0, 0]))
		var d_norm: Vector3i = CustomLevelData.parse_vec3i(rec.get("normal", [0, 0, 1]))
		var dc: Vector3 = CustomLevelData.cell_to_world_center(d_cell) + Vector3(d_norm) * (CustomLevelData.CELL_SIZE * 0.5) + Vector3(0.0, 1.35, 0.0)
		return {"center": dc, "size": Vector3(1.8, 2.7, 0.4), "yaw": 0.0, "dim": "Door"}
	var p: Vector3 = CustomLevelData.arr_to_vec3(rec.get("pos", [0, 0, 0]))
	var yaw: float = deg_to_rad(float(rec.get("yaw_deg", 0.0)))
	if kind == "stamp":
		var bsz: Vector3 = _get_stamp_size(rec)
		return {"center": p + Vector3(0.0, bsz.y * 0.5, 0.0), "size": bsz, "yaw": yaw, "dim": "%.1fm x %.1fm x %.1fm" % [bsz.x, bsz.y, bsz.z]}
	var ek: String = str(rec.get("kind", ""))
	if ek == "light":
		return {"center": p, "size": Vector3(1.2, 1.2, 1.2), "yaw": yaw, "dim": "Light Range: %.1fm" % float(rec.get("range", 16.0))}
	var sc: float = maxf(0.15, float(rec.get("scale", 1.0)))
	var scv: Vector3 = CustomLevelData.arr_to_vec3(rec.get("scale_vec", [sc, sc, sc]), Vector3(sc, sc, sc))
	var esz := Vector3(maxf(0.4, scv.x * 1.1), maxf(0.4, scv.y * 1.1), maxf(0.4, scv.z * 1.1))
	return {"center": p + Vector3(0.0, esz.y * 0.5, 0.0), "size": esz, "yaw": yaw, "dim": "Scale: %.2fx %.2fx %.2f" % [scv.x, scv.y, scv.z]}


func _append_wire_box(st: SurfaceTool, center: Vector3, sz: Vector3, yaw_rad: float) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var basis_y := Basis(Vector3.UP, yaw_rad)
	var corners: Array[Vector3] = [
		Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz),
		Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
	]
	var edges: Array[int] = [0,1, 1,2, 2,3, 3,0, 4,5, 5,6, 6,7, 7,4, 0,4, 1,5, 2,6, 3,7]
	for idx in edges:
		st.add_vertex(center + basis_y * corners[idx])


func _refresh_multi_bounds_mesh(entries: Array[Dictionary]) -> void:
	if _multi_sel_bounds_mesh == null:
		return
	if entries.size() < 2:
		_multi_sel_bounds_mesh.visible = false
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for e in entries:
		var box_d: Dictionary = _compute_item_bounds_box(str(e.get("kind", "")), e.get("rec", {}) as Dictionary)
		_append_wire_box(st, box_d["center"] as Vector3, box_d["size"] as Vector3, float(box_d["yaw"]))
	_multi_sel_bounds_mesh.mesh = st.commit()
	_multi_sel_bounds_mesh.global_position = Vector3.ZERO
	_multi_sel_bounds_mesh.rotation = Vector3.ZERO
	_multi_sel_bounds_mesh.visible = true


func _refresh_resize_visuals_multi(entries: Array[Dictionary]) -> void:
	if _resize_bounds_mesh == null or _resize_dim_label == null:
		return
	var has_movable: bool = false
	for e in entries:
		if str(e.get("kind", "")) != "door":
			has_movable = true
			break
	if not has_movable or not _is_resize_active():
		_resize_bounds_mesh.visible = false
		_resize_dim_label.visible = false
		return
	if entries.size() == 1:
		var e0: Dictionary = entries[0]
		_refresh_resize_visuals_single(str(e0.get("kind", "")), e0.get("rec", {}) as Dictionary)
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var max_top_y: float = -1000.0
	for e in entries:
		if str(e.get("kind", "")) == "door":
			continue
		var box_d: Dictionary = _compute_item_bounds_box(str(e.get("kind", "")), e.get("rec", {}) as Dictionary)
		var c: Vector3 = box_d["center"] as Vector3
		var sz: Vector3 = box_d["size"] as Vector3
		_append_wire_box(st, c, sz, float(box_d["yaw"]))
		max_top_y = maxf(max_top_y, c.y + sz.y * 0.5)
	_resize_bounds_mesh.mesh = st.commit()
	_resize_bounds_mesh.global_position = Vector3.ZERO
	_resize_bounds_mesh.rotation = Vector3.ZERO
	_resize_bounds_mesh.visible = true
	var cent: Vector3 = _get_selection_centroid(entries)
	_resize_dim_label.text = "%d ITEMS — RESIZE" % entries.size()
	_resize_dim_label.global_position = Vector3(cent.x, maxf(cent.y + 0.8, max_top_y + 0.45), cent.z)
	_resize_dim_label.visible = true


func _refresh_resize_visuals(rec: Dictionary) -> void:
	_refresh_resize_visuals_single(selected_entity_kind, rec)


func _refresh_resize_visuals_single(kind: String, rec: Dictionary) -> void:
	if _resize_bounds_mesh == null or _resize_dim_label == null:
		return
	var show_res: bool = (not rec.is_empty()) and (kind != "door") and _is_resize_active()
	if not show_res:
		_resize_bounds_mesh.visible = false
		_resize_dim_label.visible = false
		return

	var box_d: Dictionary = _compute_item_bounds_box(kind, rec)
	var box_center: Vector3 = box_d["center"] as Vector3
	var box_sz: Vector3 = box_d["size"] as Vector3
	var yaw: float = float(box_d["yaw"])
	var dim_txt: String = str(box_d["dim"])

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	_append_wire_box(st, Vector3.ZERO, box_sz, 0.0)
	_resize_bounds_mesh.mesh = st.commit()
	_resize_bounds_mesh.global_position = box_center
	_resize_bounds_mesh.rotation = Vector3(0.0, yaw, 0.0)
	_resize_bounds_mesh.visible = true

	_resize_dim_label.text = dim_txt
	_resize_dim_label.global_position = box_center + Vector3(0.0, box_sz.y * 0.5 + 0.48, 0.0)
	_resize_dim_label.visible = true


func _sync_live_node_scale_preview(rec: Dictionary) -> void:
	_sync_live_node_scale_preview_for(selected_entity_kind, selected_entity_id, rec, _gizmo_drag_start_size)


func _sync_live_node_scale_preview_for(kind: String, id: String, rec: Dictionary, start_sz: Vector3) -> void:
	var n: Node3D = _get_live_node_for(kind, id)
	if n == null:
		return
	var cur_sz: Vector3 = _get_stamp_size(rec)
	var base_sz := Vector3(
		maxf(0.05, start_sz.x),
		maxf(0.05, start_sz.y),
		maxf(0.05, start_sz.z)
	)
	n.scale = Vector3(cur_sz.x / base_sz.x, cur_sz.y / base_sz.y, cur_sz.z / base_sz.z)
	var p: Vector3 = CustomLevelData.arr_to_vec3(rec.get("pos", [0, 0, 0]))
	if str(rec.get("kind", "")) == "destructible_wall":
		n.position = p + Vector3(0.0, cur_sz.y * 0.5, 0.0)
	else:
		n.position = p


func _get_gizmo_anchor(rec: Dictionary) -> Vector3:
	return _get_gizmo_anchor_for(selected_entity_kind, rec)


func _get_gizmo_anchor_for(kind: String, rec: Dictionary) -> Vector3:
	if kind == "door":
		var d_cell: Vector3i = CustomLevelData.parse_vec3i(rec.get("cell", [0, 0, 0]))
		var d_norm: Vector3i = CustomLevelData.parse_vec3i(rec.get("normal", [0, 0, 1]))
		return CustomLevelData.cell_to_world_center(d_cell) + Vector3(d_norm) * (CustomLevelData.CELL_SIZE * 0.5) + Vector3(0.0, 1.35, 0.0)
	var p: Vector3 = CustomLevelData.arr_to_vec3(rec.get("pos", [0, 0, 0]))
	if kind == "stamp":
		var sz: Vector3 = _get_stamp_size(rec)
		return p + Vector3(0.0, sz.y * 0.5, 0.0)
	var ek: String = str(rec.get("kind", ""))
	if ek in ["spawn_player", "spawn_enemy", "spawn_civilian"]:
		return p + Vector3(0.0, 0.9, 0.0)
	if ek in ["medkit", "armor"]:
		return p + Vector3(0.0, 0.45, 0.0)
	return p + Vector3(0.0, 0.4, 0.0)


func _get_live_node() -> Node3D:
	return _get_live_node_for(selected_entity_kind, selected_entity_id)


func _get_live_node_for(kind: String, id: String) -> Node3D:
	if _lvl_mgr == null or id == "":
		return null
	var live: Variant = _lvl_mgr.last_stage_info.get("live_nodes", {})
	if live is Dictionary:
		var key: String = "%s:%s" % [kind, id]
		var n: Variant = (live as Dictionary).get(key, null)
		if n is Node3D and is_instance_valid(n):
			return n as Node3D
	return null


func _sync_live_node_from_record(rec: Dictionary) -> void:
	_sync_live_node_for(selected_entity_kind, selected_entity_id, rec)


func _sync_live_node_for(kind_sel: String, id: String, rec: Dictionary) -> void:
	var n: Node3D = _get_live_node_for(kind_sel, id)
	if n == null:
		return
	var p: Vector3 = CustomLevelData.arr_to_vec3(rec.get("pos", [0, 0, 0]))
	var yaw: float = deg_to_rad(float(rec.get("yaw_deg", 0.0)))
	if kind_sel == "stamp":
		var kind: String = str(rec.get("kind", ""))
		var sz: Vector3 = _get_stamp_size(rec)
		if kind == "destructible_wall":
			n.position = p + Vector3(0.0, sz.y * 0.5, 0.0)
		else:
			n.position = p
		n.rotation.y = yaw
	elif kind_sel == "entity":
		var ek: String = str(rec.get("kind", ""))
		if ek in ["spawn_player", "spawn_enemy", "spawn_civilian"]:
			n.position = p + Vector3(0.0, 0.9, 0.0)
		elif ek in ["medkit", "armor"]:
			n.position = p + Vector3(0.0, 0.45, 0.0)
		else:
			n.position = p
		if ek != "light_ray":
			n.rotation.y = yaw
		else:
			n.rotation = Vector3(0.25, yaw, 0.0)
		var sc: float = maxf(0.15, float(rec.get("scale", 1.0)))
		var sc_vec: Vector3 = CustomLevelData.arr_to_vec3(rec.get("scale_vec", [sc, sc, sc]), Vector3(sc, sc, sc))
		if ek in ["furniture", "throwable", "prop", "neon_strip"]:
			n.scale = sc_vec
		if ek == "light":
			for ch in n.get_children():
				if ch is OmniLight3D:
					var ol := ch as OmniLight3D
					ol.light_color = ObjectRegistry.parse_color(rec.get("color", [0.9, 0.3, 1.0]), Color.WHITE)
					ol.light_energy = float(rec.get("energy", 2.8))
					ol.omni_range = float(rec.get("range", 16.0))
					ol.shadow_enabled = bool(rec.get("cast_shadows", true))
					ol.set_meta("base_energy", ol.light_energy)
		elif ek == "neon_strip":
			var ncol_s: Color = ObjectRegistry.parse_color(rec.get("color", [0.15, 0.90, 1.0]), Color.CYAN)
			for ch in n.get_children():
				if ch is SpotLight3D:
					var sl := ch as SpotLight3D
					sl.light_color = ncol_s
					sl.light_energy = float(rec.get("energy", 3.4))
					sl.spot_range = float(rec.get("range", 9.5))
					sl.shadow_enabled = bool(rec.get("cast_shadows", true))
					sl.set_meta("base_energy", sl.light_energy)
				elif ch is MeshInstance3D and (ch as MeshInstance3D).material_override is StandardMaterial3D:
					var sm := (ch as MeshInstance3D).material_override as StandardMaterial3D
					sm.albedo_color = ncol_s
					sm.emission = ncol_s


# ─── Screen-Projected Push/Pull Math ──────────────────────────────────────────

func compute_screen_out_dir(world_origin: Vector3, out_normal: Vector3) -> Vector2:
	var cam: Camera3D = _arch_cam if editor_mode == EditorMode.ARCHITECT else _free_cam
	if cam == null:
		return Vector2.UP
	var p0: Vector2 = cam.unproject_position(world_origin)
	var p1: Vector2 = cam.unproject_position(world_origin + out_normal)
	var v: Vector2 = p1 - p0
	if v.length_squared() < 1.0:
		# Fallback if normal points nearly along camera view ray
		return Vector2(0.0, -1.0 if out_normal.y >= 0.0 else 1.0)
	return v.normalized()


func compute_drag_extrude_pull(world_pos: Vector3, out_normal: Vector3, screen_delta: Vector2) -> int:
	var screen_out: Vector2 = compute_screen_out_dir(world_pos, out_normal)
	var proj: float = screen_delta.dot(screen_out)
	if proj >= 24.0:
		return 1
	elif proj <= -24.0:
		return -1
	return 0


# ─── Process & Camera Navigation ──────────────────────────────────────────────

func _process(delta: float) -> void:
	if not _active:
		return
	if _status_toast_timer > 0.0:
		_status_toast_timer -= delta
		if _status_toast_timer <= 0.0 and _status_toast_lbl != null:
			_status_toast_lbl.visible = false

	if (_door_modal != null and _door_modal.visible) or (_asset_modal != null and _asset_modal.visible) or (_hub_modal != null and _hub_modal.visible):
		if _asset_modal != null and _asset_modal.visible and _asset_prev_pivot != null and _asset_prev_mode == "3d":
			_asset_prev_pivot.rotation.y += delta * 0.75
		return

	if _gizmo_root != null and _gizmo_root.visible:
		_refresh_gizmo_tip_visuals()
		if _is_resize_active():
			_refresh_resize_visuals_multi(get_selected_entries())
		elif _resize_bounds_mesh != null and _resize_bounds_mesh.visible:
			_resize_bounds_mesh.visible = false
			if _resize_dim_label != null:
				_resize_dim_label.visible = false

	if _voxel_drag_dirty:
		_voxel_drag_dirty = false
		_rebuild_voxels_fast(true)

	if editor_mode == EditorMode.ARCHITECT:
		_process_architect_camera(delta)
	else:
		_process_freeroam_camera(delta)
	if not _dragging_handle and _dragging_gizmo_axis == "" and not _rmb_orbiting:
		if freeroam_place_kind != "":
			if _hover_highlight_mesh != null:
				_hover_highlight_mesh.visible = false
			_update_freeroam_ghost()
		else:
			if _ghost_mesh != null:
				_ghost_mesh.visible = false
			_update_architect_hover()
		if _gizmo_root != null and _gizmo_root.visible:
			_update_gizmo_hover()


func _process_architect_camera(delta: float) -> void:
	if _arch_cam == null:
		return
	if not _is_text_input_focused():
		var pan_spd: float = clampf(_orbit_dist * 0.9, 8.0, 32.0) * delta
		var fwd := Vector3(-sin(_orbit_yaw), 0.0, -cos(_orbit_yaw)).normalized()
		var right := Vector3(cos(_orbit_yaw), 0.0, -sin(_orbit_yaw)).normalized()
		if Input.is_key_pressed(KEY_W):
			_orbit_target += fwd * pan_spd
		if Input.is_key_pressed(KEY_S):
			_orbit_target -= fwd * pan_spd
		if Input.is_key_pressed(KEY_A):
			_orbit_target -= right * pan_spd
		if Input.is_key_pressed(KEY_D):
			_orbit_target += right * pan_spd
	var dir_vec := Vector3(
		sin(_orbit_yaw) * cos(_orbit_pitch),
		-sin(_orbit_pitch),
		cos(_orbit_yaw) * cos(_orbit_pitch)
	)
	_arch_cam.global_position = _orbit_target + dir_vec * _orbit_dist
	_arch_cam.look_at(_orbit_target, Vector3.UP)


func _process_freeroam_camera(delta: float) -> void:
	if _free_cam == null:
		return
	_free_cam.rotation = Vector3(_free_pitch, _free_yaw, 0.0)
	if _is_text_input_focused():
		return
	var spd: float = (14.0 if Input.is_key_pressed(KEY_SHIFT) else 6.8) * delta
	var b: Basis = _free_cam.global_transform.basis
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) and _rmb_orbiting:
		move -= b.z
	if Input.is_key_pressed(KEY_S) and _rmb_orbiting:
		move += b.z
	if Input.is_key_pressed(KEY_A) and _rmb_orbiting:
		move -= b.x
	if Input.is_key_pressed(KEY_D) and _rmb_orbiting:
		move += b.x
	# Also allow arrow keys without RMB for movement
	if Input.is_key_pressed(KEY_UP):
		move -= b.z
	if Input.is_key_pressed(KEY_DOWN):
		move += b.z
	if Input.is_key_pressed(KEY_LEFT):
		move -= b.x
	if Input.is_key_pressed(KEY_RIGHT):
		move += b.x
	if walk_on_floor:
		move.y = 0.0
	if move.length_squared() > 0.0001:
		_free_cam.global_position += move.normalized() * spd
	if not walk_on_floor:
		if _rmb_orbiting and Input.is_key_pressed(KEY_SPACE):
			_free_cam.global_position.y += spd
		if _rmb_orbiting and Input.is_key_pressed(KEY_CTRL):
			_free_cam.global_position.y -= spd
	else:
		var space := get_world_3d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(_free_cam.global_position + Vector3.UP * 0.8, _free_cam.global_position + Vector3.DOWN * 4.5, 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				_free_cam.global_position.y = (hit["position"] as Vector3).y + 1.65


# ─── Input & Interactive Gizmo Dragging ───────────────────────────────────────

func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and _is_text_input_focused():
			if ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_ESCAPE:
				_release_ui_focus()
				get_viewport().set_input_as_handled()
				return
	if _add_wheel_open and event is InputEventMouseMotion:
		_update_add_wheel_cursor((event as InputEventMouseMotion).position)


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if (_door_modal != null and _door_modal.visible) or (_asset_modal != null and _asset_modal.visible) or (_hub_modal != null and _hub_modal.visible):
		return

	if _add_wheel_open:
		if event is InputEventMouseButton:
			var wmb := event as InputEventMouseButton
			if wmb.pressed and wmb.button_index == MOUSE_BUTTON_LEFT:
				close_add_wheel(true)
				get_viewport().set_input_as_handled()
				return
			elif wmb.pressed and wmb.button_index == MOUSE_BUTTON_RIGHT:
				close_add_wheel(false)
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventKey:
			var wke := event as InputEventKey
			if not wke.pressed and (wke.keycode == _add_wheel_trigger_key or wke.keycode == KEY_B or wke.keycode == KEY_SPACE):
				close_add_wheel(true)
				get_viewport().set_input_as_handled()
				return
			elif wke.pressed and wke.keycode == KEY_ESCAPE:
				close_add_wheel(false)
				get_viewport().set_input_as_handled()
				return

	if event is InputEventKey and not (event as InputEventKey).echo:
		if _is_text_input_focused():
			return
		var ke := event as InputEventKey
		if ke.pressed:
			var wheel_hotkey: bool = (ke.keycode == KEY_B) or (ke.keycode == KEY_SPACE and editor_mode == EditorMode.ARCHITECT and not _rmb_orbiting)
			if wheel_hotkey and not ke.ctrl_pressed:
				open_add_wheel(ke.keycode)
				get_viewport().set_input_as_handled()
				return
		else:
			return
		if ke.ctrl_pressed and ke.keycode == KEY_Z:
			undo(); get_viewport().set_input_as_handled(); return
		if ke.ctrl_pressed and ke.keycode == KEY_Y:
			redo(); get_viewport().set_input_as_handled(); return
		if ke.ctrl_pressed and ke.keycode == KEY_S:
			save_current(); get_viewport().set_input_as_handled(); return
		if ke.ctrl_pressed and ke.keycode == KEY_D:
			duplicate_selected_entity(); get_viewport().set_input_as_handled(); return
		if ke.keycode == KEY_TAB:
			set_editor_mode(EditorMode.FREEROAM if editor_mode == EditorMode.ARCHITECT else EditorMode.ARCHITECT)
			get_viewport().set_input_as_handled(); return
		if ke.keycode == KEY_F5:
			request_playtest(); get_viewport().set_input_as_handled(); return
		if ke.keycode == KEY_DELETE or ke.keycode == KEY_X:
			delete_selected_entity(); get_viewport().set_input_as_handled(); return
		if ke.keycode == KEY_F:
			focus_selection(); get_viewport().set_input_as_handled(); return

		if not _rmb_orbiting:
			if ke.keycode == KEY_E or ke.keycode == KEY_EQUAL:
				if not selected_faces.is_empty():
					apply_extrude(true, true, ke.shift_pressed); get_viewport().set_input_as_handled(); return
			if ke.keycode == KEY_Q or ke.keycode == KEY_MINUS:
				if not selected_faces.is_empty():
					apply_extrude(false, true, ke.shift_pressed); get_viewport().set_input_as_handled(); return
			if ke.keycode == KEY_R:
				if not get_selected_entries().is_empty():
					rotate_selected_entity(rot_snap_deg)
				else:
					stamp_yaw_deg = wrapf(stamp_yaw_deg + 90.0, 0.0, 360.0)
					_show_toast("Stamp Rotation: %d°" % int(stamp_yaw_deg))
				get_viewport().set_input_as_handled(); return
		if ke.keycode == KEY_ESCAPE and freeroam_place_kind != "":
			freeroam_place_kind = ""
			_refresh_freeroam_palette()
			_show_toast("Switched to Select & Universal Gizmo")
			get_viewport().set_input_as_handled(); return
		if editor_mode == EditorMode.ARCHITECT:
			if ke.keycode == KEY_1:
				_orbit_yaw = 0.68; _orbit_pitch = -0.68; _show_toast("Isometric View")
			if ke.keycode == KEY_2:
				_orbit_yaw = 0.0; _orbit_pitch = -1.48; _show_toast("Top-Down Plan View")
		else:
			if ke.keycode == KEY_G:
				walk_on_floor = not walk_on_floor
				_show_toast("WALK-ON-FLOOR: %s" % ("ON" if walk_on_floor else "FLY MODE"))
				get_viewport().set_input_as_handled(); return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_release_ui_focus()
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and mb.shift_pressed:
				_handle_shift_right_click(mb.position)
				get_viewport().set_input_as_handled()
				return
			_rmb_orbiting = mb.pressed
			if editor_mode == EditorMode.FREEROAM:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mb.pressed else Input.MOUSE_MODE_VISIBLE
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_mmb_panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and editor_mode == EditorMode.ARCHITECT:
			_orbit_dist = clampf(_orbit_dist * 0.9, 6.0, 58.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and editor_mode == EditorMode.ARCHITECT:
			_orbit_dist = clampf(_orbit_dist * 1.1, 6.0, 58.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_handle_left_click(mb.position, mb.shift_pressed)
			else:
				_finish_drags()

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_handle:
			var screen_out: Vector2 = compute_screen_out_dir(_handle_drag_origin_w, _handle_out_normal_w)
			_handle_accum_px += mm.relative.dot(screen_out)
			var is_fine: bool = Input.is_key_pressed(KEY_SHIFT)
			var step_px: float = 10.0 if is_fine else 24.0
			var did_any_step: bool = false
			while absf(_handle_accum_px) >= step_px:
				var pull: bool = (_handle_accum_px > 0.0)
				if not _handle_did_edit:
					_push_undo()
					_handle_did_edit = true
				if apply_extrude(pull, false, is_fine, true):
					did_any_step = true
				_handle_accum_px -= (step_px if pull else -step_px)
			if did_any_step:
				_voxel_drag_dirty = true
		elif _dragging_gizmo_axis != "":
			_process_gizmo_drag(mm)
		elif _rmb_orbiting:
			if editor_mode == EditorMode.ARCHITECT:
				_orbit_yaw -= mm.relative.x * 0.007
				_orbit_pitch = clampf(_orbit_pitch - mm.relative.y * 0.007, -1.52, -0.18)
			else:
				_free_yaw -= mm.relative.x * 0.003
				_free_pitch = clampf(_free_pitch - mm.relative.y * 0.003, -1.45, 1.45)
		elif _mmb_panning and editor_mode == EditorMode.ARCHITECT:
			var right := Vector3(cos(_orbit_yaw), 0.0, -sin(_orbit_yaw)).normalized()
			var fwd := Vector3(-sin(_orbit_yaw), 0.0, -cos(_orbit_yaw)).normalized()
			_orbit_target -= right * mm.relative.x * 0.025
			_orbit_target -= fwd * mm.relative.y * 0.025


func _finish_drags() -> void:
	if _dragging_handle:
		var did_h: bool = _handle_did_edit
		_dragging_handle = false
		_handle_accum_px = 0.0
		_handle_did_edit = false
		_voxel_drag_dirty = false
		_voxel_dirty_chunks.clear()
		if did_h:
			_rebuild_voxels_fast(false)
			_refresh_validation_badge()
			_refresh_inspector()
	if _dragging_gizmo_axis != "":
		var prev_ax: String = _dragging_gizmo_axis
		_dragging_gizmo_axis = ""
		var was_res: bool = _gizmo_drag_was_resize
		_gizmo_drag_was_resize = false
		var had_drag_stamps: bool = _has_stamp_in_entries(_gizmo_drag_items)
		_gizmo_drag_items.clear()
		if _gizmo_drag_changed:
			_gizmo_drag_changed = false
			if had_drag_stamps or was_res or prev_ax == "rot_y" or gizmo_mode == GizmoMode.ROTATE:
				_rebuild_preview()
			_refresh_inspector()
			_refresh_selection_visuals()


func _raycast_front_voxel_face(screen_pos: Vector2) -> Dictionary:
	var cam: Camera3D = _arch_cam if editor_mode == EditorMode.ARCHITECT else _free_cam
	if cam == null:
		return {}
	var space := get_world_3d().direct_space_state
	if space == null:
		return {}
	var from: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var excludes: Array[RID] = []
	for _step in range(16):
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 160.0, CustomLevelData.PICK_FACE_LAYER)
		q.exclude = excludes
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return {}
		var col_n := hit["collider"] as Node
		var in_n: Vector3 = col_n.get_meta("in_normal", Vector3.UP) as Vector3
		# Only accept faces whose interior normal faces toward the camera!
		if dir.dot(in_n) < -0.04:
			return hit
		if hit["collider"] is CollisionObject3D:
			excludes.append((hit["collider"] as CollisionObject3D).get_rid())
		else:
			return {}
	return {}


func _update_architect_hover() -> void:
	if _hover_highlight_mesh == null:
		return
	var hit: Dictionary = _raycast_front_voxel_face(get_viewport().get_mouse_position())
	if hit.is_empty() or not (hit["collider"] is Node):
		_hover_highlight_mesh.visible = false
		_hover_face_key = ""
		return
	var fn := hit["collider"] as Node
	var c: Vector3i = fn.get_meta("voxel_cell", Vector3i.ZERO) as Vector3i
	var n: Vector3i = fn.get_meta("voxel_normal", Vector3i.UP) as Vector3i
	var shift_held: bool = Input.is_key_pressed(KEY_SHIFT)
	var is_ramp_h: bool = not CustomLevelData.get_face_ramp(current_data, c, n).is_empty()
	var fk: String = "%s:%s:%d:%s" % ["rect" if (shift_held and not _face_area_anchor.is_empty()) else "single", CustomLevelData.face_key(c, n), CustomLevelData.get_face_offset_steps(current_data, c, n), "R" if is_ramp_h else "F"]
	if fk == _hover_face_key and _hover_highlight_mesh.visible:
		return
	_hover_face_key = fk
	var os_hov: Dictionary = CustomLevelData.build_open_set(current_data)
	var hover_list: Array[Dictionary] = [{"cell": c, "normal": n}]
	if shift_held and not _face_area_anchor.is_empty():
		var anc_c: Vector3i = _face_area_anchor.get("cell", c) as Vector3i
		var anc_n: Vector3i = _face_area_anchor.get("normal", n) as Vector3i
		if anc_n == n:
			var rect_prev: Array[Dictionary] = CustomLevelData.get_rect_coplanar_faces(os_hov, anc_c, c, n)
			if not rect_prev.is_empty():
				hover_list = rect_prev
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for hf in hover_list:
		var hc: Vector3i = hf["cell"] as Vector3i
		var hn: Vector3i = hf["normal"] as Vector3i
		var q: Dictionary = _get_face_quad_live(hc, hn, os_hov)
		var in_n: Vector3 = q["in_normal"] as Vector3
		var off: Vector3 = in_n * 0.012
		CustomLevelData._add_oriented_quad(st, (q["p0"] as Vector3) + off, (q["p1"] as Vector3) + off, (q["p2"] as Vector3) + off, (q["p3"] as Vector3) + off, in_n, 1.0, 1.0)
	_hover_highlight_mesh.mesh = st.commit()
	_hover_highlight_mesh.visible = true


func _update_gizmo_hover() -> void:
	var cam: Camera3D = _arch_cam if editor_mode == EditorMode.ARCHITECT else _free_cam
	if _gizmo_root == null or not _gizmo_root.visible or cam == null:
		return
	var mp: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = cam.project_ray_origin(mp)
	var dir: Vector3 = cam.project_ray_normal(mp)
	var space := get_world_3d().direct_space_state
	var hit_axis: String = ""
	if space != null:
		var qg := PhysicsRayQueryParameters3D.create(from, from + dir * 120.0, PICK_GIZMO_LAYER)
		var gh: Dictionary = space.intersect_ray(qg)
		if not gh.is_empty() and gh["collider"] is Node:
			hit_axis = str((gh["collider"] as Node).get_meta("gizmo_axis", ""))
	if hit_axis != _hovered_gizmo_axis:
		_hovered_gizmo_axis = hit_axis
		for k in _gizmo_axis_meshes.keys():
			var mat := _gizmo_axis_meshes[k] as StandardMaterial3D
			if mat != null:
				mat.albedo_color = Color(1.0, 0.96, 0.25) if str(k) == hit_axis else (mat.get_meta("base_color", Color.WHITE) as Color)


func _handle_left_click(screen_pos: Vector2, shift_held: bool) -> void:
	var cam: Camera3D = _arch_cam if editor_mode == EditorMode.ARCHITECT else _free_cam
	if cam == null:
		return
	var from: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var space := get_world_3d().direct_space_state
	if space == null:
		return

	# 1. Check Transform Gizmo first if visible in either mode (Shift + Drag Resizes!)
	if _gizmo_root != null and _gizmo_root.visible:
		var qg := PhysicsRayQueryParameters3D.create(from, from + dir * 140.0, PICK_GIZMO_LAYER)
		var ghit: Dictionary = space.intersect_ray(qg)
		if not ghit.is_empty() and ghit["collider"] is Node:
			var ax: String = str((ghit["collider"] as Node).get_meta("gizmo_axis", ""))
			if ax != "":
				_begin_gizmo_drag(ax)
				return

	# 2. Check Push/Pull handle (works in BOTH Orbit & Freeroam!)
	if _push_pull_handle != null and _push_pull_handle.visible:
		var qh := PhysicsRayQueryParameters3D.create(from, from + dir * 140.0, 1 << 23)
		var hhit := space.intersect_ray(qh)
		if not hhit.is_empty():
			_dragging_handle = true
			_handle_accum_px = 0.0
			_handle_did_edit = false
			return

	# 3. If a Palette placement item is active (Lights/Furn/Throw/Props/Spawns), place on surface in EITHER view
	if freeroam_place_kind != "" and not shift_held:
		var qw := PhysicsRayQueryParameters3D.create(from, from + dir * 120.0, 1)
		var whit := space.intersect_ray(qw)
		if not whit.is_empty():
			place_freeroam_entity_at(whit["position"] as Vector3, whit["normal"] as Vector3)
			return

	# 4. Check Doors/Stamps/Entities pickboxes (Shift+Click toggles multi-select)
	var qe := PhysicsRayQueryParameters3D.create(from, from + dir * 140.0, CustomLevelData.PICK_ENTITY_LAYER)
	var ehit := space.intersect_ray(qe)
	if not ehit.is_empty() and ehit["collider"] is Node:
		var col_n := ehit["collider"] as Node
		var pk: String = str(col_n.get_meta("pick_kind", ""))
		var pid: String = str(col_n.get_meta("pick_id", ""))
		if pk == "door" and architect_tool == ArchitectTool.PLACE_DOOR and not shift_held:
			select_single_item("door", pid)
			open_door_modal(pid)
			return
		elif pk != "":
			if shift_held:
				toggle_select_item(pk, pid)
			else:
				select_single_item(pk, pid)
			selected_faces.clear()
			_face_area_anchor.clear()
			_refresh_selection_visuals()
			_refresh_inspector()
			if selected_items.size() > 1:
				_show_toast("Selected %d items (Shift+Click to add/remove)" % selected_items.size())
			elif pk == "door":
				_show_toast("Door selected — Click 'Configure Room / Door' in Inspector")
			return

	# 5. Front-face-only Voxel Face Pick (Walls, Floors, AND Ceilings in BOTH Orbit & Freeroam!)
	var fhit: Dictionary = _raycast_front_voxel_face(screen_pos)
	if not fhit.is_empty() and fhit["collider"] is Node:
		var fn := fhit["collider"] as Node
		var cell: Vector3i = fn.get_meta("voxel_cell", Vector3i.ZERO) as Vector3i
		var norm: Vector3i = fn.get_meta("voxel_normal", Vector3i.UP) as Vector3i
		_on_architect_face_clicked(cell, norm, fhit["position"] as Vector3, shift_held)


func _begin_gizmo_drag(ax: String) -> void:
	var entries: Array[Dictionary] = get_selected_entries()
	_gizmo_drag_items.clear()
	for e in entries:
		var k: String = str(e.get("kind", ""))
		if k == "door":
			continue
		var r: Dictionary = e.get("rec", {}) as Dictionary
		var s_pos: Vector3 = CustomLevelData.arr_to_vec3(r.get("pos", [0, 0, 0]))
		var s_yaw: float = float(r.get("yaw_deg", 0.0))
		var s_sz := Vector3.ONE
		if k == "stamp":
			s_sz = _get_stamp_size(r)
		else:
			var sc: float = maxf(0.15, float(r.get("scale", 1.0)))
			s_sz = CustomLevelData.arr_to_vec3(r.get("scale_vec", [sc, sc, sc]), Vector3(sc, sc, sc))
		_gizmo_drag_items.append({
			"kind": k,
			"id": str(e.get("id", "")),
			"rec": r,
			"start_pos": s_pos,
			"start_yaw": s_yaw,
			"start_size": s_sz,
			"start_range": float(r.get("range", 16.0)),
		})
	if _gizmo_drag_items.is_empty():
		return
	_dragging_gizmo_axis = ax
	_gizmo_drag_changed = false
	_gizmo_drag_was_resize = (ax in ["sx", "sy", "sz"] or gizmo_mode == GizmoMode.SCALE or Input.is_key_pressed(KEY_SHIFT))
	_gizmo_drag_pivot = _get_selection_centroid(entries)
	_gizmo_drag_accum_delta = Vector3.ZERO
	_gizmo_drag_accum_scalar = 0.0
	_gizmo_drag_accum_yaw = 0.0
	var first_item: Dictionary = _gizmo_drag_items[0]
	_gizmo_unsnapped_pos = first_item["start_pos"] as Vector3
	_gizmo_unsnapped_yaw = float(first_item["start_yaw"])
	_gizmo_unsnapped_size = first_item["start_size"] as Vector3
	_gizmo_drag_start_size = _gizmo_unsnapped_size


func _process_gizmo_drag(mm: InputEventMouseMotion) -> void:
	var cam: Camera3D = _arch_cam if editor_mode == EditorMode.ARCHITECT else _free_cam
	if _gizmo_drag_items.is_empty() or cam == null:
		return
	if not _gizmo_drag_changed:
		_push_undo()
		_gizmo_drag_changed = true

	var anchor: Vector3 = _gizmo_drag_pivot
	var dist_cam: float = maxf(2.0, cam.global_position.distance_to(anchor))

	if _dragging_gizmo_axis == "free":
		var mp: Vector2 = mm.position
		var from: Vector3 = cam.project_ray_origin(mp)
		var dir: Vector3 = cam.project_ray_normal(mp)
		var space := get_world_3d().direct_space_state
		if space != null:
			var qw := PhysicsRayQueryParameters3D.create(from, from + dir * 120.0, 1)
			var whit: Dictionary = space.intersect_ray(qw)
			if not whit.is_empty():
				var target_p: Vector3 = _snap_pos(whit["position"] as Vector3, grid_snap)
				var first_start: Vector3 = _gizmo_drag_items[0]["start_pos"] as Vector3
				var base_snapped: Vector3 = _snap_pos(Vector3(_gizmo_drag_pivot.x, first_start.y, _gizmo_drag_pivot.z), grid_snap)
				var delta_v: Vector3 = target_p - base_snapped
				for it in _gizmo_drag_items:
					var r := it["rec"] as Dictionary
					r["pos"] = CustomLevelData.vec3_to_arr((it["start_pos"] as Vector3) + delta_v)
					_sync_live_node_for(str(it["kind"]), str(it["id"]), r)
				var cur_entries: Array[Dictionary] = get_selected_entries()
				_gizmo_root.global_position = _get_selection_centroid(cur_entries)
				_refresh_multi_bounds_mesh(cur_entries)
		return

	if _dragging_gizmo_axis == "rot_y" or gizmo_mode == GizmoMode.ROTATE:
		_gizmo_drag_accum_yaw += mm.relative.x * 0.65
		var dyaw: float = snappedf(_gizmo_drag_accum_yaw, rot_snap_deg) if rot_snap_deg > 1.0 else _gizmo_drag_accum_yaw
		var rad: float = deg_to_rad(dyaw)
		var multi: bool = _gizmo_drag_items.size() > 1
		for it in _gizmo_drag_items:
			var r := it["rec"] as Dictionary
			r["yaw_deg"] = wrapf(float(it["start_yaw"]) + dyaw, 0.0, 360.0)
			if multi:
				var off: Vector3 = (it["start_pos"] as Vector3) - _gizmo_drag_pivot
				var rot_off: Vector3 = Vector3(off.x, 0.0, off.z).rotated(Vector3.UP, rad)
				r["pos"] = CustomLevelData.vec3_to_arr(Vector3(_gizmo_drag_pivot.x + rot_off.x, (it["start_pos"] as Vector3).y, _gizmo_drag_pivot.z + rot_off.z))
			_sync_live_node_for(str(it["kind"]), str(it["id"]), r)
		var cur_entries_r: Array[Dictionary] = get_selected_entries()
		_gizmo_root.global_position = _get_selection_centroid(cur_entries_r)
		if not multi and not _gizmo_drag_items.is_empty():
			var r0_rot := _gizmo_drag_items[0]["rec"] as Dictionary
			_gizmo_root.rotation = Vector3(0.0, deg_to_rad(float(r0_rot.get("yaw_deg", 0.0))), 0.0)
		_refresh_multi_bounds_mesh(cur_entries_r)
		return

	var base_ax: String = _dragging_gizmo_axis.trim_prefix("s")
	var g_basis: Basis = _gizmo_root.global_transform.basis if _gizmo_root != null else Basis.IDENTITY
	var axis_vec: Vector3 = (g_basis.x if base_ax == "x" else (g_basis.y if base_ax == "y" else g_basis.z)).normalized()
	var p0: Vector2 = cam.unproject_position(anchor)
	var p1: Vector2 = cam.unproject_position(anchor + axis_vec)
	var scr_dir: Vector2 = (p1 - p0)
	var sdir_n: Vector2 = scr_dir.normalized() if scr_dir.length_squared() > 1.0 else Vector2.RIGHT
	var px_delta: float = mm.relative.dot(sdir_n)
	var world_delta: float = px_delta * (dist_cam * 0.0022)
	_gizmo_drag_accum_delta += axis_vec * world_delta
	_gizmo_drag_accum_scalar += world_delta

	if _dragging_gizmo_axis in ["sx", "sy", "sz"] or gizmo_mode == GizmoMode.SCALE or Input.is_key_pressed(KEY_SHIFT) or _gizmo_drag_was_resize:
		_gizmo_drag_was_resize = true
		var sn: float = 0.125 if grid_snap <= 0.125 else grid_snap
		for it in _gizmo_drag_items:
			var k: String = str(it["kind"])
			var id: String = str(it["id"])
			var r := it["rec"] as Dictionary
			var s_sz: Vector3 = it["start_size"] as Vector3
			if k == "stamp":
				# STRICT SINGLE-AXIS ISOLATION: ONLY touch the dragged axis; never modify or re-snap the other two!
				var ns: Vector3 = s_sz
				if base_ax == "x":
					ns.x = maxf(0.125, snappedf(s_sz.x + _gizmo_drag_accum_scalar, sn))
				elif base_ax == "y":
					ns.y = maxf(0.125, snappedf(s_sz.y + _gizmo_drag_accum_scalar, sn))
					if str(r.get("kind", "")) == "pillar":
						r["auto_ceiling"] = false
				else:
					ns.z = maxf(0.125, snappedf(s_sz.z + _gizmo_drag_accum_scalar, sn))
				r["size"] = CustomLevelData.vec3_to_arr(ns)
				_sync_live_node_scale_preview_for(k, id, r, s_sz)
			elif str(r.get("kind", "")) == "light":
				var rng_v: float = clampf(float(it["start_range"]) + _gizmo_drag_accum_scalar * 2.5, 3.0, 48.0)
				r["range"] = snappedf(rng_v, 0.5)
				_sync_live_node_for(k, id, r)
			else:
				var scv: Vector3 = s_sz
				if base_ax == "x":
					scv.x = clampf(snappedf(s_sz.x + _gizmo_drag_accum_scalar, 0.05), 0.2, 5.0)
				elif base_ax == "y":
					scv.y = clampf(snappedf(s_sz.y + _gizmo_drag_accum_scalar, 0.05), 0.2, 5.0)
				else:
					scv.z = clampf(snappedf(s_sz.z + _gizmo_drag_accum_scalar, 0.05), 0.2, 5.0)
				r["scale"] = snappedf((scv.x + scv.y + scv.z) / 3.0, 0.05)
				r["scale_vec"] = CustomLevelData.vec3_to_arr(scv)
				_sync_live_node_for(k, id, r)
		var cur_entries_s: Array[Dictionary] = get_selected_entries()
		_gizmo_root.global_position = _get_selection_centroid(cur_entries_s)
		_refresh_gizmo_tip_visuals()
		_refresh_multi_bounds_mesh(cur_entries_s)
		_refresh_resize_visuals_multi(cur_entries_s)
	else:
		var snapped_d: Vector3 = _snap_pos(_gizmo_drag_accum_delta, grid_snap)
		for it in _gizmo_drag_items:
			var r := it["rec"] as Dictionary
			r["pos"] = CustomLevelData.vec3_to_arr((it["start_pos"] as Vector3) + snapped_d)
			_sync_live_node_for(str(it["kind"]), str(it["id"]), r)
		var cur_entries_m: Array[Dictionary] = get_selected_entries()
		_gizmo_root.global_position = _get_selection_centroid(cur_entries_m)
		_refresh_multi_bounds_mesh(cur_entries_m)


func move_selected_by(delta: Vector3) -> bool:
	var entries: Array[Dictionary] = get_selected_entries()
	var movables: Array[Dictionary] = []
	for e in entries:
		if str(e.get("kind", "")) != "door":
			movables.append(e)
	if movables.is_empty():
		return false
	_push_undo()
	for e in movables:
		var r := e["rec"] as Dictionary
		var cur: Vector3 = CustomLevelData.arr_to_vec3(r.get("pos", [0, 0, 0]))
		r["pos"] = CustomLevelData.vec3_to_arr(cur + delta)
		_sync_live_node_for(str(e["kind"]), str(e["id"]), r)
	if _has_stamp_in_entries(movables):
		_rebuild_preview()
	else:
		_refresh_selection_visuals()
	_refresh_inspector()
	return true


func resize_selected_to(new_size: Vector3) -> bool:
	var entries: Array[Dictionary] = get_selected_entries()
	var movables: Array[Dictionary] = []
	for e in entries:
		if str(e.get("kind", "")) != "door":
			movables.append(e)
	if movables.is_empty():
		return false
	var clamped := Vector3(maxf(0.25, new_size.x), maxf(0.25, new_size.y), maxf(0.25, new_size.z))
	_push_undo()
	for e in movables:
		var k: String = str(e.get("kind", ""))
		var r := e["rec"] as Dictionary
		if k == "stamp":
			r["size"] = CustomLevelData.vec3_to_arr(clamped)
		elif k == "entity":
			r["scale_vec"] = CustomLevelData.vec3_to_arr(clamped)
			r["scale"] = (clamped.x + clamped.y + clamped.z) / 3.0
	_rebuild_preview()
	_refresh_inspector()
	return true


func _handle_shift_right_click(screen_pos: Vector2) -> void:
	if editor_mode != EditorMode.ARCHITECT:
		return
	var fhit: Dictionary = _raycast_front_voxel_face(screen_pos)
	if fhit.is_empty() or not (fhit["collider"] is Node):
		return
	var fn := fhit["collider"] as Node
	var cell: Vector3i = fn.get_meta("voxel_cell", Vector3i.ZERO) as Vector3i
	var norm: Vector3i = fn.get_meta("voxel_normal", Vector3i.UP) as Vector3i
	select_face_area_corner(cell, norm)


func select_face_area_corner(cell: Vector3i, norm: Vector3i) -> int:
	clear_selection()
	var open_set: Dictionary = CustomLevelData.build_open_set(current_data)
	if not _face_area_anchor.is_empty():
		var anc_c: Vector3i = _face_area_anchor.get("cell", Vector3i.ZERO) as Vector3i
		var anc_n: Vector3i = _face_area_anchor.get("normal", Vector3i.UP) as Vector3i
		if anc_n == norm and anc_c != cell:
			var rect_faces: Array[Dictionary] = CustomLevelData.get_rect_coplanar_faces(open_set, anc_c, cell, norm)
			if not rect_faces.is_empty():
				selected_faces = rect_faces
				_refresh_selection_visuals()
				_refresh_inspector()
				var dx: int = absi(cell.x - anc_c.x) + 1
				var dy: int = absi(cell.y - anc_c.y) + 1
				var dz: int = absi(cell.z - anc_c.z) + 1
				var w_span: int = dx if norm.x == 0 else dz
				var h_span: int = dz if norm.y != 0 else dy
				_show_toast("Selected %d face(s) (%dx%d area)" % [selected_faces.size(), w_span, h_span])
				return selected_faces.size()
	_face_area_anchor = {"cell": cell, "normal": norm}
	selected_faces = [{"cell": cell, "normal": norm}]
	_refresh_selection_visuals()
	_refresh_inspector()
	_show_toast("Corner 1 set — Shift + Right Click opposite corner to select area")
	return selected_faces.size()


func _get_facing_viewer_yaw(world_pos: Vector3, snap_90: bool = false) -> float:
	var cam: Camera3D = _arch_cam if editor_mode == EditorMode.ARCHITECT else _free_cam
	if cam == null:
		return stamp_yaw_deg
	var to_cam: Vector3 = cam.global_position - world_pos
	to_cam.y = 0.0
	if to_cam.length_squared() < 0.001:
		return stamp_yaw_deg
	var deg: float = wrapf(rad_to_deg(atan2(to_cam.x, to_cam.z)), 0.0, 360.0)
	var step_deg: float = 90.0 if snap_90 else 15.0
	return wrapf(snappedf(deg, step_deg), 0.0, 360.0)


func _on_architect_face_clicked(cell: Vector3i, norm: Vector3i, hit_pos: Vector3, shift_held: bool) -> void:
	match architect_tool:
		ArchitectTool.SELECT_EXTRUDE:
			clear_selection()
			var fk: String = CustomLevelData.face_key(cell, norm)
			var now_ms: int = Time.get_ticks_msec()
			if now_ms - _last_click_msec < 340 and _last_click_face_key == fk:
				selected_faces = CustomLevelData.get_contiguous_coplanar_faces(CustomLevelData.build_open_set(current_data), cell, norm)
				_face_area_anchor = {"cell": cell, "normal": norm}
			elif shift_held:
				var idx: int = -1
				for i in range(selected_faces.size()):
					if CustomLevelData.face_key(selected_faces[i]["cell"] as Vector3i, selected_faces[i]["normal"] as Vector3i) == fk:
						idx = i
						break
				if idx >= 0:
					selected_faces.remove_at(idx)
				else:
					selected_faces.append({"cell": cell, "normal": norm})
					_face_area_anchor = {"cell": cell, "normal": norm}
			else:
				selected_faces = [{"cell": cell, "normal": norm}]
				_face_area_anchor = {"cell": cell, "normal": norm}
			_last_click_msec = now_ms
			_last_click_face_key = fk
			_refresh_selection_visuals()
			_refresh_inspector()
		ArchitectTool.PAINT_MATERIAL:
			_push_undo()
			var targets: Array[Dictionary] = []
			if selected_faces.size() > 1:
				targets.assign(selected_faces)
			else:
				targets.append({"cell": cell, "normal": norm})
			CustomLevelData.paint_faces(current_data, targets, selected_mat_id)
			_rebuild_preview()
			_show_toast("Painted %d face(s) -> %s" % [targets.size(), selected_mat_id])
		ArchitectTool.PLACE_DOOR:
			if norm.y != 0:
				_show_toast("Doors must be placed on vertical wall faces!")
				return
			place_door_on_face(cell, norm)
		ArchitectTool.STAMP_WALL, ArchitectTool.STAMP_STAIRS, ArchitectTool.STAMP_COVER, ArchitectTool.STAMP_DESTR_WALL, ArchitectTool.STAMP_PILLAR, ArchitectTool.STAMP_RISER:
			var kind_map := {
				ArchitectTool.STAMP_WALL: "wall_block",
				ArchitectTool.STAMP_STAIRS: "stairs",
				ArchitectTool.STAMP_COVER: "low_cover",
				ArchitectTool.STAMP_DESTR_WALL: "destructible_wall",
				ArchitectTool.STAMP_PILLAR: "pillar",
				ArchitectTool.STAMP_RISER: "stage_riser",
			}
			var skind: String = str(kind_map[architect_tool])
			_push_undo()
			var sp: Vector3 = _snap_pos(hit_pos, 0.5)
			sp.y = float(cell.y) * CustomLevelData.LAYER_HEIGHT
			if architect_tool in [ArchitectTool.STAMP_STAIRS, ArchitectTool.STAMP_RISER, ArchitectTool.STAMP_PILLAR]:
				sp = CustomLevelData.cell_to_world_center(cell)
			_uid_counter += 1
			var sid: String = "stamp_%d_%d" % [Time.get_ticks_msec(), _uid_counter]
			var def_sz: Vector3 = CustomLevelData.get_default_stamp_size(skind)
			if skind == "pillar":
				def_sz.y = CustomLevelData.compute_pillar_height(current_data, sp, Vector2(def_sz.x, def_sz.z))
			var stamp_dict := {
				"id": sid,
				"kind": skind,
				"pos": CustomLevelData.vec3_to_arr(sp),
				"yaw_deg": _get_facing_viewer_yaw(sp, true),
				"size": CustomLevelData.vec3_to_arr(def_sz),
				"mat_id": selected_mat_id,
			}
			if skind == "pillar":
				stamp_dict["auto_ceiling"] = true
			(current_data["stamps"] as Array).append(stamp_dict)
			selected_faces.clear()
			select_single_item("stamp", sid)
			_rebuild_preview()
			_refresh_inspector()
		ArchitectTool.STAMP_PLAYER_SPAWN, ArchitectTool.STAMP_ALARM, ArchitectTool.STAMP_ELEVATOR:
			var ek_map := {
				ArchitectTool.STAMP_PLAYER_SPAWN: "spawn_player",
				ArchitectTool.STAMP_ALARM: "alarm",
				ArchitectTool.STAMP_ELEVATOR: "elevator",
			}
			var sp2: Vector3 = _snap_pos(hit_pos, 0.5)
			sp2.y = float(cell.y) * CustomLevelData.LAYER_HEIGHT + (0.08 if architect_tool == ArchitectTool.STAMP_PLAYER_SPAWN else 0.0)
			place_unique_or_new_entity(ek_map[architect_tool], sp2, _get_facing_viewer_yaw(sp2, true))


func apply_extrude(pull_outward: bool, record_undo: bool = true, fine_step: bool = false, defer_rebuild: bool = false) -> bool:
	if selected_faces.is_empty():
		return false
	if fine_step:
		_mark_dirty_chunks_for_faces(selected_faces)
		if record_undo:
			_push_undo()
		var res: Dictionary = CustomLevelData.micro_extrude_faces(current_data, selected_faces, pull_outward, 1)
		if not bool(res.get("changed", false)):
			if record_undo and not _undo_stack.is_empty():
				_undo_stack.pop_back()
			return false
		selected_faces = res.get("next_faces", selected_faces) as Array[Dictionary]
		_mark_dirty_chunks_for_faces(selected_faces)
		if not defer_rebuild:
			_rebuild_voxels_fast(false)
			if not _dragging_handle:
				_refresh_inspector()
		var st_v: int = int(res.get("steps", 0))
		var axis_m: float = CustomLevelData.CELL_SIZE
		if not selected_faces.is_empty() and (selected_faces[0]["normal"] as Vector3i).y != 0:
			axis_m = CustomLevelData.LAYER_HEIGHT
		_show_toast("Detail Extrude: %+d/16 grid (%.3fm)" % [st_v, absf(float(st_v) / 16.0) * axis_m])
		return true
	_mark_dirty_chunks_for_faces(selected_faces)
	if record_undo:
		_push_undo()
	var ok: bool = CustomLevelData.extrude_faces(current_data, selected_faces, pull_outward)
	if not ok:
		if record_undo and not _undo_stack.is_empty():
			_undo_stack.pop_back()
		return false
	var next_sel: Array[Dictionary] = []
	for f in selected_faces:
		var c: Vector3i = f["cell"] as Vector3i
		var n: Vector3i = f["normal"] as Vector3i
		next_sel.append({"cell": c + n if pull_outward else c - n, "normal": n})
	var open_set: Dictionary = CustomLevelData.build_open_set(current_data)
	selected_faces.clear()
	for nf in next_sel:
		var nc: Vector3i = nf["cell"] as Vector3i
		var nn: Vector3i = nf["normal"] as Vector3i
		if open_set.has(CustomLevelData.voxel_key(nc)) and not open_set.has(CustomLevelData.voxel_key(nc + nn)):
			selected_faces.append(nf)
	_mark_dirty_chunks_for_faces(selected_faces)
	if not defer_rebuild:
		_rebuild_voxels_fast(false)
		if not _dragging_handle:
			_refresh_inspector()
	return true


func convert_selected_faces_to_ramp(ramp_dir: Vector3i, low_y: float, high_y: float) -> bool:
	if selected_faces.is_empty():
		return false
	_push_undo()
	var ok: bool = CustomLevelData.set_faces_as_ramp(current_data, selected_faces, ramp_dir, low_y, high_y)
	if not ok:
		if not _undo_stack.is_empty():
			_undo_stack.pop_back()
		return false
	_rebuild_preview()
	_refresh_inspector()
	_show_toast("Converted block into sloped Ramp")
	return true


func flatten_selected_ramps() -> bool:
	if selected_faces.is_empty():
		return false
	_push_undo()
	if not CustomLevelData.clear_faces_ramp(current_data, selected_faces):
		if not _undo_stack.is_empty():
			_undo_stack.pop_back()
		return false
	_rebuild_preview()
	_refresh_inspector()
	_show_toast("Flattened Ramp back to block")
	return true


func place_door_on_face(cell: Vector3i, norm: Vector3i) -> String:
	_push_undo()
	_uid_counter += 1
	var did: String = "door_%d_%d" % [Time.get_ticks_msec(), _uid_counter]
	var door_rec: Dictionary = {
		"id": did,
		"cell": CustomLevelData.vec3i_to_arr(cell),
		"normal": CustomLevelData.vec3i_to_arr(norm),
		"mode": "closed_decor",
		"door_style": "club_neon_door",
		"fixed_room_id": "",
		"room_pool": [],
	}
	(current_data["doors"] as Array).append(door_rec)
	selected_faces.clear()
	select_single_item("door", did)
	_rebuild_preview()
	open_door_modal(did)
	return did


func place_unique_or_new_entity(kind: String, pos: Vector3, yaw: float) -> String:
	_push_undo()
	var ents: Array = current_data.get("entities", []) as Array
	if kind in ["spawn_player", "alarm", "elevator"]:
		for i in range(ents.size() - 1, -1, -1):
			if str((ents[i] as Dictionary).get("kind", "")) == kind:
				ents.remove_at(i)
	_uid_counter += 1
	var eid: String = "ent_%s_%d" % [kind, _uid_counter]
	var rec: Dictionary = {"id": eid, "kind": kind, "pos": CustomLevelData.vec3_to_arr(pos), "yaw_deg": yaw, "scale": 1.0, "scale_vec": [1.0, 1.0, 1.0]}
	ents.append(rec)
	selected_faces.clear()
	select_single_item("entity", eid)
	_rebuild_preview()
	_refresh_inspector()
	return eid


func place_freeroam_entity_at(hit_pos: Vector3, hit_norm: Vector3) -> String:
	_push_undo()
	var p: Vector3 = _snap_pos(hit_pos, grid_snap)
	if freeroam_place_kind in ["light", "light_ray", "smoke"] and hit_norm.y < -0.5:
		p.y = hit_pos.y - 0.25
	elif freeroam_place_kind in ["medkit", "armor", "throwable"]:
		p.y = hit_pos.y + 0.18
	elif freeroam_place_kind == "light":
		p.y = maxf(p.y, hit_pos.y + 1.8)
	_uid_counter += 1
	var eid: String = "ent_%s_%d" % [freeroam_place_kind, _uid_counter]
	var rec: Dictionary = {
		"id": eid,
		"kind": freeroam_place_kind,
		"asset_id": freeroam_asset_id,
		"pos": CustomLevelData.vec3_to_arr(p),
		"yaw_deg": _get_facing_viewer_yaw(p, false),
		"scale": 1.0,
		"scale_vec": [1.0, 1.0, 1.0],
	}
	if freeroam_place_kind in ["light", "neon_strip", "light_ray", "smoke"]:
		rec["color"] = [0.22, 0.88, 1.0]
		rec["energy"] = 2.8
		rec["range"] = 16.0
	elif freeroam_place_kind == "spawn_enemy":
		rec["archetype"] = "auto"
	(current_data["entities"] as Array).append(rec)
	select_single_item("entity", eid)
	_rebuild_preview()
	_refresh_inspector()
	return eid


func _update_freeroam_ghost() -> void:
	var cam: Camera3D = _arch_cam if editor_mode == EditorMode.ARCHITECT else _free_cam
	if _ghost_mesh == null or cam == null:
		return
	if freeroam_place_kind == "" or (_door_modal != null and _door_modal.visible) or (_asset_modal != null and _asset_modal.visible):
		_ghost_mesh.visible = false
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var mp: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = cam.project_ray_origin(mp)
	var dir: Vector3 = cam.project_ray_normal(mp)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 90.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		_ghost_mesh.visible = false
		return
	var p: Vector3 = _snap_pos(hit["position"] as Vector3, grid_snap)
	_ghost_mesh.global_position = p + Vector3(0.0, 0.4, 0.0)
	_ghost_mesh.rotation_degrees.y = stamp_yaw_deg
	_ghost_mesh.visible = true


func _snap_pos(p: Vector3, snap: float) -> Vector3:
	if snap <= 0.001:
		return p
	return Vector3(snappedf(p.x, snap), snappedf(p.y, snap * 0.5), snappedf(p.z, snap))


func _get_stamp_size(rec: Dictionary) -> Vector3:
	var kind: String = str(rec.get("kind", "low_cover"))
	var def_sz: Vector3 = CustomLevelData.get_default_stamp_size(kind)
	var sz: Vector3 = CustomLevelData.arr_to_vec3(rec.get("size", [def_sz.x, def_sz.y, def_sz.z]), def_sz)
	if kind == "pillar" and bool(rec.get("auto_ceiling", true)):
		var bp: Vector3 = CustomLevelData.arr_to_vec3(rec.get("pos", [0, 0, 0]))
		sz.y = CustomLevelData.compute_pillar_height(current_data, bp, Vector2(sz.x, sz.z), str(rec.get("id", "")))
	return sz


func _find_selected_record() -> Dictionary:
	return _find_record_by_kind_id(selected_entity_kind, selected_entity_id)


func rotate_selected_entity(delta_deg: float) -> void:
	var entries: Array[Dictionary] = get_selected_entries()
	var movables: Array[Dictionary] = []
	for e in entries:
		if str(e.get("kind", "")) != "door":
			movables.append(e)
	if movables.is_empty():
		stamp_yaw_deg = wrapf(stamp_yaw_deg + delta_deg, 0.0, 360.0)
		return
	_push_undo()
	var cent: Vector3 = _get_selection_centroid(movables)
	var rad: float = deg_to_rad(delta_deg)
	var multi: bool = movables.size() > 1
	for e in movables:
		var r := e["rec"] as Dictionary
		r["yaw_deg"] = wrapf(float(r.get("yaw_deg", 0.0)) + delta_deg, 0.0, 360.0)
		if multi:
			var p: Vector3 = CustomLevelData.arr_to_vec3(r.get("pos", [0, 0, 0]))
			var off := Vector3(p.x - cent.x, 0.0, p.z - cent.z).rotated(Vector3.UP, rad)
			r["pos"] = CustomLevelData.vec3_to_arr(Vector3(cent.x + off.x, p.y, cent.z + off.z))
	_rebuild_preview()
	_refresh_inspector()


func snap_selected_to_cell() -> void:
	var entries: Array[Dictionary] = get_selected_entries()
	var movables: Array[Dictionary] = []
	for e in entries:
		if str(e.get("kind", "")) != "door":
			movables.append(e)
	if movables.is_empty():
		return
	var primary_r := movables[0]["rec"] as Dictionary
	var p0: Vector3 = CustomLevelData.arr_to_vec3(primary_r.get("pos", [0, 0, 0]))
	var cx: int = floori(p0.x / CustomLevelData.CELL_SIZE)
	var cy: int = roundi(p0.y / CustomLevelData.LAYER_HEIGHT)
	var cz: int = floori(p0.z / CustomLevelData.CELL_SIZE)
	var snapped := CustomLevelData.cell_to_world_center(Vector3i(cx, cy, cz))
	var delta_v: Vector3 = snapped - p0
	_push_undo()
	for e in movables:
		var r := e["rec"] as Dictionary
		var cur_p: Vector3 = CustomLevelData.arr_to_vec3(r.get("pos", [0, 0, 0]))
		r["pos"] = CustomLevelData.vec3_to_arr(cur_p + delta_v)
		_sync_live_node_for(str(e["kind"]), str(e["id"]), r)
	if _has_stamp_in_entries(movables):
		_rebuild_preview()
	else:
		_refresh_selection_visuals()
	_refresh_inspector()
	_show_toast("Snapped %d item(s) to cell grid" % movables.size())


func drop_selected_to_floor() -> void:
	var entries: Array[Dictionary] = get_selected_entries()
	var movables: Array[Dictionary] = []
	for e in entries:
		if str(e.get("kind", "")) != "door":
			movables.append(e)
	if movables.is_empty():
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var any_hit: bool = false
	for e in movables:
		var r := e["rec"] as Dictionary
		var p: Vector3 = CustomLevelData.arr_to_vec3(r.get("pos", [0, 0, 0]))
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 18.0, 1)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			if not any_hit:
				_push_undo()
				any_hit = true
			p.y = (hit["position"] as Vector3).y
			r["pos"] = CustomLevelData.vec3_to_arr(p)
			_sync_live_node_for(str(e["kind"]), str(e["id"]), r)
	if any_hit:
		if _has_stamp_in_entries(movables):
			_rebuild_preview()
		else:
			_refresh_selection_visuals()
		_refresh_inspector()
		_show_toast("Dropped %d item(s) to floor" % movables.size())


func duplicate_selected_entity() -> void:
	var entries: Array[Dictionary] = get_selected_entries()
	var movables: Array[Dictionary] = []
	for e in entries:
		if str(e.get("kind", "")) != "door":
			movables.append(e)
	if movables.is_empty():
		return
	_push_undo()
	var new_sel: Array[Dictionary] = []
	for e in movables:
		var k: String = str(e.get("kind", ""))
		var rec := e["rec"] as Dictionary
		var copy: Dictionary = rec.duplicate(true)
		_uid_counter += 1
		var arr_key: String = "stamps" if k == "stamp" else "entities"
		var new_id: String = "%s_%s_%d" % [k, str(copy.get("kind", "item")), _uid_counter]
		copy["id"] = new_id
		var p: Vector3 = CustomLevelData.arr_to_vec3(copy.get("pos", [0, 0, 0])) + Vector3(1.5, 0.0, 0.0)
		copy["pos"] = CustomLevelData.vec3_to_arr(p)
		(current_data[arr_key] as Array).append(copy)
		new_sel.append({"kind": k, "id": new_id})
	selected_items = new_sel
	if not selected_items.is_empty():
		var last: Dictionary = selected_items[selected_items.size() - 1]
		selected_entity_kind = str(last["kind"])
		selected_entity_id = str(last["id"])
		_last_synced_primary_key = _make_sel_key(selected_entity_kind, selected_entity_id)
	_rebuild_preview()
	_refresh_inspector()
	if new_sel.size() > 1:
		_show_toast("Duplicated %d items" % new_sel.size())


func delete_selected_entity() -> void:
	var entries: Array[Dictionary] = get_selected_entries()
	if entries.is_empty():
		return
	var del_ids := {}
	for e in entries:
		del_ids["%s:%s" % [str(e["kind"]), str(e["id"])]] = true
	_push_undo()
	var cnt: int = 0
	for pair in [["stamp", "stamps"], ["door", "doors"], ["entity", "entities"]]:
		var k: String = pair[0]
		var arr: Array = current_data.get(pair[1], []) as Array
		for i in range(arr.size() - 1, -1, -1):
			if arr[i] is Dictionary:
				var did: String = str((arr[i] as Dictionary).get("id", ""))
				if del_ids.has("%s:%s" % [k, did]):
					arr.remove_at(i)
					cnt += 1
	clear_selection()
	_rebuild_preview()
	_refresh_inspector()
	_show_toast("Deleted %d item(s)" % cnt)


func focus_selection() -> void:
	var entries: Array[Dictionary] = get_selected_entries()
	var focus_p := Vector3.ZERO
	if not entries.is_empty():
		focus_p = _get_selection_centroid(entries)
	elif not selected_faces.is_empty():
		focus_p = CustomLevelData.cell_to_world_center(selected_faces[0]["cell"] as Vector3i)
	_orbit_target = focus_p
	if editor_mode == EditorMode.FREEROAM and _free_cam != null:
		_free_cam.global_position = focus_p + Vector3(0.0, 2.2, 4.5)
		_free_cam.look_at(focus_p, Vector3.UP)


func save_current() -> bool:
	var is_room: bool = str(current_data.get("kind", "level")) == "room"
	if is_room:
		var rid: String = str(current_data.get("room_id", "custom_room"))
		var ok_r: bool = CustomLevelData.save_room(current_data, rid)
		_show_toast("Saved Room '%s'" % rid if ok_r else "Failed to save room!")
		return ok_r
	if current_library_id != "":
		var ok_lib: bool = CustomLevelData.save_library_level(current_data, current_library_id)
		var slot_n: int = int(current_data.get("campaign_slot", 0))
		if ok_lib and slot_n > 0:
			CustomLevelData.save_level(current_data, slot_n)
		_show_toast("Saved '%s'%s" % [str(current_data.get("name", current_library_id)), (" & Campaign Floor %d" % slot_n) if slot_n > 0 else ""] if ok_lib else "Failed to save library level!")
		return ok_lib
	if _level_spin != null:
		current_level_num = int(_level_spin.value)
	var ok: bool = CustomLevelData.save_level(current_data, current_level_num)
	_show_toast("Saved Level %d (%s)" % [current_level_num, CustomLevelData.level_path(current_level_num)] if ok else "Failed to save level!")
	return ok


func load_level_slot(num: int) -> void:
	current_level_num = maxi(num, 1)
	if _level_spin != null:
		_level_spin.value = current_level_num
	_editing_room_stack.clear()
	_undo_stack.clear()
	_redo_stack.clear()
	selected_faces.clear()
	_face_area_anchor.clear()
	clear_selection()
	if CustomLevelData.has_custom_level(current_level_num):
		current_data = CustomLevelData.load_level(current_level_num)
		_show_toast("Loaded Level %d" % current_level_num)
	else:
		current_data = CustomLevelData.create_default_level(current_level_num)
		_show_toast("Created New Level %d" % current_level_num)
	_rebuild_preview()
	_refresh_inspector()


func request_playtest() -> void:
	if str(current_data.get("kind", "level")) == "room":
		save_current_room_and_return()
	var issues: Array[Dictionary] = CustomLevelData.validate_level(current_data)
	for iss in issues:
		if str(iss.get("severity", "")) == "error":
			_show_toast("Fix Error: %s" % str(iss.get("message", "")))
			return
	_playtest_backup_data = current_data.duplicate(true)
	set_active(false)
	playtest_requested.emit(current_data.duplicate(true))


func resume_after_playtest() -> void:
	if current_data.is_empty() and not _playtest_backup_data.is_empty():
		current_data = _playtest_backup_data.duplicate(true)
	set_active(true)
	set_editor_mode(editor_mode)
	_show_toast("Returned to Editor — Level Progress Preserved")


# ─── Door & Room Modal ────────────────────────────────────────────────────────

func open_door_modal(door_id: String) -> void:
	_door_edit_id = door_id
	var rec: Dictionary = _find_door_by_id(door_id)
	if rec.is_empty() or _door_modal == null:
		return
	_door_style_opt.clear()
	var doors: Array[Dictionary] = CustomAssetManager.get_doors()
	var sel_s: int = 0
	for i in range(doors.size()):
		_door_style_opt.add_item(str(doors[i].get("label", doors[i]["id"])), i)
		_door_style_opt.set_item_metadata(i, str(doors[i]["id"]))
		if str(doors[i]["id"]) == str(rec.get("door_style", "club_neon_door")):
			sel_s = i
	_door_style_opt.selected = sel_s

	var mode_str: String = str(rec.get("mode", "closed_decor"))
	_door_mode_opt.selected = 0 if mode_str == "closed_decor" else (1 if mode_str == "fixed_room" else 2)

	var rooms: Array[Dictionary] = CustomLevelData.list_saved_rooms()
	_door_fixed_opt.clear()
	var sel_r: int = 0
	for i in range(rooms.size()):
		_door_fixed_opt.add_item("%s (%s)" % [str(rooms[i]["name"]), str(rooms[i]["id"])], i)
		_door_fixed_opt.set_item_metadata(i, str(rooms[i]["id"]))
		if str(rooms[i]["id"]) == str(rec.get("fixed_room_id", "")):
			sel_r = i
	_door_fixed_opt.selected = sel_r

	for c in _door_pool_box.get_children():
		c.queue_free()
	var pool: Array = rec.get("room_pool", []) as Array
	for rinfo in rooms:
		var cb := CheckBox.new()
		cb.text = "%s (%s)" % [str(rinfo["name"]), str(rinfo["id"])]
		cb.set_meta("room_id", str(rinfo["id"]))
		cb.button_pressed = pool.has(str(rinfo["id"]))
		_door_pool_box.add_child(cb)

	if _door_dim != null:
		_door_dim.visible = true
	_door_modal.visible = true


func _close_door_modal() -> void:
	if _door_modal != null:
		_door_modal.visible = false
	if _door_dim != null:
		_door_dim.visible = false


func _apply_door_modal() -> void:
	var rec: Dictionary = _find_door_by_id(_door_edit_id)
	if rec.is_empty():
		_close_door_modal()
		return
	_push_undo()
	if _door_style_opt.selected >= 0:
		rec["door_style"] = str(_door_style_opt.get_item_metadata(_door_style_opt.selected))
	var m_idx: int = _door_mode_opt.selected
	rec["mode"] = "closed_decor" if m_idx == 0 else ("fixed_room" if m_idx == 1 else "random_pool")
	if _door_fixed_opt.selected >= 0:
		rec["fixed_room_id"] = str(_door_fixed_opt.get_item_metadata(_door_fixed_opt.selected))
	var pool: Array[String] = []
	for c in _door_pool_box.get_children():
		if c is CheckBox and (c as CheckBox).button_pressed:
			pool.append(str(c.get_meta("room_id", "")))
	rec["room_pool"] = pool
	_close_door_modal()
	_rebuild_preview()
	_refresh_inspector()
	_show_toast("Door '%s' -> %s" % [_door_edit_id, str(rec["mode"])])


func create_new_room_from_door(room_name: String, w_cells: int = 5, d_cells: int = 5) -> String:
	var clean_name: String = room_name.strip_edges()
	if clean_name == "":
		clean_name = "Custom Room %d" % (CustomLevelData.list_saved_rooms().size() + 1)
	var rid: String = clean_name.to_lower().replace(" ", "_")
	var new_room: Dictionary = CustomLevelData.create_default_room(rid, clean_name, w_cells, d_cells, 3)
	CustomLevelData.save_room(new_room, rid)
	_enter_room_editor(new_room, _door_edit_id)
	return rid


func _enter_room_editor(room_data: Dictionary, origin_door_id: String) -> void:
	_editing_room_stack.append({
		"data": current_data.duplicate(true),
		"door_id": origin_door_id,
		"orbit_target": _orbit_target,
	})
	current_data = room_data.duplicate(true)
	selected_faces.clear()
	_face_area_anchor.clear()
	clear_selection()
	_close_door_modal()
	set_editor_mode(EditorMode.ARCHITECT)
	_orbit_target = Vector3(0.0, 1.5, -4.0)
	_rebuild_preview()
	_show_toast("Editing Room '%s' — Click SAVE ROOM & RETURN when done" % str(current_data.get("name", "")))


func save_current_room_and_return() -> void:
	if _editing_room_stack.is_empty():
		return
	var rid: String = str(current_data.get("room_id", "custom_room"))
	CustomLevelData.save_room(current_data, rid)
	var parent_frame: Dictionary = _editing_room_stack.pop_back()
	current_data = parent_frame["data"] as Dictionary
	var origin_door: String = str(parent_frame.get("door_id", ""))
	if origin_door != "":
		var drec: Dictionary = _find_door_by_id(origin_door)
		if not drec.is_empty():
			drec["mode"] = "fixed_room"
			drec["fixed_room_id"] = rid
			var pool: Array = drec.get("room_pool", []) as Array
			if not pool.has(rid):
				pool.append(rid)
	_orbit_target = parent_frame.get("orbit_target", Vector3.ZERO) as Vector3
	selected_faces.clear()
	_rebuild_preview()
	_refresh_inspector()
	_show_toast("Saved Room '%s' & connected to Door!" % rid)


func _find_door_by_id(door_id: String) -> Dictionary:
	for d in (current_data.get("doors", []) as Array):
		if d is Dictionary and str((d as Dictionary).get("id", "")) == door_id:
			return d as Dictionary
	return {}


# ─── Asset Manager Modal ──────────────────────────────────────────────────────

func open_asset_manager(cat: String = "materials") -> void:
	_asset_cat = cat
	_refresh_asset_modal_list()
	_begin_new_asset_form()
	if _asset_dim != null:
		_asset_dim.visible = true
	if _asset_modal != null:
		_asset_modal.visible = true


func _close_asset_manager() -> void:
	if _asset_modal != null:
		_asset_modal.visible = false
	if _asset_dim != null:
		_asset_dim.visible = false


func _begin_new_asset_form() -> void:
	_asset_is_creating_new = true
	if _asset_id_edit != null:
		_asset_id_edit.text = ""
	if _asset_label_edit != null:
		_asset_label_edit.text = ""
	if _asset_model_edit != null:
		_asset_model_edit.text = ""
	if _asset_albedo_edit != null:
		_asset_albedo_edit.text = ""
	if _asset_normal_edit != null:
		_asset_normal_edit.text = ""
	if _asset_rough_edit != null:
		_asset_rough_edit.text = ""
	if _asset_pixel_filter_chk != null:
		_asset_pixel_filter_chk.button_pressed = true
	if _asset_sx_spin != null:
		_asset_sx_spin.value = 1.0; _asset_sy_spin.value = 1.0; _asset_sz_spin.value = 1.0
	if _asset_tint_btn != null:
		_asset_tint_btn.color = Color.WHITE
	if _asset_destruct_chk != null:
		_asset_destruct_chk.button_pressed = false
	if _asset_seat_chk != null:
		_asset_seat_chk.button_pressed = false
	if _asset_mode_lbl != null:
		_asset_mode_lbl.text = "NEW %s — Preview files, generate Normal/Roughness, or Open in Aseprite" % _asset_cat.to_upper()
		_asset_mode_lbl.add_theme_color_override("font_color", Color(0.28, 0.94, 1.0))
	if _asset_save_btn != null:
		_asset_save_btn.text = "+ ADD ASSET"
	_refresh_asset_preview()
	if _asset_id_edit != null and _asset_modal != null and _asset_modal.visible:
		_asset_id_edit.grab_focus()


func _refresh_asset_modal_list() -> void:
	for ck in _asset_tab_btns.keys():
		var tb := _asset_tab_btns[ck] as Button
		if tb != null:
			tb.set_pressed_no_signal(str(ck) == _asset_cat)
	if _asset_list_box == null:
		return
	for c in _asset_list_box.get_children():
		c.queue_free()
	var cat_singular: String = _asset_cat.trim_suffix("s").to_upper()
	var b_add := _make_studio_button("+ ADD NEW %s" % cat_singular)
	b_add.add_theme_color_override("font_color", Color(0.28, 0.96, 1.0))
	b_add.pressed.connect(_begin_new_asset_form)
	_asset_list_box.add_child(b_add)
	for entry in CustomAssetManager.list_category(_asset_cat):
		var eid: String = str(entry.get("id", ""))
		var btn := _make_studio_button("%s  [%s]" % [str(entry.get("label", eid)), eid])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(func() -> void: _populate_asset_form(entry))
		_asset_list_box.add_child(btn)


func _populate_asset_form(entry: Dictionary) -> void:
	_asset_is_creating_new = false
	_asset_id_edit.text = str(entry.get("id", ""))
	_asset_label_edit.text = str(entry.get("label", ""))
	_asset_model_edit.text = str(entry.get("model", ""))
	_asset_albedo_edit.text = str(entry.get("albedo_texture", entry.get("texture", "")))
	_asset_normal_edit.text = str(entry.get("normal_texture", ""))
	if _asset_rough_edit != null:
		_asset_rough_edit.text = str(entry.get("roughness_texture", ""))
	if _asset_pixel_filter_chk != null:
		_asset_pixel_filter_chk.button_pressed = bool(entry.get("pixel_filter", true))
	var sz: Variant = entry.get("size", [1.0, 1.0, 1.0])
	if sz is Array and (sz as Array).size() >= 3:
		_asset_sx_spin.value = float(sz[0]); _asset_sy_spin.value = float(sz[1]); _asset_sz_spin.value = float(sz[2])
	else:
		_asset_sx_spin.value = 1.0; _asset_sy_spin.value = 1.0; _asset_sz_spin.value = 1.0
	_asset_tint_btn.color = ObjectRegistry.parse_color(entry.get("tint", entry.get("panel_color", [1.0, 1.0, 1.0])), Color.WHITE)
	_asset_destruct_chk.button_pressed = bool(entry.get("destructible", false))
	_asset_seat_chk.button_pressed = bool(entry.get("interactable", false))
	if _asset_mode_lbl != null:
		_asset_mode_lbl.text = "EDITING %s: %s" % [_asset_cat.to_upper(), str(entry.get("id", ""))]
		_asset_mode_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	if _asset_save_btn != null:
		_asset_save_btn.text = "SAVE CHANGES"
	_refresh_asset_preview()


func _save_asset_form() -> void:
	var raw_id: String = _asset_id_edit.text.strip_edges()
	var raw_lbl: String = _asset_label_edit.text.strip_edges()
	if raw_id == "" and raw_lbl != "":
		raw_id = raw_lbl
	var eid: String = raw_id.to_lower().replace(" ", "_")
	if eid == "":
		_show_toast("Asset ID or Label cannot be empty!")
		return
	_asset_id_edit.text = eid
	var sz_arr: Array[float] = [maxf(0.05, _asset_sx_spin.value), maxf(0.05, _asset_sy_spin.value), maxf(0.05, _asset_sz_spin.value)]
	var c: Color = _asset_tint_btn.color
	var tc_arr: Array[float] = [c.r, c.g, c.b]

	var entry: Dictionary = {
		"id": eid,
		"enabled": true,
		"label": _asset_label_edit.text.strip_edges() if _asset_label_edit.text.strip_edges() != "" else eid.to_upper(),
	}
	var rough_fn: String = _asset_rough_edit.text.strip_edges() if _asset_rough_edit != null else ""
	var pix_flt: bool = _asset_pixel_filter_chk.button_pressed if _asset_pixel_filter_chk != null else true
	match _asset_cat:
		"materials":
			entry["albedo_texture"] = _asset_albedo_edit.text.strip_edges()
			entry["normal_texture"] = _asset_normal_edit.text.strip_edges()
			entry["roughness_texture"] = rough_fn
			entry["pixel_filter"] = pix_flt
			entry["normal_scale"] = 1.0
			entry["tint"] = tc_arr
			entry["roughness"] = 0.45
			entry["metallic"] = 0.12
			entry["uv_scale"] = 0.5
		"doors":
			entry["model"] = _asset_model_edit.text.strip_edges()
			entry["texture"] = _asset_albedo_edit.text.strip_edges()
			entry["normal_texture"] = _asset_normal_edit.text.strip_edges()
			entry["roughness_texture"] = rough_fn
			entry["pixel_filter"] = pix_flt
			entry["frame_color"] = [0.14, 0.16, 0.22]
			entry["panel_color"] = tc_arr
			entry["glow_color"] = [0.15, 0.90, 1.0]
			entry["width"] = 1.9; entry["height"] = 2.7; entry["thickness"] = 0.18
		"throwables":
			entry["type"] = "bottle"
			entry["model"] = _asset_model_edit.text.strip_edges()
			entry["texture"] = _asset_albedo_edit.text.strip_edges()
			entry["normal_texture"] = _asset_normal_edit.text.strip_edges()
			entry["roughness_texture"] = rough_fn
			entry["pixel_filter"] = pix_flt
			entry["height_m"] = sz_arr[1]
			entry["mass"] = 0.8; entry["throw_speed"] = 25.0; entry["damage"] = 28.0
			entry["tint"] = tc_arr
		"furniture":
			entry["type"] = "couch" if _asset_seat_chk.button_pressed else "decor"
			entry["model"] = _asset_model_edit.text.strip_edges()
			entry["texture"] = _asset_albedo_edit.text.strip_edges()
			entry["normal_texture"] = _asset_normal_edit.text.strip_edges()
			entry["roughness_texture"] = rough_fn
			entry["pixel_filter"] = pix_flt
			entry["size"] = sz_arr
			entry["destructible"] = _asset_destruct_chk.button_pressed
			entry["health"] = 45.0
			entry["interactable"] = _asset_seat_chk.button_pressed
			entry["seat_offset"] = [0.0, 0.48, 0.1]
			entry["provides_cover"] = true
			entry["tint"] = tc_arr
		"props":
			entry["model"] = _asset_model_edit.text.strip_edges()
			entry["texture"] = _asset_albedo_edit.text.strip_edges()
			entry["normal_texture"] = _asset_normal_edit.text.strip_edges()
			entry["roughness_texture"] = rough_fn
			entry["pixel_filter"] = pix_flt
			entry["size"] = sz_arr
			entry["destructible"] = _asset_destruct_chk.button_pressed
			entry["physics_body"] = false
			entry["tint"] = tc_arr

	if CustomAssetManager.upsert_entry(_asset_cat, entry):
		var was_new: bool = _asset_is_creating_new
		_refresh_asset_modal_list()
		_populate_asset_form(entry)
		_refresh_material_palette()
		_refresh_freeroam_palette()
		_rebuild_preview()
		_show_toast(("Added '%s'!" if was_new else "Saved '%s'") % eid)


func _open_upload_dialog(target_field: LineEdit, target_dir: String, filters: PackedStringArray) -> void:
	_file_dialog_target = target_field
	_file_dialog_dir = target_dir
	_file_dialog.filters = filters
	_file_dialog.popup_centered_ratio(0.65)


# ─── Dark-Studio UI Theme & Layout ────────────────────────────────────────────

func _init_studio_styles() -> void:
	_style_panel = StyleBoxFlat.new()
	_style_panel.bg_color = Color(0.055, 0.067, 0.102, 0.94)
	_style_panel.border_color = Color(0.15, 0.22, 0.34, 0.90)
	_style_panel.set_border_width_all(1)
	_style_panel.set_corner_radius_all(6)
	_style_panel.set_content_margin_all(8)

	_style_card = StyleBoxFlat.new()
	_style_card.bg_color = Color(0.085, 0.105, 0.155, 0.92)
	_style_card.border_color = Color(0.18, 0.28, 0.42, 0.85)
	_style_card.set_border_width_all(1)
	_style_card.set_corner_radius_all(5)
	_style_card.set_content_margin_all(6)

	_style_btn_normal = StyleBoxFlat.new()
	_style_btn_normal.bg_color = Color(0.10, 0.13, 0.19, 0.95)
	_style_btn_normal.border_color = Color(0.20, 0.28, 0.40, 0.85)
	_style_btn_normal.set_border_width_all(1)
	_style_btn_normal.set_corner_radius_all(4)
	_style_btn_normal.set_content_margin_all(5)

	_style_btn_hover = StyleBoxFlat.new()
	_style_btn_hover.bg_color = Color(0.15, 0.21, 0.31, 0.98)
	_style_btn_hover.border_color = Color(0.28, 0.82, 0.96, 0.85)
	_style_btn_hover.set_border_width_all(1)
	_style_btn_hover.set_corner_radius_all(4)
	_style_btn_hover.set_content_margin_all(5)

	_style_btn_active = StyleBoxFlat.new()
	_style_btn_active.bg_color = Color(0.10, 0.34, 0.46, 0.98)
	_style_btn_active.border_color = Color(0.20, 0.92, 1.0, 1.0)
	_style_btn_active.set_border_width_all(2)
	_style_btn_active.set_corner_radius_all(4)
	_style_btn_active.set_content_margin_all(5)

	_style_modal = StyleBoxFlat.new()
	_style_modal.bg_color = Color(0.06, 0.075, 0.115, 0.98)
	_style_modal.border_color = Color(0.22, 0.88, 1.0, 0.90)
	_style_modal.set_border_width_all(2)
	_style_modal.set_corner_radius_all(8)
	_style_modal.set_content_margin_all(14)


func _make_studio_button(lbl: String, toggle: bool = false) -> Button:
	var b := Button.new()
	b.text = lbl
	b.toggle_mode = toggle
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_stylebox_override("normal", _style_btn_normal)
	b.add_theme_stylebox_override("hover", _style_btn_hover)
	b.add_theme_stylebox_override("pressed", _style_btn_active)
	return b


func _make_section_label(title: String, col: Color = Color(0.28, 0.92, 1.0)) -> Label:
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", col)
	return l


func _build_editor_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "LevelEditorHUD"
	_ui_layer.layer = 35
	add_child(_ui_layer)

	# 1. Top Toolbar (Compact, 2 clean clusters, never overflows 1280px)
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 44.0
	top_bar.add_theme_stylebox_override("panel", _style_panel)
	_ui_layer.add_child(top_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 5)
	top_bar.add_child(hbox)

	_top_title_lbl = Label.new()
	_top_title_lbl.text = "AMBROSIA STUDIO  |  LVL 1"
	_top_title_lbl.add_theme_font_size_override("font_size", 13)
	hbox.add_child(_top_title_lbl)

	_room_return_btn = _make_studio_button("SAVE ROOM & RETURN")
	_room_return_btn.visible = false
	_room_return_btn.pressed.connect(save_current_room_and_return)
	hbox.add_child(_room_return_btn)

	_level_spin = SpinBox.new()
	_level_spin.min_value = 1; _level_spin.max_value = 99; _level_spin.value = 1; _level_spin.prefix = "L"
	_level_spin.get_line_edit().text_submitted.connect(func(_txt: String) -> void: _release_ui_focus())
	hbox.add_child(_level_spin)

	var btn_hub := _make_studio_button("Levels"); btn_hub.pressed.connect(open_level_hub)
	var btn_load := _make_studio_button("Load"); btn_load.pressed.connect(func() -> void: load_level_slot(int(_level_spin.value)))
	var btn_save := _make_studio_button("Save"); btn_save.pressed.connect(save_current)
	hbox.add_child(btn_hub); hbox.add_child(btn_load); hbox.add_child(btn_save)

	_mode_arch_btn = _make_studio_button("ORBIT", true)
	_mode_arch_btn.button_pressed = true
	_mode_arch_btn.pressed.connect(func() -> void: set_editor_mode(EditorMode.ARCHITECT))
	_mode_free_btn = _make_studio_button("FREEROAM", true)
	_mode_free_btn.pressed.connect(func() -> void: set_editor_mode(EditorMode.FREEROAM))
	_ceiling_btn = _make_studio_button("Ceil: OFF", true)
	_ceiling_btn.button_pressed = show_ceiling_in_editor
	_ceiling_btn.toggled.connect(func(on: bool) -> void: set_ceiling_visible_in_editor(on))
	hbox.add_child(_mode_arch_btn); hbox.add_child(_mode_free_btn); hbox.add_child(_ceiling_btn)

	_grid_opt = OptionButton.new()
	_grid_opt.add_item("Grid 1/16", 0); _grid_opt.set_item_metadata(0, 0.125)
	_grid_opt.add_item("Grid 0.25", 1); _grid_opt.set_item_metadata(1, 0.25)
	_grid_opt.add_item("Grid 0.5", 2); _grid_opt.set_item_metadata(2, 0.5)
	_grid_opt.add_item("Grid 1.0", 3); _grid_opt.set_item_metadata(3, 1.0)
	_grid_opt.add_item("Free", 4); _grid_opt.set_item_metadata(4, 0.0)
	_grid_opt.selected = 2
	_grid_opt.item_selected.connect(func(idx: int) -> void: grid_snap = float(_grid_opt.get_item_metadata(idx)))
	hbox.add_child(_grid_opt)

	var btn_undo := _make_studio_button("Undo"); btn_undo.pressed.connect(undo)
	var btn_wheel := _make_studio_button("Wheel (B)"); btn_wheel.pressed.connect(func() -> void: open_add_wheel(KEY_B))
	var btn_assets := _make_studio_button("Assets"); btn_assets.pressed.connect(func() -> void: open_asset_manager("materials"))
	var btn_play := _make_studio_button("PLAY (F5)"); btn_play.pressed.connect(request_playtest)
	var btn_menu := _make_studio_button("Menu"); btn_menu.pressed.connect(func() -> void:
		set_active(false)
		exit_to_main_menu_requested.emit()
	)
	hbox.add_child(btn_undo); hbox.add_child(btn_wheel); hbox.add_child(btn_assets); hbox.add_child(btn_play); hbox.add_child(btn_menu)

	# 2. Left Tool & Asset Palette
	_left_panel = PanelContainer.new()
	_left_panel.anchor_top = 0.0; _left_panel.anchor_bottom = 1.0
	_left_panel.offset_top = 50.0; _left_panel.offset_left = 8.0
	_left_panel.offset_right = 242.0; _left_panel.offset_bottom = -36.0
	_left_panel.add_theme_stylebox_override("panel", _style_panel)
	_ui_layer.add_child(_left_panel)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_left_panel.add_child(left_scroll)
	var left_root := VBoxContainer.new()
	left_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_root.add_theme_constant_override("separation", 6)
	left_scroll.add_child(left_root)

	left_root.add_child(_make_section_label("UNIFIED TOOL PALETTE", Color(0.28, 0.94, 1.0)))
	var uni_tabs := GridContainer.new()
	uni_tabs.columns = 3
	_palette_tab_btns.clear()
	for utab in [["Build", "build"], ["Lights", "lights"], ["Furn", "furniture"], ["Throw", "throwables"], ["Props", "props"], ["Spawn", "spawns"]]:
		var ut_k: String = str(utab[1])
		var ut_b := _make_studio_button(str(utab[0]), true)
		ut_b.button_pressed = (ut_k == _palette_tab)
		ut_b.pressed.connect(func() -> void: _select_palette_tab(ut_k))
		_palette_tab_btns[ut_k] = ut_b
		uni_tabs.add_child(ut_b)
	left_root.add_child(uni_tabs)

	_arch_tools_box = VBoxContainer.new()
	_arch_tools_box.add_theme_constant_override("separation", 4)
	left_root.add_child(_arch_tools_box)
	_arch_tools_box.add_child(_make_section_label("BUILD & ARCHITECTURE"))

	var tool_defs: Array[Array] = [
		["Select & Push/Pull", ArchitectTool.SELECT_EXTRUDE],
		["Paint Material", ArchitectTool.PAINT_MATERIAL],
		["Place Door / Room", ArchitectTool.PLACE_DOOR],
		["Block: Interior Wall", ArchitectTool.STAMP_WALL],
		["Block: Stairs", ArchitectTool.STAMP_STAIRS],
		["Block: Low Cover", ArchitectTool.STAMP_COVER],
		["Block: Breakable Wall", ArchitectTool.STAMP_DESTR_WALL],
		["Block: Pillar", ArchitectTool.STAMP_PILLAR],
		["Block: Stage Riser", ArchitectTool.STAMP_RISER],
		["Spawn: Player Start", ArchitectTool.STAMP_PLAYER_SPAWN],
		["Place: Alarm Console", ArchitectTool.STAMP_ALARM],
		["Place: Elevator Exit", ArchitectTool.STAMP_ELEVATOR],
	]
	for td in tool_defs:
		var t_id: int = int(td[1])
		var tb := _make_studio_button(str(td[0]), true)
		tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb.button_pressed = (t_id == architect_tool)
		tb.pressed.connect(func() -> void: _select_architect_tool(t_id, str(td[0])))
		_arch_tool_btns[t_id] = tb
		_arch_tools_box.add_child(tb)

	_arch_tools_box.add_child(_make_section_label("SURFACE MATERIALS", Color(1.0, 0.85, 0.35)))
	_mat_list_box = VBoxContainer.new()
	_mat_list_box.add_theme_constant_override("separation", 3)
	_arch_tools_box.add_child(_mat_list_box)

	_free_tools_box = VBoxContainer.new()
	_free_tools_box.visible = false
	_free_tools_box.add_theme_constant_override("separation", 5)
	left_root.add_child(_free_tools_box)
	_free_tools_box.add_child(_make_section_label("PLACE OBJECTS & LIGHTS", Color(1.0, 0.48, 0.86)))

	var btn_sel_only := _make_studio_button("Select / Move (Esc)", true)
	btn_sel_only.button_pressed = true
	btn_sel_only.pressed.connect(func() -> void:
		freeroam_place_kind = ""
		_refresh_freeroam_palette()
		_show_toast("Select & Universal Gizmo")
	)
	_free_tools_box.add_child(btn_sel_only)
	_free_items_box = VBoxContainer.new()
	_free_items_box.add_theme_constant_override("separation", 3)
	_free_tools_box.add_child(_free_items_box)

	# 3. Right Inspector & World Panel
	_right_panel = PanelContainer.new()
	_right_panel.anchor_left = 1.0; _right_panel.anchor_right = 1.0
	_right_panel.anchor_top = 0.0; _right_panel.anchor_bottom = 1.0
	_right_panel.offset_left = -286.0; _right_panel.offset_top = 50.0
	_right_panel.offset_right = -8.0; _right_panel.offset_bottom = -36.0
	_right_panel.add_theme_stylebox_override("panel", _style_panel)
	_ui_layer.add_child(_right_panel)

	var r_outer := VBoxContainer.new()
	r_outer.add_theme_constant_override("separation", 6)
	_right_panel.add_child(r_outer)
	_inspector_title = _make_section_label("INSPECTOR")
	r_outer.add_child(_inspector_title)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r_outer.add_child(r_scroll)
	_inspector_box = VBoxContainer.new()
	_inspector_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_box.add_theme_constant_override("separation", 5)
	r_scroll.add_child(_inspector_box)

	var env_card := PanelContainer.new()
	env_card.add_theme_stylebox_override("panel", _style_card)
	r_outer.add_child(env_card)
	var env_vb := VBoxContainer.new()
	env_card.add_child(env_vb)
	env_vb.add_child(_make_section_label("CLUB THEME & LAYERS"))
	_theme_opt = OptionButton.new()
	for tid in range(5):
		var tcfg: Dictionary = NightclubArenaBuilder.THEME_CONFIGS.get(tid, {})
		_theme_opt.add_item(str(tcfg.get("name", "THEME %d" % tid)), tid)
	_theme_opt.item_selected.connect(func(idx: int) -> void:
		_push_undo()
		current_data["theme_id"] = idx
		_rebuild_preview()
	)
	env_vb.add_child(_theme_opt)
	var lay_grid := GridContainer.new(); lay_grid.columns = 2
	for lk in ["lights", "props", "spawns", "doors"]:
		var lcb := CheckBox.new(); lcb.text = lk.capitalize(); lcb.button_pressed = true
		var key_l: String = lk
		lcb.toggled.connect(func(on: bool) -> void:
			layer_visibility[key_l] = on
			_rebuild_preview()
		)
		lay_grid.add_child(lcb)
	env_vb.add_child(lay_grid)

	var rnd_row := HBoxContainer.new()
	var rnd_lbl := Label.new()
	rnd_lbl.text = "Rounds:"
	rnd_lbl.add_theme_font_size_override("font_size", 12)
	rnd_row.add_child(rnd_lbl)
	_rounds_spin = SpinBox.new()
	_rounds_spin.min_value = 1; _rounds_spin.max_value = 10; _rounds_spin.step = 1; _rounds_spin.value = 1
	_rounds_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rounds_spin.get_line_edit().text_submitted.connect(func(_txt: String) -> void: _release_ui_focus())
	_rounds_spin.value_changed.connect(func(v: float) -> void:
		_push_undo()
		current_data["rounds_count"] = clampi(int(v), 1, 10)
		_refresh_inspector()
	)
	rnd_row.add_child(_rounds_spin)
	env_vb.add_child(rnd_row)

	_val_status_lbl = Label.new()
	_val_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_val_status_lbl.add_theme_font_size_override("font_size", 11)
	r_outer.add_child(_val_status_lbl)

	# 4. Bottom Contextual Hotkey Bar
	var bot_bar := PanelContainer.new()
	bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_top = -30.0
	bot_bar.add_theme_stylebox_override("panel", _style_panel)
	_ui_layer.add_child(bot_bar)
	_hotkey_bar_lbl = Label.new()
	_hotkey_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hotkey_bar_lbl.add_theme_font_size_override("font_size", 11)
	_hotkey_bar_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.96))
	bot_bar.add_child(_hotkey_bar_lbl)
	_update_hotkey_bar()

	_status_toast_lbl = Label.new()
	_status_toast_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_status_toast_lbl.offset_top = -68.0; _status_toast_lbl.offset_bottom = -38.0
	_status_toast_lbl.offset_left = -260.0; _status_toast_lbl.offset_right = 260.0
	_status_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_toast_lbl.add_theme_font_size_override("font_size", 15)
	_status_toast_lbl.add_theme_color_override("font_color", Color(0.28, 0.98, 1.0))
	_status_toast_lbl.visible = false
	_ui_layer.add_child(_status_toast_lbl)

	_build_door_modal()
	_build_asset_modal()
	_build_level_hub_ui()
	_build_add_wheel_ui()


func _select_palette_tab(tab_k: String) -> void:
	_palette_tab = tab_k
	for k in _palette_tab_btns.keys():
		var b := _palette_tab_btns[k] as Button
		if b != null:
			b.set_pressed_no_signal(str(k) == tab_k)
	var is_build: bool = (tab_k == "build")
	if _arch_tools_box != null:
		_arch_tools_box.visible = is_build
	if _free_tools_box != null:
		_free_tools_box.visible = not is_build
	if is_build:
		freeroam_place_kind = ""
		if _ghost_mesh != null:
			_ghost_mesh.visible = false
	else:
		freeroam_category = tab_k
		_refresh_freeroam_palette()


func _select_architect_tool(t_id: int, label_str: String) -> void:
	architect_tool = t_id
	freeroam_place_kind = ""
	if _ghost_mesh != null:
		_ghost_mesh.visible = false
	for k in _arch_tool_btns.keys():
		var b := _arch_tool_btns[k] as Button
		if b != null:
			b.button_pressed = (int(k) == t_id)
	_show_toast("Tool: %s" % label_str)


func _update_hotkey_bar() -> void:
	if _hotkey_bar_lbl == null:
		return
	if editor_mode == EditorMode.ARCHITECT:
		_hotkey_bar_lbl.text = "All Tools Active | Arrows: Move | Cubes: Resize | Ring: Rotate | E/Q (+Shift): Extrude | Shift+RMB: Area Select | RMB: Orbit | WASD: Pan"
	else:
		_hotkey_bar_lbl.text = "All Tools + Ceilings Active | Arrows: Move | Cubes: Resize | Ring: Rotate | E/Q (+Shift): Extrude | Hold RMB+WASD: Fly | F5: Play"


func _build_door_modal() -> void:
	_door_dim = ColorRect.new()
	_door_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_door_dim.color = Color(0.0, 0.0, 0.0, 0.58)
	_door_dim.visible = false
	_ui_layer.add_child(_door_dim)

	_door_modal = PanelContainer.new()
	_door_modal.set_anchors_preset(Control.PRESET_CENTER)
	_door_modal.offset_left = -240; _door_modal.offset_right = 240
	_door_modal.offset_top = -250; _door_modal.offset_bottom = 250
	_door_modal.add_theme_stylebox_override("panel", _style_modal)
	_door_modal.visible = false
	_ui_layer.add_child(_door_modal)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8)
	_door_modal.add_child(vb)
	vb.add_child(_make_section_label("DOOR & CONNECTED ROOM SETUP"))

	_door_style_opt = OptionButton.new(); vb.add_child(_door_style_opt)
	_door_mode_opt = OptionButton.new()
	_door_mode_opt.add_item("Decorative Closed Door", 0)
	_door_mode_opt.add_item("Fixed Room (Hand-Picked)", 1)
	_door_mode_opt.add_item("Random Room Pool", 2)
	vb.add_child(_door_mode_opt)

	var f_row := HBoxContainer.new()
	_door_fixed_opt = OptionButton.new(); _door_fixed_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var btn_edit_r := _make_studio_button("Edit Room")
	btn_edit_r.pressed.connect(func() -> void:
		if _door_fixed_opt.selected >= 0:
			var rid: String = str(_door_fixed_opt.get_item_metadata(_door_fixed_opt.selected))
			var rd: Dictionary = CustomLevelData.load_room(rid)
			if not rd.is_empty():
				_enter_room_editor(rd, _door_edit_id)
	)
	f_row.add_child(_door_fixed_opt); f_row.add_child(btn_edit_r)
	vb.add_child(f_row)

	vb.add_child(_make_section_label("RANDOM ROOM POOL", Color(0.85, 0.90, 0.96)))
	var p_scr := ScrollContainer.new(); p_scr.custom_minimum_size = Vector2(0, 125)
	_door_pool_box = VBoxContainer.new(); p_scr.add_child(_door_pool_box)
	vb.add_child(p_scr)

	var new_row := HBoxContainer.new()
	_door_new_room_name = LineEdit.new(); _door_new_room_name.placeholder_text = "New Room Name"
	_door_new_room_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_door_new_room_w = SpinBox.new(); _door_new_room_w.min_value = 3; _door_new_room_w.max_value = 12; _door_new_room_w.value = 5; _door_new_room_w.prefix = "W:"
	_door_new_room_d = SpinBox.new(); _door_new_room_d.min_value = 3; _door_new_room_d.max_value = 12; _door_new_room_d.value = 5; _door_new_room_d.prefix = "D:"
	var btn_new_r := _make_studio_button("+ CREATE ROOM")
	btn_new_r.pressed.connect(func() -> void:
		create_new_room_from_door(_door_new_room_name.text, int(_door_new_room_w.value), int(_door_new_room_d.value))
	)
	new_row.add_child(_door_new_room_name); new_row.add_child(_door_new_room_w); new_row.add_child(_door_new_room_d); new_row.add_child(btn_new_r)
	vb.add_child(new_row)

	var act_row := HBoxContainer.new()
	var btn_ok := _make_studio_button("APPLY DOOR"); btn_ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ok.pressed.connect(_apply_door_modal)
	var btn_can := _make_studio_button("CANCEL"); btn_can.pressed.connect(_close_door_modal)
	act_row.add_child(btn_ok); act_row.add_child(btn_can)
	vb.add_child(act_row)


func _build_asset_modal() -> void:
	_asset_dim = ColorRect.new()
	_asset_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_asset_dim.color = Color(0.0, 0.0, 0.0, 0.58)
	_asset_dim.visible = false
	_ui_layer.add_child(_asset_dim)

	_asset_modal = PanelContainer.new()
	_asset_modal.set_anchors_preset(Control.PRESET_CENTER)
	_asset_modal.offset_left = -520; _asset_modal.offset_right = 520
	_asset_modal.offset_top = -310; _asset_modal.offset_bottom = 310
	_asset_modal.add_theme_stylebox_override("panel", _style_modal)
	_asset_modal.visible = false
	_ui_layer.add_child(_asset_modal)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8)
	_asset_modal.add_child(vb)
	vb.add_child(_make_section_label("LOW-POLY ASSET STUDIO (PREVIEW • NORMAL/ROUGHNESS GENERATOR • ASEPRITE)"))

	var tabs := HBoxContainer.new()
	_asset_tab_btns.clear()
	for tc in [["Materials", "materials"], ["Furniture", "furniture"], ["Throwables", "throwables"], ["Doors", "doors"], ["Props", "props"]]:
		var b := _make_studio_button(str(tc[0]), true)
		var ck: String = str(tc[1])
		b.pressed.connect(func() -> void:
			_asset_cat = ck
			_refresh_asset_modal_list()
			_begin_new_asset_form()
		)
		_asset_tab_btns[ck] = b
		tabs.add_child(b)
	vb.add_child(tabs)

	var split := HBoxContainer.new(); split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 10)
	vb.add_child(split)

	var lscr := ScrollContainer.new(); lscr.custom_minimum_size = Vector2(210, 0)
	_asset_list_box = VBoxContainer.new(); lscr.add_child(_asset_list_box)
	split.add_child(lscr)

	var form := VBoxContainer.new(); form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 5)
	split.add_child(form)
	_asset_mode_lbl = _make_section_label("NEW ASSET", Color(0.28, 0.94, 1.0))
	form.add_child(_asset_mode_lbl)
	_asset_id_edit = LineEdit.new(); _asset_id_edit.placeholder_text = "Asset ID (e.g. neon_marble)"
	_asset_label_edit = LineEdit.new(); _asset_label_edit.placeholder_text = "Display Label"
	form.add_child(_asset_id_edit); form.add_child(_asset_label_edit)

	var sz_row := HBoxContainer.new()
	_asset_sx_spin = _make_dim_spin("W:", 1.0, 0.05, 20.0, 0.05)
	_asset_sy_spin = _make_dim_spin("H:", 1.0, 0.05, 20.0, 0.05)
	_asset_sz_spin = _make_dim_spin("D:", 1.0, 0.05, 20.0, 0.05)
	sz_row.add_child(_asset_sx_spin); sz_row.add_child(_asset_sy_spin); sz_row.add_child(_asset_sz_spin)
	form.add_child(sz_row)

	var tint_row := HBoxContainer.new()
	tint_row.add_child(_make_section_label("Tint:", Color.WHITE))
	_asset_tint_btn = ColorPickerButton.new(); _asset_tint_btn.color = Color.WHITE; _asset_tint_btn.custom_minimum_size = Vector2(82, 26)
	_asset_tint_btn.color_changed.connect(func(_c: Color) -> void: _refresh_asset_preview())
	tint_row.add_child(_asset_tint_btn)
	_asset_pixel_filter_chk = CheckBox.new(); _asset_pixel_filter_chk.text = "Low-Poly Pixel Filter"; _asset_pixel_filter_chk.button_pressed = true
	_asset_pixel_filter_chk.toggled.connect(func(_on: bool) -> void: _refresh_asset_preview())
	tint_row.add_child(_asset_pixel_filter_chk)
	form.add_child(tint_row)

	_asset_model_edit = _make_upload_row(form, "Model (.obj / .glb / .gltf)", ObjectRegistry.OBJECTS_DIR, PackedStringArray(["*.obj, *.glb, *.gltf ; 3D Models"]))
	_asset_model_edit.text_submitted.connect(func(_t: String) -> void: _refresh_asset_preview())

	_asset_albedo_edit = _make_upload_row(form, "Albedo Texture (.png / .jpg)", CustomAssetManager.MATERIALS_DIR, PackedStringArray(["*.png, *.jpg, *.webp ; Textures"]))
	_asset_albedo_edit.text_submitted.connect(func(_t: String) -> void: _refresh_asset_preview())

	_asset_normal_edit = _make_upload_row(form, "Normal Map (.png / .jpg)", CustomAssetManager.MATERIALS_DIR, PackedStringArray(["*.png, *.jpg, *.webp ; Normal Maps"]))
	_asset_normal_edit.text_submitted.connect(func(_t: String) -> void: _refresh_asset_preview())

	var ngen_row := HBoxContainer.new()
	_asset_norm_str_spin = _make_dim_spin("Norm Str:", 2.6, 0.3, 8.0, 0.2)
	var b_gen_norm := _make_studio_button("Gen Normal")
	b_gen_norm.add_theme_color_override("font_color", Color(0.55, 0.72, 1.0))
	b_gen_norm.pressed.connect(_generate_normal_from_form)
	ngen_row.add_child(_asset_norm_str_spin); ngen_row.add_child(b_gen_norm)
	form.add_child(ngen_row)

	_asset_rough_edit = _make_upload_row(form, "Roughness Map (.png / .jpg)", CustomAssetManager.MATERIALS_DIR, PackedStringArray(["*.png, *.jpg, *.webp ; Roughness Maps"]))
	_asset_rough_edit.text_submitted.connect(func(_t: String) -> void: _refresh_asset_preview())

	var rgen_row := HBoxContainer.new()
	_asset_rough_con_spin = _make_dim_spin("Contrast:", 1.4, 0.2, 4.0, 0.1)
	_asset_rough_inv_chk = CheckBox.new(); _asset_rough_inv_chk.text = "Inv"
	var b_gen_rough := _make_studio_button("Gen Roughness")
	b_gen_rough.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	b_gen_rough.pressed.connect(_generate_roughness_from_form)
	rgen_row.add_child(_asset_rough_con_spin); rgen_row.add_child(_asset_rough_inv_chk); rgen_row.add_child(b_gen_rough)
	form.add_child(rgen_row)

	var opt_row := HBoxContainer.new()
	_asset_destruct_chk = CheckBox.new(); _asset_destruct_chk.text = "Destructible"
	_asset_seat_chk = CheckBox.new(); _asset_seat_chk.text = "Interactable Seat"
	opt_row.add_child(_asset_destruct_chk); opt_row.add_child(_asset_seat_chk)
	form.add_child(opt_row)

	var f_btns := HBoxContainer.new()
	var b_new := _make_studio_button("+ NEW"); b_new.pressed.connect(_begin_new_asset_form)
	_asset_save_btn = _make_studio_button("+ ADD ASSET"); _asset_save_btn.pressed.connect(_save_asset_form)
	var b_del := _make_studio_button("DELETE"); b_del.pressed.connect(func() -> void:
		if CustomAssetManager.delete_entry(_asset_cat, _asset_id_edit.text.strip_edges()):
			_refresh_asset_modal_list(); _begin_new_asset_form(); _refresh_material_palette(); _refresh_freeroam_palette(); _rebuild_preview()
	)
	var b_cls := _make_studio_button("CLOSE"); b_cls.pressed.connect(_close_asset_manager)
	f_btns.add_child(b_new); f_btns.add_child(_asset_save_btn); f_btns.add_child(b_del); f_btns.add_child(b_cls)
	form.add_child(f_btns)

	# Right Column: Live 3D / 2D Preview + Aseprite Launcher
	var prev_col := VBoxContainer.new()
	prev_col.custom_minimum_size = Vector2(280, 0)
	prev_col.add_theme_constant_override("separation", 6)
	split.add_child(prev_col)
	prev_col.add_child(_make_section_label("LIVE PREVIEW", Color(1.0, 0.78, 0.30)))

	var ptab_row := HBoxContainer.new()
	_asset_prev_tab_btns.clear()
	for pt in [["3D", "3d"], ["Albedo", "albedo"], ["Normal", "normal"], ["Rough", "rough"]]:
		var pk: String = str(pt[1])
		var pb := _make_studio_button(str(pt[0]), true)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.button_pressed = (pk == _asset_prev_mode)
		pb.pressed.connect(func() -> void: _set_asset_preview_mode(pk))
		_asset_prev_tab_btns[pk] = pb
		ptab_row.add_child(pb)
	prev_col.add_child(ptab_row)

	var prev_frame := PanelContainer.new()
	prev_frame.custom_minimum_size = Vector2(276, 276)
	prev_frame.add_theme_stylebox_override("panel", _style_card)
	prev_col.add_child(prev_frame)

	_asset_prev_vp_box = SubViewportContainer.new()
	_asset_prev_vp_box.stretch = true
	_asset_prev_vp_box.custom_minimum_size = Vector2(264, 264)
	_asset_prev_vp = SubViewport.new()
	_asset_prev_vp.own_world_3d = true
	_asset_prev_vp.transparent_bg = false
	_asset_prev_vp.size = Vector2i(264, 264)
	_asset_prev_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	var pv_env := WorldEnvironment.new()
	var pv_e := Environment.new()
	pv_e.background_mode = Environment.BG_COLOR
	pv_e.background_color = Color(0.06, 0.08, 0.12)
	pv_e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	pv_e.ambient_light_color = Color(0.55, 0.62, 0.75)
	pv_e.ambient_light_energy = 0.85
	pv_env.environment = pv_e
	_asset_prev_vp.add_child(pv_env)
	var pv_cam := Camera3D.new()
	pv_cam.position = Vector3(0.0, 0.95, 2.55)
	pv_cam.look_at_from_position(Vector3(0.0, 0.95, 2.55), Vector3.ZERO, Vector3.UP)
	_asset_prev_vp.add_child(pv_cam)
	var pv_key := DirectionalLight3D.new()
	pv_key.rotation_degrees = Vector3(-38.0, 32.0, 0.0)
	pv_key.light_energy = 1.45
	_asset_prev_vp.add_child(pv_key)
	var pv_rim := DirectionalLight3D.new()
	pv_rim.rotation_degrees = Vector3(-18.0, -140.0, 0.0)
	pv_rim.light_color = Color(0.28, 0.88, 1.0)
	pv_rim.light_energy = 0.85
	_asset_prev_vp.add_child(pv_rim)
	_asset_prev_pivot = Node3D.new()
	_asset_prev_mesh_inst = MeshInstance3D.new()
	_asset_prev_pivot.add_child(_asset_prev_mesh_inst)
	_asset_prev_vp.add_child(_asset_prev_pivot)
	_asset_prev_vp_box.add_child(_asset_prev_vp)
	prev_frame.add_child(_asset_prev_vp_box)

	_asset_prev_tex_rect = TextureRect.new()
	_asset_prev_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_asset_prev_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_asset_prev_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_asset_prev_tex_rect.custom_minimum_size = Vector2(264, 264)
	_asset_prev_tex_rect.visible = false
	prev_frame.add_child(_asset_prev_tex_rect)

	_asset_prev_info_lbl = Label.new()
	_asset_prev_info_lbl.text = "Ready — Select a file or click Open in Aseprite"
	_asset_prev_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_asset_prev_info_lbl.add_theme_font_size_override("font_size", 11)
	_asset_prev_info_lbl.add_theme_color_override("font_color", Color(0.75, 0.86, 0.96))
	prev_col.add_child(_asset_prev_info_lbl)

	var ase_row := HBoxContainer.new()
	var b_ase := _make_studio_button("Open in Aseprite")
	b_ase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_ase.add_theme_color_override("font_color", Color(1.0, 0.55, 0.85))
	b_ase.pressed.connect(_open_asset_in_aseprite)
	var b_rel := _make_studio_button("Reload")
	b_rel.pressed.connect(func() -> void:
		CustomAssetManager.clear_all_caches()
		_refresh_asset_preview()
		_show_toast("Reloaded textures from disk")
	)
	ase_row.add_child(b_ase); ase_row.add_child(b_rel)
	prev_col.add_child(ase_row)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.file_selected.connect(func(path: String) -> void:
		var dest_dir: String = _file_dialog_dir
		if _file_dialog_target == _asset_albedo_edit or _file_dialog_target == _asset_normal_edit or _file_dialog_target == _asset_rough_edit:
			dest_dir = CustomAssetManager.MATERIALS_DIR if _asset_cat == "materials" else ObjectRegistry.OBJECTS_DIR
		var saved_fn: String = CustomAssetManager.import_external_file(path, dest_dir)
		if saved_fn != "" and _file_dialog_target != null:
			_file_dialog_target.text = saved_fn
			if _asset_id_edit != null and _asset_id_edit.text.strip_edges() == "":
				var base_id: String = saved_fn.get_basename().strip_edges().to_lower().replace(" ", "_")
				_asset_id_edit.text = base_id
				if _asset_label_edit != null and _asset_label_edit.text.strip_edges() == "":
					_asset_label_edit.text = saved_fn.get_basename().replace("_", " ").to_upper()
			_refresh_asset_preview()
			_show_toast("Uploaded & Previewing %s" % saved_fn)
	)
	_ui_layer.add_child(_file_dialog)


func _set_asset_preview_mode(mode_k: String) -> void:
	_asset_prev_mode = mode_k
	for k in _asset_prev_tab_btns.keys():
		var b := _asset_prev_tab_btns[k] as Button
		if b != null:
			b.set_pressed_no_signal(str(k) == mode_k)
	_refresh_asset_preview()


func _get_asset_tex_dir() -> String:
	return CustomAssetManager.MATERIALS_DIR if _asset_cat == "materials" else ObjectRegistry.OBJECTS_DIR


func _generate_normal_from_form() -> String:
	var alb: String = _asset_albedo_edit.text.strip_edges() if _asset_albedo_edit != null else ""
	if alb == "":
		_show_toast("Select or create an Albedo texture first!")
		return ""
	var str_v: float = _asset_norm_str_spin.value if _asset_norm_str_spin != null else 2.6
	var out_fn: String = CustomAssetManager.generate_normal_map(alb, _get_asset_tex_dir(), str_v, false)
	if out_fn != "":
		_asset_normal_edit.text = out_fn
		_set_asset_preview_mode("normal")
		_show_toast("Generated Normal Map: %s" % out_fn)
	else:
		_show_toast("Failed to generate Normal Map from '%s'" % alb)
	return out_fn


func _generate_roughness_from_form() -> String:
	var alb: String = _asset_albedo_edit.text.strip_edges() if _asset_albedo_edit != null else ""
	if alb == "":
		_show_toast("Select or create an Albedo texture first!")
		return ""
	var con_v: float = _asset_rough_con_spin.value if _asset_rough_con_spin != null else 1.4
	var inv_v: bool = _asset_rough_inv_chk.button_pressed if _asset_rough_inv_chk != null else false
	var out_fn: String = CustomAssetManager.generate_roughness_map(alb, _get_asset_tex_dir(), con_v, 0.55, inv_v)
	if out_fn != "":
		_asset_rough_edit.text = out_fn
		_set_asset_preview_mode("rough")
		_show_toast("Generated Roughness Map: %s" % out_fn)
	else:
		_show_toast("Failed to generate Roughness Map from '%s'" % alb)
	return out_fn


func _open_asset_in_aseprite() -> Dictionary:
	var target_fn: String = ""
	if _asset_prev_mode == "normal" and _asset_normal_edit != null:
		target_fn = _asset_normal_edit.text.strip_edges()
	elif _asset_prev_mode == "rough" and _asset_rough_edit != null:
		target_fn = _asset_rough_edit.text.strip_edges()
	elif _asset_albedo_edit != null:
		target_fn = _asset_albedo_edit.text.strip_edges()
	var fallback_name: String = _asset_id_edit.text.strip_edges() if _asset_id_edit != null else ""
	var res: Dictionary = CustomAssetManager.open_in_aseprite(target_fn, _get_asset_tex_dir(), fallback_name)
	if bool(res.get("ok", false)):
		var fn: String = str(res.get("file", ""))
		if target_fn == "" and fn != "" and _asset_albedo_edit != null:
			_asset_albedo_edit.text = fn
			_refresh_asset_preview()
		_show_toast("Opened %s in %s — hit Reload after saving!" % [fn, "Aseprite" if str(res.get("method", "")) == "aseprite" else "Default Editor"])
	else:
		_show_toast("Could not open texture in Aseprite")
	return res


func _refresh_asset_preview() -> void:
	if _asset_prev_vp_box == null or _asset_prev_tex_rect == null or _asset_prev_mesh_inst == null:
		return
	var alb_fn: String = _asset_albedo_edit.text.strip_edges() if _asset_albedo_edit != null else ""
	var nrm_fn: String = _asset_normal_edit.text.strip_edges() if _asset_normal_edit != null else ""
	var rgh_fn: String = _asset_rough_edit.text.strip_edges() if _asset_rough_edit != null else ""
	var mdl_fn: String = _asset_model_edit.text.strip_edges() if _asset_model_edit != null else ""
	var pix_flt: bool = _asset_pixel_filter_chk.button_pressed if _asset_pixel_filter_chk != null else true
	var tint_c: Color = _asset_tint_btn.color if _asset_tint_btn != null else Color.WHITE

	var show_3d: bool = (_asset_prev_mode == "3d")
	_asset_prev_vp_box.visible = show_3d
	_asset_prev_tex_rect.visible = not show_3d

	if show_3d:
		var m: Mesh = null
		if mdl_fn != "":
			m = ObjectRegistry.load_model_mesh(mdl_fn)
		if m == null:
			var bm := BoxMesh.new()
			bm.size = Vector3(1.25, 1.25, 1.25)
			m = bm
		_asset_prev_mesh_inst.mesh = m
		var aabb: AABB = m.get_aabb()
		var max_dim: float = maxf(0.05, maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z)))
		var fit_s: float = 1.45 / max_dim
		_asset_prev_mesh_inst.scale = Vector3(fit_s, fit_s, fit_s)
		_asset_prev_mesh_inst.position = -aabb.get_center() * fit_s

		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = tint_c
		pmat.roughness = 0.55
		pmat.metallic = 0.12
		if pix_flt:
			pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		if alb_fn != "":
			var at: Texture2D = CustomAssetManager._load_tex_smart(alb_fn)
			if at != null:
				pmat.albedo_texture = at
		if nrm_fn != "":
			var nt: Texture2D = CustomAssetManager._load_tex_smart(nrm_fn)
			if nt != null:
				pmat.normal_enabled = true
				pmat.normal_texture = nt
				pmat.normal_scale = 1.2
		if rgh_fn != "":
			var rt: Texture2D = CustomAssetManager._load_tex_smart(rgh_fn)
			if rt != null:
				pmat.roughness_texture = rt
				pmat.roughness = 1.0
		_asset_prev_mesh_inst.material_override = pmat
		if _asset_prev_info_lbl != null:
			_asset_prev_info_lbl.text = "3D Preview | Model: %s | Albedo: %s | Norm: %s | Rough: %s" % [
				mdl_fn if mdl_fn != "" else "(Cube)",
				alb_fn if alb_fn != "" else "-",
				nrm_fn if nrm_fn != "" else "-",
				rgh_fn if rgh_fn != "" else "-",
			]
	else:
		var fn_pick: String = alb_fn if _asset_prev_mode == "albedo" else (nrm_fn if _asset_prev_mode == "normal" else rgh_fn)
		var tex_p: Texture2D = CustomAssetManager._load_tex_smart(fn_pick) if fn_pick != "" else null
		_asset_prev_tex_rect.texture = tex_p
		_asset_prev_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pix_flt else CanvasItem.TEXTURE_FILTER_LINEAR
		if _asset_prev_info_lbl != null:
			if tex_p != null:
				_asset_prev_info_lbl.text = "%s Map: %s (%dx%d)" % [_asset_prev_mode.to_upper(), fn_pick, tex_p.get_width(), tex_p.get_height()]
			else:
				_asset_prev_info_lbl.text = "No %s map yet — Browse, Generate, or Open in Aseprite" % _asset_prev_mode.to_upper()


func _make_dim_spin(pref: String, val: float, mn: float, mx: float, step_v: float) -> SpinBox:
	var sp := SpinBox.new()
	sp.prefix = pref; sp.min_value = mn; sp.max_value = mx; sp.step = step_v; sp.value = val
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var le: LineEdit = sp.get_line_edit()
	if le != null:
		le.text_submitted.connect(func(_txt: String) -> void: _release_ui_focus())
	return sp


func _make_upload_row(parent: VBoxContainer, ph: String, target_dir: String, filters: PackedStringArray) -> LineEdit:
	var row := HBoxContainer.new()
	var le := LineEdit.new(); le.placeholder_text = ph; le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var btn := _make_studio_button("Browse...")
	btn.pressed.connect(func() -> void: _open_upload_dialog(le, target_dir, filters))
	row.add_child(le); row.add_child(btn)
	parent.add_child(row)
	return le


func _refresh_material_palette() -> void:
	if _mat_list_box == null:
		return
	for c in _mat_list_box.get_children():
		c.queue_free()
	_mat_btns.clear()
	for md in CustomAssetManager.get_materials():
		var mid: String = str(md.get("id", ""))
		var row := HBoxContainer.new()
		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(18, 18)
		sw.color = ObjectRegistry.parse_color(md.get("tint", [0.5, 0.5, 0.5]), Color(0.5, 0.5, 0.5))
		var b := _make_studio_button(str(md.get("label", mid)), true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.button_pressed = (mid == selected_mat_id)
		b.pressed.connect(func() -> void:
			selected_mat_id = mid
			_select_architect_tool(ArchitectTool.PAINT_MATERIAL, "Paint: %s" % str(md.get("label", mid)))
			for mk in _mat_btns.keys():
				(_mat_btns[mk] as Button).button_pressed = (str(mk) == mid)
		)
		_mat_btns[mid] = b
		row.add_child(sw); row.add_child(b)
		_mat_list_box.add_child(row)


func _refresh_freeroam_palette() -> void:
	if _free_items_box == null:
		return
	for c in _free_items_box.get_children():
		c.queue_free()
	_free_item_btns.clear()
	var items: Array[Array] = []
	match freeroam_category:
		"lights":
			items = [
				["Club Point Light", "light", ""],
				["Neon Strip Bar", "neon_strip", ""],
				["Volumetric Light Ray", "light_ray", ""],
				["Club Smoke Emitter", "smoke", ""],
			]
		"furniture":
			for fd in ObjectRegistry.get_furniture():
				items.append([str(fd.get("label", fd["id"])), "furniture", str(fd["id"])])
		"throwables":
			for td in ObjectRegistry.get_throwables():
				items.append([str(td.get("label", td["id"])), "throwable", str(td["id"])])
		"props":
			for pd in CustomAssetManager.get_props():
				items.append([str(pd.get("label", pd["id"])), "prop", str(pd["id"])])
		"spawns":
			items = [
				["Player Spawn", "spawn_player", ""],
				["Enemy Spawn Zone", "spawn_enemy", ""],
				["Dancer Zone", "spawn_civilian", ""],
				["Alarm Console", "alarm", ""],
				["Exit Elevator", "elevator", ""],
				["ATM Kiosk", "atm", ""],
				["Medkit Pickup", "medkit", ""],
				["Armor Pickup", "armor", ""],
			]
	for it in items:
		var pk: String = str(it[1])
		var aid: String = str(it[2])
		var key_i: String = "%s:%s" % [pk, aid]
		var b := _make_studio_button(str(it[0]), true)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.button_pressed = (freeroam_place_kind == pk and freeroam_asset_id == aid)
		b.pressed.connect(func() -> void:
			freeroam_place_kind = pk
			freeroam_asset_id = aid
			for bk in _free_item_btns.keys():
				(_free_item_btns[bk] as Button).button_pressed = (str(bk) == key_i)
			_show_toast("Click in 3D to place %s (Esc to Select)" % str(it[0]))
		)
		_free_item_btns[key_i] = b
		_free_items_box.add_child(b)


# ─── Live Interactive Inspector ───────────────────────────────────────────────

func _refresh_inspector() -> void:
	if _inspector_box == null:
		return
	_rebuilding_inspector = true
	for c in _inspector_box.get_children():
		c.queue_free()

	if editor_mode == EditorMode.ARCHITECT and not selected_faces.is_empty():
		var card := PanelContainer.new(); card.add_theme_stylebox_override("panel", _style_card)
		_inspector_box.add_child(card)
		var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 5); card.add_child(vb)
		vb.add_child(_make_section_label("%d SURFACE FACE(S)" % selected_faces.size()))
		var b_pull := _make_studio_button("PULL OUTWARD / EXPAND (E)")
		b_pull.pressed.connect(func() -> void: apply_extrude(true))
		var b_push := _make_studio_button("PUSH INWARD / EXTRUDE (Q)")
		b_push.pressed.connect(func() -> void: apply_extrude(false))
		var b_mpull := _make_studio_button("DETAIL PULL +1/16 (Shift+E)")
		b_mpull.pressed.connect(func() -> void: apply_extrude(true, true, true))
		var b_mpush := _make_studio_button("DETAIL PUSH -1/16 (Shift+Q)")
		b_mpush.pressed.connect(func() -> void: apply_extrude(false, true, true))
		var b_paint := _make_studio_button("PAINT MATERIAL (%s)" % selected_mat_id)
		b_paint.pressed.connect(func() -> void:
			_push_undo()
			CustomLevelData.paint_faces(current_data, selected_faces, selected_mat_id)
			_rebuild_preview()
		)
		vb.add_child(b_pull); vb.add_child(b_push); vb.add_child(b_mpull); vb.add_child(b_mpush); vb.add_child(b_paint)
		var ramp_opts: Array[Dictionary] = CustomLevelData.detect_floor_height_neighbors(current_data, selected_faces)
		var has_ramp: bool = false
		for sf in selected_faces:
			if not CustomLevelData.get_face_ramp(current_data, sf["cell"] as Vector3i, sf["normal"] as Vector3i).is_empty():
				has_ramp = true
				break
		if not ramp_opts.is_empty():
			vb.add_child(_make_section_label("HEIGHT DIFFERENCE — RAMP", Color(1.0, 0.85, 0.35)))
			for ropt in ramp_opts:
				var r_dir: Vector3i = ropt["dir"] as Vector3i
				var r_lo: float = float(ropt["low_y"])
				var r_hi: float = float(ropt["high_y"])
				var b_ramp := _make_studio_button("TURN INTO RAMP (%s)" % str(ropt["label"]))
				b_ramp.pressed.connect(func() -> void: convert_selected_faces_to_ramp(r_dir, r_lo, r_hi))
				vb.add_child(b_ramp)
		if has_ramp:
			var b_flat := _make_studio_button("FLATTEN RAMP (BACK TO BLOCK)")
			b_flat.pressed.connect(flatten_selected_ramps)
			vb.add_child(b_flat)
		if selected_faces.size() == 1 and (selected_faces[0]["normal"] as Vector3i).y == 0:
			var b_door := _make_studio_button("PLACE DOOR HERE")
			b_door.pressed.connect(func() -> void:
				place_door_on_face(selected_faces[0]["cell"] as Vector3i, selected_faces[0]["normal"] as Vector3i)
			)
			vb.add_child(b_door)
		_rebuilding_inspector = false
		return

	var sel_entries: Array[Dictionary] = get_selected_entries()
	if sel_entries.size() >= 2:
		_build_multi_inspector(sel_entries)
		_rebuilding_inspector = false
		return

	var rec: Dictionary = _find_selected_record()
	if rec.is_empty():
		var idle_l := Label.new()
		idle_l.text = "Click a wall/floor face (2x click = full wall), or click any Door, Wall, Stairs, Light or Prop (Shift+Click to multi-select) to Move / Rotate / Resize it."
		idle_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		idle_l.add_theme_font_size_override("font_size", 11)
		_inspector_box.add_child(idle_l)
		_rebuilding_inspector = false
		return

	var hdr_card := PanelContainer.new(); hdr_card.add_theme_stylebox_override("panel", _style_card)
	_inspector_box.add_child(hdr_card)
	var hvb := VBoxContainer.new(); hdr_card.add_child(hvb)
	hvb.add_child(_make_section_label("%s: %s" % [selected_entity_kind.to_upper(), str(rec.get("kind", selected_entity_id))]))

	if selected_entity_kind == "door":
		var b_cfg := _make_studio_button("CONFIGURE DOOR & ROOM...")
		b_cfg.pressed.connect(func() -> void: open_door_modal(selected_entity_id))
		hvb.add_child(b_cfg)
		var b_del_d := _make_studio_button("DELETE DOOR")
		b_del_d.pressed.connect(delete_selected_entity)
		hvb.add_child(b_del_d)
		_rebuilding_inspector = false
		return

	# Position X/Y/Z SpinBoxes
	var pos: Vector3 = CustomLevelData.arr_to_vec3(rec.get("pos", [0, 0, 0]))
	hvb.add_child(_make_section_label("POSITION (M)", Color.WHITE))
	var px_sp := _make_dim_spin("X:", pos.x, -120, 120, 0.25)
	var py_sp := _make_dim_spin("Y:", pos.y, -32, 80, 0.25)
	var pz_sp := _make_dim_spin("Z:", pos.z, -120, 120, 0.25)
	var p_row := HBoxContainer.new(); p_row.add_child(px_sp); p_row.add_child(py_sp); p_row.add_child(pz_sp)
	hvb.add_child(p_row)
	var on_pos_changed := func(_v: float) -> void:
		if _rebuilding_inspector: return
		_push_undo()
		rec["pos"] = [px_sp.value, py_sp.value, pz_sp.value]
		_sync_live_node_from_record(rec)
		if selected_entity_kind == "stamp":
			_rebuild_preview()
		else:
			_refresh_selection_visuals()
	px_sp.value_changed.connect(on_pos_changed); py_sp.value_changed.connect(on_pos_changed); pz_sp.value_changed.connect(on_pos_changed)

	# Rotation Yaw SpinBox + Fast -90 / +90 / +180 Buttons
	var yaw_sp := _make_dim_spin("Yaw°:", float(rec.get("yaw_deg", 0.0)), -360, 360, 15.0)
	yaw_sp.value_changed.connect(func(v: float) -> void:
		if _rebuilding_inspector: return
		_push_undo()
		rec["yaw_deg"] = wrapf(v, 0.0, 360.0)
		_sync_live_node_from_record(rec)
		if selected_entity_kind == "stamp":
			_rebuild_preview()
		else:
			_refresh_selection_visuals()
	)
	hvb.add_child(yaw_sp)
	var qrot_row := HBoxContainer.new()
	qrot_row.add_theme_constant_override("separation", 4)
	for qd in [[-90.0, "-90°"], [90.0, "+90°"], [180.0, "+180°"]]:
		var delta_deg: float = float(qd[0])
		var qb := _make_studio_button(str(qd[1]))
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.pressed.connect(func() -> void:
			rotate_selected_entity(delta_deg)
		)
		qrot_row.add_child(qb)
	hvb.add_child(qrot_row)

	# Resizable Dimensions (W / H / D for Stamps; X/Y/Z scale for Props/Furniture)
	if selected_entity_kind == "stamp":
		var sz: Vector3 = _get_stamp_size(rec)
		hvb.add_child(_make_section_label("SIZE (W / H / D METERS)", Color(1.0, 0.85, 0.35)))
		var sx := _make_dim_spin("W:", sz.x, 0.25, 48.0, 0.25)
		var sy := _make_dim_spin("H:", sz.y, 0.25, 64.0, 0.25)
		var sz_b := _make_dim_spin("D:", sz.z, 0.25, 48.0, 0.25)
		var srow := HBoxContainer.new(); srow.add_child(sx); srow.add_child(sy); srow.add_child(sz_b)
		hvb.add_child(srow)
		var on_sz := func(_v: float) -> void:
			if _rebuilding_inspector: return
			_push_undo()
			if str(rec.get("kind", "")) == "pillar" and not is_equal_approx(sy.value, sz.y):
				rec["auto_ceiling"] = false
			rec["size"] = [sx.value, sy.value, sz_b.value]
			_rebuild_preview()
		sx.value_changed.connect(on_sz); sy.value_changed.connect(on_sz); sz_b.value_changed.connect(on_sz)
		if str(rec.get("kind", "")) == "pillar":
			var auto_cb := CheckBox.new()
			auto_cb.text = "Auto-Reach Ceiling / Blocker"
			auto_cb.button_pressed = bool(rec.get("auto_ceiling", true))
			auto_cb.toggled.connect(func(on: bool) -> void:
				if _rebuilding_inspector: return
				_push_undo()
				rec["auto_ceiling"] = on
				_rebuild_preview()
				_refresh_inspector()
			)
			hvb.add_child(auto_cb)
		if str(rec.get("kind", "")) in ["stage_riser", "low_cover", "wall_block"]:
			var ramp_cb := CheckBox.new()
			ramp_cb.text = "Turn Into Ramp"
			ramp_cb.button_pressed = bool(rec.get("is_ramp", false))
			ramp_cb.toggled.connect(func(on: bool) -> void:
				if _rebuilding_inspector: return
				_push_undo()
				rec["is_ramp"] = on
				_rebuild_preview()
			)
			hvb.add_child(ramp_cb)

		var mat_opt := OptionButton.new()
		var mats: Array[Dictionary] = CustomAssetManager.get_materials()
		var cur_m: String = str(rec.get("mat_id", "dev_cover"))
		var sel_m: int = 0
		for mi in range(mats.size()):
			mat_opt.add_item(str(mats[mi].get("label", mats[mi]["id"])), mi)
			mat_opt.set_item_metadata(mi, str(mats[mi]["id"]))
			if str(mats[mi]["id"]) == cur_m:
				sel_m = mi
		mat_opt.selected = sel_m
		mat_opt.item_selected.connect(func(idx: int) -> void:
			_push_undo()
			rec["mat_id"] = str(mat_opt.get_item_metadata(idx))
			_rebuild_preview()
		)
		hvb.add_child(mat_opt)
	else:
		var ek: String = str(rec.get("kind", ""))
		if ek in ["furniture", "throwable", "prop", "neon_strip", "light_ray", "smoke"]:
			var sc0: float = float(rec.get("scale", 1.0))
			var scv: Vector3 = CustomLevelData.arr_to_vec3(rec.get("scale_vec", [sc0, sc0, sc0]), Vector3(sc0, sc0, sc0))
			hvb.add_child(_make_section_label("SCALE (X / Y / Z)", Color(1.0, 0.85, 0.35)))
			var scx := _make_dim_spin("X:", scv.x, 0.2, 5.0, 0.1)
			var scy := _make_dim_spin("Y:", scv.y, 0.2, 5.0, 0.1)
			var scz := _make_dim_spin("Z:", scv.z, 0.2, 5.0, 0.1)
			var scrow := HBoxContainer.new(); scrow.add_child(scx); scrow.add_child(scy); scrow.add_child(scz)
			hvb.add_child(scrow)
			var on_sc := func(_v: float) -> void:
				if _rebuilding_inspector: return
				_push_undo()
				rec["scale_vec"] = [scx.value, scy.value, scz.value]
				rec["scale"] = (scx.value + scy.value + scz.value) / 3.0
				_sync_live_node_from_record(rec)
			scx.value_changed.connect(on_sc); scy.value_changed.connect(on_sc); scz.value_changed.connect(on_sc)

		if ek in ["light", "neon_strip", "light_ray", "smoke"]:
			var cp := ColorPickerButton.new()
			cp.color = ObjectRegistry.parse_color(rec.get("color", [0.22, 0.88, 1.0]), Color.CYAN)
			cp.custom_minimum_size = Vector2(0, 28)
			cp.color_changed.connect(func(col: Color) -> void:
				_push_undo()
				rec["color"] = [col.r, col.g, col.b]
				_sync_live_node_from_record(rec)
				if ek != "light":
					_rebuild_preview()
			)
			hvb.add_child(cp)
			if ek in ["light", "neon_strip"]:
				var def_en: float = 3.4 if ek == "neon_strip" else 2.8
				var def_rg: float = 9.5 if ek == "neon_strip" else 16.0
				var en_sp := _make_dim_spin("Energy:", float(rec.get("energy", def_en)), 0.2, 16.0, 0.2)
				var rg_sp := _make_dim_spin("Range:", float(rec.get("range", def_rg)), 2.0, 48.0, 0.5)
				var sh_chk := CheckBox.new()
				sh_chk.text = "Cast Shadows (No Bleed)"
				sh_chk.button_pressed = bool(rec.get("cast_shadows", true))
				en_sp.value_changed.connect(func(v: float) -> void:
					if _rebuilding_inspector: return
					_push_undo(); rec["energy"] = v; _sync_live_node_from_record(rec)
				)
				rg_sp.value_changed.connect(func(v: float) -> void:
					if _rebuilding_inspector: return
					_push_undo(); rec["range"] = v; _sync_live_node_from_record(rec)
				)
				sh_chk.toggled.connect(func(on: bool) -> void:
					if _rebuilding_inspector: return
					_push_undo(); rec["cast_shadows"] = on; _sync_live_node_from_record(rec)
				)
				hvb.add_child(en_sp); hvb.add_child(rg_sp); hvb.add_child(sh_chk)

		if ek == "spawn_enemy":
			var a_opt := OptionButton.new()
			for ak in ["auto", "rifle", "smg", "shotgun", "sniper", "melee"]:
				a_opt.add_item("Archetype: " + ak.to_upper())
				a_opt.set_item_metadata(a_opt.item_count - 1, ak)
				if ak == str(rec.get("archetype", "auto")):
					a_opt.selected = a_opt.item_count - 1
			a_opt.item_selected.connect(func(idx: int) -> void:
				_push_undo()
				rec["archetype"] = str(a_opt.get_item_metadata(idx))
			)
			hvb.add_child(a_opt)
			var r_opt := OptionButton.new()
			var max_r: int = clampi(int(current_data.get("rounds_count", 1)), 1, 10)
			var cur_r: int = maxi(0, int(rec.get("round", 0)))
			r_opt.add_item("Round: ALL ROUNDS", 0)
			r_opt.set_item_metadata(0, 0)
			for ri in range(1, max_r + 1):
				r_opt.add_item("Round: WAVE %d ONLY" % ri, ri)
				r_opt.set_item_metadata(ri, ri)
			r_opt.selected = cur_r if cur_r <= max_r else 0
			r_opt.item_selected.connect(func(idx: int) -> void:
				_push_undo()
				rec["round"] = int(r_opt.get_item_metadata(idx))
				_rebuild_preview()
			)
			hvb.add_child(r_opt)

	var act_row := HBoxContainer.new()
	if selected_entity_kind == "stamp":
		var b_snap := _make_studio_button("Snap Cell"); b_snap.pressed.connect(snap_selected_to_cell)
		act_row.add_child(b_snap)
	var b_drop := _make_studio_button("Drop Floor"); b_drop.pressed.connect(drop_selected_to_floor)
	var b_dup := _make_studio_button("Duplicate"); b_dup.pressed.connect(duplicate_selected_entity)
	var b_del := _make_studio_button("Delete"); b_del.pressed.connect(delete_selected_entity)
	act_row.add_child(b_drop); act_row.add_child(b_dup); act_row.add_child(b_del)
	hvb.add_child(act_row)
	_rebuilding_inspector = false


func _build_multi_inspector(entries: Array[Dictionary]) -> void:
	var stamps: Array[Dictionary] = []
	var scalables: Array[Dictionary] = []
	var lights_fx: Array[Dictionary] = []
	var pure_lights: Array[Dictionary] = []
	var enemies: Array[Dictionary] = []
	var movables: Array[Dictionary] = []
	var door_cnt: int = 0
	var ent_cnt: int = 0

	for e in entries:
		var k: String = str(e.get("kind", ""))
		var r: Dictionary = e.get("rec", {}) as Dictionary
		if k == "door":
			door_cnt += 1
			continue
		movables.append(e)
		if k == "stamp":
			stamps.append(e)
		elif k == "entity":
			ent_cnt += 1
			var ek: String = str(r.get("kind", ""))
			if ek in ["furniture", "throwable", "prop", "neon_strip", "light_ray", "smoke"]:
				scalables.append(e)
			if ek in ["light", "neon_strip", "light_ray", "smoke"]:
				lights_fx.append(e)
			if ek in ["light", "neon_strip"]:
				pure_lights.append(e)
			if ek == "spawn_enemy":
				enemies.append(e)

	var card := PanelContainer.new(); card.add_theme_stylebox_override("panel", _style_card)
	_inspector_box.add_child(card)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 5); card.add_child(vb)

	var hdr_r := HBoxContainer.new()
	var title_l := _make_section_label("MULTI-SELECT (%d ITEMS)" % entries.size())
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_clr := _make_studio_button("Clear")
	b_clr.pressed.connect(func() -> void:
		clear_selection()
		_refresh_selection_visuals()
		_refresh_inspector()
	)
	hdr_r.add_child(title_l); hdr_r.add_child(b_clr)
	vb.add_child(hdr_r)

	var breakdown := Label.new()
	breakdown.text = "%d Stamps  |  %d Entities  |  %d Doors" % [stamps.size(), ent_cnt, door_cnt]
	breakdown.add_theme_font_size_override("font_size", 11)
	breakdown.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	vb.add_child(breakdown)

	if not movables.is_empty():
		var avg_p := Vector3.ZERO
		for m in movables:
			avg_p += CustomLevelData.arr_to_vec3((m["rec"] as Dictionary).get("pos", [0, 0, 0]))
		avg_p /= float(movables.size())
		var grp_state := {"last_pos": avg_p, "last_yaw": 0.0, "pushed": false}

		vb.add_child(_make_section_label("GROUP CENTER OFFSET (M)", Color.WHITE))
		var gx := _make_dim_spin("X:", snappedf(avg_p.x, 0.05), -120, 120, 0.25)
		var gy := _make_dim_spin("Y:", snappedf(avg_p.y, 0.05), -32, 80, 0.25)
		var gz := _make_dim_spin("Z:", snappedf(avg_p.z, 0.05), -120, 120, 0.25)
		var grow := HBoxContainer.new(); grow.add_child(gx); grow.add_child(gy); grow.add_child(gz)
		vb.add_child(grow)
		var on_grp_pos := func(_v: float) -> void:
			if _rebuilding_inspector: return
			var next_p := Vector3(gx.value, gy.value, gz.value)
			var d_pos: Vector3 = next_p - (grp_state["last_pos"] as Vector3)
			grp_state["last_pos"] = next_p
			if d_pos.length_squared() < 0.000001:
				return
			if not bool(grp_state["pushed"]):
				_push_undo()
				grp_state["pushed"] = true
			for m in movables:
				var r := m["rec"] as Dictionary
				var cp: Vector3 = CustomLevelData.arr_to_vec3(r.get("pos", [0, 0, 0]))
				r["pos"] = CustomLevelData.vec3_to_arr(cp + d_pos)
				_sync_live_node_for(str(m["kind"]), str(m["id"]), r)
			if not stamps.is_empty():
				_rebuild_preview()
			else:
				_refresh_selection_visuals()
		gx.value_changed.connect(on_grp_pos); gy.value_changed.connect(on_grp_pos); gz.value_changed.connect(on_grp_pos)

		var gyaw := _make_dim_spin("Orbit Yaw°:", 0.0, -360, 360, 15.0)
		gyaw.value_changed.connect(func(v: float) -> void:
			if _rebuilding_inspector: return
			var d_yaw: float = v - float(grp_state["last_yaw"])
			grp_state["last_yaw"] = v
			if absf(d_yaw) < 0.001:
				return
			if not bool(grp_state["pushed"]):
				_push_undo()
				grp_state["pushed"] = true
			var cent: Vector3 = _get_selection_centroid(movables)
			var rad: float = deg_to_rad(d_yaw)
			for m in movables:
				var r := m["rec"] as Dictionary
				r["yaw_deg"] = wrapf(float(r.get("yaw_deg", 0.0)) + d_yaw, 0.0, 360.0)
				var cp: Vector3 = CustomLevelData.arr_to_vec3(r.get("pos", [0, 0, 0]))
				var off := Vector3(cp.x - cent.x, 0.0, cp.z - cent.z).rotated(Vector3.UP, rad)
				r["pos"] = CustomLevelData.vec3_to_arr(Vector3(cent.x + off.x, cp.y, cent.z + off.z))
				_sync_live_node_for(str(m["kind"]), str(m["id"]), r)
			_rebuild_preview()
		)
		vb.add_child(gyaw)
		var mqrot_row := HBoxContainer.new()
		mqrot_row.add_theme_constant_override("separation", 4)
		for qd in [[-90.0, "-90°"], [90.0, "+90°"], [180.0, "+180°"]]:
			var delta_deg: float = float(qd[0])
			var qb := _make_studio_button(str(qd[1]))
			qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			qb.pressed.connect(func() -> void:
				rotate_selected_entity(delta_deg)
			)
			mqrot_row.add_child(qb)
		vb.add_child(mqrot_row)

	if not stamps.is_empty():
		var s0: Vector3 = _get_stamp_size(stamps[0]["rec"] as Dictionary)
		vb.add_child(_make_section_label("BATCH STAMP SIZE (%d)" % stamps.size(), Color(1.0, 0.85, 0.35)))
		var bx := _make_dim_spin("W:", s0.x, 0.25, 24.0, 0.25)
		var by := _make_dim_spin("H:", s0.y, 0.25, 16.0, 0.25)
		var bz := _make_dim_spin("D:", s0.z, 0.25, 24.0, 0.25)
		var brow := HBoxContainer.new(); brow.add_child(bx); brow.add_child(by); brow.add_child(bz)
		vb.add_child(brow)
		var on_bsz := func(_v: float) -> void:
			if _rebuilding_inspector: return
			_push_undo()
			for st_e in stamps:
				(st_e["rec"] as Dictionary)["size"] = [bx.value, by.value, bz.value]
			_rebuild_preview()
		bx.value_changed.connect(on_bsz); by.value_changed.connect(on_bsz); bz.value_changed.connect(on_bsz)

		var mat_opt := OptionButton.new()
		var mats: Array[Dictionary] = CustomAssetManager.get_materials()
		var cur_m: String = str((stamps[0]["rec"] as Dictionary).get("mat_id", "dev_cover"))
		var sel_m: int = 0
		for mi in range(mats.size()):
			mat_opt.add_item("Mat: " + str(mats[mi].get("label", mats[mi]["id"])), mi)
			mat_opt.set_item_metadata(mi, str(mats[mi]["id"]))
			if str(mats[mi]["id"]) == cur_m:
				sel_m = mi
		mat_opt.selected = sel_m
		mat_opt.item_selected.connect(func(idx: int) -> void:
			_push_undo()
			var mid: String = str(mat_opt.get_item_metadata(idx))
			for st_e in stamps:
				(st_e["rec"] as Dictionary)["mat_id"] = mid
			_rebuild_preview()
		)
		vb.add_child(mat_opt)

	if not scalables.is_empty():
		var r0 := scalables[0]["rec"] as Dictionary
		var sc0: float = float(r0.get("scale", 1.0))
		var scv0: Vector3 = CustomLevelData.arr_to_vec3(r0.get("scale_vec", [sc0, sc0, sc0]), Vector3(sc0, sc0, sc0))
		vb.add_child(_make_section_label("BATCH PROP SCALE (%d)" % scalables.size(), Color(1.0, 0.85, 0.35)))
		var bsx := _make_dim_spin("X:", scv0.x, 0.2, 5.0, 0.1)
		var bsy := _make_dim_spin("Y:", scv0.y, 0.2, 5.0, 0.1)
		var bsz := _make_dim_spin("Z:", scv0.z, 0.2, 5.0, 0.1)
		var bsrow := HBoxContainer.new(); bsrow.add_child(bsx); bsrow.add_child(bsy); bsrow.add_child(bsz)
		vb.add_child(bsrow)
		var on_bsc := func(_v: float) -> void:
			if _rebuilding_inspector: return
			_push_undo()
			for sc_e in scalables:
				var r := sc_e["rec"] as Dictionary
				r["scale_vec"] = [bsx.value, bsy.value, bsz.value]
				r["scale"] = (bsx.value + bsy.value + bsz.value) / 3.0
				_sync_live_node_for(str(sc_e["kind"]), str(sc_e["id"]), r)
			_refresh_selection_visuals()
		bsx.value_changed.connect(on_bsc); bsy.value_changed.connect(on_bsc); bsz.value_changed.connect(on_bsc)

	if not lights_fx.is_empty():
		var l0 := lights_fx[0]["rec"] as Dictionary
		var bcp := ColorPickerButton.new()
		bcp.color = ObjectRegistry.parse_color(l0.get("color", [0.22, 0.88, 1.0]), Color.CYAN)
		bcp.custom_minimum_size = Vector2(0, 26)
		bcp.color_changed.connect(func(col: Color) -> void:
			_push_undo()
			var need_rebuild: bool = false
			for le_e in lights_fx:
				var lr := le_e["rec"] as Dictionary
				lr["color"] = [col.r, col.g, col.b]
				_sync_live_node_for(str(le_e["kind"]), str(le_e["id"]), lr)
				if str(lr.get("kind", "")) != "light":
					need_rebuild = true
			if need_rebuild:
				_rebuild_preview()
		)
		vb.add_child(bcp)

	if not pure_lights.is_empty():
		var pl0 := pure_lights[0]["rec"] as Dictionary
		var ben := _make_dim_spin("Energy:", float(pl0.get("energy", 2.8)), 0.2, 16.0, 0.2)
		var brg := _make_dim_spin("Range:", float(pl0.get("range", 16.0)), 2.0, 48.0, 0.5)
		ben.value_changed.connect(func(v: float) -> void:
			if _rebuilding_inspector: return
			_push_undo()
			for pe in pure_lights:
				(pe["rec"] as Dictionary)["energy"] = v
				_sync_live_node_for(str(pe["kind"]), str(pe["id"]), pe["rec"] as Dictionary)
		)
		brg.value_changed.connect(func(v: float) -> void:
			if _rebuilding_inspector: return
			_push_undo()
			for pe in pure_lights:
				(pe["rec"] as Dictionary)["range"] = v
				_sync_live_node_for(str(pe["kind"]), str(pe["id"]), pe["rec"] as Dictionary)
		)
		vb.add_child(ben); vb.add_child(brg)

	if not enemies.is_empty():
		var e0 := enemies[0]["rec"] as Dictionary
		var ba_opt := OptionButton.new()
		for ak in ["auto", "rifle", "smg", "shotgun", "sniper", "melee"]:
			ba_opt.add_item("Batch Archetype: " + ak.to_upper())
			ba_opt.set_item_metadata(ba_opt.item_count - 1, ak)
			if ak == str(e0.get("archetype", "auto")):
				ba_opt.selected = ba_opt.item_count - 1
		ba_opt.item_selected.connect(func(idx: int) -> void:
			_push_undo()
			var ak_val: String = str(ba_opt.get_item_metadata(idx))
			for ee in enemies:
				(ee["rec"] as Dictionary)["archetype"] = ak_val
		)
		vb.add_child(ba_opt)

	var act_row := HBoxContainer.new()
	if not stamps.is_empty():
		var b_snap := _make_studio_button("Snap Grid"); b_snap.pressed.connect(snap_selected_to_cell)
		act_row.add_child(b_snap)
	var b_drop := _make_studio_button("Drop Floor"); b_drop.pressed.connect(drop_selected_to_floor)
	var b_dup := _make_studio_button("Dup All"); b_dup.pressed.connect(duplicate_selected_entity)
	var b_del := _make_studio_button("Del All"); b_del.pressed.connect(delete_selected_entity)
	act_row.add_child(b_drop); act_row.add_child(b_dup); act_row.add_child(b_del)
	vb.add_child(act_row)


func _refresh_validation_badge() -> void:
	if _val_status_lbl == null:
		return
	var issues: Array[Dictionary] = CustomLevelData.validate_level(current_data)
	if issues.is_empty():
		_val_status_lbl.text = "VALIDATION: READY"
		_val_status_lbl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.55))
	else:
		_val_status_lbl.text = "VALIDATION (%d): %s" % [issues.size(), str(issues[0]["message"])]
		_val_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.25))


func _show_toast(msg: String) -> void:
	if _status_toast_lbl == null:
		return
	_status_toast_lbl.text = msg
	_status_toast_lbl.visible = true
	_status_toast_timer = 2.4


# ─── Level Library Hub Modal ──────────────────────────────────────────────────

func _build_level_hub_ui() -> void:
	_hub_dim = ColorRect.new()
	_hub_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hub_dim.color = Color(0.01, 0.015, 0.03, 0.78)
	_hub_dim.visible = false
	_ui_layer.add_child(_hub_dim)

	_hub_modal = PanelContainer.new()
	_hub_modal.set_anchors_preset(Control.PRESET_CENTER)
	_hub_modal.offset_left = -380.0; _hub_modal.offset_right = 380.0
	_hub_modal.offset_top = -270.0; _hub_modal.offset_bottom = 270.0
	_hub_modal.add_theme_stylebox_override("panel", _style_modal)
	_hub_modal.visible = false
	_ui_layer.add_child(_hub_modal)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 8)
	_hub_modal.add_child(mv)

	var hdr := HBoxContainer.new()
	var title := Label.new()
	title.text = "LEVEL LIBRARY & CAMPAIGN FLOORS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.28, 0.94, 1.0))
	hdr.add_child(title)
	var b_new := _make_studio_button("+ New Level")
	b_new.pressed.connect(func() -> void:
		var created: Dictionary = CustomLevelData.create_library_level("New Club")
		open_library_level(str(created.get("library_id", "")))
	)
	var b_close := _make_studio_button("Resume Viewport")
	b_close.pressed.connect(_close_hub_modal)
	hdr.add_child(b_new); hdr.add_child(b_close)
	mv.add_child(hdr)

	var tab_row := HBoxContainer.new()
	var b_t_lvl := _make_studio_button("Levels", true)
	b_t_lvl.button_pressed = true
	var b_t_rm := _make_studio_button("Rooms", true)
	b_t_lvl.pressed.connect(func() -> void:
		_hub_tab = "levels"
		b_t_lvl.button_pressed = true; b_t_rm.button_pressed = false
		_refresh_hub_list()
	)
	b_t_rm.pressed.connect(func() -> void:
		_hub_tab = "rooms"
		b_t_lvl.button_pressed = false; b_t_rm.button_pressed = true
		_refresh_hub_list()
	)
	tab_row.add_child(b_t_lvl); tab_row.add_child(b_t_rm)
	mv.add_child(tab_row)

	var scr := ScrollContainer.new()
	scr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.add_child(scr)
	_hub_list_box = VBoxContainer.new()
	_hub_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hub_list_box.add_theme_constant_override("separation", 6)
	scr.add_child(_hub_list_box)

	var bot := HBoxContainer.new()
	var b_back := _make_studio_button("Back to Main Menu")
	b_back.pressed.connect(func() -> void:
		set_active(false)
		exit_to_main_menu_requested.emit()
	)
	bot.add_child(b_back)
	mv.add_child(bot)

	# Inline Rename Sub-Modal
	_hub_rename_modal = PanelContainer.new()
	_hub_rename_modal.set_anchors_preset(Control.PRESET_CENTER)
	_hub_rename_modal.offset_left = -200.0; _hub_rename_modal.offset_right = 200.0
	_hub_rename_modal.offset_top = -70.0; _hub_rename_modal.offset_bottom = 70.0
	_hub_rename_modal.add_theme_stylebox_override("panel", _style_modal)
	_hub_rename_modal.visible = false
	_ui_layer.add_child(_hub_rename_modal)

	var rv := VBoxContainer.new(); rv.add_theme_constant_override("separation", 8)
	_hub_rename_modal.add_child(rv)
	var rl := Label.new(); rl.text = "RENAME LEVEL"
	rl.add_theme_color_override("font_color", Color(0.28, 0.94, 1.0))
	rv.add_child(rl)
	_hub_rename_edit = LineEdit.new()
	_hub_rename_edit.placeholder_text = "Enter new level name..."
	_hub_rename_edit.text_submitted.connect(func(_t: String) -> void: _confirm_hub_rename())
	rv.add_child(_hub_rename_edit)
	var rrow := HBoxContainer.new()
	var b_rok := _make_studio_button("Apply Rename"); b_rok.pressed.connect(_confirm_hub_rename)
	var b_rcan := _make_studio_button("Cancel"); b_rcan.pressed.connect(func() -> void:
		_hub_rename_modal.visible = false
		_release_ui_focus()
	)
	rrow.add_child(b_rok); rrow.add_child(b_rcan)
	rv.add_child(rrow)


func _close_hub_modal() -> void:
	if _hub_modal != null:
		_hub_modal.visible = false
	if _hub_dim != null:
		_hub_dim.visible = false
	if _hub_rename_modal != null:
		_hub_rename_modal.visible = false
	_release_ui_focus()


func _confirm_hub_rename() -> void:
	if _hub_rename_target_id == "" or _hub_rename_edit == null:
		return
	var new_n: String = _hub_rename_edit.text.strip_edges()
	if new_n != "":
		CustomLevelData.rename_library_level(_hub_rename_target_id, new_n)
		if current_library_id == _hub_rename_target_id:
			current_data["name"] = new_n
			_update_header_labels()
	if _hub_rename_modal != null:
		_hub_rename_modal.visible = false
	_release_ui_focus()
	_refresh_hub_list()


func _refresh_hub_list() -> void:
	if _hub_list_box == null:
		return
	for c in _hub_list_box.get_children():
		c.queue_free()

	if _hub_tab == "rooms":
		for r_entry in CustomLevelData.list_saved_rooms():
			var rid: String = str(r_entry.get("id", ""))
			var rname: String = str(r_entry.get("name", rid))
			var row_card := PanelContainer.new(); row_card.add_theme_stylebox_override("panel", _style_card)
			var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 6)
			row_card.add_child(hb)
			var lbl := Label.new()
			lbl.text = "ROOM: %s  [%s]" % [rname, rid]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(lbl)
			var b_open := _make_studio_button("Open Room")
			b_open.pressed.connect(func() -> void:
				var rd: Dictionary = CustomLevelData.load_room(rid)
				if not rd.is_empty():
					_close_hub_modal()
					_enter_room_editor(rd, "")
			)
			hb.add_child(b_open)
			_hub_list_box.add_child(row_card)
		return

	var libs: Array[Dictionary] = CustomLevelData.list_library_levels()
	if libs.is_empty():
		var empty_l := Label.new(); empty_l.text = "No saved levels yet. Click '+ New Level' to start!"
		_hub_list_box.add_child(empty_l)
		return

	for entry in libs:
		var lid: String = str(entry.get("id", ""))
		var lname: String = str(entry.get("name", lid))
		var cslot: int = int(entry.get("campaign_slot", 0))
		var v_cnt: int = int(entry.get("voxel_count", 0))
		var e_cnt: int = int(entry.get("entity_count", 0))

		var row_card := PanelContainer.new(); row_card.add_theme_stylebox_override("panel", _style_card)
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 5)
		row_card.add_child(hb)

		var info_v := VBoxContainer.new(); info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nl := Label.new()
		nl.text = lname
		nl.add_theme_font_size_override("font_size", 14)
		var sl := Label.new()
		var badge_txt: String = ("IN GAME: FLOOR %d" % cslot) if cslot > 0 else "Draft / Unassigned"
		sl.text = "%s  |  %d Voxels, %d Entities" % [badge_txt, v_cnt, e_cnt]
		sl.add_theme_font_size_override("font_size", 11)
		sl.add_theme_color_override("font_color", Color(0.28, 1.0, 0.58) if cslot > 0 else Color(0.66, 0.74, 0.85))
		info_v.add_child(nl); info_v.add_child(sl)
		hb.add_child(info_v)

		var b_open := _make_studio_button("Open")
		b_open.pressed.connect(func() -> void: open_library_level(lid))
		var b_ren := _make_studio_button("Rename")
		b_ren.pressed.connect(func() -> void:
			_hub_rename_target_id = lid
			_hub_rename_edit.text = lname
			_hub_rename_modal.visible = true
			_hub_rename_edit.grab_focus()
		)
		var b_copy := _make_studio_button("Copy")
		b_copy.pressed.connect(func() -> void:
			CustomLevelData.duplicate_library_level(lid)
			_refresh_hub_list()
		)
		var slot_sp := SpinBox.new()
		slot_sp.min_value = 1; slot_sp.max_value = 99; slot_sp.value = maxi(1, cslot)
		slot_sp.prefix = "Fl "
		slot_sp.custom_minimum_size = Vector2(72, 0)
		var le_s: LineEdit = slot_sp.get_line_edit()
		if le_s != null:
			le_s.text_submitted.connect(func(_t: String) -> void: _release_ui_focus())
		var b_use := _make_studio_button("Unassign" if cslot > 0 else "Use in Game")
		b_use.pressed.connect(func() -> void:
			if cslot > 0:
				CustomLevelData.unassign_library_level_from_campaign(lid)
				if current_library_id == lid:
					current_data["campaign_slot"] = 0
					_update_header_labels()
				_show_toast("Removed '%s' from Campaign Floor %d" % [lname, cslot])
			else:
				var fnum: int = int(slot_sp.value)
				CustomLevelData.assign_library_level_to_campaign(lid, fnum)
				if current_library_id == lid:
					current_data["campaign_slot"] = fnum
					current_level_num = fnum
					_update_header_labels()
				_show_toast("Assigned '%s' to Campaign Floor %d!" % [lname, fnum])
			_refresh_hub_list()
		)
		var b_del := _make_studio_button("Delete")
		b_del.pressed.connect(func() -> void:
			CustomLevelData.delete_library_level(lid)
			if current_library_id == lid:
				current_library_id = ""
			_refresh_hub_list()
		)
		hb.add_child(b_open); hb.add_child(b_ren); hb.add_child(b_copy)
		hb.add_child(slot_sp); hb.add_child(b_use); hb.add_child(b_del)
		_hub_list_box.add_child(row_card)


# ─── Radial Add Wheel (Hold B or Space in Architect) ─────────────────────────

func _get_add_wheel_defs() -> Array[Dictionary]:
	if editor_mode == EditorMode.ARCHITECT:
		return [
			{"label": "Extrude / Select", "kind": "arch", "tool": ArchitectTool.SELECT_EXTRUDE, "col": Color(0.25, 0.90, 1.0)},
			{"label": "Paint Material", "kind": "arch", "tool": ArchitectTool.PAINT_MATERIAL, "col": Color(0.95, 0.65, 0.25)},
			{"label": "Wall Block", "kind": "arch", "tool": ArchitectTool.STAMP_WALL, "col": Color(0.45, 0.78, 1.0)},
			{"label": "Stairs", "kind": "arch", "tool": ArchitectTool.STAMP_STAIRS, "col": Color(0.85, 0.45, 1.0)},
			{"label": "Low Cover", "kind": "arch", "tool": ArchitectTool.STAMP_COVER, "col": Color(0.35, 0.95, 0.55)},
			{"label": "Door / Room", "kind": "arch", "tool": ArchitectTool.PLACE_DOOR, "col": Color(1.0, 0.80, 0.25)},
			{"label": "Destructible Wall", "kind": "arch", "tool": ArchitectTool.STAMP_DESTR_WALL, "col": Color(1.0, 0.42, 0.30)},
			{"label": "Pillar / Riser", "kind": "arch", "tool": ArchitectTool.STAMP_PILLAR, "col": Color(0.75, 0.85, 1.0)},
		]
	var furns: Array[Dictionary] = ObjectRegistry.get_furniture()
	var fid: String = str(furns[0].get("id", "crate")) if not furns.is_empty() else "crate"
	var throws: Array[Dictionary] = ObjectRegistry.get_throwables()
	var tid: String = str(throws[0].get("id", "bottle_1")) if not throws.is_empty() else "bottle_1"
	return [
		{"label": "Select / Move", "kind": "free", "place": "", "cat": "lights", "col": Color(0.78, 0.88, 1.0)},
		{"label": "Enemy Spawn", "kind": "free", "place": "spawn_enemy", "cat": "spawns", "col": Color(1.0, 0.28, 0.28)},
		{"label": "Civilian Spawn", "kind": "free", "place": "spawn_civilian", "cat": "spawns", "col": Color(1.0, 0.72, 0.25)},
		{"label": "Furniture Prop", "kind": "free", "place": "furniture", "aid": fid, "cat": "furniture", "col": Color(0.38, 0.92, 0.55)},
		{"label": "Club Light", "kind": "free", "place": "light", "cat": "lights", "col": Color(0.35, 0.85, 1.0)},
		{"label": "Smoke / Ray", "kind": "free", "place": "smoke", "cat": "lights", "col": Color(0.72, 0.55, 1.0)},
		{"label": "Throwable", "kind": "free", "place": "throwable", "aid": tid, "cat": "throwables", "col": Color(1.0, 0.55, 0.32)},
		{"label": "Alarm / Elevator", "kind": "free", "place": "alarm", "cat": "spawns", "col": Color(1.0, 0.90, 0.28)},
	]


func _build_add_wheel_ui() -> void:
	_add_wheel_root = Control.new()
	_add_wheel_root.name = "AddWheelOverlay"
	_add_wheel_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_add_wheel_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_add_wheel_root.visible = false
	_ui_layer.add_child(_add_wheel_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.06, 0.52)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_wheel_root.add_child(bg)

	var c_panel := PanelContainer.new()
	c_panel.set_anchors_preset(Control.PRESET_CENTER)
	c_panel.offset_left = -88.0; c_panel.offset_right = 88.0
	c_panel.offset_top = -34.0; c_panel.offset_bottom = 34.0
	c_panel.add_theme_stylebox_override("panel", _style_modal)
	_add_wheel_root.add_child(c_panel)
	_add_wheel_center_lbl = Label.new()
	_add_wheel_center_lbl.text = "ADD WHEEL\nRelease Key"
	_add_wheel_center_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add_wheel_center_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_add_wheel_center_lbl.add_theme_font_size_override("font_size", 12)
	c_panel.add_child(_add_wheel_center_lbl)

	_add_wheel_slots.clear()
	_add_wheel_labels.clear()
	var radius: float = 195.0
	for i in range(8):
		var ang: float = (float(i) / 8.0) * TAU - PI * 0.5
		var pos_off := Vector2(cos(ang), sin(ang)) * radius
		var slot := PanelContainer.new()
		slot.set_anchors_preset(Control.PRESET_CENTER)
		slot.offset_left = pos_off.x - 74.0; slot.offset_right = pos_off.x + 74.0
		slot.offset_top = pos_off.y - 24.0; slot.offset_bottom = pos_off.y + 24.0
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.08, 0.11, 0.17, 0.94)
		st.border_color = Color(0.25, 0.36, 0.52, 0.9)
		st.set_border_width_all(2)
		st.set_corner_radius_all(8)
		slot.add_theme_stylebox_override("panel", st)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		slot.add_child(lbl)
		_add_wheel_root.add_child(slot)
		_add_wheel_slots.append(slot)
		_add_wheel_labels.append(lbl)


func open_add_wheel(trigger_key: int = KEY_B) -> void:
	if _add_wheel_root == null:
		return
	_add_wheel_trigger_key = trigger_key
	_add_wheel_open = true
	_add_wheel_sel_idx = -1
	_add_wheel_defs = _get_add_wheel_defs()
	for i in range(mini(_add_wheel_defs.size(), _add_wheel_labels.size())):
		_add_wheel_labels[i].text = str(_add_wheel_defs[i].get("label", ""))
	if _add_wheel_center_lbl != null:
		_add_wheel_center_lbl.text = ("ARCHITECT WHEEL" if editor_mode == EditorMode.ARCHITECT else "FREEROAM WHEEL") + "\nHover + Release"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_add_wheel_root.visible = true
	_update_add_wheel_cursor(get_viewport().get_mouse_position())


func _update_add_wheel_cursor(mouse_pos: Vector2) -> void:
	if not _add_wheel_open:
		return
	var center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var rel: Vector2 = mouse_pos - center
	if rel.length() < 34.0:
		select_add_wheel_index(-1)
		return
	var ang: float = wrapf(atan2(rel.y, rel.x) + PI * 0.5 + PI / 8.0, 0.0, TAU)
	var idx: int = int(floor(ang / (TAU / 8.0))) % 8
	select_add_wheel_index(idx)


func select_add_wheel_index(idx: int) -> void:
	_add_wheel_sel_idx = idx
	for i in range(_add_wheel_slots.size()):
		var sb := _add_wheel_slots[i].get_theme_stylebox("panel") as StyleBoxFlat
		if sb == null:
			continue
		var sel: bool = (i == idx)
		var col: Color = _add_wheel_defs[i].get("col", Color(0.28, 0.94, 1.0)) as Color if i < _add_wheel_defs.size() else Color.WHITE
		sb.border_color = col if sel else Color(0.22, 0.30, 0.44, 0.85)
		sb.bg_color = Color(col.r * 0.22, col.g * 0.25, col.b * 0.32, 0.98) if sel else Color(0.08, 0.11, 0.17, 0.92)
		sb.set_border_width_all(3 if sel else 1)
	if _add_wheel_center_lbl != null and idx >= 0 and idx < _add_wheel_defs.size():
		_add_wheel_center_lbl.text = str(_add_wheel_defs[idx].get("label", ""))


func close_add_wheel(apply: bool = true) -> void:
	if not _add_wheel_open:
		return
	_add_wheel_open = false
	if _add_wheel_root != null:
		_add_wheel_root.visible = false
	if not apply or _add_wheel_sel_idx < 0 or _add_wheel_sel_idx >= _add_wheel_defs.size():
		return
	var chosen: Dictionary = _add_wheel_defs[_add_wheel_sel_idx]
	if str(chosen.get("kind", "")) == "arch":
		_select_architect_tool(int(chosen.get("tool", ArchitectTool.SELECT_EXTRUDE)), str(chosen.get("label", "")))
	else:
		freeroam_category = str(chosen.get("cat", "lights"))
		freeroam_place_kind = str(chosen.get("place", ""))
		freeroam_asset_id = str(chosen.get("aid", ""))
		_refresh_freeroam_palette()
		_show_toast("Wheel: %s" % str(chosen.get("label", "")))
