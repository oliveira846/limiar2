class_name GridInventoryUI
extends Control

const INV_BOX := Rect2(46, 66, 548, 228)
const CELL_PX: int = 28
const GRID_ORIGIN := Vector2(INV_BOX.position.x + 18.0, INV_BOX.position.y + 42.0)

var _icon_cache: Dictionary = {}
var _font: Font = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font = ThemeDB.fallback_font
	_build_icon_cache()
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.game_state_changed.connect(_on_game_state_changed)


func _build_icon_cache() -> void:
	for tid in GameState.ITEM_TEMPLATES.keys():
		var tid_s: String = String(tid)
		_icon_cache[tid_s + "_0"] = PixelArtFactory.make_item_icon(tid_s, false)
		_icon_cache[tid_s + "_1"] = PixelArtFactory.make_item_icon(tid_s, true)


func _get_icon(template_id: String, rotated: bool) -> ImageTexture:
	var key: String = "%s_%s" % [template_id, "1" if rotated else "0"]
	return _icon_cache.get(key, null)


func _on_inventory_changed() -> void:
	if visible:
		queue_redraw()


func _on_game_state_changed() -> void:
	visible = GameState.inventory_open and GameState.game_started and not GameState.paused
	mouse_filter = Control.MOUSE_FILTER_STOP if visible else Control.MOUSE_FILTER_IGNORE
	if visible:
		queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	if GameState.inv_feedback_timer > 0.0:
		GameState.inv_feedback_timer = maxf(0.0, GameState.inv_feedback_timer - delta)
		queue_redraw()


func _get_buttons() -> Array[Dictionary]:
	var bx: float = INV_BOX.position.x + 220.0
	var by: float = INV_BOX.position.y + 186.0
	return [
		{"id": "use", "label": "USAR", "rect": Rect2(bx, by, 56, 20)},
		{"id": "combine", "label": "CANCELAR" if GameState.combining_uid != -1 else "COMBINAR", "rect": Rect2(bx + 60, by, 68, 20)},
		{"id": "rotate", "label": "GIRAR [R]", "rect": Rect2(bx + 132, by, 64, 20)},
		{"id": "examine", "label": "EXAMINAR", "rect": Rect2(bx + 200, by, 62, 20)},
		{"id": "close", "label": "FECHAR", "rect": Rect2(bx + 266, by, 48, 20)},
	]


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return

	var m_pos: Vector2 = get_local_mouse_position()

	if event is InputEventMouseMotion:
		if not GameState.drag_state.is_empty():
			var grab_off: Vector2 = Vector2(GameState.drag_state["grab_offset"])
			var gx: int = int(floor((m_pos.x - GRID_ORIGIN.x - grab_off.x + float(CELL_PX) * 0.5) / float(CELL_PX)))
			var gy: int = int(floor((m_pos.y - GRID_ORIGIN.y - grab_off.y + float(CELL_PX) * 0.5) / float(CELL_PX)))
			GameState.update_drag(gx, gy)
		queue_redraw()
		accept_event()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var target_uid: int = int(GameState.drag_state["uid"]) if not GameState.drag_state.is_empty() else GameState.selected_uid
			if target_uid != -1:
				var rot_res: Dictionary = GameState.try_rotate_item(target_uid)
				AudioSynth.play("ui_rotate" if bool(rot_res["ok"]) else "ui_error", -7.0)
				queue_redraw()
			accept_event()
			return

		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_handle_left_press(m_pos)
			else:
				_handle_left_release()
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("reload"):
		var target_uid: int = int(GameState.drag_state["uid"]) if not GameState.drag_state.is_empty() else GameState.selected_uid
		if target_uid != -1:
			var rot_res: Dictionary = GameState.try_rotate_item(target_uid)
			AudioSynth.play("ui_rotate" if bool(rot_res["ok"]) else "ui_error", -7.0)
			queue_redraw()
		get_viewport().set_input_as_handled()


func _handle_left_press(m_pos: Vector2) -> void:
	for btn in _get_buttons():
		var rect: Rect2 = btn["rect"]
		if rect.has_point(m_pos):
			_trigger_button(String(btn["id"]))
			return

	var gx: int = int(floor((m_pos.x - GRID_ORIGIN.x) / float(CELL_PX)))
	var gy: int = int(floor((m_pos.y - GRID_ORIGIN.y) / float(CELL_PX)))
	if gx >= 0 and gx < GameState.GRID_COLS and gy >= 0 and gy < GameState.GRID_ROWS:
		var hit: Dictionary = GameState.find_item_at_grid(gx, gy)
		if not hit.is_empty():
			var hit_uid: int = int(hit["uid"])
			if GameState.combining_uid != -1 and GameState.combining_uid != hit_uid:
				var cres: Dictionary = GameState.combine_items(GameState.combining_uid, hit_uid)
				AudioSynth.play(String(cres.get("sound", "ui_click")), -6.0)
				queue_redraw()
				return
			var item_origin := Vector2(GRID_ORIGIN.x + float(hit["x"]) * float(CELL_PX), GRID_ORIGIN.y + float(hit["y"]) * float(CELL_PX))
			GameState.begin_drag(hit_uid, m_pos - item_origin)
			AudioSynth.play("ui_click", -9.0)
			queue_redraw()


