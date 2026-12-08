extends CharacterBody2D

## Miriam — Isometric survival horror protagonist.
## Weighted Eastward/RE/TLOU/Signalis movement, stamina sprint, flashlight cone,
## Mira Cadenciada two-layer isometric hitscan, Web focus-out safety, and interactables.

signal shot_fired(origin: Vector2, is_crit: bool)
signal damaged(intensity: float)

const WALK_SPEED: float = 72.0
const SPRINT_SPEED: float = 112.0
const AIM_SPEED: float = 31.0
const ACCEL: float = 10.5
const FRICTION: float = 12.5
const FIRE_COOLDOWN: float = 0.28
const RELOAD_DURATION: float = 1.15

var paced_aim: Node2D = null
var iso_camera: Camera2D = null
var interactables: Array[Node2D] = []

var _sprite: Sprite2D
var _flashlight: PointLight2D
var _rim_light: PointLight2D
var _muzzle_light: PointLight2D

var _facing: int = 0
var _aim_angle: float = 0.4
var _walk_timer: float = 0.0
var _step_toggle: bool = false
var _fire_timer: float = 0.0
var _muzzle_timer: float = 0.0
var _reload_timer: float = 0.0
var _is_reloading: bool = false
var _is_aiming_cached: bool = false
var _stamina_delay: float = 0.0
var _hurt_flash: float = 0.0
var _sway_t: float = 0.0
var _nearest_interactable: Node2D = null


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 7.5
	col.shape = shape
	col.position = Vector2(0, -3)
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/sprites/miriam_sheet.png")
	_sprite.hframes = 4
	_sprite.vframes = 4
	_sprite.offset = Vector2(0, -16)
	add_child(_sprite)

	# Directional flashlight cone anchored near Miriam's hand
	_flashlight = PointLight2D.new()
	_flashlight.texture = load("res://assets/lights/light_cone.png")
	_flashlight.offset = Vector2(128, 0)
	_flashlight.position = Vector2(0, -14)
	_flashlight.color = Color(1.0, 0.93, 0.78, 1.0)
	_flashlight.energy = 1.28
	_flashlight.texture_scale = 0.92
	add_child(_flashlight)

	# Subtle cool rim halo so Miriam's silhouette stays readable even with flashlight off
	_rim_light = PointLight2D.new()
	_rim_light.texture = load("res://assets/lights/light_radial.png")
	_rim_light.position = Vector2(0, -14)
	_rim_light.color = Color(0.68, 0.82, 0.88, 1.0)
	_rim_light.energy = 0.46
	_rim_light.texture_scale = 0.56
	add_child(_rim_light)

	# Gunshot muzzle flash light
	_muzzle_light = PointLight2D.new()
	_muzzle_light.texture = load("res://assets/lights/light_radial.png")
	_muzzle_light.position = Vector2(0, -16)
	_muzzle_light.color = Color(1.0, 0.82, 0.45, 1.0)
	_muzzle_light.energy = 0.0
	_muzzle_light.texture_scale = 0.95
	add_child(_muzzle_light)

	GameState.flashlight_toggled.connect(_on_flashlight_toggled)


func _notification(what: int) -> void:
	# Prevent stuck movement/aim state when Web browser tab loses focus
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_MOUSE_EXIT:
		velocity = Vector2.ZERO
		_is_aiming_cached = false


func _on_flashlight_toggled(enabled: bool) -> void:
	_flashlight.enabled = enabled


func receive_enemy_hit(damage: float, push_dir: Vector2) -> void:
	if GameState.is_world_paused():
		return
	_hurt_flash = 0.30
	velocity += push_dir * 85.0
	if iso_camera != null and iso_camera.has_method("add_trauma"):
		iso_camera.add_trauma(0.55)
	damaged.emit(1.0)
	GameState.apply_damage(damage)


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_world_paused():
		return
	if event.is_action_pressed("flashlight"):
		GameState.toggle_flashlight()
	elif event.is_action_pressed("reload"):
		_start_reload()
	elif event.is_action_pressed("interact"):
		if _nearest_interactable != null and _nearest_interactable.has_method("trigger_interact"):
			_nearest_interactable.trigger_interact()
	elif event.is_action_pressed("fire"):
		if _is_aiming_cached and _fire_timer <= 0.0 and GameState.modal_close_cooldown <= 0.0:
			var muzzle_origin: Vector2 = global_position + Vector2(0, -16)
			_fire_weapon(muzzle_origin, Vector2.RIGHT.rotated(_aim_angle))
			get_viewport().set_input_as_handled()


func _start_reload() -> void:
	if _is_reloading:
		return
	if GameState.ammo_in_mag >= GameState.MAG_CAPACITY:
		GameState.notify("CARREGADOR CHEIO (%d/%d)" % [GameState.ammo_in_mag, GameState.MAG_CAPACITY], Color(0.75, 0.82, 0.80))
		return
	if GameState.get_reserve_ammo() <= 0:
		GameState.play_sfx("dry_fire", -4.0)
		GameState.notify("SEM MUNIÇÃO 9MM NA GRADE", Color(0.92, 0.42, 0.38))
		return
	_is_reloading = true
	_reload_timer = 0.0
	GameState.play_sfx("ui_move", -6.0, 0.85)


