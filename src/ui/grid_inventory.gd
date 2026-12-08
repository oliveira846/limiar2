extends Control

## Resident Evil 4 + Signalis style 6x4 Grid Inventory UI (640x360 pixel-perfect).
## Supports multi-cell items (2x1, 1x2, 1x1), drag/click move, [R] rotation, combine/reload, use, inspect, and discard.

const CELL_SIZE: int = 36
const GRID_ORIGIN := Vector2(18, 44)
const PANEL_SIZE := Vector2(532, 276)

var _panel_rect: Rect2
var _selected_uid: int = -1
var _holding_uid: int = -1
var _holding_rotated: bool = false
var _hover_cell: Vector2i = Vector2i(-1, -1)
var _status_msg: String = "Clique em um item para mover ou combinar. [R] rotaciona."
var _status_col: Color = Color(0.68, 0.84, 0.80)

var _icon_cache: Dictionary = {}
var _btn_rects: Dictionary = {}


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var px: float = floorf((640.0 - PANEL_SIZE.x) * 0.5)
	var py: float = floorf((360.0 - PANEL_SIZE.y) * 0.5)
	_panel_rect = Rect2(Vector2(px, py), PANEL_SIZE)

	for id in GameState.ITEM_DB.keys():
		var path: String = str(GameState.ITEM_DB[id]["icon"])
		if ResourceLoader.exists(path):
			_icon_cache[id] = load(path)

	GameState.inventory_toggled.connect(_on_inventory_toggled)
	GameState.inventory_changed.connect(_on_inventory_changed)


func _on_inventory_toggled(is_open: bool) -> void:
	visible = is_open
	_holding_uid = -1
	if is_open:
		if _selected_uid < 0 or GameState.get_item_by_uid(_selected_uid).is_empty():
			_selected_uid = int(GameState.items[0]["uid"]) if not GameState.items.is_empty() else -1
		_status_msg = "Clique para mover/combinar · [R] rotacionar · [TAB] fechar"
		_status_col = Color(0.68, 0.84, 0.80)
	queue_redraw()


func _on_inventory_changed() -> void:
	if _selected_uid >= 0 and GameState.get_item_by_uid(_selected_uid).is_empty():
		_selected_uid = int(GameState.items[0]["uid"]) if not GameState.items.is_empty() else -1
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return

	if event is InputEventMouseMotion:
		var local_pos: Vector2 = event.position - _panel_rect.position
		_hover_cell = _pos_to_cell(local_pos)
		queue_redraw()
		accept_event()
		return

	if event is InputEventMouseButton and event.pressed:
		var local_pos: Vector2 = event.position - _panel_rect.position
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if _holding_uid >= 0:
				_holding_uid = -1
				GameState.play_sfx("ui_move", -7.0, 0.8)
				_status_msg = "Movimentação cancelada."
				_status_col = Color(0.76, 0.80, 0.80)
				queue_redraw()
			else:
				var cell_r: Vector2i = _pos_to_cell(local_pos)
				if _is_valid_cell(cell_r):
					var it: Dictionary = GameState.get_item_at_cell(cell_r.x, cell_r.y)
					if not it.is_empty():
						_selected_uid = int(it["uid"])
						_do_use_selected()
			accept_event()
			return

		if event.button_index == MOUSE_BUTTON_LEFT:
			# Check inspector action buttons first
			for bname in _btn_rects.keys():
				var r: Rect2 = _btn_rects[bname]
				if r.has_point(local_pos):
					_handle_button(str(bname))
					accept_event()
					return

			# Check grid click
			var cell: Vector2i = _pos_to_cell(local_pos)
			if _is_valid_cell(cell):
				_handle_grid_click(cell)
				accept_event()
				return


var _rot_key_held: bool = false
var _last_rot_ms: int = 0


