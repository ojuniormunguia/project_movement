class_name AmbrosiaRunState
extends RefCounted
## Tracks Rina's descent into THE AMBROSIA: at-risk cash & weapon part varieties,
## permanent banked surface stash, roguelite buffs between floors, and death loss.

const PART_VARIETIES: Array[String] = [
	"TITANIUM BARREL",
	"CYBER TRIGGER",
	"HOLLOW-POINT CORE",
	"GOLD RECEIVER",
]

const ATM_RUN_DEPOSIT_LIMIT: int = 1000

const BUFF_CATALOG: Array[Dictionary] = [
	{
		"id": "HOLLOW_POINT",
		"title": "Hollow-Point Rounds",
		"desc": "+20% Gun Damage",
	},
	{
		"id": "ADRENALINE_SURGE",
		"title": "Adrenaline Surge",
		"desc": "+25% Max COOL & Faster Recharge",
	},
	{
		"id": "QUICK_HANDS",
		"title": "Quick Hands",
		"desc": "+35% Faster Reload Speed",
	},
	{
		"id": "LETHAL_THROW",
		"title": "Lethal Throw",
		"desc": "+30% Throw Velocity",
	},
	{
		"id": "VAMPIRIC_EXECUTION",
		"title": "Vampiric Execution",
		"desc": "+15 Bonus HP on Takedowns",
	},
	{
		"id": "IDOL_SECOND_WIND",
		"title": "Idol's Second Wind",
		"desc": "+15 Max HP & Restore +30 HP",
	},
	{
		"id": "BLACK_MARKET_EYE",
		"title": "Black Market Eye",
		"desc": "+40% Cash Value Found",
	},
	{
		"id": "HEADHUNTER",
		"title": "Headhunter Optics",
		"desc": "+35% Headshot Damage",
	},
	{
		"id": "KEVLAR_WEAVE",
		"title": "Kevlar Weave",
		"desc": "+25 Max Armor & +1 Armor Plate",
	},
	{
		"id": "COOL_KILLER",
		"title": "Ice-Cold Killer",
		"desc": "+45% Extra COOL Refill per Kill",
	},
	{
		"id": "DEEP_POCKETS",
		"title": "Deep Pockets",
		"desc": "+35% Bonus Ammo from Pickups",
	},
	{
		"id": "OVERCLOCKED_TRIGGER",
		"title": "Hair Trigger",
		"desc": "+18% Gun Fire Rate",
	},
	{
		"id": "BLAST_ENGINEER",
		"title": "Blast Engineer",
		"desc": "-30% Frag Grenade Cooldown",
	},
	{
		"id": "COMBAT_STIM_PACK",
		"title": "Idol Tempo",
		"desc": "+15% Movement Speed",
	},
	{
		"id": "FIELD_MEDIC",
		"title": "Trauma Pouch",
		"desc": "+2 Medkits & +25 Extra Heal",
	},
	{
		"id": "IRON_STOMACH",
		"title": "Subdermal Plating",
		"desc": "-18% Incoming Bullet Damage",
	},
]

var run_money: int = 0
var run_atm_deposited: int = 0
var run_parts: Dictionary = {} # String variety -> int count
var active_buffs: Array[String] = []

var banked_money: int = 0
var banked_parts: Dictionary = {}
var deepest_floor: int = 0
var total_extractions: int = 0

var damage_mult: float = 1.0
var reload_mult: float = 1.0
var throw_speed_mult: float = 1.0
var bullet_time_mult: float = 1.0
var takedown_hp_bonus: float = 0.0
var loot_mult: float = 1.0
var bonus_max_hp: float = 0.0
var headshot_mult: float = 1.0
var bonus_max_armor: float = 0.0
var cool_kill_mult: float = 1.0
var ammo_pickup_mult: float = 1.0
var fire_rate_mult: float = 1.0
var grenade_cd_mult: float = 1.0
var move_speed_mult: float = 1.0
var heal_bonus: float = 0.0
var damage_reduction: float = 0.0
var pending_free_plates: int = 0
var pending_free_medkits: int = 0


func start_new_run() -> void:
	run_money = 0
	run_atm_deposited = 0
	run_parts.clear()
	active_buffs.clear()
	damage_mult = 1.0
	reload_mult = 1.0
	throw_speed_mult = 1.0
	bullet_time_mult = 1.0
	takedown_hp_bonus = 0.0
	loot_mult = 1.0
	bonus_max_hp = 0.0
	headshot_mult = 1.0
	bonus_max_armor = 0.0
	cool_kill_mult = 1.0
	ammo_pickup_mult = 1.0
	fire_rate_mult = 1.0
	grenade_cd_mult = 1.0
	move_speed_mult = 1.0
	heal_bonus = 0.0
	damage_reduction = 0.0
	pending_free_plates = 0
	pending_free_medkits = 0


func record_floor_reached(floor_num: int) -> void:
	if floor_num > deepest_floor:
		deepest_floor = floor_num


