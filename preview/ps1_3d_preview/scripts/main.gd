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

const CAM_ZOOM_PRESETS := [
	{"name": "3/4 Zomboid", "offset": Vector3(-5.80, 6.70, 6.20), "look_stand": 0.85, "look_crouch": 0.72, "ahead": 0.24},
	{"name": "Média",       "offset": Vector3(-3.65, 3.85, 4.05), "look_stand": 0.98, "look_crouch": 0.76, "ahead": 0.18},
	{"name": "Close-up",    "offset": Vector3(-1.90, 1.92, 2.28), "look_stand": 1.12, "look_crouch": 0.78, "ahead": 0.10},
]

var _res_idx: int = 1
var _dither_on: bool = true
var _cam_zoom_idx: int = 0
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
	player.grab_state_changed.connect(_on_player_grab_state_changed)
	player.grab_escaped.connect(_on_player_grab_escaped)
	player.noise_emitted.connect(_on_player_noise_emitted)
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
	hud.loadout_changed.connect(_on_hud_loadout_changed)
	hud.case_toggled.connect(_on_attache_case_toggled)
	hud.play_ui_click.connect(_on_ui_click)
	add_child(hud)
	if player:
		player.reserve_ammo_provider = Callable(hud, "consume_reserve_ammo")
		player.set_body_loadout(hud.get_back_weapon_id(), hud.get_belt_pistol_id(), hud.has_belt_flashlight(), hud.get_belt_knife_id())


func _on_hud_loadout_changed(back_wid: String, belt_pistol: String, has_fl: bool, belt_knife: String = "combat_knife") -> void:
	if player:
		player.set_body_loadout(back_wid, belt_pistol, has_fl, belt_knife)
		_sync_hud_now(0.0)


func _is_player_near_supply_chest() -> bool:
	if not player or not warehouse:
		return false
	var d := Vector2(
		player.global_position.x - warehouse.get_supply_chest_pos().x,
		player.global_position.z - warehouse.get_supply_chest_pos().z
	).length()
	return d <= 1.95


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


func _set_cam_zoom_level(idx: int, notify: bool = true) -> void:
	_cam_zoom_idx = clampi(idx, 0, CAM_ZOOM_PRESETS.size() - 1)
	_closeup_cam = (_cam_zoom_idx == CAM_ZOOM_PRESETS.size() - 1)
	if notify and hud:
		var cname: String = String(CAM_ZOOM_PRESETS[_cam_zoom_idx]["name"])
		hud.show_notice("Câmera: %s (Scroll / Z / F4)" % cname, 1.5, true)
	_sync_hud_now(0.0)


func _on_attache_case_toggled(opened: bool) -> void:
	if opened:
		if player:
			_rmb_held = false
			_aim_toggle_q = false
			player.set_aiming(false)
			player.cancel_transient_actions()
		# Pausa a renderizacao do mundo 3D enquanto o SubViewport da Miriam 3D esta ativo (evita conflito de FBO / tela bugada no OpenGL3!)
		if sub_viewport:
			sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	else:
		if sub_viewport:
			sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_sync_hud_now(0.0)


func _on_player_shot_fired(_hit_pos: Vector3, kick: float, _was_crit: bool) -> void:
	_cam_shake = maxf(_cam_shake, kick)


func _on_player_grab_state_changed(grabbed: bool, _progress: float) -> void:
	if grabbed:
		_rmb_held = false
		_aim_toggle_q = false
		if hud and hud.is_open:
			hud.close_case()
	_sync_hud_now(0.0)


func _on_player_grab_escaped() -> void:
	_cam_shake = maxf(_cam_shake, 0.14)
	_sync_hud_now(0.0)


func _on_player_noise_emitted(world_pos: Vector3, noise_radius_m: float, intensity: float, _source_tag: String) -> void:
	if zombie:
		zombie.hear_noise(world_pos, noise_radius_m, intensity)


func _on_player_bite_received(_bites: int, _hp_left: int, is_fatal: bool) -> void:
	_cam_shake = maxf(_cam_shake, 0.22 if is_fatal else 0.15)
	if hud:
		hud.trigger_damage_flash(0.58 if is_fatal else 0.42)
		if is_fatal:
			_aim_toggle_q = false
			_rmb_held = false
			hud.close_case()
			hud.set_death_banner_visible(true)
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


func _project_world_to_screen(world_pt: Vector3) -> Vector2:
	if not camera or not sub_viewport:
		return Vector2(-1.0, -1.0)
	if camera.is_position_behind(world_pt):
		return Vector2(-1.0, -1.0)
	var sub_pt := camera.unproject_position(world_pt)
	var win_sz := get_viewport_rect().size
	if sub_viewport.size.x <= 0 or sub_viewport.size.y <= 0 or win_sz.x <= 1.0 or win_sz.y <= 1.0:
		return Vector2(-1.0, -1.0)
	return Vector2(
		(sub_pt.x / float(sub_viewport.size.x)) * win_sz.x,
		(sub_pt.y / float(sub_viewport.size.y)) * win_sz.y
	)


