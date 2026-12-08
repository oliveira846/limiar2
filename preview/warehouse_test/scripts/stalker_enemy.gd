class_name StalkerEnemy
extends Node2D

enum State { PATRULHA, INVESTIGAR, PERSEGUIR, ATAQUE, STAGGER, ABATIDO }

const SPEED_PATROL: float = 28.0
const SPEED_INVESTIGATE: float = 42.0
const SPEED_CHASE: float = 54.0
const ATTACK_RANGE: float = 34.0
const ATTACK_DAMAGE: int = 22
const ATTACK_COOLDOWN: float = 1.25
const COLLISION_RADIUS: float = 0.24

const CELL_W: int = 64
const CELL_H: int = 64
const PIVOT_X: int = 32
const PIVOT_Y: int = 60

const DEFAULT_ANIMS: Dictionary = {
	"walk_front": {"row": 0, "start_col": 0, "frames": 6, "fps": 6.5},
	"idle_front": {"row": 0, "start_col": 6, "frames": 2, "fps": 2.4},
	"walk_back": {"row": 1, "start_col": 0, "frames": 6, "fps": 6.5},
	"idle_back": {"row": 1, "start_col": 6, "frames": 2, "fps": 2.4},
	"attack_front": {"row": 2, "start_col": 0, "frames": 3, "fps": 7.5},
	"attack_back": {"row": 2, "start_col": 3, "frames": 3, "fps": 7.5},
	"stagger_front": {"row": 3, "start_col": 0, "frames": 1, "fps": 1.0},
	"stagger_back": {"row": 3, "start_col": 1, "frames": 1, "fps": 1.0},
	"down": {"row": 3, "start_col": 7, "frames": 1, "fps": 1.0},
}

var hp: int = 120
var max_hp: int = 120
var ai_state: State = State.PATRULHA
var facing_angle: float = PI
var hit_flash_timer: float = 0.0
var stagger_timer: float = 0.0
var attack_timer: float = 0.0
var attack_cooldown: float = 0.0
var _attack_dealt: bool = false
var _groan_timer: float = 2.6

var _patrol_points: Array[Vector2] = []
var _patrol_idx: int = 0
var _investigate_target: Vector2 = Vector2.ZERO
var _investigate_timer: float = 0.0

var _current_anim: String = "idle_front"
var _current_frame: int = 0
var _anim_time: float = 0.0
var _flip_h: bool = true
var _uses_normal_map: bool = false

var _nav_agent: NavigationAgent2D = null
var _cast_shadow: Node2D = null
var _sprite: Sprite2D = null
var _flash_mat: ShaderMaterial = null
var _hp_bar: Node2D = null


func _ready() -> void:
	_patrol_points = [
		IsoWarehouse.grid_to_iso(5.1, 1.8),
		IsoWarehouse.grid_to_iso(5.2, 3.6),
		IsoWarehouse.grid_to_iso(3.2, 1.5),
		IsoWarehouse.grid_to_iso(4.8, 3.2),
	]

	_nav_agent = NavigationAgent2D.new()
	_nav_agent.name = "NavigationAgent2D"
	_nav_agent.path_desired_distance = 10.0
	_nav_agent.target_desired_distance = 14.0
	_nav_agent.radius = 12.0
	add_child(_nav_agent)

	_cast_shadow = _ZombieShadow.new()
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
		_flash_mat.set_shader_parameter("flash_color", Color("#ff8c78"))
		_sprite.material = _flash_mat
	add_child(_sprite)

	_hp_bar = _ZombieHpBar.new(self)
	_hp_bar.name = "HpBar"
	add_child(_hp_bar)

	reset_stalker()


func _build_texture() -> Texture2D:
	var diff: Texture2D = load("res://assets/sprites/zombie_stalker.png") as Texture2D
	var norm: Texture2D = load("res://assets/sprites/zombie_stalker_n.png") as Texture2D
	if diff != null and norm != null:
		var ct := CanvasTexture.new()
		ct.diffuse_texture = diff
		ct.normal_texture = norm
		ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_uses_normal_map = true
		return ct
	_uses_normal_map = false
	return diff


func reset_stalker() -> void:
	hp = max_hp
	ai_state = State.PATRULHA
	position = IsoWarehouse.grid_to_iso(4.8, 2.0)
	facing_angle = PI * 0.85
	hit_flash_timer = 0.0
	stagger_timer = 0.0
	attack_timer = 0.0
	attack_cooldown = 0.0
	_attack_dealt = false
	_patrol_idx = 0
	_investigate_timer = 0.0
	_current_anim = "walk_front"
	_current_frame = 0
	_anim_time = 0.0
	_flip_h = true
	z_index = 0
	if _nav_agent != null and not _patrol_points.is_empty():
		_nav_agent.target_position = _patrol_points[0]
	_refresh_visuals()


func is_alive() -> bool:
	return ai_state != State.ABATIDO


func has_normal_map() -> bool:
	return _uses_normal_map


func get_hit_center_world() -> Vector2:
	return position + Vector2(0.0, -24.0)


