class_name WarehousePlayer
extends Node2D

signal footstep_emitted(world_pos: Vector2, noise_radius: float, stealth: bool)
signal shot_fired(origin: Vector2, angle: float, focus: float, is_crit: bool)
signal knife_slashed(origin: Vector2, angle: float)
signal stats_changed

const SPEED_WALK: float = 86.0
const SPEED_SPRINT: float = 128.0
const SPEED_CROUCH: float = 44.0
const SPEED_AIM: float = 38.0
const ACCEL: float = 720.0
const FRICTION: float = 860.0
const ISO_Y_COMPENSATION: float = 0.72
const CORNER_NUDGE_PX: float = 6.0
const COLLISION_RADIUS: float = 0.22

# Mira cadenciada: fecha ao longo de 0.85s parado ate Foco Critico (2x dano)
const AIM_CONVERGE_STILL: float = 1.0 / 0.85
const AIM_CONVERGE_MOVING: float = 0.36
const AIM_DECAY: float = 2.1
const AIM_SHOT_PENALTY: float = 0.65
const CRIT_THRESHOLD: float = 0.95
const RELOAD_DURATION: float = 1.2
const KNIFE_COOLDOWN: float = 0.42

const CELL_W: int = 64
const CELL_H: int = 64
const PIVOT_X: int = 32
const PIVOT_Y: int = 60
const AIM_ORIGIN_Y: float = -24.0

const DEFAULT_ANIMS: Dictionary = {
	"walk_front": {"row": 0, "start_col": 0, "frames": 8, "fps": 10.0, "footstep_frames": [1, 5]},
	"walk_back": {"row": 1, "start_col": 0, "frames": 8, "fps": 10.0, "footstep_frames": [1, 5]},
	"idle_front": {"row": 2, "start_col": 0, "frames": 4, "fps": 4.5, "footstep_frames": []},
	"aim_front": {"row": 2, "start_col": 4, "frames": 2, "fps": 3.5, "footstep_frames": []},
	"idle_back": {"row": 3, "start_col": 0, "frames": 4, "fps": 4.5, "footstep_frames": []},
	"aim_back": {"row": 3, "start_col": 4, "frames": 2, "fps": 3.5, "footstep_frames": []},
}

var hp: int = 100
var max_hp: int = 100
var ammo_mag: int = 4
var mag_cap: int = 6
var ammo_reserve: int = 2
var medkits: int = 1
var has_door_key: bool = false

var gx: float = 2.0
var gy: float = 2.8
var vel: Vector2 = Vector2.ZERO
var aim_angle: float = 0.48
var is_aiming: bool = false
var is_crouching: bool = false
var is_sprinting: bool = false
var is_scavenging: bool = false
var flashlight_on: bool = true
var focus: float = 0.0
var reload_timer: float = 0.0
var knife_timer: float = 0.0
var knife_fx_timer: float = 0.0
var hit_flash_timer: float = 0.0
var muzzle_flash_timer: float = 0.0
var hitstop_timer: float = 0.0

# Input buffer (guarda de hitstop executa ANTES de consumir comandos — ERR-002)
var _buffered_fire: float = 0.0
var _buffered_knife: float = 0.0
var _touch_move_vec: Vector2 = Vector2.ZERO
var _touch_aim_held: bool = false

var _anims: Dictionary = {}
var _meta: Dictionary = {}
var _current_anim: String = "idle_front"
var _current_frame: int = 0
var _anim_time: float = 0.0
var _flip_h: bool = false
var _last_step_frame: int = -1
var _step_count: int = 0
var _uses_normal_map: bool = false
var _was_crit_locked: bool = false

var _cast_shadow: Node2D = null
var _sprite: Sprite2D = null
var _flash_mat: ShaderMaterial = null
var _overlay: Node2D = null
var _halo_light: PointLight2D = null
var _flashlight: PointLight2D = null
var _muzzle_light: PointLight2D = null


