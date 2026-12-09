extends Control

# Cena principal do Preview 3D PS1 / Project Zomboid + Maleta RE4 (Limiar 2 — Fase 0)
# - Exploracao estilo Project Zomboid: Miriam gira so com WASD e mantem a direcao deixada.
# - Mira em Cone Focavel: segurar Botao Dir. (ou Q) abre o cone que fecha ate foco critico (2x),
#   com tiro aleatorio dentro da area do cone + tracante visivel!
# - HUD + Maleta 6x4 estilo Resident Evil 4 (TAB ou I) ligada a municao 9mm e cura real!
# - Mortes esqueleticas reais no Blender 5.3: Zombie_Death (zumbi) e Death_Fall (Miriam apos 3 mordidas).

const RES_PRESETS := [
	{"name": "PS1 Clássico (480×270)", "size": Vector2i(480, 270)},
	{"name": "Signalis (640×360)",     "size": Vector2i(640, 360)},
	{"name": "Hi-Bit HD (960×540)",    "size": Vector2i(960, 540)},
]

var _res_idx: int = 1
var _dither_on: bool = true
var _closeup_cam: bool = false
var _capture_mode: bool = false
var _self_check_running: bool = false
var _capture_frame: int = 0
var _capture_stage: int = 0
var _aim_toggle_q: bool = false
var _rmb_held: bool = false

var viewport_display: TextureRect
var sub_viewport: SubViewport
var post_mat: ShaderMaterial
var camera: Camera3D
var warehouse: WarehouseBuilder3D
var player: PlayerPS1
var zombie: ZombiePS1
var aim_reticle: MeshInstance3D
var hud: AttacheHUD

var _cam_pos_smooth: Vector3 = Vector3(-5.2, 6.2, 5.8)
var _cam_ahead_smooth: Vector3 = Vector3.ZERO
var _cam_shake: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var user_args := OS.get_cmdline_user_args()
	_capture_mode = ("--capture-preview" in user_args)

	_setup_viewport_and_world()
	_setup_re4_hud()
	_apply_resolution_preset(_res_idx)

	if DisplayServer.get_name() == "headless":
		_self_check_running = true
		call_deferred("_run_headless_self_check")
		return


func _setup_viewport_and_world() -> void:
	sub_viewport = SubViewport.new()
	sub_viewport.name = "World3DViewport"
	sub_viewport.size = RES_PRESETS[_res_idx]["size"]
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub_viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(sub_viewport)

	viewport_display = TextureRect.new()
	viewport_display.name = "PS1ViewportDisplay"
	viewport_display.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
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

	warehouse = WarehouseBuilder3D.new()
	warehouse.name = "Warehouse3D"
	sub_viewport.add_child(warehouse)

	player = PlayerPS1.new()
	player.name = "PlayerPS1"
	player.position = Vector3(-0.9, 0.0, -0.3)
	player.shot_fired.connect(_on_player_shot_fired)
	player.bite_received.connect(_on_player_bite_received)
	player.weapon_changed.connect(_on_player_weapon_changed)
	sub_viewport.add_child(player)
	player.set_facing_yaw(atan2(2.75, -0.9))

	zombie = ZombiePS1.new()
	zombie.name = "ZombiePS1"
	zombie.position = Vector3(2.25, 0.0, -1.55)
	zombie.target_node = player
	sub_viewport.add_child(zombie)

	aim_reticle = MeshInstance3D.new()
	aim_reticle.name = "ZomboidAimReticle"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.14
	torus.outer_radius = 0.19
	torus.rings = 16
	torus.ring_segments = 6
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.68, 0.22, 0.85)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.56, 0.18)
	rmat.emission_energy_multiplier = 3.2
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_reticle.mesh = torus
	aim_reticle.material_override = rmat
	aim_reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_reticle.visible = false
	sub_viewport.add_child(aim_reticle)

	camera = Camera3D.new()
	camera.name = "IsoCamera3D"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 34.0
	camera.near = 0.1
	camera.far = 45.0
	sub_viewport.add_child(camera)
	_snap_camera_immediately()


func _setup_re4_hud() -> void:
	hud = AttacheHUD.new()
	hud.name = "RE4AttacheHUD"
	hud.item_used.connect(_on_attache_item_used)
	hud.weapon_equipped.connect(_on_attache_weapon_equipped)
	hud.case_toggled.connect(_on_attache_case_toggled)
	hud.play_ui_click.connect(_on_ui_click)
	add_child(hud)
	if player:
		player.reserve_ammo_provider = Callable(hud, "consume_reserve_ammo")


func _on_attache_weapon_equipped(weapon_id: String) -> void:
	if player and player.equip_weapon(weapon_id):
		var wdata := player.get_current_weapon_data()
		hud.show_notice("Equipada: %s (%s)" % [String(wdata["name"]), String(wdata["caliber"])], 2.0, true)
		_sync_hud_now(0.0)


