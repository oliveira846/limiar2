extends Control

# Cena principal do Preview 3D PS1 / Signalis (Limiar 2 — Fase 0)
# Renderiza o mundo 3D dentro de um SubViewport pixelado (480x270 / 640x360 / 960x540)
# mantendo a HUD tatica nitida por cima.

const RES_PRESETS := [
	{"name": "PS1 Clássico (480×270)", "size": Vector2i(480, 270)},
	{"name": "Signalis (640×360)",     "size": Vector2i(640, 360)},
	{"name": "Hi-Bit HD (960×540)",    "size": Vector2i(960, 540)},
]

var _res_idx: int = 1
var _dither_on: bool = true
var _closeup_cam: bool = false
var _capture_mode: bool = false
var _capture_frame: int = 0
var _capture_stage: int = 0

var viewport_display: TextureRect
var sub_viewport: SubViewport
var post_mat: ShaderMaterial
var camera: Camera3D
var warehouse: WarehouseBuilder3D
var player: PlayerPS1

var lbl_status: Label
var lbl_mode: Label
var _last_hud_key: String = ""
var _cam_pos_smooth: Vector3 = Vector3(-5.2, 6.2, 5.8)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var user_args := OS.get_cmdline_user_args()
	_capture_mode = ("--capture-preview" in user_args)

	_setup_viewport_and_world()
	_setup_hud()
	_apply_resolution_preset(_res_idx)

	if DisplayServer.get_name() == "headless":
		_run_headless_self_check()
		return


func _setup_viewport_and_world() -> void:
	# SubViewport independente + TextureRect NEAREST -> zero warnings e pixelizacao PS1 100% real!
	sub_viewport = SubViewport.new()
	sub_viewport.name = "World3DViewport"
	sub_viewport.size = RES_PRESETS[_res_idx]["size"]
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub_viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(sub_viewport)

	viewport_display = TextureRect.new()
	viewport_display.name = "PS1ViewportDisplay"
	viewport_display.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	viewport_display.stretch_mode = TextureRect.STRETCH_SCALE
	viewport_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport_display.texture = sub_viewport.get_texture()

	var sh: Shader = load("res://shaders/ps1_post.gdshader")
	if sh:
		post_mat = ShaderMaterial.new()
		post_mat.shader = sh
		post_mat.set_shader_parameter("enable_dither", _dither_on)
		post_mat.set_shader_parameter("color_levels", 32.0)
		post_mat.set_shader_parameter("dither_strength", 0.50)
		viewport_display.material = post_mat
	add_child(viewport_display)

	# Ambiente sombrio indigo-ardosia (Enigma do Medo x Signalis x Resident Evil)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.024, 0.035, 0.059, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.14, 0.21, 0.34, 1.0)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.045, 0.075, 1.0)
	env.fog_density = 0.032

	var we := WorldEnvironment.new()
	we.name = "HorrorEnvironment"
	we.environment = env
	sub_viewport.add_child(we)

	# Deposito Industrial 3D
	warehouse = WarehouseBuilder3D.new()
	warehouse.name = "Warehouse3D"
	sub_viewport.add_child(warehouse)

	# Protagonista 3D (.glb Mixamo)
	player = PlayerPS1.new()
	player.name = "PlayerPS1"
	player.position = Vector3(-0.9, 0.0, -0.3)
	sub_viewport.add_child(player)

	# Camera 3/4 Isometrica estilo Signalis / Crow Country
	camera = Camera3D.new()
	camera.name = "IsoCamera3D"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 34.0
	camera.near = 0.1
	camera.far = 45.0
	sub_viewport.add_child(camera)
	_snap_camera_immediately()


