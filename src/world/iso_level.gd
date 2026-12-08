extends Node2D

## Ala Leste — Hospital Santa Áurea (1998).
## True 2:1 isometric level builder with Y-sorted architecture, collision, flickering tungsten lights, props, and dust motes.

signal door_unlocked()

const MAP_COLS: int = 16
const MAP_ROWS: int = 10

# Legend:
# '#' = tall back/interior wall, 'L' = wall with flickering tungsten sconce, 'D' = Setor B blast door
# 'x' = low cutaway front perimeter rail (blocks movement without hiding player)
# '.' = terrazzo floor, 'c' = cracked floor, 'p' = water puddle, 'b' = dried crimson stain, 'g' = industrial metal grate
const LAYOUT: Array[String] = [
	"###L######L###D#",
	"#..c...#....g.g#",
	"#..p...#...bggg#",
	"#......#....ggg#",
	"#..c........b..x",
	"#....p.....c...x",
	"#..c...#..b....x",
	"#......#.....p.x",
	"#..p...#..c....x",
	"xxxxxxxxxxxxxxxx",
]

var y_sort: Node2D
var floor_layer: Node2D
var interactables: Array[Node2D] = []
var player_spawn: Vector2 = Vector2.ZERO
var eco_waypoints: Array[Vector2] = []

var _flicker_lights: Array[Dictionary] = []
var _door_sprite: Sprite2D = null
var _door_light: PointLight2D = null
var _door_interactable: Node2D = null
var _door_is_open: bool = false
var _time: float = 0.0

var _tex_cache: Dictionary = {}


func _ready() -> void:
	_preload_textures()
	floor_layer = Node2D.new()
	floor_layer.name = "FloorLayer"
	floor_layer.z_index = -10
	add_child(floor_layer)

	y_sort = Node2D.new()
	y_sort.name = "YSortWorld"
	y_sort.y_sort_enabled = true
	add_child(y_sort)

	_build_map()
	_build_props_and_pickups()
	_build_dust_motes()


func _preload_textures() -> void:
	var paths: Dictionary = {
		"floor": "res://assets/tiles/floor_tile.png",
		"cracked": "res://assets/tiles/floor_cracked.png",
		"puddle": "res://assets/tiles/floor_puddle.png",
		"blood": "res://assets/tiles/floor_blood.png",
		"grate": "res://assets/tiles/floor_grate.png",
		"wall": "res://assets/tiles/wall_block.png",
		"wall_lamp": "res://assets/tiles/wall_lamp.png",
		"wall_door_locked": "res://assets/tiles/wall_door_locked.png",
		"wall_door_open": "res://assets/tiles/wall_door_open.png",
		"prop_desk": "res://assets/sprites/prop_desk.png",
		"prop_tape_cart": "res://assets/sprites/prop_tape_cart.png",
		"prop_gurney": "res://assets/sprites/prop_gurney.png",
		"prop_cabinet": "res://assets/sprites/prop_cabinet.png",
		"prop_debris": "res://assets/sprites/prop_debris.png",
		"pickup_ammo": "res://assets/sprites/pickup_ammo.png",
		"pickup_medkit": "res://assets/sprites/pickup_medkit.png",
		"pickup_keycard": "res://assets/sprites/pickup_keycard.png",
		"light_radial": "res://assets/lights/light_radial.png",
	}
	for k in paths.keys():
		_tex_cache[k] = load(str(paths[k]))


func _make_iso_collider(parent: Node2D, scale_factor: float = 0.96) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var poly := CollisionPolygon2D.new()
	var hw: float = IsoMath.HALF_W * scale_factor
	var hh: float = IsoMath.HALF_H * scale_factor
	poly.polygon = PackedVector2Array([
		Vector2(0, -hh),
		Vector2(hw, 0),
		Vector2(0, hh),
		Vector2(-hw, 0),
	])
	body.add_child(poly)
	parent.add_child(body)