func _ready() -> void:
	_load_metadata()

	_cast_shadow = _CastShadow.new()
	_cast_shadow.name = "CastShadow"
	_cast_shadow.z_index = -1
	add_child(_cast_shadow)

	_sprite = Sprite2D.new()
	_sprite.name = "BodySprite"
	_sprite.centered = false
	_sprite.offset = Vector2(-PIVOT_X, -PIVOT_Y)
	_sprite.scale = Vector2.ONE
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(0, 0, CELL_W, CELL_H)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = _build_texture()

	var sh: Shader = load("res://shaders/hit_flash.gdshader") as Shader
	if sh != null:
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = sh
		_flash_mat.set_shader_parameter("flash_amount", 0.0)
		_flash_mat.set_shader_parameter("flash_color", Color("#ff5468"))
		_sprite.material = _flash_mat
	add_child(_sprite)

	_overlay = _WeaponAndKnifeFx.new(self)
	_overlay.name = "WeaponFx"
	add_child(_overlay)

	var radial := _make_radial_tex(160)
	var cone := _make_cone_tex(420, 0.44)

	_halo_light = PointLight2D.new()
	_halo_light.name = "PersonalHalo"
	_halo_light.texture = radial
	_halo_light.texture_scale = 0.95
	_halo_light.color = Color("#dce7ff")
	_halo_light.energy = 0.72
	_halo_light.height = 38.0
	_halo_light.position = Vector2(0, -24)
	add_child(_halo_light)

	_flashlight = PointLight2D.new()
	_flashlight.name = "FlashlightCone"
	_flashlight.texture = cone
	_flashlight.texture_scale = 1.05
	_flashlight.color = Color("#fff2cc")
	_flashlight.energy = 1.42
	_flashlight.height = 28.0
	_flashlight.position = Vector2(0, AIM_ORIGIN_Y)
	add_child(_flashlight)

	_muzzle_light = PointLight2D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.texture = radial
	_muzzle_light.texture_scale = 1.25
	_muzzle_light.color = Color("#ffb65c")
	_muzzle_light.energy = 0.0
	_muzzle_light.height = 28.0
	_muzzle_light.position = Vector2(0, AIM_ORIGIN_Y)
	add_child(_muzzle_light)

	reset_player()


func _notification(what: int) -> void:
	# PREV-003: reset seguro de todos os inputs ao perder foco / pausar janela
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		clear_held_inputs()


func clear_held_inputs() -> void:
	is_aiming = false
	is_sprinting = false
	_touch_move_vec = Vector2.ZERO
	_touch_aim_held = false
	_buffered_fire = 0.0
	_buffered_knife = 0.0


func _load_metadata() -> void:
	_anims = DEFAULT_ANIMS.duplicate(true)
	var path := "res://assets/sprites/player_iso.json"
	var parsed: Variant = null
	var res: Resource = ResourceLoader.load(path)
	if res is JSON:
		parsed = (res as JSON).data
	elif FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		_meta = parsed as Dictionary
		var la: Variant = _meta.get("animations", null)
		if typeof(la) == TYPE_DICTIONARY:
			for k in (la as Dictionary).keys():
				_anims[String(k)] = (la as Dictionary)[k]


func _build_texture() -> Texture2D:
	var diff: Texture2D = load("res://assets/sprites/player_iso.png") as Texture2D
	var norm: Texture2D = load("res://assets/sprites/player_iso_n.png") as Texture2D
	if diff != null and norm != null:
		var ct := CanvasTexture.new()
		ct.diffuse_texture = diff
		ct.normal_texture = norm
		ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_uses_normal_map = true
		return ct
	_uses_normal_map = false
	return diff


