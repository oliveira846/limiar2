class_name ReceptionWorld
extends Node2D

var _ground_layer: Node2D = null
var _world_ysort: Node2D = null
var _fx_layer: _WorldFxLayer = null
var _canvas_modulate: CanvasModulate = null
var _camera: IsoCamera = null
var _player: PlayerController = null
var _anomaly: AnomalyEntity = null

var _door_sprite: Sprite2D = null
var _door_locked_tex: ImageTexture = null
var _door_open_tex: ImageTexture = null
var _tape_sprite: Sprite2D = null
var _lamp_light: PointLight2D = null
var _lamp_sprite: Sprite2D = null

var _interactables: Array[Dictionary] = []
var _was_aiming: bool = false
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 40812
	_build_scene_tree()
	_build_map_geometry()
	_setup_interactables()
	GameState.game_reset.connect(_on_game_reset)
	_sync_from_state()
	_camera.snap_to(_player.position)


func _build_scene_tree() -> void:
	_canvas_modulate = CanvasModulate.new()
	_canvas_modulate.name = "DarknessModulate"
	_canvas_modulate.color = Color("#151c2b")
	add_child(_canvas_modulate)

	_ground_layer = Node2D.new()
	_ground_layer.name = "GroundLayer"
	_ground_layer.z_index = -10
	add_child(_ground_layer)

	_world_ysort = Node2D.new()
	_world_ysort.name = "WorldYSort"
	_world_ysort.y_sort_enabled = true
	add_child(_world_ysort)

	_fx_layer = _WorldFxLayer.new()
	_fx_layer.name = "FxLayer"
	_fx_layer.z_index = 20
	add_child(_fx_layer)

	_player = PlayerController.new()
	_player.name = "Miriam"
	_player.footstep_triggered.connect(_on_player_footstep)
	_world_ysort.add_child(_player)

	_anomaly = AnomalyEntity.new()
	_anomaly.name = "EcoDaTriagem"
	_world_ysort.add_child(_anomaly)

	_camera = IsoCamera.new()
	_camera.name = "IsoCamera"
	add_child(_camera)


func _build_map_geometry() -> void:
	var wall_tex: ImageTexture = PixelArtFactory.make_iso_prism(
		22, PixelArtFactory.WALL_TOP, PixelArtFactory.WALL_LEFT, PixelArtFactory.WALL_RIGHT, "wall"
	)
	var counter_tex: ImageTexture = PixelArtFactory.make_iso_prism(
		11, PixelArtFactory.WOOD_TOP, PixelArtFactory.WOOD_LEFT, PixelArtFactory.WOOD_RIGHT, "counter"
	)
	_door_locked_tex = PixelArtFactory.make_iso_prism(
		21, Color("#5c3e31"), Color("#3e271f"), Color("#2a1913"), "door_locked"
	)
	_door_open_tex = PixelArtFactory.make_door_open_tile()

	for gy in range(IsoMath.MAP_ROWS):
		for gx in range(IsoMath.MAP_COLS):
			var t: String = IsoMath.MAP_STR[gy].substr(gx, 1)
			var iso: Vector2 = IsoMath.grid_to_iso(float(gx) + 0.5, float(gy) + 0.5)

			var variant: String = "floor"
			if t == "=":
				variant = "carpet"
			elif t == "#":
				variant = "wall_floor"

			var tile_spr := Sprite2D.new()
			tile_spr.centered = false
			tile_spr.offset = Vector2(-16, -8)
			tile_spr.position = iso
			tile_spr.texture = PixelArtFactory.make_iso_tile(variant, gx, gy)
			tile_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_ground_layer.add_child(tile_spr)

			if t == "#":
				var wall_spr := Sprite2D.new()
				wall_spr.centered = false
				wall_spr.offset = Vector2(-16, -30)
				wall_spr.position = iso
				wall_spr.texture = wall_tex
				wall_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_world_ysort.add_child(wall_spr)
			elif t == "B":
				var cnt_spr := Sprite2D.new()
				cnt_spr.centered = false
				cnt_spr.offset = Vector2(-16, -19)
				cnt_spr.position = iso
				cnt_spr.texture = counter_tex
				cnt_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_world_ysort.add_child(cnt_spr)
			elif t == "D":
				_door_sprite = Sprite2D.new()
				_door_sprite.name = "PortaAlaOeste"
				_door_sprite.centered = false
				_door_sprite.offset = Vector2(-16, -29)
				_door_sprite.position = iso
				_door_sprite.texture = _door_locked_tex
				_door_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_world_ysort.add_child(_door_sprite)

	# Luminária pendente em (9.3, 5.3) com luz quente tungstênio (height > 0 para Normal Map 2.5D)
	var lamp_iso: Vector2 = IsoMath.grid_to_iso(9.3, 5.3)
	_lamp_sprite = Sprite2D.new()
	_lamp_sprite.name = "LampadaRecepcao"
	_lamp_sprite.centered = false
	_lamp_sprite.offset = Vector2(-6, -54)
	_lamp_sprite.position = lamp_iso + Vector2(0.0, 12.0)
	_lamp_sprite.texture = PixelArtFactory.make_lamp_tex()
	_lamp_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_ysort.add_child(_lamp_sprite)

	_lamp_light = PointLight2D.new()
	_lamp_light.name = "LampTungstenLight"
	_lamp_light.texture = PixelArtFactory.make_radial_light_tex(192)
	_lamp_light.texture_scale = 1.05
	_lamp_light.color = Color("#ffaa52")
	_lamp_light.energy = 1.18
	_lamp_light.height = 46.0
	_lamp_light.position = lamp_iso + Vector2(0.0, -10.0)
	add_child(_lamp_light)