func _setup_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "TacticalHUD"
	add_child(hud)

	# Barra superior minimalista estilo Signalis (compacta, sem obstruir janela nem area central)
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(12, 10)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.042, 0.060, 0.098, 0.86)
	sb.border_color = Color(0.92, 0.68, 0.30, 0.80)
	sb.border_width_left = 4
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_right = 2
	sb.content_margin_left = 10
	sb.content_margin_right = 11
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	top_panel.add_theme_stylebox_override("panel", sb)
	hud.add_child(top_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	top_panel.add_child(vb)

	var title := Label.new()
	title.text = "● LIMIAR 2 — PREVIEW 3D PS1 / SIGNALIS (FASE 0)"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.96, 0.78, 0.38))
	vb.add_child(title)

	lbl_mode = Label.new()
	lbl_mode.add_theme_font_size_override("font_size", 11)
	lbl_mode.add_theme_color_override("font_color", Color(0.78, 0.86, 0.95))
	vb.add_child(lbl_mode)

	lbl_status = Label.new()
	lbl_status.add_theme_font_size_override("font_size", 11)
	lbl_status.add_theme_color_override("font_color", Color(0.46, 0.84, 0.74))
	vb.add_child(lbl_status)

	# Barra discreta e responsiva de controles no rodape (adapta a janela grande e pequena)
	var bot_panel := PanelContainer.new()
	bot_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_panel.offset_left = 12
	bot_panel.offset_right = -12
	bot_panel.offset_bottom = -10
	bot_panel.offset_top = -38
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.border_color = Color(0.24, 0.36, 0.52, 0.78)
	bot_panel.add_theme_stylebox_override("panel", sb2)
	hud.add_child(bot_panel)

	var help := Label.new()
	help.text = "WASD: Andar  |  Shift: Correr  |  Mouse: Lanterna  |  Botão Dir./Q: Mirar Pistola  |  F: Lanterna  |  C: Câmera 3/4 ↔ Close-up  |  1/2/3: Res. PS1  |  G: Dither"
	help.add_theme_font_size_override("font_size", 11)
	help.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))
	help.clip_text = true
	help.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bot_panel.add_child(help)


func _apply_resolution_preset(idx: int) -> void:
	_res_idx = clampi(idx, 0, RES_PRESETS.size() - 1)
	var sz: Vector2i = RES_PRESETS[_res_idx]["size"]
	if sub_viewport:
		sub_viewport.size = sz
	if post_mat:
		post_mat.set_shader_parameter("virtual_resolution", Vector2(sz.x, sz.y))
		post_mat.set_shader_parameter("enable_dither", _dither_on)
	_refresh_hud_text()