func reset_player() -> void:
	hp = max_hp
	ammo_mag = 4
	ammo_reserve = 2
	medkits = 1
	has_door_key = false
	gx = 2.0
	gy = 2.9
	vel = Vector2.ZERO
	aim_angle = 0.45
	is_aiming = false
	is_crouching = false
	is_sprinting = false
	is_scavenging = false
	flashlight_on = true
	focus = 0.0
	reload_timer = 0.0
	knife_timer = 0.0
	knife_fx_timer = 0.0
	hit_flash_timer = 0.0
	muzzle_flash_timer = 0.0
	hitstop_timer = 0.0
	_buffered_fire = 0.0
	_buffered_knife = 0.0
	_current_anim = "idle_front"
	_current_frame = 0
	_anim_time = 0.0
	_flip_h = false
	_last_step_frame = -1
	_step_count = 0
	_was_crit_locked = false
	position = IsoWarehouse.grid_to_iso(gx, gy)
	_refresh_visuals()
	stats_changed.emit()


func set_touch_move(vec: Vector2) -> void:
	_touch_move_vec = vec.limit_length(1.0)


func set_touch_aim(held: bool) -> void:
	_touch_aim_held = held


func queue_fire_input() -> void:
	_buffered_fire = 0.16


func queue_knife_input() -> void:
	_buffered_knife = 0.18


func toggle_crouch() -> void:
	is_crouching = not is_crouching
	if is_crouching:
		is_sprinting = false
	stats_changed.emit()


func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	SfxSynth.play("flashlight_click", -7.0)
	_refresh_visuals()


func start_reload() -> bool:
	if reload_timer > 0.0 or ammo_mag >= mag_cap:
		return false
	if ammo_reserve <= 0:
		SfxSynth.play("empty_click", -6.0)
		return false
	reload_timer = RELOAD_DURATION
	focus = 0.0
	SfxSynth.play("ui_rotate", -6.0)
	stats_changed.emit()
	return true


func use_medkit() -> bool:
	if medkits <= 0 or hp >= max_hp:
		return false
	medkits -= 1
	hp = mini(max_hp, hp + 50)
	SfxSynth.play("heal", -5.0)
	stats_changed.emit()
	return true


func apply_damage(amount: int) -> bool:
	if hp <= 0:
		return false
	hp = maxi(0, hp - amount)
	hit_flash_timer = 0.25
	SfxSynth.play("player_hurt", -4.0)
	stats_changed.emit()
	return hp <= 0


func trigger_hitstop(duration: float) -> void:
	hitstop_timer = maxf(hitstop_timer, duration)


func get_aim_origin_world() -> Vector2:
	return position + Vector2(0.0, AIM_ORIGIN_Y + (4.0 if is_crouching else 0.0))


func get_muzzle_world() -> Vector2:
	return get_aim_origin_world() + Vector2(cos(aim_angle) * 14.0, sin(aim_angle) * 8.0)


func get_spread_deg() -> float:
	var f: float = clampf(focus, 0.0, 1.0)
	return 1.0 + 13.0 * pow(1.0 - f, 1.45)


func is_focus_critical() -> bool:
	return focus >= CRIT_THRESHOLD


func get_current_anim() -> String:
	return _current_anim


func get_current_frame() -> int:
	return _current_frame


func has_normal_map() -> bool:
	return _uses_normal_map


