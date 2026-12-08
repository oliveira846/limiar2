class_name HudUI
extends CanvasLayer

var _world: ReceptionWorld = null
var _crt_overlay: ColorRect = null
var _canvas: _HudCanvas = null

var _subtitle_speaker: String = ""
var _subtitle_text: String = ""
var _subtitle_timer: float = 0.0

var _toast_text: String = ""
var _toast_color: Color = GameState.COL_UI_CYAN
var _toast_timer: float = 0.0

var _time: float = 0.0


func _ready() -> void:
	layer = 10
	_setup_crt_overlay()

	_canvas = _HudCanvas.new(self)
	_canvas.name = "HudCanvas"
	add_child(_canvas)

	GameState.subtitle_requested.connect(_on_subtitle_requested)
	GameState.toast_requested.connect(_on_toast_requested)
	GameState.game_state_changed.connect(_on_state_changed)
	GameState.player_stats_changed.connect(_on_state_changed)
	GameState.game_reset.connect(_on_game_reset)
	_sync_mouse_filter()


func bind_world(world: ReceptionWorld) -> void:
	_world = world


func _setup_crt_overlay() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = dot(uv, uv);
	float vig = smoothstep(0.18, 0.72, dist) * 0.42;
	float scan = sin(UV.y * 360.0 * 3.14159265) * 0.025;
	COLOR = vec4(0.02, 0.03, 0.05, clamp(vig + scan, 0.0, 0.55));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader

	_crt_overlay = ColorRect.new()
	_crt_overlay.name = "VignetteOverlay"
	_crt_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crt_overlay.material = mat
	add_child(_crt_overlay)


func _on_subtitle_requested(speaker: String, text: String, duration: float) -> void:
	_subtitle_speaker = speaker
	_subtitle_text = text
	_subtitle_timer = duration


func _on_toast_requested(text: String, color: Color, duration: float) -> void:
	_toast_text = text
	_toast_color = color
	_toast_timer = duration


func _on_state_changed() -> void:
	_sync_mouse_filter()
	if _canvas:
		_canvas.queue_redraw()


func _on_game_reset() -> void:
	_subtitle_timer = 0.0
	_toast_timer = 0.0
	_sync_mouse_filter()
	if _canvas:
		_canvas.queue_redraw()


func _sync_mouse_filter() -> void:
	if _canvas == null:
		return
	var blocking: bool = (not GameState.game_started) or GameState.paused or GameState.victory or GameState.game_over
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP if blocking else Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	if _subtitle_timer > 0.0:
		_subtitle_timer = maxf(0.0, _subtitle_timer - delta)
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
	if _canvas:
		_canvas.queue_redraw()