func _physics_process(delta: float) -> void:
	if GameState.is_world_paused():
		velocity = Vector2.ZERO
		_is_aiming_cached = false
		if paced_aim != null:
			paced_aim.update_aim(delta, false, 0.0, global_position + Vector2(0, -16), get_global_mouse_position(), false, 0.0)
		return

	_sway_t += delta
	_fire_timer = maxf(0.0, _fire_timer - delta)
	_hurt_flash = maxf(0.0, _hurt_flash - delta)

	if _muzzle_timer > 0.0:
		_muzzle_timer = maxf(0.0, _muzzle_timer - delta)
		_muzzle_light.energy = (_muzzle_timer / 0.07) * 2.4
	else:
		_muzzle_light.energy = 0.0

	if _is_reloading:
		_reload_timer += delta
		if _reload_timer >= RELOAD_DURATION:
			_is_reloading = false
			_reload_timer = 0.0
			var loaded: int = GameState.reload_from_inventory()
			if loaded > 0:
				GameState.notify("VOSS-9 RECARREGADA (+%d)" % loaded, Color(0.56, 0.94, 0.82))

	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var aiming: bool = Input.is_action_pressed("aim") and not _is_reloading and GameState.modal_close_cooldown <= 0.0
	_is_aiming_cached = aiming
	var wants_sprint: bool = Input.is_action_pressed("sprint") and input_vec.length_squared() > 0.01 and not aiming
	var sprinting: bool = wants_sprint and not GameState.stamina_exhausted and GameState.stamina > 1.0

	# Stamina economy (TLOU / Resident Evil tactile restraint)
	if sprinting:
		_stamina_delay = 0.65
		var next_stam: float = GameState.stamina - 28.0 * delta
		var exhausted: bool = next_stam <= 0.0
		GameState.update_stamina(next_stam, exhausted)
	else:
		_stamina_delay = maxf(0.0, _stamina_delay - delta)
		if _stamina_delay <= 0.0 and GameState.stamina < GameState.max_stamina:
			var regen: float = 14.0 if GameState.stamina_exhausted else 21.0
			var next_stam: float = GameState.stamina + regen * delta
			var still_exhausted: bool = GameState.stamina_exhausted and next_stam < 32.0
			GameState.update_stamina(next_stam, still_exhausted)

	var target_speed: float = AIM_SPEED if aiming else (SPRINT_SPEED if sprinting else WALK_SPEED)
	var desired_vel: Vector2 = IsoMath.input_to_iso_velocity(input_vec, target_speed)
	var rate: float = ACCEL if desired_vel.length_squared() > 0.01 else FRICTION
	velocity = velocity.lerp(desired_vel, 1.0 - exp(-rate * delta))

	move_and_slide()

	# Aim & flashlight orientation
	var mouse_world: Vector2 = get_global_mouse_position()
	var muzzle_origin: Vector2 = global_position + Vector2(0, -16)
	var to_mouse: Vector2 = mouse_world - muzzle_origin
	if to_mouse.length_squared() > 2.0:
		var target_angle: float = to_mouse.angle()
		var sway: float = sin(_sway_t * 2.2) * (0.012 if aiming else 0.036)
		_aim_angle = lerp_angle(_aim_angle, target_angle + sway, 1.0 - exp(-(16.0 if aiming else 10.5) * delta))

	_flashlight.enabled = GameState.flashlight_on
	_flashlight.rotation = _aim_angle
	_flashlight.energy = lerpf(_flashlight.energy, 1.42 if aiming else 1.24, 8.0 * delta)
	_flashlight.scale.y = lerpf(_flashlight.scale.y, 0.82 if aiming else 1.0, 8.0 * delta)

	# Update Mira Cadenciada
	var move_ratio: float = clampf(velocity.length() / WALK_SPEED, 0.0, 1.5)
	if paced_aim != null:
		paced_aim.update_aim(delta, aiming, move_ratio, muzzle_origin, mouse_world, _is_reloading, _reload_timer / RELOAD_DURATION)

	# Update isometric camera aim-lead
	if iso_camera != null and iso_camera.has_method("set_aim_lead"):
		iso_camera.set_aim_lead(aiming, Vector2.RIGHT.rotated(_aim_angle))

	_update_animation_and_steps(delta, aiming, sprinting)
	_update_interactables()