func step_player(input_vec: Vector2, aim_held: bool, sprint_held: bool, delta: float, use_mouse_aim: bool = true) -> void:
	# ERR-002: guarda de hitstop executa ANTES de consumir inputs em buffer!
	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - delta)
		_refresh_visuals()
		return

	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if muzzle_flash_timer > 0.0:
		muzzle_flash_timer = maxf(0.0, muzzle_flash_timer - delta)
	if knife_timer > 0.0:
		knife_timer = maxf(0.0, knife_timer - delta)
	if knife_fx_timer > 0.0:
		knife_fx_timer = maxf(0.0, knife_fx_timer - delta)
	if _buffered_fire > 0.0:
		_buffered_fire = maxf(0.0, _buffered_fire - delta)
	if _buffered_knife > 0.0:
		_buffered_knife = maxf(0.0, _buffered_knife - delta)

	# Recarga com tempo (1.2s)
	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			reload_timer = 0.0
			var need: int = mag_cap - ammo_mag
			var take: int = mini(need, ammo_reserve)
			ammo_mag += take
			ammo_reserve -= take
			SfxSynth.play("reload", -5.0)
			stats_changed.emit()

	# Combina teclado + touch virtual
	var move_in: Vector2 = input_vec if input_vec.length() > 0.05 else _touch_move_vec
	if move_in.length() > 1.0:
		move_in = move_in.normalized()

	is_aiming = (aim_held or _touch_aim_held) and not is_scavenging
	is_sprinting = sprint_held and (not is_aiming) and (not is_crouching) and (not is_scavenging) and move_in.length() > 0.1

	if use_mouse_aim:
		var mouse_world: Vector2 = get_global_mouse_position()
		var orig: Vector2 = get_aim_origin_world()
		aim_angle = atan2(mouse_world.y - orig.y, mouse_world.x - orig.x)
	elif move_in.length() > 0.1:
		aim_angle = atan2(move_in.y * ISO_Y_COMPENSATION, move_in.x)

	# Movimentacao estilo Eastward com compensacao isometrica (0.72 no eixo Y)
	var max_spd: float = SPEED_WALK
	if is_scavenging:
		max_spd = 0.0
	elif is_aiming:
		max_spd = SPEED_AIM
	elif is_crouching:
		max_spd = SPEED_CROUCH
	elif is_sprinting:
		max_spd = SPEED_SPRINT

	if move_in.length() > 0.05 and max_spd > 0.0:
		var iso_dir := Vector2(move_in.x, move_in.y * ISO_Y_COMPENSATION).normalized()
		vel = vel.move_toward(iso_dir * max_spd, ACCEL * delta)
	else:
		vel = vel.move_toward(Vector2.ZERO, FRICTION * delta)

	# Deslizamento + Corner Nudging (+-6px) para nunca agarrar em quinas de caixas/pilares
	var p0: Vector2 = position
	var cand_x := Vector2(p0.x + vel.x * delta, p0.y)
	if not IsoWarehouse.is_blocked_world(cand_x, COLLISION_RADIUS):
		position = cand_x
	elif absf(vel.x) > 8.0:
		for sgn in [-1.0, 1.0]:
			var nudged := Vector2(cand_x.x, p0.y + sgn * CORNER_NUDGE_PX)
			if not IsoWarehouse.is_blocked_world(nudged, COLLISION_RADIUS):
				position = position.lerp(nudged, 0.45)
				break

	var p1: Vector2 = position
	var cand_y := Vector2(p1.x, p1.y + vel.y * delta)
	if not IsoWarehouse.is_blocked_world(cand_y, COLLISION_RADIUS):
		position = cand_y
	elif absf(vel.y) > 8.0:
		for sgn in [-1.0, 1.0]:
			var nudged := Vector2(p1.x + sgn * CORNER_NUDGE_PX, cand_y.y)
			if not IsoWarehouse.is_blocked_world(nudged, COLLISION_RADIUS):
				position = position.lerp(nudged, 0.45)
				break

	var g: Vector2 = IsoWarehouse.iso_to_grid(position)
	gx = g.x
	gy = g.y

	# Mira cadenciada (0.85s parado -> Foco Critico 2x dano)
	var spd: float = vel.length()
	if is_aiming and reload_timer <= 0.0:
		var rate: float = AIM_CONVERGE_STILL if spd < 8.0 else AIM_CONVERGE_MOVING
		focus = minf(1.0, focus + rate * delta)
		if focus >= CRIT_THRESHOLD and not _was_crit_locked:
			_was_crit_locked = true
			SfxSynth.play("focus_lock", -9.0)
	else:
		focus = maxf(0.0, focus - AIM_DECAY * delta)
		if focus < CRIT_THRESHOLD:
			_was_crit_locked = false

	# Consome input buffer (somente fora de hitstop!)
	if _buffered_knife > 0.0 and knife_timer <= 0.0 and not is_scavenging:
		_buffered_knife = 0.0
		_perform_knife()
	elif _buffered_fire > 0.0 and reload_timer <= 0.0 and not is_scavenging:
		_buffered_fire = 0.0
		_perform_fire()

	_advance_animation(spd, delta)
	_refresh_visuals()


