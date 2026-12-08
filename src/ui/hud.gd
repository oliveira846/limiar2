extends Control

## Diegetic Signalis + Resident Evil + TLOU minimal HUD, Title Overlay, Lore File Modal, and Slice Summary.

signal start_requested()
signal restart_requested()

var paced_aim: Node2D = null

var _hp: float = 100.0
var _max_hp: float = 100.0
var _stamina: float = 100.0
var _max_stamina: float = 100.0
var _exhausted: bool = false
var _mag: int = 7
var _mag_cap: int = 8
var _reserve: int = 8
var _objective: String = ""

var _toast_text: String = ""
var _toast_color: Color = Color(0.84, 0.94, 0.88)
var _toast_timer: float = 0.0

var _doc_title: String = ""
var _doc_body: String = ""
var _summary_stats: Dictionary = {}
var _ecg_time: float = 0.0

var _inv_btn_rect := Rect2(534, 30, 96, 18)
var _start_btn_rect := Rect2(205, 246, 230, 30)
var _doc_close_rect := Rect2(250, 294, 140, 24)
var _restart_btn_rect := Rect2(210, 266, 220, 28)


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_PASS

	GameState.hp_changed.connect(func(c: float, m: float) -> void: _hp = c; _max_hp = m)
	GameState.stamina_changed.connect(func(c: float, m: float, ex: bool) -> void: _stamina = c; _max_stamina = m; _exhausted = ex)
	GameState.ammo_changed.connect(func(im: int, mc: int, r: int) -> void: _mag = im; _mag_cap = mc; _reserve = r)
	GameState.objective_changed.connect(func(t: String) -> void: _objective = t)
	GameState.toast_requested.connect(_on_toast)
	GameState.document_opened.connect(_on_doc_opened)
	GameState.slice_completed.connect(_on_slice_completed)
	GameState.player_died.connect(func() -> void: queue_redraw())

	_objective = GameState.current_objective
	_mag = GameState.ammo_in_mag
	_reserve = GameState.get_reserve_ammo()


func _on_toast(msg: String, col: Color) -> void:
	_toast_text = msg
	_toast_color = col
	_toast_timer = 3.2


func _on_doc_opened(title: String, body: String) -> void:
	_doc_title = title
	_doc_body = body
	queue_redraw()


func _on_slice_completed(st: Dictionary) -> void:
	_summary_stats = st.duplicate()
	queue_redraw()


func _process(delta: float) -> void:
	_ecg_time += delta
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if GameState.title_active:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventKey and event.pressed and not event.echo):
			start_requested.emit()
			get_viewport().set_input_as_handled()
		return

	if GameState.document_open:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_E, KEY_SPACE, KEY_ENTER]:
			GameState.close_document()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _doc_close_rect.has_point(event.position):
				GameState.close_document()
				get_viewport().set_input_as_handled()
		return

	if GameState.game_over or GameState.slice_finished:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_SPACE, KEY_R]:
			restart_requested.emit()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _restart_btn_rect.has_point(event.position):
				restart_requested.emit()
				get_viewport().set_input_as_handled()
		return

	if not GameState.inventory_open and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _inv_btn_rect.has_point(event.position):
			GameState.set_inventory_open(true)
			get_viewport().set_input_as_handled()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font

	if GameState.title_active:
		_draw_title_overlay(font)
		return

	if not GameState.inventory_open:
		_draw_gameplay_hud(font)

	if GameState.document_open:
		_draw_document_modal(font)
	elif GameState.game_over:
		_draw_end_modal(font, false)
	elif GameState.slice_finished:
		_draw_end_modal(font, true)


