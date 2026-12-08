class_name PlayerController
extends Node2D

signal footstep_triggered(world_pos: Vector2)

const MAX_SPEED_WALK: float = 76.0
const MAX_SPEED_AIM: float = 34.0
const ACCEL: float = 620.0
const FRICTION: float = 780.0
const TURN_DRAG: float = 0.85
const COLLISION_RADIUS: float = 0.24
const CORNER_NUDGE_TILES: float = 0.14

const SPRITE_DIFFUSE_PATH: String = "res://assets/sprites/player_iso.png"
const SPRITE_NORMAL_PATH: String = "res://assets/sprites/player_iso_n.png"
const SPRITE_META_PATH: String = "res://assets/sprites/player_iso.json"
const HIT_FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"

const CELL_W: int = 64
const CELL_H: int = 64
const PIVOT_X: int = 32
const PIVOT_Y: int = 60
const AIM_ORIGIN_Y: float = -19.0

const DEFAULT_ANIMS: Dictionary = {
	"walk_front": {"row": 0, "start_col": 0, "frames": 8, "fps": 10.0, "footstep_frames": [1, 5]},
	"walk_back": {"row": 1, "start_col": 0, "frames": 8, "fps": 10.0, "footstep_frames": [1, 5]},
	"idle_front": {"row": 2, "start_col": 0, "frames": 4, "fps": 4.5, "footstep_frames": []},
	"aim_front": {"row": 2, "start_col": 4, "frames": 2, "fps": 3.5, "footstep_frames": []},
	"idle_back": {"row": 3, "start_col": 0, "frames": 4, "fps": 4.5, "footstep_frames": []},
	"aim_back": {"row": 3, "start_col": 4, "frames": 2, "fps": 3.5, "footstep_frames": []},
}

var gx: float = 2.5
var gy: float = 2.5
var vel: Vector2 = Vector2.ZERO
var aim_angle: float = 0.4
var step_phase: float = 0.0
var hit_flash: float = 0.0
var muzzle_flash_timer: float = 0.0

var _sprite_meta: Dictionary = {}
var _anims: Dictionary = {}
var _current_anim: String = "idle_front"
var _current_frame: int = 0
var _anim_time: float = 0.0
var _flip_h: bool = false
var _last_footstep_frame: int = -1
var _footstep_count: int = 0
var _uses_canvas_texture: bool = false

var _cast_shadow: Node2D = null
var _sprite: Sprite2D = null
var _flash_mat: ShaderMaterial = null
var _arm_overlay: Node2D = null
var _halo_light: PointLight2D = null
var _flashlight: PointLight2D = null
var _muzzle_light: PointLight2D = null


func _ready() -> void:
	_load_sprite_metadata()

	_cast_shadow = _CastShadowNode.new()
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
	_sprite.texture = _build_character_texture()

	var shader_res: Shader = load(HIT_FLASH_SHADER_PATH) as Shader
	if shader_res != null:
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = shader_res
		_flash_mat.set_shader_parameter("flash_amount", 0.0)
		_flash_mat.set_shader_parameter("flash_color", Color("#ff576b"))
		_sprite.material = _flash_mat

	add_child(_sprite)

	_arm_overlay = _MiriamArmOverlay.new(self)
	_arm_overlay.name = "ArmOverlay"
	add_child(_arm_overlay)

	var radial_tex: ImageTexture = PixelArtFactory.make_radial_light_tex(128)
	var cone_tex: ImageTexture = PixelArtFactory.make_flashlight_cone_tex(384, 0.44)

	# Altura positiva (height) garante iluminacao 2.5D correta com Normal Map no CanvasTexture
	_halo_light = PointLight2D.new()
	_halo_light.name = "PersonalHalo"
	_halo_light.texture = radial_tex
	_halo_light.texture_scale = 0.85
	_halo_light.color = Color("#e2ebff")
	_halo_light.energy = 0.82
	_halo_light.height = 34.0
	_halo_light.position = Vector2(0, -18)
	add_child(_halo_light)

	_flashlight = PointLight2D.new()
	_flashlight.name = "FlashlightCone"
	_flashlight.texture = cone_tex
	_flashlight.texture_scale = 1.0
	_flashlight.color = Color("#fff0c4")
	_flashlight.energy = 1.32
	_flashlight.height = 24.0
	_flashlight.position = Vector2(0, AIM_ORIGIN_Y)
	add_child(_flashlight)

	_muzzle_light = PointLight2D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.texture = radial_tex
	_muzzle_light.texture_scale = 1.15
	_muzzle_light.color = Color("#ffb357")
	_muzzle_light.energy = 0.0
	_muzzle_light.height = 24.0
	_muzzle_light.position = Vector2(0, AIM_ORIGIN_Y)
	add_child(_muzzle_light)

	reset_to_spawn()