func _setup_interactables() -> void:
	# Fita #01 visualmente sobre o tampo do balcão B em (8.5, 3.5), alcançável em (8.5, 4.4)
	_tape_sprite = Sprite2D.new()
	_tape_sprite.name = "Fita01Prop"
	_tape_sprite.centered = false
	_tape_sprite.offset = Vector2(-6, -18)
	_tape_sprite.position = IsoMath.grid_to_iso(8.5, 3.5) + Vector2(0.0, 2.0)
	_tape_sprite.texture = PixelArtFactory.make_tape_world_tex()
	_tape_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_ysort.add_child(_tape_sprite)

	# Mesa do Arquivo (11.4, 1.5)
	var desk_spr := Sprite2D.new()
	desk_spr.centered = false
	desk_spr.offset = Vector2(-16, -17)
	desk_spr.position = IsoMath.grid_to_iso(11.4, 1.5)
	desk_spr.texture = PixelArtFactory.make_iso_prism(
		9, Color("#6a4c3b"), Color("#493227"), Color("#312018"), "key_desk"
	)
	desk_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_ysort.add_child(desk_spr)

	# Armário Enfermaria (1.5, 9.4)
	var med_spr := Sprite2D.new()
	med_spr.centered = false
	med_spr.offset = Vector2(-16, -24)
	med_spr.position = IsoMath.grid_to_iso(1.5, 9.4)
	med_spr.texture = PixelArtFactory.make_iso_prism(
		16, Color("#4d616e"), Color("#32414d"), Color("#222c36"), "med_cabinet"
	)
	med_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_ysort.add_child(med_spr)

	# Caixa de Suprimentos (3.5, 10.5)
	var crate_spr := Sprite2D.new()
	crate_spr.centered = false
	crate_spr.offset = Vector2(-16, -15)
	crate_spr.position = IsoMath.grid_to_iso(3.5, 10.5)
	crate_spr.texture = PixelArtFactory.make_iso_prism(
		7, Color("#525e4a"), Color("#3a4533"), Color("#262e22"), "ammo_crate"
	)
	crate_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_ysort.add_child(crate_spr)

	_interactables = [
		{
			"id": "fita_balcao",
			"gx": 8.5,
			"gy": 4.4,
			"visual_gx": 8.5,
			"visual_gy": 3.5,
			"label": "Examinar Fita #01 no Balcão",
			"type": "tape",
		},
		{
			"id": "mesa_arquivo",
			"gx": 11.4,
			"gy": 1.5,
			"visual_gx": 11.4,
			"visual_gy": 1.5,
			"label": "Vasculhar Mesa do Arquivo",
			"type": "key_cache",
		},
		{
			"id": "armario_enf",
			"gx": 1.5,
			"gy": 9.4,
			"visual_gx": 1.5,
			"visual_gy": 9.4,
			"label": "Abrir Armário da Enfermaria",
			"type": "med_cache",
		},
		{
			"id": "caixa_sup",
			"gx": 3.5,
			"gy": 10.5,
			"visual_gx": 3.5,
			"visual_gy": 10.5,
			"label": "Revistar Caixa de Suprimentos",
			"type": "ammo_cache",
		},
		{
			"id": "porta_oeste",
			"gx": 12.2,
			"gy": 6.5,
			"visual_gx": 12.5,
			"visual_gy": 6.5,
			"label": "Porta da Ala Oeste",
			"type": "door",
		},
	]


