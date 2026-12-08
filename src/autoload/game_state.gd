extends Node

## Central game state, 6x4 Grid Inventory model, lore catalog, and Web-safe SFX pool.

signal hp_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float, exhausted: bool)
signal ammo_changed(in_mag: int, mag_size: int, reserve: int)
signal inventory_changed()
signal inventory_toggled(is_open: bool)
signal flashlight_toggled(enabled: bool)
signal document_opened(title: String, body: String)
signal toast_requested(message: String, color: Color)
signal objective_changed(text: String)
signal slice_completed(stats: Dictionary)
signal player_died()

const GRID_COLS: int = 6
const GRID_ROWS: int = 4
const MAG_CAPACITY: int = 8

var max_hp: float = 100.0
var hp: float = 100.0
var max_stamina: float = 100.0
var stamina: float = 100.0
var stamina_exhausted: bool = false

var ammo_in_mag: int = 7
var flashlight_on: bool = true
var inventory_open: bool = false
var document_open: bool = false
var title_active: bool = true
var game_over: bool = false
var slice_finished: bool = false
var exit_unlocking: bool = false
var modal_close_cooldown: float = 0.0

var current_objective: String = "Investigue a Ala Leste e encontre o Cartão do Setor B"
var items: Array[Dictionary] = []
var _next_uid: int = 1

var stats: Dictionary = {
	"shots_fired": 0,
	"cadenced_shots": 0,
	"shots_hit": 0,
	"files_read": 0,
	"eco_defeated": false,
	"elapsed_time": 0.0,
}

var _read_docs: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0

const ITEM_DB: Dictionary = {
	"pistol_voss9": {
		"name": "Pistola 9mm 'Voss-9'",
		"base_w": 2,
		"base_h": 1,
		"max_stack": 1,
		"category": "weapon",
		"key_item": true,
		"icon": "res://assets/ui/icon_pistol_2x1.png",
		"description": "Pistola semiautomática compacta 9mm. Segure [RMB/ESPAÇO] para estabilizar a mira cadenciada e disparar com precisão crítica.",
	},
	"flashlight": {
		"name": "Lanterna Tática",
		"base_w": 2,
		"base_h": 1,
		"max_stack": 1,
		"category": "tool",
		"key_item": true,
		"icon": "res://assets/ui/icon_flashlight_2x1.png",
		"description": "Feixe direcional de halogênio. Pressione [F] para alternar. Apagá-la reduz a detecção no escuro.",
	},
	"ammo_9mm": {
		"name": "Munição 9mm",
		"base_w": 1,
		"base_h": 1,
		"max_stack": 16,
		"category": "ammo",
		"key_item": false,
		"icon": "res://assets/ui/icon_ammo_1x1.png",
		"description": "Cartuchos 9×19mm Parabellum. Combine com outra caixa para empilhar ou arraste sobre a Voss-9 para recarregar.",
	},
	"medkit": {
		"name": "Kit Médico de Campo",
		"base_w": 1,
		"base_h": 2,
		"max_stack": 1,
		"category": "consumable",
		"key_item": false,
		"icon": "res://assets/ui/icon_medkit_1x2.png",
		"description": "Ataduras estéreis e antisséptico do Hospital Santa Áurea. Restaura +45 de integridade física. Pressione [R] ao mover para rotacionar.",
	},
	"tape_elisa": {
		"name": "Fita #01 — Voz de Elisa",
		"base_w": 1,
		"base_h": 1,
		"max_stack": 1,
		"category": "lore",
		"key_item": true,
		"icon": "res://assets/ui/icon_tape_1x1.png",
		"description": "Fita magnética enviada a Miriam. A voz na gravação afirma ser sua irmã, gravada no subsolo do Hospital Santa Áurea.",
	},
	"keycard_b": {
		"name": "Cartão — Setor B",
		"base_w": 1,
		"base_h": 1,
		"max_stack": 1,
		"category": "key",
		"key_item": true,
		"icon": "res://assets/ui/icon_keycard_1x1.png",
		"description": "Credencial magnética de acesso restrito ao Subsolo — Setor B (Projeto Limiar). Abre a porta blindada da Ala Leste.",
	},
}

