class_name ClubMusicManager
extends Node
## Manages THE AMBROSIA's underground electro soundtrack on a dedicated "Music" AudioBus
## with real-time AudioEffectSpectrumAnalyzer beat extraction & pre-alarm low-pass muffle.

const MUSIC_BUS_NAME := "Music"
const ELEVATOR_BUS_NAME := "ElevatorMusic"
const ELEVATOR_TRACK_PATH := "res://assets/music/elevator_music.mp3"
const MUSIC_DIR := "res://assets/music"
const NEW_MUSIC_DIR := "res://assets/music/new"

var _player: AudioStreamPlayer = null
var _elevator_player: AudioStreamPlayer = null
var _music_bus_idx: int = -1
var _elevator_bus_idx: int = -1
var _spectrum_inst: AudioEffectSpectrumAnalyzerInstance = null
var _lowpass: AudioEffectLowPassFilter = null

var _tracks: Array[Dictionary] = [] # {"name": String, "path": String, "stream": AudioStream}
var _elevator_stream: AudioStream = null
var _current_track_name: String = ""
var _target_cutoff_hz: float = 1800.0
var _target_vol_db: float = -8.5
var _elevator_mode: bool = false
var _elevator_target_vol_db: float = -48.0
var music_volume_linear: float = 0.85
var own_music_mode: bool = false
var own_music_sensitivity: float = 1.0
var own_music_connected: bool = false
var _loopback_udp: PacketPeerUDP = null
var _loopback_pid: int = -1
var _loopback_port: int = 47821
var _ext_bass: float = 0.0
var _ext_mid: float = 0.0
var _ext_high: float = 0.0
var _ext_peak: float = 0.08
var _ext_prev_bass: float = 0.0
var _ext_prev_total: float = 0.0
var _ext_last_pkt_sec: float = -10.0

var bass_energy: float = 0.0
var mid_energy: float = 0.0
var high_energy: float = 0.0
var beat_pulse: float = 0.0
var beat_just_hit: bool = false
var beat_kick_strength: float = 0.0
var _bass_avg: float = 0.05
var _beat_cooldown: float = 0.0
var _synth_phase: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ensure_music_bus()
	_scan_music_tracks()
	_player = AudioStreamPlayer.new()
	_player.name = "ClubMusicPlayer"
	_player.bus = MUSIC_BUS_NAME
	_player.volume_db = _target_vol_db
	add_child(_player)

	_elevator_player = AudioStreamPlayer.new()
	_elevator_player.name = "ElevatorMusicPlayer"
	_elevator_player.bus = ELEVATOR_BUS_NAME
	_elevator_player.volume_db = -48.0
	add_child(_elevator_player)
	_load_elevator_stream()


func _exit_tree() -> void:
	_stop_loopback_capture()
	if _player != null:
		_player.stop()
		_player.stream = null
	if _elevator_player != null:
		_elevator_player.stop()
		_elevator_player.stream = null
	_tracks.clear()
	_spectrum_inst = null
	_lowpass = null
	if _elevator_bus_idx > 0 and _elevator_bus_idx < AudioServer.get_bus_count():
		AudioServer.remove_bus(_elevator_bus_idx)
		_elevator_bus_idx = -1
	_music_bus_idx = AudioServer.get_bus_index(MUSIC_BUS_NAME)
	if _music_bus_idx > 0 and _music_bus_idx < AudioServer.get_bus_count():
		AudioServer.remove_bus(_music_bus_idx)
		_music_bus_idx = -1