func _on_player_weapon_changed(weapon_id: String, weapon_name: String) -> void:
	if hud:
		hud.set_equipped_weapon_visual(weapon_id)
		hud.show_notice("Arma ativa: %s" % weapon_name, 1.8, true)
		_sync_hud_now(0.0)


func _on_ui_click(pitch: float) -> void:
	if player and player._sfx_click:
		player._play_sfx(player._sfx_click, pitch, pitch + 0.04, -2.0)


func _on_attache_item_used(_item_id: String, heal_amount: int) -> void:
	if player and player.heal_hp(heal_amount):
		hud.show_notice("Miriam curada! Saúde: %s" % player.get_health_state_label(), 2.2, true)
		_sync_hud_now(0.0)


func _on_attache_case_toggled(opened: bool) -> void:
	if opened and player:
		_rmb_held = false
		_aim_toggle_q = false
		player.set_aiming(false)


func _on_player_shot_fired(_hit_pos: Vector3, kick: float, was_crit: bool) -> void:
	_cam_shake = maxf(_cam_shake, kick)
	if was_crit and hud:
		hud.show_notice("DISPARO FOCADO CRÍTICO (2×)!", 1.4, true)


func _on_player_bite_received(bites: int, hp_left: int, is_fatal: bool) -> void:
	_cam_shake = maxf(_cam_shake, 0.22 if is_fatal else 0.15)
	if hud:
		hud.trigger_damage_flash(0.58 if is_fatal else 0.42)
		if is_fatal:
			_aim_toggle_q = false
			_rmb_held = false
			hud.close_case()
			hud.set_death_banner_visible(true)
		else:
			hud.show_notice("Miriam foi mordida (%d/3)! Restam %d/3 — use [TAB] para curar!" % [bites, hp_left], 2.8, true)
		_sync_hud_now(0.0)


func _apply_resolution_preset(idx: int) -> void:
	_res_idx = clampi(idx, 0, RES_PRESETS.size() - 1)
	var sz: Vector2i = RES_PRESETS[_res_idx]["size"]
	if sub_viewport:
		sub_viewport.size = sz
	if post_mat:
		post_mat.set_shader_parameter("virtual_resolution", Vector2(sz.x, sz.y))
		post_mat.set_shader_parameter("enable_dither", _dither_on)
	_sync_hud_now(0.0)


func _sync_hud_now(delta: float) -> void:
	if not hud or not player:
		return
	var preset_name: String = RES_PRESETS[_res_idx]["name"]
	var cam_str := "Close-up" if _closeup_cam else "3/4 Zomboid"
	var dith_str := "Dither ON" if _dither_on else "Limpo"
	var mode_s := "%s • %s • %s" % [preset_name, dith_str, cam_str]
	var wdata := player.get_current_weapon_data()
	hud.sync_hud_state(
		delta,
		mode_s,
		player.current_anim_label,
		player.hp,
		PlayerPS1.MAX_HP,
		player.is_dead,
		player.current_weapon_id,
		String(wdata.get("name", "Glock 19")),
		String(wdata.get("caliber", "9mm")),
		String(wdata.get("ammo_prefix", "ammo_9mm")),
		player.ammo,
		player.get_current_mag_size(),
		player.aim_focus,
		player.is_aiming,
		zombie.hp if zombie else 0,
		zombie.max_hp if zombie else 4,
		zombie.is_dead if zombie else false,
		zombie.ragdoll_active if zombie else false
	)


func _reset_encounter() -> void:
	_aim_toggle_q = false
	_rmb_held = false
	if hud:
		hud.close_case()
		hud.set_death_banner_visible(false)
		hud.reset_case_defaults()
		hud.reset_visual_feedback()
	if player:
		player.reset_player()
		player.set_facing_yaw(atan2(2.75, -0.9))
	if zombie:
		zombie.reset_zombie()
	_snap_camera_immediately()
	_sync_hud_now(0.0)


