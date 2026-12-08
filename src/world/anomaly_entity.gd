class_name AnomalyEntity
extends Node2D

enum AiState { PATRULHA, ALERTA, STAGGER, DISSOLVIDA }

const COLLISION_RADIUS: float = 0.22
const PATROL_SPEED_TILES: float = 0.75 # ~24 px/s
const CHASE_SPEED_ISO: float = 48.0
const ATTACK_RANGE_ISO: float = 22.0
const ATTACK_DAMAGE: int = 28
const ATTACK_COOLDOWN: float = 1.25

var gx: float = 10.5
var gy: float = 9.2
var hp: int = 120
var max_hp: int = 120
var ai_state: AiState = AiState.PATRULHA
var patrol_dir: float = -1.0
var stagger_timer: float = 0.0
var attack_cooldown: float = 0.0
var light_exposure: float = 0.0
var hit_flash: float = 0.0
var _time: float = 0.0

var _frames: Dictionary = {}
var _body_sprite: Sprite2D = null
var _eye_sprite: Sprite2D = null
var _hp_bar: Node2D = null


func _ready() -> void:
	_frames = PixelArtFactory.make_anomaly_frames()

	_body_sprite = Sprite2D.new()
	_body_sprite.name = "BodySprite"
	_body_sprite.centered = false
	_body_sprite.offset = Vector2(-13, -31)
	_body_sprite.texture = _frames["normal"]
	_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_body_sprite)

	# Olho emissivo não-sombreado (visível na penumbra estilo Signalis/RE)
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_eye_sprite = Sprite2D.new()
	_eye_sprite.name = "EyeSlit"
	_eye_sprite.centered = false
	_eye_sprite.offset = Vector2(-13, -31)
	_eye_sprite.texture = _frames["eye"]
	_eye_sprite.material = unshaded
	_eye_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_eye_sprite)

	_hp_bar = _AnomalyHpBar.new(self)
	_hp_bar.name = "HpBar"
	add_child(_hp_bar)

	reset_entity()


func reset_entity() -> void:
	gx = 10.5
	gy = 9.2
	hp = max_hp
	ai_state = AiState.PATRULHA
	patrol_dir = -1.0
	stagger_timer = 0.0
	attack_cooldown = 0.0
	light_exposure = 0.0
	hit_flash = 0.0
	visible = true
	position = IsoMath.grid_to_iso(gx, gy)
	_refresh_visuals()


func is_alive() -> bool:
	return ai_state != AiState.DISSOLVIDA


func get_hit_center_iso() -> Vector2:
	return position + Vector2(0.0, -15.0)


func apply_shot_damage(damage: int, stagger_sec: float) -> Dictionary:
	if not is_alive():
		return {"killed": false}
	hp = maxi(0, hp - damage)
	hit_flash = 0.18
	if hp <= 0:
		ai_state = AiState.DISSOLVIDA
		visible = false
		GameState.anomaly_dissolved = true
		return {"killed": true}
	if stagger_sec > 0.0:
		ai_state = AiState.STAGGER
		stagger_timer = stagger_sec
	else:
		ai_state = AiState.ALERTA
	return {"killed": false}


func alert_from_sound(player_gx: float, player_gy: float) -> void:
	if ai_state == AiState.PATRULHA:
		if Vector2(gx - player_gx, gy - player_gy).length() < 9.5:
			ai_state = AiState.ALERTA