func _load_sprite_metadata() -> void:
	_anims = DEFAULT_ANIMS.duplicate(true)
	var parsed: Variant = null

	var json_res: Resource = ResourceLoader.load(SPRITE_META_PATH)
	if json_res is JSON:
		parsed = (json_res as JSON).data
	elif FileAccess.file_exists(SPRITE_META_PATH):
		var raw: String = FileAccess.get_file_as_string(SPRITE_META_PATH)
		parsed = JSON.parse_string(raw)

	if typeof(parsed) == TYPE_DICTIONARY:
		_sprite_meta = parsed as Dictionary
		var loaded_anims: Variant = _sprite_meta.get("animations", null)
		if typeof(loaded_anims) == TYPE_DICTIONARY:
			for k in (loaded_anims as Dictionary).keys():
				_anims[String(k)] = (loaded_anims as Dictionary)[k]


func _build_character_texture() -> Texture2D:
	var diff_tex: Texture2D = load(SPRITE_DIFFUSE_PATH) as Texture2D
	var norm_tex: Texture2D = load(SPRITE_NORMAL_PATH) as Texture2D
	if diff_tex != null and norm_tex != null:
		var ctex := CanvasTexture.new()
		ctex.diffuse_texture = diff_tex
		ctex.normal_texture = norm_tex
		ctex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_uses_canvas_texture = true
		return ctex
	if diff_tex != null:
		_uses_canvas_texture = false
		return diff_tex
	# Fallback defensivo extremo caso os PNGs ainda nao tenham sido importados
	_uses_canvas_texture = false
	return PixelArtFactory.make_miriam_frames()["down_0_n"]


func reset_to_spawn() -> void:
	gx = 2.5
	gy = 2.5
	vel = Vector2.ZERO
	aim_angle = 0.4
	step_phase = 0.0
	hit_flash = 0.0
	muzzle_flash_timer = 0.0
	_current_anim = "idle_front"
	_current_frame = 0
	_anim_time = 0.0
	_flip_h = false
	_last_footstep_frame = -1
	_footstep_count = 0
	position = IsoMath.grid_to_iso(gx, gy)
	_refresh_visuals()


func trigger_hit_flash() -> void:
	hit_flash = 0.25


func trigger_muzzle_flash() -> void:
	muzzle_flash_timer = 0.08


func get_aim_origin_world_pos() -> Vector2:
	return position + Vector2(0.0, AIM_ORIGIN_Y)


func get_muzzle_world_pos() -> Vector2:
	return get_aim_origin_world_pos() + Vector2(cos(aim_angle) * 11.0, sin(aim_angle) * 6.0)


func get_current_anim() -> String:
	return _current_anim


func get_current_frame() -> int:
	return _current_frame


func get_footstep_count() -> int:
	return _footstep_count


func has_normal_map() -> bool:
	return _uses_canvas_texture


func get_sprite_meta() -> Dictionary:
	return _sprite_meta


