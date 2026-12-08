class_name PlayerController
extends Node2D

const MAX_SPEED_WALK: float = 76.0
const MAX_SPEED_AIM: float = 34.0
const ACCEL: float = 620.0
const FRICTION: float = 780.0
const TURN_DRAG: float = 0.85
const COLLISION_RADIUS: float = 0.24

var gx: float = 2.5
var gy: float = 2.5
var vel: Vector2 = Vector2.ZERO
var aim_angle: float = 0.4
var step_phase: float = 0.0
var _last_step_sign: int = 1
var hit_flash: float = 0.0
var muzzle_flash_timer: float = 0.0

var _frames: Dictionary = {}
var _sprite: Sprite2D = null
var _arm_overlay: Node2D = null
var _halo_light: PointLight2D = null
var _flashlight: PointLight2D = null
var _muzzle_light: PointLight2D = null


func _ready() -> void:
	_frames = PixelArtFactory.make_miriam_frames()

	_sprite = Sprite2D.new()
	_sprite.name = "BodySprite"
	_sprite.centered = false
	_sprite.offset = Vector2(-12, -29)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	_arm_overlay = _MiriamArmOverlay.new(self)
	_arm_overlay.name = "ArmOverlay"
	add_child(_arm_overlay)

	var radial_tex: ImageTexture = PixelArtFactory.make_radial_light_tex(128)
	var cone_tex: ImageTexture = PixelArtFactory.make_flashlight_cone_tex(384, 0.44)

	_halo_light = PointLight2D.new()
	_halo_light.name = "PersonalHalo"
	_halo_light.texture = radial_tex
	_halo_light.texture_scale = 0.72
	_halo_light.color = Color("#dce6ff")
	_halo_light.energy = 0.68
	_halo_light.position = Vector2(0, -10)
	add_child(_halo_light)

	_flashlight = PointLight2D.new()
	_flashlight.name = "FlashlightCone"
	_flashlight.texture = cone_tex
	_flashlight.texture_scale = 1.0
	_flashlight.color = Color("#fff0c4")
	_flashlight.energy = 1.28
	_flashlight.position = Vector2(0, -12)
	add_child(_flashlight)

	_muzzle_light = PointLight2D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.texture = radial_tex
	_muzzle_light.texture_scale = 1.15
	_muzzle_light.color = Color("#ffb357")
	_muzzle_light.energy = 0.0
	_muzzle_light.position = Vector2(0, -12)
	add_child(_muzzle_light)

	reset_to_spawn()


func reset_to_spawn() -> void:
	gx = 2.5
	gy = 2.5
	vel = Vector2.ZERO
	aim_angle = 0.4
	step_phase = 0.0
	_last_step_sign = 1
	hit_flash = 0.0
	muzzle_flash_timer = 0.0
	position = IsoMath.grid_to_iso(gx, gy)
	_refresh_visuals()


func trigger_hit_flash() -> void:
	hit_flash = 0.25


func trigger_muzzle_flash() -> void:
	muzzle_flash_timer = 0.08


func get_muzzle_world_pos() -> Vector2:
	return position + Vector2(cos(aim_angle) * 10.0, -10.0 + sin(aim_angle) * 6.0)


