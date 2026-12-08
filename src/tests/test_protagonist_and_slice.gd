extends Node

var _passed: int = 0
var _failed: int = 0
var _step_frames_seen: Array[int] = []


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _ready() -> void:
	call_deferred("_run_suite")


func _run_suite() -> void:
	print("=== LIMIAR 2 — SUITE HEADLESS (PROTAGONISTA + VERTICAL SLICE) ===")

	# 1. Configuracao de projeto & Web Single-Threaded
	_assert(ProjectSettings.get_setting("display/window/size/viewport_width") == 640, "viewport_width == 640")
	_assert(ProjectSettings.get_setting("display/window/size/viewport_height") == 360, "viewport_height == 360")
	_assert(ProjectSettings.get_setting("display/window/stretch/mode") == "viewport", "stretch/mode == viewport")
	_assert(ProjectSettings.get_setting("display/window/stretch/aspect") == "keep", "stretch/aspect == keep")
	_assert(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter") == 0, "default_texture_filter == Nearest(0)")
	_assert(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel") == true, "snap_2d_transforms_to_pixel == true")
	_assert(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility", "renderer == gl_compatibility")

	var presets_txt: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_assert(presets_txt.contains("variant/thread_support=false"), "Web single-threaded variant/thread_support=false")
	_assert(presets_txt.contains("include_filter=\"*.json\""), "Web export inclui *.json")

	# 2. Instanciacao da cena principal
	var main_packed: PackedScene = load("res://main.tscn") as PackedScene
	_assert(main_packed != null, "main.tscn carregado")
	var main_node: Node = main_packed.instantiate()
	add_child(main_node)
	await get_tree().process_frame

	var world: ReceptionWorld = main_node.get_node("ReceptionWorld") as ReceptionWorld
	var player: PlayerController = world.get_node("WorldYSort/Miriam") as PlayerController
	var anomaly: AnomalyEntity = world.get_node("WorldYSort/EcoDaTriagem") as AnomalyEntity
	var lamp: PointLight2D = world.get_node("LampTungstenLight") as PointLight2D
	_assert(world != null and player != null and anomaly != null, "Nos principais instanciados")

	# 3. Auditoria da nova Protagonista Ruiva 64x64 + Normal Map 2.5D
	var body_spr: Sprite2D = player.get_node("BodySprite") as Sprite2D
	var cast_shadow: Node2D = player.get_node("CastShadow") as Node2D
	var halo: PointLight2D = player.get_node("PersonalHalo") as PointLight2D
	var flash_cone: PointLight2D = player.get_node("FlashlightCone") as PointLight2D
	var muzzle_light: PointLight2D = player.get_node("MuzzleLight") as PointLight2D

	_assert(body_spr != null, "BodySprite existe")
	_assert(cast_shadow != null, "CastShadow existe")
	_assert(player.has_normal_map(), "Player usa CanvasTexture com Normal Map")
	_assert(body_spr.texture is CanvasTexture, "BodySprite.texture e CanvasTexture")
	if body_spr.texture is CanvasTexture:
		var ct: CanvasTexture = body_spr.texture as CanvasTexture
		_assert(ct.diffuse_texture != null and ct.diffuse_texture.get_size() == Vector2(512, 256), "diffuse_texture 512x256")
		_assert(ct.normal_texture != null and ct.normal_texture.get_size() == Vector2(512, 256), "normal_texture 512x256")
	_assert(body_spr.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "BodySprite filter Nearest")
	_assert(body_spr.offset == Vector2(-32, -60), "BodySprite offset pivo (32, 60)")
	_assert(body_spr.scale == Vector2.ONE, "BodySprite escala 1:1 (zero mixels)")
	_assert(body_spr.region_enabled and body_spr.region_rect.size == Vector2(64, 64), "BodySprite region 64x64")
	_assert(body_spr.material is ShaderMaterial, "hit_flash.gdshader aplicado")

	_assert(halo.height > 0.0 and flash_cone.height > 0.0 and muzzle_light.height > 0.0 and lamp.height > 0.0, "Todas as PointLight2D tem height > 0 para Normal Map 2.5D")

	var meta: Dictionary = player.get_sprite_meta()
	_assert(int(meta.get("palette_count", 0)) == 22, "player_iso.json palette_count == 22")
	_assert(int(meta.get("cell_width", 0)) == 64 and int(meta.get("cell_height", 0)) == 64, "player_iso.json celula 64x64")

	# 4. Direcoes isometricas (SE, SW, NE, NW) + passos sincronizados em [1, 5] + hit_flash
	AudioSynth.set_muted(true)
	_step_frames_seen.clear()
	player.footstep_triggered.connect(func(_pos: Vector2) -> void:
		_step_frames_seen.append(player.get_current_frame())
	)

	# Move para area aberta central (6.5, 5.5) para testar todas as 4 direcoes sem colisao
	player.gx = 6.5
	player.gy = 5.5
	player.position = IsoMath.grid_to_iso(player.gx, player.gy)

	# Caminhada SE (baixo-direita) -> walk_front, flip_h = false
	for _i in range(45):
		player.step_simulation(Vector2(1.0, 0.5), false, false, 0.03)
	_assert(player.get_current_anim() == "walk_front", "SE -> walk_front (got: %s)" % player.get_current_anim())
	_assert(not body_spr.flip_h, "SE -> flip_h false")
	_assert(_step_frames_seen.size() >= 2, "Passos disparados durante caminhada (%d)" % _step_frames_seen.size())
	var all_valid_steps: bool = true
	for sf in _step_frames_seen:
		if sf != 1 and sf != 5:
			all_valid_steps = false
	_assert(all_valid_steps, "Todos os passos disparados exclusivamente nos frames [1, 5]: %s" % str(_step_frames_seen))

	# Caminhada SW (baixo-esquerda) -> walk_front, flip_h = true
	for _i in range(18):
		player.step_simulation(Vector2(-1.0, 0.5), false, false, 0.03)
	_assert(player.get_current_anim() == "walk_front" and body_spr.flip_h, "SW -> walk_front com flip_h=true")

	# Caminhada NE (cima-direita) -> walk_back, flip_h = false
	for _i in range(18):
		player.step_simulation(Vector2(1.0, -0.5), false, false, 0.03)
	_assert(player.get_current_anim() == "walk_back" and (not body_spr.flip_h), "NE -> walk_back com flip_h=false")

	# Caminhada NW (cima-esquerda) -> walk_back, flip_h = true
	for _i in range(18):
		player.step_simulation(Vector2(-1.0, -0.5), false, false, 0.03)
	_assert(player.get_current_anim() == "walk_back" and body_spr.flip_h, "NW -> walk_back com flip_h=true")

	# Posicao nunca entra em parede solida
	_assert(not IsoMath.is_solid_box(player.gx, player.gy, PlayerController.COLLISION_RADIUS, false), "Miriam permanece fora de colisores solidos")

	# Hit flash shader parameter
	player.trigger_hit_flash()
	player.step_simulation(Vector2.ZERO, false, false, 0.016)
	var fm: ShaderMaterial = body_spr.material as ShaderMaterial
	_assert(float(fm.get_shader_parameter("flash_amount")) > 0.5, "hit_flash ativa flash_amount no shader")

	# 5. Mira cadenciada + combate + Audio WAV (zero AudioStreamGenerator)
	_assert(is_equal_approx(AimCombat.CRIT_THRESHOLD, 0.95), "CRIT_THRESHOLD == 0.95")
	var crit_prof: Dictionary = AimCombat.get_shot_profile(0.96)
	_assert(bool(crit_prof["is_crit"]) and int(crit_prof["damage"]) == 52, "Foco critico causa 52 de dano")

	var sounds: PackedStringArray = AudioSynth.get_registered_sounds()
	_assert(sounds.size() >= 15, "AudioSynth possui >= 15 SFX WAV pre-sintetizados")
	var all_wav: bool = true
	for sname in sounds:
		if not (AudioSynth.get_stream(sname) is AudioStreamWAV):
			all_wav = false
	_assert(all_wav, "Todos os sons sao AudioStreamWAV (zero AudioStreamGenerator)")

	# 6. Inventario 6x4 (rotacao sem auto-colisao ERR-007 + cancelamento de drag+rotacao ERR-009)
	GameState.reset_game(true)
	var added_res: Dictionary = GameState.try_add_item("fita_01", 1)
	_assert(int(added_res["added"]) == 1, "Fita #01 adicionada na grade 6x4")
	var kit_uid: int = -1
	for it in GameState.inv_items:
		if String(it["template_id"]) == "kit_medico":
			kit_uid = int(it["uid"])
			break
	_assert(kit_uid > 0, "Kit de Campo 1x2 presente na grade 6x4")
	# Move Kit para borda direita livre (5, 2) -> rotacao 1x2 -> 2x1 deve fazer nudging para (4, 2) sem auto-colisao
	GameState.begin_drag(kit_uid, Vector2.ZERO)
	GameState.update_drag(5, 2)
	_assert(GameState.commit_drag(), "Kit movido para borda direita (5, 2)")
	var rot_res: Dictionary = GameState.try_rotate_item(kit_uid)
	_assert(bool(rot_res.get("ok", false)) and bool(rot_res.get("nudged", false)), "Rotacao R do Kit 1x2 na borda direita usa nudging sem auto-colisao (ERR-007)")
	var kit_before: Dictionary = GameState.get_item_by_uid(kit_uid).duplicate()
	GameState.begin_drag(kit_uid, Vector2.ZERO)
	GameState.try_rotate_item(kit_uid)
	GameState.cancel_drag()
	var kit_after: Dictionary = GameState.get_item_by_uid(kit_uid)
	_assert(bool(kit_after["rotated"]) == bool(kit_before["rotated"]), "cancel_drag restaura rotated original (ERR-009)")

	# 7. Anomalia proximidade de costas mesmo com lanterna acesa (ERR-012)
	anomaly.reset_entity()
	GameState.flashlight_on = true
	player.gx = anomaly.gx - 0.5
	player.gy = anomaly.gy
	player.position = IsoMath.grid_to_iso(player.gx, player.gy)
	player.aim_angle = PI
	anomaly.step_ai(player, false, 0.05)
	_assert(anomaly.ai_state == AnomalyEntity.AiState.ALERTA, "Eco da Triagem detecta proximidade mesmo de costas com lanterna acesa (ERR-012)")

	# 8. Projeção mundo -> viewport sem dupla transformacao (ERR-012)
	var muzzle_scr: Vector2 = world.get_player_muzzle_screen_pos()
	var expected_scr: Vector2 = world.get_canvas_transform() * player.get_aim_origin_world_pos()
	_assert(muzzle_scr.distance_to(expected_scr) < 0.01, "get_player_muzzle_screen_pos usa get_canvas_transform() corretamente")

	remove_child(main_node)
	main_node.free()
	print("RESULTADO HEADLESS: %d passou / %d falhou" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
