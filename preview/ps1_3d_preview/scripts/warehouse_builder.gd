extends Node3D
class_name WarehouseBuilder3D

# Constroi o Deposito Industrial Abandonado em 3D Low-Poly PS1 com texturas Nearest + colisao real.
var led_light: OmniLight3D
var lamp_light: OmniLight3D
var chest_light: OmniLight3D
var supply_chest_node: Node3D
var supply_chest_pos: Vector3 = Vector3(-2.15, 0.0, 0.95)
var _time: float = 0.0


func _ready() -> void:
	_build_room()
	_build_lighting_and_atmosphere()
	_build_props()


func _process(delta: float) -> void:
	_time += delta
	if led_light:
		led_light.light_energy = 1.15 + 0.45 * sin(_time * 2.8)
	if lamp_light:
		var flicker: float = 0.90 + 0.10 * sin(_time * 11.3) * cos(_time * 27.0)
		lamp_light.light_energy = 1.9 * flicker
	if chest_light:
		chest_light.light_energy = 0.58 + 0.14 * sin(_time * 3.4)


func get_supply_chest_pos() -> Vector3:
	return supply_chest_pos


func _make_ps1_mat(tex_path: String, normal_path: String = "", uv_scale: Vector3 = Vector3.ONE, roughness: float = 0.90, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if tex_path != "" and ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path)
	if normal_path != "" and ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path)
		mat.normal_scale = 0.85
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.roughness = roughness
	mat.metallic = metallic
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	return mat


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_y_deg: float = 0.0, with_collision: bool = true, cast_shadow: bool = true) -> Node3D:
	var root: Node3D
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		root = body
	else:
		root = Node3D.new()
		root.name = node_name

	root.position = pos
	root.rotation_degrees.y = rot_y_deg

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	parent.add_child(root)
	return root


func _add_cylinder(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, with_collision: bool = true) -> Node3D:
	var root: Node3D
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		col.shape = shape
		body.add_child(col)
		root = body
	else:
		root = Node3D.new()
		root.name = node_name

	root.position = pos
	root.rotation_degrees = rot_deg

	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	root.add_child(mi)
	parent.add_child(root)
	return root


