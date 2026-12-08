class_name AimCombat
extends RefCounted

const CRIT_THRESHOLD: float = 0.95
const STABLE_THRESHOLD: float = 0.45
const THETA_MIN_DEG: float = 1.0
const THETA_MAX_DEG: float = 14.0
const SPREAD_EXPONENT: float = 1.45
const POST_SHOT_PENALTY: float = 0.62


static func update_focus(current_focus: float, is_aiming: bool, reloading: bool, speed: float, delta: float) -> Dictionary:
	var next_focus: float = current_focus
	if is_aiming and not reloading:
		var rate: float = 0.72 if speed < 6.0 else 0.30
		next_focus = minf(1.0, current_focus + rate * delta)
	else:
		next_focus = maxf(0.0, current_focus - 1.90 * delta)

	var just_locked: bool = current_focus < CRIT_THRESHOLD and next_focus >= CRIT_THRESHOLD
	return {
		"focus": next_focus,
		"just_locked": just_locked,
	}


static func get_spread_degrees(focus: float) -> float:
	var f: float = clampf(focus, 0.0, 1.0)
	return THETA_MIN_DEG + (THETA_MAX_DEG - THETA_MIN_DEG) * pow(1.0 - f, SPREAD_EXPONENT)


static func get_shot_profile(focus: float) -> Dictionary:
	var is_crit: bool = focus >= CRIT_THRESHOLD
	var is_stable: bool = focus >= STABLE_THRESHOLD and not is_crit
	var damage: int = 52 if is_crit else (30 if is_stable else 22)
	var stagger: float = 0.45 if is_crit else (0.18 if is_stable else 0.0)
	var trauma: float = 0.24 if is_crit else (0.30 if is_stable else 0.42)
	return {
		"is_crit": is_crit,
		"is_stable": is_stable,
		"damage": damage,
		"stagger": stagger,
		"trauma": trauma,
	}
