class_name PickupItem
extends Area3D
## World pickup for weapons/ammo (SMG, Shotgun, Sniper) and Healthpacks.

enum PickupType {
	WEAPON_AMMO,
	MEDKIT,
	MONEY,
	WEAPON_PART,
	ARMOR,
	ATTACHMENT,
}

const WeaponCatalogScript := preload("res://scripts/weapon_catalog.gd")

@export var pickup_type: PickupType = PickupType.WEAPON_AMMO
@export var weapon_slot: int = 2
@export var ammo_amount: int = 45
@export var medkit_amount: int = 1
@export var cash_amount: int = 75
@export var part_variety: String = "TITANIUM BARREL"
@export var armor_amount: int = 35
@export var attachment_id: String = ""

var _visual: Node3D = null
var _label: Label3D = null
var _bob_phase: float = 0.0
var _collected: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # Player layer
	monitoring = true
	monitorable = false
	add_to_group("pickups")

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 1.15
	col.shape = sp
	col.position = Vector3(0.0, 0.35, 0.0)
	add_child(col)

	_visual = Node3D.new()
	_visual.position = Vector3(0.0, 0.36, 0.0)
	add_child(_visual)

	if pickup_type == PickupType.MEDKIT:
		_build_medkit_visual()
	elif pickup_type == PickupType.MONEY:
		_build_money_visual()
	elif pickup_type == PickupType.WEAPON_PART:
		_build_part_visual()
	elif pickup_type == PickupType.ARMOR:
		_build_armor_visual()
	elif pickup_type == PickupType.ATTACHMENT:
		_build_attachment_visual()
	else:
		_build_weapon_ammo_visual()

	body_entered.connect(_on_body_entered)


func _build_medkit_visual() -> void:
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.24, 0.32)
	box.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.94, 0.96, 0.98)
	mat.roughness = 0.35
	box.material_override = mat
	_visual.add_child(box)

	var cross_mat := StandardMaterial3D.new()
	cross_mat.albedo_color = Color(0.16, 0.92, 0.35)
	cross_mat.emission_enabled = true
	cross_mat.emission = Color(0.16, 0.92, 0.35)
	cross_mat.emission_energy_multiplier = 2.0

	var c1 := MeshInstance3D.new()
	var cm1 := BoxMesh.new()
	cm1.size = Vector3(0.22, 0.04, 0.07)
	c1.mesh = cm1
	c1.position = Vector3(0.0, 0.125, 0.0)
	c1.material_override = cross_mat
	_visual.add_child(c1)

	var c2 := MeshInstance3D.new()
	var cm2 := BoxMesh.new()
	cm2.size = Vector3(0.07, 0.04, 0.22)
	c2.mesh = cm2
	c2.position = Vector3(0.0, 0.125, 0.0)
	c2.material_override = cross_mat
	_visual.add_child(c2)

	_label = Label3D.new()
	_label.text = "[MEDKIT +%d]" % medkit_amount
	_label.modulate = Color(0.35, 1.0, 0.55)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 28
	_label.outline_size = 6
	_label.position = Vector3(0.0, 0.65, 0.0)
	add_child(_label)


func _build_weapon_ammo_visual() -> void:
	var col_tint := Color(0.22, 0.78, 1.0)
	var tag := "SMG"
	if weapon_slot == WeaponComponent.WeaponSlot.SHOTGUN:
		col_tint = Color(1.0, 0.48, 0.16)
		tag = "SHOTGUN"
	elif weapon_slot == WeaponComponent.WeaponSlot.SNIPER:
		col_tint = Color(0.82, 0.36, 1.0)
		tag = "SNIPER"
	elif weapon_slot == WeaponComponent.WeaponSlot.KNIFE:
		col_tint = Color(0.75, 0.92, 1.0)
		tag = "KNIFE"
	elif weapon_slot == WeaponComponent.WeaponSlot.BAT:
		col_tint = Color(0.88, 0.58, 0.26)
		tag = "BAT"

	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.20, 0.28)
	box.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col_tint
	mat.emission_enabled = true
	mat.emission = col_tint
	mat.emission_energy_multiplier = 1.4
	mat.roughness = 0.35
	box.material_override = mat
	_visual.add_child(box)

	_label = Label3D.new()
	_label.text = "[%s +%d]" % [tag, ammo_amount]
	_label.modulate = col_tint.lerp(Color.WHITE, 0.35)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 28
	_label.outline_size = 6
	_label.position = Vector3(0.0, 0.65, 0.0)
	add_child(_label)


func _build_money_visual() -> void:
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.36, 0.14, 0.22)
	box.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.88, 0.36)
	mat.emission_enabled = true
	mat.emission = Color(0.18, 0.92, 0.34)
	mat.emission_energy_multiplier = 1.6
	mat.roughness = 0.35
	box.material_override = mat
	_visual.add_child(box)

	_label = Label3D.new()
	_label.text = "[$%d]" % cash_amount
	_label.modulate = Color(0.45, 1.0, 0.58)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 30
	_label.outline_size = 6
	_label.position = Vector3(0.0, 0.62, 0.0)
	add_child(_label)