func _fire_weapon(muzzle_origin: Vector2, base_dir: Vector2) -> void:
	if not GameState.consume_mag_round():
		GameState.play_sfx("dry_fire", -3.0)
		GameState.notify("CARREGADOR VAZIO — PRESSIONE [R]", Color(0.94, 0.54, 0.36))
		_fire_timer = 0.22
		return

	_fire_timer = FIRE_COOLDOWN
	var locked: bool = paced_aim != null and paced_aim.is_locked()
	var spread: float = paced_aim.get_spread_radians() if paced_aim != null else 0.08
	var safe_dir: Vector2 = base_dir.normalized() if base_dir.length_squared() > 0.001 else Vector2.RIGHT.rotated(_aim_angle)
	var final_angle: float = safe_dir.angle() + randf_range(-spread, spread)
	var shot_dir: Vector2 = Vector2.RIGHT.rotated(final_angle)
	var max_dist: float = 285.0

	GameState.stats["shots_fired"] = int(GameState.stats["shots_fired"]) + 1
	if locked:
		GameState.stats["cadenced_shots"] = int(GameState.stats["cadenced_shots"]) + 1

	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state

	# Pass 1: Isometric floor-plane wall occlusion ray (ensures tall walls always block shots)
	var floor_start: Vector2 = global_position + Vector2(0, -3)
	var wall_q := PhysicsRayQueryParameters2D.create(floor_start, floor_start + shot_dir * max_dist)
	wall_q.collision_mask = 1
	wall_q.exclude = [get_rid()]
	var wall_hit: Dictionary = space.intersect_ray(wall_q)
	var clipped_dist: float = max_dist
	if not wall_hit.is_empty():
		clipped_dist = floor_start.distance_to(wall_hit["position"])

	# Pass 2: Full-body enemy hurtbox ray (Layer 2 + Layer 8 Areas) clipped to wall distance
	var clipped_end: Vector2 = muzzle_origin + shot_dir * clipped_dist
	var enemy_q := PhysicsRayQueryParameters2D.create(muzzle_origin, clipped_end)
	enemy_q.collision_mask = 2 | 8
	enemy_q.collide_with_areas = true
	enemy_q.collide_with_bodies = true
	enemy_q.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(enemy_q)

	var impact_pos: Vector2 = clipped_end
	if not hit.is_empty():
		impact_pos = hit["position"]
		var col_obj: Object = hit["collider"]
		var enemy_target: Object = col_obj
		if col_obj != null and col_obj.has_meta("enemy_owner"):
			enemy_target = col_obj.get_meta("enemy_owner")
		if enemy_target != null and enemy_target.has_method("take_bullet_hit"):
			var dmg: float = 44.0 if locked else 22.0
			enemy_target.take_bullet_hit(dmg, locked, shot_dir)
			GameState.stats["shots_hit"] = int(GameState.stats["shots_hit"]) + 1
			if paced_aim != null:
				if locked:
					paced_aim.spawn_popup(impact_pos + Vector2(0, -14), "CRÍTICO!", Color(0.50, 0.96, 0.82))
				else:
					paced_aim.spawn_popup(impact_pos + Vector2(0, -12), "IMPACTO", Color(0.95, 0.78, 0.48))

	_muzzle_timer = 0.07
	_muzzle_light.position = Vector2(0, -16) + shot_dir * 12.0
	GameState.play_sfx("gunshot_crit" if locked else "gunshot", -1.5 if locked else -3.0, randf_range(0.96, 1.04))

	if paced_aim != null:
		paced_aim.spawn_tracer(muzzle_origin + shot_dir * 10.0, impact_pos, locked)
		paced_aim.apply_recoil()
	if iso_camera != null and iso_camera.has_method("add_trauma"):
		iso_camera.add_trauma(0.40 if locked else 0.26)

	shot_fired.emit(global_position, locked)


func _update_animation_and_steps(delta: float, aiming: bool, sprinting: bool) -> void:
	var speed: float = velocity.length()
	var face_vec: Vector2 = Vector2.RIGHT.rotated(_aim_angle) if aiming else (velocity if speed > 6.0 else Vector2.RIGHT.rotated(_aim_angle))
	_facing = IsoMath.vector_to_quadrant(face_vec)

	var col_idx: int = 0
	if aiming:
		col_idx = 3
	elif speed > 8.0:
		var cadence: float = 8.4 if sprinting else 5.6
		_walk_timer += delta * cadence
		var phase: int = int(_walk_timer) % 2
		col_idx = 1 if phase == 0 else 2
		if (phase == 0) != _step_toggle:
			_step_toggle = phase == 0
			GameState.play_sfx("step_1" if _step_toggle else "step_2", -9.0 if not sprinting else -5.5, randf_range(0.92, 1.08))
	else:
		_walk_timer = 0.0

	_sprite.frame_coords = Vector2i(col_idx, _facing)
	_sprite.modulate = Color(1.45, 0.62, 0.60, 1.0) if _hurt_flash > 0.0 else Color.WHITE


func _update_interactables() -> void:
	var best: Node2D = null
	var best_d: float = INF
	for node in interactables:
		if not is_instance_valid(node) or node.consumed:
			continue
		var d: float = global_position.distance_to(node.global_position)
		if d <= node.interact_radius and d < best_d:
			best = node
			best_d = d

	if _nearest_interactable != best:
		if is_instance_valid(_nearest_interactable):
			_nearest_interactable.set_highlighted(false)
		_nearest_interactable = best
		if is_instance_valid(_nearest_interactable):
			_nearest_interactable.set_highlighted(true)