func step_simulation(input_vec: Vector2, is_aiming: bool, door_unlocked: bool, delta: float) -> float:
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
	if muzzle_flash_timer > 0.0:
		muzzle_flash_timer = maxf(0.0, muzzle_flash_timer - delta)

	# Mira direcional apontando ao cursor no espaço do mundo
	var mouse_world: Vector2 = get_global_mouse_position()
	var aim_origin: Vector2 = position + Vector2(0.0, -11.0)
	aim_angle = atan2(mouse_world.y - aim_origin.y, mouse_world.x - aim_origin.x)

	# Peso corporal na movimentação (TLOU / RE / Eastward)
	var in_dir: Vector2 = input_vec.normalized() if input_vec.length() > 0.01 else Vector2.ZERO
	var max_speed: float = MAX_SPEED_AIM if is_aiming else MAX_SPEED_WALK

	if in_dir != Vector2.ZERO:
		if vel.length() > 8.0 and vel.normalized().dot(in_dir) < -0.35:
			vel *= TURN_DRAG
		vel += in_dir * ACCEL * delta
		if vel.length() > max_speed:
			vel = vel.normalized() * max_speed
	else:
		var spd: float = vel.length()
		if spd > 0.0:
			var next_spd: float = maxf(0.0, spd - FRICTION * delta)
			vel = (vel / spd) * next_spd

	var cur_speed: float = vel.length()
	if cur_speed > 5.0:
		step_phase += delta * (6.0 if is_aiming else 10.0)
		var cur_sign: int = 1 if sin(step_phase) >= 0.0 else -1
		if cur_sign != _last_step_sign:
			_last_step_sign = cur_sign
			AudioSynth.play("footstep", -13.0 if is_aiming else -9.0, randf_range(0.92, 1.08))

	# Colisão deslizante em eixo X e Y no mundo isométrico
	var p_iso: Vector2 = IsoMath.grid_to_iso(gx, gy)
	var next_iso_x: float = p_iso.x + vel.x * delta
	var next_iso_y: float = p_iso.y + vel.y * delta

	var cand_x: Vector2 = IsoMath.iso_to_grid(Vector2(next_iso_x, p_iso.y))
	if not IsoMath.is_solid_box(cand_x.x, cand_x.y, COLLISION_RADIUS, door_unlocked):
		gx = cand_x.x
		gy = cand_x.y

	var p_after_x: Vector2 = IsoMath.grid_to_iso(gx, gy)
	var cand_y: Vector2 = IsoMath.iso_to_grid(Vector2(p_after_x.x, next_iso_y))
	if not IsoMath.is_solid_box(cand_y.x, cand_y.y, COLLISION_RADIUS, door_unlocked):
		gx = cand_y.x
		gy = cand_y.y

	position = IsoMath.grid_to_iso(gx, gy)
	_refresh_visuals()
	return cur_speed


func _refresh_visuals() -> void:
	var dir_name: String = "down"
	var ca: float = cos(aim_angle)
	var sa: float = sin(aim_angle)
	if absf(ca) > absf(sa) * 1.15:
		dir_name = "right" if ca >= 0.0 else "left"
	else:
		dir_name = "down" if sa >= 0.0 else "up"

	var step_idx: int = 0
	if vel.length() > 6.0:
		step_idx = 1 if sin(step_phase) >= 0.0 else -1

	var flash_key: String = "f" if hit_flash > 0.0 else "n"
	var frame_key: String = "%s_%d_%s" % [dir_name, step_idx, flash_key]
	_sprite.texture = _frames.get(frame_key, _frames["down_0_n"])

	_flashlight.enabled = GameState.flashlight_on
	_flashlight.rotation = aim_angle

	if muzzle_flash_timer > 0.0:
		_muzzle_light.energy = 1.9 * (muzzle_flash_timer / 0.08)
		_muzzle_light.position = Vector2(cos(aim_angle) * 10.0, -12.0 + sin(aim_angle) * 6.0)
	else:
		_muzzle_light.energy = 0.0

	_arm_overlay.queue_redraw()


class _MiriamArmOverlay extends Node2D:
	var _owner_player: PlayerController

	func _init(owner_player: PlayerController) -> void:
		_owner_player = owner_player

	func _draw() -> void:
		if _owner_player == null:
			return
		var bob: float = sin(_owner_player.step_phase) if _owner_player.vel.length() > 6.0 else 0.0
		var ax: float = roundf(cos(_owner_player.aim_angle) * 7.0)
		var ay: float = roundf(sin(_owner_player.aim_angle) * 4.0)
		draw_rect(
			Rect2(roundf(ax * 0.4) - 1.0, -14.0 + bob + roundf(ay * 0.4), 3.0, 3.0),
			PixelArtFactory.MIRIAM_COAT
		)
		var tip_col: Color = Color("#b8c2d1") if GameState.is_aiming else (PixelArtFactory.TUNGSTEN if GameState.flashlight_on else Color("#4a5568"))
		draw_rect(
			Rect2(ax - 1.0, -14.0 + bob + ay, 3.0, 2.0),
			tip_col
		)
		if _owner_player.muzzle_flash_timer > 0.0:
			var mx: float = roundf(cos(_owner_player.aim_angle) * 11.0)
			var my: float = roundf(-12.0 + sin(_owner_player.aim_angle) * 6.0)
			draw_rect(Rect2(mx - 3.0, my - 3.0, 6.0, 6.0), Color(1.0, 0.82, 0.40, 0.85))
