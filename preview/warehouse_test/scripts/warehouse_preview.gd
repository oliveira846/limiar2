class_name WarehousePreview
extends Node2D

var _modulate: CanvasModulate = null
var _nav_region: NavigationRegion2D = null
var _ground_layer: Node2D = null
var _world_ysort: Node2D = null
var _cutaway_layer: Node2D = null
var _fx_layer: _WarehouseFx = null
var _camera: EastwardCamera = null
var _player: WarehousePlayer = null
var _stalker: StalkerEnemy = null
var _hud: WarehouseHud = null
var _inv_layer: CanvasLayer = null
var _inv_ui: WarehouseInventoryUI = null

var _occludable_props: Array[Dictionary] = []
var _scavenge_spots: Array[Dictionary] = []
var _active_scavenge: Dictionary = {}
var _scavenge_timer: float = 0.0
var _door_unlocked: bool = false
var _victory: bool = false

var _sunbeam_rect: ColorRect = null
var _sun_light: PointLight2D = null
var _door_world_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	_build_tree()
	_build_warehouse_geometry()
	_setup_scavenge_and_door()
	_camera.snap_to(_player.position)
	SfxSynth.start_ambient()
	_hud.show_toast("DEPÓSITO (TESTE) — Vasculhe estantes/armário para achar a Chave da Porta Metálica.", Color("#f0c85c"), 4.2)


func _build_tree() -> void:
	# Contraste frio azul-ardosia (Eastward x RE)
	_modulate = CanvasModulate.new()
	_modulate.name = "ColdWarehouseModulate"
	_modulate.color = Color("#243146")
	add_child(_modulate)

	# NavigationRegion2D para o NavigationAgent2D do Zumbi Stalker (ERR-004)
	_nav_region = NavigationRegion2D.new()
	_nav_region.name = "WarehouseNavRegion"
	_nav_region.navigation_polygon = IsoWarehouse.build_navigation_polygon()
	add_child(_nav_region)

	_ground_layer = Node2D.new()
	_ground_layer.name = "GroundLayer"
	_ground_layer.z_index = -10
	add_child(_ground_layer)

	_world_ysort = Node2D.new()
	_world_ysort.name = "WorldYSort"
	_world_ysort.y_sort_enabled = true
	add_child(_world_ysort)

	_cutaway_layer = Node2D.new()
	_cutaway_layer.name = "CutawayFrontWalls"
	_cutaway_layer.z_index = 12
	add_child(_cutaway_layer)

	_fx_layer = _WarehouseFx.new()
	_fx_layer.name = "FxLayer"
	_fx_layer.z_index = 18
	add_child(_fx_layer)

	_player = WarehousePlayer.new()
	_player.name = "Protagonist"
	_player.footstep_emitted.connect(_on_player_footstep)
	_player.shot_fired.connect(_on_player_shot)
	_player.knife_slashed.connect(_on_player_knife)
	_world_ysort.add_child(_player)

	_stalker = StalkerEnemy.new()
	_stalker.name = "ZombieStalker"
	_world_ysort.add_child(_stalker)

	_camera = EastwardCamera.new()
	_camera.name = "EastwardCamera"
	add_child(_camera)

	_hud = WarehouseHud.new()
	_hud.name = "WarehouseHud"
	_hud.bind_refs(self, _player, _stalker)
	_hud.restart_requested.connect(_restart_demo)
	add_child(_hud)

	_inv_layer = CanvasLayer.new()
	_inv_layer.name = "InventoryLayer"
	_inv_layer.layer = 20
	add_child(_inv_layer)

	_inv_ui = WarehouseInventoryUI.new()
	_inv_ui.name = "GridInventory6x4"
	_inv_ui.bind_player(_player)
	_inv_layer.add_child(_inv_ui)


func _load_lit_tex(rel_base: String) -> Texture2D:
	var diff: Texture2D = load("res://assets/%s.png" % rel_base) as Texture2D
	var norm: Texture2D = load("res://assets/%s_n.png" % rel_base) as Texture2D
	if diff != null and norm != null:
		var ct := CanvasTexture.new()
		ct.diffuse_texture = diff
		ct.normal_texture = norm
		ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return ct
	return diff