func _on_game_reset() -> void:
	_sync_from_state()


func _sync_from_state() -> void:
	_player.reset_to_spawn()
	_anomaly.reset_entity()
	_fx_layer.clear_transient()
	_camera.snap_to(_player.position)
	_refresh_world_props()


func _refresh_world_props() -> void:
	var tape_done: bool = bool(GameState.caches["fita_balcao"]["done"])
	if _tape_sprite:
		_tape_sprite.visible = not tape_done

	if _door_sprite:
		if GameState.door_unlocked:
			_door_sprite.texture = _door_open_tex
			_door_sprite.offset = Vector2(-16, -8)
		else:
			_door_sprite.texture = _door_locked_tex
			_door_sprite.offset = Vector2(-16, -29)


func _process(delta: float) -> void:
	_time += delta
	_update_lamp_flicker()
	_fx_layer.step_fx(delta, _player.position)

	if not GameState.game_started or GameState.paused or GameState.inventory_open or GameState.victory or GameState.game_over:
		return

	# Recarga do tambor em progresso
	if GameState.reload_timer > 0.0:
		GameState.reload_timer -= delta
		if GameState.reload_timer <= 0.0:
			GameState.reload_timer = 0.0
			var loaded: int = GameState.consume_reserve_ammo(GameState.drum_cap - GameState.ammo_drum)
			GameState.ammo_drum += loaded
			GameState.request_toast("Tambor carregado (%d/%d)." % [GameState.ammo_drum, GameState.drum_cap], GameState.COL_UI_CYAN, 1.8)
			GameState.emit_signal("player_stats_changed")
			AudioSynth.play("reload", -6.0)

	# Entrada de movimentação e mira
	var in_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	GameState.is_aiming = Input.is_action_pressed("aim")
	if GameState.is_aiming != _was_aiming:
		_was_aiming = GameState.is_aiming
		GameState.emit_signal("player_stats_changed")

	var speed: float = _player.step_simulation(in_vec, GameState.is_aiming, GameState.door_unlocked, delta)

	# Mira cadenciada (Aim Focus)
	var focus_res: Dictionary = AimCombat.update_focus(
		GameState.focus,
		GameState.is_aiming,
		GameState.reload_timer > 0.0,
		speed,
		delta
	)
	GameState.focus = float(focus_res["focus"])
	if bool(focus_res["just_locked"]):
		AudioSynth.play("focus_lock", -9.0)

	# IA da Anomalia ("Eco da Triagem")
	var ai_res: Dictionary = _anomaly.step_ai(_player, GameState.door_unlocked, delta)
	if bool(ai_res["revealed"]):
		GameState.request_toast("A lanterna revelou o Eco da Triagem!", GameState.COL_UI_CRIMSON, 2.2)
	if bool(ai_res["attacked"]):
		_player.trigger_hit_flash()
		_camera.add_trauma(0.65)
		AudioSynth.play("player_hurt", -4.0)
		GameState.apply_damage(AnomalyEntity.ATTACK_DAMAGE)
		if GameState.game_over:
			GameState.request_toast("Miriam caiu na recepção.", GameState.COL_UI_CRIMSON, 6.0)
		else:
			GameState.request_toast("Dano sofrido! Use [Tab] -> Kit de Campo ou mantenha distância.", GameState.COL_UI_CRIMSON, 2.6)

	# Câmera suave + look-ahead + micro-shake
	_camera.update_camera(_player.position, _player.aim_angle, GameState.is_aiming, delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if GameState.inventory_open:
			GameState.toggle_inventory()
			AudioSynth.play("ui_click", -8.0)
		elif GameState.game_started and not GameState.victory and not GameState.game_over:
			GameState.set_paused(not GameState.paused)
			AudioSynth.play("ui_click", -8.0)
		get_viewport().set_input_as_handled()
		return

	if not GameState.game_started:
		return

	if event.is_action_pressed("inventory"):
		GameState.toggle_inventory()
		AudioSynth.play("ui_click", -8.0)
		get_viewport().set_input_as_handled()
		return

	if GameState.paused or GameState.inventory_open or GameState.victory or GameState.game_over:
		return

	if event.is_action_pressed("flashlight"):
		GameState.toggle_flashlight()
		AudioSynth.play("flashlight_click", -7.0)
		GameState.request_toast(
			"Lanterna %s." % ("ligada" if GameState.flashlight_on else "desligada"),
			GameState.COL_UI_TEXT,
			1.4
		)
	elif event.is_action_pressed("interact"):
		_interact_nearest()
	elif event.is_action_pressed("reload"):
		_start_reload()
	elif event.is_action_pressed("fire"):
		_fire_weapon()


func _update_lamp_flicker() -> void:
	var flicker: float = 0.80 + sin(_time * 7.3) * 0.11
	if sin(_time * 31.0) > 0.92:
		flicker -= 0.30
	_lamp_light.energy = clampf(flicker * 1.15, 0.55, 1.35)
	_lamp_light.texture_scale = 0.98 + flicker * 0.10


func _start_reload() -> void:
	if GameState.reload_timer > 0.0:
		return
	if GameState.ammo_drum >= GameState.drum_cap:
		GameState.request_toast("Tambor já completo (6/6).", GameState.COL_UI_MUTED, 1.4)
		return
	if GameState.total_reserve_ammo() <= 0:
		GameState.request_toast("Sem cartuchos .38 de reserva.", GameState.COL_UI_CRIMSON, 2.0)
		AudioSynth.play("empty_click", -8.0)
		return
	GameState.reload_timer = 1.15
	GameState.request_toast("Recarregando tambor...", GameState.COL_UI_TEXT, 1.15)
	AudioSynth.play("ui_rotate", -7.0)


func _fire_weapon() -> void:
	if GameState.reload_timer > 0.0:
		return
	if GameState.ammo_drum <= 0:
		GameState.request_toast("Tambor vazio! Pressione [R] para recarregar.", GameState.COL_UI_CRIMSON, 2.2)
		AudioSynth.play("empty_click", -6.0)
		return

	GameState.ammo_drum -= 1
	var profile: Dictionary = AimCombat.get_shot_profile(GameState.focus)
	var is_crit: bool = bool(profile["is_crit"])
	var damage: int = int(profile["damage"])
	var stagger: float = float(profile["stagger"])

	var spread_rad: float = deg_to_rad(AimCombat.get_spread_degrees(GameState.focus))
	var shot_angle: float = _player.aim_angle + _rng.randf_range(-spread_rad, spread_rad)
	var muzzle_pos: Vector2 = _player.get_muzzle_world_pos()
	var dir := Vector2(cos(shot_angle), sin(shot_angle))

	var max_dist: float = 230.0
	var ray_res: Dictionary = IsoMath.raycast_iso(muzzle_pos, shot_angle, max_dist, GameState.door_unlocked, 4.0)
	var end_pos: Vector2 = ray_res["hit_pos"]
	var wall_dist: float = float(ray_res["distance"])

	var hit_entity: bool = false
	if _anomaly.is_alive():
		var an_center: Vector2 = _anomaly.get_hit_center_iso()
		var to_an: Vector2 = an_center - muzzle_pos
		var proj: float = to_an.dot(dir)
		if proj >= 0.0 and proj <= wall_dist:
			var closest: Vector2 = muzzle_pos + dir * proj
			if closest.distance_to(an_center) <= 11.5:
				hit_entity = true
				end_pos = closest
				var dmg_res: Dictionary = _anomaly.apply_shot_damage(damage, stagger)
				if bool(dmg_res["killed"]):
					GameState.request_toast("Eco da Triagem neutralizado.", GameState.COL_UI_CYAN, 3.0)
					AudioSynth.play("anomaly_dissolve", -4.0)
					_fx_layer.spawn_burst(an_center, 22, PixelArtFactory.ANOMALY_EYE, PixelArtFactory.ANOMALY_CORE, 85.0)
				else:
					GameState.request_toast(
						"FOCO CRÍTICO! -%d HP (Atordoada)" % damage if is_crit else "Impacto: -%d HP" % damage,
						GameState.COL_UI_AMBER if is_crit else GameState.COL_UI_TEXT,
						1.4
					)
					AudioSynth.play("anomaly_hit", -5.0)
					_fx_layer.spawn_burst(
						end_pos,
						12 if is_crit else 6,
						GameState.COL_UI_AMBER if is_crit else PixelArtFactory.ANOMALY_EYE,
						PixelArtFactory.ANOMALY_CORE,
						75.0
					)

	if not hit_entity and bool(ray_res["hit_wall"]):
		_fx_layer.spawn_burst(end_pos, 5, PixelArtFactory.TUNGSTEN, GameState.COL_UI_AMBER, 55.0)

	_anomaly.alert_from_sound(_player.gx, _player.gy)
	_fx_layer.add_tracer(muzzle_pos, end_pos, GameState.COL_UI_AMBER if is_crit else Color("#fff0c4"))
	_player.trigger_muzzle_flash()
	_camera.add_trauma(float(profile["trauma"]))
	GameState.focus = maxf(0.0, GameState.focus - AimCombat.POST_SHOT_PENALTY)
	GameState.emit_signal("player_stats_changed")
	AudioSynth.play("shot_crit" if is_crit else "shot_normal", -4.5)


func get_nearest_interactable() -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = 1.45
	for obj in _interactables:
		var cid: String = String(obj["id"])
		var cache: Dictionary = GameState.caches.get(cid, {})
		if bool(cache.get("done", false)) and String(obj["type"]) != "door":
			continue
		var d: float = Vector2(_player.gx - float(obj["gx"]), _player.gy - float(obj["gy"])).length()
		if d < best_dist:
			best_dist = d
			best = obj.duplicate()
			best["label"] = _dynamic_label_for(obj, cache)
	return best


func _dynamic_label_for(obj: Dictionary, cache: Dictionary) -> String:
	var cid: String = String(obj["id"])
	if cid == "mesa_arquivo":
		var kr: bool = bool(cache.get("key_remaining", false))
		var ar: int = int(cache.get("ammo_remaining", 0))
		if kr and ar > 0:
			return "Vasculhar Mesa do Arquivo"
		if kr:
			return "Pegar Chave da Ala Oeste"
		if ar > 0:
			return "Pegar Cartuchos .38 (%d)" % ar
	elif cid == "caixa_sup":
		var ar2: int = int(cache.get("ammo_remaining", 0))
		if ar2 > 0 and ar2 < 5:
			return "Pegar Cartuchos .38 (%d)" % ar2
	return String(obj["label"])


func get_interactable_screen_pos(obj: Dictionary) -> Vector2:
	var iso: Vector2 = IsoMath.grid_to_iso(float(obj["visual_gx"]), float(obj["visual_gy"]))
	return get_canvas_transform() * (iso + Vector2(0.0, -30.0))


func get_player_muzzle_screen_pos() -> Vector2:
	return get_canvas_transform() * _player.get_aim_origin_world_pos()


func get_player_aim_angle() -> float:
	return _player.aim_angle


func _on_player_footstep(world_pos: Vector2) -> void:
	if _fx_layer != null:
		_fx_layer.spawn_footstep_dust(world_pos)


func _interact_nearest() -> void:
	var obj: Dictionary = get_nearest_interactable()
	if obj.is_empty():
		return
	var cid: String = String(obj["id"])
	var otype: String = String(obj["type"])
	var cache: Dictionary = GameState.caches[cid]

	match otype:
		"tape":
			if int(GameState.try_add_item("fita_01", 1)["added"]) > 0:
				cache["done"] = true
				_refresh_world_props()
				GameState.play_tape_01()
				GameState.request_toast("Coletado: Fita #01 (Voz de Clara) -> Grade 6×4", GameState.COL_UI_AMBER, 3.6)
				AudioSynth.play("tape_play", -5.0)
			else:
				GameState.request_toast("Grade 6×4 cheia! Libere espaço para a Fita #01.", GameState.COL_UI_CRIMSON, 3.0)
				AudioSynth.play("ui_error", -6.0)
		"key_cache":
			var got_key: bool = false
			var got_ammo: int = 0
			if bool(cache["key_remaining"]):
				if int(GameState.try_add_item("chave_ala_oeste", 1)["added"]) > 0:
					cache["key_remaining"] = false
					got_key = true
			if int(cache["ammo_remaining"]) > 0:
				var res_ammo: Dictionary = GameState.try_add_item("municao_38", int(cache["ammo_remaining"]))
				if int(res_ammo["added"]) > 0:
					cache["ammo_remaining"] = int(cache["ammo_remaining"]) - int(res_ammo["added"])
					got_ammo = int(res_ammo["added"])
			cache["done"] = (not bool(cache["key_remaining"])) and int(cache["ammo_remaining"]) <= 0

			if got_key and got_ammo > 0:
				GameState.request_toast("Coletado: Chave da Ala Oeste + %d Cartuchos .38" % got_ammo, GameState.COL_UI_CYAN, 3.6)
				AudioSynth.play("interact", -5.0)
			elif got_key:
				var msg: String = "Coletado: Chave da Ala Oeste (munição restante aguarda espaço)." if int(cache["ammo_remaining"]) > 0 else "Coletado: Chave da Ala Oeste."
				GameState.request_toast(msg, GameState.COL_UI_CYAN, 3.4)
				AudioSynth.play("interact", -5.0)
			elif got_ammo > 0:
				var msg2: String = "Coletado +%d .38, mas a Chave precisa de 1 célula livre!" % got_ammo if bool(cache["key_remaining"]) else "Coletado +%d Cartuchos .38." % got_ammo
				GameState.request_toast(msg2, GameState.COL_UI_AMBER if bool(cache["key_remaining"]) else GameState.COL_UI_CYAN, 3.6)
				AudioSynth.play("interact", -6.0)
			else:
				GameState.request_toast("Grade 6×4 cheia! Libere 1 célula para pegar a Chave da Ala Oeste.", GameState.COL_UI_CRIMSON, 3.2)
				AudioSynth.play("ui_error", -6.0)
		"med_cache":
			if int(GameState.try_add_item("kit_medico", 1)["added"]) > 0:
				cache["done"] = true
				GameState.request_toast("Coletado: Kit de Campo (1×2)", GameState.COL_UI_CYAN, 3.2)
				AudioSynth.play("interact", -5.0)
			else:
				GameState.request_toast("Sem espaço 1×2 na grade 6×4!", GameState.COL_UI_CRIMSON, 2.8)
				AudioSynth.play("ui_error", -6.0)
		"ammo_cache":
			var res: Dictionary = GameState.try_add_item("municao_38", int(cache["ammo_remaining"]))
			if int(res["added"]) > 0:
				cache["ammo_remaining"] = int(cache["ammo_remaining"]) - int(res["added"])
				cache["done"] = int(cache["ammo_remaining"]) <= 0
				GameState.request_toast("Coletado: +%d Cartuchos .38" % int(res["added"]), GameState.COL_UI_CYAN, 3.0)
				AudioSynth.play("interact", -5.0)
			else:
				GameState.request_toast("Sem espaço na grade 6×4!", GameState.COL_UI_CRIMSON, 2.8)
				AudioSynth.play("ui_error", -6.0)
		"door":
			if GameState.has_item("chave_ala_oeste"):
				cache["done"] = true
				GameState.trigger_victory()
				_refresh_world_props()
				GameState.request_toast("Porta da Ala Oeste destrancada! Vertical Slice concluído.", GameState.COL_UI_CYAN, 5.5)
				AudioSynth.play("door_unlock", -4.0)
			else:
				GameState.request_toast("Trancada por dentro. Requer a Chave da Ala Oeste (arquivo).", GameState.COL_UI_AMBER, 3.4)
				AudioSynth.play("door_locked", -5.0)


class _WorldFxLayer extends Node2D:
	var _tracers: Array[Dictionary] = []
	var _particles: Array[Dictionary] = []
	var _dust: Array[Dictionary] = []
	var _rng := RandomNumberGenerator.new()

	func _init() -> void:
		_rng.seed = 77312
		for i in range(38):
			_dust.append({
				"offset": Vector2(_rng.randf_range(-280.0, 280.0), _rng.randf_range(-160.0, 160.0)),
				"vel": Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-6.0, -2.0)),
				"alpha": _rng.randf_range(0.15, 0.42),
			})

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
				"vel": Vector2(cos(ang) * spd, sin(ang) * spd * 0.7 - 10.0),
				"life": _rng.randf_range(0.22, 0.55),
				"col": col_a if (i % 2 == 0) else col_b,
			})

	func spawn_footstep_dust(origin: Vector2) -> void:
		for i in range(3):
			_particles.append({
				"pos": origin + Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-1.5, 1.0)),
				"vel": Vector2(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-10.0, -4.0)),
				"life": _rng.randf_range(0.24, 0.42),
				"col": Color(0.76, 0.74, 0.68, 0.55) if (i % 2 == 0) else Color(0.54, 0.58, 0.68, 0.45),
			})

	func step_fx(delta: float, anchor_pos: Vector2) -> void:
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

		for d in _dust:
			var off: Vector2 = Vector2(d["offset"]) + Vector2(d["vel"]) * delta
			if off.x < -280.0:
				off.x += 560.0
			elif off.x > 280.0:
				off.x -= 560.0
			if off.y < -160.0:
				off.y += 320.0
			elif off.y > 160.0:
				off.y -= 320.0
			d["offset"] = off
		global_position = Vector2.ZERO
		set_meta("anchor", anchor_pos)
		queue_redraw()

	func _draw() -> void:
		var anchor: Vector2 = get_meta("anchor", Vector2.ZERO)
		for d in _dust:
			var pos: Vector2 = (anchor + Vector2(d["offset"])).round()
			draw_rect(Rect2(pos, Vector2(1.0, 1.0)), Color(0.86, 0.90, 0.96, float(d["alpha"]) * 0.35))

		for tr in _tracers:
			draw_line(Vector2(tr["p1"]).round(), Vector2(tr["p2"]).round(), tr["col"], 1.0)

		for pt in _particles:
			draw_rect(Rect2(Vector2(pt["pos"]).round(), Vector2(2.0, 2.0)), pt["col"])