func _build_map() -> void:
	var interact_script: Script = load("res://src/world/interactable.gd")

	for gy in range(MAP_ROWS):
		var row_str: String = LAYOUT[gy]
		for gx in range(MAP_COLS):
			var ch: String = row_str.substr(gx, 1)
			var iso_pos: Vector2 = IsoMath.grid_to_iso(Vector2(gx, gy))

			# Always place floor under walkable tiles & cutaway edges
			if ch != "#" and ch != "L" and ch != "D":
				var f_key: String = "floor"
				match ch:
					"c": f_key = "cracked"
					"p": f_key = "puddle"
					"b": f_key = "blood"
					"g": f_key = "grate"
				var floor_sp := Sprite2D.new()
				floor_sp.texture = _tex_cache[f_key]
				floor_sp.position = iso_pos
				if ch == "x":
					floor_sp.modulate = Color(0.28, 0.34, 0.40, 0.85)
				floor_layer.add_child(floor_sp)

			if ch in ["#", "L", "D"]:
				var wall_root := Node2D.new()
				wall_root.position = iso_pos
				var sp := Sprite2D.new()
				if ch == "L":
					sp.texture = _tex_cache["wall_lamp"]
				elif ch == "D":
					sp.texture = _tex_cache["wall_door_locked"]
					_door_sprite = sp
				else:
					sp.texture = _tex_cache["wall"]
				# Base diamond bottom is at y=67 in 48x68 wall image; diamond center is at y=56 -> offset y = -22
				sp.offset = Vector2(0, -22)
				wall_root.add_child(sp)
				_make_iso_collider(wall_root, 0.98)
				y_sort.add_child(wall_root)

				if ch == "L":
					var lamp := PointLight2D.new()
					lamp.texture = _tex_cache["light_radial"]
					lamp.position = iso_pos + Vector2(-8, -22)
					lamp.color = Color(0.98, 0.72, 0.40, 1.0)
					lamp.energy = 1.05
					lamp.texture_scale = 0.95
					add_child(lamp)
					_flicker_lights.append({
						"light": lamp,
						"base": 1.05,
						"phase": float(gx) * 1.7,
						"flickery": gx > 6,
					})
				elif ch == "D":
					_door_light = PointLight2D.new()
					_door_light.texture = _tex_cache["light_radial"]
					_door_light.position = iso_pos + Vector2(10, -14)
					_door_light.color = Color(0.92, 0.25, 0.25, 1.0)
					_door_light.energy = 0.85
					_door_light.texture_scale = 0.55
					add_child(_door_light)

					_door_interactable = Node2D.new()
					_door_interactable.set_script(interact_script)
					_door_interactable.position = IsoMath.grid_to_iso(Vector2(gx, gy + 1))
					_door_interactable.interact_id = "door_setor_b"
					_door_interactable.prompt_label = "Porta Blindada — Setor B"
					_door_interactable.interact_type = "door"
					_door_interactable.interact_radius = 48.0
					_door_interactable.interacted.connect(_on_door_interacted)
					y_sort.add_child(_door_interactable)
					interactables.append(_door_interactable)

			elif ch == "x":
				# Low invisible perimeter collision keeping isometric visibility completely unobstructed
				var rail := Node2D.new()
				rail.position = iso_pos
				_make_iso_collider(rail, 0.92)
				y_sort.add_child(rail)

	# Emergency corridor crimson glow in central choke-point
	var emerg := PointLight2D.new()
	emerg.texture = _tex_cache["light_radial"]
	emerg.position = IsoMath.grid_to_iso(Vector2(8.0, 4.4)) + Vector2(0, -18)
	emerg.color = Color(0.90, 0.30, 0.26, 1.0)
	emerg.energy = 0.72
	emerg.texture_scale = 0.82
	add_child(emerg)
	_flicker_lights.append({
		"light": emerg,
		"base": 0.72,
		"phase": 4.2,
		"flickery": true,
	})

	player_spawn = IsoMath.grid_to_iso(Vector2(2.6, 5.4))
	eco_waypoints = [
		IsoMath.grid_to_iso(Vector2(11.6, 4.2)),
		IsoMath.grid_to_iso(Vector2(13.2, 6.4)),
		IsoMath.grid_to_iso(Vector2(11.0, 7.2)),
	]


func _add_prop(tex_key: String, grid_pos: Vector2, offset: Vector2, collider_scale: float = 0.55) -> Node2D:
	var root := Node2D.new()
	root.position = IsoMath.grid_to_iso(grid_pos)
	var sp := Sprite2D.new()
	sp.texture = _tex_cache[tex_key]
	sp.offset = offset
	root.add_child(sp)
	if collider_scale > 0.0:
		_make_iso_collider(root, collider_scale)
	y_sort.add_child(root)
	return root


func _add_interactable_prop(tex_key: String, grid_pos: Vector2, offset: Vector2, collider_scale: float, label: String, itype: String, payload: String, qty: int = 1) -> Node2D:
	var interact_script: Script = load("res://src/world/interactable.gd")
	var node := Node2D.new()
	node.set_script(interact_script)
	node.position = IsoMath.grid_to_iso(grid_pos)
	node.prompt_label = label
	node.interact_type = itype
	node.payload_id = payload
	node.payload_qty = qty
	node.interact_radius = 44.0

	var sp := Sprite2D.new()
	sp.texture = _tex_cache[tex_key]
	sp.offset = offset
	node.add_child(sp)
	if collider_scale > 0.0:
		_make_iso_collider(node, collider_scale)
	y_sort.add_child(node)
	interactables.append(node)
	return node