func _build_room() -> void:
	var room := Node3D.new()
	room.name = "RoomGeometry"
	add_child(room)

	# Piso principal 10m x 10m (lajes de concreto pixeladas)
	var floor_mat := _make_ps1_mat(
		"res://assets/textures/floor_concrete.png",
		"res://assets/textures/floor_concrete_n.png",
		Vector3(5.0, 5.0, 1.0),
		0.86,
		0.05
	)
	_add_box(room, "FloorSlab", Vector3(10.0, 0.3, 10.0), Vector3(0.0, -0.15, 0.0), floor_mat, 0.0, true, false)

	# Pocas d'agua umidas sutis e refletivas (deixando o concreto aparecer por baixo!)
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.07, 0.11, 0.17, 0.45)
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mat.roughness = 0.05
	puddle_mat.metallic = 0.55
	for p_info in [
		[Vector3(-1.8, 0.008, -1.6), Vector3(1.5, 0.01, 1.0), 18.0],
		[Vector3(1.9, 0.008, -0.8), Vector3(1.7, 0.01, 1.2), -24.0],
		[Vector3(-1.2, 0.008, 2.2), Vector3(1.3, 0.01, 0.9), 12.0],
	]:
		var pm := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.5
		cm.bottom_radius = 0.5
		cm.height = 0.008
		cm.radial_segments = 10
		pm.mesh = cm
		pm.material_override = puddle_mat
		pm.position = p_info[0]
		pm.scale = p_info[1]
		pm.rotation_degrees.y = p_info[2]
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		room.add_child(pm)

	# Paredes de fundo (NW em z = -5 e NE em x = +5) com reboco verde-salvia + tijolos
	var wall_nw_mat := _make_ps1_mat(
		"res://assets/textures/wall_plaster.png",
		"res://assets/textures/wall_plaster_n.png",
		Vector3(3.4, 1.0, 1.0),
		0.92
	)
	var wall_ne_mat := _make_ps1_mat(
		"res://assets/textures/wall_plaster.png",
		"res://assets/textures/wall_plaster_n.png",
		Vector3(3.4, 1.0, 1.0),
		0.92
	)
	_add_box(room, "WallNW", Vector3(10.4, 3.6, 0.35), Vector3(0.0, 1.8, -5.0), wall_nw_mat)
	_add_box(room, "WallNE", Vector3(0.35, 3.6, 10.4), Vector3(5.0, 1.8, 0.0), wall_ne_mat)

	# Moldura escura de corte do teto no topo das paredes (assinatura visual Signalis)
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.055, 0.075, 0.125, 1.0)
	cap_mat.roughness = 1.0
	_add_box(room, "WallCapNW", Vector3(10.5, 0.14, 0.42), Vector3(0.0, 3.65, -5.0), cap_mat, 0.0, false, false)
	_add_box(room, "WallCapNE", Vector3(0.42, 0.14, 10.5), Vector3(5.0, 3.65, 0.0), cap_mat, 0.0, false, false)

	# Barreiras invisiveis nas bordas frontais (SW e SE) para nao cair do mapa sem tampar a camera
	for b_info in [
		["BoundSW", Vector3(10.4, 2.5, 0.3), Vector3(0.0, 1.25, 5.05)],
		["BoundSE", Vector3(0.3, 2.5, 10.4), Vector3(-5.05, 1.25, 0.0)],
	]:
		var sb := StaticBody3D.new()
		sb.name = b_info[0]
		sb.position = b_info[2]
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b_info[1]
		cs.shape = sh
		sb.add_child(cs)
		room.add_child(sb)

	# Janela alta gradeada 3D real na parede NW (vidro de luar frio + moldura + 5 grades de ferro 3D!)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.68, 0.84, 0.98)
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.56, 0.78, 0.98)
	glass_mat.emission_energy_multiplier = 1.45
	_add_box(room, "WindowGlassNW", Vector3(1.52, 1.06, 0.06), Vector3(-2.2, 2.02, -4.82), glass_mat, 0.0, false, false)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.11, 0.14, 0.19)
	frame_mat.roughness = 0.80
	frame_mat.metallic = 0.35
	# Moldura superior, inferior e laterais
	_add_box(room, "WinFrameT", Vector3(1.66, 0.10, 0.16), Vector3(-2.2, 2.57, -4.78), frame_mat, 0.0, false, true)
	_add_box(room, "WinFrameB", Vector3(1.66, 0.10, 0.18), Vector3(-2.2, 1.47, -4.77), frame_mat, 0.0, false, true)
	_add_box(room, "WinFrameL", Vector3(0.10, 1.14, 0.16), Vector3(-2.98, 2.02, -4.78), frame_mat, 0.0, false, true)
	_add_box(room, "WinFrameR", Vector3(0.10, 1.14, 0.16), Vector3(-1.42, 2.02, -4.78), frame_mat, 0.0, false, true)
	# Grades 3D verticais e travessa horizontal
	for gx in [-2.72, -2.46, -2.20, -1.94, -1.68]:
		_add_box(room, "WinBarV", Vector3(0.045, 1.04, 0.08), Vector3(gx, 2.02, -4.76), frame_mat, 0.0, false, false)
	_add_box(room, "WinBarH", Vector3(1.52, 0.05, 0.08), Vector3(-2.2, 2.02, -4.76), frame_mat, 0.0, false, false)

	# Caixa de disjuntores + conduites + LED vermelho na parede NW
	var brk_mat := _make_ps1_mat("res://assets/textures/breaker_box.png", "", Vector3.ONE, 0.65, 0.25)
	_add_box(room, "BreakerBox", Vector3(0.62, 0.78, 0.18), Vector3(-0.65, 1.85, -4.76), brk_mat, 0.0, false, true)
	var pipe_mat := _make_ps1_mat("res://assets/textures/metal_rust.png", "res://assets/textures/metal_rust_n.png", Vector3(1, 3, 1), 0.72, 0.45)
	_add_cylinder(room, "BreakerPipeL", 0.04, 3.4, Vector3(-0.78, 1.7, -4.78), pipe_mat, Vector3.ZERO, false)
	_add_cylinder(room, "BreakerPipeR", 0.04, 3.4, Vector3(-0.52, 1.7, -4.78), pipe_mat, Vector3.ZERO, false)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(1.0, 0.22, 0.28)
	led_mat.emission_enabled = true
	led_mat.emission = Color(1.0, 0.16, 0.22)
	led_mat.emission_energy_multiplier = 3.5
	_add_box(room, "BreakerLED", Vector3(0.06, 0.06, 0.04), Vector3(-0.46, 2.08, -4.66), led_mat, 0.0, false, false)

	# Canos industriais verticais nas paredes NW e NE
	for px in [-4.05, -3.72]:
		_add_cylinder(room, "PipeNW", 0.075, 3.5, Vector3(px, 1.75, -4.75), pipe_mat, Vector3.ZERO, false)
	for pz in [2.35, 2.68]:
		_add_cylinder(room, "PipeNE", 0.075, 3.5, Vector3(4.75, 1.75, pz), pipe_mat, Vector3.ZERO, false)

	# Porta metalica pesada trancada na parede NE + leitor ambar
	var door_mat := _make_ps1_mat("res://assets/textures/door_steel.png", "res://assets/textures/door_steel_n.png", Vector3.ONE, 0.75, 0.35)
	_add_box(room, "SteelDoorNE", Vector3(0.14, 2.35, 1.28), Vector3(4.80, 1.18, -1.75), door_mat, 0.0, false, true)
	var reader_mat := StandardMaterial3D.new()
	reader_mat.albedo_color = Color(1.0, 0.78, 0.32)
	reader_mat.emission_enabled = true
	reader_mat.emission = Color(1.0, 0.68, 0.22)
	reader_mat.emission_energy_multiplier = 2.8
	_add_box(room, "DoorReaderLED", Vector3(0.06, 0.08, 0.06), Vector3(4.78, 1.32, -2.56), reader_mat, 0.0, false, false)