func _build_warehouse_geometry() -> void:
	var t_a: Texture2D = _load_lit_tex("tiles/tile_concrete_a")
	var t_b: Texture2D = _load_lit_tex("tiles/tile_concrete_b")
	var t_c: Texture2D = _load_lit_tex("tiles/tile_concrete_cracked")
	var t_p: Texture2D = _load_lit_tex("tiles/tile_puddle")
	var t_bl: Texture2D = _load_lit_tex("tiles/tile_blood_trail")

	# 1. Piso isometrico 64x32 com Normal Maps
	for gy in range(IsoWarehouse.MAP_ROWS):
		for gx in range(IsoWarehouse.MAP_COLS):
			var iso: Vector2 = IsoWarehouse.grid_to_iso(float(gx) + 0.5, float(gy) + 0.5)
			var tex: Texture2D = t_a if ((gx + gy) % 2 == 0) else t_b
			if gx == 4 and gy <= 4:
				tex = t_bl
			elif (gx == 1 and gy == 2) or (gx == 5 and gy == 4):
				tex = t_p
			elif (gx + gy * 3) % 5 == 0:
				tex = t_c
			var sp := Sprite2D.new()
			sp.centered = false
			sp.offset = Vector2(-32, -16)
			sp.position = iso
			sp.texture = tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_ground_layer.add_child(sp)

	# 2. Paredes altas verde-salvia NW (gx=0) e NE (gy=0) com tijolos, canos, disjuntores, janela NW e porta NE
	var nw_names: Array[String] = ["wall_nw_brick", "wall_nw_breaker", "wall_nw_pipes", "wall_nw_window", "wall_nw_breaker", "wall_nw_brick"]
	var ne_names: Array[String] = ["wall_ne_brick", "wall_ne_plain", "wall_ne_breaker", "wall_ne_plain", "wall_ne_door", "wall_ne_brick", "wall_ne_plain", "wall_ne_plain"]

	for gy in range(IsoWarehouse.MAP_ROWS):
		var iso: Vector2 = IsoWarehouse.grid_to_iso(0.5, float(gy) + 0.5)
		var sp := Sprite2D.new()
		sp.centered = false
		sp.offset = Vector2(-32, -80)
		sp.position = iso
		sp.texture = _load_lit_tex("tiles/" + nw_names[gy])
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_ground_layer.add_child(sp)

		# Vidro unshaded brilhante + feixe solar volumetrico na janela NW (gy = 3)
		if nw_names[gy] == "wall_nw_window":
			var glow_tex: Texture2D = load("res://assets/tiles/wall_nw_window_glow.png") as Texture2D
			if glow_tex != null:
				var unshaded := CanvasItemMaterial.new()
				unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
				var gsp := Sprite2D.new()
				gsp.name = "WindowGlowUnshaded"
				gsp.centered = false
				gsp.offset = Vector2(-32, -80)
				gsp.position = iso
				gsp.texture = glow_tex
				gsp.material = unshaded
				gsp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_ground_layer.add_child(gsp)
			_setup_sunbeam_and_warm_light(iso)

	for gx in range(IsoWarehouse.MAP_COLS):
		var iso: Vector2 = IsoWarehouse.grid_to_iso(float(gx) + 0.5, 0.5)
		var sp := Sprite2D.new()
		sp.centered = false
		sp.offset = Vector2(-32, -80)
		sp.position = iso
		sp.texture = _load_lit_tex("tiles/" + ne_names[gx])
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_ground_layer.add_child(sp)
		if ne_names[gx] == "wall_ne_door":
			_door_world_pos = IsoWarehouse.grid_to_iso(float(gx) + 0.5, 0.82)

	# 3. Muretas baixas frontais cutaway
	var cut_se: Texture2D = _load_lit_tex("tiles/wall_cut_se")
	var cut_sw: Texture2D = _load_lit_tex("tiles/wall_cut_sw")
	for gx in range(IsoWarehouse.MAP_COLS):
		var sp := Sprite2D.new()
		sp.centered = false
		sp.offset = Vector2(-32, -30)
		sp.position = IsoWarehouse.grid_to_iso(float(gx) + 0.5, float(IsoWarehouse.MAP_ROWS) + 0.5)
		sp.texture = cut_sw
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_cutaway_layer.add_child(sp)
	for gy in range(IsoWarehouse.MAP_ROWS):
		var sp := Sprite2D.new()
		sp.centered = false
		sp.offset = Vector2(-32, -30)
		sp.position = IsoWarehouse.grid_to_iso(float(IsoWarehouse.MAP_COLS) + 0.5, float(gy) + 0.5)
		sp.texture = cut_se
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_cutaway_layer.add_child(sp)

	# 4. Props industriais em WorldYSort com oclusao suave proporcional a altura (PREV-002!)
	var fade_shader: Shader = load("res://shaders/wall_occlusion_fade.gdshader") as Shader
	_add_prop("locker_north", 1.15, 0.80, "props/prop_locker_tall", Vector2(-22, -70), 70.0, fade_shader)
	_add_prop("shelf_nw",     0.85, 2.30, "props/prop_shelf_cans", Vector2(-32, -62), 62.0, fade_shader)
	_add_prop("shelf_east",   6.95, 2.45, "props/prop_shelf_cans", Vector2(-32, -62), 62.0, fade_shader)
	_add_prop("pillar_mid",   3.70, 2.90, "props/prop_pillar_cracked", Vector2(-20, -78), 78.0, fade_shader)
	_add_prop("crate_front",  2.35, 4.15, "props/prop_crate_wood", Vector2(-24, -40), 40.0, fade_shader)
	_add_prop("crate_right",  6.05, 4.40, "props/prop_crate_wood", Vector2(-24, -40), 40.0, fade_shader)
	_add_prop("rubble_blood", 4.30, 4.75, "props/prop_rubble_blood", Vector2(-24, -24), 0.0, null)
	_add_prop("barrel_low",   5.35, 5.20, "props/prop_barrel_tipped", Vector2(-22, -24), 0.0, null)