func _input(event: InputEvent) -> void:
	if _capture_mode:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		# Atalhos da Maleta RE4 (TAB / I abrem/fecham; R gira item quando aberta; ESC cancela/fecha!)
		if event.physical_keycode == KEY_TAB or event.physical_keycode == KEY_I:
			if hud:
				hud.toggle_case()
			get_viewport().set_input_as_handled()
			return
		if hud and hud.is_open:
			if event.physical_keycode == KEY_R:
				hud.rotate_active_item()
				get_viewport().set_input_as_handled()
				return
			if event.physical_keycode == KEY_ESCAPE:
				hud.handle_escape_in_case()
				get_viewport().set_input_as_handled()
				return
			return

		match event.physical_keycode:
			KEY_1:
				if player and not player.is_dead:
					player.equip_weapon("glock")
			KEY_2:
				if player and not player.is_dead:
					player.equip_weapon("rifle")
			KEY_3:
				if player and not player.is_dead:
					player.equip_weapon("shotgun")
			KEY_F1:
				_apply_resolution_preset(0)
			KEY_F2:
				_apply_resolution_preset(1)
			KEY_F3:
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
				if player and not player.is_dead:
					_aim_toggle_q = not _aim_toggle_q
					player.set_aiming(_rmb_held or _aim_toggle_q)
			KEY_SPACE:
				if player and not player.is_dead:
					if player.is_aiming:
						player.try_shoot()
					elif hud:
						hud.show_notice("Segure Botão Direito (ou aperte Q) para focar o cone e atirar!", 1.8)
			KEY_R:
				if player:
					if not player.start_reload() and player.ammo < player.get_current_mag_size() and hud:
						var cal := String(player.get_current_weapon_data().get("caliber", "9mm"))
						hud.show_notice("Sem munição %s na Maleta [TAB]!" % cal, 2.0)
			KEY_B:
				if zombie and player and not player.is_dead:
					if zombie.is_dead:
						zombie.reset_zombie()
					var fwd := (player.model_root.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
					zombie.global_position = player.global_position + fwd * 0.85
					zombie._bite_cooldown = 0.0
					player._bite_invuln_timer = 0.0
					zombie.trigger_bite_now()
			KEY_T, KEY_ENTER, KEY_KP_ENTER:
				_reset_encounter()
			KEY_ESCAPE:
				get_tree().quit(0)
	elif event is InputEventMouseButton:
		# Se a maleta RE4 esta aberta, nunca deixa o clique disparar arma no fundo!
		if hud and hud.is_open:
			return
		# Ignora cliques sobre o dock RE4 (botoes 1/2/3 e [TAB] MALETA)
		if hud and hud.re4_dock and hud.re4_dock.get_global_rect().has_point(event.position):
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and player:
			_rmb_held = event.pressed
			if event.pressed:
				_aim_toggle_q = false
			player.set_aiming(_rmb_held or _aim_toggle_q)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed and player:
			if player.is_dead:
				_reset_encounter()
			elif player.is_aiming:
				player.try_shoot()
			elif hud:
				hud.show_notice("Segure Botão Direito (ou Q) para abrir o cone de mira e clique Esquerdo para atirar!", 2.2)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and player:
		_rmb_held = false
		_aim_toggle_q = false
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
	var look_y := (0.78 if player.is_crouching else 1.15) if _closeup_cam else 0.85
	_cam_pos_smooth = player.global_position + offset
	_cam_ahead_smooth = Vector3.ZERO
	camera.position = _cam_pos_smooth
	camera.look_at(player.global_position + Vector3(0.0, look_y, 0.0), Vector3.UP)


func _physics_process(delta: float) -> void:
	if _self_check_running:
		if zombie and zombie.ragdoll_active:
			zombie.step_zombie(delta)
		return
	if _capture_mode:
		_process_capture_sequence(delta)
		return
	if not player or not camera:
		return

	# Pausa combate e movimentacao enquanto organiza a Maleta RE4!
	if hud and hud.is_open:
		_sync_hud_now(delta)
		return

	var aim_pt := _compute_mouse_aim_world()
	player.set_aim_target(aim_pt)
	player.step_movement(delta, camera.global_basis)
	if zombie:
		zombie.step_zombie(delta)

	if aim_reticle:
		aim_reticle.visible = player.is_aiming and not player.is_dead
		if aim_reticle.visible:
			aim_reticle.global_position = Vector3(aim_pt.x, 0.04, aim_pt.z)
			var rsc := lerpf(1.45, 0.65, player.aim_focus)
			aim_reticle.scale = Vector3(rsc, 1.0, rsc)

	var desired_ahead := Vector3.ZERO
	if player.is_aiming and not player.is_dead:
		var look_offset := aim_pt - player.global_position
		look_offset.y = 0.0
		if look_offset.length() > 4.2:
			look_offset = look_offset.normalized() * 4.2
		desired_ahead = look_offset * (0.12 if _closeup_cam else 0.24)
	_cam_ahead_smooth = _cam_ahead_smooth.lerp(desired_ahead, clampf(5.5 * delta, 0.0, 1.0))

	var base_off := Vector3(-2.15, 2.00, 2.55) if _closeup_cam else Vector3(-5.8, 6.7, 6.2)
	var target_cam := player.global_position + base_off + _cam_ahead_smooth
	_cam_pos_smooth = _cam_pos_smooth.lerp(target_cam, clampf(6.5 * delta, 0.0, 1.0))

	var shake_vec := Vector3.ZERO
	if _cam_shake > 0.001:
		shake_vec = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _cam_shake
		_cam_shake = move_toward(_cam_shake, 0.0, 0.65 * delta)

	camera.position = _cam_pos_smooth + shake_vec
	var focus_y := (0.78 if player.is_crouching else 1.15) if _closeup_cam else 0.85
	var focus_pt := player.global_position + Vector3(0.0, focus_y, 0.0) + _cam_ahead_smooth * 0.55
	camera.look_at(focus_pt, Vector3.UP)
	_sync_hud_now(delta)


func _process_capture_sequence(_delta: float) -> void:
	# Captura 8 screenshots reais OpenGL3 para auditoria completa:
	# 1: 3/4 + HUD RE4 | 2: Close-up Harries + Cone Focavel | 3: Walk PS1 480x270 | 4: Crouch + Cone/Disparo
	# 5: Zumbi mancando | 6: Zumbi mordendo Miriam | 7: Mortes REAIS (Zumbi + Miriam deitados!) | 8: Maleta RE4 6x4 aberta!
	_capture_frame += 1
	var shots_dir := ProjectSettings.globalize_path("res://screenshots")
	DirAccess.make_dir_recursive_absolute(shots_dir)

	if _capture_stage == 0:
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(1)
			_reset_encounter()
			player.position = Vector3(-0.9, 0.0, -0.3)
			player.set_facing_yaw(atan2(2.75, -0.9))
			player.set_aim_target(Vector3(1.85, 0.85, -1.2))
			player.play_pose_for_capture(player._idle_anim_name, 0.25, false, 0.0)
			if zombie:
				zombie.position = Vector3(1.75, 0.0, -1.25)
				var to_p := player.position - zombie.position
				zombie.model_root.rotation.y = atan2(to_p.x, to_p.z)
				if zombie.anim_player and zombie._walk_anim_name != "":
					zombie.anim_player.play(zombie._walk_anim_name)
					zombie.anim_player.seek(0.28, true)
					zombie.apply_zombie_shamble_pose(0.28 * TAU, 0.0)
			_snap_camera_immediately()
			_sync_hud_now(0.0)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_1_signalis_640x360.png"))
			print("[capture] Saved shot_1_signalis_640x360.png")
			_capture_stage = 1
			_capture_frame = 0
	elif _capture_stage == 1:
		# Cena 2: Cone de mira focavel em 3/4 + postura Harries duas maos!
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(1)
			player.set_crouching(false)
			player.set_aiming(true)
			player.aim_focus = 0.42
			player.current_anim_label = "Focando Mira..."
			var aim_pt := player.global_position + Vector3(3.2, 0.95, -1.6)
			player.set_aim_target(aim_pt)
			var look_v := aim_pt - player.global_position
			player.set_facing_yaw(atan2(look_v.x, look_v.z))
			player.play_pose_for_capture(player._aim_idle_anim_name, 0.0, false, 0.0)
			camera.position = player.global_position + Vector3(-2.6, 3.6, 3.4)
			camera.look_at(player.global_position + Vector3(1.1, 0.65, -0.5), Vector3.UP)
			_sync_hud_now(0.0)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_2_closeup_aim.png"))
			print("[capture] Saved shot_2_closeup_aim.png")
			_capture_stage = 2
			_capture_frame = 0
	elif _capture_stage == 2:
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(0)
			player.set_crouching(false)
			player.set_aiming(false)
			player.current_anim_label = "Andando (Feminino)"
			player.play_pose_for_capture(player._walk_anim_name, 0.35, false, 0.0)
			player.set_facing_yaw(atan2(2.6, 1.5))
			_snap_camera_immediately()
			_sync_hud_now(0.0)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_3_ps1_480x270.png"))
			print("[capture] Saved shot_3_ps1_480x270.png")
			_capture_stage = 3
			_capture_frame = 0
	elif _capture_stage == 3:
		# Cena 4: RIFLE M4 (Meshy 3D) agachada atirando com foco critico!
		if _capture_frame == 1:
			_closeup_cam = true
			_dither_on = true
			_apply_resolution_preset(1)
			player.equip_weapon("rifle", false)
			player.set_crouching(true)
			player.set_aiming(true)
			player.aim_focus = 0.96
			player.current_anim_label = "Rifle M4 — FOCO CRÍTICO!"
			var aim_pt := player.global_position + Vector3(-2.6, 0.90, 2.0)
			player.set_aim_target(aim_pt)
			var look_v := aim_pt - player.global_position
			player.set_facing_yaw(atan2(look_v.x, look_v.z))
			player.play_pose_for_capture(player._crouch_idle_anim_name, 0.0, true, 0.0)
			camera.position = player.global_position + Vector3(-0.92, 1.48, 2.65)
			camera.look_at(player.global_position + Vector3(-0.08, 0.78, 0.08), Vector3.UP)
			if hud:
				hud.reset_visual_feedback()
			_sync_hud_now(0.0)
		if _capture_frame == 4:
			player.sync_equipment_rigs(1.0, true)
			player.try_shoot()
			player.aim_focus = 0.95
			player.current_anim_label = "Rifle M4 — Disparo Crítico!"
			player.play_pose_for_capture(player._crouch_idle_anim_name, 0.0, true, 0.85)
			_sync_hud_now(0.0)
		if _capture_frame == 6:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 14:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_4_crouch_shoot.png"))
			print("[capture] Saved shot_4_crouch_shoot.png")
			_capture_stage = 4
			_capture_frame = 0
	elif _capture_stage == 4:
		# Cena 5: ESCOPETA DE CANO DUPLO (Meshy 3D) mirando e disparando 5 balins contra o Zumbi mancando!
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(1)
			player.clear_all_fx()
			player.equip_weapon("shotgun", false)
			player.set_crouching(false)
			player.set_aiming(true)
			player.aim_focus = 0.72
			player.position = Vector3(-0.85, 0.0, 0.45)
			if zombie:
				zombie.reset_zombie()
				zombie.position = Vector3(1.15, 0.0, -0.85)
				var to_p := player.position - zombie.position
				zombie.model_root.rotation.y = atan2(to_p.x, to_p.z)
				if zombie.anim_player and zombie._walk_anim_name != "":
					zombie.anim_player.play(zombie._walk_anim_name)
					zombie.anim_player.seek(0.28, true)
					zombie.apply_zombie_shamble_pose(0.28 * TAU, 0.0)
			var aim_z := zombie.global_position + Vector3(0.0, 1.0, 0.0) if zombie else Vector3(1.15, 1.0, -0.85)
			player.set_aim_target(aim_z)
			var lv := aim_z - player.global_position
			player.set_facing_yaw(atan2(lv.x, lv.z))
			player.play_pose_for_capture(player._aim_idle_anim_name, 0.0, false, 0.0)
			camera.position = Vector3(-2.35, 2.55, 2.95)
			camera.look_at(Vector3(0.15, 0.92, -0.20), Vector3.UP)
			player.current_anim_label = "Escopeta Cano Duplo (12ga)"
			if hud:
				hud.reset_visual_feedback()
				hud.show_notice("Escopeta Cano Duplo (Meshy 3D) — 5 balins + impulso ragdoll!", 4.0, true)
			_sync_hud_now(0.0)
		if _capture_frame == 4:
			player.sync_equipment_rigs(1.0, true)
			player.try_shoot()
			player.play_pose_for_capture(player._aim_idle_anim_name, 0.0, true, 0.75)
			if zombie:
				zombie.reset_zombie()
				zombie.position = Vector3(1.15, 0.0, -0.85)
				var to_p2 := player.position - zombie.position
				zombie.model_root.rotation.y = atan2(to_p2.x, to_p2.z)
				if zombie.anim_player and zombie._walk_anim_name != "":
					zombie.anim_player.play(zombie._walk_anim_name)
					zombie.anim_player.seek(0.28, true)
					zombie.apply_zombie_shamble_pose(0.28 * TAU, 0.0)
			_sync_hud_now(0.0)
		if _capture_frame == 6:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 14:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_5_zombie_limp.png"))
			print("[capture] Saved shot_5_zombie_limp.png")
			_capture_stage = 5
			_capture_frame = 0
	elif _capture_stage == 5:
		# Cena 6: Zumbi mordendo Miriam + Retrato de vida FERIDA (2/3) com sangue no rosto!
		if _capture_frame == 1:
			_closeup_cam = true
			_dither_on = true
			_apply_resolution_preset(1)
			player.reset_player()
			player.position = Vector3(-0.2, 0.0, 0.1)
			if zombie:
				zombie.reset_zombie()
				zombie.position = Vector3(0.55, 0.0, -0.35)
				var to_p := player.position - zombie.position
				zombie.model_root.rotation.y = atan2(to_p.x, to_p.z)
				if zombie.anim_player and zombie._walk_anim_name != "":
					zombie.anim_player.play(zombie._walk_anim_name)
					zombie.anim_player.seek(0.25, true)
					zombie.apply_zombie_shamble_pose(0.25 * TAU, 0.95)
			player.receive_zombie_bite(zombie.global_position if zombie else Vector3(0.6, 0.0, -0.3), true)
			player.play_pose_for_capture(player._hit_bite_anim_name, 0.15, false, 0.0)
			camera.position = player.global_position + Vector3(-1.35, 1.65, 2.35)
			camera.look_at(player.global_position + Vector3(0.28, 1.05, -0.15), Vector3.UP)
			_sync_hud_now(0.0)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_6_zombie_bite.png"))
			print("[capture] Saved shot_6_zombie_bite.png")
			_capture_stage = 6
			_capture_frame = 0
	elif _capture_stage == 6:
		# Cena 7: RAGDOLL FISICO REAL DO ZUMBI (80 frames reais de fisica!) + Miriam Death_Fall + Retrato MORTA!
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(1)
			player.reset_player()
			player.position = Vector3(-0.75, 0.0, 0.25)
			player.set_facing_yaw(0.4)
			player.play_death_pose_for_capture(1.40)
			if zombie:
				zombie.reset_zombie()
				zombie.position = Vector3(0.45, 0.0, -0.35)
				zombie.model_root.rotation.y = -1.75
				if zombie.anim_player and zombie._walk_anim_name != "":
					zombie.anim_player.play(zombie._walk_anim_name, 0.0)
					zombie.anim_player.seek(0.28, true)
					zombie.apply_zombie_shamble_pose(0.28 * TAU, 0.0)
			if hud:
				hud.reset_visual_feedback()
				hud.set_death_banner_visible(false)
				hud.show_notice("Ragdoll físico real no Zumbi (11 corpos + 10 juntas) + Morte da Miriam!", 6.0, true)
			camera.position = Vector3(-2.35, 3.15, 3.25)
			camera.look_at(Vector3(0.25, 0.18, -0.20), Vector3.UP)
			_sync_hud_now(0.0)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
			if zombie:
				zombie.trigger_ragdoll_for_capture(Vector3(0.75, 0.0, -0.35), 1.35)
		if _capture_frame > 3 and zombie:
			zombie.step_zombie(1.0 / 60.0)
			_sync_hud_now(1.0 / 60.0)
		if _capture_frame >= 95:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_7_deaths_floor.png"))
			print("[capture] Saved shot_7_deaths_floor.png")
			_capture_stage = 7
			_capture_frame = 0
	elif _capture_stage == 7:
		# Cena 8: Maleta Tatica RE4 8x5 ABERTA com os 11 icones ilustrados + Retrato CRITICA (1/3) ensanguentado!
		if _capture_frame == 1:
			_reset_encounter()
			player.hp = 1
			player.bites_taken = 2
			_sync_hud_now(0.0)
			if hud:
				hud.reset_visual_feedback()
				hud.open_case()
				if hud.case_shell:
					hud.case_shell.scale = Vector2.ONE
					hud.case_shell.modulate.a = 1.0
				hud.selected_id = "shotgun"
				hud._refresh_inspector()
				hud.show_notice("Maleta RE4 8×5 com 11 ícones ilustrados — clique em EQUIPAR ARMA ou USAR cura!", 5.0, true)
			_sync_hud_now(0.0)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_8_re4_attache_case.png"))
			print("[capture] Saved shot_8_re4_attache_case.png")
			get_tree().quit(0)


func _run_headless_self_check() -> void:
	player.set_facing_yaw(0.0)
	player.set_crouching(false)
	player.set_aiming(true)
	player.play_pose_for_capture(player._aim_idle_anim_name, 0.0, false, 0.0)

	var diag := player.get_diagnostics()
	var arm_sep := 0.0
	var harries_fl_pistol_dist := 99.0
	var pistol_dist := 99.0
	var fl_dist := 99.0
	var pistol_fwd_z := 0.0
	var fl_fwd_z := 0.0
	var crouch_drop_m := 0.0
	var mouse_shoot_ok := false
	var aim_cone_ok := false
	var weapon_switch_ok := false
	var zomboid_facing_ok := false
	var miriam_death_floor_ok := false
	var zombie_ragdoll_ok := false
	var bite_3x_ok := false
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
			var rh_g := sk.global_transform * sk.get_bone_global_pose(r_hand)
			pistol_fwd_z = (rh_g.basis * player.pistol_node.basis).orthonormalized().z.normalized().z
		if l_hand >= 0 and player.hand_flashlight_node:
			var inv_s2 := player._compute_skeleton_inv_scale()
			fl_dist = (player.hand_flashlight_node.position / maxf(inv_s2, 0.001)).length()
			var lh_g := sk.global_transform * sk.get_bone_global_pose(l_hand)
			fl_fwd_z = (lh_g.basis * player.hand_flashlight_node.basis).orthonormalized().z.normalized().z
		if r_hand >= 0 and l_hand >= 0 and player.pistol_node and player.hand_flashlight_node:
			var rh_g2 := sk.global_transform * sk.get_bone_global_pose(r_hand)
			var lh_g2 := sk.global_transform * sk.get_bone_global_pose(l_hand)
			harries_fl_pistol_dist = (rh_g2 * player.pistol_node.transform).origin.distance_to((lh_g2 * player.hand_flashlight_node.transform).origin)

		# 1. Testa CONE DE MIRA FOCAVEL + DISPARO Glock + Troca das 3 armas do Meshy!
		player.set_aiming(false)
		var ev_rmb := InputEventMouseButton.new()
		ev_rmb.button_index = MOUSE_BUTTON_RIGHT
		ev_rmb.pressed = true
		_input(ev_rmb)
		var spread_open := player.get_aim_half_angle_deg()
		for _f in range(24):
			player.step_movement(0.06, Basis.IDENTITY)
		var spread_focused := player.get_aim_half_angle_deg()
		var ammo_before := player.ammo
		var ev_lmb := InputEventMouseButton.new()
		ev_lmb.button_index = MOUSE_BUTTON_LEFT
		ev_lmb.pressed = true
		_input(ev_lmb)
		mouse_shoot_ok = player.is_aiming and (player.ammo == ammo_before - 1) and (player._recoil_kick > 0.5)
		var spread_after_shot := player.get_aim_half_angle_deg()
		aim_cone_ok = (spread_open > 15.0) and (spread_focused <= 4.0) and (spread_after_shot > spread_focused + 5.0) and (absf(player.last_shot_offset_deg) <= spread_focused + 0.1)

		# 2. Testa recarga real da Glock consumindo caixa 9mm da Maleta RE4!
		var reserve_before := hud.get_reserve_ammo("ammo_9mm") if hud else 0
		var reload_started := player.start_reload()
		player.step_movement(1.1, Basis.IDENTITY)
		diag["reload_ok"] = reload_started and (player.ammo == 12) and ((hud.get_reserve_ammo("ammo_9mm") if hud else 0) == reserve_before - 1)

		# 2b. Testa troca entre as 3 armas 3D do Meshy (Glock -> Rifle -> Escopeta -> Glock) + tiro de cada uma!
		var sw_rifle := player.equip_weapon("rifle", false) and player.current_weapon_id == "rifle" and player.get_current_mag_size() == 20 and player.try_shoot() and player.ammo == 19
		var sw_shotgun := player.equip_weapon("shotgun", false) and player.current_weapon_id == "shotgun" and player.get_current_mag_size() == 2 and player.try_shoot() and player.ammo == 1
		var sw_glock := player.equip_weapon("glock", false) and player.current_weapon_id == "glock" and player.get_current_mag_size() == 12
		weapon_switch_ok = (int(diag.get("weapons_loaded", 0)) == 3) and sw_rifle and sw_shotgun and sw_glock

		# 3. Testa Project Zomboid facing
		var ev_rmb_up := InputEventMouseButton.new()
		ev_rmb_up.button_index = MOUSE_BUTTON_RIGHT
		ev_rmb_up.pressed = false
		_input(ev_rmb_up)
		player.set_facing_yaw(0.75)
		var yaw_before := player.model_root.rotation.y
		player.set_aim_target(player.global_position + Vector3(-5.0, 1.0, -5.0))
		player.step_movement(0.25, Basis.IDENTITY)
		zomboid_facing_ok = (not player.is_aiming) and absf(player.model_root.rotation.y - yaw_before) < 0.01

		# 4. Walk/Run zero cruzamento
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

		# 5. Agachamento natural + mira agachada nivelada
		player.set_facing_yaw(0.0)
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

		# 6. Testa 3 mordidas + ANIMACAO REAL DE MORTE DA MIRIAM (head_y <= 0.45m!)
		player.reset_player()
		var b1 := player.receive_zombie_bite(Vector3(1.0, 0.0, 0.0), true) and player.hp == 2 and (not player.is_dead)
		var b2 := player.receive_zombie_bite(Vector3(1.0, 0.0, 0.0), true) and player.hp == 1 and (not player.is_dead)
		var b3 := player.receive_zombie_bite(Vector3(1.0, 0.0, 0.0), true) and player.hp == 0 and player.is_dead
		var dead_blocks_shoot := not player.try_shoot()
		for _d in range(40):
			player.step_movement(0.06, Basis.IDENTITY)
		var miriam_dead_head_y := player.get_head_world_y()
		miriam_death_floor_ok = miriam_dead_head_y <= 0.45
		diag["miriam_dead_head_y"] = snappedf(miriam_dead_head_y, 0.02)
		_reset_encounter()
		var banner_hidden := (hud == null) or (not hud.death_banner.visible)
		bite_3x_ok = b1 and b2 and b3 and dead_blocks_shoot and miriam_death_floor_ok and (player.hp == PlayerPS1.MAX_HP) and (player.ammo == 12) and (not player.is_dead) and banner_hidden

	# 7. Testa Zumbi + RAGDOLL FISICO REAL (simula 75 frames reais de GodotPhysics3D em piso aberto!)
	var zdiag := zombie.get_diagnostics() if zombie else {}
	var z_hit_ok := false
	if zombie:
		zombie.position = Vector3(0.2, 0.0, -0.2)
		var zhp_before := zombie.hp
		zombie.take_hit(Vector3(1, 0, 0), 1, false, 1.0)
		var first_hit_ok := (zombie.hp == zhp_before - 1) and (zombie._hit_stagger > 0.5)
		zombie.take_hit(Vector3(0.8, 0, -0.2), zombie.max_hp + 1, true, 1.5)
		var death_ok := zombie.is_dead and zombie.hp <= 0 and zombie.ragdoll_active and zombie._ragdoll_parts.size() == 11
		for _pf in range(75):
			await get_tree().physics_frame
		var zd_post := zombie.get_diagnostics()
		var zd_head_y := float(zd_post.get("head_y", 9.0))
		zombie_ragdoll_ok = death_ok and (zd_head_y >= 0.02) and (zd_head_y <= 0.58)
		diag["zombie_dead_head_y"] = snappedf(zd_head_y, 0.02)
		diag["zombie_ragdoll_bodies"] = int(zd_post.get("ragdoll_body_count", 0))
		zombie.reset_zombie()
		z_hit_ok = first_hit_ok and zombie_ragdoll_ok and (not zombie.is_dead) and (not zombie.ragdoll_active) and (zombie.hp == zombie.max_hp)

	# 8. Testa Maleta RE4 8x5 + 4 Retratos + 11 Icones + Cura Real!
	var inv_check := hud.run_inventory_self_check() if hud else {"all_ok": false}
	var heal_via_case_ok := false
	if hud:
		player.receive_zombie_bite(Vector3(1, 0, 0), true)
		var hp_after_bite := player.hp
		_sync_hud_now(0.0)
		var used_herb := hud.use_item_by_id("green_herb")
		heal_via_case_ok = used_herb and (hp_after_bite == 2) and (player.hp == 3)
		_reset_encounter()
	inv_check["heal_via_case_ok"] = heal_via_case_ok

	var anim_count := (diag.get("animations", []) as Array).size()
	diag["anim_count"] = anim_count
	diag["aim_arm_separation_m"] = snappedf(arm_sep, 0.02)
	diag["harries_fl_pistol_dist_m"] = snappedf(harries_fl_pistol_dist, 0.02)
	diag["pistol_grip_offset_m"] = snappedf(pistol_dist, 0.01)
	diag["flashlight_grip_offset_m"] = snappedf(fl_dist, 0.01)
	diag["aim_pistol_fwd_z"] = snappedf(pistol_fwd_z, 0.02)
	diag["aim_flashlight_fwd_z"] = snappedf(fl_fwd_z, 0.02)
	diag["walk_min_foot_sep_m"] = snappedf(walk_min_fsep, 0.01)
	diag["run_min_foot_sep_m"] = snappedf(run_min_fsep, 0.01)
	diag["crouch_hip_drop_m"] = snappedf(crouch_drop_m, 0.02)
	diag["shot_ok"] = mouse_shoot_ok
	diag["mouse_shoot_ok"] = mouse_shoot_ok
	diag["aim_cone_ok"] = aim_cone_ok
	diag["weapon_switch_ok"] = weapon_switch_ok
	diag["zomboid_facing_ok"] = zomboid_facing_ok
	diag["bite_3x_ok"] = bite_3x_ok
	diag["miriam_death_floor_ok"] = miriam_death_floor_ok
	diag["zombie_death_floor_ok"] = zombie_ragdoll_ok
	diag["zombie_ragdoll_ok"] = zombie_ragdoll_ok
	diag["re4_case"] = inv_check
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
		and anim_count >= 10
		and int(diag.get("weapons_loaded", 0)) == 3
		and weapon_switch_ok
		and bool(diag.get("has_flashlight", false))
		and bool(diag.get("has_aim_cone", false))
		and bool(diag.get("has_pistol", false))
		and bool(diag.get("has_muzzle_flash", false))
		and bool(diag.get("has_hand_flashlight", false))
		and String(diag.get("walk_anim", "")) != ""
		and pistol_dist <= 0.10
		and fl_dist <= 0.10
		and harries_fl_pistol_dist <= 0.22
		and pistol_fwd_z >= 0.85
		and fl_fwd_z >= 0.85
		and walk_min_fsep >= 0.08
		and run_min_fsep >= 0.06
		and crouch_drop_m >= 0.30
		and mouse_shoot_ok
		and aim_cone_ok
		and zomboid_facing_ok
		and bite_3x_ok
		and miriam_death_floor_ok
		and zombie_ragdoll_ok
		and bool(inv_check.get("all_ok", false))
		and heal_via_case_ok
		and bool(diag.get("reload_ok", false))
		and bool(zdiag.get("has_model", false))
		and int(zdiag.get("bone_count", 0)) >= 20
		and bool(zdiag.get("arms_forward", false))
		and z_hit_ok
	)
	print("  RESULTADO:", "PASSOU" if ok else "FALHOU")
	get_tree().quit(0 if ok else 1)