func _sync_hud_now(delta: float) -> void:
	if not hud or not player:
		return
	var preset_name: String = RES_PRESETS[_res_idx]["name"]
	var cam_str: String = String(CAM_ZOOM_PRESETS[clampi(_cam_zoom_idx, 0, CAM_ZOOM_PRESETS.size() - 1)]["name"])
	var dith_str := "Dither ON" if _dither_on else "Limpo"
	var mode_s := "%s • %s • %s" % [preset_name, dith_str, cam_str]
	var wdata := player.get_current_weapon_data()
	var grab_scr := Vector2(-1.0, -1.0)
	if player.is_grabbed:
		grab_scr = _project_world_to_screen(player.global_position + Vector3(0.0, 1.32, 0.0))
	hud.sync_hud_state(
		delta,
		mode_s,
		player.current_anim_label,
		player.hp,
		PlayerPS1.MAX_HP,
		player.is_dead,
		player.current_weapon_id,
		String(wdata.get("name", "Desarmada")),
		String(wdata.get("caliber", "")),
		String(wdata.get("ammo_prefix", "")),
		player.ammo,
		player.get_current_mag_size(),
		player.aim_focus,
		player.is_aiming,
		zombie.hp if zombie else 0,
		zombie.max_hp if zombie else 4,
		zombie.is_dead if zombie else false,
		zombie.ragdoll_active if zombie else false,
		player.is_grabbed,
		player.grab_progress,
		grab_scr,
		player.current_noise_level,
		zombie.ai_state if zombie else 0
	)
	var near_chest := _is_player_near_supply_chest() and (not _capture_mode)
	var chest_scr := Vector2(-1.0, -1.0)
	if near_chest and warehouse:
		chest_scr = _project_world_to_screen(warehouse.get_supply_chest_pos() + Vector3(0.0, 0.88, 0.0))
		if chest_scr.x < 0.0 or chest_scr.y < 0.0:
			var wsz := get_viewport_rect().size
			chest_scr = Vector2(wsz.x * 0.5, wsz.y - 92.0)
	hud.set_chest_world_prompt(near_chest, chest_scr)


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
		# Atalhos do Inventario RPG 3D (TAB / I abrem/fecham; E perto do Bau abre com Bau; ESC cancela/fecha!)
		if event.physical_keycode == KEY_TAB or event.physical_keycode == KEY_I:
			if hud:
				hud.toggle_case(_is_player_near_supply_chest())
			get_viewport().set_input_as_handled()
			return
		if hud and hud.is_open:
			if event.physical_keycode == KEY_E:
				hud.close_case()
				get_viewport().set_input_as_handled()
				return
			if event.physical_keycode == KEY_ESCAPE:
				hud.handle_escape_in_case()
				get_viewport().set_input_as_handled()
				return
			return

		match event.physical_keycode:
			KEY_H:
				if hud:
					hud.toggle_help_panel()
			KEY_E:
				if player and player.is_grabbed:
					if player.press_struggle_action() and hud:
						hud.trigger_grapple_tap_feedback()
				elif _is_player_near_supply_chest() and hud and player and not player.is_dead:
					hud.open_case(true)
			KEY_1:
				if player and not player.is_dead and not player.is_grabbed:
					var bp := hud.get_belt_pistol_id() if hud else "glock"
					if bp != "":
						player.equip_weapon(bp)
					elif hud:
						hud.show_notice("Nenhuma arma curta no Cinto! Equipe no Baú [E].", 2.0, true)
			KEY_2:
				if player and not player.is_dead and not player.is_grabbed:
					var bw := hud.get_back_weapon_id() if hud else "shotgun"
					if bw != "":
						player.equip_weapon(bw)
					elif hud:
						hud.show_notice("Nenhuma arma grande nas Costas! Arraste uma do Baú [E].", 2.0, true)
			KEY_3:
				if player and not player.is_dead and not player.is_grabbed:
					var bk := hud.get_belt_knife_id() if hud else "combat_knife"
					if bk != "":
						player.equip_weapon(bk)
					elif hud:
						hud.show_notice("Faca está no Baú [E]! Arraste para a Bainha no cinto.", 2.2, true)
			KEY_V, KEY_X:
				if player and not player.is_dead:
					if player.is_grabbed:
						if player.try_knife_slash(true) and hud:
							hud.trigger_grapple_tap_feedback()
					elif not player.try_knife_slash(true) and hud and (hud.get_belt_knife_id() == ""):
						hud.show_notice("Sem Faca na Bainha! Pegue no Baú [E].", 1.8, true)
			KEY_F1:
				_apply_resolution_preset(0)
			KEY_F2:
				_apply_resolution_preset(1)
			KEY_F3:
				_apply_resolution_preset(2)
			KEY_F4, KEY_Z:
				_set_cam_zoom_level(0 if _cam_zoom_idx == (CAM_ZOOM_PRESETS.size() - 1) else (CAM_ZOOM_PRESETS.size() - 1), true)
			KEY_F5:
				if player:
					player.load_character_overrides(true)
					if hud:
						hud.show_notice("Ajustes do Editor recarregados (F5)!", 2.0)
			KEY_F:
				if player:
					player.toggle_flashlight()
			KEY_C, KEY_CTRL:
				if player and not player.is_grabbed:
					player.toggle_crouch()
			KEY_G:
				_dither_on = not _dither_on
				_apply_resolution_preset(_res_idx)
			KEY_Q:
				if player and not player.is_dead and not player.is_grabbed:
					_aim_toggle_q = not _aim_toggle_q
					player.set_aiming(_rmb_held or _aim_toggle_q)
			KEY_SPACE:
				if player and not player.is_dead:
					if player.is_grabbed:
						if player.press_struggle_action() and hud:
							hud.trigger_grapple_tap_feedback()
					elif player.is_using_knife():
						player.try_knife_slash(false)
					elif player.is_aiming:
						player.try_shoot()
					elif hud:
						hud.show_notice("Segure Botão Direito (ou aperte Q) para focar e atirar • V: Faca rápida", 1.8)
			KEY_R:
				if player and not player.is_grabbed:
					if not player.start_reload() and player.ammo < player.get_current_mag_size() and hud:
						var cal := String(player.get_current_weapon_data().get("caliber", "9mm"))
						hud.show_notice("Sem munição %s nos Bolsos [TAB] (pegue no Baú [E])" % cal, 1.8)
			KEY_B:
				if zombie and player and not player.is_dead:
					if zombie.is_dead:
						zombie.reset_zombie()
					if zombie.is_grabbing:
						zombie.release_grab(true)
					var fwd := (player.model_root.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
					zombie.global_position = player.global_position + fwd * 0.72
					zombie._bite_cooldown = 0.0
					zombie._shove_stun_timer = 0.0
					player._bite_invuln_timer = 0.0
					player._shove_timer = 0.0
					zombie.start_grapple_now()
			KEY_T, KEY_ENTER, KEY_KP_ENTER:
				_reset_encounter()
			KEY_ESCAPE:
				get_tree().quit(0)
	elif event is InputEventMouseButton:
		# Se a maleta RE4 esta aberta, nunca deixa o clique disparar arma no fundo!
		if hud and hud.is_open:
			return
		# Ignora cliques sobre a capsula de municao / botao TAB
		if hud and hud.re4_dock and hud.re4_dock.get_global_rect().has_point(event.position):
			return
		# Scroll do mouse controla o zoom suave da camera (3/4 Zomboid <-> Media <-> Close-up)!
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_set_cam_zoom_level(_cam_zoom_idx + 1, true)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_set_cam_zoom_level(_cam_zoom_idx - 1, true)
			return
		# Botao lateral do mouse tambem faz golpe rapido / contra-ataque de faca mesmo durante agarrao!
		if (event.button_index == MOUSE_BUTTON_XBUTTON1 or event.button_index == MOUSE_BUTTON_XBUTTON2) and event.pressed and player:
			if not player.is_dead:
				if player.is_grabbed:
					if player.try_knife_slash(true) and hud:
						hud.trigger_grapple_tap_feedback()
				else:
					player.try_knife_slash(true)
			return
		if player and player.is_grabbed:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and player:
			_rmb_held = event.pressed
			if event.pressed:
				_aim_toggle_q = false
			player.set_aiming(_rmb_held or _aim_toggle_q)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed and player:
			if player.is_dead:
				_reset_encounter()
			elif player.is_using_knife():
				player.try_knife_slash(false)
			elif player.is_aiming:
				player.try_shoot()
			elif hud:
				hud.show_notice("Segure Botão Direito (ou Q) para abrir o cone e clique para atirar • V: Faca rápida", 1.8)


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


func _resolve_camera_collision(focus_pt: Vector3, desired_cam: Vector3) -> Vector3:
	if not sub_viewport or not sub_viewport.world_3d:
		return desired_cam
	var space := sub_viewport.world_3d.direct_space_state
	if not space:
		return desired_cam
	var seg := desired_cam - focus_pt
	var full_dist := seg.length()
	if full_dist < 0.5:
		return desired_cam
	var dir := seg / full_dist
	var best_dist := full_dist
	# Testa o eixo central e a borda inferior/laterais do frustum contra caixas, pilares e paredes (mask=1)!
	for probe_off in [Vector3.ZERO, Vector3(0.0, -0.24, 0.0), Vector3(0.20, -0.10, 0.0), Vector3(-0.20, -0.10, 0.0)]:
		var q := PhysicsRayQueryParameters3D.create(focus_pt, desired_cam + probe_off, 1)
		q.hit_from_inside = true
		var res := space.intersect_ray(q)
		if res and res.has("position"):
			var hit_p: Vector3 = res["position"]
			var hd := (hit_p - focus_pt).dot(dir)
			if hd > 0.25 and hd < best_dist:
				best_dist = hd
	if best_dist < full_dist - 0.02:
		var safe_d := maxf(1.25, best_dist - 0.34)
		var blocked_ratio := clampf(1.0 - (safe_d / maxf(full_dist, 0.1)), 0.0, 1.0)
		return focus_pt + dir * safe_d + Vector3(0.0, 0.32 * blocked_ratio, 0.0)
	return desired_cam


func _snap_camera_immediately() -> void:
	if not camera or not player:
		return
	var zinfo: Dictionary = CAM_ZOOM_PRESETS[clampi(_cam_zoom_idx, 0, CAM_ZOOM_PRESETS.size() - 1)]
	var offset: Vector3 = zinfo["offset"]
	var look_y: float = float(zinfo["look_crouch"]) if player.is_crouching else float(zinfo["look_stand"])
	var focus_pt := player.global_position + Vector3(0.0, look_y, 0.0)
	_cam_pos_smooth = _resolve_camera_collision(focus_pt, player.global_position + offset)
	_cam_ahead_smooth = Vector3.ZERO
	camera.position = _cam_pos_smooth
	camera.look_at(focus_pt, Vector3.UP)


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
		aim_reticle.visible = player.is_aiming and (not player.is_using_knife()) and not player.is_dead
		if aim_reticle.visible:
			aim_reticle.global_position = Vector3(aim_pt.x, 0.04, aim_pt.z)
			var rsc := lerpf(1.45, 0.65, player.aim_focus)
			aim_reticle.scale = Vector3(rsc, 1.0, rsc)

	var zinfo: Dictionary = CAM_ZOOM_PRESETS[clampi(_cam_zoom_idx, 0, CAM_ZOOM_PRESETS.size() - 1)]
	var desired_ahead := Vector3.ZERO
	if player.is_aiming and (not player.is_using_knife()) and not player.is_dead:
		var look_offset := aim_pt - player.global_position
		look_offset.y = 0.0
		if look_offset.length() > 4.2:
			look_offset = look_offset.normalized() * 4.2
		desired_ahead = look_offset * float(zinfo["ahead"])
	_cam_ahead_smooth = _cam_ahead_smooth.lerp(desired_ahead, clampf(5.5 * delta, 0.0, 1.0))

	var focus_y: float = float(zinfo["look_crouch"]) if player.is_crouching else float(zinfo["look_stand"])
	var focus_pt := player.global_position + Vector3(0.0, focus_y, 0.0) + _cam_ahead_smooth * 0.55
	var base_off: Vector3 = zinfo["offset"]
	var raw_target_cam := player.global_position + base_off + _cam_ahead_smooth
	var target_cam := _resolve_camera_collision(focus_pt, raw_target_cam)
	_cam_pos_smooth = _cam_pos_smooth.lerp(target_cam, clampf(7.2 * delta, 0.0, 1.0))

	var shake_vec := Vector3.ZERO
	if _cam_shake > 0.001:
		shake_vec = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _cam_shake
		_cam_shake = move_toward(_cam_shake, 0.0, 0.65 * delta)

	camera.position = _cam_pos_smooth + shake_vec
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
			_set_cam_zoom_level(0, false)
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
		# Cena 2: Cone de mira FIXO, discreto e estilizado (Preview 2) + Glock 19 + linha de foco fina!
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(1)
			player.equip_weapon("glock", false)
			player.set_crouching(false)
			player.set_aiming(true)
			player.aim_focus = 0.45
			player.current_anim_label = "Focando Mira..."
			var aim_pt := player.global_position + Vector3(3.2, 0.95, -1.6)
			player.set_aim_target(aim_pt)
			var look_v := aim_pt - player.global_position
			player.set_facing_yaw(atan2(look_v.x, look_v.z))
			player.play_pose_for_capture(player._aim_idle_anim_name, 0.0, false, 0.0)
			if hud:
				hud.reset_visual_feedback()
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
		# Cena 3: RIFLE M4 mirando em pe girando com passos (Aim_Turn_Left + coronha na frente do ombro + mao esquerda supinada!)
		if _capture_frame == 1:
			_closeup_cam = true
			_dither_on = true
			_apply_resolution_preset(1)
			player.back_weapon_id = "rifle"
			player.equip_weapon("rifle", false, true)
			player.set_crouching(false)
			player.set_aiming(true)
			player.aim_focus = 0.76
			player.set_facing_yaw(atan2(2.6, 1.4))
			player.set_aim_target(player.global_position + Vector3(2.6, 0.95, 1.4))
			var lg_tl := player._longgun_turn_left_anim_name if player._longgun_turn_left_anim_name != "" else player._longgun_aim_anim_name
			player.play_pose_for_capture(lg_tl, 0.25, false, 0.0)
			if hud:
				hud.reset_visual_feedback()
			camera.position = player.global_position + Vector3(1.15, 1.42, 2.35)
			camera.look_at(player.global_position + Vector3(0.18, 0.96, 0.08), Vector3.UP)
			_sync_hud_now(0.0)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_3_ps1_480x270.png"))
			print("[capture] Saved shot_3_ps1_480x270.png")
			_capture_stage = 3
			_capture_frame = 0
	elif _capture_stage == 3:
		# Cena 4: RIFLE M4 (Meshy 3D) agachada mirando com MOCAP REAL dedicado (Crouch_LongGun_Aim)!
		if _capture_frame == 1:
			_closeup_cam = true
			_dither_on = true
			_apply_resolution_preset(1)
			player.back_weapon_id = "rifle"
			player.equip_weapon("rifle", false, true)
			player.set_crouching(true)
			player.set_aiming(true)
			player.aim_focus = 0.96
			player.current_anim_label = "Rifle M4 — FOCO CRÍTICO!"
			var aim_pt := player.global_position + Vector3(2.8, 0.90, 1.6)
			player.set_aim_target(aim_pt)
			var look_v := aim_pt - player.global_position
			player.set_facing_yaw(atan2(look_v.x, look_v.z))
			var c_aim_name := player._crouch_longgun_aim_anim_name if player._crouch_longgun_aim_anim_name != "" else player._crouch_idle_anim_name
			player.play_pose_for_capture(c_aim_name, 0.20, c_aim_name == player._crouch_idle_anim_name, 0.0)
			camera.position = player.global_position + Vector3(1.15, 1.48, 2.55)
			camera.look_at(player.global_position + Vector3(0.22, 0.80, 0.14), Vector3.UP)
			if hud:
				hud.reset_visual_feedback()
			_sync_hud_now(0.0)
		if _capture_frame == 4:
			player.sync_equipment_rigs(1.0, true)
			player.try_shoot()
			player.aim_focus = 0.95
			var c_aim_name2 := player._crouch_longgun_aim_anim_name if player._crouch_longgun_aim_anim_name != "" else player._crouch_idle_anim_name
			player.play_pose_for_capture(c_aim_name2, 0.20, c_aim_name2 == player._crouch_idle_anim_name, 0.0)
			_sync_hud_now(0.0)
		if _capture_frame == 6:
			player.sync_equipment_rigs(1.0, true)
		if _capture_frame >= 14:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_4_crouch_shoot.png"))
			print("[capture] Saved shot_4_crouch_shoot.png")
			_capture_stage = 4
			_capture_frame = 0
	elif _capture_stage == 4:
		# Cena 5: ESCOPETA DE CANO DUPLO (Meshy 3D) em pe mirando com 2 maos (LongGun_Aim — Preview 4) contra o Zumbi!
		if _capture_frame == 1:
			_closeup_cam = false
			_dither_on = true
			_apply_resolution_preset(1)
			player.clear_all_fx()
			player.equip_weapon("shotgun", false)
			player.set_crouching(false)
			player.set_aiming(true)
			player.aim_focus = 0.78
			player.position = Vector3(-0.85, 0.0, 0.45)
			if zombie:
				zombie.reset_zombie()
				zombie.position = Vector3(1.25, 0.0, -0.85)
				var to_p := player.position - zombie.position
				zombie.model_root.rotation.y = atan2(to_p.x, to_p.z)
				if zombie.anim_player and zombie._walk_anim_name != "":
					zombie.anim_player.play(zombie._walk_anim_name)
					zombie.anim_player.seek(0.28, true)
					zombie.apply_zombie_shamble_pose(0.28 * TAU, 0.0)
			var aim_z := zombie.global_position + Vector3(0.0, 1.0, 0.0) if zombie else Vector3(1.25, 1.0, -0.85)
			player.set_aim_target(aim_z)
			var lv := aim_z - player.global_position
			player.set_facing_yaw(atan2(lv.x, lv.z))
			player.play_pose_for_capture(player._longgun_aim_anim_name, 0.0, false, 0.0)
			camera.position = Vector3(-1.85, 2.05, 3.05)
			camera.look_at(Vector3(0.05, 0.96, -0.15), Vector3.UP)
			if hud:
				hud.reset_visual_feedback()
			_sync_hud_now(0.0)
		if _capture_frame == 4:
			player.sync_equipment_rigs(1.0, true)
			player.try_shoot()
			player.play_pose_for_capture(player._longgun_aim_anim_name, 0.0, false, 0.0)
			if zombie:
				zombie.reset_zombie()
				zombie.position = Vector3(1.25, 0.0, -0.85)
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
		# Cena 6: ZUMBI AGARRANDO MIRIAM + Luta Grab_Struggle + Anel [E] AFASTAR + Rosto ensanguentado (Preview 5)!
		if _capture_frame == 1:
			_closeup_cam = true
			_dither_on = true
			_apply_resolution_preset(1)
			player.reset_player()
			player.position = Vector3(-0.2, 0.0, 0.1)
			if zombie:
				zombie.reset_zombie()
				zombie.position = Vector3(0.50, 0.0, -0.22)
				zombie.trigger_grapple_for_capture()
			player.start_zombie_grab(zombie)
			player.apply_grab_bite_damage()
			player.grab_progress = 0.45
			player.play_pose_for_capture(player._grab_struggle_anim_name, 0.22, false, 0.0)
			if hud:
				hud.reset_visual_feedback()
				hud.trigger_damage_flash(0.22)
			camera.position = player.global_position + Vector3(-1.35, 1.75, 2.35)
			camera.look_at(player.global_position + Vector3(0.26, 1.05, -0.10), Vector3.UP)
			_sync_hud_now(0.0)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
			_sync_hud_now(0.0)
		if _capture_frame >= 10:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_6_zombie_bite.png"))
			print("[capture] Saved shot_6_zombie_bite.png")
			_capture_stage = 6
			_capture_frame = 0
	elif _capture_stage == 6:
		# Cena 7: RAGDOLL FISICO REAL DO ZUMBI (80 frames reais de fisica!) + Miriam Death_Fall + Rosto MORTA!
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
				zombie.position = Vector3(0.25, 0.0, -0.35)
				zombie.model_root.rotation.y = -1.75
				if zombie.anim_player and zombie._walk_anim_name != "":
					zombie.anim_player.play(zombie._walk_anim_name, 0.0)
					zombie.anim_player.seek(0.28, true)
					zombie.apply_zombie_shamble_pose(0.28 * TAU, 0.0)
			if hud:
				hud.reset_visual_feedback()
				hud.set_death_banner_visible(false)
			camera.position = Vector3(-2.35, 3.15, 3.25)
			camera.look_at(Vector3(0.25, 0.18, -0.20), Vector3.UP)
			_sync_hud_now(0.0)
		if _capture_frame == 3:
			player.sync_equipment_rigs(1.0, true)
			if zombie:
				zombie.trigger_ragdoll_for_capture(Vector3(0.45, 0.0, -0.25), 0.95)
		if _capture_frame > 3 and zombie:
			zombie.step_zombie(1.0 / 60.0)
			_sync_hud_now(1.0 / 60.0)
		if _capture_frame >= 95:
			get_viewport().get_texture().get_image().save_png(shots_dir.path_join("shot_7_deaths_floor.png"))
			print("[capture] Saved shot_7_deaths_floor.png")
			_capture_stage = 7
			_capture_frame = 0
	elif _capture_stage == 7:
		# Cena 8: Inventario RPG 3D Interativo da Miriam Giratoria + Bau de Suprimentos 6x4 + Upgrades!
		if _capture_frame == 1:
			_reset_encounter()
			player.hp = 1
			player.bites_taken = 2
			_sync_hud_now(0.0)
			if hud:
				hud.reset_visual_feedback()
				hud.open_case(true)
				if hud.case_shell:
					hud.case_shell.scale = Vector2.ONE
					hud.case_shell.modulate.a = 1.0
				hud.turntable_yaw = 2.55
				hud.turntable_target_yaw = 2.55
				hud.selected_id = "rifle"
				hud._refresh_all_views()
			_sync_hud_now(0.0)
		if _capture_frame >= 14:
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
	var slow_focus_ok := false
	var longgun_poses_ok := false
	var longgun_palm_up_ok := false
	var turn_in_place_ok := false
	var walk_torso_stable_ok := false
	var walk_spine_yaw_span_deg := 99.0
	var arm_integrity_ok := false
	var longgun_barrel_grip_ok := false
	var crouch_hand_clear_ok := false
	var noise_stealth_ok := false
	var zombie_eat_corpse_ok := false
	var grapple_struggle_ok := false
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

		# 1. Testa CONE DE MIRA LENTO E FIXO + DISPARO Glock + Troca das 3 armas do Meshy!
		player.set_facing_yaw(0.0)
		player.set_aim_target(player.global_position + Vector3(0.0, 0.95, 3.5))
		player.set_aiming(false)
		var ev_rmb := InputEventMouseButton.new()
		ev_rmb.button_index = MOUSE_BUTTON_RIGHT
		ev_rmb.pressed = true
		_input(ev_rmb)
		var spread_open := player.get_aim_half_angle_deg()
		for _f1 in range(10):
			player.step_movement(0.06, Basis.IDENTITY)
		var focus_at_06s := player.aim_focus
		slow_focus_ok = (focus_at_06s > 0.12) and (focus_at_06s < 0.50)
		for _f2 in range(52):
			player.step_movement(0.06, Basis.IDENTITY)
		var spread_focused := player.get_aim_half_angle_deg()
		var ammo_before := player.ammo
		var ev_lmb := InputEventMouseButton.new()
		ev_lmb.button_index = MOUSE_BUTTON_LEFT
		ev_lmb.pressed = true
		_input(ev_lmb)
		mouse_shoot_ok = player.is_aiming and (player.ammo == ammo_before - 1) and (player._recoil_kick > 0.5)
		var spread_after_shot := player.get_aim_half_angle_deg()
		var cone_fwd_after := (-player.aim_cone_rig.global_basis.z).normalized() if player.aim_cone_rig else Vector3.ZERO
		var cone_stable_ok := cone_fwd_after.z >= 0.96
		aim_cone_ok = slow_focus_ok and cone_stable_ok and (spread_open > 18.0) and (spread_focused <= 4.0) and (spread_after_shot > spread_focused + 5.0) and (absf(player.last_shot_offset_deg) <= spread_focused + 0.1)

		# 2. Testa recarga real da Glock consumindo caixa 9mm da Maleta RE4!
		var reserve_before := hud.get_reserve_ammo("ammo_9mm") if hud else 0
		var reload_started := player.start_reload()
		player.step_movement(1.1, Basis.IDENTITY)
		diag["reload_ok"] = reload_started and (player.ammo == 12) and ((hud.get_reserve_ammo("ammo_9mm") if hud else 0) == reserve_before - 1)

		# 2b. Testa troca real Bau -> Costas + 3 armas 3D do Meshy + Coldres 3D no corpo + Poses dedicadas de Rifle/Escopeta!
		var rifle_blocked_in_chest := not player.equip_weapon("rifle", false)
		var chest_swap_to_rifle_ok := false
		if hud:
			hud.chest_open = true
			chest_swap_to_rifle_ok = hud.move_item_between("chest", 0, "back", -1) and (player.back_weapon_id == "rifle")
		var sw_rifle := player.equip_weapon("rifle", false) and player.current_weapon_id == "rifle" and player.get_current_mag_size() == 20 and player.try_shoot() and player.ammo == 19
		var rifle_hides_fl := (player.hand_flashlight_node == null) or (not player.hand_flashlight_node.visible)
		var belt_holsters_vis_when_longgun := (player.belt_pistol_node != null and player.belt_pistol_node.visible) and (player.belt_flashlight_node != null and player.belt_flashlight_node.visible) and (player.back_holster_node != null and not player.back_holster_node.visible)
		player.set_facing_yaw(0.0)
		player.set_crouching(false)
		player.set_aiming(true)
		player.play_pose_for_capture(player._longgun_aim_anim_name, 0.0, false, 0.0)
		var lg_fwd_z := 0.0
		var lh_palm_up_y := 0.0
		if r_hand >= 0 and player.pistol_node:
			var rh_lg := sk.global_transform * sk.get_bone_global_pose(r_hand)
			lg_fwd_z = (rh_lg.basis * player.pistol_node.basis).orthonormalized().z.normalized().z
		if l_hand >= 0:
			var lh_lg := sk.global_transform * sk.get_bone_global_pose(l_hand)
			var l_palm_local := Vector3(0.9705, -0.0670, 0.2315).normalized()
			lh_palm_up_y = (lh_lg.basis.orthonormalized() * l_palm_local).normalized().y
		var chest_swap_back_shotgun_ok := false
		if hud:
			chest_swap_back_shotgun_ok = hud.move_item_between("chest", 0, "back", -1) and (player.back_weapon_id == "shotgun")
			hud.chest_open = false
		var sw_shotgun := player.equip_weapon("shotgun", false) and player.current_weapon_id == "shotgun" and player.get_current_mag_size() == 2 and player.try_shoot() and player.ammo == 1
		var shotgun_hides_fl := (player.hand_flashlight_node == null) or (not player.hand_flashlight_node.visible)
		var sw_glock := player.equip_weapon("glock", false) and player.current_weapon_id == "glock" and player.get_current_mag_size() == 12
		var back_holster_vis_when_glock := (player.back_holster_node != null and player.back_holster_node.visible) and (player.belt_pistol_node != null and not player.belt_pistol_node.visible)
		# Verifica tambem o estado Desarmada (guardar arma das costas, cinto e faca no Bau bloqueia mirar/atirar/recarregar!)
		var unarmed_safe_ok := true
		if hud:
			hud.chest_open = true
			var s_back_to_chest := hud.move_item_between("back", -1, "chest", 10)
			var s_pistol_to_chest := hud.move_item_between("belt_pistol", -1, "chest", 11)
			var s_knife_to_chest := hud.move_item_between("belt_knife", -1, "chest", 12)
			var ammo_9_before := hud.get_reserve_ammo("ammo_9mm")
			player.set_aiming(true)
			unarmed_safe_ok = s_back_to_chest and s_pistol_to_chest and s_knife_to_chest and (player.current_weapon_id == "") and (not player.is_aiming) and (not player.try_shoot()) and (not player.start_reload()) and (not player.try_knife_slash(true)) and (hud.get_reserve_ammo("ammo_9mm") == ammo_9_before)
			hud.move_item_between("chest", 10, "back", -1)
			hud.move_item_between("chest", 11, "belt_pistol", -1)
			hud.move_item_between("chest", 12, "belt_knife", -1)
			hud.chest_open = false
			player.equip_weapon("glock", false)
		var body_holsters_ok := rifle_blocked_in_chest and chest_swap_to_rifle_ok and chest_swap_back_shotgun_ok and belt_holsters_vis_when_longgun and back_holster_vis_when_glock and unarmed_safe_ok and (player.belt_knife_node != null and player.belt_knife_node.visible) and (warehouse != null and warehouse.supply_chest_node != null)
		diag["body_holsters_ok"] = body_holsters_ok
		var lg_hand_dist := 0.0
		var max_forend_palm_err := 9.0
		if r_hand >= 0 and l_hand >= 0 and player.pistol_node:
			player.equip_weapon("shotgun", false)
			max_forend_palm_err = 0.0
			var lh_grip_local := Vector3(0.01914, 0.07395, 0.00990)
			var p_pos_local := Vector3(-0.02369, 0.08425, 0.01494)
			var p_basis_unit := player.pistol_node.basis.orthonormalized()
			for fspec in [
				[player._longgun_aim_anim_name, Vector3(-0.002, 0.053, 0.342)],
				[player._crouch_longgun_aim_anim_name, Vector3(-0.002, 0.053, 0.342)],
				[player._longgun_idle_anim_name, Vector3(-0.002, 0.053, 0.292)],
			]:
				player.play_pose_for_capture(String(fspec[0]), 0.0, false, 0.0)
				var rh_t := sk.global_transform * sk.get_bone_global_pose(r_hand)
				var lh_t := sk.global_transform * sk.get_bone_global_pose(l_hand)
				var rh_rot := rh_t.basis.orthonormalized()
				var lh_rot := lh_t.basis.orthonormalized()
				var gun_o := rh_t.origin + rh_rot * p_pos_local
				var gun_r := (rh_rot * p_basis_unit).orthonormalized()
				var forend_w := gun_o + gun_r * (fspec[1] as Vector3)
				var palm_w := lh_t.origin + lh_rot * lh_grip_local
				max_forend_palm_err = maxf(max_forend_palm_err, forend_w.distance_to(palm_w))
				if String(fspec[0]) == player._longgun_aim_anim_name:
					lg_hand_dist = rh_t.origin.distance_to(lh_t.origin)
			player.equip_weapon("glock", false)
		longgun_barrel_grip_ok = (lg_hand_dist >= 0.30) and (max_forend_palm_err <= 0.025)
		weapon_switch_ok = (int(diag.get("weapons_loaded", 0)) == 4) and sw_rifle and sw_shotgun and sw_glock
		longgun_palm_up_ok = lh_palm_up_y >= 0.65
		longgun_poses_ok = (player._longgun_idle_anim_name != "") and (player._longgun_aim_anim_name != "") and (player._aim_turn_left_anim_name != "") and (player._aim_turn_right_anim_name != "") and (player._grab_struggle_anim_name != "") and (player._shove_push_anim_name != "") and (lg_fwd_z >= 0.85) and longgun_palm_up_ok and longgun_barrel_grip_ok and rifle_hides_fl and shotgun_hides_fl
		diag["longgun_aim_fwd_z"] = snappedf(lg_fwd_z, 0.02)
		diag["longgun_lh_palm_up_y"] = snappedf(lh_palm_up_y, 0.02)
		diag["longgun_barrel_grip_dist_m"] = snappedf(lg_hand_dist, 0.02)
		diag["longgun_forend_palm_err_m"] = snappedf(max_forend_palm_err, 0.003)
		diag["focus_at_06s"] = snappedf(focus_at_06s, 0.02)

		# 2c. Testa GIRO COM PASSOS MIRANDO (Turn-in-Place — Pistola E Rifle, em pe e agachada!)
		player.equip_weapon("glock", false)
		player.set_facing_yaw(0.0)
		player.set_crouching(false)
		player.set_aiming(true)
		player.set_aim_target(player.global_position + Vector3(3.0, 0.95, -2.0))
		for _tl in range(6):
			player.step_movement(0.06, Basis.IDENTITY)
		var turned_left_ok := (player._turn_in_place_hold > 0.0) and (player.anim_player.current_animation == player._aim_turn_left_anim_name)
		player.set_facing_yaw(0.0)
		player.set_aim_target(player.global_position + Vector3(-3.0, 0.95, -2.0))
		for _tr in range(6):
			player.step_movement(0.06, Basis.IDENTITY)
		var turned_right_ok := (player._turn_in_place_hold > 0.0) and (player.anim_player.current_animation == player._aim_turn_right_anim_name)
		player.set_crouching(true)
		player.set_facing_yaw(0.0)
		player.set_aim_target(player.global_position + Vector3(3.0, 0.95, -2.0))
		for _tc in range(6):
			player.step_movement(0.06, Basis.IDENTITY)
		var turned_crouch_l_ok := (player._turn_in_place_hold > 0.0) and (player.anim_player.current_animation == player._crouch_turn_left_anim_name)
		player.set_facing_yaw(0.0)
		player.set_aim_target(player.global_position + Vector3(-3.0, 0.95, -2.0))
		for _tcr in range(6):
			player.step_movement(0.06, Basis.IDENTITY)
		var turned_crouch_r_ok := (player._turn_in_place_hold > 0.0) and (player.anim_player.current_animation == player._crouch_turn_right_anim_name)
		# Verifica tambem os turnos dedicados de Rifle (LongGun_Turn_Left/Right + Crouch_LongGun_Turn_Right)!
		player.equip_weapon("rifle", false, true)
		player.set_crouching(false)
		player.set_facing_yaw(0.0)
		player.set_aim_target(player.global_position + Vector3(3.0, 0.95, -2.0))
		for _ltl in range(6):
			player.step_movement(0.06, Basis.IDENTITY)
		var lg_turned_l_ok := (player._turn_in_place_hold > 0.0) and (player.anim_player.current_animation == player._longgun_turn_left_anim_name)
		player.set_crouching(true)
		player.set_facing_yaw(0.0)
		player.set_aim_target(player.global_position + Vector3(-3.0, 0.95, -2.0))
		for _ltcr in range(6):
			player.step_movement(0.06, Basis.IDENTITY)
		var lg_turned_cr_ok := (player._turn_in_place_hold > 0.0) and (player.anim_player.current_animation == player._crouch_longgun_turn_right_anim_name)
		player.equip_weapon("glock", false)
		player.set_crouching(false)
		turn_in_place_ok = turned_left_ok and turned_right_ok and turned_crouch_l_ok and turned_crouch_r_ok and lg_turned_l_ok and lg_turned_cr_ok

		# 2d. Auditoria multiframe de integridade de bracos e quaternions (ERR-031: ZERO flip 180 deg, ZERO arma apontada pro ceu ou pras costas!)
		var raw_arm_flips := 0
		var worst_arm_deg := 0.0
		var l_arm_b := sk.find_bone("mixamorig_LeftArm")
		var r_arm_b := sk.find_bone("mixamorig_RightArm")
		var l_fa_b := sk.find_bone("mixamorig_LeftForeArm")
		var r_fa_b := sk.find_bone("mixamorig_RightForeArm")
		var arm_check_bones := [l_arm_b, l_fa_b, l_hand, r_arm_b, r_fa_b, r_hand]
		for aname_raw in player.anim_player.get_animation_list():
			var s_an := String(aname_raw)
			var anim_res := player.anim_player.get_animation(aname_raw)
			if not anim_res:
				continue
			var alen_raw := maxf(anim_res.length, 0.05)
			player.anim_player.play(aname_raw, 0.0)
			var prev_qs: Dictionary = {}
			var is_fast_action := ("death" in s_an.to_lower()) or ("shove" in s_an.to_lower()) or ("bite" in s_an.to_lower()) or ("slash" in s_an.to_lower())
			for si in range(17):
				player.anim_player.seek(alen_raw * float(si) / 16.0, true)
				for bi in arm_check_bones:
					if bi < 0:
						continue
					var qn := sk.get_bone_pose_rotation(bi)
					if prev_qs.has(bi):
						var pq: Quaternion = prev_qs[bi]
						if pq.dot(qn) < -0.05:
							raw_arm_flips += 1
						if not is_fast_action:
							var step_deg := rad_to_deg(2.0 * acos(clampf(absf(pq.dot(qn)), 0.0, 1.0)))
							worst_arm_deg = maxf(worst_arm_deg, step_deg)
					prev_qs[bi] = qn
		# Verifica cano nivelado + palma supinada ao vivo em Rifle_Walk, Rifle_Aim_TurnL e Rifle_Crouch_TurnR
		var live_rifle_checks_ok := true
		for live_spec in [
			["rifle", false, false, 2.2, Vector3(0, 0.95, 4), 0.55, 0.25, false],
			["rifle", true,  false, 0.0, Vector3(3.0, 0.95, -2.0), 0.92, 0.14, true],
			["rifle", true,  true,  0.0, Vector3(-3.0, 0.95, -2.0), 0.92, 0.14, true],
			["glock", true,  true,  0.0, Vector3(-3.0, 0.95, -2.0), 0.92, 0.14, false],
		]:
			player.reset_player()
			player.equip_weapon(live_spec[0], false, true)
			player.set_facing_yaw(0.0)
			player.set_crouching(live_spec[2])
			player.set_aiming(live_spec[1])
			player.set_aim_target(player.global_position + (live_spec[4] as Vector3))
			for _lf in range(18):
				if float(live_spec[3]) > 0.1:
					player._aim_blend = 1.0 if live_spec[1] else 0.0
					player._update_animation(1.0 / 30.0, float(live_spec[3]), false)
				else:
					player.step_movement(1.0 / 30.0, Basis.IDENTITY)
			var body_inv := player.model_root.global_basis.inverse()
			var rh_lg2 := sk.global_transform * sk.get_bone_global_pose(r_hand)
			var gf2 := (body_inv * (rh_lg2.basis * player.pistol_node.basis).orthonormalized().z).normalized()
			if gf2.z < float(live_spec[5]):
				live_rifle_checks_ok = false
			if live_spec[1] and absf(gf2.y) > float(live_spec[6]):
				live_rifle_checks_ok = false
			if live_spec[7]:
				var lh_lg2 := sk.global_transform * sk.get_bone_global_pose(l_hand)
				var py2 := (lh_lg2.basis.orthonormalized() * Vector3(0.9705, -0.0670, 0.2315).normalized()).normalized().y
				if py2 < 0.72:
					live_rifle_checks_ok = false
		# Verifica suavidade continua de transicao ao vivo (Crouch_Idle -> Crouch_LongGun_Aim -> Crouch_LongGun_Turn_Right -> LongGun_Walk)
		player.reset_player()
		player.equip_weapon("rifle", false, true)
		player.set_facing_yaw(0.0)
		player.set_crouching(true)
		player.set_aiming(false)
		player.step_movement(1.0 / 60.0, Basis.IDENTITY)
		var prev_tr_qs: Dictionary = {}
		for bi in arm_check_bones:
			if bi >= 0:
				prev_tr_qs[bi] = sk.get_bone_pose_rotation(bi)
		var max_tr_deg := 0.0
		for tf in range(48):
			if tf == 8:
				player.set_aiming(true)
				player.set_aim_target(player.global_position + Vector3(0.0, 0.95, 4.0))
			elif tf == 20:
				player.set_aim_target(player.global_position + Vector3(-3.0, 0.95, -2.0))
			elif tf == 34:
				player.set_crouching(false)
				player.set_aiming(false)
			if tf >= 34:
				player._update_animation(1.0 / 60.0, 2.2, false)
			else:
				player.step_movement(1.0 / 60.0, Basis.IDENTITY)
			for bi in arm_check_bones:
				if bi < 0:
					continue
				var qt := sk.get_bone_pose_rotation(bi)
				var dt := rad_to_deg(2.0 * acos(clampf(absf((prev_tr_qs[bi] as Quaternion).dot(qt)), 0.0, 1.0)))
				max_tr_deg = maxf(max_tr_deg, dt)
				prev_tr_qs[bi] = qt
		arm_integrity_ok = (raw_arm_flips == 0) and (worst_arm_deg <= 42.0) and (max_tr_deg <= 25.0) and live_rifle_checks_ok
		diag["arm_hemisphere_flips"] = raw_arm_flips
		diag["arm_max_step_deg"] = snappedf(worst_arm_deg, 0.1)
		diag["arm_max_transition_deg"] = snappedf(max_tr_deg, 0.1)
		diag["arm_integrity_ok"] = arm_integrity_ok
		player.reset_player()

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

		# 4. Walk/Run zero cruzamento + estabilidade yaw do tronco andando (zero balanco direita/esquerda!)
		if player.anim_player and l_foot >= 0 and r_foot >= 0:
			var sp2 := sk.find_bone("mixamorig_Spine2")
			for mode_info in [[player._walk_anim_name, false], [player._run_anim_name, true]]:
				var aname: String = mode_info[0]
				var is_run: bool = mode_info[1]
				player.anim_player.play(aname, 0.0)
				var alen := maxf(player.anim_player.get_animation(aname).length, 0.1)
				var msep := 99.0
				var min_syaw := 999.0
				var max_syaw := -999.0
				for i in range(12):
					var t := alen * float(i) / 12.0
					player.anim_player.seek(t, true)
					var lfx := sk.get_bone_global_pose(l_foot).origin.x * 0.01
					var rfx := sk.get_bone_global_pose(r_foot).origin.x * 0.01
					msep = minf(msep, lfx - rfx)
					if (not is_run) and sp2 >= 0:
						var s_fwd := sk.get_bone_global_pose(sp2).basis.orthonormalized().z
						var sy := rad_to_deg(atan2(s_fwd.x, s_fwd.z))
						min_syaw = minf(min_syaw, sy)
						max_syaw = maxf(max_syaw, sy)
				if is_run:
					run_min_fsep = msep
				else:
					walk_min_fsep = msep
					walk_spine_yaw_span_deg = max_syaw - min_syaw
					walk_torso_stable_ok = walk_spine_yaw_span_deg <= 6.0

		# 5. Agachamento natural + mao esquerda livre acima da coxa + cotovelo ABAIXO do ombro (zero braco levantado!) + mira agachada nivelada
		player.set_facing_yaw(0.0)
		player.set_crouching(true)
		player.set_aiming(false)
		player.play_pose_for_capture(player._crouch_idle_anim_name, 0.0, false, 0.0)
		var l_knee_b := sk.find_bone("mixamorig_LeftLeg")
		var crouch_elbow_ok := false
		if l_hand >= 0 and l_knee_b >= 0:
			var lh_cy := sk.to_global(sk.get_bone_global_pose(l_hand).origin).y
			var lk_cy := sk.to_global(sk.get_bone_global_pose(l_knee_b).origin).y
			crouch_hand_clear_ok = (lh_cy - lk_cy) >= 0.08
			diag["crouch_hand_above_knee_m"] = snappedf(lh_cy - lk_cy, 0.02)
		if l_arm_b >= 0 and l_fa_b >= 0:
			var lsh_ci := sk.to_global(sk.get_bone_global_pose(l_arm_b).origin).y
			var lel_ci := sk.to_global(sk.get_bone_global_pose(l_fa_b).origin).y
			player.play_pose_for_capture(player._crouch_walk_anim_name, 0.25, false, 0.0)
			var lsh_cw := sk.to_global(sk.get_bone_global_pose(l_arm_b).origin).y
			var lel_cw := sk.to_global(sk.get_bone_global_pose(l_fa_b).origin).y
			crouch_elbow_ok = ((lel_ci - lsh_ci) <= -0.07) and ((lel_cw - lsh_cw) <= -0.07)
			diag["crouch_l_elbow_dz_m"] = snappedf(maxf(lel_ci - lsh_ci, lel_cw - lsh_cw), 0.01)
		diag["crouch_elbow_ok"] = crouch_elbow_ok
		player.set_aiming(true)
		var cpa_name := player._crouch_pistol_aim_anim_name if player._crouch_pistol_aim_anim_name != "" else player._crouch_idle_anim_name
		player.play_pose_for_capture(cpa_name, 0.0, false, 0.0)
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
		var death_hides_gear_ok := (player.pistol_node == null or not player.pistol_node.visible) and (player.hand_flashlight_node == null or not player.hand_flashlight_node.visible) and (player.flashlight_spot == null or not player.flashlight_spot.visible)
		diag["death_hides_gear_ok"] = death_hides_gear_ok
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

	# 7b. Testa AGARRAO DO ZUMBI + DRENO DE VIDA + EMPURRAO [E] AFASTAR!
	if zombie and player:
		_reset_encounter()
		zombie.global_position = player.global_position + Vector3(0.75, 0.0, 0.0)
		zombie._bite_cooldown = 0.0
		var started_g := zombie.start_grapple_now()
		var locked_ok := started_g and player.is_grabbed and zombie.is_grabbing
		for _gt in range(10):
			zombie.step_zombie(0.06)
			player.step_movement(0.06, Basis.IDENTITY)
		var drained_hp_ok := player.hp == 2
		var p1 := player.press_struggle_action()
		var p2 := player.press_struggle_action()
		var p3 := player.press_struggle_action()
		var escaped_ok := p1 and p2 and p3 and (not player.is_grabbed) and (not zombie.is_grabbing) and (zombie._shove_stun_timer > 0.5) and (player._shove_timer > 0.2)
		grapple_struggle_ok = locked_ok and drained_hp_ok and escaped_ok
		_reset_encounter()

	# 7c. Testa MECANICA DE BARULHO / FURTIVIDADE + ZUMBI INDO COMER O CORPO DA MIRIAM!
	if zombie and player:
		_reset_encounter()
		player.position = Vector3(-1.5, 0.0, 0.0)
		zombie.position = Vector3(2.2, 0.0, 0.0)
		zombie.model_root.rotation.y = 0.0  # de lado/costas para Miriam (fora da visao)
		zombie.ai_state = ZombiePS1.AiState.PATROL
		# Passo agachado a 3.7m nao alerta o zumbi (NOISE_CROUCH_M = 1.35m < 3.7m)!
		player.emit_noise(PlayerPS1.NOISE_CROUCH_M, 0.14, "step_crouch")
		var silent_ok := (zombie.ai_state == ZombiePS1.AiState.PATROL)
		# Passo andando a 3.7m alerta INVESTIGATE (NOISE_WALK_M = 4.2m > 3.7m)!
		player.emit_noise(PlayerPS1.NOISE_WALK_M, 0.38, "step_walk")
		var walk_heard_ok := (zombie.ai_state == ZombiePS1.AiState.INVESTIGATE)
		# Disparo (14m+) coloca imediatamente em CHASE!
		player.emit_noise(14.0, 1.0, "shot_glock")
		var shot_chase_ok := (zombie.ai_state == ZombiePS1.AiState.CHASE)
		# Verifica estabilidade de CHASE perto da Miriam durante cooldown de mordida (sem piscar para PATROL!)
		zombie.position = player.position + Vector3(0.65, 0.0, 0.0)
		zombie._bite_cooldown = 1.5
		zombie.step_zombie(0.05)
		var chase_stable_ok := (zombie.ai_state == ZombiePS1.AiState.CHASE)
		noise_stealth_ok = silent_ok and walk_heard_ok and shot_chase_ok and chase_stable_ok and (PlayerPS1.NOISE_CROUCH_M < PlayerPS1.NOISE_WALK_M) and (PlayerPS1.NOISE_WALK_M < PlayerPS1.NOISE_RUN_M)

		# Testa zumbi caminhando ate o corpo caido da Miriam e ativando Zombie_Eat!
		player.play_death_pose_for_capture(1.40)
		zombie.position = player.position + Vector3(1.15, 0.0, 0.0)
		zombie.is_eating_corpse = false
		for _ef in range(45):
			zombie.step_zombie(0.06)
		var eat_diag := zombie.get_diagnostics()
		zombie_eat_corpse_ok = bool(eat_diag.get("has_eat_anim", false)) and zombie.is_eating_corpse and (float(eat_diag.get("head_y", 9.0)) <= 0.85)
		diag["zombie_eat_head_y"] = snappedf(float(eat_diag.get("head_y", 9.0)), 0.02)
		_reset_encounter()

	# 7d. Testa ANTI-TIRO-ATRAVESSANDO-CAIXAS + MECANICA COMPLETA DE FACA DE COMBATE (sacar 3 + golpe rapido V + furtividade)!
	var bullet_crate_block_ok := false
	var knife_combat_ok := false
	if zombie and player:
		_reset_encounter()
		# Posiciona Miriam COLADA na pilha de caixotes CrateBaseL/CrateTopL (-3.65, y, -0.85) e o Zumbi atras da caixa!
		# Sem o raycast de 2 estagios + hit_from_inside=true, o cano do Rifle M4 entrava na caixa e acertava o Zumbi!
		player.equip_weapon("rifle", false, true)
		player.position = Vector3(-2.78, 0.0, -0.85)
		zombie.position = Vector3(-4.52, 0.0, -0.85)
		player.set_facing_yaw(atan2(-1.0, 0.0))
		player.set_crouching(false)
		player.set_aiming(true)
		player.set_aim_target(zombie.position + Vector3(0.0, 1.0, 0.0))
		player.aim_focus = 0.98
		player.play_pose_for_capture(player._longgun_aim_anim_name, 0.0, false, 0.0)
		player.sync_equipment_rigs(1.0, true)
		await get_tree().physics_frame
		var zhp_cover_before := zombie.hp
		var fired_cover := player.try_shoot()
		var blocked_flag := player.last_shot_blocked_by_cover
		var no_dmg_through_box := (zombie.hp == zhp_cover_before)
		bullet_crate_block_ok = fired_cover and blocked_flag and no_dmg_through_box

		# Testa Faca de Combate: (1) sacar na tecla 3 (oculta bainha, bloqueia reload), (2) golpe rapido V com Glock na mao acerta zumbi silenciosamente!
		_reset_encounter()
		var eq_knife := player.equip_weapon("combat_knife", false) and player.is_using_knife() and (not player.start_reload()) and (player.belt_knife_node != null and not player.belt_knife_node.visible)
		player.equip_weapon("glock", false)
		var sheath_back_vis := (player.belt_knife_node != null and player.belt_knife_node.visible)
		player.position = Vector3(-0.2, 0.0, 0.0)
		zombie.position = Vector3(0.85, 0.0, 0.0)
		player.set_facing_yaw(atan2(1.0, 0.0))
		await get_tree().physics_frame
		var zhp_k_before := zombie.hp
		var quick_slashed := player.try_knife_slash(true)
		var knife_hit_ok := quick_slashed and player.last_knife_hit_enemy and (zombie.hp < zhp_k_before) and (player.last_noise_radius_m <= 2.0) and player._quick_knife_active
		for _kf in range(28):
			player.step_movement(0.02, Basis.IDENTITY)
		var quick_restored_glock := (not player._quick_knife_active) and (player.current_weapon_id == "glock")
		# (3) Faca tambem nao atravessa caixa solida (CrateBaseL entre Miriam e Zumbi = 0 dano!)
		player.position = Vector3(-2.78, 0.0, -0.85)
		zombie.position = Vector3(-4.18, 0.0, -0.85)
		player.set_facing_yaw(atan2(-1.0, 0.0))
		await get_tree().physics_frame
		var zhp_kbox_before := zombie.hp
		player.try_knife_slash(true)
		var knife_blocked_by_crate := (not player.last_knife_hit_enemy) and (zombie.hp == zhp_kbox_before)
		# (4) Faca agachada permanece 100% agachada (sem estalo/pop-up para em pe!)
		var crouch_knife_ok := false
		player.reset_player()
		player.set_crouching(true)
		player.equip_weapon("combat_knife", false)
		player.try_knife_slash(false)
		for _ckf in range(6):
			player.step_movement(0.03, Basis.IDENTITY)
		if player.skeleton:
			var ck_hips := player.skeleton.find_bone("mixamorig_Hips")
			var ck_hips_y := player.skeleton.to_global(player.skeleton.get_bone_global_pose(ck_hips).origin).y if ck_hips >= 0 else 1.0
			crouch_knife_ok = (player._crouch_knife_idle_anim_name != "") and (player._crouch_knife_slash_anim_name != "") and (player.anim_player.current_animation == player._crouch_knife_slash_anim_name) and (ck_hips_y <= 0.68)
			diag["crouch_knife_hips_y"] = snappedf(ck_hips_y, 0.02)
		diag["crouch_knife_ok"] = crouch_knife_ok
		knife_combat_ok = eq_knife and sheath_back_vis and knife_hit_ok and quick_restored_glock and knife_blocked_by_crate and crouch_knife_ok and (player._knife_idle_anim_name != "") and (player._knife_slash1_anim_name != "") and (player._knife_slash2_anim_name != "")
		_reset_encounter()
	diag["bullet_crate_block_ok"] = bullet_crate_block_ok
	diag["knife_combat_ok"] = knife_combat_ok

	# 7e. Testa CAMERA CLOSE-UP + SPRING-ARM ANTI-CAIXA + ENTRAR/SAIR DO BAU SEM BUGAR TELA!
	var camera_closeup_chest_ok := false
	if player and hud and warehouse:
		_reset_encounter()
		player.position = Vector3(-1.45, 0.0, 1.05)
		_set_cam_zoom_level(2, false)
		await get_tree().physics_frame
		_snap_camera_immediately()
		var raw_close := player.global_position + (CAM_ZOOM_PRESETS[2]["offset"] as Vector3)
		var focus_close := player.global_position + Vector3(0.0, 1.12, 0.0)
		var resolved_close := _resolve_camera_collision(focus_close, raw_close)
		var spring_pulled_ok := resolved_close.distance_to(focus_close) <= raw_close.distance_to(focus_close) + 0.05
		# Simula abrir o Bau durante Close-up (mesmo com golpe rapido de faca e toast/ajuda ativos!) e fechar limpo!
		player.try_knife_slash(true)
		hud.show_notice("Câmera: Close-up (Scroll / Z / F4)", 2.0)
		if hud.help_panel:
			hud.help_panel.visible = true
		hud.open_case(true)
		var ui_no_bleed_ok := (hud.toast_panel == null or not hud.toast_panel.visible) and (hud.help_panel == null or not hud.help_panel.visible)
		var open_clean_ok := hud.is_open and hud.chest_open and ui_no_bleed_ok and (not player._quick_knife_active) and (sub_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED) and (hud.case_shell.scale == Vector2.ONE)
		hud.close_case()
		var close_clean_ok := (not hud.is_open) and (sub_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
		_set_cam_zoom_level(0, false)
		camera_closeup_chest_ok = spring_pulled_ok and open_clean_ok and close_clean_ok
		_reset_encounter()
	diag["camera_closeup_chest_ok"] = camera_closeup_chest_ok

	# 7f. Testa TRAÇÃO ANTI-GELO NA TROCA DE DIREÇÃO (180 graus correndo -> mata deriva contrária rápido!)
	var no_ice_skating_ok := false
	if player:
		_reset_encounter()
		player.position = Vector3(0.0, 0.0, 0.0)
		player.set_facing_yaw(PI)
		player.velocity = Vector3(0.0, 0.0, -player.run_speed)
		Input.action_press("move_down")
		Input.action_press("sprint")
		for _rf in range(10):
			player.step_movement(1.0 / 60.0, Basis.IDENTITY)
		Input.action_release("move_down")
		Input.action_release("sprint")
		# Com tracao anti-gelo, em 0.16s ja matou o deslize para tras (vel.z >= -0.25 vs -2.68 antes!)
		no_ice_skating_ok = (player.velocity.z >= -0.25) and (player.turn_traction >= 25.0) and (player.decel >= 20.0)
		diag["reverse_vel_z_after_160ms"] = snappedf(player.velocity.z, 0.02)
		_reset_encounter()
	diag["no_ice_skating_ok"] = no_ice_skating_ok

	# 7g. Testa EDITOR VISUAL 3D + character_overrides.json (carrega cena + aplica ajuste de osso e movimento!)
	var character_editor_ok := false
	if player:
		var ed_scene: PackedScene = load("res://scenes/character_editor.tscn") as PackedScene
		var saved_ov := player.get_character_overrides()
		var ov_test := player.get_default_overrides()
		ov_test["bone_offsets"]["Idle_Female"] = {"RightArm": [0.0, 0.0, 22.0]}
		ov_test["movement"]["turn_traction"] = 42.0
		var ov_zero := {"version": 1, "movement": {}, "bone_offsets": {}, "equipment": {}}
		player.apply_overrides_dict(ov_zero)
		player.play_pose_for_capture(player._idle_anim_name, 0.0, false, 0.0)
		var q_base := player.skeleton.get_bone_pose_rotation(player._r_arm_idx) if (player.skeleton and player._r_arm_idx >= 0) else Quaternion.IDENTITY
		player.apply_overrides_dict(ov_test)
		player.play_pose_for_capture(player._idle_anim_name, 0.0, false, 0.0)
		var q_mod := player.skeleton.get_bone_pose_rotation(player._r_arm_idx) if (player.skeleton and player._r_arm_idx >= 0) else Quaternion.IDENTITY
		var bone_delta_deg := rad_to_deg(2.0 * acos(clampf(absf(q_base.dot(q_mod)), 0.0, 1.0)))
		player.apply_overrides_dict(saved_ov)
		character_editor_ok = (ed_scene != null) and FileAccess.file_exists(PlayerPS1.OVERRIDES_PATH) and (bone_delta_deg >= 15.0)
		diag["editor_bone_delta_deg"] = snappedf(bone_delta_deg, 0.1)
		_reset_encounter()
	diag["character_editor_ok"] = character_editor_ok

	# 8. Testa Inventario RPG 3D + Bau + 4 Retratos + 11 Icones + Cura Real!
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
	diag["slow_focus_ok"] = slow_focus_ok
	diag["longgun_poses_ok"] = longgun_poses_ok
	diag["longgun_palm_up_ok"] = longgun_palm_up_ok
	diag["longgun_barrel_grip_ok"] = longgun_barrel_grip_ok
	diag["crouch_hand_clear_ok"] = crouch_hand_clear_ok
	diag["noise_stealth_ok"] = noise_stealth_ok
	diag["zombie_eat_corpse_ok"] = zombie_eat_corpse_ok
	diag["turn_in_place_ok"] = turn_in_place_ok
	diag["walk_torso_stable_ok"] = walk_torso_stable_ok
	diag["walk_spine_yaw_span_deg"] = snappedf(walk_spine_yaw_span_deg, 0.1)
	diag["grapple_struggle_ok"] = grapple_struggle_ok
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
		and anim_count >= 38
		and arm_integrity_ok
		and int(diag.get("weapons_loaded", 0)) == 4
		and weapon_switch_ok
		and bullet_crate_block_ok
		and knife_combat_ok
		and bool(diag.get("crouch_knife_ok", false))
		and bool(diag.get("crouch_elbow_ok", false))
		and bool(diag.get("death_hides_gear_ok", false))
		and bool(diag.get("camera_closeup_chest_ok", false))
		and bool(diag.get("no_ice_skating_ok", false))
		and bool(diag.get("character_editor_ok", false))
		and longgun_poses_ok
		and longgun_palm_up_ok
		and longgun_barrel_grip_ok
		and crouch_hand_clear_ok
		and noise_stealth_ok
		and zombie_eat_corpse_ok
		and turn_in_place_ok
		and walk_torso_stable_ok
		and grapple_struggle_ok
		and slow_focus_ok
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
		and bool(diag.get("body_holsters_ok", false))
		and heal_via_case_ok
		and bool(diag.get("reload_ok", false))
		and bool(zdiag.get("has_model", false))
		and int(zdiag.get("bone_count", 0)) >= 20
		and bool(zdiag.get("arms_forward", false))
		and z_hit_ok
	)
	print("  RESULTADO:", "PASSOU" if ok else "FALHOU")
	get_tree().quit(0 if ok else 1)
