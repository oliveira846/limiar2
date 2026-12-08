extends Node

var _passed: int = 0
var _failed: int = 0
var _step_frames: Array[int] = []
var _last_noise_r: float = 0.0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _ready() -> void:
	call_deferred("_run_suite")


func _run_suite() -> void:
	print("=== TESTE HEADLESS — VERSAO DE TESTE DO DEPOSITO (preview/warehouse_test) ===")

	# 1. Configuracoes Godot 4.4.1 & Web Single-Threaded
	_assert(ProjectSettings.get_setting("display/window/size/viewport_width") == 640, "viewport 640")
	_assert(ProjectSettings.get_setting("display/window/size/viewport_height") == 360, "viewport 360")
	_assert(ProjectSettings.get_setting("display/window/stretch/mode") == "viewport", "stretch viewport")
	_assert(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter") == 0, "Nearest filter")
	_assert(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel") == true, "pixel snap")
	_assert(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility", "gl_compatibility")

	var presets: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_assert(presets.contains("variant/thread_support=false"), "Web single-threaded")
	_assert(presets.contains("include_filter=\"*.json\""), "include_filter *.json")

	# 2. Instanciacao da cena principal do Deposito
	SfxSynth.set_muted(true)
	var scene_res: PackedScene = load("res://warehouse_preview.tscn") as PackedScene
	_assert(scene_res != null, "warehouse_preview.tscn carregado")
	var w: WarehousePreview = scene_res.instantiate() as WarehousePreview
	add_child(w)
	await get_tree().process_frame

	var p: WarehousePlayer = w.get_player()
	var z: StalkerEnemy = w.get_stalker()
	_assert(p != null and z != null, "Protagonista e Zumbi Stalker instanciados")
	_assert(p.has_normal_map(), "Protagonista usa CanvasTexture + Normal Map")
	_assert(z.has_normal_map(), "Zumbi Stalker usa CanvasTexture + Normal Map")
	_assert(w.get_occludable_props_count() >= 5, "Props altos configurados com wall_occlusion_fade (PREV-002)")

	var nav_reg: NavigationRegion2D = w.get_node("WarehouseNavRegion") as NavigationRegion2D
	_assert(nav_reg != null and nav_reg.navigation_polygon != null and nav_reg.navigation_polygon.get_polygon_count() > 0, "NavigationRegion2D valido com poligonos")
	_assert(z.get_node("NavigationAgent2D") is NavigationAgent2D, "Zumbi Stalker usa NavigationAgent2D (ERR-004)")

	# 3. Passos sincronizados em [1, 5] + ruido menor ao agachar
	_step_frames.clear()
	p.footstep_emitted.connect(func(_pos: Vector2, nr: float, _st: bool) -> void:
		_step_frames.append(p.get_current_frame())
		_last_noise_r = nr
	)
	for _i in range(40):
		p.step_player(Vector2(1.0, 0.2), false, false, 0.03, false)
	_assert(_step_frames.size() >= 2, "Passos emitidos andando (%d)" % _step_frames.size())
	var steps_ok: bool = true
	for sf in _step_frames:
		if sf != 1 and sf != 5:
			steps_ok = false
	_assert(steps_ok, "Passos sincronizados exclusivamente em [1, 5]: %s" % str(_step_frames))
	var walk_noise: float = _last_noise_r

	p.toggle_crouch()
	_step_frames.clear()
	for _i in range(60):
		p.step_player(Vector2(-1.0, 0.0), false, false, 0.03, false)
	_assert(_last_noise_r < walk_noise, "Furtividade reduz raio de ruido (%.1f < %.1f)" % [_last_noise_r, walk_noise])
	p.toggle_crouch()

	# 4. Mira cadenciada (0.85s -> Foco Critico) + Faca sem municao (PREV-004) + Hitstop antes de buffer (ERR-002)
	p.reset_player()
	for _i in range(35):
		p.step_player(Vector2.ZERO, true, false, 0.03, false)
	_assert(p.is_focus_critical(), "Mira cadenciada atinge Foco Critico em <= 1.0s parado")

	# Hitstop guarda antes de consumir input buffer (ERR-002)
	p.ammo_mag = 4
	p.trigger_hitstop(0.10)
	p.queue_fire_input()
	p.step_player(Vector2.ZERO, true, false, 0.03, false)
	_assert(p.ammo_mag == 4, "Hitstop nao consome tiro em buffer prematuramente (ERR-002)")
	for _i in range(5):
		p.step_player(Vector2.ZERO, true, false, 0.03, false)
	_assert(p.ammo_mag == 3, "Tiro em buffer disparado imediatamente apos fim do hitstop")

	# Faca de emergencia com 0 municao (PREV-004)
	p.ammo_mag = 0
	p.ammo_reserve = 0
	p.position = z.position + Vector2(-28.0, 0.0)
	p.aim_angle = 0.0
	var z_hp_before: int = z.hp
	p.queue_knife_input()
	p.step_player(Vector2.ZERO, false, false, 0.03, false)
	_assert(z.hp < z_hp_before, "Faca de emergencia fere o Zumbi Stalker mesmo com 0 municao (PREV-004)")
	_assert(z.ai_state == StalkerEnemy.State.STAGGER, "Faca aplica stagger no Zumbi Stalker")

	# 5. Ajuste pedido pelo criador: Porta Metalica Trancada faz inspecao EM PE (NUNCA agacha/scavenge!)
	p.reset_player()
	p.position = IsoWarehouse.grid_to_iso(4.5, 0.9)
	w.try_interact()
	_assert(not p.is_scavenging, "Porta Metalica Trancada faz inspecao em pe (is_scavenging == false)")
	_assert(not w.is_door_unlocked(), "Porta permanece trancada sem chave")

	# Com chave destranca!
	p.has_door_key = true
	w.try_interact()
	_assert(w.is_door_unlocked() and w.is_victory(), "Com a chave a Porta Metalica destranca e conclui o teste")

	# 6. Audio 100% AudioStreamWAV (zero AudioStreamGenerator)
	var sfx_list: PackedStringArray = SfxSynth.get_registered_sounds()
	_assert(sfx_list.size() >= 20, "SfxSynth possui >= 20 sons WAV pre-sintetizados")
	var all_wav: bool = true
	for sn in sfx_list:
		if not (SfxSynth.get_stream(sn) is AudioStreamWAV):
			all_wav = false
	_assert(all_wav, "100% AudioStreamWAV (zero AudioStreamGenerator)")

	# 7. Inventario tatico 6x4 (toggle, rotacao R sem auto-colisao, max_stack = 12)
	var inv: WarehouseInventoryUI = w.get_node("InventoryLayer/GridInventory6x4") as WarehouseInventoryUI
	_assert(inv != null, "WarehouseInventoryUI 6x4 instanciado")
	_assert(inv.toggle_open() == true, "Inventario 6x4 abre corretamente")
	var added_ammo: int = inv.add_item("municao_38", 14)
	_assert(added_ammo == 14, "add_item particiona pilha respeitando max_stack=12")
	_assert(inv.try_rotate_selected(), "Rotacao R sem auto-colisao no inventario 6x4")
	_assert(inv.toggle_open() == false, "Inventario 6x4 fecha corretamente")

	remove_child(w)
	w.free()
	print("RESULTADO HEADLESS WAREHOUSE TEST: %d passou / %d falhou" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
