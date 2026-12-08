class_name WarehouseInventoryUI
extends Control

# Inventario tatico em grade 6x4 (Resident Evil 4 x Signalis) integrado a versao de teste do Deposito
const COLS: int = 6
const ROWS: int = 4
const CELL_PX: int = 28

const TEMPLATES: Dictionary = {
	"revolver_38": {"name": "Revólver .38", "w": 2, "h": 2, "rot": true, "stack": false, "max": 1, "col": Color("#6e7e94"), "desc": "Arma principal. Munição escassa — segure RMB para focar (2× dano crítico)."},
	"faca_tatica": {"name": "Faca de Emergência", "w": 2, "h": 1, "rot": true, "stack": false, "max": 1, "col": Color("#8b99ab"), "desc": "Sempre disponível com [V]. Empurra o zumbi mesmo sem balas."},
	"lanterna":    {"name": "Lanterna Tática", "w": 1, "h": 1, "rot": false, "stack": false, "max": 1, "col": Color("#d8a448"), "desc": "Alternável com [F]. Revela o depósito mas pode atrair o Stalker."},
	"municao_38":  {"name": "Cartuchos .38", "w": 1, "h": 1, "rot": false, "stack": true, "max": 12, "col": Color("#c99840"), "desc": "Ponta oca .38. Clique em COMBINAR ou pressione [R] fora do inventário."},
	"kit_medico":  {"name": "Kit de Campo", "w": 1, "h": 2, "rot": true, "stack": false, "max": 1, "col": Color("#c8d4e0"), "desc": "Restaura +50 HP. Pode ser usado aqui ou com [Q]."},
	"chave_porta": {"name": "Chave da Porta Metálica", "w": 1, "h": 1, "rot": false, "stack": false, "max": 1, "col": Color("#e8b44c"), "desc": "Chave pesada do cadeado da saída NE do depósito."},
}

var _player: WarehousePlayer = null
var _items: Array[Dictionary] = []
var _next_uid: int = 1
var _selected_uid: int = -1
var _drag: Dictionary = {}
var _feedback: String = "Arraste itens | [R] Girar | [Tab] Fechar"
var _grid_origin := Vector2(124, 96)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func bind_player(p: WarehousePlayer) -> void:
	_player = p
	reset_inventory()


func reset_inventory() -> void:
	_items.clear()
	_next_uid = 1
	_drag.clear()
	_spawn("revolver_38", 0, 0, false, 1)
	_spawn("faca_tatica", 2, 0, false, 1)
	_spawn("lanterna", 2, 1, false, 1)
	if _player != null and _player.ammo_reserve > 0:
		_spawn("municao_38", 4, 0, false, _player.ammo_reserve)
	if _player != null and _player.medkits > 0:
		_spawn("kit_medico", 5, 0, false, 1)
	_selected_uid = 1
	queue_redraw()


func sync_from_player() -> void:
	if _player == null:
		return
	# Mantem pilha de municao, medkits e chave sincronizados com o HUD rapido
	var cur_ammo: int = 0
	var cur_med: int = 0
	var has_key_item: bool = false
	for it in _items:
		if String(it["tid"]) == "municao_38":
			cur_ammo += int(it["count"])
		elif String(it["tid"]) == "kit_medico":
			cur_med += 1
		elif String(it["tid"]) == "chave_porta":
			has_key_item = true

	if _player.ammo_reserve > cur_ammo:
		add_item("municao_38", _player.ammo_reserve - cur_ammo)
	elif _player.ammo_reserve < cur_ammo:
		_consume_ammo(cur_ammo - _player.ammo_reserve)

	while cur_med < _player.medkits:
		if add_item("kit_medico", 1) <= 0:
			break
		cur_med += 1
	while cur_med > _player.medkits:
		_remove_one("kit_medico")
		cur_med -= 1

	if _player.has_door_key and not has_key_item:
		add_item("chave_porta", 1)
	queue_redraw()