func _add_prop(prop_id: String, gx: float, gy: float, rel_tex: String, off: Vector2, occ_height_px: float, fade_sh: Shader) -> void:
	var sp := Sprite2D.new()
	sp.name = "Prop_" + prop_id
	sp.centered = false
	sp.offset = off
	sp.position = IsoWarehouse.grid_to_iso(gx, gy)
	sp.texture = _load_lit_tex(rel_tex)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fmat: ShaderMaterial = null
	if occ_height_px > 0.0 and fade_sh != null:
		fmat = ShaderMaterial.new()
		fmat.shader = fade_sh
		fmat.set_shader_parameter("fade_alpha", 1.0)
		sp.material = fmat
		_occludable_props.append({
			"node": sp,
			"mat": fmat,
			"height_px": occ_height_px,
			"alpha": 1.0,
		})
	_world_ysort.add_child(sp)


func _setup_sunbeam_and_warm_light(window_iso: Vector2) -> void:
	# Raio solar volumetrico quente da janela NW + poeira dourada
	var beam_sh: Shader = load("res://shaders/volumetric_sunbeam.gdshader") as Shader
	if beam_sh != null:
		var mat := ShaderMaterial.new()
		mat.shader = beam_sh
		mat.set_shader_parameter("beam_color", Color(1.0, 0.84, 0.48, 0.36))
		_sunbeam_rect = ColorRect.new()
		_sunbeam_rect.name = "VolumetricSunbeam"
		_sunbeam_rect.size = Vector2(210.0, 68.0)
		_sunbeam_rect.position = window_iso + Vector2(-14.0, -56.0)
		_sunbeam_rect.rotation = 0.50
		_sunbeam_rect.material = mat
		_sunbeam_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sunbeam_rect.z_index = 14
		add_child(_sunbeam_rect)

	# PointLight2D solar quente (rim light quente na protagonista + poeira dourada!)
	_sun_light = PointLight2D.new()
	_sun_light.name = "SunWindowWarmLight"
	_sun_light.texture = WarehousePlayer._make_radial_tex(256)
	_sun_light.texture_scale = 1.65
	_sun_light.color = Color("#ffbd66")
	_sun_light.energy = 1.38
	_sun_light.height = 54.0
	_sun_light.position = window_iso + Vector2(64.0, 12.0)
	add_child(_sun_light)

	_fx_layer.set_sunbeam_origin(window_iso + Vector2(18.0, -14.0))


