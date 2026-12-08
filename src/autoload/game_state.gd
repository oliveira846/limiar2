extends Node

signal inventory_changed
signal player_stats_changed
signal subtitle_requested(speaker: String, text: String, duration: float)
signal toast_requested(text: String, color: Color, duration: float)
signal tape_played
signal game_state_changed
signal game_reset

const GRID_COLS: int = 6
const GRID_ROWS: int = 4
const MAX_HP: int = 100
const DRUM_CAP: int = 6

const COL_BG_ABYSS := Color("#07090e")
const COL_SHADOW_SLATE := Color("#0d121c")
const COL_UI_PANEL := Color("#0c1018")
const COL_UI_PANEL_ALT := Color("#121824")
const COL_UI_BORDER := Color("#39465e")
const COL_UI_CYAN := Color("#66d9b8")
const COL_UI_AMBER := Color("#e8a838")
const COL_UI_CRIMSON := Color("#d93848")
const COL_UI_TEXT := Color("#dde4f0")
const COL_UI_MUTED := Color("#7c8ba3")

const ITEM_TEMPLATES: Dictionary = {
	"revolver_38": {
		"id": "revolver_38",
		"name_pt": "Revólver .38",
		"category": "arma",
		"w": 2,
		"h": 2,
		"rotatable": true,
		"stackable": false,
		"max_stack": 1,
		"discardable": false,
		"desc_pt": "Revólver de serviço oxidado.\nO tambor gira com peso metálico seco.\nCombine com Cartuchos .38 para recarregar.",
	},
	"gravador_fita": {
		"id": "gravador_fita",
		"name_pt": "Gravador Portátil",
		"category": "pista",
		"w": 2,
		"h": 1,
		"rotatable": true,
		"stackable": false,
		"max_stack": 1,
		"discardable": false,
		"desc_pt": "Gravador de campo da Miriam.\nCabeçote calibrado para restaurar fitas\nmagnéticas antigas de Santa Áurea.",
	},
	"lanterna": {
		"id": "lanterna",
		"name_pt": "Lanterna Forense",
		"category": "ferramenta",
		"w": 1,
		"h": 1,
		"rotatable": false,
		"stackable": false,
		"max_stack": 1,
		"discardable": false,
		"desc_pt": "Lanterna direcional de corpo metálico.\nAlternável com [F]. Revela ameaças na\npenumbra, mas atrai o Eco da Triagem.",
	},
	"kit_medico": {
		"id": "kit_medico",
		"name_pt": "Kit de Campo",
		"category": "cura",
		"w": 1,
		"h": 2,
		"rotatable": true,
		"stackable": false,
		"max_stack": 1,
		"discardable": true,
		"desc_pt": "Compressa estéril presa com esparadrapo\ne frasco antisséptico.\nRestaura +50 pontos de vitalidade.",
	},
	"municao_38": {
		"id": "municao_38",
		"name_pt": "Cartuchos .38",
		"category": "municao",
		"w": 1,
		"h": 1,
		"rotatable": false,
		"stackable": true,
		"max_stack": 12,
		"discardable": true,
		"desc_pt": "Munição de chumbo ponta oca.\nEscassa o suficiente para exigir calma\nantes do gatilho. Combine com Revólver .38.",
	},
	"fita_01": {
		"id": "fita_01",
		"name_pt": "Fita #01: Voz de Clara",
		"category": "pista",
		"w": 1,
		"h": 1,
		"rotatable": false,
		"stackable": false,
		"max_stack": 1,
		"discardable": false,
		"desc_pt": "Etiqueta datilografada: 'TRIAGEM 04 — CLARA'.\nA voz soa idêntica a uma irmã que\nMiriam não se recorda de ter tido.",
	},
	"chave_ala_oeste": {
		"id": "chave_ala_oeste",
		"name_pt": "Chave da Ala Oeste",
		"category": "chave",
		"w": 1,
		"h": 1,
		"rotatable": false,
		"stackable": false,
		"max_stack": 1,
		"discardable": false,
		"desc_pt": "Chave pesada de latão com plaqueta:\n'ALA OESTE — CORREDOR B'.\nItem essencial (não descartável).",
	},
}