func _handle_left_release() -> void:
	if not GameState.drag_state.is_empty():
		var ok: bool = GameState.commit_drag()
		AudioSynth.play("ui_click" if ok else "ui_error", -7.0)
		queue_redraw()


func _trigger_button(btn_id: String) -> void:
	match btn_id:
		"use":
			if GameState.selected_uid != -1:
				var ures: Dictionary = GameState.use_selected_item(GameState.selected_uid)
				AudioSynth.play(String(ures.get("sound", "ui_click")), -6.0)
		"combine":
			if GameState.selected_uid != -1:
				if GameState.combining_uid != -1:
					GameState.combining_uid = -1
					GameState.set_inv_feedback("Combinação cancelada.", GameState.COL_UI_MUTED)
				else:
					GameState.combining_uid = GameState.selected_uid
					GameState.set_inv_feedback("Clique em outro item na grade para combinar.", GameState.COL_UI_AMBER)
				AudioSynth.play("ui_click", -8.0)
		"rotate":
			if GameState.selected_uid != -1:
				var rres: Dictionary = GameState.try_rotate_item(GameState.selected_uid)
				AudioSynth.play("ui_rotate" if bool(rres["ok"]) else "ui_error", -7.0)
		"examine":
			if GameState.selected_uid != -1:
				var info: Dictionary = GameState.examine_item_details(GameState.selected_uid)
				if not info.is_empty():
					GameState.set_inv_feedback("Inspecionando: %s (%dx%d)." % [String(info["name_pt"]), int(info["dims"].x), int(info["dims"].y)], GameState.COL_UI_CYAN)
					AudioSynth.play("ui_click", -7.0)
		"close":
			GameState.toggle_inventory()
			AudioSynth.play("ui_click", -8.0)
	queue_redraw()


