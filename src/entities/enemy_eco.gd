extends CharacterBody2D

## 'Eco da Ala Leste' — Atmospheric survival horror stalker enemy.
## Features full-body hurtbox for isometric aiming, doorway-aware pursuit + obstacle steering,
## sound investigation, flashlight stealth sensitivity, and Trava Cadenciada stagger vulnerability.

signal defeated(world_pos: Vector2)

enum State { PATROL, INVESTIGATE, STALK, WINDUP, STAGGER, DEAD }

const MAX_HP: float = 95.0
const PATROL_SPEED: float = 24.0
const INVESTIGATE_SPEED: float = 34.0
const STALK_SPEED: float = 45.0
const ATTACK_RANGE: float = 25.0

var hp: float = MAX_HP
var state: State = State.PATROL
var patrol_points: Array[Vector2] = []
var target_player: Node2D = null

var _patrol_idx: int = 0
var _state_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _anim_t: float = 0.0
var _hit_flash: float = 0.0
var _facing: int = 1
var _alerted_once: bool = false
var _investigate_pos: Vector2 = Vector2.ZERO
var _doorway_pos: Vector2 = Vector2.ZERO

var _sprite: Sprite2D
var _eye_light: PointLight2D
var _hurtbox: Area2D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_doorway_pos = IsoMath.grid_to_iso(Vector2(7.0, 4.5))

	# Foot collider for isometric floor navigation
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 8.5
	col.shape = shape
	col.position = Vector2(0, -3)
	add_child(col)

	# Full torso/head hurtbox (Layer 8) so aiming at Eco's silhouette always registers cleanly
	_hurtbox = Area2D.new()
	_hurtbox.collision_layer = 8
	_hurtbox.collision_mask = 0
	_hurtbox.monitoring = false
	_hurtbox.monitorable = true
	_hurtbox.set_meta("enemy_owner", self)
	var hcol := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 10.5
	cap.height = 38.0
	hcol.shape = cap
	hcol.position = Vector2(0, -18)
	_hurtbox.add_child(hcol)
	add_child(_hurtbox)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/eco_sheet.png")
	_sprite.hframes = 3
	_sprite.vframes = 4
	_sprite.offset = Vector2(0, -18)
	add_child(_sprite)

	_eye_light = PointLight2D.new()
	_eye_light.texture = load("res://assets/lights/light_radial.png")
	_eye_light.color = Color(0.92, 0.28, 0.28, 1.0)
	_eye_light.energy = 0.34
	_eye_light.texture_scale = 0.32
	_eye_light.position = Vector2(0, -24)
	add_child(_eye_light)


func setup(player_node: Node2D, waypoints: Array[Vector2]) -> void:
	target_player = player_node
	patrol_points = waypoints
	if not patrol_points.is_empty():
		global_position = patrol_points[0]


func alert_to_position(pos: Vector2) -> void:
	if state == State.DEAD:
		return
	_investigate_pos = pos
	if state == State.PATROL:
		state = State.INVESTIGATE
		_state_timer = 7.0
		if not _alerted_once:
			_alerted_once = true
			GameState.play_sfx("eco_alert", -5.0)
			GameState.notify("ALGO OUVIU O DISPARO NA ALA LESTE...", Color(0.92, 0.48, 0.42))


func take_bullet_hit(damage: float, is_crit: bool, hit_dir: Vector2) -> void:
	if state == State.DEAD:
		return
	hp -= damage
	_hit_flash = 0.18
	GameState.play_sfx("eco_hit", -3.0, 0.92 if is_crit else 1.08)

	if hp <= 0.0:
		state = State.DEAD
		collision_layer = 0
		collision_mask = 0
		if is_instance_valid(_hurtbox):
			_hurtbox.collision_layer = 0
			_hurtbox.monitorable = false
		velocity = Vector2.ZERO
		_eye_light.enabled = false
		_sprite.modulate = Color(0.45, 0.56, 0.56, 0.42)
		_sprite.rotation_degrees = 82.0
		_sprite.position = Vector2(0, 4)
		GameState.stats["eco_defeated"] = true
		GameState.notify("ECO DA ALA LESTE DISSIPADO", Color(0.56, 0.94, 0.82))
		defeated.emit(global_position)
		return

	if not _alerted_once:
		_alerted_once = true
		GameState.play_sfx("eco_alert", -5.0)

	# Cadenced critical hit guarantees strong stagger & knockback
	if is_crit:
		state = State.STAGGER
		_state_timer = 0.88
		velocity = hit_dir.normalized() * 68.0
	else:
		state = State.STAGGER
		_state_timer = 0.24
		velocity = hit_dir.normalized() * 24.0


func _enter_stalk() -> void:
	state = State.STALK
	if not _alerted_once:
		_alerted_once = true
		GameState.play_sfx("eco_alert", -4.0)
		GameState.notify("ALGO SE MOVEU NA ESCURIDÃO...", Color(0.92, 0.44, 0.40))