# Estado principal da sessão
var game_started: bool = false
var paused: bool = false
var inventory_open: bool = false
var victory: bool = false
var game_over: bool = false
var door_unlocked: bool = false

# Estado da jogadora (Miriam)
var hp: int = MAX_HP
var max_hp: int = MAX_HP
var ammo_drum: int = DRUM_CAP
var drum_cap: int = DRUM_CAP
var flashlight_on: bool = true
var focus: float = 0.0
var is_aiming: bool = false
var reload_timer: float = 0.0
var tape_01_collected: bool = false
var tape_01_played: bool = false
var anomaly_dissolved: bool = false

# Caches do cenário (anti-soft-lock: chave e munição rastreadas separadamente)
var caches: Dictionary = {}

# Inventário em grade 6x4
var inv_items: Array[Dictionary] = []
var next_uid: int = 1
var selected_uid: int = -1
var combining_uid: int = -1
var drag_state: Dictionary = {} # {} quando vazio, senão {uid, orig_x, orig_y, orig_rot, hover_x, hover_y, valid, grab_offset}
var inv_feedback_text: String = "Arraste itens, [R] para girar, clique em Combinar."
var inv_feedback_color: Color = COL_UI_MUTED
var inv_feedback_timer: float = 4.0


func _ready() -> void:
	reset_game(false)


func reset_game(keep_started: bool = true) -> void:
	game_started = keep_started
	paused = false
	inventory_open = false
	victory = false
	game_over = false
	door_unlocked = false

	hp = MAX_HP
	max_hp = MAX_HP
	ammo_drum = DRUM_CAP
	drum_cap = DRUM_CAP
	flashlight_on = true
	focus = 0.0
	is_aiming = false
	reload_timer = 0.0
	tape_01_collected = false
	tape_01_played = false
	anomaly_dissolved = false

	caches = {
		"fita_balcao": {"done": false},
		"mesa_arquivo": {"key_remaining": true, "ammo_remaining": 4, "done": false},
		"armario_enf": {"done": false},
		"caixa_sup": {"ammo_remaining": 5, "done": false},
		"porta_oeste": {"done": false},
	}

	inv_items.clear()
	next_uid = 1
	drag_state.clear()
	combining_uid = -1

	_spawn_initial_item("revolver_38", 0, 0, false, 1)
	_spawn_initial_item("gravador_fita", 2, 0, false, 1)
	_spawn_initial_item("lanterna", 2, 1, false, 1)
	_spawn_initial_item("municao_38", 4, 0, false, 6)
	_spawn_initial_item("kit_medico", 5, 0, false, 1)

	selected_uid = 1
	set_inv_feedback("Arraste itens, [R] para girar, clique em Combinar.", COL_UI_MUTED, 4.0)

	emit_signal("inventory_changed")
	emit_signal("player_stats_changed")
	emit_signal("game_state_changed")
	emit_signal("game_reset")
	if keep_started:
		emit_signal("toast_requested", "Recepção de Santa Áurea — Localize a Fita #01 e a Chave da Ala Oeste.", COL_UI_CYAN, 4.5)


func _spawn_initial_item(template_id: String, x: int, y: int, rotated: bool, count: int) -> void:
	inv_items.append({
		"uid": next_uid,
		"template_id": template_id,
		"x": x,
		"y": y,
		"rotated": rotated,
		"count": count,
	})
	next_uid += 1


func start_game() -> void:
	game_started = true
	paused = false
	emit_signal("game_state_changed")
	emit_signal("toast_requested", "Recepção de Santa Áurea — Localize a Fita #01 e a Chave da Ala Oeste.", COL_UI_CYAN, 4.5)


