extends Node

# Sintetizador de audio 100% AudioStreamWAV pre-carregado (ZERO AudioStreamGenerator — Web Single-Thread!)
const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 12

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _ambient: AudioStreamPlayer = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20260846
	_build_streams()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "Sfx_%d" % i
		add_child(p)
		_players.append(p)
	_ambient = AudioStreamPlayer.new()
	_ambient.name = "AmbientHum"
	_ambient.stream = _streams.get("ambient_hum")
	_ambient.volume_db = -24.0
	add_child(_ambient)


func stop_all() -> void:
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	if is_instance_valid(_ambient):
		_ambient.stop()
		_ambient.stream = null


func _exit_tree() -> void:
	stop_all()
	_streams.clear()


func set_muted(value: bool) -> void:
	muted = value
	if _ambient != null:
		if muted and _ambient.playing:
			_ambient.stop()
		elif not muted and not _ambient.playing:
			_ambient.play()


func start_ambient() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not muted and _ambient != null and not _ambient.playing:
		_ambient.play()


func play(sfx_name: String, volume_db: float = -6.0, pitch: float = 1.0) -> void:
	if muted or _players.is_empty():
		return
	var st: AudioStreamWAV = _streams.get(sfx_name, null)
	if st == null:
		return
	var p: AudioStreamPlayer = _players[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _players.size()
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func get_registered_sounds() -> PackedStringArray:
	var out: PackedStringArray = []
	for k in _streams.keys():
		out.append(String(k))
	return out


func get_stream(sfx_name: String) -> AudioStreamWAV:
	return _streams.get(sfx_name, null)


func _pack_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = clampi(int(roundf(samples[i] * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _synth_noise_hit(dur: float, f0: float, f1: float, amp: float, noise_mix: float) -> AudioStreamWAV:
	var n: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(max(1, n - 1))
		var freq: float = lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 1.8)
		var s: float = sin(phase) * (1.0 - noise_mix) + _rng.randf_range(-1.0, 1.0) * noise_mix
		buf[i] = clampf(s * env * amp, -1.0, 1.0)
	return _pack_wav(buf)


func _synth_tone(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(max(1, n - 1))
		phase += TAU * lerpf(f0, f1, t) / float(SAMPLE_RATE)
		var env: float = sin(minf(1.0, t * 8.0) * PI * 0.5) * pow(1.0 - t, 1.4)
		buf[i] = clampf(sin(phase) * env * amp, -1.0, 1.0)
	return _pack_wav(buf)


func _synth_ambient() -> AudioStreamWAV:
	var dur: float = 2.0
	var n: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var hum: float = sin(TAU * 55.0 * t) * 0.14 + sin(TAU * 110.0 * t) * 0.06 + sin(TAU * 82.5 * t) * 0.04
		var air: float = _rng.randf_range(-0.025, 0.025)
		buf[i] = clampf(hum + air, -1.0, 1.0)
	return _pack_wav(buf, true)


func _build_streams() -> void:
	_streams["footstep"] = _synth_noise_hit(0.065, 130.0, 52.0, 0.34, 0.65)
	_streams["footstep_stealth"] = _synth_noise_hit(0.05, 95.0, 48.0, 0.16, 0.72)
	_streams["shot_normal"] = _synth_noise_hit(0.22, 420.0, 48.0, 0.72, 0.72)
	_streams["shot_crit"] = _synth_noise_hit(0.28, 620.0, 42.0, 0.85, 0.68)
	_streams["empty_click"] = _synth_noise_hit(0.045, 980.0, 420.0, 0.36, 0.25)
	_streams["reload"] = _synth_tone(0.18, 360.0, 620.0, 0.32)
	_streams["knife_slash"] = _synth_noise_hit(0.11, 1400.0, 320.0, 0.42, 0.82)
	_streams["knife_hit"] = _synth_noise_hit(0.14, 240.0, 68.0, 0.62, 0.58)
	_streams["focus_lock"] = _synth_tone(0.09, 980.0, 1280.0, 0.22)
	_streams["flashlight_click"] = _synth_noise_hit(0.035, 1600.0, 640.0, 0.28, 0.22)
	_streams["scavenge_tick"] = _synth_noise_hit(0.06, 480.0, 260.0, 0.20, 0.70)
	_streams["pickup"] = _synth_tone(0.14, 520.0, 780.0, 0.28)
	_streams["heal"] = _synth_tone(0.26, 420.0, 720.0, 0.28)
	_streams["door_locked"] = _synth_noise_hit(0.16, 180.0, 88.0, 0.48, 0.40)
	_streams["door_unlock"] = _synth_tone(0.22, 440.0, 880.0, 0.32)
	_streams["zombie_groan"] = _synth_noise_hit(0.45, 118.0, 78.0, 0.30, 0.32)
	_streams["zombie_alert"] = _synth_noise_hit(0.32, 195.0, 115.0, 0.46, 0.42)
	_streams["zombie_hit"] = _synth_noise_hit(0.16, 210.0, 72.0, 0.55, 0.52)
	_streams["zombie_attack"] = _synth_noise_hit(0.18, 290.0, 95.0, 0.52, 0.58)
	_streams["zombie_down"] = _synth_noise_hit(0.40, 145.0, 44.0, 0.58, 0.55)
	_streams["player_hurt"] = _synth_noise_hit(0.24, 240.0, 72.0, 0.68, 0.52)
	_streams["ui_click"] = _synth_tone(0.04, 720.0, 520.0, 0.20)
	_streams["ui_rotate"] = _synth_tone(0.055, 420.0, 580.0, 0.22)
	_streams["ui_error"] = _synth_tone(0.11, 180.0, 120.0, 0.26)
	_streams["ambient_hum"] = _synth_ambient()