func _perform_fire() -> void:
	if ammo_mag <= 0:
		SfxSynth.play("empty_click", -5.0)
		return
	ammo_mag -= 1
	var crit: bool = is_focus_critical()
	var spread_rad: float = deg_to_rad(get_spread_deg())
	var shot_ang: float = aim_angle + randf_range(-spread_rad, spread_rad)
	muzzle_flash_timer = 0.08
	SfxSynth.play("shot_crit" if crit else "shot_normal", -4.0)
	shot_fired.emit(get_muzzle_world(), shot_ang, focus, crit)
	focus = maxf(0.0, focus - AIM_SHOT_PENALTY)
	_was_crit_locked = false
	stats_changed.emit()


func _perform_knife() -> void:
	# PREV-004: faca de emergencia sempre disponivel sem municao (zero softlock!)
	knife_timer = KNIFE_COOLDOWN
	knife_fx_timer = 0.16
	SfxSynth.play("knife_slash", -5.0, randf_range(0.95, 1.08))
	knife_slashed.emit(get_aim_origin_world(), aim_angle)


func _advance_animation(cur_speed: float, delta: float) -> void:
	var look: float = aim_angle if (is_aiming or cur_speed < 6.0) else atan2(vel.y, vel.x)
	var is_back: bool = sin(look) < -0.10
	_flip_h = cos(look) < 0.0

	var next_anim: String = "idle_back" if is_back else "idle_front"
	if cur_speed > 6.5:
		next_anim = "walk_back" if is_back else "walk_front"
	elif is_aiming:
		next_anim = "aim_back" if is_back else "aim_front"

	if next_anim != _current_anim:
		_current_anim = next_anim
		_anim_time = 0.0
		_current_frame = 0
		_last_step_frame = -1

	var cfg: Dictionary = _anims.get(_current_anim, DEFAULT_ANIMS["idle_front"])
	var fcount: int = maxi(1, int(cfg.get("frames", 1)))
	var fps: float = float(cfg.get("fps", 9.0))
	var spd_scale: float = clampf(cur_speed / 84.0, 0.50, 1.45) if _current_anim.begins_with("walk_") else 1.0
	_anim_time += delta * fps * spd_scale
	_current_frame = int(floor(_anim_time)) % fcount

	# Passos sincronizados estritamente nos frames [1, 5] -> poeira + som + raio de ruido!
	var step_frames: Array = cfg.get("footstep_frames", [])
	var on_step: bool = false
	for sf in step_frames:
		if int(sf) == _current_frame:
			on_step = true
			break
	if on_step and _last_step_frame != _current_frame:
		_last_step_frame = _current_frame
		_step_count += 1
		var noise_r: float = 34.0 if is_crouching else (145.0 if is_sprinting else 96.0)
		SfxSynth.play("footstep_stealth" if is_crouching else "footstep", -14.0 if is_crouching else (-6.0 if is_sprinting else -9.0), randf_range(0.92, 1.08))
		footstep_emitted.emit(position, noise_r, is_crouching)
	elif not on_step:
		_last_step_frame = -1


func _refresh_visuals() -> void:
	var cfg: Dictionary = _anims.get(_current_anim, DEFAULT_ANIMS["idle_front"])
	var row: int = int(cfg.get("row", 0))
	var col: int = int(cfg.get("start_col", 0)) + _current_frame

	if _sprite != null:
		_sprite.region_rect = Rect2(col * CELL_W, row * CELL_H, CELL_W, CELL_H)
		_sprite.flip_h = _flip_h
		# Postura agachada sutil (apenas na furtividade ou scavenge real — NUNCA ao inspecionar porta!)
		var crouch_y: float = 4.0 if (is_crouching or is_scavenging) else 0.0
		_sprite.offset = Vector2(-PIVOT_X, -PIVOT_Y + crouch_y)

	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", clampf(hit_flash_timer / 0.25, 0.0, 1.0))

	if _flashlight != null:
		_flashlight.enabled = flashlight_on
		_flashlight.rotation = aim_angle
		_flashlight.position = Vector2(0, AIM_ORIGIN_Y + (4.0 if is_crouching else 0.0))

	if _muzzle_light != null:
		if muzzle_flash_timer > 0.0:
			_muzzle_light.energy = 2.0 * (muzzle_flash_timer / 0.08)
			_muzzle_light.position = Vector2(cos(aim_angle) * 14.0, AIM_ORIGIN_Y + sin(aim_angle) * 8.0)
		else:
			_muzzle_light.energy = 0.0

	if _overlay != null:
		_overlay.z_index = -1 if (_current_anim.ends_with("_back") and sin(aim_angle) < -0.15) else 1
		_overlay.queue_redraw()


