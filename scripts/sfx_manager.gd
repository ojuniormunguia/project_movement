class_name SFXManager
extends Node

const SAMPLE_RATE: int = 44100
const SFX_BUS_NAME: String = "SFX"

static var sfx_volume_linear: float = 0.90
static var _streams: Dictionary = {}
static var _stream_variants: Dictionary = {}
static var _initialized: bool = false

static func ensure_sfx_bus() -> int:
	var idx: int = AudioServer.get_bus_index(SFX_BUS_NAME)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, SFX_BUS_NAME)
		AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_mute(idx, sfx_volume_linear <= 0.005)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(sfx_volume_linear, 0.0001)))
	return idx

static func set_sfx_volume(linear: float) -> void:
	sfx_volume_linear = clampf(linear, 0.0, 1.0)
	ensure_sfx_bus()

static func ensure_initialized() -> void:
	ensure_sfx_bus()
	if _initialized:
		return
	_initialized = true
	_streams["pistol"] = _build_pistol()
	_streams["smg"] = _build_smg()
	_streams["shotgun"] = _build_shotgun()
	_streams["grenade_pin"] = _build_grenade_pin()
	_streams["explosion"] = _build_explosion()
	_streams["reload"] = _build_reload()
	_streams["flesh_hit"] = _build_flesh_hit()
	_streams["shell_clink"] = _build_shell_clink()
	_streams["footstep"] = _build_footstep()
	_streams["slowmo_in"] = _build_slowmo(true)
	_streams["slowmo_out"] = _build_slowmo(false)
	_streams["heal"] = _build_heal()
	_streams["sniper"] = _build_sniper()
	_streams["bolt_cycle"] = _build_bolt_cycle()
	_streams["shotgun_pump"] = _build_shotgun_pump()
	_streams["gore_explode"] = _build_gore_explode()
	_streams["choke"] = _build_choke()
	_streams["throw_whoosh"] = _build_throw_whoosh()
	_streams["vault"] = _build_vault()
	_streams["level_clear"] = _build_level_clear()
	_streams["grenade_beep"] = _build_grenade_beep()
	_streams["shield_hit"] = _build_shield_hit()
	_streams["shield_break"] = _build_shield_break()
	_streams["stim_inject"] = _build_stim_inject()
	_streams["neck_snap"] = _build_neck_snap()
	_streams["pickup_ammo"] = _build_pickup_ammo()
	_streams["pickup_weapon"] = _build_pickup_weapon()
	_streams["pickup_medkit"] = _build_pickup_medkit()
	_streams["player_hit"] = _build_player_hit()
	_streams["heartbeat"] = _build_heartbeat()
	_streams["pause_toggle"] = _build_pause_toggle()
	_streams["shield_deploy"] = _build_shield_deploy()
	_streams["necro_revive"] = _build_necro_revive()
	_streams["zombie_groan"] = _build_zombie_groan()
	_streams["wall_break"] = _build_flesh_hit()
	_streams["glass_break"] = _build_shell_clink()
	_streams["takedown_whoosh"] = _build_throw_whoosh()
	_streams["takedown_impact"] = _build_flesh_hit()
	_streams["pistol_reload"] = _build_reload()
	_streams["smg_reload"] = _build_reload()
	_streams["shotgun_reload"] = _build_reload()
	_streams["sniper_reload"] = _build_reload()
	_streams["player_killshot"] = _build_flesh_hit()
	_streams["alarm_klaxon"] = _build_alarm_klaxon()
	_streams["crowd_scream"] = _build_crowd_scream()
	_streams["elevator_ding"] = _build_elevator_ding()
	_streams["cash_pickup"] = _build_cash_pickup()

	_register_external_variants("pistol", ["res://assets/sfx/new/pistol_shot.mp3"])
	_register_external_variants("smg", ["res://assets/sfx/new/smg shot1.mp3", "res://assets/sfx/new/smg_shot2.mp3", "res://assets/sfx/new/smg_shot3.mp3"])
	_register_external_variants("shotgun", ["res://assets/sfx/new/shotgun_shot.mp3"])
	_register_external_variants("sniper", ["res://assets/sfx/new/sniper_shot.mp3"])
	_register_external_variants("pistol_reload", ["res://assets/sfx/new/pistol_reload.mp3"])
	_register_external_variants("reload", ["res://assets/sfx/new/pistol_reload.mp3"])
	_register_external_variants("smg_reload", ["res://assets/sfx/new/smg_reload.mp3"])
	_register_external_variants("shotgun_reload", ["res://assets/sfx/new/shotgun_reload.mp3"])
	_register_external_variants("shotgun_pump", ["res://assets/sfx/new/shotgun_rev.mp3"])
	_register_external_variants("sniper_reload", ["res://assets/sfx/new/sniper_reload.mp3"])
	_register_external_variants("explosion", ["res://assets/sfx/explosion_1.ogg"])
	_register_external_variants("wall_break", ["res://assets/sfx/wall_break_1.ogg", "res://assets/sfx/wall_break_2.ogg"])
	_register_external_variants("glass_break", ["res://assets/sfx/glass_break_1.ogg", "res://assets/sfx/glass_break_2.ogg"])
	_register_external_variants("flesh_hit", ["res://assets/sfx/new/hit1.mp3", "res://assets/sfx/new/hit2.mp3", "res://assets/sfx/new/hit3.mp3", "res://assets/sfx/new/hit4.mp3"])
	_register_external_variants("takedown_impact", ["res://assets/sfx/new/hit1.mp3", "res://assets/sfx/new/hit2.mp3", "res://assets/sfx/new/hit3.mp3", "res://assets/sfx/new/hit4.mp3"])
	_register_external_variants("player_hit", ["res://assets/sfx/new/hit1.mp3", "res://assets/sfx/new/hit2.mp3", "res://assets/sfx/new/hit3.mp3", "res://assets/sfx/new/hit4.mp3"])
	_register_external_variants("player_killshot", ["res://assets/sfx/new/player_killshot.mp3"])
	_register_external_variants("footstep", ["res://assets/sfx/new/step1.mp3", "res://assets/sfx/new/step2.mp3", "res://assets/sfx/new/step3.mp3", "res://assets/sfx/new/step4.mp3", "res://assets/sfx/new/step5.mp3", "res://assets/sfx/new/step6.mp3"])
	_register_external_variants("grenade_pin", ["res://assets/sfx/mech_click_1.ogg"])
	_register_external_variants("pickup_weapon", ["res://assets/sfx/mech_click_2.ogg"])
	_register_external_variants("alarm_klaxon", ["res://assets/sfx/alarm_siren.ogg", "res://assets/sfx/alarm_siren_2.ogg", "res://assets/sfx/alarm_siren_3.ogg"])
	_register_external_variants("crowd_scream", ["res://assets/sfx/crowd_scream_1.ogg", "res://assets/sfx/crowd_scream_2.ogg", "res://assets/sfx/crowd_scream_3.ogg", "res://assets/sfx/crowd_scream_4.ogg"])
	_scan_gdm_dropin_folder()