func toggle_open() -> bool:
	if visible and not _drag.is_empty():
		_cancel_drag()
	visible = not visible
	if visible:
		sync_from_player()
	queue_redraw()
	return visible


func add_item(tid: String, count: int = 1) -> int:
	var tpl: Dictionary = TEMPLATES.get(tid, {})
	if tpl.is_empty():
		return 0
	var rem: int = count
	if bool(tpl["stack"]):
		for it in _items:
			if String(it["tid"]) == tid and int(it["count"]) < int(tpl["max"]):
				var add_n: int = mini(rem, int(tpl["max"]) - int(it["count"]))
				it["count"] = int(it["count"]) + add_n
				rem -= add_n
				if rem <= 0:
					return count
	while rem > 0:
		var placed: bool = false
		var rots: Array[bool] = [false]
		if bool(tpl["rot"]):
			rots.append(true)
		for rot in rots:
			for y in range(ROWS):
				for x in range(COLS):
					var fake := {"tid": tid, "rotated": rot}
					if _can_place(fake, x, y, rot, -1):
						var chunk: int = mini(rem, int(tpl["max"])) if bool(tpl["stack"]) else 1
						_spawn(tid, x, y, rot, chunk)
						rem -= chunk
						placed = true
						break
				if placed:
					break
			if placed:
				break
		if not placed:
			break
	queue_redraw()
	return count - rem


func _consume_ammo(amount: int) -> void:
	var need: int = amount
	for i in range(_items.size() - 1, -1, -1):
		if need <= 0:
			break
		if String(_items[i]["tid"]) == "municao_38":
			var take: int = mini(need, int(_items[i]["count"]))
			_items[i]["count"] = int(_items[i]["count"]) - take
			need -= take
			if int(_items[i]["count"]) <= 0:
				_items.remove_at(i)


func _remove_one(tid: String) -> void:
	for i in range(_items.size() - 1, -1, -1):
		if String(_items[i]["tid"]) == tid:
			_items.remove_at(i)
			return


func _spawn(tid: String, x: int, y: int, rot: bool, count: int) -> void:
	_items.append({"uid": _next_uid, "tid": tid, "x": x, "y": y, "rotated": rot, "count": count})
	_next_uid += 1


func _eff_size(it: Dictionary, rot: bool) -> Vector2i:
	var tpl: Dictionary = TEMPLATES[String(it["tid"])]
	return Vector2i(int(tpl["h"]), int(tpl["w"])) if rot else Vector2i(int(tpl["w"]), int(tpl["h"]))


func _can_place(it: Dictionary, gx: int, gy: int, rot: bool, ignore_uid: int) -> bool:
	var sz: Vector2i = _eff_size(it, rot)
	if gx < 0 or gy < 0 or gx + sz.x > COLS or gy + sz.y > ROWS:
		return false
	for other in _items:
		if int(other["uid"]) == ignore_uid:
			continue
		var osz: Vector2i = _eff_size(other, bool(other["rotated"]))
		var ox: int = int(other["x"])
		var oy: int = int(other["y"])
		if gx < ox + osz.x and gx + sz.x > ox and gy < oy + osz.y and gy + sz.y > oy:
			return false
	return true


func _find_by_uid(uid: int) -> int:
	for i in range(_items.size()):
		if int(_items[i]["uid"]) == uid:
			return i
	return -1


func _cancel_drag() -> void:
	if _drag.is_empty():
		return
	var idx: int = _find_by_uid(int(_drag["uid"]))
	if idx != -1:
		_items[idx]["x"] = int(_drag["ox"])
		_items[idx]["y"] = int(_drag["oy"])
		_items[idx]["rotated"] = bool(_drag["orot"])
	_drag.clear()