func _setup_scavenge_and_door() -> void:
	_scavenge_spots = [
		{
			"id": "shelf_nw",
			"gx": 1.45,
			"gy": 2.35,
			"world_pos": IsoWarehouse.grid_to_iso(0.85, 2.30),
			"label": "VASCULHAR",
			"loot_type": "ammo",
			"loot_amount": 3,
			"looted": false,
		},
		{
			"id": "locker_north",
			"gx": 1.55,
			"gy": 1.25,
			"world_pos": IsoWarehouse.grid_to_iso(1.15, 0.80),
			"label": "VASCULHAR ARMÁRIO",
			"loot_type": "key_and_med",
			"loot_amount": 1,
			"looted": false,
		},
		{
			"id": "shelf_east",
			"gx": 6.35,
			"gy": 2.45,
			"world_pos": IsoWarehouse.grid_to_iso(6.95, 2.45),
			"label": "VASCULHAR ESTANTE",
			"loot_type": "ammo",
			"loot_amount": 2,
			"looted": false,
		},
		{
			"id": "crate_right",
			"gx": 5.55,
			"gy": 4.25,
			"world_pos": IsoWarehouse.grid_to_iso(6.05, 4.40),
			"label": "VASCULHAR CAIXOTE",
			"loot_type": "medkit",
			"loot_amount": 1,
			"looted": false,
		},
	]


func _restart_demo() -> void:
	_door_unlocked = false
	_victory = false
	_active_scavenge.clear()
	_scavenge_timer = 0.0
	_player.reset_player()
	_stalker.reset_stalker()
	_inv_ui.reset_inventory()
	_inv_ui.visible = false
	_fx_layer.clear_transient()
	for sp in _scavenge_spots:
		sp["looted"] = false
	_camera.snap_to(_player.position)
	_hud.show_toast("Depósito reiniciado — munição escassa (4/6 + 2).", Color("#66d9b8"), 2.4)