func _build_lighting_and_atmosphere() -> void:
	var lights := Node3D.new()
	lights.name = "RareLightSources"
	add_child(lights)

	# 1. Luar frio pela janela gradeada NW (com sombra real, sem planos artificiais!)
	var moon := SpotLight3D.new()
	moon.name = "MoonlightSpot"
	moon.position = Vector3(-2.2, 2.15, -4.55)
	moon.look_at_from_position(moon.position, Vector3(-1.3, 0.0, -1.3), Vector3.UP)
	moon.light_color = Color(0.56, 0.78, 1.0)
	moon.light_energy = 3.2
	moon.spot_range = 9.0
	moon.spot_angle = 40.0
	moon.spot_attenuation = 1.3
	moon.shadow_enabled = true
	lights.add_child(moon)

	# 2. LED vermelho de emergencia no disjuntor
	led_light = OmniLight3D.new()
	led_light.name = "BreakerRedLight"
	led_light.position = Vector3(-0.46, 2.06, -4.45)
	led_light.light_color = Color(1.0, 0.16, 0.22)
	led_light.light_energy = 1.35
	led_light.omni_range = 3.2
	led_light.omni_attenuation = 1.8
	lights.add_child(led_light)

	# 3. Luminaria de bancada ambar (perto da porta NE)
	lamp_light = OmniLight3D.new()
	lamp_light.name = "WorkbenchAmberLight"
	lamp_light.position = Vector3(3.25, 1.35, -0.55)
	lamp_light.light_color = Color(1.0, 0.68, 0.30)
	lamp_light.light_energy = 1.9
	lamp_light.omni_range = 4.6
	lamp_light.omni_attenuation = 1.65
	lamp_light.shadow_enabled = true
	lights.add_child(lamp_light)

	# 4. Poeira fina flutuando na atmosfera (CPUParticles3D -> 100% WebGL2 safe!)
	var dust := CPUParticles3D.new()
	dust.name = "AtmosphericDust"
	dust.position = Vector3(0.0, 1.8, 0.0)
	dust.amount = 36
	dust.lifetime = 8.0
	dust.preprocess = 4.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(4.2, 1.4, 4.2)
	dust.gravity = Vector3(0.0, -0.02, 0.0)
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.07
	dust.direction = Vector3(0.4, 0.2, 0.4)
	var d_mesh := BoxMesh.new()
	d_mesh.size = Vector3(0.03, 0.03, 0.03)
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_color = Color(0.86, 0.84, 0.76, 0.45)
	d_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	d_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d_mesh.material = d_mat
	dust.mesh = d_mesh
	lights.add_child(dust)