func set_paused(value: bool) -> void:
	if not game_started or victory or game_over:
		return
	paused = value
	emit_signal("game_state_changed")


func toggle_inventory() -> void:
	if not game_started or paused or victory or game_over:
		return
	if inventory_open and not drag_state.is_empty():
		cancel_drag()
	inventory_open = not inventory_open
	combining_uid = -1
	emit_signal("inventory_changed")
	emit_signal("game_state_changed")


func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	emit_signal("player_stats_changed")


func apply_damage(amount: int) -> void:
	if victory or game_over:
		return
	hp = maxi(0, hp - amount)
	if hp <= 0:
		game_over = true
		inventory_open = false
		if not drag_state.is_empty():
			cancel_drag()
		emit_signal("game_state_changed")
	emit_signal("player_stats_changed")


func trigger_victory() -> void:
	door_unlocked = true
	victory = true
	inventory_open = false
	if not drag_state.is_empty():
		cancel_drag()
	emit_signal("game_state_changed")


func request_toast(text: String, color: Color = COL_UI_CYAN, duration: float = 3.2) -> void:
	emit_signal("toast_requested", text, color, duration)


func play_tape_01() -> void:
	tape_01_played = true
	emit_signal(
		"subtitle_requested",
		"FITA #01 — VOZ DE CLARA",
		"\"Miriam... se ainda estiver na recepção, apagaram a Ala Oeste antes da evacuação. A chave ficou no arquivo dos fundos.\"",
		6.5
	)
	emit_signal("tape_played")
	emit_signal("player_stats_changed")


# =============================================================================
# MOTOR DO INVENTÁRIO EM GRADE 6x4
# =============================================================================

func get_template(template_id: String) -> Dictionary:
	return ITEM_TEMPLATES.get(template_id, {})


func get_item_dims(item: Dictionary) -> Vector2i:
	var tpl: Dictionary = get_template(String(item.get("template_id", "")))
	var bw: int = int(tpl.get("w", 1))
	var bh: int = int(tpl.get("h", 1))
	if bool(item.get("rotated", false)):
		return Vector2i(bh, bw)
	return Vector2i(bw, bh)


func get_item_by_uid(uid: int) -> Dictionary:
	for it in inv_items:
		if int(it["uid"]) == uid:
			return it
	return {}


func _find_item_index(uid: int) -> int:
	for i in range(inv_items.size()):
		if int(inv_items[i]["uid"]) == uid:
			return i
	return -1


func can_place_item(item: Dictionary, gx: int, gy: int, rotated: bool, ignore_uid: int = -1) -> bool:
	var tpl: Dictionary = get_template(String(item.get("template_id", "")))
	if tpl.is_empty():
		return false
	var w: int = int(tpl["h"]) if rotated else int(tpl["w"])
	var h: int = int(tpl["w"]) if rotated else int(tpl["h"])
	if gx < 0 or gy < 0 or gx + w > GRID_COLS or gy + h > GRID_ROWS:
		return false

	for other in inv_items:
		if int(other["uid"]) == ignore_uid:
			continue
		var od: Vector2i = get_item_dims(other)
		var ox: int = int(other["x"])
		var oy: int = int(other["y"])
		var overlap_x: bool = gx < ox + od.x and gx + w > ox
		var overlap_y: bool = gy < oy + od.y and gy + h > oy
		if overlap_x and overlap_y:
			return false
	return true