static func _scan_gdm_dropin_folder() -> void:
	var root_dir: String = "res://assets/sfx/gdm"
	if not DirAccess.dir_exists_absolute(root_dir):
		return
	var buckets: Dictionary = {
		"pistol": [] as Array[AudioStream],
		"smg": [] as Array[AudioStream],
		"shotgun": [] as Array[AudioStream],
		"sniper": [] as Array[AudioStream],
		"reload": [] as Array[AudioStream],
		"explosion": [] as Array[AudioStream],
	}
	_collect_gdm_files(root_dir, 0, buckets)
	for k in buckets:
		var arr: Array = buckets[k]
		if not arr.is_empty():
			_stream_variants[k] = arr
			_streams[k] = arr[0]


static func _collect_gdm_files(dir_path: String, depth: int, buckets: Dictionary) -> void:
	if depth > 2:
		return
	var da: DirAccess = DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fname: String = da.get_next()
	while not fname.is_empty():
		if fname.begins_with("."):
			fname = da.get_next()
			continue
		var full_path: String = dir_path.path_join(fname)
		if da.current_is_dir():
			_collect_gdm_files(full_path, depth + 1, buckets)
		else:
			var low: String = fname.to_lower()
			if (low.ends_with(".wav") or low.ends_with(".ogg")) and ResourceLoader.exists(full_path):
				var res: Resource = ResourceLoader.load(full_path)
				if res is AudioStream:
					var target_key: String = ""
					if "pistol" in low or "handgun" in low or "9mm" in low:
						target_key = "pistol"
					elif "smg" in low or "rifle" in low or "auto" in low or "machine" in low or "mp5" in low:
						target_key = "smg"
					elif "shotgun" in low or "pump" in low or "12g" in low:
						target_key = "shotgun"
					elif "sniper" in low or "50cal" in low or "bolt" in low or "awp" in low:
						target_key = "sniper"
					elif "reload" in low or "mag" in low or "clip" in low:
						target_key = "reload"
					elif "explosion" in low or "grenade" in low or "blast" in low:
						target_key = "explosion"
					if not target_key.is_empty():
						(buckets[target_key] as Array).append(res as AudioStream)
		fname = da.get_next()
	da.list_dir_end()