func _input(event: InputEvent) -> void:
	if not visible:
		_rot_key_held = false
		return
	if event is InputEventKey:
		var is_rot_key: bool = event.keycode == KEY_R or event.physical_keycode == KEY_R or event.is_action("reload")
		if is_rot_key:
			if event.pressed and not event.echo:
				var now_ms: int = Time.get_ticks_msec()
				if not _rot_key_held and (now_ms - _last_rot_ms) >= 140:
					_rot_key_held = true
					_last_rot_ms = now_ms
					_rotate_active()
				get_viewport().set_input_as_handled()
			elif not event.pressed:
				_rot_key_held = false
				get_viewport().set_input_as_handled()
		elif event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			if _holding_uid >= 0:
				_holding_uid = -1
				queue_redraw()
			else:
				GameState.set_inventory_open(false)
			get_viewport().set_input_as_handled()


func _rotate_active() -> void:
	if _holding_uid >= 0:
		var item: Dictionary = GameState.get_item_by_uid(_holding_uid)
		if not item.is_empty() and int(item["base_w"]) != int(item["base_h"]):
			_holding_rotated = not _holding_rotated
			GameState.play_sfx("ui_rotate", -4.0)
			_status_msg = "Rotacionado para %s." % _format_dims(item, _holding_rotated)
			_status_col = Color(0.55, 0.94, 0.82)
			queue_redraw()
		else:
			GameState.play_sfx("ui_error", -6.0)
			_status_msg = "Item 1×1 já é simétrico."
			_status_col = Color(0.84, 0.72, 0.46)
			queue_redraw()
	elif _selected_uid >= 0:
		# Allow rotating in-place if selected item fits rotated at its current slot
		var item2: Dictionary = GameState.get_item_by_uid(_selected_uid)
		if item2.is_empty():
			return
		if int(item2["base_w"]) == int(item2["base_h"]):
			_status_msg = "Item 1×1 já é simétrico."
			_status_col = Color(0.84, 0.72, 0.46)
			queue_redraw()
			return
		var next_rot: bool = not bool(item2["rotated"])
		if GameState.move_item(_selected_uid, int(item2["x"]), int(item2["y"]), next_rot):
			GameState.play_sfx("ui_rotate", -4.0)
			_status_msg = "Item rotacionado na grade (%s)." % _format_dims(item2, next_rot)
			_status_col = Color(0.55, 0.94, 0.82)
		else:
			# Pick up in rotated mode so player can place it cleanly!
			_holding_uid = _selected_uid
			_holding_rotated = next_rot
			GameState.play_sfx("ui_rotate", -5.0)
			_status_msg = "Sem espaço no local — escolha onde posicionar (%s)." % _format_dims(item2, next_rot)
			_status_col = Color(0.95, 0.76, 0.42)
		queue_redraw()


func _handle_grid_click(cell: Vector2i) -> void:
	if _holding_uid < 0:
		var hit: Dictionary = GameState.get_item_at_cell(cell.x, cell.y)
		if not hit.is_empty():
			_selected_uid = int(hit["uid"])
			_holding_uid = _selected_uid
			_holding_rotated = bool(hit["rotated"])
			GameState.play_sfx("ui_move", -5.0, 1.1)
			_status_msg = "Movendo %s — clique para soltar ou [R] para girar." % str(hit["name"])
			_status_col = Color(0.95, 0.78, 0.45)
			queue_redraw()
	else:
		var target: Dictionary = GameState.get_item_at_cell(cell.x, cell.y, _holding_uid)
		if not target.is_empty():
			var src_uid: int = _holding_uid
			var tgt_uid: int = int(target["uid"])
			var comb: Dictionary = GameState.try_combine_items(src_uid, tgt_uid)
			if bool(comb["ok"]):
				_holding_uid = -1
				if not GameState.get_item_by_uid(tgt_uid).is_empty():
					_selected_uid = tgt_uid
				elif not GameState.get_item_by_uid(src_uid).is_empty():
					_selected_uid = src_uid
				else:
					_selected_uid = int(GameState.items[0]["uid"]) if not GameState.items.is_empty() else -1
				_status_msg = str(comb["message"])
				_status_col = Color(0.55, 0.96, 0.82)
				queue_redraw()
				return
			elif str(comb["message"]) != "":
				_status_msg = str(comb["message"])
				_status_col = Color(0.92, 0.48, 0.40)
				queue_redraw()
				return

		if GameState.move_item(_holding_uid, cell.x, cell.y, _holding_rotated):
			_selected_uid = _holding_uid
			_holding_uid = -1
			_status_msg = "Item posicionado na grade."
			_status_col = Color(0.55, 0.94, 0.82)
		else:
			GameState.play_sfx("ui_error", -4.0)
			_status_msg = "Espaço bloqueado — tente outra célula ou gire com [R]."
			_status_col = Color(0.92, 0.42, 0.38)
		queue_redraw()