func _ensure_music_bus() -> void:
	_music_bus_idx = AudioServer.get_bus_index(MUSIC_BUS_NAME)
	if _music_bus_idx == -1:
		AudioServer.add_bus()
		_music_bus_idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(_music_bus_idx, MUSIC_BUS_NAME)
		AudioServer.set_bus_send(_music_bus_idx, "Master")

		var spec := AudioEffectSpectrumAnalyzer.new()
		spec.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
		AudioServer.add_bus_effect(_music_bus_idx, spec, 0)

		_lowpass = AudioEffectLowPassFilter.new()
		_lowpass.cutoff_hz = _target_cutoff_hz
		_lowpass.resonance = 0.65
		AudioServer.add_bus_effect(_music_bus_idx, _lowpass, 1)
	else:
		if AudioServer.get_bus_effect_count(_music_bus_idx) >= 2:
			_lowpass = AudioServer.get_bus_effect(_music_bus_idx, 1) as AudioEffectLowPassFilter
	_spectrum_inst = AudioServer.get_bus_effect_instance(_music_bus_idx, 0) as AudioEffectSpectrumAnalyzerInstance
	_elevator_bus_idx = AudioServer.get_bus_index(ELEVATOR_BUS_NAME)
	if _elevator_bus_idx == -1:
		AudioServer.add_bus()
		_elevator_bus_idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(_elevator_bus_idx, ELEVATOR_BUS_NAME)
		AudioServer.set_bus_send(_elevator_bus_idx, "Master")
	set_music_volume(music_volume_linear)


func set_music_volume(linear: float) -> void:
	music_volume_linear = clampf(linear, 0.0, 1.0)
	var mute_game_music: bool = own_music_mode or (music_volume_linear <= 0.005)
	if _music_bus_idx == -1:
		_music_bus_idx = AudioServer.get_bus_index(MUSIC_BUS_NAME)
	if _music_bus_idx >= 0 and _music_bus_idx < AudioServer.get_bus_count():
		AudioServer.set_bus_mute(_music_bus_idx, mute_game_music)
		AudioServer.set_bus_volume_db(_music_bus_idx, linear_to_db(maxf(music_volume_linear, 0.0001)))
	if _elevator_bus_idx == -1:
		_elevator_bus_idx = AudioServer.get_bus_index(ELEVATOR_BUS_NAME)
	if _elevator_bus_idx >= 0 and _elevator_bus_idx < AudioServer.get_bus_count():
		AudioServer.set_bus_mute(_elevator_bus_idx, mute_game_music)
		AudioServer.set_bus_volume_db(_elevator_bus_idx, linear_to_db(maxf(music_volume_linear, 0.0001)))


func set_own_music_mode(enabled: bool) -> void:
	if own_music_mode == enabled:
		set_music_volume(music_volume_linear)
		return
	own_music_mode = enabled
	if enabled:
		_start_loopback_capture()
		if _player != null and _player.playing:
			_player.stream_paused = true
		if _elevator_player != null and _elevator_player.playing:
			_elevator_player.stream_paused = true
	else:
		_stop_loopback_capture()
		if _player != null:
			_player.stream_paused = false
		if _elevator_player != null:
			_elevator_player.stream_paused = false
	set_music_volume(music_volume_linear)


func set_own_music_sensitivity(sens: float) -> void:
	own_music_sensitivity = clampf(sens, 0.35, 3.0)


func inject_external_audio_bands(b: float, m: float, h: float) -> void:
	_ext_bass = maxf(0.0, b)
	_ext_mid = maxf(0.0, m)
	_ext_high = maxf(0.0, h)
	_ext_last_pkt_sec = float(Time.get_ticks_msec()) * 0.001
	own_music_connected = true


func _start_loopback_capture() -> void:
	_stop_loopback_capture()
	_loopback_udp = PacketPeerUDP.new()
	var bound_ok: bool = false
	for p_try in range(47821, 47840):
		if _loopback_udp.bind(p_try, "127.0.0.1") == OK:
			_loopback_port = p_try
			bound_ok = true
			break
	if not bound_ok:
		_loopback_udp = null
		return
	if OS.get_name() == "Windows" and DisplayServer.get_name() != "headless":
		var exe_path: String = ProjectSettings.globalize_path("res://tools/wasapi_loopback_meter.exe")
		if FileAccess.file_exists(exe_path):
			_loopback_pid = OS.create_process(exe_path, ["--port", str(_loopback_port), "--parent-pid", str(OS.get_process_id())], false)


