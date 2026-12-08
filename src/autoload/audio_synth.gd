extends Node

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 10

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_index: int = 0
var _ambient_player: AudioStreamPlayer = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261208
	_build_all_streams()
	_setup_players()


func _setup_players() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_players.append(p)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientDronePlayer"
	_ambient_player.stream = _streams.get("ambient_drone")
	_ambient_player.volume_db = -22.0
	add_child(_ambient_player)


func stop_all() -> void:
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	if is_instance_valid(_ambient_player):
		_ambient_player.stop()
		_ambient_player.stream = null


func _exit_tree() -> void:
	stop_all()
	_streams.clear()


func set_muted(value: bool) -> void:
	muted = value
	if _ambient_player:
		if muted and _ambient_player.playing:
			_ambient_player.stop()
		elif not muted and GameState.game_started and not _ambient_player.playing:
			_ambient_player.play()


func start_ambient() -> void:
	if muted or not _ambient_player:
		return
	if not _ambient_player.playing:
		_ambient_player.play()


func stop_ambient() -> void:
	if _ambient_player and _ambient_player.playing:
		_ambient_player.stop()


func play(sound_name: String, volume_db: float = -6.0, pitch_scale: float = 1.0) -> void:
	if muted:
		return
	var stream: AudioStreamWAV = _streams.get(sound_name, null)
	if stream == null or _players.is_empty():
		return
	var player: AudioStreamPlayer = _players[_pool_index]
	_pool_index = (_pool_index + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()


func get_stream(sound_name: String) -> AudioStreamWAV:
	return _streams.get(sound_name, null)


func get_registered_sounds() -> PackedStringArray:
	var keys: PackedStringArray = []
	for k in _streams.keys():
		keys.append(String(k))
	return keys


func _build_all_streams() -> void:
	_streams["footstep"] = _synth_footstep()
	_streams["flashlight_click"] = _synth_click(0.04, 1500.0, 620.0, 0.35)
	_streams["focus_lock"] = _synth_tone(0.11, 980.0, 1240.0, 0.22, "sine")
	_streams["shot_normal"] = _synth_gunshot(false)
	_streams["shot_crit"] = _synth_gunshot(true)
	_streams["empty_click"] = _synth_click(0.045, 920.0, 420.0, 0.40)
	_streams["reload"] = _synth_reload()
	_streams["interact"] = _synth_tone(0.12, 540.0, 760.0, 0.28, "triangle")
	_streams["tape_play"] = _synth_tape_play()
	_streams["player_hurt"] = _synth_hurt()
	_streams["anomaly_hit"] = _synth_anomaly_hit()
	_streams["anomaly_dissolve"] = _synth_anomaly_dissolve()
	_streams["ui_click"] = _synth_click(0.035, 760.0, 540.0, 0.24)
	_streams["ui_rotate"] = _synth_tone(0.055, 420.0, 560.0, 0.22, "triangle")
	_streams["ui_error"] = _synth_tone(0.10, 175.0, 120.0, 0.28, "saw")
	_streams["ui_heal"] = _synth_heal()
	_streams["door_locked"] = _synth_door_locked()
	_streams["door_unlock"] = _synth_door_unlock()
	_streams["ambient_drone"] = _synth_ambient_drone()


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var count: int = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var s: float = clampf(samples[i], -1.0, 1.0)
		var v: int = int(round(s * 32767.0))
		bytes.encode_s16(i * 2, v)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	return wav


func _wave_sample(phase: float, kind: String) -> float:
	match kind:
		"sine":
			return sin(phase * TAU)
		"triangle":
			var p: float = fposmod(phase, 1.0)
			return 4.0 * absf(p - 0.5) - 1.0
		"saw":
			var p: float = fposmod(phase, 1.0)
			return 2.0 * p - 1.0
		"square":
			return 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
	return sin(phase * TAU)


func _synth_tone(dur: float, f0: float, f1: float, amp: float, kind: String) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(f0, f1, t)
		phase += freq / float(SAMPLE_RATE)
		var env: float = sin(minf(1.0, t * 14.0) * PI * 0.5) * pow(1.0 - t, 1.6)
		buf[i] = _wave_sample(phase, kind) * env * amp
	return _make_wav(buf)


func _synth_click(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(f0, f1, t)
		phase += freq / float(SAMPLE_RATE)
		var env: float = exp(-t * 10.0)
		var noise: float = _rng.randf_range(-0.35, 0.35)
		buf[i] = (_wave_sample(phase, "square") * 0.65 + noise) * env * amp
	return _make_wav(buf)


func _synth_footstep() -> AudioStreamWAV:
	var dur: float = 0.075
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(130.0, 58.0, t)
		phase += freq / float(SAMPLE_RATE)
		var n: float = _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.25)
		var env: float = exp(-t * 8.5)
		buf[i] = (sin(phase * TAU) * 0.55 + lp * 0.45) * env * 0.35
	return _make_wav(buf)


func _synth_gunshot(critical: bool) -> AudioStreamWAV:
	var dur: float = 0.26 if critical else 0.21
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var f0: float = 165.0 if critical else 220.0
		var freq: float = lerpf(f0, 38.0, pow(t, 0.45))
		phase += freq / float(SAMPLE_RATE)
		var noise: float = _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.32 if critical else 0.45)
		var snap: float = exp(-t * 42.0) * (0.95 if critical else 0.75)
		var body: float = exp(-t * 9.0) * (sin(phase * TAU) * 0.65 + lp * 0.60)
		buf[i] = clampf((snap * noise + body) * 0.75, -1.0, 1.0)
	return _make_wav(buf)