func _draw_gameplay_hud(font: Font) -> void:
	# Top-left: Vitality + ECG + Stamina + Flashlight pill
	var tl := Rect2(10, 10, 152, 48)
	draw_rect(tl, Color(0.04, 0.062, 0.085, 0.84), true)
	draw_rect(tl, Color(0.24, 0.42, 0.44, 0.72), false, 1.0)

	var hp_ratio: float = clampf(_hp / maxf(1.0, _max_hp), 0.0, 1.0)
	var hp_col: Color = Color(0.45, 0.88, 0.74) if hp_ratio > 0.55 else (Color(0.95, 0.72, 0.36) if hp_ratio > 0.25 else Color(0.92, 0.32, 0.32))

	# Minimal animated ECG pulse line
	var ecg_pts := PackedVector2Array()
	var bpm_speed: float = 2.6 if hp_ratio > 0.5 else 4.8
	for i in range(28):
		var px: float = 16.0 + float(i) * 2.1
		var ph: float = fposmod(float(i) * 0.22 - _ecg_time * bpm_speed, 3.4)
		var py: float = 20.0
		if ph > 1.2 and ph < 1.38:
			py -= 5.5
		elif ph >= 1.38 and ph < 1.54:
			py += 3.5
		ecg_pts.append(Vector2(px, py))
	draw_polyline(ecg_pts, hp_col, 1.1)

	draw_string(font, Vector2(82, 23), "HP %03d%%" % int(roundf(hp_ratio * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, hp_col)

	# HP bar
	draw_rect(Rect2(16, 29, 140, 6), Color(0.08, 0.11, 0.14, 1.0), true)
	draw_rect(Rect2(16, 29, 140.0 * hp_ratio, 6), hp_col, true)

	# Stamina bar
	var st_ratio: float = clampf(_stamina / maxf(1.0, _max_stamina), 0.0, 1.0)
	var st_col: Color = Color(0.86, 0.46, 0.34) if _exhausted else Color(0.86, 0.76, 0.52)
	draw_rect(Rect2(16, 38, 100, 3), Color(0.08, 0.11, 0.14, 1.0), true)
	draw_rect(Rect2(16, 38, 100.0 * st_ratio, 3), st_col, true)

	var fl_txt: String = "[F] LUZ ON" if GameState.flashlight_on else "[F] LUZ OFF"
	var fl_col: Color = Color(0.98, 0.84, 0.50) if GameState.flashlight_on else Color(0.48, 0.56, 0.60)
	draw_string(font, Vector2(16, 53), fl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, fl_col)
	draw_string(font, Vector2(84, 53), "ALA LESTE · 1998", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.54, 0.66, 0.68))

	# Top-right: Objective & clickable Grid Inventory trigger
	var obj_w: float = clampf(font.get_string_size(_objective, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 18.0, 170.0, 340.0)
	var obj_rect := Rect2(630.0 - obj_w, 10.0, obj_w, 18.0)
	draw_rect(obj_rect, Color(0.04, 0.062, 0.085, 0.82), true)
	draw_rect(obj_rect, Color(0.24, 0.42, 0.44, 0.68), false, 1.0)
	draw_string(font, obj_rect.position + Vector2(8, 12), _objective, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.86, 0.92, 0.90))

	draw_rect(_inv_btn_rect, Color(0.06, 0.11, 0.14, 0.88), true)
	draw_rect(_inv_btn_rect, Color(0.42, 0.78, 0.68, 0.82), false, 1.0)
	draw_string(font, _inv_btn_rect.position + Vector2(8, 12), "[TAB] GRADE %d/24" % GameState.get_used_cells(), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.68, 0.96, 0.88))

	# Bottom-right: Voss-9 Ammo & Mira Cadenciada Focus Bar
	var br := Rect2(486, 304, 144, 46)
	draw_rect(br, Color(0.04, 0.062, 0.085, 0.86), true)
	draw_rect(br, Color(0.24, 0.42, 0.44, 0.75), false, 1.0)

	draw_string(font, Vector2(494, 317), "VOSS-9 · 9MM", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.66, 0.78, 0.78))
	var mag_col: Color = Color(0.95, 0.42, 0.36) if _mag == 0 else Color(0.96, 0.94, 0.88)
	draw_string(font, Vector2(564, 322), "%d/%d" % [_mag, _mag_cap], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, mag_col)
	draw_string(font, Vector2(598, 322), "|%02d" % _reserve, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.86, 0.72, 0.44))

	# Live Cadence focus meter
	var focus_val: float = float(paced_aim.focus) if paced_aim != null else 0.0
	var locked: bool = paced_aim != null and paced_aim.is_locked()
	var cad_label: String = "MIRA TRAVADA (CRÍTICO)" if locked else "CADÊNCIA [RMB/ESPAÇO]"
	var cad_col: Color = Color(0.50, 0.96, 0.82) if locked else Color(0.92, 0.72, 0.40)
	draw_string(font, Vector2(494, 333), cad_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, cad_col)
	draw_rect(Rect2(494, 338, 128, 5), Color(0.08, 0.11, 0.14, 1.0), true)
	draw_rect(Rect2(494, 338, 128.0 * clampf(focus_val, 0.0, 1.0), 5), cad_col, true)
	# Threshold tick at 88%
	draw_line(Vector2(494.0 + 128.0 * 0.88, 336), Vector2(494.0 + 128.0 * 0.88, 344), Color(0.92, 0.98, 0.96, 0.8), 1.0)

	# Bottom-left quiet controls bar
	draw_rect(Rect2(10, 334, 342, 16), Color(0.03, 0.05, 0.07, 0.72), true)
	draw_string(font, Vector2(16, 345), "WASD: Mover · SHIFT: Correr · RMB/ESP: Mirar · LMB: Atirar · R: Recarregar · E: Usar", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.60, 0.70, 0.72))

	# Toast Notification Banner
	if _toast_timer > 0.0 and not _toast_text.is_empty():
		var a: float = clampf(_toast_timer * 1.4, 0.0, 1.0)
		var tw: float = font.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 24.0
		var trect := Rect2(floorf((640.0 - tw) * 0.5), 278.0, tw, 20.0)
		draw_rect(trect, Color(0.04, 0.065, 0.09, 0.92 * a), true)
		var tc := _toast_color
		tc.a = a
		draw_rect(trect, Color(tc.r, tc.g, tc.b, 0.82 * a), false, 1.0)
		draw_string(font, trect.position + Vector2(12, 13), _toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, tc)


