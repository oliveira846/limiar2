extends Node

## True 2:1 dimetric/isometric math helpers for Limiar 2 (640x360).

const TILE_W: float = 48.0
const TILE_H: float = 24.0
const HALF_W: float = 24.0
const HALF_H: float = 12.0
const ISO_Y_SCALE: float = 0.66


func grid_to_iso(grid_pos: Vector2) -> Vector2:
	return Vector2(
		(grid_pos.x - grid_pos.y) * HALF_W,
		(grid_pos.x + grid_pos.y) * HALF_H
	)


func iso_to_grid(iso_pos: Vector2) -> Vector2:
	var gx: float = (iso_pos.x / HALF_W + iso_pos.y / HALF_H) * 0.5
	var gy: float = (iso_pos.y / HALF_H - iso_pos.x / HALF_W) * 0.5
	return Vector2(gx, gy)


func input_to_iso_velocity(input_vec: Vector2, speed: float) -> Vector2:
	if input_vec.length_squared() <= 0.0001:
		return Vector2.ZERO
	var dir: Vector2 = input_vec.normalized()
	return Vector2(dir.x * speed, dir.y * speed * ISO_Y_SCALE)


func vector_to_quadrant(dir: Vector2) -> int:
	# Spritesheet row order: 0=SE, 1=SW, 2=NW, 3=NE
	if dir.y >= 0.0:
		return 0 if dir.x >= 0.0 else 1
	return 3 if dir.x >= 0.0 else 2


func snap_pixel(pos: Vector2) -> Vector2:
	return Vector2(roundf(pos.x), roundf(pos.y))
