class_name IsoWarehouse
extends RefCounted

# Projecao isometrica 2:1 de 64x32 px (fiel ao Depósito do print)
const TILE_W: float = 64.0
const TILE_H: float = 32.0
const MAP_COLS: int = 8
const MAP_ROWS: int = 6

# Obstaculos fisicos do deposito (coordenadas em grade + raio de colisao em tiles)
# Mantidos coerentes com os props visuais e usados tambem no NavigationRegion2D!
const OBSTACLES: Array[Dictionary] = [
	{"id": "locker_north", "gx": 1.15, "gy": 0.72, "rx": 0.42, "ry": 0.36},
	{"id": "shelf_nw",     "gx": 0.85, "gy": 2.30, "rx": 0.42, "ry": 0.58},
	{"id": "shelf_east",   "gx": 6.95, "gy": 2.45, "rx": 0.42, "ry": 0.58},
	{"id": "pillar_mid",   "gx": 3.70, "gy": 2.90, "rx": 0.36, "ry": 0.36},
	{"id": "crate_front",  "gx": 2.35, "gy": 4.15, "rx": 0.40, "ry": 0.40},
	{"id": "crate_right",  "gx": 6.05, "gy": 4.40, "rx": 0.40, "ry": 0.40},
	{"id": "barrel_low",   "gx": 5.35, "gy": 5.20, "rx": 0.32, "ry": 0.28},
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


static func is_blocked_grid(gx: float, gy: float, radius: float = 0.22) -> bool:
	if gx < 0.38 + radius or gx > float(MAP_COLS) - 0.38 - radius:
		return true
	if gy < 0.38 + radius or gy > float(MAP_ROWS) - 0.38 - radius:
		return true
	for ob in OBSTACLES:
		var dx: float = absf(gx - float(ob["gx"]))
		var dy: float = absf(gy - float(ob["gy"]))
		if dx < float(ob["rx"]) + radius and dy < float(ob["ry"]) + radius:
			return true
	return false


static func is_blocked_world(world_pos: Vector2, radius: float = 0.22) -> bool:
	var g: Vector2 = iso_to_grid(world_pos)
	return is_blocked_grid(g.x, g.y, radius)


static func blocks_projectile_grid(gx: float, gy: float) -> bool:
	if gx < 0.12 or gx > float(MAP_COLS) - 0.12 or gy < 0.12 or gy > float(MAP_ROWS) - 0.12:
		return true
	# Apenas pilar alto, armario e estantes altas bloqueiam balas; caixotes/tambores permitem atirar por cima
	for ob in OBSTACLES:
		var oid: String = String(ob["id"])
		if oid == "pillar_mid" or oid == "locker_north" or oid == "shelf_nw" or oid == "shelf_east":
			if absf(gx - float(ob["gx"])) < float(ob["rx"]) and absf(gy - float(ob["gy"])) < float(ob["ry"]):
				return true
	return false


static func raycast_world(origin_iso: Vector2, angle_rad: float, max_dist: float, step: float = 4.0) -> Dictionary:
	var dir := Vector2(cos(angle_rad), sin(angle_rad))
	var dist: float = 6.0
	while dist <= max_dist:
		var sample: Vector2 = origin_iso + dir * dist
		# Projeta para o plano do piso (origem do tiro esta ~24px acima dos pes)
		var g: Vector2 = iso_to_grid(sample + Vector2(0.0, 22.0))
		if blocks_projectile_grid(g.x, g.y):
			return {"hit_wall": true, "hit_pos": sample, "distance": dist}
		dist += step
	return {"hit_wall": false, "hit_pos": origin_iso + dir * max_dist, "distance": max_dist}


static func build_navigation_polygon() -> NavigationPolygon:
	var nav_poly := NavigationPolygon.new()
	nav_poly.agent_radius = 10.0
	var src := NavigationMeshSourceGeometryData2D.new()

	var pad: float = 0.42
	var outer := PackedVector2Array([
		grid_to_iso(pad, pad),
		grid_to_iso(float(MAP_COLS) - pad, pad),
		grid_to_iso(float(MAP_COLS) - pad, float(MAP_ROWS) - pad),
		grid_to_iso(pad, float(MAP_ROWS) - pad),
	])
	src.add_traversable_outline(outer)

	for ob in OBSTACLES:
		var ox: float = float(ob["gx"])
		var oy: float = float(ob["gy"])
		var rx: float = float(ob["rx"]) + 0.08
		var ry: float = float(ob["ry"]) + 0.08
		var hole := PackedVector2Array([
			grid_to_iso(ox - rx, oy - ry),
			grid_to_iso(ox + rx, oy - ry),
			grid_to_iso(ox + rx, oy + ry),
			grid_to_iso(ox - rx, oy + ry),
		])
		src.add_obstruction_outline(hole)

	NavigationServer2D.bake_from_source_geometry_data(nav_poly, src)
	return nav_poly
