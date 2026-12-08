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
var zombie: ZombiePS1

var lbl_status: Label
var lbl_mode: Label
var _last_hud_key: String = ""
var _cam_pos_smooth: Vector3 = Vector3(-5.2, 6.2, 5.8)
var _cam_shake: float = 0.0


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

	# Protagonista 3D (.glb Mixamo com maos quad limpas no Blender 5.3 + animacoes completas)
	player = PlayerPS1.new()
	player.name = "PlayerPS1"
	player.position = Vector3(-0.9, 0.0, -0.3)
	player.shot_fired.connect(_on_player_shot_fired)
	sub_viewport.add_child(player)

	# Zumbi 3D (.glb Mixamo otimizado com animacao classica mancando e bracos estendidos para frente!)
	zombie = ZombiePS1.new()
	zombie.name = "ZombiePS1"
	zombie.position = Vector3(1.95, 0.0, -1.55)
	zombie.target_node = player
	sub_viewport.add_child(zombie)

	# Camera 3/4 Isometrica estilo Signalis / Crow Country
	camera = Camera3D.new()
	camera.name = "IsoCamera3D"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 34.0
	camera.near = 0.1
	camera.far = 45.0
	sub_viewport.add_child(camera)
	_snap_camera_immediately()


func _on_player_shot_fired(_hit_pos: Vector3, kick: float) -> void:
	_cam_shake = maxf(_cam_shake, kick)


func _setup_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "TacticalHUD"
	add_child(hud)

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

	# Barra discreta e responsiva de controles no rodape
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
	help.text = "WASD: Andar | Shift: Correr | Ctrl/C: Agachar | Botão Dir./Q: Mirar | Botão Esq.: Atirar | R: Recarregar | F: Lanterna | V: Câmera | T: Reset Zumbi | 1/2/3: Res. | G: Dither"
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
	_refresh_hud_text(true)


func _refresh_hud_text(force: bool = false) -> void:
	if not lbl_mode or not lbl_status:
		return
	var preset_name: String = RES_PRESETS[_res_idx]["name"]
	var cam_str := "Close-up Inspeção" if _closeup_cam else "3/4 Isométrica"
	var dith_str := "Dither PS1 ON" if _dither_on else "Limpo (OFF)"
	var fl_str := "Acesa" if (player and player.flashlight_on) else "Apagada"
	var an_str := player.current_anim_label if player else "—"
	var ammo_n := player.ammo if player else 12
	var z_str := "Abatido" if (zombie and zombie.is_dead) else ("HP %d/%d" % [zombie.hp, zombie.max_hp] if zombie else "—")
	var key := "%s|%s|%s|%s|%s|%d|%s" % [preset_name, dith_str, cam_str, an_str, fl_str, ammo_n, z_str]
	if (not force) and key == _last_hud_key:
		return
	_last_hud_key = key
	lbl_mode.text = "Resolução: %s  •  %s  •  Câmera: %s" % [preset_name, dith_str, cam_str]
	lbl_status.text = "Pose: %s  •  9mm: %d/12  •  Lanterna: %s  •  Zumbi: %s" % [an_str, ammo_n, fl_str, z_str]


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
			KEY_C, KEY_CTRL:
				if player:
					player.toggle_crouch()
			KEY_V:
				_closeup_cam = not _closeup_cam
			KEY_G:
				_dither_on = not _dither_on
				_apply_resolution_preset(_res_idx)
			KEY_Q:
				if player:
					player.set_aiming(not player.is_aiming)
			KEY_R:
				if player:
					player.start_reload()
			KEY_T:
				if zombie:
					zombie.reset_zombie()
			KEY_ESCAPE:
				get_tree().quit(0)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and player:
			player.set_aiming(event.pressed)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed and player:
			player.try_shoot()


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
	var offset := Vector3(-2.15, 2.00, 2.55) if _closeup_cam else Vector3(-5.8, 6.7, 6.2)
	var look_y := (0.85 if player.is_crouching else 1.15) if _closeup_cam else 0.85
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
	if zombie:
		zombie.step_zombie(delta)

	var look_offset := (aim_pt - player.global_position)
	look_offset.y = 0.0
	if look_offset.length() > 3.5:
		look_offset = look_offset.normalized() * 3.5
	var ahead := look_offset * (0.10 if _closeup_cam else 0.18)

	var base_off := Vector3(-2.15, 2.00, 2.55) if _closeup_cam else Vector3(-5.8, 6.7, 6.2)
	var target_cam := player.global_position + base_off + ahead
	_cam_pos_smooth = _cam_pos_smooth.lerp(target_cam, clampf(6.5 * delta, 0.0, 1.0))

	var shake_vec := Vector3.ZERO
	if _cam_shake > 0.001:
		shake_vec = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _cam_shake
		_cam_shake = move_toward(_cam_shake, 0.0, 0.55 * delta)

	camera.position = _cam_pos_smooth + shake_vec
	var focus_y := (0.85 if player.is_crouching else 1.15) if _closeup_cam else 0.85
	var focus_pt := player.global_position + Vector3(0.0, focus_y, 0.0) + ahead * 0.45
	camera.look_at(focus_pt, Vector3.UP)
	_refresh_hud_text()