static func _register_external_variants(key: String, paths: Array[String]) -> void:
	var loaded: Array[AudioStream] = []
	for p in paths:
		var st: AudioStream = null
		if ResourceLoader.exists(p):
			st = ResourceLoader.load(p) as AudioStream
		if st == null:
			var abs_p: String = ProjectSettings.globalize_path(p)
			if p.to_lower().ends_with(".ogg"):
				st = AudioStreamOggVorbis.load_from_file(abs_p)
			elif p.to_lower().ends_with(".mp3"):
				st = AudioStreamMP3.load_from_file(abs_p)
		if st != null:
			if st is AudioStreamMP3:
				(st as AudioStreamMP3).loop = false
			elif st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = false
			loaded.append(st)
	if not loaded.is_empty():
		_stream_variants[key] = loaded
		_streams[key] = loaded[0]

static func get_stream(sfx_name: String) -> AudioStream:
	ensure_initialized()
	if _stream_variants.has(sfx_name):
		var arr: Array = _stream_variants[sfx_name]
		if not arr.is_empty():
			return arr[randi() % arr.size()] as AudioStream
	if _streams.has(sfx_name):
		return _streams[sfx_name] as AudioStream
	return null

static func play_3d(tree: SceneTree, sfx_name: String, world_pos: Vector3, volume_db: float = -4.0, pitch_jitter: float = 0.08) -> void:
	if tree == null or tree.current_scene == null:
		return
	var stream: AudioStream = get_stream(sfx_name)
	if stream == null:
		return
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	player.bus = SFX_BUS_NAME
	player.stream = stream
	var trim_db: float = -0.8 if sfx_name in ["pistol", "smg"] else (0.6 if sfx_name in ["shotgun", "sniper"] else 0.0)
	player.volume_db = volume_db + trim_db
	var slomo_pitch: float = lerpf(0.72, 1.0, clampf(Engine.time_scale, 0.25, 1.0))
	player.pitch_scale = slomo_pitch * randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.max_distance = 65.0
	player.unit_size = 9.0
	tree.current_scene.add_child(player)
	player.global_position = world_pos
	player.finished.connect(player.queue_free)
	player.play()