func _build_part_visual() -> void:
	var col_p := Color(0.24, 0.88, 1.0)
	if "TRIGGER" in part_variety:
		col_p = Color(1.0, 0.65, 0.18)
	elif "CORE" in part_variety:
		col_p = Color(1.0, 0.24, 0.45)
	elif "GOLD" in part_variety:
		col_p = Color(1.0, 0.86, 0.22)
	var mesh_i := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.14
	cm.height = 0.28
	mesh_i.mesh = cm
	mesh_i.rotation.z = PI * 0.35
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col_p
	mat.metallic = 0.75
	mat.emission_enabled = true
	mat.emission = col_p
	mat.emission_energy_multiplier = 1.8
	mesh_i.material_override = mat
	_visual.add_child(mesh_i)

	_label = Label3D.new()
	_label.text = "[PART: %s]" % part_variety
	_label.modulate = col_p.lerp(Color.WHITE, 0.35)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 26
	_label.outline_size = 6
	_label.position = Vector3(0.0, 0.68, 0.0)
	add_child(_label)


func _build_armor_visual() -> void:
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.34, 0.20)
	box.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.62, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.16, 0.68, 1.0)
	mat.emission_energy_multiplier = 1.8
	mat.roughness = 0.3
	box.material_override = mat
	_visual.add_child(box)

	_label = Label3D.new()
	_label.text = "[ARMOR PLATE +1]"
	_label.modulate = Color(0.45, 0.88, 1.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 28
	_label.outline_size = 6
	_label.position = Vector3(0.0, 0.66, 0.0)
	add_child(_label)


func _build_attachment_visual() -> void:
	if attachment_id.is_empty():
		attachment_id = WeaponCatalogScript.get_random_collectible_attachment(weapon_slot)
	var adef: Dictionary = WeaponCatalogScript.get_attachment_def(attachment_id)
	var aname: String = str(adef.get("name", attachment_id)).to_upper()
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.32, 0.16, 0.24)
	box.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.78, 0.20)
	mat.metallic = 0.65
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.16)
	mat.emission_energy_multiplier = 1.9
	box.material_override = mat
	_visual.add_child(box)

	_label = Label3D.new()
	_label.text = "[MOD: %s]" % aname
	_label.modulate = Color(1.0, 0.90, 0.45)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 26
	_label.outline_size = 6
	_label.position = Vector3(0.0, 0.66, 0.0)
	add_child(_label)


func _process(delta: float) -> void:
	_bob_phase += delta * 2.8
	if _visual != null:
		_visual.position.y = 0.36 + sin(_bob_phase) * 0.08
		_visual.rotation.y += delta * 1.6


func _on_body_entered(body: Node3D) -> void:
	if _collected or not (body is PlayerController):
		return
	var player := body as PlayerController
	_collected = true
	if pickup_type == PickupType.MEDKIT:
		player.add_medkit(medkit_amount)
		SFXManager.play_2d(get_tree(), "pickup_medkit", -2.0, 0.04)
	elif pickup_type == PickupType.MONEY:
		var lm: Node = get_tree().get_first_node_in_group("level_manager")
		if lm != null and lm.has_method("collect_run_money"):
			lm.collect_run_money(cash_amount)
		SFXManager.play_2d(get_tree(), "cash_pickup", -2.0, 0.06)
	elif pickup_type == PickupType.WEAPON_PART:
		var lm2: Node = get_tree().get_first_node_in_group("level_manager")
		if lm2 != null and lm2.has_method("collect_weapon_part"):
			lm2.collect_weapon_part(part_variety)
		SFXManager.play_2d(get_tree(), "cash_pickup", -1.5, 0.04)
	elif pickup_type == PickupType.ARMOR:
		if player.has_method("add_armor_plate"):
			player.add_armor_plate(1)
		elif player.has_method("add_armor"):
			player.add_armor(float(armor_amount))
		SFXManager.play_2d(get_tree(), "pickup_weapon", -2.0, 0.04)
	elif pickup_type == PickupType.ATTACHMENT:
		if attachment_id.is_empty():
			attachment_id = WeaponCatalogScript.get_random_collectible_attachment(weapon_slot)
		var target_s: int = weapon_slot if weapon_slot in [1, 2, 3, 4] else (player.weapon.current_slot if player.weapon.is_firearm_selected() else 1)
		player.weapon.equip_attachment(target_s, attachment_id)
		SFXManager.play_2d(get_tree(), "pickup_weapon", -1.5, 0.04)
	else:
		var newly_unlocked: bool = player.weapon.pickup_weapon_or_ammo(weapon_slot, ammo_amount)
		SFXManager.play_2d(get_tree(), "pickup_weapon" if newly_unlocked else "pickup_ammo", -2.0, 0.04)
	queue_free()