func try_add_item(template_id: String, count: int = 1) -> Dictionary:
	var tpl: Dictionary = get_template(template_id)
	if tpl.is_empty() or count <= 0:
		return {"added": 0, "remaining": count}

	var max_stack: int = int(tpl.get("max_stack", 1))
	var stackable: bool = bool(tpl.get("stackable", false))
	var rotatable: bool = bool(tpl.get("rotatable", false))
	var remaining: int = count
	var added: int = 0

	if stackable:
		for existing in inv_items:
			if remaining <= 0:
				break
			if String(existing["template_id"]) == template_id and int(existing["count"]) < max_stack:
				var add_here: int = mini(remaining, max_stack - int(existing["count"]))
				existing["count"] = int(existing["count"]) + add_here
				remaining -= add_here
				added += add_here

	while remaining > 0:
		var batch: int = mini(remaining, max_stack) if stackable else 1
		var probe: Dictionary = {"uid": -1, "template_id": template_id, "x": 0, "y": 0, "rotated": false, "count": batch}
		var placed: bool = false
		var rots: Array[bool] = [false]
		if rotatable:
			rots.append(true)
		for rot in rots:
			for y in range(GRID_ROWS):
				if placed:
					break
				for x in range(GRID_COLS):
					if can_place_item(probe, x, y, rot, -1):
						inv_items.append({
							"uid": next_uid,
							"template_id": template_id,
							"x": x,
							"y": y,
							"rotated": rot,
							"count": batch,
						})
						next_uid += 1
						remaining -= batch
						added += batch
						placed = true
						break
			if placed:
				break
		if not placed:
			break

	if added > 0:
		if template_id == "fita_01":
			tape_01_collected = true
		emit_signal("inventory_changed")
		emit_signal("player_stats_changed")
	return {"added": added, "remaining": remaining}


func add_item_to_inventory(template_id: String, count: int = 1) -> bool:
	var res: Dictionary = try_add_item(template_id, count)
	return int(res["added"]) > 0


func has_item(template_id: String) -> bool:
	for it in inv_items:
		if String(it["template_id"]) == template_id:
			return true
	return false


func find_item_at_grid(gx: int, gy: int) -> Dictionary:
	for it in inv_items:
		var d: Vector2i = get_item_dims(it)
		var ix: int = int(it["x"])
		var iy: int = int(it["y"])
		if gx >= ix and gx < ix + d.x and gy >= iy and gy < iy + d.y:
			return it
	return {}


func total_reserve_ammo() -> int:
	var total: int = 0
	for it in inv_items:
		if String(it["template_id"]) == "municao_38":
			total += int(it["count"])
	return total


func consume_reserve_ammo(amount: int) -> int:
	var need: int = amount
	for i in range(inv_items.size() - 1, -1, -1):
		if need <= 0:
			break
		var it: Dictionary = inv_items[i]
		if String(it["template_id"]) != "municao_38":
			continue
		var take: int = mini(need, int(it["count"]))
		it["count"] = int(it["count"]) - take
		need -= take
		if int(it["count"]) <= 0:
			var removed_uid: int = int(it["uid"])
			inv_items.remove_at(i)
			if selected_uid == removed_uid:
				selected_uid = int(inv_items[0]["uid"]) if not inv_items.is_empty() else -1
	var consumed: int = amount - need
	if consumed > 0:
		emit_signal("inventory_changed")
		emit_signal("player_stats_changed")
	return consumed


func set_inv_feedback(text: String, color: Color = COL_UI_CYAN, duration: float = 3.2) -> void:
	inv_feedback_text = text
	inv_feedback_color = color
	inv_feedback_timer = duration


func begin_drag(uid: int, grab_offset: Vector2) -> bool:
	var it: Dictionary = get_item_by_uid(uid)
	if it.is_empty():
		return false
	selected_uid = uid
	drag_state = {
		"uid": uid,
		"orig_x": int(it["x"]),
		"orig_y": int(it["y"]),
		"orig_rot": bool(it["rotated"]),
		"hover_x": int(it["x"]),
		"hover_y": int(it["y"]),
		"valid": true,
		"grab_offset": grab_offset,
	}
	emit_signal("inventory_changed")
	return true


func update_drag(hover_x: int, hover_y: int) -> void:
	if drag_state.is_empty():
		return
	var uid: int = int(drag_state["uid"])
	var it: Dictionary = get_item_by_uid(uid)
	if it.is_empty():
		drag_state.clear()
		return
	drag_state["hover_x"] = hover_x
	drag_state["hover_y"] = hover_y
	drag_state["valid"] = can_place_item(it, hover_x, hover_y, bool(it["rotated"]), uid)


