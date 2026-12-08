extends Node2D

## Mira Cadenciada (Paced Aiming) system & diegetic world-space reticle/FX renderer.
## Hold Aim -> spread converges slowly while moving, quickly while holding steady.
## Focus >= 0.88 unlocks Trava Cadenciada (pinpoint accuracy, 1.8x crit, guaranteed stagger).

signal lock_acquired()

const LOCK_THRESHOLD: float = 0.88
const MAX_SPREAD_DEG: float = 13.5
const MIN_SPREAD_DEG: float = 0.6

var is_aiming: bool = false
var is_reloading: bool = false
var reload_progress: float = 0.0
var focus: float = 0.0
var aim_world_pos: Vector2 = Vector2.ZERO
var muzzle_world_pos: Vector2 = Vector2.ZERO

var _was_locked: bool = false
var _recoil_flash: float = 0.0
var _tracers: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _time: float = 0.0


func _ready() -> void:
	z_index = 90
	z_as_relative = false


func is_locked() -> bool:
	return is_aiming and not is_reloading and focus >= LOCK_THRESHOLD


func get_spread_radians() -> float:
	var t: float = 1.0 - clampf(focus, 0.0, 1.0)
	var deg: float = lerpf(MIN_SPREAD_DEG, MAX_SPREAD_DEG, t * t)
	return deg_to_rad(deg)


func update_aim(delta: float, aiming: bool, move_ratio: float, muzzle_pos: Vector2, cursor_world: Vector2, reloading: bool, reload_t: float) -> void:
	_time += delta
	is_aiming = aiming
	is_reloading = reloading
	reload_progress = reload_t
	muzzle_world_pos = muzzle_pos
	aim_world_pos = cursor_world
	_recoil_flash = maxf(0.0, _recoil_flash - delta * 6.0)

	if is_aiming and not is_reloading:
		if move_ratio < 0.12:
			# Steady stance: crisp deliberate convergence (~0.95s to lock)
			focus = minf(1.0, focus + delta * 0.96)
		else:
			# Moving while aiming slows & caps focus below sweet-spot lock, rewarding deliberate stops
			var moving_cap: float = 0.72
			if focus < moving_cap:
				focus = minf(moving_cap, focus + delta * 0.34)
			else:
				focus = maxf(moving_cap, focus - delta * 0.42)
	else:
		focus = maxf(0.0, focus - delta * 2.4)

	var now_locked: bool = is_locked()
	if now_locked and not _was_locked:
		GameState.play_sfx("aim_lock", -6.0)
		lock_acquired.emit()
	_was_locked = now_locked

	# Update bullet tracers & floating feedback popups
	for i in range(_tracers.size() - 1, -1, -1):
		_tracers[i]["life"] = float(_tracers[i]["life"]) - delta
		if float(_tracers[i]["life"]) <= 0.0:
			_tracers.remove_at(i)

	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["life"] = float(_popups[i]["life"]) - delta
		_popups[i]["pos"] = Vector2(_popups[i]["pos"]) + Vector2(0.0, -14.0 * delta)
		if float(_popups[i]["life"]) <= 0.0:
			_popups.remove_at(i)

	queue_redraw()


func apply_recoil() -> void:
	focus = maxf(0.08, focus - 0.62)
	_was_locked = false
	_recoil_flash = 1.0
	queue_redraw()


func spawn_tracer(from_pos: Vector2, to_pos: Vector2, is_crit: bool) -> void:
	_tracers.append({
		"from": from_pos,
		"to": to_pos,
		"crit": is_crit,
		"life": 0.14 if is_crit else 0.09,
		"max_life": 0.14 if is_crit else 0.09,
	})


func spawn_popup(world_pos: Vector2, text: String, color: Color) -> void:
	_popups.append({
		"pos": world_pos,
		"text": text,
		"color": color,
		"life": 0.75,
		"max_life": 0.75,
	})