const LORE_DOCS: Dictionary = {
	"tape_elisa": {
		"title": "FITA #01 — REGISTRO MAGNÉTICO (VOZ DE ELISA)",
		"body": "[CHIADO MAGNÉTICO — 00:14]\n\n\"Miriam... se você conseguiu restaurar esta faixa, não escute as fitas do arquivo sem desligar o corredor.\nEles disseram que a Ala Leste ficou sem energia no dia 11, mas os gravadores continuam rodando sozinhos.\n\nO cartão do Setor B caiu perto da escadaria leste. Algo ainda anda por ali repetindo as nossas vozes.\nNão apresse o disparo... espere o sinal estabilizar.\"\n\n[FIM DA FAIXA — SINAL PERDIDO]",
	},
	"file_001": {
		"title": "FILE #001 — REGISTRO DE OCORRÊNCIA (17/08/1998)",
		"body": "LOCAL: Hospital Santa Áurea — Ala Leste (Interditada)\nSTATUS: ARQUIVADO\n\nÀs 23h47, a segurança registrou ruídos semelhantes a uma conversa entre duas pessoas na Ala Leste.\nNa inspeção às 00h12, nenhuma presença física foi encontrada.\n\nOBSERVAÇÃO: A ala permanece sem energia elétrica desde o dia 11.\n\nANOTAÇÃO A LÁPIS (HELENA VOSS):\n\"Não é falha elétrica. O gravador do corredor captou ressonância vinda do Setor B. O cartão de acesso ficou com o vigia próximo à porta blindada.\"",
	},
	"tape_deck": {
		"title": "GRAVADOR DE ROLO — SALA DA ALA LESTE",
		"body": "Os carretéis giram lentamente mesmo com o cabo desconectado da tomada.\n\nUm sussurro distorcido emerge entre estalos de fita:\n\"...Setor B... manutenção negada... dois passos atrás da luz...\"\n\nA frequência faz o LED de fósforo pulsar na direção da extremidade leste do corredor.",
	},
}


func _ready() -> void:
	_init_sfx_pool()
	reset_run()


func _process(delta: float) -> void:
	if modal_close_cooldown > 0.0:
		modal_close_cooldown = maxf(0.0, modal_close_cooldown - delta)
	if not is_world_paused():
		stats["elapsed_time"] = float(stats["elapsed_time"]) + delta


func _init_sfx_pool() -> void:
	var sfx_names: Array[String] = [
		"step_1", "step_2", "aim_lock", "gunshot", "gunshot_crit",
		"dry_fire", "reload", "ui_move", "ui_rotate", "ui_confirm",
		"ui_error", "tape_static", "eco_hit", "eco_alert",
		"player_hurt", "door_unlock",
	]
	for sname in sfx_names:
		var path: String = "res://assets/audio/%s.wav" % sname
		if ResourceLoader.exists(path):
			_sfx_cache[sname] = load(path)
	for i in range(8):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_sfx_players.append(player)


