class_name EastwardCamera
extends Camera2D

@export var follow_speed: float = 7.2
@export var look_ahead_walk: float = 18.0
@export var look_ahead_aim: float = 42.0
@export var trauma_decay: float = 1.9
@export var max_shake_px: float = 4.5

var base_position: Vector2 = Vector2.ZERO
var trauma: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 44102
	enabled = true
	position_smoothing_enabled = false


func snap_to(target_pos: Vector2) -> void:
	base_position = target_pos
	global_position = target_pos.round()
	offset = Vector2.ZERO
	trauma = 0.0


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func step_camera(target_pos: Vector2, aim_angle: float, is_aiming: bool, delta: float) -> void:
	var dist: float = look_ahead_aim if is_aiming else look_ahead_walk
	var desired: Vector2 = target_pos + Vector2(cos(aim_angle) * dist, sin(aim_angle) * dist * 0.72)
	var t: float = 1.0 - exp(-follow_speed * delta)
	base_position = base_position.lerp(desired, t)

	trauma = maxf(0.0, trauma - trauma_decay * delta)
	var mag: float = trauma * trauma * max_shake_px
	var shake := Vector2(
		_rng.randf_range(-mag, mag),
		_rng.randf_range(-mag, mag)
	)
	global_position = base_position.round()
	offset = shake.round()