func commit_drag() -> bool:
	if drag_state.is_empty():
		return false
	var uid: int = int(drag_state["uid"])
	var idx: int = _find_item_index(uid)
	var placed_ok: bool = false
	if idx != -1:
		var it: Dictionary = inv_items[idx]
		if bool(drag_state["valid"]):
			it["x"] = int(drag_state["hover_x"])
			it["y"] = int(drag_state["hover_y"])
			placed_ok = true
		else:
			it["x"] = int(drag_state["orig_x"])
			it["y"] = int(drag_state["orig_y"])
			it["rotated"] = bool(drag_state["orig_rot"])
			set_inv_feedback("Posição inválida — item restaurado.", COL_UI_CRIMSON)
	drag_state.clear()
	emit_signal("inventory_changed")
	return placed_ok


func cancel_drag() -> void:
	if drag_state.is_empty():
		return
	var uid: int = int(drag_state["uid"])
	var idx: int = _find_item_index(uid)
	if idx != -1:
		inv_items[idx]["x"] = int(drag_state["orig_x"])
		inv_items[idx]["y"] = int(drag_state["orig_y"])
		inv_items[idx]["rotated"] = bool(drag_state["orig_rot"])
	drag_state.clear()
	emit_signal("inventory_changed")


func try_rotate_item(uid: int) -> Dictionary:
	var idx: int = _find_item_index(uid)
	if idx == -1:
		return {"ok": false, "reason": "not_found"}
	var it: Dictionary = inv_items[idx]
	var tpl: Dictionary = get_template(String(it["template_id"]))

	if not bool(tpl.get("rotatable", false)):
		set_inv_feedback("Este item possui orientação fixa.", COL_UI_AMBER)
		return {"ok": false, "reason": "fixed"}

	# Durante arraste ativo
	if not drag_state.is_empty() and int(drag_state["uid"]) == uid:
		it["rotated"] = not bool(it["rotated"])
		drag_state["valid"] = can_place_item(it, int(drag_state["hover_x"]), int(drag_state["hover_y"]), bool(it["rotated"]), uid)
		emit_signal("inventory_changed")
		return {"ok": true, "dragging": true}

	# Em repouso na grade (com nudging atômico sem auto-colisão)
	var next_rot: bool = not bool(it["rotated"])
	var cur_x: int = int(it["x"])
	var cur_y: int = int(it["y"])
	var offsets: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(-1, 0),
		Vector2i(0, -1),
		Vector2i(-1, -1),
	]
	for off in offsets:
		if can_place_item(it, cur_x + off.x, cur_y + off.y, next_rot, uid):
			it["x"] = cur_x + off.x
			it["y"] = cur_y + off.y
			it["rotated"] = next_rot
			set_inv_feedback("%s rotacionado." % String(tpl["name_pt"]), COL_UI_CYAN)
			emit_signal("inventory_changed")
			return {"ok": true, "nudged": off != Vector2i.ZERO}

	set_inv_feedback("Sem espaço livre na grade para rotacionar.", COL_UI_CRIMSON)
	return {"ok": false, "reason": "blocked"}