func _process(delta: float) -> void:
	_fx_layer.step_fx(delta)
	if _inv_ui.visible or _victory or _player.hp <= 0:
		return

	# Progresso de scavenge em andamento (somente para estantes/armario/caixas!)
	if not _active_scavenge.is_empty():
		_scavenge_timer += delta
		if _scavenge_timer >= 0.72:
			_finish_scavenge()

	var in_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var aim_held: bool = Input.is_action_pressed("aim")
	var sprint_held: bool = Input.is_action_pressed("sprint")

	# Se o jogador se mover durante scavenge, cancela scavenge suavemente
	if not _active_scavenge.is_empty() and in_vec.length() > 0.2:
		_active_scavenge.clear()
		_scavenge_timer = 0.0
		_player.is_scavenging = false

	_player.step_player(in_vec, aim_held, sprint_held, delta, not _hud.touch_ui_enabled)

	var ai_res: Dictionary = _stalker.step_ai(_player, delta)
	if bool(ai_res["alerted"]):
		_hud.show_toast("O Zumbi Stalker detectou você!", Color("#e04850"), 2.0)
	if bool(ai_res["attacked"]):
		_camera.add_trauma(0.62)
		var died: bool = _player.apply_damage(StalkerEnemy.ATTACK_DAMAGE)
		_fx_layer.spawn_burst(_player.get_aim_origin_world(), 8, Color("#c8323e"), Color("#6b141c"), 65.0)
		if died:
			_hud.show_toast("Você caiu no depósito.", Color("#e04850"), 5.0)
		else:
			_hud.show_toast("Mordida sofrida! Use [Q] Cura ou [V] Faca para empurrá-lo.", Color("#e04850"), 2.4)

	_update_prop_occlusions(delta)
	_camera.step_camera(_player.position, _player.aim_angle, _player.is_aiming, delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		var opened: bool = _inv_ui.toggle_open()
		if opened:
			_player.clear_held_inputs()
		SfxSynth.play("ui_click", -8.0)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and _inv_ui.visible:
		_inv_ui.toggle_open()
		SfxSynth.play("ui_click", -8.0)
		get_viewport().set_input_as_handled()
		return

	if _inv_ui.visible or _victory or _player.hp <= 0:
		return

	if event.is_action_pressed("crouch"):
		_player.toggle_crouch()
	elif event.is_action_pressed("flashlight"):
		_player.toggle_flashlight()
	elif event.is_action_pressed("reload"):
		if not _player.start_reload():
			_hud.show_toast("Sem cartuchos .38 de reserva ou tambor cheio.", Color("#e8a838"), 1.8)
	elif event.is_action_pressed("heal"):
		if _player.use_medkit():
			_inv_ui.sync_from_player()
			_hud.show_toast("Kit de Campo usado (+50 HP).", Color("#66d9b8"), 2.0)
		else:
			_hud.show_toast("Sem Kit de Campo ou vida cheia.", Color("#8aa0bc"), 1.6)
	elif event.is_action_pressed("knife"):
		_player.queue_knife_input()
	elif event.is_action_pressed("fire"):
		_player.queue_fire_input()
	elif event.is_action_pressed("interact"):
		try_interact()


func _update_prop_occlusions(delta: float) -> void:
	# PREV-002: raio de oclusao estritamente PROPORCIONAL a altura do prop (nunca fixo!)
	for entry in _occludable_props:
		var sp: Sprite2D = entry["node"]
		var mat: ShaderMaterial = entry["mat"]
		var h_px: float = float(entry["height_px"])
		var rx: float = maxf(24.0, h_px * 0.65)
		var ry: float = maxf(22.0, h_px * 0.95)
		var dy: float = sp.position.y - _player.position.y
		var dx: float = absf(sp.position.x - _player.position.x)
		var behind: bool = (dy > 2.0 and dy < ry and dx < rx)
		var target_a: float = 0.34 if behind else 1.0
		var cur_a: float = lerpf(float(entry["alpha"]), target_a, 1.0 - exp(-10.0 * delta))
		entry["alpha"] = cur_a
		mat.set_shader_parameter("fade_alpha", cur_a)


func _on_player_footstep(world_pos: Vector2, noise_radius: float, stealth: bool) -> void:
	_fx_layer.spawn_footstep_dust(world_pos, stealth)
	_stalker.hear_noise(world_pos, noise_radius)


func _on_player_shot(origin: Vector2, angle: float, _focus: float, is_crit: bool) -> void:
	var dir := Vector2(cos(angle), sin(angle))
	var ray: Dictionary = IsoWarehouse.raycast_world(origin, angle, 280.0, 4.0)
	var end_pos: Vector2 = ray["hit_pos"]
	var max_d: float = float(ray["distance"])

	var hit_z: bool = false
	if _stalker.is_alive():
		var zc: Vector2 = _stalker.get_hit_center_world()
		var to_z: Vector2 = zc - origin
		var proj: float = to_z.dot(dir)
		if proj >= 0.0 and proj <= max_d:
			var closest: Vector2 = origin + dir * proj
			if closest.distance_to(zc) <= 18.0:
				hit_z = true
				end_pos = closest
				var dmg: int = 56 if is_crit else 28
				var stag: float = 0.48 if is_crit else 0.14
				var res: Dictionary = _stalker.apply_damage(dmg, stag, dir)
				_fx_layer.spawn_burst(end_pos, 14 if is_crit else 7, Color("#e8b048") if is_crit else Color("#b82832"), Color("#561018"), 85.0)
				if is_crit:
					_player.trigger_hitstop(0.045)
				if bool(res["killed"]):
					_hud.show_toast("Zumbi Stalker abatido!", Color("#66d9b8"), 2.8)
				else:
					_hud.show_toast("FOCO CRÍTICO 2× (-%d HP)!" % dmg if is_crit else "Acerto (-%d HP)" % dmg, Color("#f2c44c") if is_crit else Color("#dce4f2"), 1.4)

	if not hit_z and bool(ray["hit_wall"]):
		_fx_layer.spawn_burst(end_pos, 5, Color("#ffca70"), Color("#8a6840"), 55.0)

	_stalker.hear_noise(_player.position, 260.0)
	_fx_layer.add_tracer(origin, end_pos, Color("#f2c44c") if is_crit else Color("#fff2cc"))
	_camera.add_trauma(0.24 if is_crit else 0.38)
	_inv_ui.sync_from_player()


func _on_player_knife(origin: Vector2, angle: float) -> void:
	var dir := Vector2(cos(angle), sin(angle))
	if _stalker.is_alive():
		var zc: Vector2 = _stalker.get_hit_center_world()
		var to_z: Vector2 = zc - origin
		if to_z.length() <= 46.0 and to_z.normalized().dot(dir) >= 0.25:
			SfxSynth.play("knife_hit", -4.0)
			_player.trigger_hitstop(0.045)
			_camera.add_trauma(0.26)
			var res: Dictionary = _stalker.apply_damage(24, 0.38, dir)
			_fx_layer.spawn_burst(zc, 9, Color("#c8323e"), Color("#6b141c"), 72.0)
			if bool(res["killed"]):
				_hud.show_toast("Zumbi Stalker abatido com a faca!", Color("#66d9b8"), 2.8)
			else:
				_hud.show_toast("Corte de faca (-24 HP · Empurrado)", Color("#dce4f2"), 1.3)


func get_nearest_interactable() -> Dictionary:
	# Verifica primeiro a Porta Metalica NE
	if _player.position.distance_to(_door_world_pos) <= 56.0:
		return {
			"id": "door_metal",
			"type": "door",
			"world_pos": _door_world_pos,
			"label": "DESTRANCAR PORTA" if _player.has_door_key else "PORTA METÁLICA",
		}
	var best: Dictionary = {}
	var best_d: float = 54.0
	for sp in _scavenge_spots:
		if bool(sp["looted"]):
			continue
		var p_spot: Vector2 = IsoWarehouse.grid_to_iso(float(sp["gx"]), float(sp["gy"]))
		var d: float = _player.position.distance_to(p_spot)
		if d < best_d:
			best_d = d
			best = sp
			best["type"] = "scavenge"
	return best


func try_interact() -> void:
	if not _active_scavenge.is_empty():
		return
	var obj: Dictionary = get_nearest_interactable()
	if obj.is_empty():
		return

	# AJUSTE PEDIDO PELO CRIADOR: Porta Metalica faz inspecao EM PE (NUNCA chama pose de agachar de scavenge!)
	if String(obj.get("type", "")) == "door":
		_player.is_scavenging = false
		if _player.has_door_key:
			_door_unlocked = true
			_victory = true
			SfxSynth.play("door_unlock", -4.0)
			_hud.show_toast("PORTA METÁLICA DESTRANCADA!", Color("#66d9b8"), 4.5)
		else:
			SfxSynth.play("door_locked", -5.0)
			_hud.show_toast("PORTA METÁLICA TRANCADA — Encontre a chave no armário do depósito.", Color("#f2c44c"), 3.2)
		return

	# Scavenging de estante / armario / caixote
	_active_scavenge = obj
	_scavenge_timer = 0.0
	_player.is_scavenging = true
	SfxSynth.play("scavenge_tick", -7.0)


func _finish_scavenge() -> void:
	var sp: Dictionary = _active_scavenge
	_active_scavenge.clear()
	_scavenge_timer = 0.0
	_player.is_scavenging = false
	sp["looted"] = true

	var ltype: String = String(sp["loot_type"])
	var amt: int = int(sp["loot_amount"])
	match ltype:
		"ammo":
			_player.ammo_reserve += amt
			_hud.show_toast("Encontrado: +%d Cartuchos .38" % amt, Color("#f2c44c"), 2.4)
		"medkit":
			_player.medkits += amt
			_hud.show_toast("Encontrado: Kit de Campo (+50 HP)", Color("#66d9b8"), 2.4)
		"key_and_med":
			_player.has_door_key = true
			_player.ammo_reserve += 2
			_hud.show_toast("Encontrado: Chave da Porta Metálica + 2 Cartuchos .38!", Color("#66d9b8"), 3.4)
	SfxSynth.play("pickup", -5.0)
	_player.stats_changed.emit()
	_inv_ui.sync_from_player()


func world_to_screen(world_pos: Vector2) -> Vector2:
	return get_canvas_transform() * world_pos


func get_scavenge_progress() -> float:
	if _active_scavenge.is_empty():
		return 0.0
	return clampf(_scavenge_timer / 0.72, 0.0, 1.0)


func get_scavenge_spots() -> Array[Dictionary]:
	return _scavenge_spots


func is_door_unlocked() -> bool:
	return _door_unlocked


func is_victory() -> bool:
	return _victory


func is_inventory_open() -> bool:
	return _inv_ui != null and _inv_ui.visible


func get_player() -> WarehousePlayer:
	return _player


func get_stalker() -> StalkerEnemy:
	return _stalker


func get_occludable_props_count() -> int:
	return _occludable_props.size()


class _WarehouseFx extends Node2D:
	var _tracers: Array[Dictionary] = []
	var _particles: Array[Dictionary] = []
	var _gold_motes: Array[Dictionary] = []
	var _sun_origin: Vector2 = Vector2.ZERO
	var _rng := RandomNumberGenerator.new()

	func _init() -> void:
		_rng.seed = 90112
		for i in range(28):
			_gold_motes.append({
				"t": _rng.randf(),
				"spread": _rng.randf_range(-24.0, 24.0),
				"spd": _rng.randf_range(0.05, 0.12),
				"phase": _rng.randf_range(0.0, TAU),
			})

	func set_sunbeam_origin(pos: Vector2) -> void:
		_sun_origin = pos

	func clear_transient() -> void:
		_tracers.clear()
		_particles.clear()
		queue_redraw()

	func add_tracer(p1: Vector2, p2: Vector2, col: Color) -> void:
		_tracers.append({"p1": p1, "p2": p2, "col": col, "life": 0.11})

	func spawn_burst(origin: Vector2, count: int, col_a: Color, col_b: Color, speed: float) -> void:
		for i in range(count):
			var ang: float = _rng.randf_range(0.0, TAU)
			var spd: float = _rng.randf_range(speed * 0.35, speed)
			_particles.append({
				"pos": origin,
				"vel": Vector2(cos(ang) * spd, sin(ang) * spd * 0.7 - 12.0),
				"life": _rng.randf_range(0.22, 0.50),
				"col": col_a if (i % 2 == 0) else col_b,
			})

	func spawn_footstep_dust(origin: Vector2, stealth: bool) -> void:
		var count: int = 2 if stealth else 4
		for i in range(count):
			_particles.append({
				"pos": origin + Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-2.0, 1.0)),
				"vel": Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-11.0, -4.0)),
				"life": _rng.randf_range(0.24, 0.42),
				"col": Color(0.84, 0.78, 0.66, 0.55) if (i % 2 == 0) else Color(0.58, 0.64, 0.72, 0.42),
			})

	func step_fx(delta: float) -> void:
		for i in range(_tracers.size() - 1, -1, -1):
			_tracers[i]["life"] = float(_tracers[i]["life"]) - delta
			if float(_tracers[i]["life"]) <= 0.0:
				_tracers.remove_at(i)
		for i in range(_particles.size() - 1, -1, -1):
			var pt: Dictionary = _particles[i]
			pt["pos"] = Vector2(pt["pos"]) + Vector2(pt["vel"]) * delta
			pt["life"] = float(pt["life"]) - delta
			if float(pt["life"]) <= 0.0:
				_particles.remove_at(i)
		for m in _gold_motes:
			m["t"] = fmod(float(m["t"]) + float(m["spd"]) * delta, 1.0)
			m["phase"] = float(m["phase"]) + delta * 1.8
		queue_redraw()

	func _draw() -> void:
		# Poeira dourada flutuando no feixe solar da janela NW!
		var beam_dir := Vector2(cos(0.50), sin(0.50))
		var beam_perp := Vector2(-beam_dir.y, beam_dir.x)
		for m in _gold_motes:
			var t: float = float(m["t"])
			var sway: float = sin(float(m["phase"])) * 4.0
			var pos: Vector2 = _sun_origin + beam_dir * (t * 175.0) + beam_perp * (float(m["spread"]) * (0.4 + t * 0.8) + sway)
			var a: float = sin(t * PI) * 0.65
			draw_rect(Rect2(pos.round(), Vector2(2, 2)), Color(1.0, 0.88, 0.54, a))

		for tr in _tracers:
			draw_line(Vector2(tr["p1"]).round(), Vector2(tr["p2"]).round(), tr["col"], 1.0)
		for pt in _particles:
			draw_rect(Rect2(Vector2(pt["pos"]).round(), Vector2(2, 2)), pt["col"])
