class_name WarehouseHud
extends CanvasLayer

signal restart_requested
signal toggle_touch_requested

var _world: Node2D = null
var _player: WarehousePlayer = null
var _stalker: StalkerEnemy = null
var _canvas: _HudDraw = null
var _toast_text: String = ""
var _toast_col: Color = Color("#e8b850")
var _toast_timer: float = 0.0
var touch_ui_enabled: bool = false

# Estado Touch UI isolado (PREV-003)
var _joy_touch_id: int = -1
var _aim_touch_id: int = -1
var _joy_center := Vector2(68, 286)
var _joy_knob := Vector2(68, 286)


func _ready() -> void:
	layer = 10
	_canvas = _HudDraw.new(self)
	_canvas.name = "HudCanvas"
	add_child(_canvas)


func bind_refs(world: Node2D, player: WarehousePlayer, stalker: StalkerEnemy) -> void:
	_world = world
	_player = player
	_stalker = stalker


func show_toast(text: String, col: Color = Color("#f0c85c"), duration: float = 2.6) -> void:
	_toast_text = text
	_toast_col = col
	_toast_timer = duration


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
	if _canvas != null:
		_canvas.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_joy_touch_id = -1
		_aim_touch_id = -1
		_joy_knob = _joy_center
		if _player != null:
			_player.clear_held_inputs()


func _input(event: InputEvent) -> void:
	if _canvas == null or _world == null:
		return
	var vp_size: Vector2 = _canvas.get_viewport_rect().size
	var mm_w: float = 152.0
	var mm_x: float = vp_size.x - mm_w - 8.0
	var btn_y: float = 82.0
	var btn_touch := Rect2(mm_x, btn_y, 48, 16)
	var btn_sound := Rect2(mm_x + 51, btn_y, 48, 16)
	var btn_reset := Rect2(mm_x + 102, btn_y, 50, 16)

	# Botoes clicaveis do topo direito (fiel ao print: TOUCH UI | SOM: ON | REINICIAR)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mp: Vector2 = _canvas.get_viewport().get_mouse_position()
		if btn_touch.has_point(mp):
			touch_ui_enabled = not touch_ui_enabled
			if not touch_ui_enabled and _player != null:
				_joy_touch_id = -1
				_aim_touch_id = -1
				_player.set_touch_move(Vector2.ZERO)
				_player.set_touch_aim(false)
			SfxSynth.play("ui_click", -7.0)
			toggle_touch_requested.emit()
			get_viewport().set_input_as_handled()
			return
		elif btn_sound.has_point(mp):
			SfxSynth.set_muted(not SfxSynth.muted)
			SfxSynth.play("ui_click", -7.0)
			get_viewport().set_input_as_handled()
			return
		elif btn_reset.has_point(mp):
			SfxSynth.play("ui_click", -7.0)
			restart_requested.emit()
			get_viewport().set_input_as_handled()
			return

	# PREV-003: isolamento estrito de eventos ScreenTouch / ScreenDrag quando Touch UI esta ativo
	if touch_ui_enabled and _player != null:
		if event is InputEventScreenTouch:
			var te: InputEventScreenTouch = event as InputEventScreenTouch
			var pos: Vector2 = te.position
			if te.pressed:
				if pos.distance_to(_joy_center) <= 44.0 and _joy_touch_id == -1:
					_joy_touch_id = te.index
					_update_joystick(pos)
					get_viewport().set_input_as_handled()
				elif Rect2(vp_size.x - 116, vp_size.y - 96, 48, 26).has_point(pos):
					_aim_touch_id = te.index
					_player.set_touch_aim(true)
					get_viewport().set_input_as_handled()
				elif Rect2(vp_size.x - 62, vp_size.y - 96, 52, 26).has_point(pos):
					_player.queue_fire_input()
					get_viewport().set_input_as_handled()
				elif Rect2(vp_size.x - 116, vp_size.y - 64, 48, 26).has_point(pos):
					_player.queue_knife_input()
					get_viewport().set_input_as_handled()
				elif Rect2(vp_size.x - 62, vp_size.y - 64, 52, 26).has_point(pos):
					_world.call("try_interact")
					get_viewport().set_input_as_handled()
			else:
				if te.index == _joy_touch_id:
					_joy_touch_id = -1
					_joy_knob = _joy_center
					_player.set_touch_move(Vector2.ZERO)
					get_viewport().set_input_as_handled()
				elif te.index == _aim_touch_id:
					_aim_touch_id = -1
					_player.set_touch_aim(false)
					get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag:
			var de: InputEventScreenDrag = event as InputEventScreenDrag
			if de.index == _joy_touch_id:
				_update_joystick(de.position)
				get_viewport().set_input_as_handled()