func _draw_title_overlay(font: Font) -> void:
	# Semi-transparent dark veil so the live lit isometric hospital corridor shines through!
	draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.035, 0.055, 0.64), true)
	var card := Rect2(128, 56, 384, 244)
	draw_rect(card, Color(0.04, 0.062, 0.088, 0.90), true)
	draw_rect(card, Color(0.42, 0.76, 0.68, 0.85), false, 1.0)

	draw_string(font, Vector2(218, 94), "L I M I A R  I I", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.92, 0.96, 0.94))
	draw_string(font, Vector2(174, 114), "ALA LESTE · HOSPITAL SANTA ÁUREA · 1998", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.55, 0.92, 0.82))
	draw_line(Vector2(158, 126), Vector2(482, 126), Color(0.28, 0.46, 0.48, 0.75), 1.0)

	draw_string(font, Vector2(156, 146), "Miriam chega à Ala Leste atrás de uma fita magnética", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.78, 0.84, 0.84))
	draw_string(font, Vector2(156, 160), "com a voz de Elisa. Encontre o Cartão do Setor B.", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.78, 0.84, 0.84))

	draw_rect(Rect2(152, 174, 336, 58), Color(0.06, 0.09, 0.12, 0.92), true)
	draw_rect(Rect2(152, 174, 336, 58), Color(0.22, 0.34, 0.38, 0.8), false, 1.0)
	draw_string(font, Vector2(162, 190), "WASD + SHIFT: Mover / Correr      E: Examinar / Coletar", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.86, 0.82, 0.68))
	draw_string(font, Vector2(162, 205), "RMB ou ESPAÇO + LMB: Mira Cadenciada (aguarde TRAVADA)", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.58, 0.94, 0.82))
	draw_string(font, Vector2(162, 220), "TAB / I: Inventário em Grade 6×4 ([R] rotacionar) · F: Lanterna", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.86, 0.82, 0.68))

	var pulse: float = 0.78 + 0.22 * sin(_ecg_time * 3.8)
	draw_rect(_start_btn_rect, Color(0.11, 0.23, 0.22, 0.96), true)
	draw_rect(_start_btn_rect, Color(0.52, 0.94, 0.82, pulse), false, 1.5)
	draw_string(font, _start_btn_rect.position + Vector2(36, 19), "[ INICIAR INVESTIGAÇÃO ]", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.98, 0.95, pulse))