func _stop_loopback_capture() -> void:
	if _loopback_pid > 0:
		OS.kill(_loopback_pid)
		_loopback_pid = -1
	if _loopback_udp != null:
		_loopback_udp.close()
		_loopback_udp = null
	_ext_bass = 0.0
	_ext_mid = 0.0
	_ext_high = 0.0
	_ext_peak = 0.08
	_ext_prev_bass = 0.0
	_ext_prev_total = 0.0
	own_music_connected = false


func poll_own_music_preview(delta: float) -> void:
	if own_music_mode:
		_process(delta)


func _poll_loopback_udp() -> void:
	if _loopback_udp == null:
		return
	var got_any: bool = false
	var last_pkt := ""
	while _loopback_udp.get_available_packet_count() > 0:
		last_pkt = _loopback_udp.get_packet().get_string_from_ascii()
		got_any = true
	if got_any and not last_pkt.is_empty():
		var parts: PackedStringArray = last_pkt.split(",")
		if parts.size() >= 3:
			_ext_bass = maxf(0.0, float(parts[0]))
			_ext_mid = maxf(0.0, float(parts[1]))
			_ext_high = maxf(0.0, float(parts[2]))
			_ext_last_pkt_sec = float(Time.get_ticks_msec()) * 0.001
			own_music_connected = true
	elif own_music_connected and (float(Time.get_ticks_msec()) * 0.001 - _ext_last_pkt_sec) > 2.0:
		own_music_connected = false


func _load_elevator_stream() -> void:
	if ResourceLoader.exists(ELEVATOR_TRACK_PATH):
		_elevator_stream = ResourceLoader.load(ELEVATOR_TRACK_PATH) as AudioStream
	if _elevator_stream == null:
		var abs_p: String = ProjectSettings.globalize_path(ELEVATOR_TRACK_PATH)
		if FileAccess.file_exists(abs_p):
			_elevator_stream = AudioStreamMP3.load_from_file(abs_p)
	if _elevator_stream is AudioStreamMP3:
		(_elevator_stream as AudioStreamMP3).loop = true


func _scan_folder_into_tracks(dir_path: String) -> int:
	var da := DirAccess.open(dir_path)
	if da == null:
		return 0
	var files: PackedStringArray = da.get_files()
	files.sort()
	var added: int = 0
	for fn in files:
		var lower: String = fn.to_lower()
		if lower.ends_with(".import") or lower.begins_with("elevator_music"):
			continue
		if not (lower.ends_with(".mp3") or lower.ends_with(".ogg") or lower.ends_with(".wav")):
			continue
		var full_path: String = dir_path + "/" + fn
		var st: AudioStream = null
		if ResourceLoader.exists(full_path):
			st = ResourceLoader.load(full_path) as AudioStream
		if st == null and lower.ends_with(".mp3"):
			st = AudioStreamMP3.load_from_file(ProjectSettings.globalize_path(full_path))
		elif st == null and lower.ends_with(".ogg"):
			st = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(full_path))
		if st != null:
			if st is AudioStreamMP3:
				(st as AudioStreamMP3).loop = true
			elif st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = true
			var pretty: String = fn.get_basename().replace("_", " ").to_upper()
			_tracks.append({"name": pretty, "path": full_path, "stream": st})
			added += 1
	return added


func _scan_music_tracks() -> void:
	_tracks.clear()
	if _scan_folder_into_tracks(NEW_MUSIC_DIR) > 0:
		return
	_scan_folder_into_tracks(MUSIC_DIR)


func get_track_count() -> int:
	return _tracks.size()


func get_current_track_name() -> String:
	return "OWN MUSIC (BG SYNC)" if own_music_mode else _current_track_name


func play_floor_track(floor_num: int, combat_loud: bool = false) -> String:
	if _tracks.is_empty():
		_scan_music_tracks()
	if _tracks.is_empty() or _player == null:
		_current_track_name = "NO TRACK"
		return _current_track_name
	var idx: int = (maxi(floor_num, 1) - 1) % _tracks.size()
	var entry: Dictionary = _tracks[idx]
	var st: AudioStream = entry["stream"] as AudioStream
	_current_track_name = str(entry["name"])
	set_combat_loud(combat_loud)
	if _player.stream != st or not _player.playing:
		_player.stream = st
		_player.play()
		if own_music_mode:
			_player.stream_paused = true
	return get_current_track_name()