func hear_noise(world_pos: Vector2, noise_radius: float) -> void:
	if not is_alive():
		return
	if position.distance_to(world_pos) <= noise_radius:
		_investigate_target = world_pos
		_investigate_timer = 4.5
		if ai_state == State.PATRULHA:
			ai_state = State.INVESTIGAR
			SfxSynth.play("zombie_groan", -10.0, randf_range(0.88, 1.05))
		elif ai_state == State.INVESTIGAR and position.distance_to(world_pos) < 88.0:
			ai_state = State.PERSEGUIR
			SfxSynth.play("zombie_alert", -7.0)


func apply_damage(amount: int, stagger_sec: float, knockback_dir: Vector2) -> Dictionary:
	if not is_alive():
		return {"killed": false}
	hp = maxi(0, hp - amount)
	hit_flash_timer = 0.18

	# Empurrao fisico seguro contra paredes/pilares
	var kb_pos: Vector2 = position + knockback_dir.normalized() * (12.0 if stagger_sec > 0.2 else 5.0)
	if not IsoWarehouse.is_blocked_world(kb_pos, COLLISION_RADIUS):
		position = kb_pos

	if hp <= 0:
		ai_state = State.ABATIDO
		z_index = -2
		SfxSynth.play("zombie_down", -4.0)
		_refresh_visuals()
		return {"killed": true}

	SfxSynth.play("zombie_hit", -5.0, randf_range(0.9, 1.08))
	if stagger_sec > 0.0:
		ai_state = State.STAGGER
		stagger_timer = stagger_sec
	else:
		ai_state = State.PERSEGUIR
	_refresh_visuals()
	return {"killed": false}


func step_ai(player: WarehousePlayer, delta: float) -> Dictionary:
	var result := {"attacked": false, "alerted": false}
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if attack_cooldown > 0.0:
		attack_cooldown = maxf(0.0, attack_cooldown - delta)

	if not is_alive():
		_current_anim = "down"
		_current_frame = 0
		_refresh_visuals()
		return result

	_groan_timer -= delta
	if _groan_timer <= 0.0:
		_groan_timer = randf_range(4.2, 7.5)
		if ai_state == State.PATRULHA or ai_state == State.PERSEGUIR:
			SfxSynth.play("zombie_groan", -13.0 if ai_state == State.PATRULHA else -8.0, randf_range(0.82, 1.02))

	if ai_state == State.STAGGER:
		stagger_timer -= delta
		if stagger_timer <= 0.0:
			ai_state = State.PERSEGUIR
		_advance_anim(0.0, delta)
		_refresh_visuals()
		return result

	var to_player: Vector2 = player.position - position
	var dist: float = to_player.length()

	# Percepcao: proximidade independente da lanterna + visao no feixe da lanterna
	var sight_range: float = 72.0 if player.is_crouching else 128.0
	if dist < (56.0 if player.is_crouching else 96.0):
		if ai_state != State.PERSEGUIR and ai_state != State.ATAQUE:
			ai_state = State.PERSEGUIR
			result["alerted"] = true
			SfxSynth.play("zombie_alert", -7.0)
	elif player.flashlight_on and dist < sight_range + 44.0:
		var from_p: Vector2 = (position - player.position).normalized()
		var light_dir := Vector2(cos(player.aim_angle), sin(player.aim_angle))
		if from_p.dot(light_dir) > 0.78:
			if ai_state != State.PERSEGUIR and ai_state != State.ATAQUE:
				ai_state = State.PERSEGUIR
				result["alerted"] = true
				SfxSynth.play("zombie_alert", -7.0)

	# Estado ATAQUE com telegrafia (3 frames)
	if ai_state == State.ATAQUE:
		facing_angle = atan2(to_player.y, to_player.x)
		attack_timer += delta
		if attack_timer >= 0.16 and not _attack_dealt:
			_attack_dealt = true
			if dist <= ATTACK_RANGE + 14.0:
				result["attacked"] = true
				SfxSynth.play("zombie_attack", -4.0)
		if attack_timer >= 0.40:
			ai_state = State.PERSEGUIR
			attack_cooldown = ATTACK_COOLDOWN
		_advance_anim(0.0, delta)
		_refresh_visuals()
		return result

	var target_world: Vector2 = position
	var move_speed: float = SPEED_PATROL

	match ai_state:
		State.PATRULHA:
			target_world = _patrol_points[_patrol_idx]
			if position.distance_to(target_world) < 16.0:
				_patrol_idx = (_patrol_idx + 1) % _patrol_points.size()
				target_world = _patrol_points[_patrol_idx]
			move_speed = SPEED_PATROL
		State.INVESTIGAR:
			target_world = _investigate_target
			move_speed = SPEED_INVESTIGATE
			_investigate_timer -= delta
			if position.distance_to(target_world) < 18.0 or _investigate_timer <= 0.0:
				ai_state = State.PATRULHA
		State.PERSEGUIR:
			target_world = player.position
			move_speed = SPEED_CHASE
			if dist <= ATTACK_RANGE and attack_cooldown <= 0.0:
				ai_state = State.ATAQUE
				attack_timer = 0.0
				_attack_dealt = false
				_anim_time = 0.0
				_current_frame = 0
				_refresh_visuals()
				return result

	# ERR-004: NavigationAgent2D sobre NavigationRegion2D + fallback de wall-sliding tangencial!
	var step_dir: Vector2 = (target_world - position)
	if _nav_agent != null:
		_nav_agent.target_position = target_world
		if not _nav_agent.is_navigation_finished():
			var next_pt: Vector2 = _nav_agent.get_next_path_position()
			var nav_vec: Vector2 = next_pt - position
			if nav_vec.length() > 2.0:
				step_dir = nav_vec

	var moved: float = 0.0
	if step_dir.length() > 2.0:
		var dir: Vector2 = step_dir.normalized()
		facing_angle = atan2(dir.y, dir.x)
		moved = _move_with_wall_slide(dir * move_speed * delta)

	_advance_anim(moved / maxf(0.001, delta), delta)
	_refresh_visuals()
	return result