class _HudCanvas extends Control:
	var _hud: HudUI
	var _font: Font

	func _init(hud: HudUI) -> void:
		_hud = hud
		set_anchors_preset(Control.PRESET_FULL_RECT)
		_font = ThemeDB.fallback_font

	func _get_modal_buttons() -> Array[Dictionary]:
		if not GameState.game_started:
			return [
				{"id": "start", "label": "INICIAR INVESTIGAÇÃO", "rect": Rect2(226, 224, 188, 24)},
				{"id": "mute", "label": "ÁUDIO: MUDO" if AudioSynth.muted else "ÁUDIO: LIGADO", "rect": Rect2(246, 256, 148, 20)},
			]
		if GameState.paused:
			return [
				{"id": "resume", "label": "RETOMAR", "rect": Rect2(240, 142, 160, 22)},
				{"id": "mute", "label": "ÁUDIO: MUDO" if AudioSynth.muted else "ÁUDIO: LIGADO", "rect": Rect2(240, 170, 160, 22)},
				{"id": "restart", "label": "REINICIAR RECEPÇÃO", "rect": Rect2(240, 198, 160, 22)},
				{"id": "title", "label": "TELA INICIAL", "rect": Rect2(240, 226, 160, 22)},
			]
		if GameState.victory:
			return [
				{"id": "restart", "label": "REINICIAR VERTICAL SLICE", "rect": Rect2(220, 224, 200, 24)},
			]
		if GameState.game_over:
			return [
				{"id": "restart", "label": "TENTAR NOVAMENTE", "rect": Rect2(230, 208, 180, 24)},
			]
		return []

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				var m_pos: Vector2 = get_viewport().get_mouse_position()
				for btn in _get_modal_buttons():
					var rect: Rect2 = btn["rect"]
					if rect.has_point(m_pos):
						_handle_modal_button(String(btn["id"]))
						accept_event()
						return

	func _handle_modal_button(bid: String) -> void:
		match bid:
			"start":
				GameState.start_game()
				AudioSynth.start_ambient()
				AudioSynth.play("ui_click", -6.0)
			"resume":
				GameState.set_paused(false)
				AudioSynth.play("ui_click", -7.0)
			"mute":
				AudioSynth.set_muted(not AudioSynth.muted)
				if not AudioSynth.muted:
					AudioSynth.play("ui_click", -7.0)
				queue_redraw()
			"restart":
				GameState.reset_game(true)
				AudioSynth.start_ambient()
				AudioSynth.play("ui_click", -6.0)
			"title":
				AudioSynth.stop_ambient()
				GameState.reset_game(false)
				AudioSynth.play("ui_click", -7.0)

	func _draw() -> void:
		if not GameState.game_started:
			_draw_title_screen()
			return

		_draw_gameplay_hud()

		if GameState.paused:
			_draw_pause_menu()
		elif GameState.victory:
			_draw_victory_screen()
		elif GameState.game_over:
			_draw_gameover_screen()

	func _draw_gameplay_hud() -> void:
		var m_pos: Vector2 = get_viewport().get_mouse_position()

		# Superior esquerdo: Telemetria + Barra de Foco + Lanterna
		draw_rect(Rect2(8, 8, 232, 26), Color(0.05, 0.06, 0.09, 0.84))
		draw_rect(Rect2(8, 8, 232, 26), GameState.COL_UI_BORDER, false, 1.0)
		_txt(Vector2(14, 18), "SANTA ÁUREA // RECEPÇÃO", 8, GameState.COL_UI_MUTED)
		_txt(
			Vector2(166, 18),
			"LUZ: ON" if GameState.flashlight_on else "LUZ: OFF",
			8,
			GameState.COL_UI_AMBER if GameState.flashlight_on else GameState.COL_UI_MUTED
		)

		var focus_pct: int = int(round(GameState.focus * 100.0))
		draw_rect(Rect2(14, 24, 114, 4), Color("#182030"))
		var f_col: Color = GameState.COL_UI_AMBER if GameState.focus >= AimCombat.CRIT_THRESHOLD else (GameState.COL_UI_CYAN if GameState.focus >= AimCombat.STABLE_THRESHOLD else GameState.COL_UI_TEXT)
		draw_rect(Rect2(14, 24, roundf(114.0 * GameState.focus), 4), f_col)
		_txt(Vector2(134, 29), "FOCO %d%%" % focus_pct, 8, GameState.COL_UI_AMBER if GameState.focus >= AimCombat.CRIT_THRESHOLD else GameState.COL_UI_TEXT)

		# Superior direito: Pistas & Chave
		draw_rect(Rect2(640 - 156, 8, 148, 24), Color(0.05, 0.06, 0.09, 0.84))
		draw_rect(Rect2(640 - 156, 8, 148, 24), GameState.COL_UI_BORDER, false, 1.0)
		var has_tape: bool = GameState.has_item("fita_01")
		var has_key: bool = GameState.has_item("chave_ala_oeste")
		_txt(Vector2(640 - 148, 23), "■ FITA #01" if has_tape else "□ FITA #01", 8, GameState.COL_UI_CYAN if has_tape else GameState.COL_UI_MUTED)
		_txt(Vector2(640 - 74, 23), "■ CHAVE" if has_key else "□ CHAVE", 8, GameState.COL_UI_AMBER if has_key else GameState.COL_UI_MUTED)

		# Inferior esquerdo: Monitor ECG Signalis
		var hp_ratio: float = float(GameState.hp) / float(GameState.max_hp)
		var ecg_col: Color = GameState.COL_UI_CYAN if hp_ratio > 0.65 else (GameState.COL_UI_AMBER if hp_ratio > 0.34 else GameState.COL_UI_CRIMSON)
		var ecg_label: String = "ESTÁVEL" if hp_ratio > 0.65 else ("TENSÃO" if hp_ratio > 0.34 else "CRÍTICO")
		draw_rect(Rect2(8, 360 - 44, 134, 36), Color(0.05, 0.06, 0.09, 0.88))
		draw_rect(Rect2(8, 360 - 44, 134, 36), GameState.COL_UI_BORDER, false, 1.0)
		_txt(Vector2(14, 360 - 31), "ECG: %s" % ecg_label, 8, ecg_col)
		_txt(Vector2(114, 360 - 31), "%d" % GameState.hp, 8, GameState.COL_UI_TEXT)

		var speed_mul: float = 1.0 if hp_ratio > 0.65 else (1.5 if hp_ratio > 0.34 else 2.2)
		var prev_pt := Vector2(14.0, 360.0 - 18.0)
		for i in range(2, 120, 2):
			var phase: float = fposmod(float(i) / 118.0 + _hud._time * 0.65 * speed_mul, 1.0)
			var dy: float = 0.0
			if phase > 0.42 and phase < 0.47:
				dy = -4.0
			elif phase >= 0.47 and phase < 0.51:
				dy = 7.0
			elif phase >= 0.51 and phase < 0.55:
				dy = -8.0
			elif phase >= 0.55 and phase < 0.60:
				dy = 3.0
			var cur_pt := Vector2(14.0 + float(i), 360.0 - 18.0 + dy)
			draw_line(prev_pt, cur_pt, ecg_col, 1.0)
			prev_pt = cur_pt

		# Inferior direito: Tambor .38 + Recarga
		draw_rect(Rect2(640 - 134, 360 - 44, 126, 36), Color(0.05, 0.06, 0.09, 0.88))
		draw_rect(Rect2(640 - 134, 360 - 44, 126, 36), GameState.COL_UI_BORDER, false, 1.0)

		var cx: float = 640.0 - 114.0
		var cy: float = 360.0 - 26.0
		draw_rect(Rect2(cx - 10, cy - 10, 20, 20), Color("#222938"))
		draw_rect(Rect2(cx - 10, cy - 10, 20, 20), GameState.COL_UI_BORDER, false, 1.0)
		for i in range(6):
			var a: float = (float(i) / 6.0) * TAU - PI * 0.5
			var bx: float = roundf(cx + cos(a) * 6.0)
			var by: float = roundf(cy + sin(a) * 6.0)
			var chamber_col: Color = GameState.COL_UI_AMBER if i < GameState.ammo_drum else Color("#0d111a")
			draw_rect(Rect2(bx - 1, by - 1, 3, 3), chamber_col)

		_txt(Vector2(640 - 94, 360 - 27), ".38  %d/%d" % [GameState.ammo_drum, GameState.drum_cap], 9, GameState.COL_UI_TEXT if GameState.ammo_drum > 0 else GameState.COL_UI_CRIMSON)
		if GameState.reload_timer > 0.0:
			var prog: float = 1.0 - clampf(GameState.reload_timer / 1.15, 0.0, 1.0)
			draw_rect(Rect2(640 - 94, 360 - 18, 76, 4), Color("#182030"))
			draw_rect(Rect2(640 - 94, 360 - 18, roundf(76.0 * prog), 4), GameState.COL_UI_AMBER)
		else:
			_txt(Vector2(640 - 94, 360 - 14), "RES: %d  [TAB]" % GameState.total_reserve_ammo(), 8, GameState.COL_UI_MUTED)

		# Retículo dinâmico & Prompt [E] (ocultos se inventário/pausa aberto)
		if not GameState.inventory_open and not GameState.paused and not GameState.victory and not GameState.game_over:
			_draw_reticle(m_pos)
			_draw_interact_prompt()

		# Legenda investigativa (Fita #01) ou Toast
		if _hud._subtitle_timer > 0.0:
			var sub_rect := Rect2(146, 360 - 58, 640 - 292, 50)
			draw_rect(sub_rect, Color(0.04, 0.05, 0.07, 0.94))
			draw_rect(sub_rect, GameState.COL_UI_AMBER, false, 1.0)
			_txt(Vector2(sub_rect.position.x + 8, sub_rect.position.y + 12), "▶ %s" % _hud._subtitle_speaker, 8, GameState.COL_UI_AMBER)
			var wrapped: Array[String] = _wrap_text(_hud._subtitle_text, 54)
			for i in range(mini(2, wrapped.size())):
				_txt(Vector2(sub_rect.position.x + 8, sub_rect.position.y + 26 + float(i * 12)), wrapped[i], 8, GameState.COL_UI_TEXT)
		elif _hud._toast_timer > 0.0:
			var tw: float = minf(356.0, float(_hud._toast_text.length()) * 5.2 + 18.0)
			var tx: float = roundf((640.0 - tw) * 0.5)
			var t_rect := Rect2(tx, 360 - 30, tw, 18)
			draw_rect(t_rect, Color(0.05, 0.06, 0.09, 0.92))
			draw_rect(t_rect, _hud._toast_color, false, 1.0)
			_txt(Vector2(tx + 8, 360 - 17), _hud._toast_text, 8, _hud._toast_color)

	func _draw_reticle(m_pos: Vector2) -> void:
		var mx: float = roundf(m_pos.x)
		var my: float = roundf(m_pos.y)
		if not GameState.is_aiming:
			var col := Color(0.87, 0.89, 0.94, 0.70)
			draw_rect(Rect2(mx - 3, my, 2, 1), col)
			draw_rect(Rect2(mx + 2, my, 2, 1), col)
			draw_rect(Rect2(mx, my - 3, 1, 2), col)
			draw_rect(Rect2(mx, my + 2, 1, 2), col)
			return

		var spread_rad: float = deg_to_rad(AimCombat.get_spread_degrees(GameState.focus))
		var crit: bool = GameState.focus >= AimCombat.CRIT_THRESHOLD
		var col: Color = GameState.COL_UI_AMBER if crit else (GameState.COL_UI_CYAN if GameState.focus >= AimCombat.STABLE_THRESHOLD else GameState.COL_UI_TEXT)

		if _hud._world:
			var p_scr: Vector2 = _hud._world.get_player_muzzle_screen_pos()
			var ang: float = _hud._world.get_player_aim_angle()
			var dist: float = clampf(m_pos.distance_to(p_scr), 32.0, 180.0)
			var line_col := Color(0.91, 0.66, 0.22, 0.55) if crit else Color(0.40, 0.85, 0.72, 0.35)
			draw_line(p_scr.round(), (p_scr + Vector2(cos(ang - spread_rad), sin(ang - spread_rad)) * dist).round(), line_col, 1.0)
			draw_line(p_scr.round(), (p_scr + Vector2(cos(ang + spread_rad), sin(ang + spread_rad)) * dist).round(), line_col, 1.0)

		var gap: float = roundf(3.0 + (1.0 - GameState.focus) * 14.0)
		# Cantoneiras convergentes
		draw_rect(Rect2(mx - gap - 3, my - gap - 1, 4, 1), col)
		draw_rect(Rect2(mx - gap - 1, my - gap - 3, 1, 4), col)
		draw_rect(Rect2(mx + gap, my - gap - 1, 4, 1), col)
		draw_rect(Rect2(mx + gap + 1, my - gap - 3, 1, 4), col)
		draw_rect(Rect2(mx - gap - 3, my + gap + 1, 4, 1), col)
		draw_rect(Rect2(mx - gap - 1, my + gap, 1, 4), col)
		draw_rect(Rect2(mx + gap, my + gap + 1, 4, 1), col)
		draw_rect(Rect2(mx + gap + 1, my + gap, 1, 4), col)

		if crit:
			draw_rect(Rect2(mx, my, 1, 1), GameState.COL_UI_AMBER)
			_txt(Vector2(mx + 10, my - 8), "FOCO CRÍTICO", 8, GameState.COL_UI_AMBER)

	func _draw_interact_prompt() -> void:
		if _hud._world == null:
			return
		var near: Dictionary = _hud._world.get_nearest_interactable()
		if near.is_empty():
			return
		var scr: Vector2 = _hud._world.get_interactable_screen_pos(near)
		var label: String = "[E] %s" % String(near["label"])
		var tw: float = float(label.length()) * 5.4 + 12.0
		var bx: float = clampf(roundf(scr.x - tw * 0.5), 8.0, 640.0 - tw - 8.0)
		var by: float = clampf(roundf(scr.y), 38.0, 290.0)
		var rect := Rect2(bx, by, tw, 15)
		draw_rect(rect, Color(0.05, 0.06, 0.09, 0.92))
		draw_rect(rect, GameState.COL_UI_AMBER, false, 1.0)
		_txt(Vector2(bx + 6, by + 11), label, 8, GameState.COL_UI_AMBER)

	func _draw_title_screen() -> void:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.04, 0.06, 0.90))
		var box := Rect2(88, 54, 464, 246)
		draw_rect(box, GameState.COL_UI_PANEL)
		draw_rect(box, GameState.COL_UI_BORDER, false, 1.0)
		draw_rect(Rect2(box.position.x + 1, box.position.y + 1, box.size.x - 2, 24), Color("#141b29"))

		_txt(Vector2(box.position.x + 14, box.position.y + 17), "ARQUIVO FORENSE // SANTA ÁUREA", 9, GameState.COL_UI_CYAN)
		_txt(Vector2(box.position.x + 172, box.position.y + 56), "LIMIAR 2", 22, GameState.COL_UI_AMBER)
		_txt(Vector2(box.position.x + 122, box.position.y + 76), "RECEPÇÃO DO SANATÓRIO & HOTEL SANTA ÁUREA", 9, GameState.COL_UI_TEXT)
		_txt(Vector2(box.position.x + 76, box.position.y + 104), "\"Uma fita cassete com a voz de Clara. Uma ala apagada dos registros.\"", 8, GameState.COL_UI_MUTED)

		draw_rect(Rect2(box.position.x + 28, box.position.y + 122, box.size.x - 56, 38), Color("#0e131e"))
		draw_rect(Rect2(box.position.x + 28, box.position.y + 122, box.size.x - 56, 38), Color("#232c3d"), false, 1.0)
		_txt(Vector2(box.position.x + 38, box.position.y + 137), "WASD: Mover  |  RMB / Shift: Mirar (Foco)  |  LMB / Espaço: Atirar", 8, GameState.COL_UI_TEXT)
		_txt(Vector2(box.position.x + 38, box.position.y + 152), "E: Interagir  |  F: Lanterna  |  Tab / I: Grade 6×4  |  R: Recarregar / Girar", 8, GameState.COL_UI_MUTED)

		_draw_modal_buttons()

	func _draw_pause_menu() -> void:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.04, 0.06, 0.78))
		var box := Rect2(204, 96, 232, 168)
		draw_rect(box, GameState.COL_UI_PANEL)
		draw_rect(box, GameState.COL_UI_BORDER, false, 1.0)
		_txt(Vector2(box.position.x + 74, box.position.y + 24), "PAUSA // TERMINAL", 10, GameState.COL_UI_AMBER)
		_draw_modal_buttons()

	func _draw_victory_screen() -> void:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.05, 0.06, 0.80))
		var box := Rect2(130, 92, 380, 174)
		draw_rect(box, GameState.COL_UI_PANEL)
		draw_rect(box, GameState.COL_UI_CYAN, false, 1.0)
		_txt(Vector2(box.position.x + 48, box.position.y + 30), "ALA OESTE LIBERADA — VERTICAL SLICE CONCLUÍDO", 10, GameState.COL_UI_CYAN)
		_txt(Vector2(box.position.x + 28, box.position.y + 60), "Miriam atravessou a recepção de Santa Áurea com a chave física.", 8, GameState.COL_UI_TEXT)
		_txt(Vector2(box.position.x + 28, box.position.y + 82), "Fita #01: %s   |   Eco da Triagem: %s   |   HP: %d/%d" % [
			"OUVIDA" if GameState.tape_01_played else ("COLETADA" if GameState.tape_01_collected else "NÃO ENCONTRADA"),
			"NEUTRALIZADO" if GameState.anomaly_dissolved else "EVADIDO",
			GameState.hp,
			GameState.max_hp
		], 8, GameState.COL_UI_AMBER)
		_draw_modal_buttons()

	func _draw_gameover_screen() -> void:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.06, 0.02, 0.03, 0.84))
		var box := Rect2(170, 114, 300, 134)
		draw_rect(box, Color("#10080c"))
		draw_rect(box, GameState.COL_UI_CRIMSON, false, 1.0)
		_txt(Vector2(box.position.x + 62, box.position.y + 34), "SINAL VITAL INTERROMPIDO", 11, GameState.COL_UI_CRIMSON)
		_txt(Vector2(box.position.x + 42, box.position.y + 62), "A recepção de Santa Áurea silenciou o registro da Miriam.", 8, GameState.COL_UI_TEXT)
		_draw_modal_buttons()

	func _draw_modal_buttons() -> void:
		var m_pos: Vector2 = get_viewport().get_mouse_position()
		for btn in _get_modal_buttons():
			var rect: Rect2 = btn["rect"]
			var hover: bool = rect.has_point(m_pos)
			draw_rect(rect, Color("#1e2a3f") if hover else Color("#121926"))
			draw_rect(rect, GameState.COL_UI_AMBER if hover else GameState.COL_UI_BORDER, false, 1.0)
			var label: String = String(btn["label"])
			var tx: float = rect.position.x + maxf(8.0, (rect.size.x - float(label.length()) * 5.2) * 0.5)
			_txt(Vector2(tx, rect.position.y + rect.size.y * 0.65), label, 9, GameState.COL_UI_AMBER if hover else GameState.COL_UI_TEXT)

	func _wrap_text(text: String, max_chars: int) -> Array[String]:
		var words: PackedStringArray = text.split(" ")
		var lines: Array[String] = []
		var cur: String = ""
		for w in words:
			if cur.is_empty():
				cur = w
			elif cur.length() + 1 + w.length() <= max_chars:
				cur += " " + w
			else:
				lines.append(cur)
				cur = w
		if not cur.is_empty():
			lines.append(cur)
		return lines

	func _txt(pos: Vector2, text: String, size_px: int, col: Color) -> void:
		if _font:
			draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)