func _build_props() -> void:
	var props := Node3D.new()
	props.name = "WarehouseProps"
	add_child(props)

	var crate_mat := _make_ps1_mat("res://assets/textures/crate_wood.png", "res://assets/textures/crate_wood_n.png", Vector3.ONE, 0.90)
	var metal_mat := _make_ps1_mat("res://assets/textures/metal_rust.png", "res://assets/textures/metal_rust_n.png", Vector3.ONE, 0.72, 0.40)
	var locker_mat := _make_ps1_mat("res://assets/textures/locker_front.png", "", Vector3.ONE, 0.70, 0.35)
	var barrel_mat := _make_ps1_mat("res://assets/textures/barrel_side.png", "", Vector3.ONE, 0.76, 0.25)
	var pillar_mat := _make_ps1_mat("res://assets/textures/pillar_concrete.png", "res://assets/textures/pillar_concrete_n.png", Vector3.ONE, 0.92)
	var card_mat := _make_ps1_mat("res://assets/textures/cardboard_box.png", "", Vector3.ONE, 0.94)

	# Pilha de caixotes a esquerda (NW/SW — caixotes industriais de cobertura solida 1.08-1.14m!)
	_add_box(props, "CrateBaseL", Vector3(0.98, 1.14, 0.98), Vector3(-3.65, 0.57, -0.85), crate_mat, 6.0)
	_add_box(props, "CrateTopL", Vector3(0.78, 0.78, 0.78), Vector3(-3.72, 1.53, -0.92), crate_mat, -12.0)
	_add_box(props, "CrateSideL", Vector3(0.92, 1.08, 0.92), Vector3(-3.85, 0.54, 0.25), crate_mat, -4.0)
	_add_box(props, "CrateFrontL", Vector3(0.90, 1.06, 0.90), Vector3(-3.1, 0.53, 2.75), crate_mat, 14.0)

	# Tambores de oleo (em pe + tombado perto da janela)
	_add_cylinder(props, "BarrelUpright", 0.34, 0.96, Vector3(-2.6, 0.48, -2.65), barrel_mat)
	_add_cylinder(props, "BarrelTipped", 0.32, 0.94, Vector3(-1.85, 0.32, -2.15), barrel_mat, Vector3(0.0, 28.0, 90.0))

	# Armario metalico duplo no fundo
	_add_box(props, "RustedLocker", Vector3(1.05, 2.15, 0.58), Vector3(1.05, 1.075, -4.45), locker_mat)

	# Estante metalica fundo + Estante metalica 1o plano direita
	_build_shelf(props, "ShelfBack", Vector3(2.85, 0.0, -4.35), 0.0, metal_mat, card_mat)
	_build_shelf(props, "ShelfFrontR", Vector3(3.35, 0.0, 1.95), -90.0, metal_mat, card_mat)

	# Pilar de concreto quebrado com 4 vergalhoes expostos em 1o plano (assinatura do Conceito-Alvo!)
	_add_box(props, "ConcretePillar", Vector3(0.68, 2.15, 0.68), Vector3(1.35, 1.075, 1.55), pillar_mat)
	var rebar_mat := StandardMaterial3D.new()
	rebar_mat.albedo_color = Color(0.46, 0.24, 0.14)
	rebar_mat.roughness = 0.78
	rebar_mat.metallic = 0.55
	for r_off in [
		[Vector3(1.18, 2.34, 1.38), 0.44],
		[Vector3(1.52, 2.38, 1.40), 0.52],
		[Vector3(1.22, 2.30, 1.70), 0.36],
		[Vector3(1.48, 2.32, 1.68), 0.40],
	]:
		_add_cylinder(props, "Rebar", 0.024, r_off[1], r_off[0], rebar_mat, Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), false)
	_add_box(props, "CratePillar", Vector3(0.88, 1.06, 0.88), Vector3(0.32, 0.53, 2.15), crate_mat, 8.0)

	# Bancada industrial com documentos e luminaria ambar perto da porta NE
	var bench := Node3D.new()
	bench.name = "Workbench"
	bench.position = Vector3(3.45, 0.0, -0.55)
	props.add_child(bench)
	_add_box(bench, "BenchTop", Vector3(1.45, 0.10, 0.82), Vector3(0.0, 0.85, 0.0), crate_mat, 0.0, true)
	for leg_p in [Vector3(-0.64, 0.42, -0.34), Vector3(0.64, 0.42, -0.34), Vector3(-0.64, 0.42, 0.34), Vector3(0.64, 0.42, 0.34)]:
		_add_box(bench, "Leg", Vector3(0.07, 0.84, 0.07), leg_p, metal_mat, 0.0, false)
	# Papel / prancheta sobre a mesa
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.82, 0.80, 0.72)
	paper_mat.roughness = 0.95
	_add_box(bench, "Clipboard", Vector3(0.32, 0.02, 0.24), Vector3(-0.18, 0.91, 0.06), paper_mat, 14.0, false, false)
	# Luminaria de mesa
	_add_cylinder(bench, "LampBase", 0.10, 0.05, Vector3(0.42, 0.925, -0.14), metal_mat, Vector3.ZERO, false)
	_add_cylinder(bench, "LampArm", 0.02, 0.40, Vector3(0.38, 1.12, -0.14), metal_mat, Vector3(0, 0, 16), false)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.88, 0.55)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.78, 0.38)
	bulb_mat.emission_energy_multiplier = 3.2
	_add_box(bench, "LampBulb", Vector3(0.16, 0.08, 0.14), Vector3(0.28, 1.28, -0.14), bulb_mat, 0.0, false, false)

	# BAU DE SUPRIMENTOS 3D (Item Box estilo Survival Horror / RPG perto do spawn da Miriam — interacao [E]!)
	_build_supply_chest(props, supply_chest_pos, 32.0, metal_mat)