func add_money(amount: int) -> int:
	var gained: int = maxi(1, int(round(float(amount) * loot_mult)))
	run_money += gained
	return gained


func get_total_spendable_money() -> int:
	return run_money + banked_money


func spend_money(cost: int) -> bool:
	if cost <= 0:
		return true
	if get_total_spendable_money() < cost:
		return false
	var from_run: int = mini(run_money, cost)
	run_money -= from_run
	var rem: int = cost - from_run
	if rem > 0:
		banked_money = maxi(0, banked_money - rem)
	return true


func get_atm_remaining_limit() -> int:
	return maxi(0, ATM_RUN_DEPOSIT_LIMIT - run_atm_deposited)


func deposit_via_atm(amount: int = -1) -> int:
	var cap_left: int = get_atm_remaining_limit()
	if cap_left <= 0 or run_money <= 0:
		return 0
	var req: int = run_money if amount < 0 else mini(amount, run_money)
	var dep: int = mini(req, cap_left)
	if dep <= 0:
		return 0
	run_money -= dep
	run_atm_deposited += dep
	banked_money += dep
	return dep


func add_part(variety: String) -> void:
	var v: String = variety if PART_VARIETIES.has(variety) else PART_VARIETIES[0]
	run_parts[v] = int(run_parts.get(v, 0)) + 1


func get_total_run_parts() -> int:
	var tot: int = 0
	for k in run_parts.keys():
		tot += int(run_parts[k])
	return tot


func get_total_banked_parts() -> int:
	var tot: int = 0
	for k in banked_parts.keys():
		tot += int(banked_parts[k])
	return tot


func get_parts_summary(parts_dict: Dictionary) -> String:
	if parts_dict.is_empty():
		return "None"
	var chunks: Array[String] = []
	for v in PART_VARIETIES:
		var cnt: int = int(parts_dict.get(v, 0))
		if cnt > 0:
			chunks.append("%s x%d" % [v, cnt])
	return ", ".join(chunks) if not chunks.is_empty() else "None"


func get_buff_choices(count: int = 3) -> Array[Dictionary]:
	var pool: Array[Dictionary] = BUFF_CATALOG.duplicate()
	pool.shuffle()
	var out: Array[Dictionary] = []
	for i in range(mini(count, pool.size())):
		out.append(pool[i])
	return out


func apply_buff(buff_id: String) -> Dictionary:
	active_buffs.append(buff_id)
	match buff_id:
		"HOLLOW_POINT":
			damage_mult += 0.20
		"ADRENALINE_SURGE":
			bullet_time_mult += 0.25
		"QUICK_HANDS":
			reload_mult += 0.35
		"LETHAL_THROW":
			throw_speed_mult += 0.30
		"VAMPIRIC_EXECUTION":
			takedown_hp_bonus += 15.0
		"IDOL_SECOND_WIND":
			bonus_max_hp += 15.0
		"BLACK_MARKET_EYE":
			loot_mult += 0.40
		"HEADHUNTER":
			headshot_mult += 0.35
		"KEVLAR_WEAVE":
			bonus_max_armor += 25.0
			pending_free_plates += 1
		"COOL_KILLER":
			cool_kill_mult += 0.45
		"DEEP_POCKETS":
			ammo_pickup_mult += 0.35
		"OVERCLOCKED_TRIGGER":
			fire_rate_mult += 0.18
		"BLAST_ENGINEER":
			grenade_cd_mult = maxf(0.45, grenade_cd_mult * 0.70)
		"COMBAT_STIM_PACK":
			move_speed_mult += 0.15
		"FIELD_MEDIC":
			heal_bonus += 25.0
			pending_free_medkits += 2
		"IRON_STOMACH":
			damage_reduction = clampf(damage_reduction + 0.18, 0.0, 0.55)
	for b in BUFF_CATALOG:
		if str(b["id"]) == buff_id:
			return b
	return {"id": buff_id, "title": buff_id, "desc": ""}


func extract_to_surface() -> Dictionary:
	var ext_money: int = run_money
	var ext_parts_count: int = get_total_run_parts()
	var ext_parts_str: String = get_parts_summary(run_parts)
	banked_money += run_money
	for k in run_parts.keys():
		banked_parts[k] = int(banked_parts.get(k, 0)) + int(run_parts[k])
	total_extractions += 1
	start_new_run()
	return {
		"extracted_money": ext_money,
		"extracted_parts": ext_parts_count,
		"extracted_parts_str": ext_parts_str,
		"banked_money": banked_money,
		"banked_parts": get_total_banked_parts(),
	}


func on_run_death() -> Dictionary:
	var lost_money: int = run_money
	var lost_parts: int = get_total_run_parts()
	start_new_run()
	return {
		"lost_money": lost_money,
		"lost_parts": lost_parts,
		"banked_money": banked_money,
		"banked_parts": get_total_banked_parts(),
	}