func _synth_reload() -> AudioStreamWAV:
	var dur: float = 0.30
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var env: float = 0.0
		var freq: float = 540.0
		if sec < 0.06:
			env = exp(-sec * 48.0)
			freq = 480.0
		elif sec >= 0.11 and sec < 0.18:
			env = exp(-(sec - 0.11) * 44.0)
			freq = 690.0
		elif sec >= 0.20:
			env = exp(-(sec - 0.20) * 38.0)
			freq = 860.0
		phase += freq / float(SAMPLE_RATE)
		buf[i] = (_wave_sample(phase, "triangle") * 0.7 + _rng.randf_range(-0.2, 0.2)) * env * 0.42
	return _make_wav(buf)


func _synth_tape_play() -> AudioStreamWAV:
	var dur: float = 0.34
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(280.0, 410.0, minf(1.0, t * 2.5))
		phase += freq / float(SAMPLE_RATE)
		var clunk: float = exp(-t * 36.0) * _rng.randf_range(-0.6, 0.6)
		var hum: float = sin(phase * TAU) * 0.22 * (1.0 - t)
		var hiss: float = _rng.randf_range(-0.08, 0.08) * (1.0 - t * 0.5)
		buf[i] = clampf(clunk + hum + hiss, -1.0, 1.0)
	return _make_wav(buf)


func _synth_hurt() -> AudioStreamWAV:
	var dur: float = 0.24
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p1: float = 0.0
	var p2: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		p1 += lerpf(120.0, 44.0, t) / float(SAMPLE_RATE)
		p2 += lerpf(185.0, 61.0, t) / float(SAMPLE_RATE)
		var env: float = exp(-t * 7.0)
		buf[i] = (_wave_sample(p1, "saw") * 0.55 + _wave_sample(p2, "square") * 0.25 + _rng.randf_range(-0.3, 0.3)) * env * 0.52
	return _make_wav(buf)


func _synth_anomaly_hit() -> AudioStreamWAV:
	var dur: float = 0.16
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		phase += lerpf(320.0, 88.0, t) / float(SAMPLE_RATE)
		var env: float = exp(-t * 10.0)
		buf[i] = (_wave_sample(phase, "saw") * 0.45 + _rng.randf_range(-0.55, 0.55)) * env * 0.48
	return _make_wav(buf)


func _synth_anomaly_dissolve() -> AudioStreamWAV:
	var dur: float = 0.55
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		phase += lerpf(420.0, 46.0, pow(t, 0.7)) / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 1.4)
		buf[i] = (sin(phase * TAU) * 0.4 + _rng.randf_range(-0.35, 0.35)) * env * 0.45
	return _make_wav(buf)


func _synth_heal() -> AudioStreamWAV:
	var dur: float = 0.22
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p1: float = 0.0
	var p2: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		p1 += 523.25 / float(SAMPLE_RATE)
		p2 += 659.25 / float(SAMPLE_RATE)
		var env: float = sin(minf(1.0, t * 8.0) * PI * 0.5) * pow(1.0 - t, 1.4)
		var mix: float = sin(p1 * TAU) * 0.5 + (sin(p2 * TAU) * 0.5 if t > 0.35 else 0.0)
		buf[i] = mix * env * 0.32
	return _make_wav(buf)


func _synth_door_locked() -> AudioStreamWAV:
	var dur: float = 0.18
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-sec * 30.0) if sec < 0.08 else exp(-(sec - 0.09) * 32.0)
		phase += 155.0 / float(SAMPLE_RATE)
		buf[i] = (_wave_sample(phase, "square") * 0.6 + _rng.randf_range(-0.2, 0.2)) * env * 0.35
	return _make_wav(buf)


func _synth_door_unlock() -> AudioStreamWAV:
	var dur: float = 0.40
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p1: float = 0.0
	var p2: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		p1 += 440.0 / float(SAMPLE_RATE)
		p2 += 659.25 / float(SAMPLE_RATE)
		var latch: float = exp(-t * 36.0) * _rng.randf_range(-0.5, 0.5)
		var chime: float = (sin(p1 * TAU) * 0.4 + sin(p2 * TAU) * 0.4) * pow(1.0 - t, 1.5)
		buf[i] = clampf(latch + chime * 0.55, -1.0, 1.0)
	return _make_wav(buf)


func _synth_ambient_drone() -> AudioStreamWAV:
	var dur: float = 2.0
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		# Frequências múltiplas exatas de 0.5Hz para loop perfeito sem clique
		var s1: float = sin(TAU * 55.0 * sec) * 0.35
		var s2: float = sin(TAU * 82.5 * sec) * 0.20
		var s3: float = sin(TAU * 110.5 * sec) * 0.08
		var mod: float = 0.75 + 0.25 * sin(TAU * 0.5 * sec)
		buf[i] = (s1 + s2 + s3) * mod * 0.30
	return _make_wav(buf, true)