static func play_2d(tree: SceneTree, sfx_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.03) -> void:
	if tree == null or tree.current_scene == null:
		return
	var stream: AudioStream = get_stream(sfx_name)
	if stream == null:
		return
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = SFX_BUS_NAME
	player.stream = stream
	player.volume_db = volume_db
	var slomo_pitch: float = lerpf(0.78, 1.0, clampf(Engine.time_scale, 0.25, 1.0))
	player.pitch_scale = slomo_pitch * randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	tree.current_scene.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data: PackedByteArray = PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s: float = clampf(samples[i], -1.0, 1.0)
		var v: int = clampi(int(s * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

static func _soft_clip(x: float) -> float:
	return x / (1.0 + absf(x))


static func _synth_gunshot(
	dur: float,
	seed_val: int,
	crack_decay: float,
	body_decay: float,
	tail_decay: float,
	lp_body_alpha: float,
	lp_tail_alpha: float,
	crack_gain: float,
	body_gain: float,
	sub_gain: float,
	mech_delay: float,
	mech_gain: float,
	tail_gain: float
) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var dry: PackedFloat32Array = PackedFloat32Array()
	dry.resize(count)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	var lp_body: float = 0.0
	var lp_tail: float = 0.0
	var hp_prev: float = 0.0
	var lp_mech: float = 0.0
	var hp_mech_prev: float = 0.0
	var sub_lp: float = 0.0
	var sub_lp2: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var attack: float = clampf(t / 0.0004, 0.0, 1.0)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var hp_crack: float = noise - hp_prev * 0.72
		hp_prev = noise

		lp_body = lerpf(lp_body, noise, lp_body_alpha)
		lp_tail = lerpf(lp_tail, noise, lp_tail_alpha)

		# Low-band chamber pressure impulse (non-tonal damped 2-pole LP noise burst)
		var pressure_raw: float = noise * exp(-t * body_decay * 1.45) * 3.2
		sub_lp = lerpf(sub_lp, pressure_raw, 0.032)
		sub_lp2 = lerpf(sub_lp2, sub_lp, 0.025)

		# Mechanical action clack (band-passed noise)
		lp_mech = lerpf(lp_mech, noise, 0.35)
		var bp_mech: float = lp_mech - hp_mech_prev * 0.65
		hp_mech_prev = lp_mech
		var mech_env: float = exp(-absf(t - mech_delay) * 180.0)

		var crack: float = hp_crack * exp(-t * crack_decay) * crack_gain
		var body: float = lp_body * exp(-t * body_decay) * body_gain
		var sub_punch: float = sub_lp2 * exp(-t * body_decay * 0.85) * sub_gain
		var mech: float = bp_mech * mech_env * mech_gain
		var dry_s: float = _soft_clip((crack + body + sub_punch + mech) * attack)
		var tail_s: float = lp_tail * exp(-t * tail_decay) * tail_gain
		dry[i] = dry_s
		buf[i] = dry_s + tail_s

	# Add 4 indoor office early reflection taps (13ms, 27ms, 46ms, 71ms)
	var tap_ms: Array[float] = [0.013, 0.027, 0.046, 0.071]
	var tap_gains: Array[float] = [0.34, 0.24, 0.16, 0.10]
	for ti in range(tap_ms.size()):
		var offset: int = int(tap_ms[ti] * SAMPLE_RATE)
		var g: float = tap_gains[ti]
		var tap_lp: float = 0.0
		for i in range(offset, count):
			tap_lp = lerpf(tap_lp, dry[i - offset], 0.22)
			buf[i] += tap_lp * g

	for i in range(count):
		buf[i] = clampf(_soft_clip(buf[i] * 0.95), -1.0, 1.0)
	return _make_wav(buf)


static func _build_pistol() -> AudioStreamWAV:
	return _synth_gunshot(0.26, 101, 72.0, 34.0, 14.0, 0.22, 0.10, 1.05, 0.72, 0.85, 0.014, 0.34, 0.28)


static func _build_smg() -> AudioStreamWAV:
	return _synth_gunshot(0.18, 202, 85.0, 42.0, 18.0, 0.26, 0.12, 0.92, 0.62, 0.68, 0.010, 0.45, 0.22)


static func _build_shotgun() -> AudioStreamWAV:
	return _synth_gunshot(0.56, 303, 38.0, 13.0, 6.5, 0.14, 0.07, 1.15, 1.25, 1.45, 0.024, 0.36, 0.48)

static func _build_grenade_pin() -> AudioStreamWAV:
	var count: int = int(0.12 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 32.0)
		var ring: float = sin(TAU * 2650.0 * t) * 0.5 + sin(TAU * 3920.0 * t) * 0.35
		buf[i] = ring * env * 0.6
	return _make_wav(buf)

static func _build_explosion() -> AudioStreamWAV:
	var count: int = int(0.95 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 404
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env_blast: float = exp(-t * 4.5)
		var env_sub: float = exp(-t * 3.2)
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.09)
		var sub: float = sin(TAU * (68.0 - 42.0 * clampf(t / 0.45, 0.0, 1.0)) * t) * env_sub
		buf[i] = clampf((lp * 0.85 * env_blast + noise * 0.35 * exp(-t * 14.0) + sub * 0.8) * 0.95, -1.0, 1.0)
	return _make_wav(buf)

static func _build_reload() -> AudioStreamWAV:
	var count: int = int(0.78 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 505
	var lp_mid: float = 0.0
	var lp_low: float = 0.0
	var hp_prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		var hp: float = n - hp_prev * 0.78
		hp_prev = n
		lp_mid = lerpf(lp_mid, n, 0.26)
		lp_low = lerpf(lp_low, n, 0.08)
		var bp_metal: float = lp_mid - hp_prev * 0.45

		# 1. Mag latch release click (0.04s)
		var latch: float = exp(-absf(t - 0.04) * 185.0) * hp * 0.75
		# 2. Mag slide-out friction scrape (0.09s - 0.20s)
		var slide_out: float = (sin(PI * clampf((t - 0.09) / 0.11, 0.0, 1.0)) if (t >= 0.09 and t <= 0.20) else 0.0) * lp_mid * 0.35
		# 3. Solid mag-in thud & lock (0.36s)
		var mag_in: float = exp(-absf(t - 0.36) * 110.0) * (lp_low * 1.15 + bp_metal * 0.65)
		# 4. Slide pull-back metallic rasp (0.54s - 0.61s)
		var rack_back: float = exp(-absf(t - 0.56) * 95.0) * bp_metal * 0.65
		# 5. Heavy crisp slide slam forward (0.65s)
		var slide_slam: float = exp(-absf(t - 0.65) * 145.0) * (hp * 0.85 + lp_low * 0.90)
		buf[i] = clampf(_soft_clip((latch + slide_out + mag_in + rack_back + slide_slam) * 0.92), -1.0, 1.0)
	return _make_wav(buf)

static func _build_flesh_hit() -> AudioStreamWAV:
	var count: int = int(0.14 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 606
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 34.0)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.16)
		var thud: float = sin(TAU * (120.0 - 65.0 * clampf(t / 0.06, 0.0, 1.0)) * t)
		buf[i] = clampf((lp * 0.6 + thud * 0.65) * env * 0.85, -1.0, 1.0)
	return _make_wav(buf)

static func _build_shell_clink() -> AudioStreamWAV:
	var count: int = int(0.09 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 48.0)
		buf[i] = (sin(TAU * 3800.0 * t) * 0.5 + sin(TAU * 5400.0 * t) * 0.3) * env * 0.45
	return _make_wav(buf)

static func _build_footstep() -> AudioStreamWAV:
	var count: int = int(0.08 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 707
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 44.0)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.12)
		var thump: float = sin(TAU * 85.0 * t) * 0.55
		buf[i] = clampf((lp * 0.5 + thump) * env * 0.65, -1.0, 1.0)
	return _make_wav(buf)

static func _build_slowmo(entering: bool) -> AudioStreamWAV:
	var dur: float = 0.35 if entering else 0.30
	var count: int = int(dur * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var u: float = float(i) / float(count)
		var env: float = sin(PI * u)
		var freq: float = lerpf(320.0, 65.0, u) if entering else lerpf(75.0, 340.0, u)
		phase += TAU * freq / float(SAMPLE_RATE)
		buf[i] = sin(phase) * env * 0.55
	return _make_wav(buf)

static func _build_heal() -> AudioStreamWAV:
	var count: int = int(0.40 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = t / 0.40
		var env: float = sin(PI * u) * exp(-t * 2.2)
		var chord: float = sin(TAU * 523.25 * t) * 0.45 + sin(TAU * 659.25 * t) * 0.35 + sin(TAU * 783.99 * t) * 0.25
		buf[i] = chord * env * 0.65
	return _make_wav(buf)

static func _build_sniper() -> AudioStreamWAV:
	return _synth_gunshot(0.72, 808, 48.0, 14.0, 5.2, 0.16, 0.08, 1.35, 1.10, 1.25, 0.018, 0.40, 0.52)

static func _build_bolt_cycle() -> AudioStreamWAV:
	var count: int = int(0.34 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 809
	var lp_mid: float = 0.0
	var hp_prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		var hp: float = n - hp_prev * 0.80
		hp_prev = n
		lp_mid = lerpf(lp_mid, n, 0.28)
		var lift: float = exp(-absf(t - 0.04) * 140.0) * hp * 0.75
		var pull: float = exp(-absf(t - 0.15) * 115.0) * lp_mid * 0.80
		var lock: float = exp(-absf(t - 0.26) * 155.0) * (hp * 0.85 + lp_mid * 0.60)
		buf[i] = clampf(_soft_clip((lift + pull + lock) * 0.85), -1.0, 1.0)
	return _make_wav(buf)

static func _build_shotgun_pump() -> AudioStreamWAV:
	var count: int = int(0.28 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 810
	var lp_mid: float = 0.0
	var lp_low: float = 0.0
	var hp_prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		var hp: float = n - hp_prev * 0.72
		hp_prev = n
		lp_mid = lerpf(lp_mid, n, 0.24)
		lp_low = lerpf(lp_low, n, 0.10)
		var p1: float = exp(-absf(t - 0.06) * 95.0) * (lp_mid * 0.85 + hp * 0.45)
		var p2: float = exp(-absf(t - 0.18) * 110.0) * (lp_low * 0.90 + hp * 0.65)
		buf[i] = clampf(_soft_clip((p1 + p2) * 0.90), -1.0, 1.0)
	return _make_wav(buf)

static func _build_gore_explode() -> AudioStreamWAV:
	var count: int = int(0.65 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 901
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 6.5)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.22)
		var sub: float = sin(TAU * (82.0 - 46.0 * clampf(t / 0.25, 0.0, 1.0)) * t) * exp(-t * 8.0)
		var squelch: float = sin(TAU * (380.0 + 260.0 * sin(t * 45.0)) * t) * exp(-t * 10.0) * 0.35
		buf[i] = clampf((lp * 0.7 + n * 0.3 * exp(-t * 16.0) + sub * 0.75 + squelch) * env * 0.95, -1.0, 1.0)
	return _make_wav(buf)

static func _build_choke() -> AudioStreamWAV:
	var count: int = int(0.28 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 902
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * clampf(t / 0.28, 0.0, 1.0))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.08)
		var creak: float = sin(TAU * (95.0 + 22.0 * sin(t * 28.0)) * t) * 0.55
		buf[i] = clampf((lp * 0.5 + creak) * env * 0.65, -1.0, 1.0)
	return _make_wav(buf)

static func _build_throw_whoosh() -> AudioStreamWAV:
	var count: int = int(0.26 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 903
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * clampf(t / 0.26, 0.0, 1.0)) * exp(-t * 3.5)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.24)
		buf[i] = clampf(lp * env * 0.85, -1.0, 1.0)
	return _make_wav(buf)

static func _build_vault() -> AudioStreamWAV:
	var count: int = int(0.18 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 904
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 22.0)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var thump: float = sin(TAU * 130.0 * t) * 0.45
		buf[i] = clampf((lp * 0.6 + thump) * env * 0.72, -1.0, 1.0)
	return _make_wav(buf)

static func _build_level_clear() -> AudioStreamWAV:
	var count: int = int(0.45 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n1: float = sin(TAU * 587.33 * t) * exp(-t * 8.0) * (1.0 if t < 0.18 else 0.35)
		var t2: float = maxf(0.0, t - 0.14)
		var n2: float = (sin(TAU * 880.0 * t) * exp(-t2 * 6.5)) if t >= 0.14 else 0.0
		buf[i] = clampf((n1 + n2) * 0.55, -1.0, 1.0)
	return _make_wav(buf)

static func _build_grenade_beep() -> AudioStreamWAV:
	var count: int = int(0.09 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * clampf(t / 0.09, 0.0, 1.0)) * exp(-t * 12.0)
		buf[i] = (sin(TAU * 1850.0 * t) * 0.72 + sin(TAU * 3700.0 * t) * 0.25) * env * 0.70
	return _make_wav(buf)

static func _build_shield_hit() -> AudioStreamWAV:
	var count: int = int(0.16 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 26.0)
		var ping: float = sin(TAU * (1420.0 - 420.0 * t) * t) * 0.55 + sin(TAU * 2840.0 * t) * 0.35
		buf[i] = ping * env * 0.75
	return _make_wav(buf)

static func _build_shield_break() -> AudioStreamWAV:
	var count: int = int(0.42 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 905
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 9.5)
		var n: float = rng.randf_range(-1.0, 1.0)
		var sh: float = sin(TAU * (2400.0 - 1600.0 * clampf(t / 0.25, 0.0, 1.0)) * t) * 0.55
		var sub: float = sin(TAU * 90.0 * t) * exp(-t * 14.0) * 0.65
		buf[i] = clampf((n * 0.45 * exp(-t * 14.0) + sh + sub) * env * 0.90, -1.0, 1.0)
	return _make_wav(buf)

static func _build_stim_inject() -> AudioStreamWAV:
	var count: int = int(0.48 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 906
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = clampf(t / 0.48, 0.0, 1.0)
		var hiss: float = rng.randf_range(-1.0, 1.0) * exp(-t * 12.0) * 0.42
		var freq: float = lerpf(240.0, 720.0, u)
		phase += TAU * freq / float(SAMPLE_RATE)
		var pulse: float = sin(phase) * sin(PI * u) * 0.55
		buf[i] = clampf(hiss + pulse, -1.0, 1.0)
	return _make_wav(buf)

static func _build_neck_snap() -> AudioStreamWAV:
	var count: int = int(0.24 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 907
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		var c1: float = exp(-absf(t - 0.03) * 140.0) * (n * 0.7 + sin(TAU * 1350.0 * t) * 0.45)
		var c2: float = exp(-absf(t - 0.09) * 120.0) * (n * 0.8 + sin(TAU * 1120.0 * t) * 0.50)
		var thud: float = sin(TAU * 78.0 * t) * exp(-maxf(0.0, t - 0.10) * 28.0) * 0.45
		buf[i] = clampf((c1 + c2 + thud) * 0.92, -1.0, 1.0)
	return _make_wav(buf)

static func _build_pickup_ammo() -> AudioStreamWAV:
	var count: int = int(0.15 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var c1: float = exp(-absf(t - 0.025) * 110.0) * sin(TAU * 1650.0 * t)
		var c2: float = exp(-absf(t - 0.085) * 95.0) * sin(TAU * 2200.0 * t)
		buf[i] = clampf((c1 + c2) * 0.65, -1.0, 1.0)
	return _make_wav(buf)

static func _build_pickup_weapon() -> AudioStreamWAV:
	var count: int = int(0.26 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 908
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		var s1: float = exp(-absf(t - 0.04) * 85.0) * (n * 0.4 + sin(TAU * 1480.0 * t) * 0.6)
		var s2: float = exp(-absf(t - 0.15) * 75.0) * (n * 0.45 + sin(TAU * 2080.0 * t) * 0.6)
		buf[i] = clampf((s1 + s2) * 0.78, -1.0, 1.0)
	return _make_wav(buf)

static func _build_pickup_medkit() -> AudioStreamWAV:
	var count: int = int(0.22 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n1: float = sin(TAU * 660.0 * t) * exp(-t * 16.0) * 0.55
		var n2: float = sin(TAU * 880.0 * t) * exp(-maxf(0.0, t - 0.07) * 14.0) * (0.6 if t >= 0.07 else 0.0)
		buf[i] = clampf(n1 + n2, -1.0, 1.0)
	return _make_wav(buf)

static func _build_player_hit() -> AudioStreamWAV:
	var count: int = int(0.18 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 909
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 24.0)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.14)
		var thump: float = sin(TAU * (98.0 - 48.0 * clampf(t / 0.08, 0.0, 1.0)) * t)
		buf[i] = clampf((lp * 0.5 + thump * 0.85) * env * 0.92, -1.0, 1.0)
	return _make_wav(buf)

static func _build_heartbeat() -> AudioStreamWAV:
	var count: int = int(0.38 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var b1: float = exp(-absf(t - 0.06) * 45.0) * sin(TAU * 55.0 * t)
		var b2: float = exp(-absf(t - 0.21) * 48.0) * sin(TAU * 50.0 * t) * 0.78
		buf[i] = clampf((b1 + b2) * 0.85, -1.0, 1.0)
	return _make_wav(buf)

static func _build_pause_toggle() -> AudioStreamWAV:
	var count: int = int(0.08 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		buf[i] = sin(TAU * 1040.0 * t) * exp(-t * 52.0) * 0.55
	return _make_wav(buf)

static func _build_shield_deploy() -> AudioStreamWAV:
	var count: int = int(0.32 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 911
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.20)
		var clack: float = exp(-absf(t - 0.03) * 120.0) * lp * 0.85
		var hum: float = (sin(TAU * 220.0 * t) * 0.35 + sin(TAU * 440.0 * t) * 0.20) * exp(-t * 8.5)
		buf[i] = clampf(_soft_clip((clack + hum) * 0.85), -1.0, 1.0)
	return _make_wav(buf)

static func _build_necro_revive() -> AudioStreamWAV:
	var count: int = int(0.65 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 912
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = clampf(t / 0.65, 0.0, 1.0)
		var env: float = sin(PI * u) * exp(-t * 1.4)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.06)
		var chord: float = sin(TAU * 110.0 * t) * 0.35 + sin(TAU * 130.8 * t) * 0.28 + sin(TAU * 155.5 * t) * 0.22
		buf[i] = clampf((lp * 0.55 + chord) * env * 0.75, -1.0, 1.0)
	return _make_wav(buf)

static func _build_zombie_groan() -> AudioStreamWAV:
	var count: int = int(0.48 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 913
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * clampf(t / 0.48, 0.0, 1.0)) * exp(-t * 1.8)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.12)
		var f0: float = 82.0 + 18.0 * sin(t * 11.0)
		var rasp: float = (sin(TAU * f0 * t) * 0.5 + sin(TAU * f0 * 2.0 * t) * 0.3 + sin(TAU * f0 * 3.0 * t) * 0.2)
		buf[i] = clampf(_soft_clip((rasp * 0.65 + lp * 0.55) * env * 0.85), -1.0, 1.0)
	return _make_wav(buf)


static func _build_crowd_scream() -> AudioStreamWAV:
	var count: int = int(0.75 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 919
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * clampf(t / 0.75, 0.0, 1.0)) * exp(-t * 1.1)
		var v1: float = sin(TAU * (520.0 + 180.0 * sin(t * 9.0)) * t)
		var v2: float = sin(TAU * (780.0 - 140.0 * t) * t)
		var n: float = rng.randf_range(-0.35, 0.35)
		buf[i] = clampf(_soft_clip((v1 * 0.42 + v2 * 0.36 + n) * env * 0.8), -1.0, 1.0)
	return _make_wav(buf)


static func _build_alarm_klaxon() -> AudioStreamWAV:
	var count: int = int(0.82 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var pulse_env: float = 0.5 + 0.5 * sin(TAU * 4.5 * t)
		var env: float = clampf(minf(t * 25.0, (0.82 - t) * 18.0), 0.0, 1.0) * (0.35 + 0.65 * pulse_env)
		var f1: float = 680.0 + 140.0 * sin(TAU * 4.5 * t)
		var f2: float = 960.0 + 180.0 * sin(TAU * 4.5 * t)
		var tone: float = sin(TAU * f1 * t) * 0.45 + sin(TAU * f2 * t) * 0.35
		buf[i] = clampf(_soft_clip(tone * env * 0.85), -1.0, 1.0)
	return _make_wav(buf)


static func _build_elevator_ding() -> AudioStreamWAV:
	var count: int = int(0.75 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env1: float = exp(-t * 4.8)
		var env2: float = exp(-maxf(0.0, t - 0.16) * 4.2) if t >= 0.16 else 0.0
		var s: float = sin(TAU * 1046.5 * t) * env1 * 0.48 + sin(TAU * 1318.5 * t) * env2 * 0.52
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_wav(buf)


static func _build_cash_pickup() -> AudioStreamWAV:
	var count: int = int(0.28 * SAMPLE_RATE)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 14.0)
		var f: float = 1568.0 if t < 0.08 else 2093.0
		var s: float = (sin(TAU * f * t) * 0.55 + sin(TAU * f * 2.0 * t) * 0.25) * env
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_wav(buf)