func _process_capture_sequence(_delta: float) -> void:
	# Captura 5 screenshots reais renderizados pelo OpenGL3 (gl_compatibility) para auditoria visual!
	_capture_frame += 1
	var shots_dir := ProjectSettings.globalize_path("res://screenshots")
	DirAccess.make_dir_recursive_absolute(shots_dir)

	if _capture_stage == 0:
		# Cena 1: Visao 3/4 Signalis (protagonista em Idle_Female nativo do Blender + zumbi mancando!)
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(1)
			player.position = Vector3(-0.9, 0.0, -0.3)
			player.set_crouching(false)
			player.set_aiming(false)
			player.current_anim_label = "Parada (Feminina)"
			player.set_aim_target(Vector3(1.85, 0.85, -1.2))
			player.model_root.rotation.y = atan2(2.75, -0.9)
			player.play_pose_for_capture(player._idle_anim_name, 0.25, false, 0.0)
			if zombie:
				zombie.position = Vector3(1.75, 0.0, -1.25)
				var to_p := player.position - zombie.position
				zombie.model_root.rotation.y = atan2(to_p.x, to_p.z)
				if zombie.anim_player and zombie._walk_anim_name != "":
					zombie.anim_player.play(zombie._walk_anim_name)
					zombie.anim_player.seek(0.28, true)
					zombie.apply_zombie_shamble_pose(0.28 * TAU)
			_snap_camera_immediately()
			_refresh_hud_text(true)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_1_signalis_640x360.png"))
			print("[capture] Saved shot_1_signalis_640x360.png")
			_capture_stage = 1
			_capture_frame = 0
	elif _capture_stage == 1:
		# Cena 2: Close-up EXATO das maos quad Blender 5.3 em Aim_Idle (Harries: pistola + lanterna a frente!)
		if _capture_frame == 1:
			_closeup_cam = true
			_dither_on = true
			_apply_resolution_preset(1)
			player.set_crouching(false)
			player.set_aiming(true)
			player.current_anim_label = "Mira Tática"
			var aim_pt := player.global_position + Vector3(-2.6, 1.32, 2.0)
			player.set_aim_target(aim_pt)
			var look_v := aim_pt - player.global_position
			player.model_root.rotation.y = atan2(look_v.x, look_v.z)
			player.play_pose_for_capture(player._aim_idle_anim_name, 0.0, false, 0.0)
			camera.position = player.global_position + Vector3(-0.75, 1.88, 2.72)
			camera.look_at(player.global_position + Vector3(-0.08, 1.22, 0.08), Vector3.UP)
			_refresh_hud_text(true)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_2_closeup_aim.png"))
			print("[capture] Saved shot_2_closeup_aim.png")
			_capture_stage = 2
			_capture_frame = 0
	elif _capture_stage == 2:
		# Cena 3: Walk_Female nativo do Blender (sem cruzamento de pernas) em 480x270 PS1 Classico!
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(0)
			player.set_crouching(false)
			player.set_aiming(false)
			player.current_anim_label = "Andando (Feminino)"
			player.play_pose_for_capture(player._walk_anim_name, 0.35, false, 0.0)
			player.set_aim_target(Vector3(2.4, 0.60, 1.6))
			player.model_root.rotation.y = atan2(2.6, 1.5)
			_snap_camera_immediately()
			_refresh_hud_text(true)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_3_ps1_480x270.png"))
			print("[capture] Saved shot_3_ps1_480x270.png")
			_capture_stage = 3
			_capture_frame = 0
	elif _capture_stage == 3:
		# Cena 4: Close-up Crouch_Idle do Blender + Mira Tatica + Disparo real!
		if _capture_frame == 1:
			_closeup_cam = true
			_dither_on = true
			_apply_resolution_preset(1)
			player.set_crouching(true)
			player.set_aiming(true)
			player.current_anim_label = "Disparando Agachada!"
			var aim_pt := player.global_position + Vector3(-2.6, 0.95, 2.0)
			player.set_aim_target(aim_pt)
			var look_v := aim_pt - player.global_position
			player.model_root.rotation.y = atan2(look_v.x, look_v.z)
			player.play_pose_for_capture(player._crouch_idle_anim_name, 0.0, true, 0.0)
			camera.position = player.global_position + Vector3(-0.95, 1.55, 2.75)
			camera.look_at(player.global_position + Vector3(-0.08, 0.85, 0.08), Vector3.UP)
			_refresh_hud_text(true)
		if _capture_frame == 4:
			player.sync_equipment_rigs(1.0, true)
			player.try_shoot()
			player.current_anim_label = "Disparando Agachada!"
			player.play_pose_for_capture(player._crouch_idle_anim_name, 0.0, true, 0.85)
			_refresh_hud_text(true)
		if _capture_frame == 6:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 14:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_4_crouch_shoot.png"))
			print("[capture] Saved shot_4_crouch_shoot.png")
			_capture_stage = 4
			_capture_frame = 0
	elif _capture_stage == 4:
		# Cena 5: Close-up do ZUMBI mancando com bracos estendidos para frente iluminado pela lanterna!
		if _capture_frame == 1:
			_closeup_cam = true
			_dither_on = true
			_apply_resolution_preset(1)
			player.set_crouching(false)
			player.set_aiming(false)
			player.position = Vector3(-0.8, 0.0, 0.4)
			player.set_aim_target(Vector3(1.4, 1.15, -1.1))
			player.model_root.rotation.y = atan2(2.2, -1.5)
			player.play_pose_for_capture(player._idle_anim_name, 0.0, false, 0.0)
			if zombie:
				zombie.reset_zombie()
				zombie.position = Vector3(1.25, 0.0, -0.95)
				var to_p := player.position - zombie.position
				zombie.model_root.rotation.y = atan2(to_p.x, to_p.z)
				if zombie.anim_player and zombie._walk_anim_name != "":
					zombie.anim_player.play(zombie._walk_anim_name)
					zombie.anim_player.seek(0.28, true)
					zombie.apply_zombie_shamble_pose(0.28 * TAU)
				camera.position = zombie.global_position + Vector3(-1.85, 1.78, 2.35)
				camera.look_at(zombie.global_position + Vector3(0.0, 1.05, 0.0), Vector3.UP)
			player.current_anim_label = "Zumbi Mancando (Inspeção)"
			_refresh_hud_text(true)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_5_zombie_limp.png"))
			print("[capture] Saved shot_5_zombie_limp.png")
			get_tree().quit(0)