func play_sfx(sname: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	if not _sfx_cache.has(sname) or _sfx_players.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	p.stream = _sfx_cache[sname]
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()


func reset_run() -> void:
	hp = max_hp
	stamina = max_stamina
	stamina_exhausted = false
	ammo_in_mag = 7
	flashlight_on = true
	inventory_open = false
	document_open = false
	game_over = false
	slice_finished = false
	exit_unlocking = false
	modal_close_cooldown = 0.0
	current_objective = "Investigue a Ala Leste e encontre o Cartão do Setor B"
	_read_docs.clear()
	stats = {
		"shots_fired": 0,
		"cadenced_shots": 0,
		"shots_hit": 0,
		"files_read": 0,
		"eco_defeated": false,
		"elapsed_time": 0.0,
	}
	items.clear()
	_next_uid = 1
	_place_initial_item("pistol_voss9", 0, 0, false, 1)
	_place_initial_item("flashlight", 0, 1, false, 1)
	_place_initial_item("ammo_9mm", 2, 0, false, 8)
	_place_initial_item("tape_elisa", 2, 1, false, 1)
	_place_initial_item("medkit", 3, 0, false, 1)

	hp_changed.emit(hp, max_hp)
	stamina_changed.emit(stamina, max_stamina, stamina_exhausted)
	ammo_changed.emit(ammo_in_mag, MAG_CAPACITY, get_reserve_ammo())
	inventory_changed.emit()
	objective_changed.emit(current_objective)


func _place_initial_item(item_id: String, gx: int, gy: int, rotated: bool, qty: int) -> void:
	var def: Dictionary = ITEM_DB[item_id]
	var inst: Dictionary = {
		"uid": _next_uid,
		"id": item_id,
		"name": def["name"],
		"base_w": int(def["base_w"]),
		"base_h": int(def["base_h"]),
		"rotated": rotated,
		"x": gx,
		"y": gy,
		"qty": qty,
		"max_stack": int(def["max_stack"]),
		"category": def["category"],
		"key_item": bool(def["key_item"]),
		"icon": def["icon"],
		"description": def["description"],
	}
	_next_uid += 1
	items.append(inst)


func is_world_paused() -> bool:
	return title_active or inventory_open or document_open or game_over or slice_finished or exit_unlocking


func set_inventory_open(open: bool) -> void:
	if title_active or game_over or slice_finished or exit_unlocking:
		return
	if document_open and open:
		document_open = false
	inventory_open = open
	if not open:
		modal_close_cooldown = 0.18
	play_sfx("ui_confirm" if open else "ui_move", -6.0)
	inventory_toggled.emit(inventory_open)


func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	play_sfx("ui_move", -6.0, 1.15 if flashlight_on else 0.85)
	flashlight_toggled.emit(flashlight_on)


func set_objective(text: String) -> void:
	current_objective = text
	objective_changed.emit(text)


func notify(message: String, color: Color = Color(0.84, 0.91, 0.88)) -> void:
	toast_requested.emit(message, color)


func open_lore_document(doc_id: String) -> void:
	if not LORE_DOCS.has(doc_id):
		return
	if not _read_docs.has(doc_id):
		_read_docs[doc_id] = true
		stats["files_read"] = int(stats["files_read"]) + 1
	document_open = true
	play_sfx("tape_static", -6.0)
	var doc: Dictionary = LORE_DOCS[doc_id]
	document_opened.emit(str(doc["title"]), str(doc["body"]))


func close_document() -> void:
	document_open = false
	modal_close_cooldown = 0.18
	play_sfx("ui_move", -8.0)


func apply_damage(amount: float) -> void:
	if game_over or slice_finished or exit_unlocking:
		return
	hp = maxf(0.0, hp - amount)
	hp_changed.emit(hp, max_hp)
	play_sfx("player_hurt", -2.0)
	if hp <= 0.0:
		game_over = true
		player_died.emit()


func heal(amount: float) -> bool:
	if hp >= max_hp:
		return false
	hp = minf(max_hp, hp + amount)
	hp_changed.emit(hp, max_hp)
	return true


func update_stamina(new_value: float, exhausted: bool) -> void:
	stamina = clampf(new_value, 0.0, max_stamina)
	stamina_exhausted = exhausted
	stamina_changed.emit(stamina, max_stamina, stamina_exhausted)


# --- Grid Inventory Operations ---

func get_item_by_uid(uid: int) -> Dictionary:
	for item in items:
		if int(item["uid"]) == uid:
			return item
	return {}


func get_item_size(item: Dictionary, override_rotated: int = -1) -> Vector2i:
	var rot: bool = bool(item["rotated"]) if override_rotated < 0 else (override_rotated == 1)
	if rot:
		return Vector2i(int(item["base_h"]), int(item["base_w"]))
	return Vector2i(int(item["base_w"]), int(item["base_h"]))


func get_item_at_cell(gx: int, gy: int, ignore_uid: int = -1) -> Dictionary:
	for item in items:
		if int(item["uid"]) == ignore_uid:
			continue
		var sz: Vector2i = get_item_size(item)
		var ix: int = int(item["x"])
		var iy: int = int(item["y"])
		if gx >= ix and gx < ix + sz.x and gy >= iy and gy < iy + sz.y:
			return item
	return {}


func can_place_rect(gx: int, gy: int, w: int, h: int, ignore_uid: int = -1) -> bool:
	if gx < 0 or gy < 0 or gx + w > GRID_COLS or gy + h > GRID_ROWS:
		return false
	for cy in range(gy, gy + h):
		for cx in range(gx, gx + w):
			if not get_item_at_cell(cx, cy, ignore_uid).is_empty():
				return false
	return true


func find_free_slot(base_w: int, base_h: int) -> Dictionary:
	for rot_idx in range(2):
		var rot: bool = rot_idx == 1
		if rot and base_w == base_h:
			continue
		var w: int = base_h if rot else base_w
		var h: int = base_w if rot else base_h
		for y in range(GRID_ROWS - h + 1):
			for x in range(GRID_COLS - w + 1):
				if can_place_rect(x, y, w, h):
					return {"found": true, "x": x, "y": y, "rotated": rot}
	return {"found": false, "x": -1, "y": -1, "rotated": false}


func get_used_cells() -> int:
	var total: int = 0
	for item in items:
		total += int(item["base_w"]) * int(item["base_h"])
	return total


func has_item_id(item_id: String) -> bool:
	for item in items:
		if str(item["id"]) == item_id:
			return true
	return false


func _can_fit_world_item(item_id: String, qty: int) -> bool:
	var def: Dictionary = ITEM_DB[item_id]
	var remaining: int = qty
	var max_stack: int = int(def["max_stack"])
	var bw: int = int(def["base_w"])
	var bh: int = int(def["base_h"])

	if max_stack > 1:
		for item in items:
			if str(item["id"]) == item_id and int(item["qty"]) < max_stack:
				remaining -= (max_stack - int(item["qty"]))
				if remaining <= 0:
					return true

	# Simulate occupying grid cells without mutating live items array
	var occ: Array[bool] = []
	occ.resize(GRID_COLS * GRID_ROWS)
	occ.fill(false)
	for item in items:
		var sz: Vector2i = get_item_size(item)
		for cy in range(int(item["y"]), int(item["y"]) + sz.y):
			for cx in range(int(item["x"]), int(item["x"]) + sz.x):
				occ[cy * GRID_COLS + cx] = true

	while remaining > 0:
		var placed: bool = false
		for rot_idx in range(2):
			var rot: bool = rot_idx == 1
			if rot and bw == bh:
				continue
			var w: int = bh if rot else bw
			var h: int = bw if rot else bh
			for y in range(GRID_ROWS - h + 1):
				for x in range(GRID_COLS - w + 1):
					var clear: bool = true
					for cy in range(y, y + h):
						for cx in range(x, x + w):
							if occ[cy * GRID_COLS + cx]:
								clear = false
								break
						if not clear:
							break
					if clear:
						for cy in range(y, y + h):
							for cx in range(x, x + w):
								occ[cy * GRID_COLS + cx] = true
						placed = true
						break
				if placed:
					break
			if placed:
				break
		if not placed:
			return false
		remaining -= mini(max_stack, remaining)
	return true


func add_world_item(item_id: String, qty: int = 1) -> bool:
	if not ITEM_DB.has(item_id):
		return false
	var def: Dictionary = ITEM_DB[item_id]
	if not _can_fit_world_item(item_id, qty):
		play_sfx("ui_error", -4.0)
		notify("SEM ESPAÇO NA GRADE (%d×%d) — ORGANIZE [TAB]" % [int(def["base_w"]), int(def["base_h"])], Color(0.92, 0.42, 0.38))
		return false

	var remaining: int = qty
	var max_stack: int = int(def["max_stack"])

	# Stack onto existing slots first if stackable
	if max_stack > 1:
		for item in items:
			if str(item["id"]) == item_id and int(item["qty"]) < max_stack:
				var space: int = max_stack - int(item["qty"])
				var added: int = mini(space, remaining)
				item["qty"] = int(item["qty"]) + added
				remaining -= added
				if remaining <= 0:
					break

	while remaining > 0:
		var slot: Dictionary = find_free_slot(int(def["base_w"]), int(def["base_h"]))
		if not bool(slot["found"]):
			return false
		var chunk: int = mini(max_stack, remaining)
		_place_initial_item(item_id, int(slot["x"]), int(slot["y"]), bool(slot["rotated"]), chunk)
		remaining -= chunk

	play_sfx("ui_confirm", -4.0)
	inventory_changed.emit()
	ammo_changed.emit(ammo_in_mag, MAG_CAPACITY, get_reserve_ammo())
	if item_id == "keycard_b":
		set_objective("Destranque a Porta de Segurança — Setor B (Ala Leste)")
	return true


func move_item(uid: int, gx: int, gy: int, rotated: bool) -> bool:
	var item: Dictionary = get_item_by_uid(uid)
	if item.is_empty():
		return false
	var sz: Vector2i = get_item_size(item, 1 if rotated else 0)
	if not can_place_rect(gx, gy, sz.x, sz.y, uid):
		return false
	item["x"] = gx
	item["y"] = gy
	item["rotated"] = rotated
	play_sfx("ui_move", -5.0)
	inventory_changed.emit()
	return true


func try_combine_items(source_uid: int, target_uid: int) -> Dictionary:
	if source_uid == target_uid:
		return {"ok": false, "message": ""}
	var src: Dictionary = get_item_by_uid(source_uid)
	var dst: Dictionary = get_item_by_uid(target_uid)
	if src.is_empty() or dst.is_empty():
		return {"ok": false, "message": ""}

	# Stack identical stackable items (e.g. ammo_9mm + ammo_9mm)
	if str(src["id"]) == str(dst["id"]) and int(dst["max_stack"]) > 1:
		var space: int = int(dst["max_stack"]) - int(dst["qty"])
		if space <= 0:
			play_sfx("ui_error", -5.0)
			return {"ok": false, "message": "Pilha já está no máximo."}
		var transfer: int = mini(space, int(src["qty"]))
		dst["qty"] = int(dst["qty"]) + transfer
		src["qty"] = int(src["qty"]) - transfer
		if int(src["qty"]) <= 0:
			items.erase(src)
		play_sfx("ui_confirm", -4.0)
		inventory_changed.emit()
		ammo_changed.emit(ammo_in_mag, MAG_CAPACITY, get_reserve_ammo())
		return {"ok": true, "message": "Combinado: +%d cartuchos." % transfer}

	# Reload Voss-9 directly from ammo_9mm stack
	if (str(src["id"]) == "ammo_9mm" and str(dst["id"]) == "pistol_voss9") or (str(dst["id"]) == "ammo_9mm" and str(src["id"]) == "pistol_voss9"):
		var ammo_item: Dictionary = src if str(src["id"]) == "ammo_9mm" else dst
		var needed: int = MAG_CAPACITY - ammo_in_mag
		if needed <= 0:
			play_sfx("ui_error", -5.0)
			return {"ok": false, "message": "Carregador Voss-9 já está cheio (%d/%d)." % [ammo_in_mag, MAG_CAPACITY]}
		var take: int = mini(needed, int(ammo_item["qty"]))
		ammo_in_mag += take
		ammo_item["qty"] = int(ammo_item["qty"]) - take
		if int(ammo_item["qty"]) <= 0:
			items.erase(ammo_item)
		play_sfx("reload", -3.0)
		inventory_changed.emit()
		ammo_changed.emit(ammo_in_mag, MAG_CAPACITY, get_reserve_ammo())
		return {"ok": true, "message": "Voss-9 recarregada (+%d → %d/%d)." % [take, ammo_in_mag, MAG_CAPACITY]}

	return {"ok": false, "message": ""}


func use_item(uid: int) -> Dictionary:
	var item: Dictionary = get_item_by_uid(uid)
	if item.is_empty():
		return {"ok": false, "message": ""}
	var iid: String = str(item["id"])
	match iid:
		"medkit":
			if heal(45.0):
				items.erase(item)
				play_sfx("ui_confirm", -3.0)
				inventory_changed.emit()
				return {"ok": true, "message": "Kit Médico aplicado (+45 HP)."}
			play_sfx("ui_error", -5.0)
			return {"ok": false, "message": "Integridade física já está em 100%."}
		"tape_elisa":
			inventory_open = false
			inventory_toggled.emit(false)
			open_lore_document("tape_elisa")
			return {"ok": true, "message": "Reproduzindo Fita #01..."}
		"flashlight":
			toggle_flashlight()
			return {"ok": true, "message": "Lanterna %s." % ("LIGADA" if flashlight_on else "DESLIGADA")}
		"pistol_voss9":
			var loaded: int = reload_from_inventory()
			if loaded > 0:
				return {"ok": true, "message": "Voss-9 recarregada (+%d)." % loaded}
			return {"ok": true, "message": "Voss-9 equipada (%d/%d no carregador)." % [ammo_in_mag, MAG_CAPACITY]}
		"ammo_9mm":
			var loaded2: int = reload_from_inventory()
			if loaded2 > 0:
				return {"ok": true, "message": "Carregador completado (+%d)." % loaded2}
			play_sfx("ui_error", -5.0)
			return {"ok": false, "message": "Carregador já cheio."}
		"keycard_b":
			play_sfx("ui_move", -5.0)
			return {"ok": true, "message": "Use na Porta de Segurança do Setor B (Ala Leste)."}
	return {"ok": false, "message": ""}


func discard_item(uid: int) -> Dictionary:
	var item: Dictionary = get_item_by_uid(uid)
	if item.is_empty():
		return {"ok": false, "message": ""}
	if bool(item["key_item"]):
		play_sfx("ui_error", -4.0)
		return {"ok": false, "message": "Item essencial não pode ser descartado."}
	var iname: String = str(item["name"])
	items.erase(item)
	play_sfx("ui_move", -5.0)
	inventory_changed.emit()
	ammo_changed.emit(ammo_in_mag, MAG_CAPACITY, get_reserve_ammo())
	return {"ok": true, "message": "Descartado: %s." % iname}


func get_reserve_ammo() -> int:
	var total: int = 0
	for item in items:
		if str(item["id"]) == "ammo_9mm":
			total += int(item["qty"])
	return total


func reload_from_inventory() -> int:
	var needed: int = MAG_CAPACITY - ammo_in_mag
	if needed <= 0:
		return 0
	var pulled: int = 0
	# Pull from smallest stacks first to free grid space intelligently
	var stacks: Array[Dictionary] = []
	for item in items:
		if str(item["id"]) == "ammo_9mm":
			stacks.append(item)
	stacks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["qty"]) < int(b["qty"]))

	for st in stacks:
		if needed <= 0:
			break
		var take: int = mini(needed, int(st["qty"]))
		st["qty"] = int(st["qty"]) - take
		needed -= take
		pulled += take
		if int(st["qty"]) <= 0:
			items.erase(st)

	if pulled > 0:
		ammo_in_mag += pulled
		play_sfx("reload", -3.0)
		inventory_changed.emit()
		ammo_changed.emit(ammo_in_mag, MAG_CAPACITY, get_reserve_ammo())
	return pulled


func consume_mag_round() -> bool:
	if ammo_in_mag <= 0:
		return false
	ammo_in_mag -= 1
	ammo_changed.emit(ammo_in_mag, MAG_CAPACITY, get_reserve_ammo())
	return true