func _draw() -> void:
	if not visible:
		return

	var m_pos: Vector2 = get_viewport().get_mouse_position()

	# Fundo escurecido
	draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.03, 0.05, 0.80))

	# Moldura principal do terminal Signalis
	draw_rect(INV_BOX, GameState.COL_UI_PANEL)
	draw_rect(INV_BOX, GameState.COL_UI_BORDER, false, 1.0)

	# Cabeçalho
	draw_rect(Rect2(INV_BOX.position.x + 1, INV_BOX.position.y + 1, INV_BOX.size.x - 2, 22), Color("#141b29"))
	_txt(Vector2(INV_BOX.position.x + 14, INV_BOX.position.y + 16), "GRADE DE EQUIPAMENTO 6×4 // MIRIAM", 10, GameState.COL_UI_AMBER)
	_txt(Vector2(INV_BOX.position.x + 372, INV_BOX.position.y + 16), "[TAB] FECHAR  |  [R] / RMB GIRAR", 8, GameState.COL_UI_MUTED)

	# Grade 6x4
	for gy in range(GameState.GRID_ROWS):
		for gx in range(GameState.GRID_COLS):
			var cell_rect := Rect2(
				GRID_ORIGIN.x + float(gx * CELL_PX),
				GRID_ORIGIN.y + float(gy * CELL_PX),
				float(CELL_PX - 1),
				float(CELL_PX - 1)
			)
			draw_rect(cell_rect, Color("#0e131e"))
			draw_rect(cell_rect, Color("#232c3d"), false, 1.0)

	# Itens posicionados (exceto item atualmente arrastado)
	var drag_uid: int = int(GameState.drag_state.get("uid", -1))
	for it in GameState.inv_items:
		var uid: int = int(it["uid"])
		if uid == drag_uid:
			continue
		var d: Vector2i = GameState.get_item_dims(it)
		var rect := Rect2(
			GRID_ORIGIN.x + float(it["x"]) * float(CELL_PX) + 1.0,
			GRID_ORIGIN.y + float(it["y"]) * float(CELL_PX) + 1.0,
			float(d.x * CELL_PX - 3),
			float(d.y * CELL_PX - 3)
		)
		var is_sel: bool = uid == GameState.selected_uid
		var is_comb: bool = uid == GameState.combining_uid
		draw_rect(rect, Color("#192438") if is_sel else Color("#131a27"))
		var b_col: Color = GameState.COL_UI_AMBER if is_comb else (GameState.COL_UI_CYAN if is_sel else Color("#394863"))
		draw_rect(rect, b_col, false, 1.0)

		var tex: ImageTexture = _get_icon(String(it["template_id"]), bool(it["rotated"]))
		if tex:
			draw_texture(tex, rect.position - Vector2(1.0, 1.0))

		var tpl: Dictionary = GameState.get_template(String(it["template_id"]))
		if bool(tpl.get("stackable", false)):
			_txt(Vector2(rect.position.x + rect.size.x - 16, rect.position.y + rect.size.y - 3), "x%d" % int(it["count"]), 9, GameState.COL_UI_TEXT)

	# Preview de Drag & Drop
	if not GameState.drag_state.is_empty():
		var dragged: Dictionary = GameState.get_item_by_uid(drag_uid)
		if not dragged.is_empty():
			var d: Vector2i = GameState.get_item_dims(dragged)
			var hx: int = int(GameState.drag_state["hover_x"])
			var hy: int = int(GameState.drag_state["hover_y"])
			var valid: bool = bool(GameState.drag_state["valid"])
			var pw: float = float(d.x * CELL_PX - 1)
			var ph: float = float(d.y * CELL_PX - 1)

			if hx >= -1 and hx < GameState.GRID_COLS + 1 and hy >= -1 and hy < GameState.GRID_ROWS + 1:
				var p_rect := Rect2(GRID_ORIGIN.x + float(hx * CELL_PX), GRID_ORIGIN.y + float(hy * CELL_PX), pw, ph)
				draw_rect(p_rect, Color(0.4, 0.85, 0.72, 0.22) if valid else Color(0.85, 0.22, 0.28, 0.25))
				draw_rect(p_rect, GameState.COL_UI_CYAN if valid else GameState.COL_UI_CRIMSON, false, 1.0)

			var grab_off: Vector2 = Vector2(GameState.drag_state["grab_offset"])
			var float_pos := (m_pos - grab_off).round()
			var float_rect := Rect2(float_pos, Vector2(pw, ph))
			draw_rect(float_rect, Color(0.08, 0.11, 0.17, 0.90))
			draw_rect(float_rect, GameState.COL_UI_CYAN if valid else GameState.COL_UI_CRIMSON, false, 1.0)
			var tex_d: ImageTexture = _get_icon(String(dragged["template_id"]), bool(dragged["rotated"]))
			if tex_d:
				draw_texture(tex_d, float_pos)

	# Painel direito de exame / ficha técnica
	var panel_rect := Rect2(INV_BOX.position.x + 220, INV_BOX.position.y + 42, 314, 134)
	draw_rect(panel_rect, GameState.COL_UI_PANEL_ALT)
	draw_rect(panel_rect, GameState.COL_UI_BORDER, false, 1.0)

	var sel_info: Dictionary = GameState.examine_item_details(GameState.selected_uid)
	if not sel_info.is_empty():
		var box := Rect2(panel_rect.position.x + 10, panel_rect.position.y + 10, 62, 62)
		draw_rect(box, Color("#0b0f17"))
		draw_rect(box, GameState.COL_UI_BORDER, false, 1.0)
		var tex_s: ImageTexture = _get_icon(String(sel_info["template_id"]), bool(sel_info["rotated"]))
		if tex_s:
			var t_size: Vector2 = tex_s.get_size()
			var draw_pos: Vector2 = (box.position + (box.size - t_size) * 0.5).round()
			draw_texture(tex_s, draw_pos)

		_txt(Vector2(panel_rect.position.x + 82, panel_rect.position.y + 22), String(sel_info["name_pt"]), 10, GameState.COL_UI_TEXT)
		var dims: Vector2i = sel_info["dims"]
		_txt(
			Vector2(panel_rect.position.x + 82, panel_rect.position.y + 36),
			"DIMENSÃO: %d×%d  |  %s" % [dims.x, dims.y, String(sel_info["category"])],
			8,
			GameState.COL_UI_CYAN
		)

		var tid: String = String(sel_info["template_id"])
		if tid == "revolver_38":
			_txt(
				Vector2(panel_rect.position.x + 82, panel_rect.position.y + 50),
				"TAMBOR: %d/%d  |  RESERVA: %d" % [GameState.ammo_drum, GameState.drum_cap, GameState.total_reserve_ammo()],
				8,
				GameState.COL_UI_AMBER
			)
		elif bool(sel_info["stackable"]):
			_txt(
				Vector2(panel_rect.position.x + 82, panel_rect.position.y + 50),
				"QUANTIDADE: %d / 12" % int(sel_info["count"]),
				8,
				GameState.COL_UI_AMBER
			)

		var lines: PackedStringArray = String(sel_info["desc_pt"]).split("\n")
		for i in range(lines.size()):
			_txt(Vector2(panel_rect.position.x + 12, panel_rect.position.y + 88 + float(i * 13)), lines[i], 8, GameState.COL_UI_MUTED)

	# Botões contextuais
	for btn in _get_buttons():
		var rect: Rect2 = btn["rect"]
		var hover: bool = rect.has_point(m_pos)
		draw_rect(rect, Color("#1e2a3f") if hover else Color("#121926"))
		draw_rect(rect, GameState.COL_UI_AMBER if hover else GameState.COL_UI_BORDER, false, 1.0)
		_txt(Vector2(rect.position.x + 6, rect.position.y + 13), String(btn["label"]), 8, GameState.COL_UI_AMBER if hover else GameState.COL_UI_TEXT)

	# Feedback
	if GameState.inv_feedback_timer > 0.0:
		_txt(Vector2(GRID_ORIGIN.x, INV_BOX.position.y + 174), GameState.inv_feedback_text, 8, GameState.inv_feedback_color)


func _txt(pos: Vector2, text: String, size_px: int, col: Color) -> void:
	if _font:
		draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)