func _build_supply_chest(parent: Node3D, pos: Vector3, rot_y_deg: float, metal_mat: Material) -> void:
	supply_chest_node = Node3D.new()
	supply_chest_node.name = "SupplyChest3D"
	supply_chest_node.position = pos
	supply_chest_node.rotation_degrees.y = rot_y_deg
	parent.add_child(supply_chest_node)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.14, 0.17, 0.21)
	body_mat.roughness = 0.72
	body_mat.metallic = 0.42
	body_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.82, 0.65, 0.30)
	brass_mat.roughness = 0.42
	brass_mat.metallic = 0.72
	brass_mat.emission_enabled = true
	brass_mat.emission = Color(0.75, 0.52, 0.16)
	brass_mat.emission_energy_multiplier = 0.55

	# Caixa principal metalica com colisao real (cobrindo tambem a tampa para bloquear tiros agachados!)
	_add_box(supply_chest_node, "ChestBody", Vector3(0.98, 0.56, 0.56), Vector3(0.0, 0.28, 0.0), body_mat, 0.0, true, true)
	# Tampa chanfrada superior
	_add_box(supply_chest_node, "ChestLid", Vector3(1.00, 0.11, 0.58), Vector3(0.0, 0.515, 0.0), metal_mat, 0.0, false, true)
	# Travas e faixas de reforco metalicas + fecho frontal de latao ambar
	for sx in [-0.36, 0.36]:
		_add_box(supply_chest_node, "ChestStrap", Vector3(0.07, 0.58, 0.60), Vector3(sx, 0.29, 0.0), metal_mat, 0.0, false, false)
	_add_box(supply_chest_node, "ChestClasp", Vector3(0.16, 0.12, 0.05), Vector3(0.0, 0.44, 0.29), brass_mat, 0.0, false, false)
	_add_box(supply_chest_node, "ChestRim", Vector3(0.98, 0.03, 0.57), Vector3(0.0, 0.46, 0.0), brass_mat, 0.0, false, false)

	# Ponto de luz sutil ambar sobre o fecho para leitura diegetica imediata no escuro do deposito
	chest_light = OmniLight3D.new()
	chest_light.name = "SupplyChestGlow"
	chest_light.position = Vector3(0.0, 0.82, 0.22)
	chest_light.light_color = Color(1.0, 0.74, 0.34)
	chest_light.light_energy = 0.62
	chest_light.omni_range = 2.6
	chest_light.omni_attenuation = 1.8
	supply_chest_node.add_child(chest_light)