func step_simulation(input_vec: Vector2, is_aiming: bool, door_unlocked: bool, delta: float) -> float:
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
	if muzzle_flash_timer > 0.0:
		muzzle_flash_timer = maxf(0.0, muzzle_flash_timer - delta)

	# Mira direcional apontando ao cursor no espaco do mundo
	var mouse_world: Vector2 = get_global_mouse_position()
	var aim_origin: Vector2 = get_aim_origin_world_pos()
	aim_angle = atan2(mouse_world.y - aim_origin.y, mouse_world.x - aim_origin.x)

	# Peso corporal na movimentacao (TLOU / RE / Eastward)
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

	# Colisao deslizante em eixo X e Y + corner nudging suave estilo Eastward
	var p_iso: Vector2 = IsoMath.grid_to_iso(gx, gy)
	var next_iso_x: float = p_iso.x + vel.x * delta
	var next_iso_y: float = p_iso.y + vel.y * delta

	var cand_x: Vector2 = IsoMath.iso_to_grid(Vector2(next_iso_x, p_iso.y))
	if not IsoMath.is_solid_box(cand_x.x, cand_x.y, COLLISION_RADIUS, door_unlocked):
		gx = cand_x.x
		gy = cand_x.y
	elif absf(vel.x) > 8.0:
		# Tenta micro-desvio vertical de quina (~4-5px) para deslizar sem enroscar
		for nudge_dir in [-1.0, 1.0]:
			var nudged_x: Vector2 = IsoMath.iso_to_grid(Vector2(next_iso_x, p_iso.y + nudge_dir * 4.5))
			if not IsoMath.is_solid_box(nudged_x.x, nudged_x.y, COLLISION_RADIUS, door_unlocked):
				gx = lerpf(gx, nudged_x.x, 0.5)
				gy = lerpf(gy, nudged_x.y, 0.5)
				break

	var p_after_x: Vector2 = IsoMath.grid_to_iso(gx, gy)
	var cand_y: Vector2 = IsoMath.iso_to_grid(Vector2(p_after_x.x, next_iso_y))
	if not IsoMath.is_solid_box(cand_y.x, cand_y.y, COLLISION_RADIUS, door_unlocked):
		gx = cand_y.x
		gy = cand_y.y
	elif absf(vel.y) > 8.0:
		for nudge_dir in [-1.0, 1.0]:
			var nudged_y: Vector2 = IsoMath.iso_to_grid(Vector2(p_after_x.x + nudge_dir * 5.0, next_iso_y))
			if not IsoMath.is_solid_box(nudged_y.x, nudged_y.y, COLLISION_RADIUS, door_unlocked):
				gx = lerpf(gx, nudged_y.x, 0.5)
				gy = lerpf(gy, nudged_y.y, 0.5)
				break

	position = IsoMath.grid_to_iso(gx, gy)

	# Seleciona animacao isometrica (SE/SW/NE/NW) e sincroniza passos nos frames [1, 5]
	_advance_animation(cur_speed, is_aiming, delta)
	_refresh_visuals()
	return cur_speed


func _advance_animation(cur_speed: float, is_aiming: bool, delta: float) -> void:
	var look_angle: float = aim_angle if (is_aiming or cur_speed < 6.0) else atan2(vel.y, vel.x)
	var is_back: bool = sin(look_angle) < -0.10
	_flip_h = cos(look_angle) < 0.0

	var next_anim: String = "idle_back" if is_back else "idle_front"
	if cur_speed > 6.5:
		next_anim = "walk_back" if is_back else "walk_front"
	elif is_aiming:
		next_anim = "aim_back" if is_back else "aim_front"

	if next_anim != _current_anim:
		_current_anim = next_anim
		_anim_time = 0.0
		_current_frame = 0
		_last_footstep_frame = -1

	var cfg: Dictionary = _anims.get(_current_anim, DEFAULT_ANIMS["idle_front"])
	var frame_count: int = maxi(1, int(cfg.get("frames", 1)))
	var base_fps: float = float(cfg.get("fps", 8.0))
	var speed_scale: float = clampf(cur_speed / 72.0, 0.55, 1.15) if _current_anim.begins_with("walk_") else 1.0

	_anim_time += delta * base_fps * speed_scale
	_current_frame = int(floor(_anim_time)) % frame_count
	step_phase = (_anim_time / float(frame_count)) * TAU

	var step_frames: Array = cfg.get("footstep_frames", [])
	var is_step_frame: bool = false
	for sf in step_frames:
		if int(sf) == _current_frame:
			is_step_frame = true
			break

	if is_step_frame and _last_footstep_frame != _current_frame:
		_last_footstep_frame = _current_frame
		_footstep_count += 1
		AudioSynth.play("footstep", -13.0 if is_aiming else -9.0, randf_range(0.92, 1.08))
		footstep_triggered.emit(position)
	elif not is_step_frame:
		_last_footstep_frame = -1