func _handle_button(bname: String) -> void:
	match bname:
		"close":
			GameState.set_inventory_open(false)
		"use":
			_do_use_selected()
		"rotate":
			_rotate_active()
		"move":
			if _selected_uid >= 0:
				var it: Dictionary = GameState.get_item_by_uid(_selected_uid)
				if not it.is_empty():
					_holding_uid = _selected_uid
					_holding_rotated = bool(it["rotated"])
					GameState.play_sfx("ui_move", -5.0, 1.1)
					_status_msg = "Clique na grade para posicionar %s." % str(it["name"])
					_status_col = Color(0.95, 0.78, 0.45)
					queue_redraw()
		"discard":
			if _selected_uid >= 0:
				var res: Dictionary = GameState.discard_item(_selected_uid)
				_status_msg = str(res["message"])
				_status_col = Color(0.84, 0.78, 0.50) if bool(res["ok"]) else Color(0.92, 0.42, 0.38)
				queue_redraw()


func _do_use_selected() -> void:
	if _selected_uid < 0:
		return
	var res: Dictionary = GameState.use_item(_selected_uid)
	if str(res["message"]) != "":
		_status_msg = str(res["message"])
		_status_col = Color(0.55, 0.96, 0.82) if bool(res["ok"]) else Color(0.92, 0.46, 0.40)
	queue_redraw()


func _pos_to_cell(local_pos: Vector2) -> Vector2i:
	var rel: Vector2 = local_pos - GRID_ORIGIN
	if rel.x < 0.0 or rel.y < 0.0:
		return Vector2i(-1, -1)
	var cx: int = int(floorf(rel.x / float(CELL_SIZE)))
	var cy: int = int(floorf(rel.y / float(CELL_SIZE)))
	return Vector2i(cx, cy)