func set_combat_loud(is_loud: bool) -> void:
	if _elevator_mode:
		_target_cutoff_hz = 340.0
		_target_vol_db = -24.0
		return
	_target_cutoff_hz = 20500.0 if is_loud else 1850.0
	_target_vol_db = -3.5 if is_loud else -8.5


func set_apartment_quiet(is_apt: bool) -> void:
	if is_apt:
		_elevator_mode = false
		_target_cutoff_hz = 280.0
		_target_vol_db = -48.0
		_elevator_target_vol_db = -48.0
		if _elevator_player != null:
			_elevator_player.stop()


func set_elevator_mode(active: bool) -> void:
	_elevator_mode = active
	if active:
		_target_cutoff_hz = 340.0
		_target_vol_db = -24.0
		_elevator_target_vol_db = -7.5
		if _elevator_stream == null:
			_load_elevator_stream()
		if _elevator_player != null and _elevator_stream != null:
			if _elevator_player.stream != _elevator_stream:
				_elevator_player.stream = _elevator_stream
			if not _elevator_player.playing:
				_elevator_player.play()
	else:
		_target_cutoff_hz = 1850.0
		_target_vol_db = -8.5
		_elevator_target_vol_db = -48.0


func is_elevator_mode() -> bool:
	return _elevator_mode


func get_current_cutoff_hz() -> float:
	return _lowpass.cutoff_hz if _lowpass != null else _target_cutoff_hz