func _refresh_visuals() -> void:
	var cfg: Dictionary = _anims.get(_current_anim, DEFAULT_ANIMS["idle_front"])
	var row: int = int(cfg.get("row", 0))
	var col: int = int(cfg.get("start_col", 0)) + _current_frame

	if _sprite != null:
		_sprite.region_rect = Rect2(col * CELL_W, row * CELL_H, CELL_W, CELL_H)
		_sprite.flip_h = _flip_h

	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", clampf(hit_flash / 0.25, 0.0, 1.0))

	if _flashlight != null:
		_flashlight.enabled = GameState.flashlight_on
		_flashlight.rotation = aim_angle

	if _muzzle_light != null:
		if muzzle_flash_timer > 0.0:
			_muzzle_light.energy = 1.9 * (muzzle_flash_timer / 0.08)
			_muzzle_light.position = Vector2(cos(aim_angle) * 11.0, AIM_ORIGIN_Y + sin(aim_angle) * 6.0)
		else:
			_muzzle_light.energy = 0.0

	if _arm_overlay != null:
		_arm_overlay.z_index = -1 if (_current_anim.ends_with("_back") and sin(aim_angle) < -0.15) else 1
		_arm_overlay.queue_redraw()


class _CastShadowNode extends Node2D:
	func _draw() -> void:
		# Sombra suave projetada da silhueta no chao (ancorada nos pes em 0,0)
		var pts := PackedVector2Array()
		var rx: float = 9.0
		var ry: float = 4.0
		for i in range(14):
			var a: float = (float(i) / 14.0) * TAU
			pts.append(Vector2(cos(a) * rx - 1.0, sin(a) * ry))
		draw_colored_polygon(pts, Color(0.02, 0.03, 0.06, 0.56))

		var inner := PackedVector2Array()
		for i in range(10):
			var a2: float = (float(i) / 10.0) * TAU
			inner.append(Vector2(cos(a2) * 5.5, sin(a2) * 2.2))
		draw_colored_polygon(inner, Color(0.01, 0.02, 0.04, 0.42))


class _MiriamArmOverlay extends Node2D:
	var _owner_player: PlayerController

	func _init(owner_player: PlayerController) -> void:
		_owner_player = owner_player

	func _draw() -> void:
		if _owner_player == null:
			return
		# Mostra braco/revolver/lanterna compacto quando mirando ou com lanterna acesa
		if not GameState.is_aiming and not GameState.flashlight_on and _owner_player.muzzle_flash_timer <= 0.0:
			return
		var bob: float = roundf(sin(_owner_player.step_phase) * 0.8) if _owner_player.vel.length() > 6.5 else 0.0
		var ox: float = 0.0
		var oy: float = AIM_ORIGIN_Y + bob
		var ax: float = roundf(cos(_owner_player.aim_angle) * 8.0)
		var ay: float = roundf(sin(_owner_player.aim_angle) * 4.5)
		if GameState.is_aiming:
			# Manga oliva + cano metalico do revolver .38
			draw_rect(
				Rect2(ox + roundf(ax * 0.45) - 1.0, oy + roundf(ay * 0.45) - 1.0, 3.0, 3.0),
				Color("#5a684a")
			)
			draw_rect(
				Rect2(ox + ax - 1.0, oy + ay - 1.0, 3.0, 2.0),
				Color("#b8c4d6")
			)
		elif GameState.flashlight_on:
			# Ponto de lente quente da lanterna forense na mao
			draw_rect(
				Rect2(ox + roundf(ax * 0.85) - 1.0, oy + roundf(ay * 0.85), 2.0, 2.0),
				Color("#fff0c4")
			)
		if _owner_player.muzzle_flash_timer > 0.0:
			var mx: float = roundf(cos(_owner_player.aim_angle) * 12.0)
			var my: float = roundf(AIM_ORIGIN_Y + sin(_owner_player.aim_angle) * 6.0)
			draw_rect(Rect2(mx - 3.0, my - 3.0, 6.0, 6.0), Color(1.0, 0.82, 0.40, 0.88))