func _compute_steered_velocity(goal: Vector2, speed: float) -> Vector2:
	# Doorway-aware routing across the interior dividing wall at gx = 7 (opening at gy = 4..5)
	var my_g: Vector2 = IsoMath.iso_to_grid(global_position)
	var goal_g: Vector2 = IsoMath.iso_to_grid(goal)
	var active_goal: Vector2 = goal
	if (my_g.x < 6.6 and goal_g.x > 7.4) or (my_g.x > 7.4 and goal_g.x < 6.6):
		if global_position.distance_to(_doorway_pos) > 18.0:
			active_goal = _doorway_pos

	var to_goal: Vector2 = active_goal - global_position
	if to_goal.length_squared() < 4.0:
		return Vector2.ZERO
	var desired_dir: Vector2 = to_goal.normalized()

	# 3-whisker local obstacle avoidance so Eco glides cleanly around gurneys & wall corners
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q_center := PhysicsRayQueryParameters2D.create(global_position, global_position + desired_dir * 22.0)
	q_center.collision_mask = 1
	q_center.exclude = [get_rid()]
	if not space.intersect_ray(q_center).is_empty():
		var left_dir: Vector2 = desired_dir.rotated(-0.68)
		var right_dir: Vector2 = desired_dir.rotated(0.68)
		var q_left := PhysicsRayQueryParameters2D.create(global_position, global_position + left_dir * 26.0)
		q_left.collision_mask = 1
		q_left.exclude = [get_rid()]
		var q_right := PhysicsRayQueryParameters2D.create(global_position, global_position + right_dir * 26.0)
		q_right.collision_mask = 1
		q_right.exclude = [get_rid()]
		var hit_l: bool = not space.intersect_ray(q_left).is_empty()
		var hit_r: bool = not space.intersect_ray(q_right).is_empty()
		if not hit_l and hit_r:
			desired_dir = left_dir
		elif not hit_r and hit_l:
			desired_dir = right_dir
		else:
			desired_dir = left_dir if int(_anim_t) % 2 == 0 else right_dir

	return desired_dir * speed


func _has_line_of_sight(pos: Vector2) -> bool:
	var q := PhysicsRayQueryParameters2D.create(global_position, pos)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _physics_process(delta: float) -> void:
	if state == State.DEAD or GameState.is_world_paused():
		return

	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_anim_t += delta

	_eye_light.energy = 0.28 + 0.14 * sin(_anim_t * 9.0) + (0.45 if state == State.WINDUP else 0.0)

	if target_player != null:
		var dist_to_player: float = global_position.distance_to(target_player.global_position)
		# Turning flashlight OFF genuinely shrinks Eco's visual detection range!
		var detect_range: float = 165.0 if GameState.flashlight_on else 84.0
		if state in [State.PATROL, State.INVESTIGATE] and dist_to_player < detect_range and _has_line_of_sight(target_player.global_position):
			_enter_stalk()

	match state:
		State.PATROL:
			if patrol_points.size() >= 2:
				var dest: Vector2 = patrol_points[_patrol_idx]
				if global_position.distance_to(dest) < 8.0:
					_patrol_idx = (_patrol_idx + 1) % patrol_points.size()
				else:
					velocity = _compute_steered_velocity(dest, PATROL_SPEED)
			else:
				velocity = Vector2.ZERO

		State.INVESTIGATE:
			_state_timer -= delta
			if global_position.distance_to(_investigate_pos) < 16.0 or _state_timer <= 0.0:
				state = State.PATROL
				velocity = Vector2.ZERO
			else:
				velocity = _compute_steered_velocity(_investigate_pos, INVESTIGATE_SPEED)

		State.STALK:
			var goal: Vector2 = target_player.global_position if target_player != null else _investigate_pos
			var dist: float = global_position.distance_to(goal)
			if target_player != null and dist <= ATTACK_RANGE and _attack_cooldown <= 0.0:
				state = State.WINDUP
				_state_timer = 0.42
				velocity = Vector2.ZERO
			else:
				var surge: float = 0.85 + 0.30 * absf(sin(_anim_t * 3.8))
				velocity = _compute_steered_velocity(goal, STALK_SPEED * surge)

		State.WINDUP:
			_state_timer -= delta
			velocity = velocity.lerp(Vector2.ZERO, 12.0 * delta)
			if _state_timer <= 0.0:
				if target_player != null and global_position.distance_to(target_player.global_position) <= ATTACK_RANGE + 11.0:
					if target_player.has_method("receive_enemy_hit"):
						target_player.receive_enemy_hit(24.0, (target_player.global_position - global_position).normalized())
				_attack_cooldown = 1.25
				state = State.STALK

		State.STAGGER:
			_state_timer -= delta
			velocity = velocity.lerp(Vector2.ZERO, 8.0 * delta)
			if _state_timer <= 0.0:
				state = State.STALK

	move_and_slide()
	_update_visuals()


func _update_visuals() -> void:
	var look_vec: Vector2 = velocity
	if target_player != null and state in [State.STALK, State.WINDUP]:
		look_vec = target_player.global_position - global_position
	if look_vec.length_squared() > 1.0:
		_facing = IsoMath.vector_to_quadrant(look_vec)

	var col_idx: int = 0
	if state == State.WINDUP:
		col_idx = 2
	elif velocity.length() > 6.0:
		col_idx = 1 if int(_anim_t * 5.2) % 2 == 0 else 2

	_sprite.frame_coords = Vector2i(col_idx, _facing)

	if _hit_flash > 0.0:
		_sprite.modulate = Color(1.6, 1.9, 1.85, 1.0)
	elif state == State.WINDUP:
		_sprite.modulate = Color(1.35, 0.72, 0.72, 1.0)
	elif state == State.STAGGER:
		_sprite.modulate = Color(0.65, 1.05, 0.98, 1.0)
	else:
		_sprite.modulate = Color.WHITE


func get_danger_proximity() -> float:
	if state == State.DEAD or target_player == null:
		return 0.0
	var d: float = global_position.distance_to(target_player.global_position)
	return clampf(1.0 - (d - 22.0) / 150.0, 0.0, 1.0)