func _draw() -> void:
	# Bullet tracers & impact flashes
	for tr in _tracers:
		var a: float = clampf(float(tr["life"]) / float(tr["max_life"]), 0.0, 1.0)
		var col: Color = Color(0.70, 0.96, 0.88, a) if bool(tr["crit"]) else Color(0.98, 0.82, 0.50, a * 0.85)
		var width: float = 1.8 if bool(tr["crit"]) else 1.1
		draw_line(tr["from"], tr["to"], col, width)
		draw_circle(tr["to"], 3.5 * a if bool(tr["crit"]) else 2.0 * a, col)

	# Floating combat feedback (CRÍTICO / STAGGER)
	var font: Font = ThemeDB.fallback_font
	for pop in _popups:
		var a: float = clampf(float(pop["life"]) / float(pop["max_life"]), 0.0, 1.0)
		var col: Color = pop["color"]
		col.a = a
		var p: Vector2 = IsoMath.snap_pixel(pop["pos"])
		draw_string(font, p + Vector2(-18, 1), str(pop["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.03, 0.04, 0.06, a))
		draw_string(font, p + Vector2(-19, 0), str(pop["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)

	if GameState.is_world_paused():
		return

	var cursor: Vector2 = IsoMath.snap_pixel(aim_world_pos)

	# Reload progress ring even when not aiming
	if is_reloading:
		draw_arc(cursor, 9.0, -PI * 0.5, -PI * 0.5 + TAU * reload_progress, 24, Color(0.95, 0.74, 0.42, 0.92), 1.6)
		draw_string(font, cursor + Vector2(-24, -13), "RECARREGANDO", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.95, 0.78, 0.48, 0.95))
		return

	if not is_aiming:
		# Subtle minimal exploration cursor crosshair
		var idle_col := Color(0.75, 0.84, 0.84, 0.48)
		draw_line(cursor + Vector2(-4, 0), cursor + Vector2(-2, 0), idle_col, 1.0)
		draw_line(cursor + Vector2(2, 0), cursor + Vector2(4, 0), idle_col, 1.0)
		draw_line(cursor + Vector2(0, -4), cursor + Vector2(0, -2), idle_col, 1.0)
		draw_line(cursor + Vector2(0, 2), cursor + Vector2(0, 4), idle_col, 1.0)
		return

	# Active Mira Cadenciada sightline + converging brackets
	var locked: bool = is_locked()
	var line_col: Color = Color(0.44, 0.85, 0.73, 0.42) if locked else Color(0.92, 0.68, 0.36, 0.16 + focus * 0.20)
	draw_line(muzzle_world_pos, cursor, line_col, 1.0)

	# Dynamic bracket radius converges from 15px down to 4px on Trava Cadenciada
	var spread_px: float = lerpf(15.0, 4.0, focus) + _recoil_flash * 5.0
	var jitter := Vector2.ZERO
	if not locked:
		var j_amp: float = (1.0 - focus) * 1.4
		jitter = Vector2(sin(_time * 19.0) * j_amp, cos(_time * 23.0) * j_amp)
	var c: Vector2 = IsoMath.snap_pixel(cursor + jitter)

	var ret_col: Color = Color(0.48, 0.94, 0.80, 0.98) if locked else Color(0.96, 0.74, 0.42, 0.72 + focus * 0.25)
	var arm: float = 4.0

	# 4 corner Signalis/RE-style aiming brackets
	var s: float = roundf(spread_px)
	# Top-left
	draw_line(c + Vector2(-s, -s), c + Vector2(-s + arm, -s), ret_col, 1.2)
	draw_line(c + Vector2(-s, -s), c + Vector2(-s, -s + arm), ret_col, 1.2)
	# Top-right
	draw_line(c + Vector2(s, -s), c + Vector2(s - arm, -s), ret_col, 1.2)
	draw_line(c + Vector2(s, -s), c + Vector2(s, -s + arm), ret_col, 1.2)
	# Bottom-left
	draw_line(c + Vector2(-s, s), c + Vector2(-s + arm, s), ret_col, 1.2)
	draw_line(c + Vector2(-s, s), c + Vector2(-s, s - arm), ret_col, 1.2)
	# Bottom-right
	draw_line(c + Vector2(s, s), c + Vector2(s - arm, s), ret_col, 1.2)
	draw_line(c + Vector2(s, s), c + Vector2(s, s - arm), ret_col, 1.2)

	# Center dot + cadence lock arc
	draw_circle(c, 1.4 if locked else 1.0, ret_col)
	draw_arc(c, s + 3.5, -PI * 0.5, -PI * 0.5 + TAU * focus, 24, Color(ret_col.r, ret_col.g, ret_col.b, 0.45), 1.0)
	if locked:
		draw_string(font, c + Vector2(-16, -s - 7), "TRAVADA", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.55, 0.96, 0.84, 0.95))