func _process(delta: float) -> void:
	beat_just_hit = false
	var unscaled_dt: float = delta / maxf(Engine.time_scale, 0.05)
	if _lowpass != null:
		_lowpass.cutoff_hz = lerpf(_lowpass.cutoff_hz, _target_cutoff_hz, clampf(4.5 * unscaled_dt, 0.0, 1.0))
	if _player != null:
		_player.volume_db = lerpf(_player.volume_db, _target_vol_db, clampf(4.5 * unscaled_dt, 0.0, 1.0))
	if _elevator_player != null:
		_elevator_player.volume_db = lerpf(_elevator_player.volume_db, _elevator_target_vol_db, clampf(4.0 * unscaled_dt, 0.0, 1.0))
		if not _elevator_mode and _elevator_player.playing and _elevator_player.volume_db <= -42.0:
			_elevator_player.stop()

	if _beat_cooldown > 0.0:
		_beat_cooldown = maxf(0.0, _beat_cooldown - unscaled_dt)
	beat_pulse = move_toward(beat_pulse, 0.0, unscaled_dt * (5.2 if own_music_mode else 3.8))

	var raw_bass: float = 0.0
	var raw_mid: float = 0.0
	var raw_high: float = 0.0
	if own_music_mode:
		_poll_loopback_udp()
		var raw_tot: float = _ext_bass + _ext_mid * 0.85 + _ext_high * 0.70
		# Adaptive Auto-Gain (AGC): normalizes ANY background audio (quiet YouTube/voice OR loud EDM)
		if raw_tot > _ext_peak:
			_ext_peak = lerpf(_ext_peak, raw_tot, clampf(14.0 * unscaled_dt, 0.0, 1.0))
		else:
			_ext_peak = maxf(0.025, lerpf(_ext_peak, maxf(raw_tot, 0.025), clampf(0.55 * unscaled_dt, 0.0, 1.0)))
		var agc: float = own_music_sensitivity / maxf(_ext_peak, 0.025)
		raw_bass = clampf(_ext_bass * agc * 1.15, 0.0, 1.25)
		raw_mid = clampf(_ext_mid * agc * 1.35, 0.0, 1.25)
		raw_high = clampf(_ext_high * agc * 2.20, 0.0, 1.25)

		bass_energy = lerpf(bass_energy, raw_bass, clampf(24.0 * unscaled_dt, 0.0, 1.0))
		mid_energy = lerpf(mid_energy, raw_mid, clampf(22.0 * unscaled_dt, 0.0, 1.0))
		high_energy = lerpf(high_energy, raw_high, clampf(22.0 * unscaled_dt, 0.0, 1.0))
		_bass_avg = lerpf(_bass_avg, bass_energy, clampf(3.2 * unscaled_dt, 0.0, 1.0))

		# Full-spectrum + bass onset flux so ANY audio transient (kick, snare, vocal, drop) hits crisply!
		var norm_tot: float = clampf(raw_tot * agc, 0.0, 1.4)
		var bass_flux: float = maxf(0.0, raw_bass - _ext_prev_bass)
		var tot_flux: float = maxf(0.0, norm_tot - _ext_prev_total)
		_ext_prev_bass = lerpf(_ext_prev_bass, raw_bass, clampf(14.0 * unscaled_dt, 0.0, 1.0))
		_ext_prev_total = lerpf(_ext_prev_total, norm_tot, clampf(14.0 * unscaled_dt, 0.0, 1.0))

		var is_audible: bool = raw_tot > 0.0035
		var onset_hit: bool = (bass_flux > 0.10) or (tot_flux > 0.14) or (bass_energy > maxf(0.28, _bass_avg * 1.15))
		if is_audible and _beat_cooldown <= 0.0 and onset_hit:
			beat_just_hit = true
			beat_kick_strength = clampf(maxf(bass_energy, norm_tot * 0.85) + maxf(bass_flux, tot_flux) * 0.9, 0.45, 1.0)
			beat_pulse = clampf(maxf(beat_pulse, beat_kick_strength), 0.45, 1.0)
			_beat_cooldown = 0.16
		elif is_audible:
			# Continuous live shimmer even between kicks so audio movement is always unmistakable
			beat_pulse = maxf(beat_pulse, clampf(norm_tot * 0.35, 0.0, 0.45))
		return

	if _spectrum_inst != null and _player != null and _player.playing:
		var vb: Vector2 = _spectrum_inst.get_magnitude_for_frequency_range(24.0, 155.0)
		var vm: Vector2 = _spectrum_inst.get_magnitude_for_frequency_range(160.0, 1600.0)
		var vh: Vector2 = _spectrum_inst.get_magnitude_for_frequency_range(1650.0, 6200.0)
		raw_bass = clampf((vb.x + vb.y) * 5.2, 0.0, 1.2)
		raw_mid = clampf((vm.x + vm.y) * 7.5, 0.0, 1.2)
		raw_high = clampf((vh.x + vh.y) * 11.0, 0.0, 1.2)

	# Fallback 128 BPM pulse when audio driver is muted/headless so lights always stay alive.
	if raw_bass < 0.004 and raw_mid < 0.004:
		_synth_phase += unscaled_dt * (128.0 / 60.0) * TAU
		var s_beat: float = pow(maxf(0.0, sin(_synth_phase)), 4.0)
		raw_bass = 0.25 + s_beat * 0.72
		raw_mid = 0.20 + absf(sin(_synth_phase * 0.5)) * 0.50
		raw_high = 0.15 + absf(cos(_synth_phase * 2.0)) * 0.45

	bass_energy = lerpf(bass_energy, raw_bass, clampf(18.0 * unscaled_dt, 0.0, 1.0))
	mid_energy = lerpf(mid_energy, raw_mid, clampf(16.0 * unscaled_dt, 0.0, 1.0))
	high_energy = lerpf(high_energy, raw_high, clampf(16.0 * unscaled_dt, 0.0, 1.0))
	_bass_avg = lerpf(_bass_avg, bass_energy, clampf(2.5 * unscaled_dt, 0.0, 1.0))

	if _beat_cooldown <= 0.0 and bass_energy > maxf(0.22, _bass_avg * 1.18):
		beat_just_hit = true
		beat_kick_strength = clampf(bass_energy * 1.20, 0.40, 1.0)
		beat_pulse = clampf(maxf(beat_pulse, beat_kick_strength), 0.35, 1.0)
		_beat_cooldown = 0.21