func _build_props_and_pickups() -> void:
	# West entrance: Reception desk with FILE #001 (Limiar lore!)
	_add_interactable_prop(
		"prop_desk", Vector2(4.2, 3.0), Vector2(0, -10), 0.62,
		"Ler FILE #001 (Recepção)", "lore", "file_001"
	)

	# North-west alcove: Iconic magnetic reel-to-reel tape recorder cart + phosphor LED glow!
	var tape_cart := _add_interactable_prop(
		"prop_tape_cart", Vector2(1.8, 2.2), Vector2(0, -12), 0.45,
		"Ouvir Gravador de Rolo", "lore", "tape_deck"
	)
	var tape_light := PointLight2D.new()
	tape_light.texture = _tex_cache["light_radial"]
	tape_light.position = tape_cart.position + Vector2(0, -14)
	tape_light.color = Color(0.45, 0.90, 0.78, 1.0)
	tape_light.energy = 0.78
	tape_light.texture_scale = 0.56
	add_child(tape_light)
	_flicker_lights.append({"light": tape_light, "base": 0.78, "phase": 1.1, "flickery": false})

	# Medical cabinet & archive debris in west/south wing
	_add_prop("prop_cabinet", Vector2(5.6, 1.8), Vector2(0, -16), 0.48)
	_add_prop("prop_debris", Vector2(1.8, 7.6), Vector2(0, -6), 0.42)
	_add_prop("prop_gurney", Vector2(3.8, 7.3), Vector2(0, -10), 0.52)

	# Central hallway atmospheric hospital gurney + debris
	_add_prop("prop_gurney", Vector2(9.2, 2.2), Vector2(0, -10), 0.52)
	_add_prop("prop_debris", Vector2(9.4, 7.8), Vector2(0, -6), 0.42)
	_add_prop("prop_cabinet", Vector2(13.8, 7.5), Vector2(0, -16), 0.48)

	# World Pickups (checked physically against the 6x4 Grid Inventory!)
	_add_interactable_prop(
		"pickup_ammo", Vector2(4.6, 5.8), Vector2(0, -4), 0.0,
		"Munição 9mm (+6)", "pickup", "ammo_9mm", 6
	)
	_add_interactable_prop(
		"pickup_medkit", Vector2(5.2, 2.6), Vector2(0, -5), 0.0,
		"Kit Médico (1×2)", "pickup", "medkit", 1
	)
	_add_interactable_prop(
		"pickup_keycard", Vector2(12.6, 5.2), Vector2(0, -4), 0.0,
		"Cartão — Setor B", "pickup", "keycard_b", 1
	)


func _build_dust_motes() -> void:
	# CPUParticles2D is 100% WebGL 2 single-threaded reliable
	var dust := CPUParticles2D.new()
	dust.position = IsoMath.grid_to_iso(Vector2(7.5, 4.5))
	dust.amount = 42
	dust.lifetime = 6.0
	dust.preprocess = 3.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(260, 140)
	dust.direction = Vector2(0.4, -0.3)
	dust.spread = 50.0
	dust.gravity = Vector2.ZERO
	dust.initial_velocity_min = 3.0
	dust.initial_velocity_max = 9.0
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 1.6
	dust.color = Color(0.86, 0.84, 0.72, 0.30)
	dust.z_index = 40
	add_child(dust)


func _on_door_interacted(_node: Node2D) -> void:
	if _door_is_open:
		return
	if not GameState.has_item_id("keycard_b"):
		GameState.play_sfx("ui_error", -4.0)
		GameState.notify("TRANCADA — REQUER CARTÃO DO SETOR B", Color(0.94, 0.44, 0.40))
		return

	_door_is_open = true
	if _door_sprite != null:
		_door_sprite.texture = _tex_cache["wall_door_open"]
	if _door_light != null:
		_door_light.color = Color(0.45, 0.94, 0.80, 1.0)
		_door_light.energy = 1.35
	if _door_interactable != null:
		_door_interactable.consumed = true
		_door_interactable.set_highlighted(false)
	GameState.play_sfx("door_unlock", -2.0)
	GameState.notify("ACESSO AUTORIZADO — SETOR B DESTRANCADO", Color(0.55, 0.96, 0.84))
	door_unlocked.emit()


func _process(delta: float) -> void:
	_time += delta
	for entry in _flicker_lights:
		var light: PointLight2D = entry["light"]
		var base_e: float = float(entry["base"])
		var ph: float = float(entry["phase"])
		var flick: bool = bool(entry["flickery"])
		var wave: float = sin(_time * 3.1 + ph) * 0.06
		if flick:
			var dip: float = sin(_time * 19.7 + ph * 2.3) * sin(_time * 7.3 + ph)
			if dip > 0.82:
				wave -= 0.42
		light.energy = maxf(0.18, base_e + wave)