func _is_valid_cell(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < GameState.GRID_COLS and c.y >= 0 and c.y < GameState.GRID_ROWS


func _format_dims(item: Dictionary, rot: bool) -> String:
	var sz: Vector2i = GameState.get_item_size(item, 1 if rot else 0)
	return "%d×%d" % [sz.x, sz.y]


func _draw() -> void:
	if not visible:
		return
	var font: Font = ThemeDB.fallback_font

	# Atmospheric dimmed backdrop
	draw_rect(Rect2(Vector2.ZERO, Vector2(640, 360)), Color(0.02, 0.035, 0.05, 0.78), true)

	var o: Vector2 = _panel_rect.position
	# Main industrial Signalis-style container
	draw_rect(_panel_rect, Color(0.055, 0.082, 0.108, 0.97), true)
	draw_rect(_panel_rect, Color(0.36, 0.64, 0.58, 0.85), false, 1.0)
	# Header bar
	draw_rect(Rect2(o, Vector2(PANEL_SIZE.x, 28)), Color(0.085, 0.132, 0.165, 1.0), true)
	draw_line(o + Vector2(0, 28), o + Vector2(PANEL_SIZE.x, 28), Color(0.36, 0.64, 0.58, 0.7), 1.0)

	draw_string(font, o + Vector2(14, 18), "INVENTÁRIO EM GRADE · 6×4", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.68, 0.94, 0.86))
	var occ_txt: String = "OCUPAÇÃO: %02d/%02d" % [GameState.get_used_cells(), GameState.GRID_COLS * GameState.GRID_ROWS]
	draw_string(font, o + Vector2(265, 18), occ_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.92, 0.76, 0.46))

	# Close button in header
	var close_local := Rect2(PANEL_SIZE.x - 66, 5, 56, 18)
	_btn_rects["close"] = close_local
	draw_rect(Rect2(o + close_local.position, close_local.size), Color(0.16, 0.10, 0.12, 1.0), true)
	draw_rect(Rect2(o + close_local.position, close_local.size), Color(0.75, 0.34, 0.34, 0.9), false, 1.0)
	draw_string(font, o + close_local.position + Vector2(9, 12), "FECHAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.96, 0.76, 0.72))

	# Draw 6x4 Grid cells
	var grid_w: float = float(GameState.GRID_COLS * CELL_SIZE)
	var grid_h: float = float(GameState.GRID_ROWS * CELL_SIZE)
	var grid_origin_abs: Vector2 = o + GRID_ORIGIN
	draw_rect(Rect2(grid_origin_abs - Vector2(2, 2), Vector2(grid_w + 4, grid_h + 4)), Color(0.03, 0.05, 0.07, 1.0), true)
	draw_rect(Rect2(grid_origin_abs - Vector2(2, 2), Vector2(grid_w + 4, grid_h + 4)), Color(0.28, 0.44, 0.46, 0.9), false, 1.0)

	for gy in range(GameState.GRID_ROWS):
		for gx in range(GameState.GRID_COLS):
			var crect := Rect2(grid_origin_abs + Vector2(gx * CELL_SIZE, gy * CELL_SIZE), Vector2(CELL_SIZE, CELL_SIZE))
			var fill_col: Color = Color(0.075, 0.11, 0.14, 1.0) if ((gx + gy) % 2 == 0) else Color(0.065, 0.095, 0.125, 1.0)
			if _hover_cell == Vector2i(gx, gy):
				fill_col = Color(0.11, 0.17, 0.21, 1.0)
			draw_rect(crect, fill_col, true)
			draw_rect(crect, Color(0.18, 0.28, 0.32, 0.75), false, 1.0)

	# Draw placed items
	for item in GameState.items:
		var uid: int = int(item["uid"])
		var is_held: bool = uid == _holding_uid
		var sz: Vector2i = GameState.get_item_size(item)
		var rect := Rect2(
			grid_origin_abs + Vector2(int(item["x"]) * CELL_SIZE + 1, int(item["y"]) * CELL_SIZE + 1),
			Vector2(sz.x * CELL_SIZE - 2, sz.y * CELL_SIZE - 2)
		)
		var is_sel: bool = uid == _selected_uid
		var bg: Color = Color(0.14, 0.24, 0.26, 0.92) if is_sel else Color(0.10, 0.16, 0.20, 0.88)
		var border: Color = Color(0.55, 0.96, 0.82, 1.0) if is_sel else Color(0.32, 0.48, 0.52, 0.9)
		if is_held:
			bg.a = 0.28
			border = Color(0.95, 0.76, 0.42, 0.6)
		draw_rect(rect, bg, true)
		draw_rect(rect, border, false, 1.0)

		_draw_item_icon(item, rect, bool(item["rotated"]), 0.35 if is_held else 1.0)

		# Quantity or magazine badge
		if int(item["max_stack"]) > 1:
			draw_string(font, rect.position + Vector2(rect.size.x - 16, rect.size.y - 4), "x%d" % int(item["qty"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.98, 0.84, 0.50))
		elif str(item["id"]) == "pistol_voss9":
			draw_string(font, rect.position + Vector2(4, rect.size.y - 4), "%d/%d" % [GameState.ammo_in_mag, GameState.MAG_CAPACITY], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.58, 0.96, 0.84))

	# Draw live placement / combine preview when holding an item (clamped inside 6x4 grid bounds)
	if _holding_uid >= 0 and _is_valid_cell(_hover_cell):
		var held: Dictionary = GameState.get_item_by_uid(_holding_uid)
		if not held.is_empty():
			var hsz: Vector2i = GameState.get_item_size(held, 1 if _holding_rotated else 0)
			var raw_prect := Rect2(
				grid_origin_abs + Vector2(_hover_cell.x * CELL_SIZE + 1, _hover_cell.y * CELL_SIZE + 1),
				Vector2(hsz.x * CELL_SIZE - 2, hsz.y * CELL_SIZE - 2)
			)
			var grid_bounds := Rect2(grid_origin_abs, Vector2(grid_w, grid_h))
			var prect: Rect2 = raw_prect.intersection(grid_bounds)
			var in_bounds: bool = _hover_cell.x + hsz.x <= GameState.GRID_COLS and _hover_cell.y + hsz.y <= GameState.GRID_ROWS
			var can_place: bool = GameState.can_place_rect(_hover_cell.x, _hover_cell.y, hsz.x, hsz.y, _holding_uid)
			var target: Dictionary = GameState.get_item_at_cell(_hover_cell.x, _hover_cell.y, _holding_uid)
			var combinable: bool = _can_combine_preview(held, target)
			var pcol: Color = Color(0.96, 0.76, 0.36, 0.34) if combinable else (Color(0.36, 0.88, 0.72, 0.32) if can_place else Color(0.90, 0.28, 0.28, 0.38))
			var bcol: Color = Color(0.98, 0.82, 0.44, 0.98) if combinable else (Color(0.55, 0.98, 0.84, 0.98) if can_place else Color(0.96, 0.38, 0.38, 0.98))
			draw_rect(prect, pcol, true)
			draw_rect(prect, bcol, false, 1.5)
			if in_bounds:
				_draw_item_icon(held, prect, _holding_rotated, 0.88)
			if combinable:
				draw_string(font, prect.position + Vector2(3, 10), "COMBINAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1.0, 0.90, 0.56))
			elif not in_bounds:
				draw_string(font, prect.position + Vector2(4, 20), "FORA", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1.0, 0.68, 0.64))

	# Left bottom hints & live status line
	var hint_y: float = GRID_ORIGIN.y + grid_h + 18.0
	draw_string(font, o + Vector2(18, hint_y), "LMB: Pegar/Posicionar · RMB: Usar · [R]: Rotacionar", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.56, 0.68, 0.70))
	draw_string(font, o + Vector2(18, hint_y + 16), "Arraste Munição 9mm sobre Voss-9 para recarregar", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.56, 0.68, 0.70))
	draw_rect(Rect2(o + Vector2(18, PANEL_SIZE.y - 26), Vector2(PANEL_SIZE.x - 36, 18)), Color(0.035, 0.055, 0.075, 0.95), true)
	draw_string(font, o + Vector2(24, PANEL_SIZE.y - 14), _status_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, _status_col)

	# Right Inspector Pane
	var insp_rect := Rect2(o + Vector2(252, 42), Vector2(262, 198))
	draw_rect(insp_rect, Color(0.04, 0.064, 0.086, 0.96), true)
	draw_rect(insp_rect, Color(0.24, 0.40, 0.44, 0.85), false, 1.0)

	var sel: Dictionary = GameState.get_item_by_uid(_selected_uid)
	if not sel.is_empty():
		var ix: float = insp_rect.position.x + 12.0
		var iy: float = insp_rect.position.y + 18.0
		draw_string(font, Vector2(ix, iy), str(sel["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.96, 0.94))
		var meta: String = "GRADE %s · %s" % [_format_dims(sel, bool(sel["rotated"])), str(sel["category"]).to_upper()]
		if int(sel["max_stack"]) > 1:
			meta += " · QTD %d/%d" % [int(sel["qty"]), int(sel["max_stack"])]
		draw_string(font, Vector2(ix, iy + 14), meta, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.55, 0.90, 0.80))
		draw_line(Vector2(ix, iy + 20), Vector2(insp_rect.end.x - 12, iy + 20), Color(0.22, 0.36, 0.40, 0.8), 1.0)

		# Wrapped description
		var lines: Array[String] = _wrap_text(str(sel["description"]), 38)
		for li in range(mini(lines.size(), 6)):
			draw_string(font, Vector2(ix, iy + 36 + li * 13), lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.76, 0.82, 0.82))

		# 4 action buttons inside inspector bottom
		var by1: float = insp_rect.end.y - 50.0 - o.y
		var by2: float = insp_rect.end.y - 26.0 - o.y
		var bx1: float = insp_rect.position.x + 12.0 - o.x
		var bx2: float = insp_rect.position.x + 136.0 - o.x

		_draw_action_btn("use", Rect2(bx1, by1, 114, 19), "USAR / EXAMINAR", Color(0.12, 0.25, 0.23), Color(0.48, 0.88, 0.76), true)
		_draw_action_btn("rotate", Rect2(bx2, by1, 114, 19), "ROTACIONAR [R]", Color(0.18, 0.16, 0.10), Color(0.90, 0.70, 0.38), int(sel["base_w"]) != int(sel["base_h"]))
		_draw_action_btn("move", Rect2(bx1, by2, 114, 19), "MOVER NA GRADE", Color(0.11, 0.16, 0.22), Color(0.45, 0.68, 0.82), true)
		_draw_action_btn("discard", Rect2(bx2, by2, 114, 19), "DESCARTAR", Color(0.20, 0.10, 0.11), Color(0.84, 0.38, 0.36), not bool(sel["key_item"]))


func _draw_action_btn(key: String, local_rect: Rect2, label: String, bg: Color, border: Color, enabled: bool) -> void:
	_btn_rects[key] = local_rect
	var abs_rect := Rect2(_panel_rect.position + local_rect.position, local_rect.size)
	var b_col: Color = bg if enabled else Color(0.08, 0.09, 0.11, 0.7)
	var brd: Color = border if enabled else Color(0.24, 0.28, 0.30, 0.6)
	var txt_col: Color = Color(0.92, 0.96, 0.94) if enabled else Color(0.42, 0.48, 0.50)
	draw_rect(abs_rect, b_col, true)
	draw_rect(abs_rect, brd, false, 1.0)
	draw_string(ThemeDB.fallback_font, abs_rect.position + Vector2(8, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, txt_col)


func _draw_item_icon(item: Dictionary, rect: Rect2, rotated: bool, alpha: float) -> void:
	var iid: String = str(item["id"])
	if not _icon_cache.has(iid):
		return
	var tex: Texture2D = _icon_cache[iid]
	var center: Vector2 = rect.get_center()
	var mod := Color(1, 1, 1, alpha)
	if rotated:
		var draw_size := Vector2(rect.size.y - 4, rect.size.x - 4)
		draw_set_transform(center, PI * 0.5, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-draw_size * 0.5, draw_size), false, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var draw_size := Vector2(rect.size.x - 4, rect.size.y - 4)
		draw_texture_rect(tex, Rect2(center - draw_size * 0.5, draw_size), false, mod)


func _can_combine_preview(src: Dictionary, dst: Dictionary) -> bool:
	if dst.is_empty() or int(src["uid"]) == int(dst["uid"]):
		return false
	if str(src["id"]) == str(dst["id"]) and int(dst["max_stack"]) > 1:
		return true
	if (str(src["id"]) == "ammo_9mm" and str(dst["id"]) == "pistol_voss9") or (str(dst["id"]) == "ammo_9mm" and str(src["id"]) == "pistol_voss9"):
		return true
	return false


func _wrap_text(text: String, max_chars: int) -> Array[String]:
	var words: PackedStringArray = text.split(" ")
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