func try_rotate_selected() -> bool:
	var uid: int = int(_drag["uid"]) if not _drag.is_empty() else _selected_uid
	var idx: int = _find_by_uid(uid)
	if idx == -1:
		return false
	var it: Dictionary = _items[idx]
	if not bool(TEMPLATES[String(it["tid"])]["rot"]):
		_feedback = "Este item não pode girar."
		SfxSynth.play("ui_error", -7.0)
		queue_redraw()
		return false
	var nr: bool = not bool(it["rotated"])
	if not _drag.is_empty():
		it["rotated"] = nr
		_drag["valid"] = _can_place(it, int(_drag["hx"]), int(_drag["hy"]), nr, uid)
		SfxSynth.play("ui_rotate", -7.0)
		queue_redraw()
		return true
	var cx: int = int(it["x"])
	var cy: int = int(it["y"])
	for off in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
		if _can_place(it, cx + off.x, cy + off.y, nr, uid):
			it["x"] = cx + off.x
			it["y"] = cy + off.y
			it["rotated"] = nr
			_feedback = "Item rotacionado."
			SfxSynth.play("ui_rotate", -7.0)
			queue_redraw()
			return true
	_feedback = "Sem espaço na grade para girar."
	SfxSynth.play("ui_error", -7.0)
	queue_redraw()
	return false


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_R:
			try_rotate_selected()
			accept_event()
			return
	if event is InputEventMouseMotion and not _drag.is_empty():
		var m: Vector2 = event.position
		var gx: int = int(floor((m.x - _grid_origin.x) / float(CELL_PX)))
		var gy: int = int(floor((m.y - _grid_origin.y) / float(CELL_PX)))
		var idx: int = _find_by_uid(int(_drag["uid"]))
		if idx != -1:
			_drag["hx"] = gx
			_drag["hy"] = gy
			_drag["valid"] = _can_place(_items[idx], gx, gy, bool(_items[idx]["rotated"]), int(_drag["uid"]))
			queue_redraw()
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var m: Vector2 = event.position
		if event.pressed:
			# Botao USAR / RECARREGAR no painel direito
			var use_rect := Rect2(318, 224, 184, 22)
			if use_rect.has_point(m):
				_use_selected()
				accept_event()
				return
			# Clique sobre item na grade
			for it in _items:
				var sz: Vector2i = _eff_size(it, bool(it["rotated"]))
				var r := Rect2(_grid_origin.x + int(it["x"]) * CELL_PX, _grid_origin.y + int(it["y"]) * CELL_PX, sz.x * CELL_PX, sz.y * CELL_PX)
				if r.has_point(m):
					_selected_uid = int(it["uid"])
					_drag = {"uid": _selected_uid, "ox": int(it["x"]), "oy": int(it["y"]), "orot": bool(it["rotated"]), "hx": int(it["x"]), "hy": int(it["y"]), "valid": true}
					SfxSynth.play("ui_click", -8.0)
					queue_redraw()
					accept_event()
					return
		else:
			if not _drag.is_empty():
				var idx: int = _find_by_uid(int(_drag["uid"]))
				if idx != -1 and bool(_drag["valid"]):
					_items[idx]["x"] = int(_drag["hx"])
					_items[idx]["y"] = int(_drag["hy"])
					SfxSynth.play("ui_click", -8.0)
				else:
					_cancel_drag()
					SfxSynth.play("ui_error", -8.0)
				_drag.clear()
				queue_redraw()
				accept_event()


