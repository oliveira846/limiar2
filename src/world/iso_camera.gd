extends Camera2D

## Isometric pixel-snapped camera with tactical aim-lead and trauma micro-shake.

@export var follow_speed: float = 6.5
@export var aim_lead_distance: float = 30.0
@export var max_shake_offset: float = 4.5

var target: Node2D = null
var _aim_offset: Vector2 = Vector2.ZERO
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _smooth_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	enabled = true
	position_smoothing_enabled = false


func setup(follow_target: Node2D) -> void:
	target = follow_target
	if target != null:
		_smooth_pos = target.global_position
		global_position = IsoMath.snap_pixel(_smooth_pos)


func set_aim_lead(is_aiming: bool, aim_dir: Vector2) -> void:
	var desired: Vector2 = aim_dir.normalized() * aim_lead_distance if is_aiming and aim_dir.length_squared() > 0.001 else Vector2.ZERO
	_aim_offset = _aim_offset.lerp(desired, 0.16)


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if target == null:
		return

	var desired_pos: Vector2 = target.global_position + _aim_offset
	var weight: float = 1.0 - exp(-follow_speed * delta)
	_smooth_pos = _smooth_pos.lerp(desired_pos, weight)

	var shake := Vector2.ZERO
	if _trauma > 0.001:
		_shake_time += delta * 52.0
		var mag: float = _trauma * _trauma * max_shake_offset
		shake.x = sin(_shake_time * 1.7) * mag
		shake.y = cos(_shake_time * 2.3) * mag * 0.75
		_trauma = maxf(0.0, _trauma - delta * 2.6)

	global_position = IsoMath.snap_pixel(_smooth_pos + shake)