func _run_headless_self_check() -> void:
	# Valida maos Blender (GripR/L), 7 animacoes nativas, direcao de pistola & lanterna em Aim_Idle,
	# zero cruzamento de pernas em 12 frames (Walk_Female & Run_Female), agachamento, disparo, recarga e Zumbi!
	player.model_root.rotation.y = 0.0
	player.set_crouching(false)
	player.set_aiming(true)
	player.play_pose_for_capture(player._aim_idle_anim_name, 0.0, false, 0.0)

	var diag := player.get_diagnostics()
	var arm_sep := 0.0
	var pistol_dist := 99.0
	var fl_dist := 99.0
	var pistol_fwd_z := 0.0
	var fl_fwd_z := 0.0
	var crouch_drop_m := 0.0
	var shot_ok := false
	var walk_min_fsep := 99.0
	var run_min_fsep := 99.0

	if player.skeleton:
		var sk := player.skeleton
		var l_hand := sk.find_bone("mixamorig_LeftHand")
		var r_hand := sk.find_bone("mixamorig_RightHand")
		var hips := sk.find_bone("mixamorig_Hips")
		var l_foot := sk.find_bone("mixamorig_LeftFoot")
		var r_foot := sk.find_bone("mixamorig_RightFoot")
		var stand_hips_y := sk.to_global(sk.get_bone_global_pose(hips).origin).y if hips >= 0 else 0.97

		if l_hand >= 0 and r_hand >= 0:
			var lh_w := sk.to_global(sk.get_bone_global_pose(l_hand).origin)
			var rh_w := sk.to_global(sk.get_bone_global_pose(r_hand).origin)
			arm_sep = lh_w.distance_to(rh_w)

		if r_hand >= 0 and player.pistol_node:
			var inv_s := player._compute_skeleton_inv_scale()
			pistol_dist = (player.pistol_node.position / maxf(inv_s, 0.001)).length()
			# Calcula direcao real da pistola no mundo (com skeleton atualizado em Aim_Idle!)
			var rh_g := sk.global_transform * sk.get_bone_global_pose(r_hand)
			var p_basis_g := (rh_g.basis * player.pistol_node.basis).orthonormalized()
			pistol_fwd_z = p_basis_g.z.normalized().z
		if l_hand >= 0 and player.hand_flashlight_node:
			var inv_s2 := player._compute_skeleton_inv_scale()
			fl_dist = (player.hand_flashlight_node.position / maxf(inv_s2, 0.001)).length()
			var lh_g := sk.global_transform * sk.get_bone_global_pose(l_hand)
			var fl_basis_g := (lh_g.basis * player.hand_flashlight_node.basis).orthonormalized()
			fl_fwd_z = fl_basis_g.z.normalized().z

		# Testa disparo real + recarga
		var ammo_before := player.ammo
		shot_ok = player.try_shoot() and (player.ammo == ammo_before - 1) and (player._recoil_kick > 0.5)
		player.start_reload()
		var reload_started := player._reload_timer > 0.0
		player.step_movement(PlayerPS1.RELOAD_DURATION + 0.05, Basis.IDENTITY)
		diag["reload_ok"] = reload_started and (player.ammo == PlayerPS1.MAG_SIZE)

		# Testa separacao minima dos pes em 12 frames de Walk_Female e Run_Female (garante ZERO pernas cruzadas!)
		player.set_aiming(false)
		player.set_crouching(false)
		if player.anim_player and l_foot >= 0 and r_foot >= 0:
			for mode_info in [[player._walk_anim_name, false], [player._run_anim_name, true]]:
				var aname: String = mode_info[0]
				var is_run: bool = mode_info[1]
				player.anim_player.play(aname, 0.0)
				var alen := maxf(player.anim_player.get_animation(aname).length, 0.1)
				var msep := 99.0
				for i in range(12):
					var t := alen * float(i) / 12.0
					player.anim_player.seek(t, true)
					var lfx := sk.get_bone_global_pose(l_foot).origin.x * 0.01
					var rfx := sk.get_bone_global_pose(r_foot).origin.x * 0.01
					msep = minf(msep, lfx - rfx)
				if is_run:
					run_min_fsep = msep
				else:
					walk_min_fsep = msep

		# Testa agachamento nativo Crouch_Idle (quadril cai ~0.28m) + mira horizontal agachada!
		player.model_root.rotation.y = 0.0
		player.set_crouching(true)
		player.set_aiming(true)
		player.play_pose_for_capture(player._crouch_idle_anim_name, 0.0, true, 0.0)
		var crouch_hips_y := sk.to_global(sk.get_bone_global_pose(hips).origin).y if hips >= 0 else 0.97
		crouch_drop_m = stand_hips_y - crouch_hips_y
		var crouch_p_fwd := Vector3(0.0, 0.0, 1.0)
		if r_hand >= 0 and player.pistol_node:
			var rh_cg := sk.global_transform * sk.get_bone_global_pose(r_hand)
			crouch_p_fwd = (rh_cg.basis * player.pistol_node.basis).orthonormalized().z.normalized()
		diag["crouch_aim_pistol_z"] = snappedf(crouch_p_fwd.z, 0.02)
		diag["crouch_aim_pistol_y"] = snappedf(crouch_p_fwd.y, 0.02)

	# Testa Zumbi (24 ossos, bracos estendidos para frente, hit-react, abate em 4 tiros e reset!)
	var zdiag := zombie.get_diagnostics() if zombie else {}
	var z_hit_ok := false
	if zombie:
		var zhp_before := zombie.hp
		zombie.take_hit(Vector3(1, 0, 0))
		var first_hit_ok := (zombie.hp == zhp_before - 1) and (zombie._hit_stagger > 0.5)
		for _k in range(zombie.max_hp):
			zombie.take_hit(Vector3(1, 0, 0))
		var death_ok := zombie.is_dead and zombie.hp <= 0
		zombie.reset_zombie()
		z_hit_ok = first_hit_ok and death_ok and (not zombie.is_dead) and (zombie.hp == zombie.max_hp)

	var anim_count := (diag.get("animations", []) as Array).size()
	diag["anim_count"] = anim_count
	diag["aim_arm_separation_m"] = snappedf(arm_sep, 0.01)
	diag["pistol_grip_offset_m"] = snappedf(pistol_dist, 0.01)
	diag["flashlight_grip_offset_m"] = snappedf(fl_dist, 0.01)
	diag["aim_pistol_fwd_z"] = snappedf(pistol_fwd_z, 0.02)
	diag["aim_flashlight_fwd_z"] = snappedf(fl_fwd_z, 0.02)
	diag["walk_min_foot_sep_m"] = snappedf(walk_min_fsep, 0.01)
	diag["run_min_foot_sep_m"] = snappedf(run_min_fsep, 0.01)
	diag["crouch_hip_drop_m"] = snappedf(crouch_drop_m, 0.02)
	diag["shot_ok"] = shot_ok
	diag["zombie"] = zdiag
	diag["zombie_hit_ok"] = z_hit_ok

	print("=== PREVIEW 3D PS1 — SELF CHECK HEADLESS ===")
	print("  Diag:", JSON.stringify(diag))
	var ok := (
		bool(diag.get("has_model", false))
		and bool(diag.get("has_skeleton", false))
		and int(diag.get("bone_count", 0)) >= 20
		and bool(diag.get("has_grip_right_bs", false))
		and bool(diag.get("has_grip_left_bs", false))
		and bool(diag.get("bones_resolved", false))
		and bool(diag.get("has_anim_player", false))
		and anim_count >= 7
		and bool(diag.get("has_flashlight", false))
		and bool(diag.get("has_pistol", false))
		and bool(diag.get("has_muzzle_flash", false))
		and bool(diag.get("has_hand_flashlight", false))
		and String(diag.get("walk_anim", "")) != ""
		and pistol_dist <= 0.10
		and fl_dist <= 0.10
		and pistol_fwd_z >= 0.85
		and fl_fwd_z >= 0.85
		and walk_min_fsep >= 0.08
		and run_min_fsep >= 0.06
		and crouch_drop_m >= 0.25
		and shot_ok
		and bool(diag.get("reload_ok", false))
		and bool(zdiag.get("has_model", false))
		and int(zdiag.get("bone_count", 0)) >= 20
		and bool(zdiag.get("arms_forward", false))
		and z_hit_ok
	)
	print("  RESULTADO:", "PASSOU" if ok else "FALHOU")
	get_tree().quit(0 if ok else 1)