func use_selected_item(uid: int) -> Dictionary:
	var idx: int = _find_item_index(uid)
	if idx == -1:
		return {"ok": false, "sound": "ui_error"}
	var it: Dictionary = inv_items[idx]
	var tid: String = String(it["template_id"])
	var tpl: Dictionary = get_template(tid)

	if tid == "kit_medico":
		if hp >= max_hp:
			set_inv_feedback("Vitalidade já está em 100%.", COL_UI_AMBER)
			return {"ok": false, "sound": "ui_error"}
		hp = mini(max_hp, hp + 50)
		inv_items.remove_at(idx)
		selected_uid = int(inv_items[0]["uid"]) if not inv_items.is_empty() else -1
		set_inv_feedback("Kit de Campo aplicado (+50 HP).", COL_UI_CYAN)
		emit_signal("inventory_changed")
		emit_signal("player_stats_changed")
		return {"ok": true, "sound": "ui_heal"}

	if tid == "fita_01" or tid == "gravador_fita":
		if not has_item("fita_01"):
			set_inv_feedback("Nenhuma fita inserida. Pegue a Fita #01 no balcão.", COL_UI_AMBER)
			return {"ok": false, "sound": "ui_error"}
		play_tape_01()
		set_inv_feedback("Reproduzindo Fita #01 no Gravador Portátil...", COL_UI_AMBER)
		return {"ok": true, "sound": "tape_play"}

	if tid == "lanterna":
		toggle_flashlight()
		set_inv_feedback("Lanterna Forense %s." % ("ligada" if flashlight_on else "desligada"), COL_UI_CYAN)
		return {"ok": true, "sound": "flashlight_click"}

	if tid == "municao_38":
		return reload_revolver_from_inventory()

	set_inv_feedback("%s já está equipado." % String(tpl["name_pt"]), COL_UI_TEXT)
	return {"ok": true, "sound": "ui_click"}


func reload_revolver_from_inventory() -> Dictionary:
	var needed: int = drum_cap - ammo_drum
	if needed <= 0:
		set_inv_feedback("Tambor já está completo (%d/%d)." % [ammo_drum, drum_cap], COL_UI_AMBER)
		return {"ok": false, "sound": "ui_error"}
	var loaded: int = consume_reserve_ammo(needed)
	if loaded <= 0:
		set_inv_feedback("Sem cartuchos .38 na reserva.", COL_UI_CRIMSON)
		return {"ok": false, "sound": "empty_click"}
	ammo_drum += loaded
	set_inv_feedback("+%d cartucho(s) no tambor (%d/%d)." % [loaded, ammo_drum, drum_cap], COL_UI_CYAN)
	emit_signal("player_stats_changed")
	return {"ok": true, "loaded": loaded, "sound": "reload"}


func combine_items(uid_a: int, uid_b: int) -> Dictionary:
	var a: Dictionary = get_item_by_uid(uid_a)
	var b: Dictionary = get_item_by_uid(uid_b)
	combining_uid = -1
	if a.is_empty() or b.is_empty() or uid_a == uid_b:
		emit_signal("inventory_changed")
		return {"ok": false, "sound": "ui_error"}

	var pair: Array[String] = [String(a["template_id"]), String(b["template_id"])]
	pair.sort()
	var key: String = "%s+%s" % [pair[0], pair[1]]

	if key == "municao_38+revolver_38":
		var res: Dictionary = reload_revolver_from_inventory()
		emit_signal("inventory_changed")
		return res
	if key == "fita_01+gravador_fita":
		play_tape_01()
		set_inv_feedback("Fita #01 acoplada ao Gravador Portátil.", COL_UI_AMBER)
		emit_signal("inventory_changed")
		return {"ok": true, "sound": "tape_play"}

	set_inv_feedback("Esses itens não podem ser combinados.", COL_UI_CRIMSON)
	emit_signal("inventory_changed")
	return {"ok": false, "sound": "ui_error"}


func examine_item_details(uid: int) -> Dictionary:
	var it: Dictionary = get_item_by_uid(uid)
	if it.is_empty():
		return {}
	var tpl: Dictionary = get_template(String(it["template_id"]))
	var dims: Vector2i = get_item_dims(it)
	return {
		"name_pt": tpl.get("name_pt", ""),
		"category": String(tpl.get("category", "")).to_upper(),
		"dims": dims,
		"desc_pt": tpl.get("desc_pt", ""),
		"count": int(it.get("count", 1)),
		"stackable": bool(tpl.get("stackable", false)),
		"template_id": String(it["template_id"]),
		"rotated": bool(it.get("rotated", false)),
	}
