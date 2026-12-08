extends ColorRect

## Drives WebGL2-safe atmospheric post-process shader (vignette, grain, scanline, tension pulse, damage flash).

var _mat: ShaderMaterial
var _damage_flash: float = 0.0
var _danger_level: float = 0.0
var _aim_focus: float = 0.0


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/horror_post.gdshader")
	material = _mat


func trigger_damage_flash(amount: float = 1.0) -> void:
	_damage_flash = clampf(maxf(_damage_flash, amount), 0.0, 1.0)


func set_atmosphere_state(danger: float, aim_focus: float) -> void:
	_danger_level = clampf(danger, 0.0, 1.0)
	_aim_focus = clampf(aim_focus, 0.0, 1.0)


func _process(delta: float) -> void:
	_damage_flash = maxf(0.0, _damage_flash - delta * 2.4)
	if _mat == null:
		return
	var low_hp_danger: float = clampf(1.0 - (GameState.hp / 55.0), 0.0, 0.85)
	_mat.set_shader_parameter("danger_pulse", maxf(_danger_level, low_hp_danger))
	_mat.set_shader_parameter("damage_flash", _damage_flash)
	_mat.set_shader_parameter("aim_focus_vignette", _aim_focus)