func _refresh_hud_text(force: bool = false) -> void:
	if not lbl_mode or not lbl_status:
		return
	var preset_name: String = RES_PRESETS[_res_idx]["name"]
	var cam_str := "Close-up Inspeção" if _closeup_cam else "3/4 Isométrica"
	var dith_str := "Dither PS1 ON" if _dither_on else "Limpo (OFF)"
	var fl_str := "Acesa" if (player and player.flashlight_on) else "Apagada"
	var an_str := player.current_anim_label if player else "—"
	var key := "%s|%s|%s|%s|%s" % [preset_name, dith_str, cam_str, an_str, fl_str]
	if (not force) and key == _last_hud_key:
		return
	_last_hud_key = key
	lbl_mode.text = "Resolução: %s  •  %s  •  Câmera: %s" % [preset_name, dith_str, cam_str]
	lbl_status.text = "Pose: %s  •  Lanterna: %s  •  Esqueleto Mixamo: 24 ossos" % [an_str, fl_str]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1:
				_apply_resolution_preset(0)
			KEY_2:
				_apply_resolution_preset(1)
			KEY_3:
				_apply_resolution_preset(2)
			KEY_F:
				if player:
					player.toggle_flashlight()
			KEY_C:
				_closeup_cam = not _closeup_cam
			KEY_G:
				_dither_on = not _dither_on
				_apply_resolution_preset(_res_idx)
			KEY_Q:
				if player:
					player.set_aiming(not player.is_aiming)
			KEY_ESCAPE:
				get_tree().quit(0)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if player:
			player.set_aiming(event.pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and player:
		player.set_aiming(false)


func _compute_mouse_aim_world() -> Vector3:
	if not camera or not sub_viewport:
		return Vector3(1.5, 1.0, 1.5)
	var win_size := get_viewport_rect().size
	if win_size.x <= 1.0 or win_size.y <= 1.0:
		return Vector3(1.5, 1.0, 1.5)
	var mpos := get_viewport().get_mouse_position()
	var sub_pos := Vector2(
		(mpos.x / win_size.x) * float(sub_viewport.size.x),
		(mpos.y / win_size.y) * float(sub_viewport.size.y)
	)
	var ray_orig := camera.project_ray_origin(sub_pos)
	var ray_dir := camera.project_ray_normal(sub_pos)
	var plane := Plane(Vector3.UP, 0.95)
	var hit: Variant = plane.intersects_ray(ray_orig, ray_dir)
	if hit != null:
		return hit as Vector3
	return player.global_position + Vector3(2.0, 0.95, 2.0)


func _snap_camera_immediately() -> void:
	if not camera or not player:
		return
	var offset := Vector3(-2.3, 2.25, 2.65) if _closeup_cam else Vector3(-5.8, 6.7, 6.2)
	var look_y := 1.12 if _closeup_cam else 0.85
	_cam_pos_smooth = player.global_position + offset
	camera.position = _cam_pos_smooth
	camera.look_at(player.global_position + Vector3(0.0, look_y, 0.0), Vector3.UP)


func _physics_process(delta: float) -> void:
	if _capture_mode:
		_process_capture_sequence(delta)
		return
	if not player or not camera:
		return

	var aim_pt := _compute_mouse_aim_world()
	player.set_aim_target(aim_pt)
	player.step_movement(delta, camera.global_basis)

	# Camera elastica suave com leve look-ahead na direcao da mira
	var look_offset := (aim_pt - player.global_position)
	look_offset.y = 0.0
	if look_offset.length() > 3.5:
		look_offset = look_offset.normalized() * 3.5
	var ahead := look_offset * (0.10 if _closeup_cam else 0.18)

	var base_off := Vector3(-2.3, 2.25, 2.65) if _closeup_cam else Vector3(-5.8, 6.7, 6.2)
	var target_cam := player.global_position + base_off + ahead
	_cam_pos_smooth = _cam_pos_smooth.lerp(target_cam, clampf(6.5 * delta, 0.0, 1.0))
	camera.position = _cam_pos_smooth
	var focus_pt := player.global_position + Vector3(0.0, 1.12 if _closeup_cam else 0.85, 0.0) + ahead * 0.45
	camera.look_at(focus_pt, Vector3.UP)
	_refresh_hud_text()


func _process_capture_sequence(_delta: float) -> void:
	# Captura 3 screenshots reais renderizados pelo OpenGL3 (gl_compatibility) para auditoria visual!
	_capture_frame += 1
	var shots_dir := ProjectSettings.globalize_path("res://screenshots")
	DirAccess.make_dir_recursive_absolute(shots_dir)

	if _capture_stage == 0:
		# Cena 1: Visao 3/4 Isometrica Signalis (640x360 pixelado REAL + Dither ON + Idle natural)
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(1)
			player.position = Vector3(-0.9, 0.0, -0.3)
			player.set_aiming(false)
			player.current_anim_label = "Parada (Idle)"
			player.set_aim_target(Vector3(2.2, 0.85, 1.4))
			player.model_root.rotation.y = atan2(3.1, 1.7)
			player._apply_procedural_idle_pose()
			_snap_camera_immediately()
			_refresh_hud_text()
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			var img := get_viewport().get_texture().get_image()
			img.save_png(shots_dir.path_join("shot_1_signalis_640x360.png"))
			print("[capture] Saved shot_1_signalis_640x360.png")
			_capture_stage = 1
			_capture_frame = 0
	elif _capture_stage == 1:
		# Cena 2: Close-up 3/4 hero da protagonista mirando pistola + laser colinear + lanterna visivel na mao esquerda!
		if _capture_frame == 1:
			_closeup_cam = true
			_dither_on = true
			_apply_resolution_preset(1)
			player.set_aiming(true)
			player.current_anim_label = "Mira Tática"
			var aim_pt := player.global_position + Vector3(-2.6, 1.32, 2.0)
			player.set_aim_target(aim_pt)
			var look_v := aim_pt - player.global_position
			player.model_root.rotation.y = atan2(look_v.x, look_v.z)
			player._apply_procedural_idle_pose()
			# Camera 3/4 frontal: braco direito + pistola + laser limpos a esquerda; braco esquerdo + lanterna limpos a direita!
			camera.position = player.global_position + Vector3(-0.75, 1.92, 2.85)
			camera.look_at(player.global_position + Vector3(-0.08, 1.18, 0.08), Vector3.UP)
			_refresh_hud_text(true)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			var img := get_viewport().get_texture().get_image()
			img.save_png(shots_dir.path_join("shot_2_closeup_aim.png"))
			print("[capture] Saved shot_2_closeup_aim.png")
			_capture_stage = 2
			_capture_frame = 0
	elif _capture_stage == 2:
		# Cena 3: Visao PS1 Classico (480x270 pixelado REAL + Dither ON + andando)
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(0)
			player.set_aiming(false)
			player.current_anim_label = "Andando (Walking)"
			if player.anim_player and player._walk_anim_name != "":
				player.anim_player.play(player._walk_anim_name)
				player.anim_player.seek(0.45, true)
			player.set_aim_target(Vector3(2.4, 0.60, 1.6))
			player.model_root.rotation.y = atan2(2.6, 1.5)
			_snap_camera_immediately()
			_refresh_hud_text()
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			var img := get_viewport().get_texture().get_image()
			img.save_png(shots_dir.path_join("shot_3_ps1_480x270.png"))
			print("[capture] Saved shot_3_ps1_480x270.png")
			get_tree().quit(0)


func _run_headless_self_check() -> void:
	# Aplica pose de mira e valida geometria dos ossos (separacao entre bracos + encaixe de arma/lanterna!)
	player.set_aiming(true)
	player._apply_procedural_idle_pose()
	var diag := player.get_diagnostics()
	var arm_sep := 0.0
	var pistol_dist := 99.0
	var fl_dist := 99.0
	if player.skeleton:
		var sk := player.skeleton
		var l_hand := sk.find_bone("mixamorig_LeftHand")
		var r_hand := sk.find_bone("mixamorig_RightHand")
		var r_fore := sk.find_bone("mixamorig_RightForeArm")
		if l_hand >= 0 and r_fore >= 0:
			var lh_w := sk.to_global(sk.get_bone_global_pose(l_hand).origin)
			var rf_w := sk.to_global(sk.get_bone_global_pose(r_fore).origin)
			arm_sep = lh_w.distance_to(rf_w)
		if r_hand >= 0 and player.pistol_node:
			var rh_w := sk.to_global(sk.get_bone_global_pose(r_hand).origin)
			# Em modo headless _ready(), BoneAttachment3D atualiza no proximo frame; valida offset local em metros!
			var inv_s := player._compute_skeleton_inv_scale()
			pistol_dist = (player.pistol_node.position / maxf(inv_s, 0.001)).length()
			diag["rhand_aim_z"] = snappedf((rh_w - player.global_position).z, 0.01)
		if l_hand >= 0 and player.hand_flashlight_node:
			var inv_s2 := player._compute_skeleton_inv_scale()
			fl_dist = (player.hand_flashlight_node.position / maxf(inv_s2, 0.001)).length()
	diag["aim_arm_separation_m"] = snappedf(arm_sep, 0.01)
	diag["pistol_grip_offset_m"] = snappedf(pistol_dist, 0.01)
	diag["flashlight_grip_offset_m"] = snappedf(fl_dist, 0.01)

	print("=== PREVIEW 3D PS1 — SELF CHECK HEADLESS ===")
	print("  Diag:", JSON.stringify(diag))
	var ok := (
		bool(diag.get("has_model", false))
		and bool(diag.get("has_skeleton", false))
		and int(diag.get("bone_count", 0)) >= 20
		and bool(diag.get("bones_resolved", false))
		and bool(diag.get("has_anim_player", false))
		and bool(diag.get("has_flashlight", false))
		and bool(diag.get("has_pistol", false))
		and bool(diag.get("has_hand_flashlight", false))
		and String(diag.get("walk_anim", "")) != ""
		and arm_sep >= 0.25
		and pistol_dist <= 0.10
		and fl_dist <= 0.10
	)
	print("  RESULTADO:", "PASSOU" if ok else "FALHOU")
	get_tree().quit(0 if ok else 1)