func _use_selected() -> void:
	if _player == null:
		return
	var idx: int = _find_by_uid(_selected_uid)
	if idx == -1:
		return
	var tid: String = String(_items[idx]["tid"])
	if tid == "kit_medico":
		if _player.use_medkit():
			sync_from_player()
			_feedback = "Kit de Campo usado (+50 HP)."
		else:
			_feedback = "Vitalidade já está cheia."
			SfxSynth.play("ui_error", -7.0)
	elif tid == "municao_38" or tid == "revolver_38":
		if _player.ammo_mag < _player.mag_cap and _player.ammo_reserve > 0:
			var take: int = mini(_player.mag_cap - _player.ammo_mag, _player.ammo_reserve)
			_player.ammo_mag += take
			_player.ammo_reserve -= take
			SfxSynth.play("reload", -5.0)
			_player.stats_changed.emit()
			sync_from_player()
			_feedback = "Revólver carregado (%d/%d)." % [_player.ammo_mag, _player.mag_cap]
		else:
			_feedback = "Tambor completo ou sem cartuchos."
			SfxSynth.play("ui_error", -7.0)
	else:
		_feedback = "Examinando: %s." % String(TEMPLATES[tid]["name"])
		SfxSynth.play("ui_click", -8.0)
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var f: Font = ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.03, 0.04, 0.07, 0.80))
	var panel := Rect2(108, 62, 424, 232)
	draw_rect(panel, Color("#0c111b"))
	draw_rect(panel, Color("#3a4a66"), false, 1.0)
	draw_string(f, Vector2(124, 82), "INVENTÁRIO TÁTICO (GRADE 6×4)  |  [R] GIRAR  ·  [TAB] FECHAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e8b048"))

	# Celulas 6x4
	for y in range(ROWS):
		for x in range(COLS):
			var cr := Rect2(_grid_origin.x + x * CELL_PX, _grid_origin.y + y * CELL_PX, CELL_PX - 1, CELL_PX - 1)
			draw_rect(cr, Color("#131a27"))
			draw_rect(cr, Color("#29344a"), false, 1.0)

	# Itens
	for it in _items:
		var uid: int = int(it["uid"])
		var dragging: bool = (not _drag.is_empty() and int(_drag["uid"]) == uid)
		var gx: int = int(_drag["hx"]) if dragging else int(it["x"])
		var gy: int = int(_drag["hy"]) if dragging else int(it["y"])
		var sz: Vector2i = _eff_size(it, bool(it["rotated"]))
		var r := Rect2(_grid_origin.x + gx * CELL_PX + 1, _grid_origin.y + gy * CELL_PX + 1, sz.x * CELL_PX - 3, sz.y * CELL_PX - 3)
		var tpl: Dictionary = TEMPLATES[String(it["tid"])]
		var bg: Color = Color(tpl["col"]).darkened(0.45)
		if dragging:
			bg = Color("#1b4a42") if bool(_drag["valid"]) else Color("#5c1c26")
		draw_rect(r, bg)
		draw_rect(r, Color("#66d9b8") if uid == _selected_uid else Color(tpl["col"]), false, 1.0)
		draw_string(f, r.position + Vector2(4, 13), String(tpl["name"]).substr(0, sz.x * 5), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 6, 8, Color("#e8eef8"))
		if int(it["count"]) > 1:
			draw_string(f, r.position + Vector2(r.size.x - 16, r.size.y - 4), "x%d" % int(it["count"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f2c652"))

	# Painel de inspecao direito
	var info := Rect2(308, 96, 204, 160)
	draw_rect(info, Color("#101624"))
	draw_rect(info, Color("#2c3850"), false, 1.0)
	var sidx: int = _find_by_uid(_selected_uid)
	if sidx != -1:
		var tpl: Dictionary = TEMPLATES[String(_items[sidx]["tid"])]
		draw_string(f, Vector2(318, 116), String(tpl["name"]), HORIZONTAL_ALIGNMENT_LEFT, 186, 11, Color("#e8b048"))
		draw_multiline_string(f, Vector2(318, 136), String(tpl["desc"]), HORIZONTAL_ALIGNMENT_LEFT, 184, 9, -1, Color("#cfd9ea"))
		var use_r := Rect2(318, 224, 184, 22)
		draw_rect(use_r, Color("#192a36"))
		draw_rect(use_r, Color("#66d9b8"), false, 1.0)
		draw_string(f, Vector2(342, 239), "USAR / COMBINAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#66d9b8"))

	draw_string(f, Vector2(124, 276), _feedback, HORIZONTAL_ALIGNMENT_LEFT, 390, 9, Color("#9bb0cc"))