func _build_shelf(parent: Node3D, node_name: String, pos: Vector3, rot_y: float, metal_mat: Material, card_mat: Material) -> void:
	var shelf := Node3D.new()
	shelf.name = node_name
	shelf.position = pos
	shelf.rotation_degrees.y = rot_y
	parent.add_child(shelf)

	# Corpo de colisao unico para a estante
	var col_body := StaticBody3D.new()
	col_body.position = Vector3(0.0, 0.95, 0.0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.65, 1.90, 0.62)
	cs.shape = sh
	col_body.add_child(cs)
	shelf.add_child(col_body)

	# 4 postes e 3 prateleiras
	for px in [-0.78, 0.78]:
		for pz in [-0.27, 0.27]:
			_add_box(shelf, "Post", Vector3(0.06, 1.90, 0.06), Vector3(px, 0.95, pz), metal_mat, 0.0, false)
	for py in [0.35, 1.02, 1.68]:
		_add_box(shelf, "Tier", Vector3(1.62, 0.05, 0.58), Vector3(0.0, py, 0.0), metal_mat, 0.0, false)

	# Caixas de papelao e latas de suprimentos
	_add_box(shelf, "Box1", Vector3(0.46, 0.36, 0.38), Vector3(-0.42, 0.56, 0.0), card_mat, 5.0, false)
	_add_box(shelf, "Box2", Vector3(0.38, 0.32, 0.34), Vector3(0.34, 0.54, 0.02), card_mat, -7.0, false)
	_add_box(shelf, "BoxTop", Vector3(0.42, 0.34, 0.36), Vector3(0.36, 1.88, -0.02), card_mat, 4.0, false)

	var can_colors := [Color(0.36, 0.44, 0.28), Color(0.64, 0.22, 0.22), Color(0.80, 0.64, 0.28), Color(0.36, 0.44, 0.28)]
	for i in range(can_colors.size()):
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = can_colors[i]
		cmat.roughness = 0.62
		cmat.metallic = 0.25
		_add_cylinder(shelf, "Can", 0.075, 0.22, Vector3(-0.52 + i * 0.28, 1.15, 0.04 * (i % 2)), cmat, Vector3.ZERO, false)