static func _make_radial_tex(sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var a: float = pow(clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0), 1.8)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


static func _make_cone_tex(sz: int, half_ang: float) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	var max_r: float = half - 4.0
	for y in range(sz):
		for x in range(sz):
			var dx: float = float(x) + 0.5 - half
			var dy: float = float(y) + 0.5 - half
			var r: float = sqrt(dx * dx + dy * dy)
			if r > max_r:
				continue
			if r < 8.0:
				img.set_pixel(x, y, Color(1, 1, 1, 0.90))
				continue
			var ang: float = absf(atan2(dy, dx))
			if ang > half_ang + 0.08:
				continue
			var af: float = clampf(1.0 - maxf(0.0, ang - half_ang * 0.62) / (half_ang * 0.38 + 0.08), 0.0, 1.0)
			var df: float = clampf(1.0 - r / max_r, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, pow(df, 1.2) * pow(af, 1.35)))
	return ImageTexture.create_from_image(img)


class _CastShadow extends Node2D:
	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in range(14):
			var a: float = (float(i) / 14.0) * TAU
			pts.append(Vector2(cos(a) * 11.0 + 3.0, sin(a) * 5.0 + 1.0))
		draw_colored_polygon(pts, Color(0.02, 0.03, 0.06, 0.52))


class _WeaponAndKnifeFx extends Node2D:
	var _p: WarehousePlayer
	func _init(p: WarehousePlayer) -> void:
		_p = p

	func _draw() -> void:
		if _p == null:
			return
		var oy: float = AIM_ORIGIN_Y + (4.0 if _p.is_crouching else 0.0)
		var ax: float = roundf(cos(_p.aim_angle) * 10.0)
		var ay: float = roundf(sin(_p.aim_angle) * 6.0)
		if _p.is_aiming:
			draw_rect(Rect2(roundf(ax * 0.5) - 1.0, oy + roundf(ay * 0.5) - 1.0, 3.0, 3.0), Color("#5a684a"))
			draw_rect(Rect2(ax - 1.0, oy + ay - 1.0, 4.0, 2.0), Color("#c6d0e0"))
		elif _p.flashlight_on:
			draw_rect(Rect2(roundf(ax * 0.85) - 1.0, oy + roundf(ay * 0.85), 2.0, 2.0), Color("#fff2cc"))
		if _p.muzzle_flash_timer > 0.0:
			var mx: float = roundf(cos(_p.aim_angle) * 15.0)
			var my: float = roundf(oy + sin(_p.aim_angle) * 8.0)
			draw_rect(Rect2(mx - 4.0, my - 4.0, 8.0, 8.0), Color(1.0, 0.84, 0.42, 0.90))
		# Arco de corte da faca de emergencia!
		if _p.knife_fx_timer > 0.0:
			var t: float = _p.knife_fx_timer / 0.16
			var arc_col := Color(0.92, 0.96, 1.0, t * 0.88)
			var prev := Vector2.ZERO
			for i in range(9):
				var frac: float = float(i) / 8.0 - 0.5
				var ang: float = _p.aim_angle + frac * 1.35
				var pt := Vector2(cos(ang) * 28.0, oy + sin(ang) * 16.0)
				if i > 0:
					draw_line(prev.round(), pt.round(), arc_col, 2.0)
				prev = pt
