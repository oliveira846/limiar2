class_name IsoMath
extends RefCounted

const TILE_W: float = 32.0
const TILE_H: float = 16.0
const MAP_COLS: int = 14
const MAP_ROWS: int = 14

# Planta oficial 14x14 (vertical_slice_spec.md)
# '#' Parede | '.' Piso | '=' Tapete Carmesim | 'B' Balcão | 'D' Porta Ala Oeste
const MAP_STR: Array[String] = [
	"##############",
	"#....#.......#",
	"#....#.......#",
	"#.......BBB..#",
	"#.........B..#",
	"#..===.......#",
	"#..===.....#D#",
	"#..........#.#",
	"###..##......#",
	"#.....#......#",
	"#............#",
	"#.....#......#",
	"#.....#......#",
	"##############",
]


static func grid_to_iso(gx: float, gy: float) -> Vector2:
	return Vector2(
		(gx - gy) * (TILE_W * 0.5),
		(gx + gy) * (TILE_H * 0.5)
	)


static func iso_to_grid(iso_pos: Vector2) -> Vector2:
	return Vector2(
		(iso_pos.x / (TILE_W * 0.5) + iso_pos.y / (TILE_H * 0.5)) * 0.5,
		(iso_pos.y / (TILE_H * 0.5) - iso_pos.x / (TILE_W * 0.5)) * 0.5
	)


static func get_tile(gx: float, gy: float) -> String:
	var ix: int = int(floor(gx))
	var iy: int = int(floor(gy))
	if ix < 0 or iy < 0 or ix >= MAP_COLS or iy >= MAP_ROWS:
		return "#"
	return MAP_STR[iy].substr(ix, 1)


static func is_solid_tile(gx: float, gy: float, door_unlocked: bool) -> bool:
	var t: String = get_tile(gx, gy)
	if t == "#" or t == "B":
		return true
	if t == "D" and not door_unlocked:
		return true
	return false


static func is_solid_box(gx: float, gy: float, radius: float, door_unlocked: bool) -> bool:
	return (
		is_solid_tile(gx - radius, gy - radius, door_unlocked)
		or is_solid_tile(gx + radius, gy - radius, door_unlocked)
		or is_solid_tile(gx - radius, gy + radius, door_unlocked)
		or is_solid_tile(gx + radius, gy + radius, door_unlocked)
	)


static func is_solid_world(iso_pos: Vector2, radius: float, door_unlocked: bool) -> bool:
	var g: Vector2 = iso_to_grid(iso_pos)
	return is_solid_box(g.x, g.y, radius, door_unlocked)


static func blocks_projectile(gx: float, gy: float, door_unlocked: bool) -> bool:
	var t: String = get_tile(gx, gy)
	if t == "#":
		return true
	if t == "D" and not door_unlocked:
		return true
	# Balcão 'B' permite atirar por cima (spec 2: "permite mirar por cima sem bloquear visão")
	return false


static func raycast_iso(origin_iso: Vector2, angle_rad: float, max_dist: float, door_unlocked: bool, step: float = 4.0) -> Dictionary:
	var dir := Vector2(cos(angle_rad), sin(angle_rad))
	var dist: float = 8.0
	while dist <= max_dist:
		var sample := origin_iso + dir * dist
		var g := iso_to_grid(sample + Vector2(0.0, 14.0))
		if blocks_projectile(g.x, g.y, door_unlocked):
			return {
				"hit_wall": true,
				"hit_pos": sample,
				"distance": dist,
				"tile": get_tile(g.x, g.y),
			}
		dist += step
	return {
		"hit_wall": false,
		"hit_pos": origin_iso + dir * max_dist,
		"distance": max_dist,
		"tile": ".",
	}