func _update_joystick(pos: Vector2) -> void:
	var delta_v: Vector2 = pos - _joy_center
	var clamped: Vector2 = delta_v.limit_length(26.0)
	_joy_knob = _joy_center + clamped
	if _player != null:
		_player.set_touch_move(clamped / 26.0)


class _HudDraw extends Control:
	var _hud: WarehouseHud
	var _font: Font

	func _init(hud: WarehouseHud) -> void:
		_hud = hud
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_font = ThemeDB.fallback_font

	func _draw() -> void:
		if _hud == null or _hud._player == null or _hud._world == null:
			return
		var p: WarehousePlayer = _hud._player
		var z: StalkerEnemy = _hud._stalker
		var vp: Vector2 = get_viewport_rect().size

		# 1. Reticulo de mira cadenciada UNSHADED (no espaco do viewport)
		if p.is_aiming and not bool(_hud._world.call("is_inventory_open")):
			var muzzle_scr: Vector2 = _hud._world.call("world_to_screen", p.get_aim_origin_world())
			var mouse_scr: Vector2 = get_viewport().get_mouse_position()
			var spread_rad: float = deg_to_rad(p.get_spread_deg())
			var dist: float = clampf(muzzle_scr.distance_to(mouse_scr), 28.0, 150.0)
			var crit: bool = p.is_focus_critical()
			var col_line: Color = Color("#f2c44c") if crit else Color(0.58, 0.88, 0.82, 0.72)
			for sgn in [-1.0, 1.0]:
				var a: float = p.aim_angle + sgn * spread_rad
				draw_line(muzzle_scr.round(), (muzzle_scr + Vector2(cos(a), sin(a)) * dist).round(), col_line, 1.0)
			# Reticula convergente no cursor
			var ret_r: float = lerpf(13.0, 3.0, p.focus)
			draw_arc(mouse_scr.round(), ret_r, 0.0, TAU, 16, col_line, 1.0)
			if crit:
				draw_rect(Rect2(mouse_scr.round() - Vector2(1, 1), Vector2(2, 2)), Color("#f2c44c"))

		# 2. Prompt flutuante no mundo ([E] VASCULHAR / [E] PORTA METALICA — fiel ao print!)
		var nearest: Dictionary = _hud._world.call("get_nearest_interactable")
		if not nearest.is_empty() and not bool(_hud._world.call("is_inventory_open")):
			var scr: Vector2 = _hud._world.call("world_to_screen", Vector2(nearest["world_pos"]) + Vector2(0, -54))
			var txt: String = "[E] %s" % String(nearest["label"])
			var tw: float = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			var bx: float = roundf(scr.x - tw * 0.5)
			var by: float = roundf(scr.y)
			draw_rect(Rect2(bx - 4, by - 11, tw + 8, 14), Color(0.05, 0.07, 0.11, 0.82))
			draw_string(_font, Vector2(bx, by), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#f2d06b"))

		# Barra de progresso de scavenge (somente ao vasculhar estante/caixa — NUNCA na porta!)
		var scav_prog: float = float(_hud._world.call("get_scavenge_progress"))
		if scav_prog > 0.0:
			var pscr: Vector2 = _hud._world.call("world_to_screen", p.position + Vector2(0, -56))
			draw_rect(Rect2(pscr.x - 24, pscr.y, 48, 6), Color(0.05, 0.07, 0.12, 0.90))
			draw_rect(Rect2(pscr.x - 23, pscr.y + 1, roundf(46.0 * scav_prog), 4), Color("#e8b048"))

		# 3. Painel Topo Esquerdo: HP/100 + Barra + Postura (fiel ao print!)
		draw_rect(Rect2(8, 8, 114, 34), Color(0.06, 0.08, 0.13, 0.86))
		draw_rect(Rect2(8, 8, 114, 34), Color("#36455f"), false, 1.0)
		var hp_ratio: float = clampf(float(p.hp) / float(p.max_hp), 0.0, 1.0)
		var hp_col: Color = Color("#66d9b8") if hp_ratio > 0.55 else (Color("#e8b048") if hp_ratio > 0.30 else Color("#d9404a"))
		# Coracao pixel art simples
		draw_rect(Rect2(14, 14, 3, 3), hp_col)
		draw_rect(Rect2(18, 14, 3, 3), hp_col)
		draw_rect(Rect2(15, 16, 5, 3), hp_col)
		draw_rect(Rect2(16, 19, 3, 1), hp_col)
		draw_string(_font, Vector2(26, 21), "%d/%d" % [p.hp, p.max_hp], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e4ebf7"))
		draw_rect(Rect2(14, 26, 100, 5), Color("#151c29"))
		draw_rect(Rect2(14, 26, roundf(100.0 * hp_ratio), 5), hp_col)

		var status_txt: String = ""
		var status_col := Color("#8aa0bc")
		if p.reload_timer > 0.0:
			status_txt = "RECARREGANDO..."
			status_col = Color("#e8b048")
		elif p.is_focus_critical():
			status_txt = "FOCO CRÍTICO 2×"
			status_col = Color("#f2c44c")
		elif p.is_crouching:
			status_txt = "FURTIVO (BAIXO RUÍDO)"
			status_col = Color("#66d9b8")
		elif p.has_door_key:
			status_txt = "CHAVE DA PORTA OK"
			status_col = Color("#f2c44c")
		if status_txt != "":
			draw_string(_font, Vector2(14, 39), status_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, status_col)

		# 4. Painel Topo Direito: Minimapa + [TOUCH UI] [SOM: ON] [REINICIAR] (fiel ao print!)
		var mm_w: float = 152.0
		var mm_h: float = 70.0
		var mm_x: float = vp.x - mm_w - 8.0
		var mm_y: float = 8.0
		draw_rect(Rect2(mm_x, mm_y, mm_w, mm_h), Color(0.06, 0.08, 0.13, 0.88))
		draw_rect(Rect2(mm_x, mm_y, mm_w, mm_h), Color("#465878"), false, 1.0)
		var inner := Rect2(mm_x + 6, mm_y + 6, mm_w - 12, mm_h - 12)
		draw_rect(inner, Color("#0d1320"))
		draw_rect(inner, Color("#29364e"), false, 1.0)

		# Porta metalica na borda norte (dourada!)
		var door_mx: float = inner.position.x + (4.5 / float(IsoWarehouse.MAP_COLS)) * inner.size.x
		draw_rect(Rect2(door_mx - 6, inner.position.y - 1, 12, 2), Color("#66d9b8") if bool(_hud._world.call("is_door_unlocked")) else Color("#e8a838"))

		# Obstaculos cinza-azulado no minimapa
		for ob in IsoWarehouse.OBSTACLES:
			var ox: float = inner.position.x + (float(ob["gx"]) / float(IsoWarehouse.MAP_COLS)) * inner.size.x
			var oy: float = inner.position.y + (float(ob["gy"]) / float(IsoWarehouse.MAP_ROWS)) * inner.size.y
			draw_rect(Rect2(roundf(ox) - 2, roundf(oy) - 2, 4, 4), Color("#465874"))

		# Pontos de vasculhar restantes em ambar
		var spots: Array = _hud._world.call("get_scavenge_spots")
		for sp in spots:
			if not bool(sp["looted"]):
				var sx: float = inner.position.x + (float(sp["gx"]) / float(IsoWarehouse.MAP_COLS)) * inner.size.x
				var sy: float = inner.position.y + (float(sp["gy"]) / float(IsoWarehouse.MAP_ROWS)) * inner.size.y
				draw_rect(Rect2(roundf(sx) - 2, roundf(sy) - 2, 4, 4), Color("#e8a838"))

		# Zumbi Stalker em vermelho
		if z != null and z.is_alive():
			var zg: Vector2 = IsoWarehouse.iso_to_grid(z.position)
			var zx: float = inner.position.x + (zg.x / float(IsoWarehouse.MAP_COLS)) * inner.size.x
			var zy: float = inner.position.y + (zg.y / float(IsoWarehouse.MAP_ROWS)) * inner.size.y
			draw_rect(Rect2(roundf(zx) - 2, roundf(zy) - 2, 4, 4), Color("#e04850"))

		# Protagonista em ciano + vetor da lanterna
		var px_m: float = inner.position.x + (p.gx / float(IsoWarehouse.MAP_COLS)) * inner.size.x
		var py_m: float = inner.position.y + (p.gy / float(IsoWarehouse.MAP_ROWS)) * inner.size.y
		draw_rect(Rect2(roundf(px_m) - 2, roundf(py_m) - 2, 5, 5), Color("#70e6ff"))

		# Botoes logo abaixo do minimapa
		var by_b: float = mm_y + mm_h + 4.0
		_draw_btn(Rect2(mm_x, by_b, 48, 16), "TOUCH UI", _hud.touch_ui_enabled)
		_draw_btn(Rect2(mm_x + 51, by_b, 48, 16), "SOM: OFF" if SfxSynth.muted else "SOM: ON", not SfxSynth.muted)
		_draw_btn(Rect2(mm_x + 102, by_b, 50, 16), "REINICIAR", false)

		# 5. Painel Base Esquerdo: Municao + Cura + Barra de controles (fiel ao print!)
		var bot_y: float = vp.y - 36.0
		draw_rect(Rect2(8, bot_y, 386, 30), Color(0.06, 0.08, 0.13, 0.88))
		draw_rect(Rect2(8, bot_y, 386, 30), Color("#36455f"), false, 1.0)
		var ammo_txt: String = "BALAS %d/%d | %02d" % [p.ammo_mag, p.mag_cap, p.ammo_reserve]
		draw_string(_font, Vector2(14, bot_y + 12), ammo_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#f2c44c"))
		draw_string(_font, Vector2(118, bot_y + 12), "[Q] CURA x%d" % p.medkits, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#66d9b8") if p.medkits > 0 else Color("#6e7e94"))
		draw_string(_font, Vector2(210, bot_y + 12), "TESTE ISOLADO (preview/warehouse_test)", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#8aa0bc"))
		draw_string(_font, Vector2(14, bot_y + 24), "WASD MOVER | SHIFT CORRER | C FURTIVO | RMB MIRAR | LMB TIRO | V FACA | R REC | E PEGAR | TAB INV", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#c8d4e8"))

		# 6. Toast de feedback (centralizado entre a barra de HP e o minimapa, sem sobrepor)
		if _hud._toast_timer > 0.0 and _hud._toast_text != "":
			var tw2: float = _font.get_string_size(_hud._toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			var safe_cx: float = (130.0 + (vp.x - 166.0)) * 0.5
			var tx: float = roundf(safe_cx - tw2 * 0.5)
			var ty: float = 20.0
			draw_rect(Rect2(tx - 6, ty - 10, tw2 + 12, 15), Color(0.05, 0.07, 0.12, 0.90))
			draw_rect(Rect2(tx - 6, ty - 10, tw2 + 12, 15), _hud._toast_col, false, 1.0)
			draw_string(_font, Vector2(tx, ty), _hud._toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, _hud._toast_col)

		# 7. Touch UI overlay quando ativado
		if _hud.touch_ui_enabled:
			draw_arc(_hud._joy_center, 30.0, 0.0, TAU, 24, Color(0.45, 0.65, 0.85, 0.55), 1.5)
			draw_circle(_hud._joy_knob, 10.0, Color(0.45, 0.85, 0.78, 0.65))
			_draw_btn(Rect2(vp.x - 116, vp.y - 96, 48, 26), "MIRAR", p._touch_aim_held)
			_draw_btn(Rect2(vp.x - 62, vp.y - 96, 52, 26), "TIRO", false)
			_draw_btn(Rect2(vp.x - 116, vp.y - 64, 48, 26), "FACA", false)
			_draw_btn(Rect2(vp.x - 62, vp.y - 64, 52, 26), "PEGAR", false)

		# 8. Overlay de Vitoria / Game Over
		if bool(_hud._world.call("is_victory")):
			draw_rect(Rect2(0, 0, vp.x, vp.y), Color(0.02, 0.04, 0.07, 0.72))
			draw_rect(Rect2(vp.x * 0.5 - 150, vp.y * 0.5 - 42, 300, 84), Color("#0c121e"))
			draw_rect(Rect2(vp.x * 0.5 - 150, vp.y * 0.5 - 42, 300, 84), Color("#66d9b8"), false, 1.0)
			draw_string(_font, Vector2(vp.x * 0.5 - 126, vp.y * 0.5 - 14), "PORTA METÁLICA DESTRANCADA!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#66d9b8"))
			draw_string(_font, Vector2(vp.x * 0.5 - 126, vp.y * 0.5 + 8), "Versão de teste do Depósito concluída.", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#dce4f2"))
			draw_string(_font, Vector2(vp.x * 0.5 - 126, vp.y * 0.5 + 26), "Clique em [REINICIAR] no topo direito para jogar novamente.", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#e8b048"))
		elif p.hp <= 0:
			draw_rect(Rect2(0, 0, vp.x, vp.y), Color(0.08, 0.02, 0.03, 0.75))
			draw_rect(Rect2(vp.x * 0.5 - 140, vp.y * 0.5 - 38, 280, 76), Color("#140b10"))
			draw_rect(Rect2(vp.x * 0.5 - 140, vp.y * 0.5 - 38, 280, 76), Color("#d9404a"), false, 1.0)
			draw_string(_font, Vector2(vp.x * 0.5 - 92, vp.y * 0.5 - 10), "VOCÊ FOI ABATIDA", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#d9404a"))
			draw_string(_font, Vector2(vp.x * 0.5 - 118, vp.y * 0.5 + 16), "Clique em [REINICIAR] no topo direito para tentar de novo.", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#e4d6d8"))

	func _draw_btn(r: Rect2, label: String, active: bool) -> void:
		draw_rect(r, Color("#182b34") if active else Color(0.07, 0.10, 0.16, 0.90))
		draw_rect(r, Color("#66d9b8") if active else Color("#465878"), false, 1.0)
		var tw: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(_font, Vector2(r.position.x + (r.size.x - tw) * 0.5, r.position.y + r.size.y * 0.68), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#66d9b8") if active else Color("#dce4f2"))
