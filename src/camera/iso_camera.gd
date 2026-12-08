class_name IsoCamera
extends Camera2D

@export var follow_speed: float = 7.5
@export var look_ahead_explore: float = 18.0
@export var look_ahead_aim: float = 44.0
@export var trauma_decay: float = 1.8
@export var max_shake_px: float = 4.5

var base_position: Vector2 = Vector2.ZERO
var trauma: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 94821
	enabled = true
	position_smoothing_enabled = false


func snap_to(target_iso: Vector2) -> void:
	base_position = target_iso
	global_position = target_iso.round()
	offset = Vector2.ZERO
	trauma = 0.0


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func update_camera(target_iso: Vector2, aim_angle: float, is_aiming: bool, delta: float) -> void:
	var look_dist: float = look_ahead_aim if is_aiming else look_ahead_explore
	var desired: Vector2 = target_iso + Vector2(cos(aim_angle) * look_dist, sin(aim_angle) * look_dist * 0.72)
	var alpha: float = 1.0 - exp(-follow_speed * delta)
	base_position = base_position.lerp(desired, alpha)

	trauma = maxf(0.0, trauma - trauma_decay * delta)
	var shake_mag: float = trauma * trauma * max_shake_px
	var shake := Vector2(
		_rng.randf_range(-shake_mag, shake_mag),
		_rng.randf_range(-shake_mag, shake_mag)
	)

	global_position = base_position.round()
	offset = shake.round()