func _draw_document_modal(font: Font) -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.015, 0.025, 0.04, 0.82), true)
	var box := Rect2(86, 40, 468, 286)
	draw_rect(box, Color(0.055, 0.078, 0.098, 0.98), true)
	draw_rect(box, Color(0.50, 0.86, 0.76, 0.9), false, 1.2)
	draw_rect(Rect2(box.position, Vector2(box.size.x, 28)), Color(0.09, 0.14, 0.17, 1.0), true)
	draw_string(font, box.position + Vector2(14, 18), _doc_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.62, 0.96, 0.86))

	var y: float = box.position.y + 46.0
	for raw_line in _doc_body.split("\n"):
		if raw_line.is_empty():
			y += 8.0
			continue
		for sub in _wrap_lines(raw_line, 66):
			draw_string(font, Vector2(box.position.x + 16, y), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.86, 0.90, 0.88))
			y += 13.0

	draw_rect(_doc_close_rect, Color(0.12, 0.22, 0.22, 1.0), true)
	draw_rect(_doc_close_rect, Color(0.52, 0.90, 0.80, 0.9), false, 1.0)
	draw_string(font, _doc_close_rect.position + Vector2(24, 15), "[E / ESC] FECHAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.92, 0.98, 0.95))


func _draw_end_modal(font: Font, victory: bool) -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.015, 0.025, 0.04, 0.84), true)
	var box := Rect2(130, 64, 380, 240)
	var accent: Color = Color(0.50, 0.94, 0.80) if victory else Color(0.92, 0.36, 0.34)
	draw_rect(box, Color(0.05, 0.072, 0.095, 0.97), true)
	draw_rect(box, accent, false, 1.5)

	var heading: String = "SETOR B DESTRANCADO" if victory else "SINAL INTERROMPIDO"
	var sub: String = "Vertical Slice — Ala Leste concluído" if victory else "Miriam sucumbiu na Ala Leste de Santa Áurea"
	draw_string(font, Vector2(182 if victory else 192, 102), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, accent)
	draw_string(font, Vector2(194 if victory else 174, 122), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.80, 0.86, 0.86))
	draw_line(Vector2(156, 134), Vector2(484, 134), Color(0.24, 0.38, 0.42, 0.8), 1.0)

	var st: Dictionary = _summary_stats if victory else GameState.stats
	var shots: int = int(st.get("shots_fired", 0))
	var cad: int = int(st.get("cadenced_shots", 0))
	var hits: int = int(st.get("shots_hit", 0))
	var pct: int = int(roundf((float(cad) / maxf(1.0, float(shots))) * 100.0)) if shots > 0 else 0
	var secs: int = int(roundf(float(st.get("elapsed_time", 0.0))))

	draw_string(font, Vector2(168, 158), "TEMPO NA ALA LESTE: %02d:%02d" % [secs / 60, secs % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.88, 0.92, 0.90))
	draw_string(font, Vector2(168, 176), "DISPAROS / ACERTOS: %d / %d" % [shots, hits], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.88, 0.92, 0.90))
	draw_string(font, Vector2(168, 194), "MIRA CADENCIADA (TRAVADA): %d (%d%%)" % [cad, pct], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.56, 0.94, 0.82))
	draw_string(font, Vector2(168, 212), "REGISTROS / FITAS LIDOS: %d / 3" % int(st.get("files_read", 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.95, 0.80, 0.50))
	draw_string(font, Vector2(168, 230), "ECO DA ALA LESTE: %s" % ("DISSIPADO" if bool(st.get("eco_defeated", false)) else "EVADIDO"), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.82, 0.86, 0.86))

	draw_rect(_restart_btn_rect, Color(0.11, 0.21, 0.21, 1.0), true)
	draw_rect(_restart_btn_rect, accent, false, 1.2)
	draw_string(font, _restart_btn_rect.position + Vector2(32, 18), "[ ENTER ] REINICIAR ALA LESTE", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.94, 0.98, 0.96))


func _wrap_lines(line: String, max_chars: int) -> Array[String]:
	var words: PackedStringArray = line.split(" ")
	var out: Array[String] = []
	var cur: String = ""
	for w in words:
		if cur.is_empty():
			cur = w
		elif cur.length() + 1 + w.length() <= max_chars:
			cur += " " + w
		else:
			out.append(cur)
			cur = w
	if not cur.is_empty():
		out.append(cur)
	return out