func step_ai(player: PlayerController, door_unlocked: bool, delta: float) -> Dictionary:
	_time += delta
	var result := {"revealed": false, "attacked": false}

	if ai_state == AiState.DISSOLVIDA:
		return result

	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
	if attack_cooldown > 0.0:
		attack_cooldown = maxf(0.0, attack_cooldown - delta)

	var an_iso: Vector2 = IsoMath.grid_to_iso(gx, gy)
	var p_iso: Vector2 = IsoMath.grid_to_iso(player.gx, player.gy)
	var to_player: Vector2 = p_iso - an_iso
	var dist_iso: float = to_player.length()

	# Detecção pelo feixe da lanterna (apenas se ligada!)
	if GameState.flashlight_on and dist_iso < 165.0:
		var to_an_angle: float = atan2(an_iso.y - p_iso.y, an_iso.x - p_iso.x)
		var ang_diff: float = absf(wrapf(to_an_angle - player.aim_angle, -PI, PI))
		if ang_diff < 0.42:
			light_exposure += delta
			if light_exposure > 0.50 and ai_state == AiState.PATRULHA:
				ai_state = AiState.ALERTA
				result["revealed"] = true
		else:
			light_exposure = maxf(0.0, light_exposure - delta * 0.5)
	else:
		light_exposure = maxf(0.0, light_exposure - delta * 0.5)

	# Proximidade imediata sempre alerta a anomalia, com lanterna acesa ou apagada
	if ai_state == AiState.PATRULHA and dist_iso < 44.0:
		ai_state = AiState.ALERTA
		result["revealed"] = true

	if ai_state == AiState.STAGGER:
		stagger_timer -= delta
		if stagger_timer <= 0.0:
			ai_state = AiState.ALERTA
	elif ai_state == AiState.PATRULHA:
		var next_gy: float = gy + patrol_dir * PATROL_SPEED_TILES * delta
		if IsoMath.is_solid_box(gx, next_gy, COLLISION_RADIUS, door_unlocked) or next_gy <= 5.3:
			patrol_dir = 1.0
		elif next_gy >= 10.6:
			patrol_dir = -1.0
		else:
			gy = next_gy
	elif ai_state == AiState.ALERTA:
		if dist_iso > ATTACK_RANGE_ISO:
			var dir: Vector2 = to_player / dist_iso
			var step_iso_x: float = an_iso.x + dir.x * CHASE_SPEED_ISO * delta
			var step_iso_y: float = an_iso.y + dir.y * CHASE_SPEED_ISO * delta

			var cand_x: Vector2 = IsoMath.iso_to_grid(Vector2(step_iso_x, an_iso.y))
			if not IsoMath.is_solid_box(cand_x.x, cand_x.y, COLLISION_RADIUS, door_unlocked):
				gx = cand_x.x
				gy = cand_x.y

			var after_x: Vector2 = IsoMath.grid_to_iso(gx, gy)
			var cand_y: Vector2 = IsoMath.iso_to_grid(Vector2(after_x.x, step_iso_y))
			if not IsoMath.is_solid_box(cand_y.x, cand_y.y, COLLISION_RADIUS, door_unlocked):
				gx = cand_y.x
				gy = cand_y.y
		elif attack_cooldown <= 0.0:
			attack_cooldown = ATTACK_COOLDOWN
			result["attacked"] = true

	position = IsoMath.grid_to_iso(gx, gy)
	_refresh_visuals()
	return result


func _refresh_visuals() -> void:
	var jitter_x: float = 0.0
	if ai_state == AiState.STAGGER:
		jitter_x = roundf(sin(_time * 48.0) * 2.0)
	else:
		jitter_x = roundf(sin(_time * 14.0) * 1.0)

	_body_sprite.texture = _frames["flash"] if hit_flash > 0.0 else _frames["normal"]
	_body_sprite.position.x = jitter_x
	_eye_sprite.position.x = jitter_x
	_hp_bar.queue_redraw()


class _AnomalyHpBar extends Node2D:
	var _owner_entity: AnomalyEntity

	func _init(owner_entity: AnomalyEntity) -> void:
		_owner_entity = owner_entity

	func _draw() -> void:
		if _owner_entity == null or not _owner_entity.is_alive():
			return
		if _owner_entity.hp >= _owner_entity.max_hp:
			return
		draw_rect(Rect2(-9.0, -33.0, 18.0, 3.0), Color("#07090e"))
		var w: float = roundf((float(_owner_entity.hp) / float(_owner_entity.max_hp)) * 16.0)
		draw_rect(Rect2(-8.0, -32.0, w, 1.0), PixelArtFactory.UI_CRIMSON)