func _move_with_wall_slide(step: Vector2) -> float:
	var start_pos: Vector2 = position
	var cand: Vector2 = start_pos + step
	if not IsoWarehouse.is_blocked_world(cand, COLLISION_RADIUS):
		position = cand
		return step.length()

	# Deslize separado X / Y
	var cx := Vector2(start_pos.x + step.x, start_pos.y)
	if not IsoWarehouse.is_blocked_world(cx, COLLISION_RADIUS):
		position = cx
	var cy := Vector2(position.x, start_pos.y + step.y)
	if not IsoWarehouse.is_blocked_world(cy, COLLISION_RADIUS):
		position = cy

	if position.distance_to(start_pos) > 0.4:
		return position.distance_to(start_pos)

	# Fallback tangencial (gira +-55 graus para contornar quinas de pilares/caixas sem nunca travar!)
	var base_ang: float = atan2(step.y, step.x)
	var step_len: float = step.length()
	for ang_off in [0.95, -0.95, 1.45, -1.45]:
		var alt := start_pos + Vector2(cos(base_ang + ang_off), sin(base_ang + ang_off)) * step_len
		if not IsoWarehouse.is_blocked_world(alt, COLLISION_RADIUS):
			position = alt
			return step_len
	return 0.0


func _advance_anim(cur_speed: float, delta: float) -> void:
	var is_back: bool = sin(facing_angle) < -0.10
	_flip_h = cos(facing_angle) < 0.0

	var next_anim: String = "idle_back" if is_back else "idle_front"
	if ai_state == State.ABATIDO:
		next_anim = "down"
	elif ai_state == State.STAGGER:
		next_anim = "stagger_back" if is_back else "stagger_front"
	elif ai_state == State.ATAQUE:
		next_anim = "attack_back" if is_back else "attack_front"
	elif cur_speed > 5.0:
		next_anim = "walk_back" if is_back else "walk_front"

	if next_anim != _current_anim:
		_current_anim = next_anim
		_anim_time = 0.0
		_current_frame = 0

	var cfg: Dictionary = DEFAULT_ANIMS.get(_current_anim, DEFAULT_ANIMS["idle_front"])
	var fcount: int = maxi(1, int(cfg["frames"]))
	var fps: float = float(cfg["fps"])
	_anim_time += delta * fps
	if ai_state == State.ATAQUE:
		_current_frame = mini(fcount - 1, int(floor(_anim_time)))
	else:
		_current_frame = int(floor(_anim_time)) % fcount


func _refresh_visuals() -> void:
	var cfg: Dictionary = DEFAULT_ANIMS.get(_current_anim, DEFAULT_ANIMS["idle_front"])
	var row: int = int(cfg["row"])
	var col: int = int(cfg["start_col"]) + _current_frame
	if _sprite != null:
		_sprite.region_rect = Rect2(col * CELL_W, row * CELL_H, CELL_W, CELL_H)
		_sprite.flip_h = _flip_h
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", clampf(hit_flash_timer / 0.18, 0.0, 1.0))
	if _cast_shadow != null:
		_cast_shadow.visible = is_alive()
	if _hp_bar != null:
		_hp_bar.queue_redraw()


class _ZombieShadow extends Node2D:
	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in range(12):
			var a: float = (float(i) / 12.0) * TAU
			pts.append(Vector2(cos(a) * 11.0 + 2.0, sin(a) * 5.0 + 1.0))
		draw_colored_polygon(pts, Color(0.02, 0.03, 0.06, 0.54))


class _ZombieHpBar extends Node2D:
	var _z: StalkerEnemy
	func _init(z: StalkerEnemy) -> void:
		_z = z

	func _draw() -> void:
		if _z == null or not _z.is_alive() or _z.hp >= _z.max_hp:
			return
		var ratio: float = clampf(float(_z.hp) / float(_z.max_hp), 0.0, 1.0)
		draw_rect(Rect2(-14, -60, 28, 4), Color(0.05, 0.07, 0.11, 0.85))
		draw_rect(Rect2(-13, -59, roundf(26.0 * ratio), 2), Color("#d9404a"))
