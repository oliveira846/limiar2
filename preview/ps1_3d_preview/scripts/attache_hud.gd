extends CanvasLayer
class_name AttacheHUD

# HUD Ultra-Clean + Inventario RPG 3D Interativo da Miriam Giratoria (360 deg) + Bau de Suprimentos (Limiar 2)
# - Miriam 3D ao vivo dentro do inventario (SubViewport isolado, custo zero em combate):
#   * Arraste na boneca (ou botoes FRENTE/COSTAS / teclas A-D) para girar Miriam 360 graus!
#   * Arraste itens diretamente para as COSTAS (1 Arma Grande), CINTO DIR. (1 Arma Curta), CINTO ESQ. (1 Lanterna) ou BOLSOS (6 -> 8 -> 10 com upgrades)!
#   * Ao puxar qualquer item, o jogo destaca e indica exatamente onde encaixar (e avisa/gira para as costas ao puxar arma grande!).
# - Bau de Suprimentos 6x4 (24 espacos) aberto ao interagir com o Bau 3D no deposito [E].

signal case_toggled(is_open: bool)
signal item_used(item_id: String, heal_amount: int)
signal weapon_equipped(weapon_id: String)
signal loadout_changed(back_wid: String, belt_pistol_id: String, has_flashlight: bool, belt_knife_id: String)
signal play_ui_click(pitch: float)

const CHEST_COLS: int = 6
const CHEST_ROWS: int = 4
const CHEST_CAPACITY: int = 24
const BASE_POCKET_CAPACITY: int = 6
const MAX_POCKET_CAPACITY: int = 10

const PORTRAIT_PATHS: Dictionary = {
	3: "res://assets/ui/portrait_miriam_3_normal.png",
	2: "res://assets/ui/portrait_miriam_2_injured.png",
	1: "res://assets/ui/portrait_miriam_1_critical.png",
	0: "res://assets/ui/portrait_miriam_0_dead.png",
}

const ICON_PATHS: Dictionary = {
	"glock": "res://assets/ui/icons/icon_glock.png",
	"rifle": "res://assets/ui/icons/icon_rifle.png",
	"shotgun": "res://assets/ui/icons/icon_shotgun.png",
	"flashlight": "res://assets/ui/icons/icon_flashlight.png",
	"first_aid_spray": "res://assets/ui/icons/icon_first_aid_spray.png",
	"green_herb": "res://assets/ui/icons/icon_green_herb.png",
	"combat_knife": "res://assets/ui/icons/icon_combat_knife.png",
	"warehouse_key": "res://assets/ui/icons/icon_warehouse_key.png",
	"ammo_9mm": "res://assets/ui/icons/icon_ammo_9mm.png",
	"ammo_rifle": "res://assets/ui/icons/icon_ammo_rifle.png",
	"ammo_shotgun": "res://assets/ui/icons/icon_ammo_shotgun.png",
}

const SLOT_LABELS: Dictionary = {
	"back": "COSTAS · ARMA GRANDE",
	"belt_pistol": "CINTO DIR. · ARMA CURTA",
	"belt_flashlight": "CINTO ESQ. · LANTERNA",
	"belt_knife": "BAINHA · FACA",
	"pocket": "BOLSOS · ITENS",
	"upgrade": "UPGRADE DE BOLSOS (+2)",
}

var is_open: bool = false
var chest_open: bool = false
var pocket_capacity: int = BASE_POCKET_CAPACITY
var equipped_weapon_id: String = "glock"
var selected_id: String = "glock"

# Dados reais do equipamento RPG + Bolsos + Bau de Suprimentos
var body_slots: Dictionary = {
	"back": {},
	"belt_pistol": {},
	"belt_flashlight": {},
	"belt_knife": {},
}
var pocket_slots: Array[Dictionary] = []
var chest_slots: Array[Dictionary] = []

# Estado de arraste global (mouse drag-and-drop ou clique-pegar / clique-soltar!)
var drag_item: Dictionary = {}
var drag_source_zone: String = ""   # "back", "belt_pistol", "belt_flashlight", "pocket", "chest"
var drag_source_idx: int = -1
var _drag_press_pos: Vector2 = Vector2.ZERO
var _drag_moved: bool = false

# Texturas carregadas
var portrait_textures: Dictionary = {}
var item_icon_textures: Dictionary = {}

# Estado sincronizado pela cena principal
var _hp: int = 3
var _max_hp: int = 3
var _is_dead: bool = false
var _mag_ammo: int = 12
var _mag_size: int = 12
var _weapon_name: String = "Glock 19"
var _weapon_caliber: String = "9mm"
var _weapon_ammo_prefix: String = "ammo_9mm"
var _aim_focus: float = 0.0
var _is_aiming: bool = false
var _zombie_hp: int = 4
var _zombie_max_hp: int = 4
var _zombie_dead: bool = false
var _zombie_ragdoll: bool = false
var _is_grabbed: bool = false
var _grab_progress: float = 0.0
var _mode_label: String = ""
var _pose_label: String = ""
var _hint_timer: float = 0.0
var _last_notice_msec: int = 0
var _damage_flash_alpha: float = 0.0
var _portrait_shake_timer: float = 0.0
var _pulse_time: float = 0.0
var _noise_level: float = 0.0
var _zombie_ai_state: int = 0
var _chest_prompt_visible: bool = false
var _chest_prompt_pos: Vector2 = Vector2(-1.0, -1.0)

# Nos da HUD de combate (Ultra-Clean Minimalista)
var root_ctrl: Control
var damage_flash: ColorRect
var toast_panel: PanelContainer
var lbl_hint: Label
var help_panel: PanelContainer
var lbl_help_mode: Label
var death_banner: PanelContainer
var grapple_prompt: GrapplePromptRing
var chest_world_prompt: PanelContainer

var portrait_dock: PanelContainer
var portrait_frame: PanelContainer
var portrait_rect: TextureRect
var _portrait_base_left: float = 18.0
const PORTRAIT_BOX_SIZE: float = 84.0
var noise_meter: NoiseWaveMeter

var re4_dock: PanelContainer
var dock_weapon_icon: TextureRect
var lbl_ammo_big: Label
var lbl_ammo_reserve: Label
var focus_bar_wrap: Control
var focus_bar_fill: ColorRect
var btn_open_case: Button

# Modal do Inventario RPG 3D + Bau de Suprimentos
var case_backdrop: ColorRect
var case_shell: PanelContainer
var _case_tween: Tween = null
var lbl_modal_title: Label
var lbl_drag_guide: Label

# Palco 3D Interativo da Miriam Giratoria (SubViewport isolado)
var preview_vp: SubViewport
var preview_tex_rect: TextureRect
var preview_cam: Camera3D
var turntable_root: Node3D
var preview_miriam: Node3D
var preview_anim: AnimationPlayer
var preview_back_meshes: Dictionary = {}
var preview_belt_pistol_node: Node3D
var preview_belt_fl_node: Node3D
var preview_belt_knife_node: Node3D
var marker_back: Marker3D
var marker_belt_pistol: Marker3D
var marker_belt_fl: Marker3D
var marker_belt_knife: Marker3D
var body_overlay: Body3DOverlay
var turntable_yaw: float = 0.18
var turntable_target_yaw: float = 0.18
var _turntable_auto_spin: bool = false
var _spin_dragging: bool = false
var _spin_last_x: float = 0.0
var _hover_turn_back_timer: float = 0.0
var _hover_turn_front_timer: float = 0.0
var btn_turn_front: Button
var btn_turn_back: Button

# Bolsos (6 ativos -> 8 -> 10 com upgrades) e Bau (6x4 = 24)
var pockets_panel: PanelContainer
var lbl_pockets_title: Label
var pocket_slot_ctrls: Array[SlotCardControl] = []

var right_panel: PanelContainer
var lbl_right_title: Label
var lbl_chest_count: Label
var chest_grid_wrap: Control
var chest_slot_ctrls: Array[SlotCardControl] = []
var field_locked_notice: PanelContainer

# Inspetor compacto inferior direito
var insp_icon_rect: TextureRect
var insp_title: Label
var insp_slot_badge: Label
var insp_desc: Label
var btn_primary: Button
var btn_store: Button
var btn_close_modal: Button

# Card fantasma flutuante durante o arraste
var drag_ghost: PanelContainer
var drag_ghost_icon: TextureRect
var drag_ghost_lbl: Label


class NoiseWaveMeter extends Control:
	var level: float = 0.0
	var alert_state: int = 0
	var t_phase: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(36, 22)
		size = Vector2(36, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var lv := clampf(level, 0.0, 1.0)
		var bg := Color(0.04, 0.06, 0.09, 0.68)
		var border := Color("#334155")
		if alert_state == 2 or lv >= 0.78:
			border = Color("#dc2626")
		elif alert_state == 1 or lv >= 0.36:
			border = Color("#d99a4e")
		draw_rect(Rect2(Vector2.ZERO, size), bg, true)
		draw_rect(Rect2(Vector2.ZERO, size), border, false, 1.0)
		var bar_w := 3.5
		var gap := 2.5
		var start_x := 5.0
		var base_y := size.y - 4.0
		var heights := [0.45, 0.75, 1.0, 0.80, 0.50]
		for i in range(5):
			var wob := 0.82 + 0.18 * sin(t_phase * 14.0 + float(i) * 1.4)
			var h_norm := maxf(0.14, lv * float(heights[i]) * wob)
			var bh := h_norm * 13.0
			var bx := start_x + float(i) * (bar_w + gap)
			var col := Color("#55667a")
			if lv >= 0.78:
				col = Color("#ef4444")
			elif lv >= 0.36:
				col = Color("#e8a848")
			elif lv >= 0.10:
				col = Color("#94a3b8")
			draw_rect(Rect2(bx, base_y - bh, bar_w, bh), col, true)


class GrapplePromptRing extends Control:
	var progress: float = 0.0
	var pulse_t: float = 0.0
	var tap_kick: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(108, 114)
		size = Vector2(108, 114)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func trigger_tap_pulse() -> void:
		tap_kick = 1.0
		queue_redraw()

	func _draw() -> void:
		var center := Vector2(size.x * 0.5, 44.0)
		var base_r := 32.0 + sin(pulse_t * 9.5) * 1.4 + tap_kick * 3.5
		draw_circle(center, base_r + 6.0, Color(0.03, 0.04, 0.06, 0.72))
		draw_arc(center, base_r, 0.0, TAU, 40, Color(0.28, 0.34, 0.42, 0.65), 4.5, true)
		var p := clampf(progress, 0.0, 1.0)
		if p > 0.005:
			var arc_col := Color("#d99a4e").lerp(Color("#ef4444"), p)
			if tap_kick > 0.2:
				arc_col = arc_col.lightened(0.32 * tap_kick)
			draw_arc(center, base_r, -PI * 0.5, -PI * 0.5 + TAU * p, 40, arc_col, 5.2, true)
			draw_arc(center, base_r, -PI * 0.5, -PI * 0.5 + TAU * p, 40, Color(arc_col.r, arc_col.g, arc_col.b, 0.28), 9.0, true)
		var k_half := 15.5 + tap_kick * 2.0
		var krect := Rect2(center.x - k_half, center.y - k_half, k_half * 2.0, k_half * 2.0)
		var k_bg := Color("#161d28").lerp(Color("#3b1518"), 0.35 + 0.35 * sin(pulse_t * 10.0))
		var k_border := Color("#e8d5b5") if tap_kick > 0.15 else Color("#d99a4e")
		draw_rect(krect, k_bg, true)
		draw_rect(krect, k_border, false, 2.0)
		var fnt := ThemeDB.fallback_font
		if fnt:
			draw_string(fnt, Vector2(center.x - 12.0, center.y + 7.0), "E", HORIZONTAL_ALIGNMENT_CENTER, 24, 20, Color("#f8fafc"))
			var lbl_y := center.y + base_r + 22.0
			draw_string(fnt, Vector2(1.0, lbl_y + 1.0), "AFASTAR", HORIZONTAL_ALIGNMENT_CENTER, int(size.x), 11, Color(0.0, 0.0, 0.0, 0.85))
			draw_string(fnt, Vector2(0.0, lbl_y), "AFASTAR", HORIZONTAL_ALIGNMENT_CENTER, int(size.x), 11, Color("#e8d5b5"))


class SlotCardControl extends Control:
	var hud_owner: AttacheHUD
	var zone: String = "pocket"   # "pocket" ou "chest"
	var slot_idx: int = 0
	var is_hovered: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(68, 62)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER:
			is_hovered = true
			queue_redraw()
		elif what == NOTIFICATION_MOUSE_EXIT:
			is_hovered = false
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not hud_owner or not hud_owner.is_open:
			return
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					if event.double_click:
						hud_owner._on_slot_double_click(zone, slot_idx)
					else:
						hud_owner._on_slot_mouse_down(zone, slot_idx, get_global_mouse_position())
				else:
					hud_owner._on_slot_mouse_up(zone, slot_idx)
				accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
				hud_owner._on_slot_right_click(zone, slot_idx)
				accept_event()

	func _draw() -> void:
		if not hud_owner:
			return
		var rect := Rect2(Vector2.ZERO, size)
		var locked := (zone == "pocket") and (slot_idx >= hud_owner.pocket_capacity)
		var it := hud_owner.get_slot_item(zone, slot_idx)
		var is_source := (not hud_owner.drag_item.is_empty()) and hud_owner.drag_source_zone == zone and hud_owner.drag_source_idx == slot_idx
		var drag_st := String(hud_owner.drag_item.get("slot_type", "")) if not hud_owner.drag_item.is_empty() else ""

		# Destaca automaticamente onde o item puxado encaixa!
		var valid_target := false
		var upgrade_target := false
		if not hud_owner.drag_item.is_empty() and not is_source:
			if zone == "pocket" and (not locked) and drag_st == "pocket" and hud_owner.drag_source_zone != "pocket":
				valid_target = true
			elif zone == "pocket" and locked and drag_st == "upgrade":
				upgrade_target = true
			elif zone == "chest" and hud_owner.chest_open and hud_owner.drag_source_zone != "chest":
				valid_target = true

		var pulse := 0.55 + 0.45 * sin(hud_owner._pulse_time * 7.5)
		var bg := Color("#0a0e14")
		var border := Color("#263344")
		var bw := 1.2

		if locked:
			bg = Color("#0c1016")
			border = Color("#2d333d")
			if upgrade_target:
				bg = Color(0.24, 0.19, 0.08, 0.92)
				border = Color("#f5c249").lightened(0.15 * pulse)
				bw = 2.4
		elif not it.is_empty() and not is_source:
			var cat := String(it.get("category", "gear"))
			bg = Color("#161f2b")
			if cat == "weapon":
				border = Color("#8c9bb0")
			elif cat == "ammo":
				border = Color("#b88d42")
			elif cat == "heal":
				border = Color("#2d9d74")
			elif cat == "upgrade":
				bg = Color("#241e10")
				border = Color("#e8b84a")
			else:
				border = Color("#6a7d96")
			if String(it.get("id", "")) == hud_owner.selected_id:
				bg = bg.lightened(0.14)
				border = Color("#e8be63")
				bw = 2.2

		if valid_target:
			bg = Color(0.12, 0.22, 0.18, 0.95) if is_hovered else bg.lerp(Color("#1f3a2c"), 0.42 * pulse)
			border = Color("#4ade80") if is_hovered else Color("#d9a94c").lerp(Color("#4ade80"), 0.5 * pulse)
			bw = 2.4 if is_hovered else 1.8
		elif is_hovered and not locked:
			border = border.lightened(0.28)
			bw = maxf(bw, 1.8)

		draw_rect(rect, bg, true)
		# Cantoneiras internas estilizadas (anti-flat box — godot-ui-craft!)
		var c_col := Color(border.r, border.g, border.b, 0.42)
		var cl := 6.0
		draw_line(Vector2(3, 3), Vector2(3 + cl, 3), c_col, 1.0)
		draw_line(Vector2(3, 3), Vector2(3, 3 + cl), c_col, 1.0)
		draw_line(Vector2(size.x - 3, size.y - 3), Vector2(size.x - 3 - cl, size.y - 3), c_col, 1.0)
		draw_line(Vector2(size.x - 3, size.y - 3), Vector2(size.x - 3, size.y - 3 - cl), c_col, 1.0)
		draw_rect(rect, border, false, bw)

		var fnt := ThemeDB.fallback_font
		if locked:
			if fnt:
				var up_lbl := "+2 POCHETE" if slot_idx < 8 else "+2 MOCHILA"
				var col_t := Color("#fde047") if upgrade_target else Color("#526071")
				draw_string(fnt, Vector2(2, size.y * 0.46), "BLOQ.", HORIZONTAL_ALIGNMENT_CENTER, int(size.x - 4), 9, col_t)
				draw_string(fnt, Vector2(2, size.y * 0.72), up_lbl, HORIZONTAL_ALIGNMENT_CENTER, int(size.x - 4), 8, col_t)
			return

		if it.is_empty() or is_source:
			return

		var icon_key := String(it.get("icon_key", it.get("id", "")))
		var tex: Texture2D = hud_owner.item_icon_textures.get(icon_key, null)
		if tex:
			var pad_x := 6.0
			var pad_top := 12.0
			var pad_bot := 13.0
			var avail := Vector2(maxf(14.0, size.x - pad_x * 2.0), maxf(14.0, size.y - pad_top - pad_bot))
			var ts := tex.get_size()
			var sc := minf(avail.x / maxf(ts.x, 1.0), avail.y / maxf(ts.y, 1.0))
			var dw := ts.x * sc
			var dh := ts.y * sc
			var cx := size.x * 0.5
			var cy := pad_top + avail.y * 0.5
			draw_texture_rect(tex, Rect2(cx - dw * 0.5, cy - dh * 0.5, dw, dh), false, Color.WHITE)
		elif String(it.get("slot_type", "")) == "upgrade":
			# Icone vetorial nitido da Pochete Tatica (+2 Bolsos) caso nao haja PNG dedicado
			var pbox := Rect2(size.x * 0.25, 18.0, size.x * 0.50, 24.0)
			draw_rect(pbox, Color("#5c4828"), true)
			draw_rect(pbox, Color("#e8be63"), false, 1.6)
			draw_rect(Rect2(pbox.position.x + 5, pbox.position.y + 5, pbox.size.x - 10, 6), Color("#8c6b36"), true)
			if fnt:
				draw_string(fnt, Vector2(0, 39), "+2", HORIZONTAL_ALIGNMENT_CENTER, int(size.x), 11, Color("#fef3c7"))

		if fnt:
			var sn := String(it.get("short", it.get("name", "")))
			draw_string(fnt, Vector2(3, 11), sn, HORIZONTAL_ALIGNMENT_LEFT, int(size.x - 6), 9, Color("#e8e2d5"))
			var qty := int(it.get("qty", 0))
			if qty > 0:
				draw_string(fnt, Vector2(2, size.y - 4), "x%d" % qty, HORIZONTAL_ALIGNMENT_RIGHT, int(size.x - 6), 10, Color("#f5c249"))
			elif String(it.get("slot_type", "")) == "back":
				draw_string(fnt, Vector2(2, size.y - 4), "COSTAS", HORIZONTAL_ALIGNMENT_RIGHT, int(size.x - 6), 8, Color("#c9a15a"))
			elif String(it.get("slot_type", "")) == "belt_pistol":
				draw_string(fnt, Vector2(2, size.y - 4), "CINTO", HORIZONTAL_ALIGNMENT_RIGHT, int(size.x - 6), 8, Color("#c9a15a"))
			elif String(it.get("slot_type", "")) == "belt_flashlight":
				draw_string(fnt, Vector2(2, size.y - 4), "CINTO", HORIZONTAL_ALIGNMENT_RIGHT, int(size.x - 6), 8, Color("#93c5fd"))
			elif String(it.get("slot_type", "")) == "upgrade":
				draw_string(fnt, Vector2(2, size.y - 4), "+2 SLOT", HORIZONTAL_ALIGNMENT_RIGHT, int(size.x - 6), 8, Color("#fde047"))


class Body3DOverlay extends Control:
	var hud_owner: AttacheHUD
	var slot_rects: Dictionary = {}   # slot_key -> Rect2 (retangulo clicavel/soltavel projetado do osso 3D!)
	var slot_facing: Dictionary = {}  # slot_key -> float (> 0.1 = virado para a camera!)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if not hud_owner or not hud_owner.is_open:
			return
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
				hud_owner.turntable_yaw += 0.35
				hud_owner.turntable_target_yaw = hud_owner.turntable_yaw
				hud_owner._turntable_auto_spin = false
				queue_redraw()
				accept_event()
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
				hud_owner.turntable_yaw -= 0.35
				hud_owner.turntable_target_yaw = hud_owner.turntable_yaw
				hud_owner._turntable_auto_spin = false
				queue_redraw()
				accept_event()
				return
			if event.button_index == MOUSE_BUTTON_RIGHT:
				# Botao direito SEMPRE gira a Miriam 3D (inclusive enquanto arrasta um item com o botao esquerdo!)
				hud_owner._spin_dragging = event.pressed
				hud_owner._spin_last_x = event.position.x
				hud_owner._turntable_auto_spin = false
				accept_event()
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					var hit_slot := _hit_test_body_slot(event.position)
					if not hud_owner.drag_item.is_empty():
						if hit_slot != "":
							hud_owner.try_drop_on_body_slot(hit_slot)
						else:
							hud_owner.cancel_drag()
					elif hit_slot != "" and not (hud_owner.body_slots.get(hit_slot, {}) as Dictionary).is_empty():
						if event.double_click:
							hud_owner._on_body_slot_double_click(hit_slot)
						else:
							hud_owner._start_drag_from(hit_slot, -1, get_global_mouse_position())
					else:
						# Arrastar em qualquer lugar livre da Miriam gira ela 360 graus!
						hud_owner._spin_dragging = true
						hud_owner._spin_last_x = event.position.x
						hud_owner._turntable_auto_spin = false
				else:
					if hud_owner._spin_dragging:
						hud_owner._spin_dragging = false
					elif not hud_owner.drag_item.is_empty() and hud_owner._drag_moved:
						var hit_slot2 := _hit_test_body_slot(event.position)
						if hit_slot2 != "":
							hud_owner.try_drop_on_body_slot(hit_slot2)
				accept_event()
		elif event is InputEventMouseMotion:
			if hud_owner._spin_dragging:
				var dx: float = event.position.x - hud_owner._spin_last_x
				hud_owner._spin_last_x = event.position.x
				hud_owner.turntable_yaw += dx * 0.015
				hud_owner.turntable_target_yaw = hud_owner.turntable_yaw
				hud_owner._turntable_auto_spin = false
				queue_redraw()
				accept_event()

	func _hit_test_body_slot(local_pt: Vector2) -> String:
		# Se estiver arrastando um item corporal, da prioridade generosa para o alvo valido visivel (incluindo Bainha da Faca)!
		var drag_st := String(hud_owner.drag_item.get("slot_type", "")) if (hud_owner and not hud_owner.drag_item.is_empty()) else ""
		if drag_st in ["back", "belt_pistol", "belt_flashlight", "belt_knife"]:
			var r_pref: Rect2 = slot_rects.get(drag_st, Rect2())
			if r_pref.size.x > 1.0 and r_pref.grow(28.0).has_point(local_pt):
				return drag_st
		for sk in ["back", "belt_pistol", "belt_flashlight", "belt_knife"]:
			var r: Rect2 = slot_rects.get(sk, Rect2())
			if r.size.x > 1.0 and r.has_point(local_pt):
				return sk
		return ""

	func _draw() -> void:
		if not hud_owner or not hud_owner.is_open:
			return
		var fnt := ThemeDB.fallback_font
		var pulse := 0.55 + 0.45 * sin(hud_owner._pulse_time * 7.5)
		var dragging := not hud_owner.drag_item.is_empty()
		var drag_st := String(hud_owner.drag_item.get("slot_type", "")) if dragging else ""
		var local_mouse := get_local_mouse_position()

		# Calcula posicoes 2D projetadas dos 3 pontos 3D reais no corpo da Miriam (Costas, Cinto Dir., Cinto Esq.)
		var anchors := hud_owner.get_projected_body_anchors(size)
		slot_rects.clear()
		slot_facing.clear()

		var specs := [
			{"key": "back",            "short": "COSTAS",     "sub": "Arma Grande", "box": Vector2(114, 48)},
			{"key": "belt_pistol",     "short": "CINTO DIR.", "sub": "Arma Curta",  "box": Vector2(104, 44)},
			{"key": "belt_flashlight", "short": "CINTO ESQ.", "sub": "Lanterna",    "box": Vector2(104, 44)},
			{"key": "belt_knife",      "short": "BAINHA",     "sub": "Faca Tática", "box": Vector2(104, 44)},
		]

		var need_turn_hint := ""
		for sp in specs:
			var sk: String = String(sp["key"])
			var ainfo: Dictionary = anchors.get(sk, {"pos": size * 0.5, "facing": 1.0})
			var anchor_pt: Vector2 = ainfo["pos"]
			var facing: float = float(ainfo["facing"])
			slot_facing[sk] = facing

			var bsz: Vector2 = sp["box"]
			var is_target := dragging and (drag_st == sk)
			var is_source := dragging and (hud_owner.drag_source_zone == sk)
			var it: Dictionary = hud_owner.body_slots.get(sk, {})

			# Posiciona o cartao do slot levemente afastado da silhueta sem sair das bordas
			var side_off := Vector2(0.0, -26.0)
			if sk == "back":
				side_off = Vector2(-92.0, -48.0) if (is_target and facing > 0.05) else Vector2(-92.0, -34.0)
			elif sk == "belt_pistol":
				side_off = Vector2(-96.0, 4.0) if anchor_pt.x < size.x * 0.52 else Vector2(96.0, 4.0)
			elif sk == "belt_flashlight":
				side_off = Vector2(96.0, 4.0) if anchor_pt.x >= size.x * 0.48 else Vector2(-96.0, 4.0)
			elif sk == "belt_knife":
				side_off = Vector2(98.0, -70.0) if facing > 0.05 else Vector2(98.0, -72.0)

			var box_center := Vector2(
				clampf(anchor_pt.x + side_off.x, bsz.x * 0.5 + 8.0, size.x - bsz.x * 0.5 - 8.0),
				clampf(anchor_pt.y + side_off.y, bsz.y * 0.5 + 26.0, size.y - bsz.y * 0.5 - 38.0)
			)
			var box_rect := Rect2(box_center - bsz * 0.5, bsz)
			slot_rects[sk] = box_rect

			var visible_side := facing > -0.10
			var alpha := 1.0 if (visible_side or is_target) else 0.34
			var hovered := box_rect.grow(10.0 if is_target else 0.0).has_point(local_mouse)

			# Se o jogador puxou um item para um slot virado de costas, mostra aviso diegetico para girar!
			if is_target and facing <= 0.12:
				need_turn_hint = "↻ VIRE MIRIAM PARA AS COSTAS (Botão Dir. ou passe sobre [COSTAS])" if (sk == "back" or sk == "belt_knife") else "↻ GIRE MIRIAM PARA ENCAIXAR NO CINTO (Botão Dir. ou [FRENTE])"

			# Alvo 3D pulsante DIRETAMENTE sobre o ponto do corpo quando arrasta o item correspondente!
			if is_target:
				var ring_r := (26.0 if sk == "back" else 20.0) + 4.0 * pulse
				var ring_col := Color("#4ade80") if hovered else Color("#f5c249")
				if facing <= 0.12:
					ring_col = Color(0.95, 0.72, 0.28, 0.45)
				draw_circle(anchor_pt, ring_r + 4.0, Color(ring_col.r, ring_col.g, ring_col.b, 0.16 * ring_col.a * pulse))
				draw_arc(anchor_pt, ring_r, 0.0, TAU, 32, ring_col, 2.8, true)
				draw_arc(anchor_pt, ring_r * 0.55, 0.0, TAU, 24, Color(ring_col.r, ring_col.g, ring_col.b, 0.65 * ring_col.a), 1.6, true)

			# Pino diegetico no ponto 3D + linha guia fina de latao ate o cartao do slot
			var pin_col := Color("#f5c249", alpha) if (is_target or not it.is_empty()) else Color("#64748b", alpha)
			draw_line(anchor_pt, box_center, Color(pin_col.r, pin_col.g, pin_col.b, 0.55 * alpha), 1.3)
			draw_circle(anchor_pt, 4.0, pin_col)

			# Cartao do slot corporal
			var bg := Color(0.06, 0.08, 0.12, 0.88 * alpha)
			var brd := Color("#475569", alpha)
			var bw := 1.3
			if is_target:
				bg = Color(0.14, 0.25, 0.18, 0.94) if hovered else Color(0.22, 0.17, 0.08, 0.92)
				brd = Color("#4ade80") if hovered else Color("#f5c249").lightened(0.18 * pulse)
				bw = 2.6
			elif not it.is_empty() and not is_source:
				var is_sel := String(it.get("id", "")) == hud_owner.selected_id
				var is_active := String(it.get("id", "")) == hud_owner.equipped_weapon_id
				bg = Color(0.10, 0.13, 0.19, 0.92 * alpha)
				brd = Color("#f5c249", alpha) if (is_sel or is_active) else Color("#8a7446", alpha)
				bw = 2.0 if (is_sel or hovered) else 1.4

			draw_rect(box_rect, bg, true)
			draw_rect(box_rect, brd, false, bw)

			if fnt:
				var hdr_txt := "SOLTE AQUI!" if (is_target and hovered) else String(sp["short"])
				var hdr_col := Color("#4ade80") if (is_target and hovered) else (Color("#fde047") if is_target else Color("#c9a15a", alpha))
				draw_string(fnt, Vector2(box_rect.position.x + 6, box_rect.position.y + 12), hdr_txt, HORIZONTAL_ALIGNMENT_LEFT, int(bsz.x - 10), 9, hdr_col)
				if not it.is_empty() and not is_source:
					var ik := String(it.get("icon_key", it.get("id", "")))
					var tex: Texture2D = hud_owner.item_icon_textures.get(ik, null)
					if tex:
						var ts := tex.get_size()
						var avail := Vector2(bsz.x - 14.0, bsz.y - 20.0)
						var sc := minf(avail.x / maxf(ts.x, 1.0), avail.y / maxf(ts.y, 1.0))
						var dw := ts.x * sc
						var dh := ts.y * sc
						var ic := Vector2(box_rect.position.x + bsz.x * 0.5, box_rect.position.y + 14.0 + avail.y * 0.5)
						draw_texture_rect(tex, Rect2(ic.x - dw * 0.5, ic.y - dh * 0.5, dw, dh), false, Color(1, 1, 1, alpha))
					var is_active_w := String(it.get("id", "")) == hud_owner.equipped_weapon_id
					if is_active_w:
						draw_string(fnt, Vector2(box_rect.position.x + 4, box_rect.end.y - 4), "NA MÃO", HORIZONTAL_ALIGNMENT_RIGHT, int(bsz.x - 8), 8, Color("#4ade80", alpha))
				else:
					draw_string(fnt, Vector2(box_rect.position.x + 6, box_rect.position.y + 30), String(sp["sub"]), HORIZONTAL_ALIGNMENT_LEFT, int(bsz.x - 10), 9, Color("#64748b", alpha))

		# Banner diegetico de instrucao de giro quando o jogador puxa arma para um lado virado!
		if need_turn_hint != "" and fnt:
			var b_rect := Rect2(14.0, 8.0, size.x - 28.0, 22.0)
			draw_rect(b_rect, Color(0.24, 0.16, 0.04, 0.92), true)
			draw_rect(b_rect, Color("#f5c249"), false, 1.6)
			draw_string(fnt, Vector2(b_rect.position.x + 4, b_rect.position.y + 15), need_turn_hint, HORIZONTAL_ALIGNMENT_CENTER, int(b_rect.size.x - 8), 10, Color("#fef3c7"))
		elif not dragging and fnt:
			var hint_rot := "Arraste sobre Miriam para girar 360° • Puxe itens para equipar"
			draw_string(fnt, Vector2(6, 16), hint_rot, HORIZONTAL_ALIGNMENT_CENTER, int(size.x - 12), 9, Color(0.76, 0.80, 0.86, 0.72))


func _ready() -> void:
	layer = 20
	_load_ui_textures()
	reset_case_defaults()
	_build_ui()


func _exit_tree() -> void:
	if preview_vp:
		preview_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _load_ui_textures() -> void:
	portrait_textures.clear()
	for k in PORTRAIT_PATHS.keys():
		var p: String = String(PORTRAIT_PATHS[k])
		if ResourceLoader.exists(p):
			portrait_textures[int(k)] = load(p) as Texture2D
	item_icon_textures.clear()
	for ik in ICON_PATHS.keys():
		var ip: String = String(ICON_PATHS[ik])
		if ResourceLoader.exists(ip):
			item_icon_textures[String(ik)] = load(ip) as Texture2D


func _make_item_catalog() -> Dictionary:
	return {
		"glock": {
			"id": "glock", "icon_key": "glock", "name": "Pistola Glock 19", "short": "Glock 19",
			"desc": "Arma curta 9mm (pente 12). Encaixa no coldre direito do cinto; precisa e leve.",
			"category": "weapon", "slot_type": "belt_pistol", "qty": 0, "can_discard": false,
		},
		"shotgun": {
			"id": "shotgun", "icon_key": "shotgun", "name": "Escopeta Cano Duplo", "short": "Escopeta",
			"desc": "Arma grande 12ga (2 cartuchos). Encaixa nas costas; dispara 5 balins e arremessa zumbis.",
			"category": "weapon", "slot_type": "back", "qty": 0, "can_discard": false,
		},
		"rifle": {
			"id": "rifle", "icon_key": "rifle", "name": "Rifle M4 5.56", "short": "Rifle M4",
			"desc": "Arma grande 5.56mm (pente 20). Encaixa nas costas; alta cadência e dano 2×/3×.",
			"category": "weapon", "slot_type": "back", "qty": 0, "can_discard": false,
		},
		"flashlight": {
			"id": "flashlight", "icon_key": "flashlight", "name": "Lanterna Tática LED", "short": "Lanterna",
			"desc": "Iluminação tática na mão esquerda [F]. Encaixa no suporte esquerdo do cinto.",
			"category": "gear", "slot_type": "belt_flashlight", "qty": 0, "can_discard": false,
		},
		"ammo_9mm": {
			"id": "ammo_9mm", "icon_key": "ammo_9mm", "name": "Munição 9mm (Glock)", "short": "9mm",
			"desc": "Cartuchos 9mm Parabellum usados ao recarregar a Glock 19 [R]. Vai nos Bolsos.",
			"category": "ammo", "slot_type": "pocket", "qty": 24, "can_discard": true,
		},
		"ammo_shotgun": {
			"id": "ammo_shotgun", "icon_key": "ammo_shotgun", "name": "Cartuchos 12ga", "short": "12ga",
			"desc": "Cartuchos calibre 12 usados ao recarregar a Escopeta [R]. Vai nos Bolsos.",
			"category": "ammo", "slot_type": "pocket", "qty": 12, "can_discard": true,
		},
		"ammo_rifle": {
			"id": "ammo_rifle", "icon_key": "ammo_rifle", "name": "Munição 5.56 (Rifle)", "short": "5.56mm",
			"desc": "Cartuchos 5.56×45mm usados ao recarregar o Rifle M4 [R]. Vai nos Bolsos.",
			"category": "ammo", "slot_type": "pocket", "qty": 40, "can_discard": true,
		},
		"first_aid_spray": {
			"id": "first_aid_spray", "icon_key": "first_aid_spray", "name": "Spray Primeiros Socorros", "short": "Spray",
			"desc": "Restaura 100% da saúde de Miriam (3/3 SAUDÁVEL). Vai nos Bolsos.",
			"category": "heal", "slot_type": "pocket", "heal": 3, "qty": 1, "can_discard": true,
		},
		"green_herb": {
			"id": "green_herb", "icon_key": "green_herb", "name": "Erva Verde Medicinal", "short": "Erva",
			"desc": "Restaura +1 nível de saúde de Miriam (trata 1 mordida). Vai nos Bolsos.",
			"category": "heal", "slot_type": "pocket", "heal": 1, "qty": 1, "can_discard": true,
		},
		"combat_knife": {
			"id": "combat_knife", "icon_key": "combat_knife", "name": "Faca de Combate", "short": "Faca",
			"desc": "Lâmina tática silenciosa (tecla 3 para sacar ou V para golpe rápido / contra-ataque). Encaixa na bainha do cinto.",
			"category": "weapon", "slot_type": "belt_knife", "qty": 0, "can_discard": false,
		},
		"warehouse_key": {
			"id": "warehouse_key", "icon_key": "warehouse_key", "name": "Chave do Setor B", "short": "Chave",
			"desc": "Chave de latão da porta metálica industrial do depósito. Vai nos Bolsos.",
			"category": "key", "slot_type": "pocket", "qty": 0, "can_discard": false,
		},
		"pouch_upgrade": {
			"id": "pouch_upgrade", "icon_key": "", "name": "Pochete Tática (+2 Bolsos)", "short": "Pochete +2",
			"desc": "Upgrade de equipamento! Arraste para um espaço bloqueado dos Bolsos (ou clique Usar) para aumentar para 8 bolsos.",
			"category": "upgrade", "slot_type": "upgrade", "add_slots": 2, "qty": 1, "can_discard": false,
		},
	}


func reset_case_defaults() -> void:
	cancel_drag()
	pocket_capacity = BASE_POCKET_CAPACITY
	equipped_weapon_id = "glock"
	selected_id = "glock"
	var cat := _make_item_catalog()

	body_slots = {
		"back": (cat["shotgun"] as Dictionary).duplicate(true),
		"belt_pistol": (cat["glock"] as Dictionary).duplicate(true),
		"belt_flashlight": (cat["flashlight"] as Dictionary).duplicate(true),
		"belt_knife": (cat["combat_knife"] as Dictionary).duplicate(true),
	}

	pocket_slots.clear()
	for _i in range(MAX_POCKET_CAPACITY):
		pocket_slots.append({})
	pocket_slots[0] = (cat["ammo_9mm"] as Dictionary).duplicate(true)
	pocket_slots[1] = (cat["ammo_shotgun"] as Dictionary).duplicate(true)
	pocket_slots[2] = (cat["first_aid_spray"] as Dictionary).duplicate(true)
	pocket_slots[3] = (cat["green_herb"] as Dictionary).duplicate(true)

	chest_slots.clear()
	for _j in range(CHEST_CAPACITY):
		chest_slots.append({})
	chest_slots[0] = (cat["rifle"] as Dictionary).duplicate(true)
	chest_slots[1] = (cat["ammo_rifle"] as Dictionary).duplicate(true)
	chest_slots[2] = (cat["pouch_upgrade"] as Dictionary).duplicate(true)
	chest_slots[3] = (cat["warehouse_key"] as Dictionary).duplicate(true)

	_emit_loadout_sync()
	_refresh_all_views()


func get_back_weapon_id() -> String:
	return String((body_slots.get("back", {}) as Dictionary).get("id", ""))


func get_belt_pistol_id() -> String:
	return String((body_slots.get("belt_pistol", {}) as Dictionary).get("id", ""))


func get_belt_knife_id() -> String:
	return String((body_slots.get("belt_knife", {}) as Dictionary).get("id", ""))


func has_belt_flashlight() -> bool:
	return not (body_slots.get("belt_flashlight", {}) as Dictionary).is_empty()


func _emit_loadout_sync() -> void:
	_sync_preview_3d_holsters()
	loadout_changed.emit(get_back_weapon_id(), get_belt_pistol_id(), has_belt_flashlight(), get_belt_knife_id())


func set_equipped_weapon_visual(weapon_id: String) -> void:
	equipped_weapon_id = weapon_id
	_refresh_dock_weapon_visual()
	_refresh_all_views()


func get_slot_item(zone: String, idx: int) -> Dictionary:
	if zone in ["back", "belt_pistol", "belt_flashlight", "belt_knife"]:
		return body_slots.get(zone, {}) as Dictionary
	if zone == "pocket" and idx >= 0 and idx < pocket_slots.size():
		return pocket_slots[idx]
	if zone == "chest" and idx >= 0 and idx < chest_slots.size():
		return chest_slots[idx]
	return {}


func _set_slot_item(zone: String, idx: int, it: Dictionary) -> void:
	if zone in ["back", "belt_pistol", "belt_flashlight", "belt_knife"]:
		body_slots[zone] = it
	elif zone == "pocket" and idx >= 0 and idx < pocket_slots.size():
		pocket_slots[idx] = it
	elif zone == "chest" and idx >= 0 and idx < chest_slots.size():
		chest_slots[idx] = it


func _find_item_location(item_id: String) -> Dictionary:
	for sk in ["back", "belt_pistol", "belt_flashlight", "belt_knife"]:
		var bi: Dictionary = body_slots.get(sk, {})
		if String(bi.get("id", "")) == item_id:
			return {"zone": sk, "idx": -1, "item": bi}
	for i in range(pocket_capacity):
		if String(pocket_slots[i].get("id", "")) == item_id:
			return {"zone": "pocket", "idx": i, "item": pocket_slots[i]}
	for j in range(chest_slots.size()):
		if String(chest_slots[j].get("id", "")) == item_id:
			return {"zone": "chest", "idx": j, "item": chest_slots[j]}
	return {}


func _find_first_empty_slot(zone: String) -> int:
	if zone == "pocket":
		for i in range(pocket_capacity):
			if pocket_slots[i].is_empty():
				return i
	elif zone == "chest":
		for j in range(chest_slots.size()):
			if chest_slots[j].is_empty():
				return j
	return -1


func get_used_pockets() -> int:
	var c := 0
	for i in range(pocket_capacity):
		if not pocket_slots[i].is_empty():
			c += 1
	return c


func get_used_chest() -> int:
	var c := 0
	for it in chest_slots:
		if not it.is_empty():
			c += 1
	return c


func get_reserve_ammo(ammo_prefix: String) -> int:
	# Municao disponivel nos Bolsos da Miriam (se o jogador guardou no Bau, precisa pegar no Bau!)
	var total := 0
	for i in range(pocket_capacity):
		var it := pocket_slots[i]
		if (not it.is_empty()) and String(it.get("id", "")).begins_with(ammo_prefix):
			total += int(it.get("qty", 0))
	return total


func consume_reserve_ammo(ammo_prefix: String, needed: int) -> int:
	if needed <= 0:
		return 0
	var taken := 0
	for i in range(pocket_capacity):
		var it := pocket_slots[i]
		if (not it.is_empty()) and String(it.get("id", "")).begins_with(ammo_prefix):
			var avail := int(it.get("qty", 0))
			var take := mini(avail, needed - taken)
			it["qty"] = avail - take
			taken += take
			if int(it["qty"]) <= 0:
				pocket_slots[i] = {}
			if taken >= needed:
				break
	_refresh_all_views()
	return taken


func apply_pocket_upgrade(add_slots: int = 2) -> bool:
	if pocket_capacity >= MAX_POCKET_CAPACITY:
		return false
	pocket_capacity = mini(MAX_POCKET_CAPACITY, pocket_capacity + add_slots)
	show_notice("Upgrade instalado! Bolsos expandidos para %d espaços!" % pocket_capacity, 2.4, true)
	play_ui_click.emit(1.25)
	_refresh_all_views()
	return true


func use_item_by_id(item_id: String) -> bool:
	var loc := _find_item_location(item_id)
	if loc.is_empty():
		return false
	var zone: String = String(loc["zone"])
	var idx: int = int(loc["idx"])
	var it: Dictionary = loc["item"]
	var cat := String(it.get("category", ""))

	if cat == "upgrade":
		if not apply_pocket_upgrade(int(it.get("add_slots", 2))):
			return false
		_set_slot_item(zone, idx, {})
		selected_id = get_belt_pistol_id() if get_belt_pistol_id() != "" else get_back_weapon_id()
		_refresh_all_views()
		return true

	if cat == "heal":
		if zone == "chest":
			show_notice("Passe o item de cura para os Bolsos antes de usar (ou use daqui).", 1.8)
		if _hp >= _max_hp or _is_dead:
			show_notice("Saúde de Miriam já está cheia!", 1.8)
			return false
		var heal_amt := int(it.get("heal", 1))
		it["qty"] = int(it.get("qty", 1)) - 1
		if int(it["qty"]) <= 0:
			_set_slot_item(zone, idx, {})
		item_used.emit(item_id, heal_amt)
		play_ui_click.emit(1.18)
		_refresh_all_views()
		return true

	if cat == "weapon":
		if zone in ["back", "belt_pistol", "belt_knife"]:
			weapon_equipped.emit(item_id)
			play_ui_click.emit(1.06)
			_refresh_all_views()
			return true
		elif zone == "chest" and chest_open:
			var target_slot := String(it.get("slot_type", "back"))
			return move_item_between("chest", idx, target_slot, -1)
	return false


func move_item_between(src_zone: String, src_idx: int, dst_zone: String, dst_idx: int) -> bool:
	if src_zone == dst_zone and src_idx == dst_idx:
		return false
	if (src_zone == "chest" or dst_zone == "chest") and not chest_open:
		show_notice("Aproxime-se do Baú no depósito [E] para mover itens do Baú!", 2.0, true)
		return false

	var src_item := get_slot_item(src_zone, src_idx)
	if src_item.is_empty():
		return false
	var st := String(src_item.get("slot_type", "pocket"))

	# Upgrade solto em slot bloqueado dos bolsos expande automaticamente!
	if dst_zone == "pocket" and dst_idx >= pocket_capacity:
		if st == "upgrade":
			if apply_pocket_upgrade(int(src_item.get("add_slots", 2))):
				_set_slot_item(src_zone, src_idx, {})
				_refresh_all_views()
				return true
		show_notice("Espaço bloqueado! Instale uma Pochete/Mochila de upgrade para liberar.", 2.0, true)
		return false

	# Validacao realista de onde cada item encaixa!
	if dst_zone in ["back", "belt_pistol", "belt_flashlight", "belt_knife"]:
		if st != dst_zone:
			var want_lbl := String(SLOT_LABELS.get(st, "outro espaço"))
			show_notice("%s não encaixa aqui — coloque em: %s!" % [String(src_item.get("short", "")), want_lbl], 2.2, true)
			play_ui_click.emit(0.72)
			return false
	elif dst_zone == "pocket":
		if st != "pocket":
			if st == "upgrade":
				if apply_pocket_upgrade(int(src_item.get("add_slots", 2))):
					_set_slot_item(src_zone, src_idx, {})
					_refresh_all_views()
					return true
			var want_lbl2 := String(SLOT_LABELS.get(st, "outro espaço"))
			show_notice("%s não cabe nos Bolsos — coloque em: %s!" % [String(src_item.get("short", "")), want_lbl2], 2.2, true)
			play_ui_click.emit(0.72)
			return false

	var dst_item := get_slot_item(dst_zone, dst_idx)
	# Se destino esta ocupado, verifica se o item que vai voltar para src_zone cabe la!
	if not dst_item.is_empty():
		var dst_st := String(dst_item.get("slot_type", "pocket"))
		if src_zone in ["back", "belt_pistol", "belt_flashlight", "belt_knife"] and dst_st != src_zone:
			# Se nao cabe de volta no slot corporal de origem, tenta guardar o destino no Bau (se aberto)
			if chest_open:
				var free_c := _find_first_empty_slot("chest")
				if free_c >= 0:
					_set_slot_item("chest", free_c, dst_item)
					_set_slot_item(dst_zone, dst_idx, src_item)
					_set_slot_item(src_zone, src_idx, {})
					selected_id = String(src_item.get("id", ""))
					play_ui_click.emit(1.08)
					_emit_loadout_sync()
					_refresh_all_views()
					return true
			show_notice("Não é possível trocar esses itens de lugar!", 1.8, true)
			return false
		if src_zone == "pocket" and dst_st != "pocket":
			show_notice("Esse item não cabe nos Bolsos!", 1.8, true)
			return false

	_set_slot_item(dst_zone, dst_idx, src_item)
	_set_slot_item(src_zone, src_idx, dst_item)
	selected_id = String(src_item.get("id", ""))
	play_ui_click.emit(1.10)

	# Mensagem tatil confirmando encaixe no corpo 3D
	if dst_zone == "back":
		show_notice("%s colocada nas Costas!" % String(src_item.get("name", "")), 1.8, true)
	elif dst_zone == "belt_pistol":
		show_notice("%s encaixada no Cinto Direito!" % String(src_item.get("name", "")), 1.8, true)
	elif dst_zone == "belt_flashlight":
		show_notice("Lanterna presa no Cinto Esquerdo!", 1.8, true)
	elif dst_zone == "belt_knife":
		show_notice("Faca de Combate encaixada na Bainha!", 1.8, true)
	elif dst_zone == "chest":
		show_notice("%s guardada no Baú." % String(src_item.get("short", "")), 1.5, true)

	if src_zone in ["back", "belt_pistol", "belt_flashlight", "belt_knife"] or dst_zone in ["back", "belt_pistol", "belt_flashlight", "belt_knife"]:
		_emit_loadout_sync()
	_refresh_all_views()
	return true


func _start_drag_from(zone: String, idx: int, mouse_pos: Vector2) -> void:
	var it := get_slot_item(zone, idx)
	if it.is_empty():
		return
	selected_id = String(it.get("id", ""))
	drag_item = it
	drag_source_zone = zone
	drag_source_idx = idx
	_drag_press_pos = mouse_pos
	_drag_moved = false
	_update_drag_ghost(mouse_pos)
	play_ui_click.emit(1.12)
	_refresh_all_views()


func cancel_drag() -> void:
	drag_item = {}
	drag_source_zone = ""
	drag_source_idx = -1
	_drag_moved = false
	if drag_ghost:
		drag_ghost.visible = false
	_refresh_all_views()


func try_drop_on_body_slot(target_slot: String) -> bool:
	if drag_item.is_empty():
		return false
	var ok := move_item_between(drag_source_zone, drag_source_idx, target_slot, -1)
	cancel_drag()
	return ok


func _on_slot_mouse_down(zone: String, idx: int, mouse_pos: Vector2) -> void:
	if not drag_item.is_empty():
		move_item_between(drag_source_zone, drag_source_idx, zone, idx)
		cancel_drag()
		return
	var it := get_slot_item(zone, idx)
	if it.is_empty():
		return
	_start_drag_from(zone, idx, mouse_pos)


func _on_slot_mouse_up(zone: String, idx: int) -> void:
	if drag_item.is_empty():
		return
	if _drag_moved:
		if not (zone == drag_source_zone and idx == drag_source_idx):
			move_item_between(drag_source_zone, drag_source_idx, zone, idx)
		cancel_drag()
	else:
		# Clique simples sem arrastar apenas seleciona o item no inspetor (cancela arraste)
		cancel_drag()


func _on_slot_double_click(zone: String, idx: int) -> void:
	cancel_drag()
	var it := get_slot_item(zone, idx)
	if it.is_empty():
		return
	var id := String(it.get("id", ""))
	var st := String(it.get("slot_type", "pocket"))
	if zone == "chest" and chest_open:
		if st in ["back", "belt_pistol", "belt_flashlight", "belt_knife"]:
			# Se for arma grande ou bainha traseira, gira Miriam suavemente para mostrar encaixe!
			if st == "back" or st == "belt_knife":
				spin_miriam_to(PI)
			move_item_between("chest", idx, st, -1)
			return
		elif st == "pocket":
			var free_p := _find_first_empty_slot("pocket")
			if free_p >= 0:
				move_item_between("chest", idx, "pocket", free_p)
			else:
				show_notice("Bolsos cheios (%d/%d)! Guarde algo no Baú ou instale uma Pochete." % [get_used_pockets(), pocket_capacity], 2.2, true)
			return
	use_item_by_id(id)


func _on_slot_right_click(zone: String, idx: int) -> void:
	if not drag_item.is_empty():
		cancel_drag()
		return
	var it := get_slot_item(zone, idx)
	if it.is_empty():
		return
	selected_id = String(it.get("id", ""))
	if zone == "pocket" and chest_open:
		var free_c := _find_first_empty_slot("chest")
		if free_c >= 0:
			move_item_between("pocket", idx, "chest", free_c)
			return
	_on_slot_double_click(zone, idx)


func _on_body_slot_double_click(slot_key: String) -> void:
	cancel_drag()
	var it: Dictionary = body_slots.get(slot_key, {})
	if it.is_empty():
		return
	var wid := String(it.get("id", ""))
	if slot_key in ["back", "belt_pistol", "belt_knife"] and wid != "":
		weapon_equipped.emit(wid)
		play_ui_click.emit(1.06)
		_refresh_all_views()


func spin_miriam_to(target_yaw: float) -> void:
	turntable_target_yaw = target_yaw
	_turntable_auto_spin = true


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		if not drag_item.is_empty():
			if event.position.distance_to(_drag_press_pos) > 8.0:
				_drag_moved = true
			_update_drag_ghost(event.position)
	elif event is InputEventMouseButton and (not event.pressed):
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_spin_dragging = false
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_spin_dragging = false
			if not drag_item.is_empty() and _drag_moved:
				_resolve_global_drop(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_A or event.keycode == KEY_LEFT:
			turntable_yaw -= 0.55
			turntable_target_yaw = turntable_yaw
			_turntable_auto_spin = false
		elif event.keycode == KEY_D or event.keycode == KEY_RIGHT:
			turntable_yaw += 0.55
			turntable_target_yaw = turntable_yaw
			_turntable_auto_spin = false


func _resolve_global_drop(global_mouse: Vector2) -> void:
	if drag_item.is_empty():
		return
	# 1. Soltou sobre o palco 3D da Miriam (Costas / Cinto Dir. / Cinto Esq.)?
	if body_overlay and body_overlay.get_global_rect().has_point(global_mouse):
		var local_pt := global_mouse - body_overlay.get_global_rect().position
		var hit_slot := body_overlay._hit_test_body_slot(local_pt)
		if hit_slot != "":
			try_drop_on_body_slot(hit_slot)
			return
		# Se soltou no corpo 3D fora de um box exato mas o slot valido esta visivel, encaixa suavemente!
		var dst_st := String(drag_item.get("slot_type", ""))
		if dst_st in ["back", "belt_pistol", "belt_flashlight", "belt_knife"]:
			var fac := float(body_overlay.slot_facing.get(dst_st, 0.0))
			if fac > 0.05:
				try_drop_on_body_slot(dst_st)
				return
			else:
				show_notice("Vire Miriam para o lado certo antes de encaixar! (Botão Dir. ou clique em COSTAS)", 2.2, true)
				spin_miriam_to(PI if (dst_st == "back" or dst_st == "belt_knife") else 0.18)
				cancel_drag()
				return

	# 2. Soltou sobre algum slot dos Bolsos?
	for s_ctrl in pocket_slot_ctrls:
		if s_ctrl.get_global_rect().has_point(global_mouse):
			move_item_between(drag_source_zone, drag_source_idx, "pocket", s_ctrl.slot_idx)
			cancel_drag()
			return
	if pockets_panel and pockets_panel.get_global_rect().has_point(global_mouse):
		var st := String(drag_item.get("slot_type", ""))
		if st == "upgrade":
			use_item_by_id(String(drag_item.get("id", "")))
			cancel_drag()
			return
		var fp := _find_first_empty_slot("pocket")
		if fp >= 0:
			move_item_between(drag_source_zone, drag_source_idx, "pocket", fp)
			cancel_drag()
			return

	# 3. Soltou sobre algum slot do Bau (se Bau aberto)?
	if chest_open:
		for c_ctrl in chest_slot_ctrls:
			if c_ctrl.get_global_rect().has_point(global_mouse):
				move_item_between(drag_source_zone, drag_source_idx, "chest", c_ctrl.slot_idx)
				cancel_drag()
				return
		if right_panel and right_panel.get_global_rect().has_point(global_mouse):
			var fc := _find_first_empty_slot("chest")
			if fc >= 0:
				move_item_between(drag_source_zone, drag_source_idx, "chest", fc)
				cancel_drag()
				return

	cancel_drag()


func _update_drag_ghost(global_mouse: Vector2) -> void:
	if not drag_ghost:
		return
	if drag_item.is_empty() or not _drag_moved:
		drag_ghost.visible = false
		return
	drag_ghost.visible = true
	drag_ghost.position = global_mouse + Vector2(12, -18)
	var ik := String(drag_item.get("icon_key", drag_item.get("id", "")))
	if drag_ghost_icon:
		drag_ghost_icon.texture = item_icon_textures.get(ik, null)
		drag_ghost_icon.visible = drag_ghost_icon.texture != null
	if drag_ghost_lbl:
		var st := String(drag_item.get("slot_type", "pocket"))
		drag_ghost_lbl.text = "%s\n→ %s" % [String(drag_item.get("short", "")), String(SLOT_LABELS.get(st, ""))]


func _process(delta: float) -> void:
	if not is_open:
		return
	_pulse_time += delta
	if _turntable_auto_spin:
		turntable_yaw = lerp_angle(turntable_yaw, turntable_target_yaw, clampf(9.0 * delta, 0.0, 1.0))
		if absf(angle_difference(turntable_yaw, turntable_target_yaw)) < 0.02:
			turntable_yaw = turntable_target_yaw
			_turntable_auto_spin = false

	# Se o jogador estiver arrastando um item e passar o mouse sobre [COSTAS] ou [FRENTE], gira Miriam automaticamente!
	if not drag_item.is_empty():
		var gm := get_viewport().get_mouse_position() if get_viewport() else Vector2(-999, -999)
		if btn_turn_back and btn_turn_back.get_global_rect().has_point(gm):
			_hover_turn_back_timer += delta
			if _hover_turn_back_timer > 0.14:
				spin_miriam_to(PI)
		else:
			_hover_turn_back_timer = 0.0
		if btn_turn_front and btn_turn_front.get_global_rect().has_point(gm):
			_hover_turn_front_timer += delta
			if _hover_turn_front_timer > 0.14:
				spin_miriam_to(0.18)
		else:
			_hover_turn_front_timer = 0.0

	if turntable_root:
		turntable_root.rotation.y = turntable_yaw
	if preview_anim and preview_anim.current_animation != "":
		preview_anim.advance(delta)

	if body_overlay:
		if preview_vp and body_overlay.size.x >= 64.0 and body_overlay.size.y >= 64.0:
			var want_sz := Vector2i(
				clampi(int(round(body_overlay.size.x)), 240, 640),
				clampi(int(round(body_overlay.size.y)), 200, 640)
			)
			if abs(preview_vp.size.x - want_sz.x) >= 4 or abs(preview_vp.size.y - want_sz.y) >= 4:
				preview_vp.size = want_sz
		body_overlay.queue_redraw()
	if not drag_item.is_empty():
		for sc in pocket_slot_ctrls:
			sc.queue_redraw()
		if chest_open:
			for cc in chest_slot_ctrls:
				cc.queue_redraw()
		_update_panel_drop_highlights()


func _update_panel_drop_highlights() -> void:
	var pulse := 0.55 + 0.45 * sin(_pulse_time * 7.5)
	var dragging := not drag_item.is_empty()
	var drag_st := String(drag_item.get("slot_type", "")) if dragging else ""

	if pockets_panel:
		var psb := pockets_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if psb:
			if dragging and (drag_st == "pocket" or drag_st == "upgrade"):
				psb.border_color = Color("#4ade80").lerp(Color("#f5c249"), 0.5 * pulse)
			else:
				psb.border_color = Color("#3a4658")

	if right_panel:
		var rsb := right_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if rsb:
			if dragging and chest_open and drag_source_zone != "chest":
				rsb.border_color = Color("#f5c249").lightened(0.15 * pulse)
			else:
				rsb.border_color = Color("#4a5568")

	if btn_turn_back:
		if dragging and (drag_st == "back" or drag_st == "belt_knife") and absf(angle_difference(turntable_yaw, PI)) > 0.85:
			_style_button(btn_turn_back, Color("#4a3610"), Color("#634918"), Color("#fde047"), Color("#fef3c7"))
		else:
			_style_button(btn_turn_back, Color("#151c27"), Color("#222e40"), Color("#4b5a70"), Color("#e2e8f0"))


func get_projected_body_anchors(overlay_sz: Vector2) -> Dictionary:
	var out: Dictionary = {}
	if not preview_cam or not preview_vp or not turntable_root:
		return {
			"back": {"pos": Vector2(overlay_sz.x * 0.50, overlay_sz.y * 0.36), "facing": 1.0},
			"belt_pistol": {"pos": Vector2(overlay_sz.x * 0.38, overlay_sz.y * 0.56), "facing": 1.0},
			"belt_flashlight": {"pos": Vector2(overlay_sz.x * 0.62, overlay_sz.y * 0.56), "facing": 1.0},
			"belt_knife": {"pos": Vector2(overlay_sz.x * 0.56, overlay_sz.y * 0.54), "facing": 1.0},
		}
	var cam_dir := (preview_cam.global_position - turntable_root.global_position).normalized()
	var vp_sz := Vector2(maxf(1.0, float(preview_vp.size.x)), maxf(1.0, float(preview_vp.size.y)))
	var pairs := [
		["back", marker_back, Vector3(0.0, 0.0, -1.0)],
		["belt_pistol", marker_belt_pistol, Vector3(-0.78, 0.0, 0.62).normalized()],
		["belt_flashlight", marker_belt_fl, Vector3(0.78, 0.0, 0.62).normalized()],
		["belt_knife", marker_belt_knife, Vector3(0.10, 0.0, -0.99).normalized()],
	]
	for p in pairs:
		var k: String = String(p[0])
		var m: Marker3D = p[1]
		var loc_n: Vector3 = p[2]
		if m and m.is_inside_tree():
			var wp := m.global_position
			var sp := preview_cam.unproject_position(wp)
			var scaled := Vector2((sp.x / vp_sz.x) * overlay_sz.x, (sp.y / vp_sz.y) * overlay_sz.y)
			var world_n := (turntable_root.global_basis * loc_n).normalized()
			out[k] = {"pos": scaled, "facing": world_n.dot(cam_dir)}
		else:
			out[k] = {"pos": overlay_sz * 0.5, "facing": 1.0}
	return out


func _make_panel_style(bg: Color, border: Color, radius: int = 5, border_w: int = 1, pad_x: int = 10, pad_y: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _style_button(btn: Button, bg: Color, hover_bg: Color, border: Color, font_col: Color = Color("#e2e8f0")) -> void:
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 4, 1, 8, 4))
	btn.add_theme_stylebox_override("hover", _make_panel_style(hover_bg, border.lightened(0.25), 4, 1, 8, 4))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.20), border, 4, 1, 8, 4))
	btn.add_theme_stylebox_override("disabled", _make_panel_style(Color("#10151e"), Color("#243040"), 4, 1, 8, 4))
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_color_override("font_disabled_color", Color("#475569"))


func _build_ui() -> void:
	root_ctrl = Control.new()
	root_ctrl.name = "AttacheHUDRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# 1. Flash de sangue nas bordas
	damage_flash = ColorRect.new()
	damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_flash.color = Color(0.62, 0.04, 0.06, 0.0)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(damage_flash)

	# 2. Toast efemero discreto no topo-centro
	toast_panel = PanelContainer.new()
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.anchor_left = 0.5
	toast_panel.anchor_right = 0.5
	toast_panel.anchor_top = 0.0
	toast_panel.anchor_bottom = 0.0
	toast_panel.offset_left = -260
	toast_panel.offset_right = 260
	toast_panel.offset_top = 14
	toast_panel.offset_bottom = 42
	toast_panel.visible = false
	toast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.09, 0.86), Color("#8c7344"), 4, 1, 12, 5))
	root_ctrl.add_child(toast_panel)

	lbl_hint = Label.new()
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hint.add_theme_font_size_override("font_size", 11)
	lbl_hint.add_theme_color_override("font_color", Color("#f1e4cc"))
	lbl_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_child(lbl_hint)

	# 2b. Painel opcional de controles [H]
	help_panel = PanelContainer.new()
	help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_panel.anchor_left = 0.0
	help_panel.anchor_right = 0.0
	help_panel.anchor_top = 0.0
	help_panel.anchor_bottom = 0.0
	help_panel.offset_left = 18
	help_panel.offset_top = 18
	help_panel.visible = false
	help_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.06, 0.09, 0.88), Color("#384c66"), 5, 1, 12, 8))
	root_ctrl.add_child(help_panel)

	var hvb := VBoxContainer.new()
	hvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hvb.add_theme_constant_override("separation", 3)
	help_panel.add_child(hvb)

	lbl_help_mode = Label.new()
	lbl_help_mode.text = "LIMIAR 2 — CONTROLES [H para ocultar]"
	lbl_help_mode.add_theme_font_size_override("font_size", 11)
	lbl_help_mode.add_theme_color_override("font_color", Color("#e8c074"))
	lbl_help_mode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hvb.add_child(lbl_help_mode)

	var hbody := Label.new()
	hbody.text = "WASD: Andar | Shift: Correr | Ctrl/C: Agachar | 1: Pistola (Cinto) | 2: Arma Grande (Costas) | 3: Faca\nDir./Q: Focar Cone | Esq.: Atirar / Cortar | V: Golpe Rápido de Faca (ou Contra-Ataque!) | R: Recarregar\nE: Baú de Suprimentos / Afastar Zumbi | TAB/I: Inventário 3D | F: Lanterna | Scroll/Z/F4: Zoom | F5: Recarregar Editor | B: Agarrão | T: Reiniciar"
	hbody.add_theme_font_size_override("font_size", 10)
	hbody.add_theme_color_override("font_color", Color("#cbd5e1"))
	hbody.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hvb.add_child(hbody)

	# 2c. Prompt diegetico flutuante sobre o Bau 3D no deposito ([E] BAU DE SUPRIMENTOS)
	chest_world_prompt = PanelContainer.new()
	chest_world_prompt.name = "ChestWorldPrompt"
	chest_world_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chest_world_prompt.visible = false
	chest_world_prompt.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.11, 0.88), Color("#d9a94c"), 4, 2, 10, 4))
	root_ctrl.add_child(chest_world_prompt)

	var clbl := Label.new()
	clbl.text = "[E] BAÚ DE SUPRIMENTOS"
	clbl.add_theme_font_size_override("font_size", 11)
	clbl.add_theme_color_override("font_color", Color("#fef3c7"))
	clbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chest_world_prompt.add_child(clbl)

	# 3. CANTO INFERIOR ESQUERDO — SOMENTE O ROSTO DA MIRIAM + MEDIDOR 5 BARRAS
	portrait_dock = PanelContainer.new()
	portrait_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_dock.anchor_left = 0.0
	portrait_dock.anchor_right = 0.0
	portrait_dock.anchor_top = 1.0
	portrait_dock.anchor_bottom = 1.0
	portrait_dock.offset_left = _portrait_base_left
	portrait_dock.offset_right = _portrait_base_left + PORTRAIT_BOX_SIZE
	portrait_dock.offset_top = -(18.0 + PORTRAIT_BOX_SIZE)
	portrait_dock.offset_bottom = -18.0
	portrait_dock.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.08, 0.90), Color("#465264"), 3, 2, 2, 2))
	root_ctrl.add_child(portrait_dock)
	portrait_frame = portrait_dock

	portrait_rect = TextureRect.new()
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait_rect.custom_minimum_size = Vector2(PORTRAIT_BOX_SIZE - 8.0, PORTRAIT_BOX_SIZE - 8.0)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.texture = portrait_textures.get(3, null)
	portrait_dock.add_child(portrait_rect)

	noise_meter = NoiseWaveMeter.new()
	noise_meter.name = "NoiseWaveMeter"
	noise_meter.anchor_left = 0.0
	noise_meter.anchor_right = 0.0
	noise_meter.anchor_top = 1.0
	noise_meter.anchor_bottom = 1.0
	noise_meter.offset_left = _portrait_base_left + PORTRAIT_BOX_SIZE + 8.0
	noise_meter.offset_right = _portrait_base_left + PORTRAIT_BOX_SIZE + 44.0
	noise_meter.offset_top = -40.0
	noise_meter.offset_bottom = -18.0
	root_ctrl.add_child(noise_meter)

	# 4. CANTO INFERIOR DIREITO — CAPSULA MINIMALISTA
	re4_dock = PanelContainer.new()
	re4_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	re4_dock.anchor_left = 1.0
	re4_dock.anchor_right = 1.0
	re4_dock.anchor_top = 1.0
	re4_dock.anchor_bottom = 1.0
	re4_dock.offset_left = -226
	re4_dock.offset_right = -18
	re4_dock.offset_top = -66
	re4_dock.offset_bottom = -18
	re4_dock.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.06, 0.09, 0.78), Color("#38475a"), 5, 1, 10, 6))
	root_ctrl.add_child(re4_dock)

	var dock_vb := VBoxContainer.new()
	dock_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_vb.add_theme_constant_override("separation", 4)
	re4_dock.add_child(dock_vb)

	var dock_row := HBoxContainer.new()
	dock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_row.add_theme_constant_override("separation", 8)
	dock_vb.add_child(dock_row)

	dock_weapon_icon = TextureRect.new()
	dock_weapon_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_weapon_icon.custom_minimum_size = Vector2(56, 26)
	dock_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dock_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dock_weapon_icon.texture = item_icon_textures.get("glock", null)
	dock_row.add_child(dock_weapon_icon)

	var ammo_row := HBoxContainer.new()
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ammo_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ammo_row.add_theme_constant_override("separation", 3)
	dock_row.add_child(ammo_row)

	lbl_ammo_big = Label.new()
	lbl_ammo_big.text = "12"
	lbl_ammo_big.add_theme_font_size_override("font_size", 19)
	lbl_ammo_big.add_theme_color_override("font_color", Color("#f1f5f9"))
	lbl_ammo_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.add_child(lbl_ammo_big)

	lbl_ammo_reserve = Label.new()
	lbl_ammo_reserve.text = "/ 24"
	lbl_ammo_reserve.add_theme_font_size_override("font_size", 12)
	lbl_ammo_reserve.add_theme_color_override("font_color", Color("#c2a878"))
	lbl_ammo_reserve.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.add_child(lbl_ammo_reserve)

	btn_open_case = Button.new()
	btn_open_case.text = "TAB"
	btn_open_case.focus_mode = Control.FOCUS_NONE
	btn_open_case.custom_minimum_size = Vector2(36, 24)
	btn_open_case.add_theme_font_size_override("font_size", 10)
	_style_button(btn_open_case, Color(0.08, 0.11, 0.16, 0.85), Color(0.14, 0.20, 0.28, 0.95), Color("#4c5f78"), Color("#cbd5e1"))
	btn_open_case.pressed.connect(func(): toggle_case(_chest_prompt_visible))
	dock_row.add_child(btn_open_case)

	focus_bar_wrap = Control.new()
	focus_bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_bar_wrap.custom_minimum_size = Vector2(188, 3)
	focus_bar_wrap.visible = false
	dock_vb.add_child(focus_bar_wrap)

	var focus_bg_rect := ColorRect.new()
	focus_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	focus_bg_rect.color = Color(0.16, 0.20, 0.26, 0.65)
	focus_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_bar_wrap.add_child(focus_bg_rect)

	focus_bar_fill = ColorRect.new()
	focus_bar_fill.position = Vector2.ZERO
	focus_bar_fill.size = Vector2(0, 3)
	focus_bar_fill.color = Color("#d99a4e")
	focus_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_bar_wrap.add_child(focus_bar_fill)

	# 5. PROMPT DIEGETICO DE AGARRAO
	grapple_prompt = GrapplePromptRing.new()
	grapple_prompt.name = "GrapplePromptRing"
	root_ctrl.add_child(grapple_prompt)

	# 6. Banner de Morte no topo
	death_banner = PanelContainer.new()
	death_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_banner.anchor_left = 0.5
	death_banner.anchor_right = 0.5
	death_banner.anchor_top = 0.0
	death_banner.anchor_bottom = 0.0
	death_banner.offset_left = -255
	death_banner.offset_right = 255
	death_banner.offset_top = 22
	death_banner.offset_bottom = 104
	death_banner.visible = false
	death_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.02, 0.03, 0.86), Color("#ef4444"), 8, 2, 16, 10))
	root_ctrl.add_child(death_banner)

	var dvb := VBoxContainer.new()
	dvb.alignment = BoxContainer.ALIGNMENT_CENTER
	dvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_banner.add_child(dvb)

	var d_title := Label.new()
	d_title.text = "VOCÊ MORREU"
	d_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_title.add_theme_font_size_override("font_size", 26)
	d_title.add_theme_color_override("font_color", Color("#f87171"))
	d_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dvb.add_child(d_title)

	var d_sub := Label.new()
	d_sub.text = "Miriam sucumbiu após 3 mordidas. Pressione [T], [Enter] ou clique para tentar novamente."
	d_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_sub.add_theme_font_size_override("font_size", 12)
	d_sub.add_theme_color_override("font_color", Color("#fde8e8"))
	d_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dvb.add_child(d_sub)

	# 7. MODAL DO INVENTARIO RPG 3D INTERATIVO + BAU DE SUPRIMENTOS
	_build_rpg_3d_inventory_modal()


func _build_rpg_3d_inventory_modal() -> void:
	case_backdrop = ColorRect.new()
	case_backdrop.name = "RPGInventoryBackdrop"
	case_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	case_backdrop.color = Color(0.02, 0.03, 0.05, 0.78)
	case_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	case_backdrop.visible = false
	root_ctrl.add_child(case_backdrop)

	case_shell = PanelContainer.new()
	case_shell.name = "RPGInventoryShell"
	case_shell.anchor_left = 0.5
	case_shell.anchor_right = 0.5
	case_shell.anchor_top = 0.5
	case_shell.anchor_bottom = 0.5
	case_shell.offset_left = -520
	case_shell.offset_right = 520
	case_shell.offset_top = -318
	case_shell.offset_bottom = 318
	case_shell.mouse_filter = Control.MOUSE_FILTER_STOP
	case_shell.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.97), Color("#9d7e45"), 8, 2, 16, 12))
	case_backdrop.add_child(case_shell)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 10)
	case_shell.add_child(main_vb)

	# Barra de titulo superior
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	main_vb.add_child(top_bar)

	lbl_modal_title = Label.new()
	lbl_modal_title.text = "EQUIPAMENTO 3D — MIRIAM"
	lbl_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_modal_title.add_theme_font_size_override("font_size", 17)
	lbl_modal_title.add_theme_color_override("font_color", Color("#f1e4cc"))
	top_bar.add_child(lbl_modal_title)

	lbl_drag_guide = Label.new()
	lbl_drag_guide.text = "Arraste os itens direto nas Costas, Cinto ou Bolsos"
	lbl_drag_guide.add_theme_font_size_override("font_size", 11)
	lbl_drag_guide.add_theme_color_override("font_color", Color("#c9a15a"))
	top_bar.add_child(lbl_drag_guide)

	btn_close_modal = Button.new()
	btn_close_modal.text = "FECHAR [ESC]"
	btn_close_modal.focus_mode = Control.FOCUS_NONE
	btn_close_modal.add_theme_font_size_override("font_size", 11)
	_style_button(btn_close_modal, Color("#1b2330"), Color("#2c394d"), Color("#64748b"), Color("#e2e8f0"))
	btn_close_modal.pressed.connect(func(): close_case())
	top_bar.add_child(btn_close_modal)

	# Corpo principal dividido: ESQUERDA (Miriam 3D Giratoria + Bolsos) | DIREITA (Bau de Suprimentos + Inspetor)
	var body_hb := HBoxContainer.new()
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 14)
	main_vb.add_child(body_hb)

	# --- COLUNA ESQUERDA: MIRIAM 3D INTERATIVA + BOLSOS (6 -> 10) ---
	var left_vb := VBoxContainer.new()
	left_vb.custom_minimum_size = Vector2(462, 0)
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 8)
	body_hb.add_child(left_vb)

	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.09, 1.0), Color("#46556a"), 6, 1, 6, 6))
	left_vb.add_child(stage_panel)

	var stage_vb := VBoxContainer.new()
	stage_vb.add_theme_constant_override("separation", 5)
	stage_panel.add_child(stage_vb)

	# SubViewport 3D isolado com Miriam giratoria + coldres 3D reais!
	var vp_wrap := Control.new()
	vp_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_wrap.custom_minimum_size = Vector2(442, 342)
	stage_vb.add_child(vp_wrap)

	_setup_miriam_3d_turntable(vp_wrap)

	body_overlay = Body3DOverlay.new()
	body_overlay.hud_owner = self
	body_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp_wrap.add_child(body_overlay)

	# Botoes de giro rapido 360 (tambem auto-giram ao passar item arrastado por cima!)
	var rot_bar := HBoxContainer.new()
	rot_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	rot_bar.add_theme_constant_override("separation", 6)
	stage_vb.add_child(rot_bar)

	var btn_left := Button.new()
	btn_left.text = "◀ GIRAR"
	btn_left.focus_mode = Control.FOCUS_NONE
	btn_left.add_theme_font_size_override("font_size", 10)
	_style_button(btn_left, Color("#151c27"), Color("#222e40"), Color("#4b5a70"), Color("#e2e8f0"))
	btn_left.pressed.connect(func(): spin_miriam_to(turntable_yaw - PI * 0.5))
	rot_bar.add_child(btn_left)

	btn_turn_front = Button.new()
	btn_turn_front.text = "FRENTE (CINTO)"
	btn_turn_front.focus_mode = Control.FOCUS_NONE
	btn_turn_front.add_theme_font_size_override("font_size", 10)
	_style_button(btn_turn_front, Color("#151c27"), Color("#222e40"), Color("#4b5a70"), Color("#e2e8f0"))
	btn_turn_front.pressed.connect(func(): spin_miriam_to(0.18))
	rot_bar.add_child(btn_turn_front)

	btn_turn_back = Button.new()
	btn_turn_back.text = "COSTAS (ARMA GRANDE)"
	btn_turn_back.focus_mode = Control.FOCUS_NONE
	btn_turn_back.add_theme_font_size_override("font_size", 10)
	_style_button(btn_turn_back, Color("#151c27"), Color("#222e40"), Color("#4b5a70"), Color("#e2e8f0"))
	btn_turn_back.pressed.connect(func(): spin_miriam_to(PI))
	rot_bar.add_child(btn_turn_back)

	var btn_right := Button.new()
	btn_right.text = "GIRAR ▶"
	btn_right.focus_mode = Control.FOCUS_NONE
	btn_right.add_theme_font_size_override("font_size", 10)
	_style_button(btn_right, Color("#151c27"), Color("#222e40"), Color("#4b5a70"), Color("#e2e8f0"))
	btn_right.pressed.connect(func(): spin_miriam_to(turntable_yaw + PI * 0.5))
	rot_bar.add_child(btn_right)

	# Painel de BOLSOS (2 linhas x 5 = 6 ativos + 4 upgrades futuros)
	pockets_panel = PanelContainer.new()
	pockets_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.10, 0.96), Color("#3a4658"), 6, 2, 10, 8))
	left_vb.add_child(pockets_panel)

	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 6)
	pockets_panel.add_child(p_vb)

	lbl_pockets_title = Label.new()
	lbl_pockets_title.text = "BOLSOS (4/6) — Upgrades liberam até 10 espaços"
	lbl_pockets_title.add_theme_font_size_override("font_size", 11)
	lbl_pockets_title.add_theme_color_override("font_color", Color("#e8be63"))
	p_vb.add_child(lbl_pockets_title)

	var p_grid := GridContainer.new()
	p_grid.columns = 5
	p_grid.add_theme_constant_override("h_separation", 6)
	p_grid.add_theme_constant_override("v_separation", 6)
	p_vb.add_child(p_grid)

	pocket_slot_ctrls.clear()
	for i in range(MAX_POCKET_CAPACITY):
		var sc := SlotCardControl.new()
		sc.hud_owner = self
		sc.zone = "pocket"
		sc.slot_idx = i
		sc.custom_minimum_size = Vector2(80, 62)
		p_grid.add_child(sc)
		pocket_slot_ctrls.append(sc)

	# --- COLUNA DIREITA: BAU DE SUPRIMENTOS (6x4) + INSPETOR ---
	right_panel = PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.11, 0.96), Color("#4a5568"), 6, 2, 12, 10))
	body_hb.add_child(right_panel)

	var right_vb := VBoxContainer.new()
	right_vb.add_theme_constant_override("separation", 10)
	right_panel.add_child(right_vb)

	var r_hdr := HBoxContainer.new()
	right_vb.add_child(r_hdr)

	lbl_right_title = Label.new()
	lbl_right_title.text = "BAÚ DE SUPRIMENTOS"
	lbl_right_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_right_title.add_theme_font_size_override("font_size", 14)
	lbl_right_title.add_theme_color_override("font_color", Color("#f1e4cc"))
	r_hdr.add_child(lbl_right_title)

	lbl_chest_count = Label.new()
	lbl_chest_count.text = "5/24"
	lbl_chest_count.add_theme_font_size_override("font_size", 13)
	lbl_chest_count.add_theme_color_override("font_color", Color("#c9a15a"))
	r_hdr.add_child(lbl_chest_count)

	# Grade 6x4 do Bau (visivel quando aberto no Bau [E])
	var chest_box := PanelContainer.new()
	chest_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chest_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.05, 0.08, 1.0), Color("#263344"), 5, 1, 8, 8))
	right_vb.add_child(chest_box)
	chest_grid_wrap = chest_box

	var c_grid := GridContainer.new()
	c_grid.columns = CHEST_COLS
	c_grid.add_theme_constant_override("h_separation", 6)
	c_grid.add_theme_constant_override("v_separation", 6)
	chest_box.add_child(c_grid)

	chest_slot_ctrls.clear()
	for j in range(CHEST_CAPACITY):
		var cc := SlotCardControl.new()
		cc.hud_owner = self
		cc.zone = "chest"
		cc.slot_idx = j
		cc.custom_minimum_size = Vector2(76, 68)
		c_grid.add_child(cc)
		chest_slot_ctrls.append(cc)

	# Aviso elegante quando aberto longe do Bau via [TAB]
	field_locked_notice = PanelContainer.new()
	field_locked_notice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field_locked_notice.visible = false
	field_locked_notice.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.10, 1.0), Color("#364558"), 5, 1, 16, 16))
	right_vb.add_child(field_locked_notice)

	var fn_vb := VBoxContainer.new()
	fn_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	fn_vb.add_theme_constant_override("separation", 10)
	field_locked_notice.add_child(fn_vb)

	var fn_t := Label.new()
	fn_t.text = "EQUIPAMENTO EM CAMPO"
	fn_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fn_t.add_theme_font_size_override("font_size", 15)
	fn_t.add_theme_color_override("font_color", Color("#e8be63"))
	fn_vb.add_child(fn_t)

	var fn_b := Label.new()
	fn_b.text = "Você está longe do Baú de Suprimentos.\n\n• Gire Miriam em 3D à esquerda para conferir as armas nas Costas e no Cinto.\n• Clique duas vezes em um item dos Bolsos para usar cura.\n• Aproxime-se do Baú metálico no depósito e aperte [E] para guardar ou trocar armas (como o Rifle M4 e a Pochete +2 Bolsos)!"
	fn_b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fn_b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fn_b.add_theme_font_size_override("font_size", 12)
	fn_b.add_theme_color_override("font_color", Color("#cbd5e1"))
	fn_vb.add_child(fn_b)

	# Barra do Inspetor de Item + Botoes de Acao
	var insp_panel := PanelContainer.new()
	insp_panel.custom_minimum_size = Vector2(0, 132)
	insp_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.10, 1.0), Color("#3d4c60"), 5, 1, 12, 8))
	right_vb.add_child(insp_panel)

	var insp_vb := VBoxContainer.new()
	insp_vb.add_theme_constant_override("separation", 6)
	insp_panel.add_child(insp_vb)

	var insp_top := HBoxContainer.new()
	insp_top.add_theme_constant_override("separation", 10)
	insp_vb.add_child(insp_top)

	insp_icon_rect = TextureRect.new()
	insp_icon_rect.custom_minimum_size = Vector2(56, 42)
	insp_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	insp_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	insp_top.add_child(insp_icon_rect)

	var insp_txt_vb := VBoxContainer.new()
	insp_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_txt_vb.add_theme_constant_override("separation", 2)
	insp_top.add_child(insp_txt_vb)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	insp_txt_vb.add_child(title_row)

	insp_title = Label.new()
	insp_title.text = "Pistola Glock 19"
	insp_title.add_theme_font_size_override("font_size", 14)
	insp_title.add_theme_color_override("font_color", Color("#f8fafc"))
	title_row.add_child(insp_title)

	insp_slot_badge = Label.new()
	insp_slot_badge.text = "[ENCAIXA EM: CINTO DIR.]"
	insp_slot_badge.add_theme_font_size_override("font_size", 10)
	insp_slot_badge.add_theme_color_override("font_color", Color("#e8be63"))
	title_row.add_child(insp_slot_badge)

	insp_desc = Label.new()
	insp_desc.text = ""
	insp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	insp_desc.add_theme_font_size_override("font_size", 11)
	insp_desc.add_theme_color_override("font_color", Color("#b8c5d6"))
	insp_txt_vb.add_child(insp_desc)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	insp_vb.add_child(act_row)

	btn_primary = Button.new()
	btn_primary.text = "EMPUNHAR / USAR"
	btn_primary.focus_mode = Control.FOCUS_NONE
	btn_primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_primary.add_theme_font_size_override("font_size", 11)
	_style_button(btn_primary, Color("#3b2d12"), Color("#564119"), Color("#d9a94c"), Color("#fef3c7"))
	btn_primary.pressed.connect(_on_btn_primary_pressed)
	act_row.add_child(btn_primary)

	btn_store = Button.new()
	btn_store.text = "GUARDAR NO BAÚ"
	btn_store.focus_mode = Control.FOCUS_NONE
	btn_store.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_store.add_theme_font_size_override("font_size", 11)
	_style_button(btn_store, Color("#172130"), Color("#24334a"), Color("#4b5f7a"), Color("#e2e8f0"))
	btn_store.pressed.connect(_on_btn_store_pressed)
	act_row.add_child(btn_store)

	# 8. Fantasma visual do item durante o arraste (segue o mouse por cima de tudo!)
	drag_ghost = PanelContainer.new()
	drag_ghost.name = "DragGhostCard"
	drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_ghost.visible = false
	drag_ghost.z_index = 100
	drag_ghost.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.14, 0.20, 0.94), Color("#f5c249"), 5, 2, 8, 5))
	root_ctrl.add_child(drag_ghost)

	var gh_hb := HBoxContainer.new()
	gh_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gh_hb.add_theme_constant_override("separation", 6)
	drag_ghost.add_child(gh_hb)

	drag_ghost_icon = TextureRect.new()
	drag_ghost_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_ghost_icon.custom_minimum_size = Vector2(36, 28)
	drag_ghost_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drag_ghost_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gh_hb.add_child(drag_ghost_icon)

	drag_ghost_lbl = Label.new()
	drag_ghost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_ghost_lbl.add_theme_font_size_override("font_size", 10)
	drag_ghost_lbl.add_theme_color_override("font_color", Color("#fef3c7"))
	gh_hb.add_child(drag_ghost_lbl)

	_refresh_all_views()


func _setup_miriam_3d_turntable(parent_ctrl: Control) -> void:
	preview_vp = SubViewport.new()
	preview_vp.name = "Miriam3DPreviewVP"
	preview_vp.own_world_3d = true
	preview_vp.size = Vector2i(440, 340)
	preview_vp.msaa_3d = Viewport.MSAA_DISABLED
	preview_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	parent_ctrl.add_child(preview_vp)

	preview_tex_rect = TextureRect.new()
	preview_tex_rect.name = "Miriam3DPreviewTex"
	preview_tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	preview_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview_tex_rect.texture = preview_vp.get_texture()
	parent_ctrl.add_child(preview_tex_rect)

	var studio := Node3D.new()
	studio.name = "MiriamStudio3D"
	preview_vp.add_child(studio)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.072, 0.105, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.48, 0.58)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	studio.add_child(we)

	var key_l := DirectionalLight3D.new()
	key_l.rotation_degrees = Vector3(-28, 32, 0)
	key_l.light_color = Color(1.0, 0.90, 0.76)
	key_l.light_energy = 1.45
	studio.add_child(key_l)

	var rim_l := DirectionalLight3D.new()
	rim_l.rotation_degrees = Vector3(-16, -140, 0)
	rim_l.light_color = Color(0.55, 0.76, 1.0)
	rim_l.light_energy = 0.95
	studio.add_child(rim_l)

	# Pedestal metalico circular giratorio sob as botas da Miriam
	turntable_root = Node3D.new()
	turntable_root.name = "MiriamTurntable"
	turntable_root.rotation.y = turntable_yaw
	studio.add_child(turntable_root)

	var ped := MeshInstance3D.new()
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.46
	pcm.bottom_radius = 0.50
	pcm.height = 0.06
	pcm.radial_segments = 24
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.14, 0.17, 0.22)
	pmat.metallic = 0.45
	pmat.roughness = 0.65
	ped.mesh = pcm
	ped.material_override = pmat
	ped.position = Vector3(0.0, -0.03, 0.0)
	turntable_root.add_child(ped)

	var ring_m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.44
	tm.outer_radius = 0.47
	tm.rings = 24
	tm.ring_segments = 6
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.78, 0.62, 0.30)
	rmat.emission_enabled = true
	rmat.emission = Color(0.65, 0.48, 0.18)
	rmat.emission_energy_multiplier = 0.7
	ring_m.mesh = tm
	ring_m.material_override = rmat
	ring_m.position = Vector3(0.0, 0.005, 0.0)
	turntable_root.add_child(ring_m)

	# Instancia a Miriam 3D real dentro do SubViewport do Inventario!
	var glb_path := "res://assets/models/protagonist.glb"
	if ResourceLoader.exists(glb_path):
		var ps: PackedScene = load(glb_path)
		if ps:
			preview_miriam = ps.instantiate() as Node3D
			preview_miriam.name = "PreviewMiriam3D"
			turntable_root.add_child(preview_miriam)
			_apply_nearest_recursive(preview_miriam)
			preview_anim = _find_node_of_class(preview_miriam, "AnimationPlayer") as AnimationPlayer
			var skel := _find_node_of_class(preview_miriam, "Skeleton3D") as Skeleton3D
			if preview_anim:
				preview_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				for an in preview_anim.get_animation_list():
					if "idle_female" in String(an).to_lower():
						var a := preview_anim.get_animation(an)
						if a:
							a.loop_mode = Animation.LOOP_LINEAR
						preview_anim.play(an, 0.0)
						preview_anim.seek(0.2, true)
						break
			if skel:
				_attach_preview_3d_holsters(skel)

	# 3 marcadores 3D reais para projeção diegética dos slots Costas / Cinto Dir. / Cinto Esq.
	marker_back = Marker3D.new()
	marker_back.position = Vector3(0.0, 1.15, -0.15)
	turntable_root.add_child(marker_back)

	marker_belt_pistol = Marker3D.new()
	marker_belt_pistol.position = Vector3(-0.15, 0.88, 0.02)
	turntable_root.add_child(marker_belt_pistol)

	marker_belt_fl = Marker3D.new()
	marker_belt_fl.position = Vector3(0.15, 0.88, 0.03)
	turntable_root.add_child(marker_belt_fl)

	marker_belt_knife = Marker3D.new()
	marker_belt_knife.position = Vector3(0.02, 0.90, -0.15)
	turntable_root.add_child(marker_belt_knife)

	preview_cam = Camera3D.new()
	preview_cam.fov = 30.0
	preview_cam.position = Vector3(0.0, 1.00, 3.42)
	studio.add_child(preview_cam)
	preview_cam.look_at(Vector3(0.0, 0.87, 0.0), Vector3.UP)
	preview_cam.current = true
	_sync_preview_3d_holsters()


func _attach_preview_3d_holsters(skel: Skeleton3D) -> void:
	var s := 1.0
	var cur: Node = skel
	while cur != null and cur != turntable_root:
		if cur is Node3D:
			s *= (cur as Node3D).scale.x
		cur = cur.get_parent()
	var inv_s := (1.0 / s) if s > 0.0001 else 1.0
	var s_sp2 := skel.find_bone("mixamorig_Spine2")
	var s_hips := skel.find_bone("mixamorig_Hips")
	var leather_mat := StandardMaterial3D.new()
	leather_mat.albedo_color = Color(0.11, 0.09, 0.08)
	leather_mat.roughness = 0.85

	if s_sp2 >= 0:
		var ba := BoneAttachment3D.new()
		ba.bone_name = skel.get_bone_name(s_sp2)
		skel.add_child(ba)
		var bmount := Node3D.new()
		var b_fwd := Vector3(-0.56, 0.83, 0.0).normalized()
		var b_side := Vector3(0.0, 0.0, -1.0)
		var b_up := b_fwd.cross(b_side).normalized()
		bmount.position = Vector3(-0.01, -0.02, -0.155) * inv_s
		bmount.basis = Basis(b_side, b_up, b_fwd).orthonormalized().scaled(Vector3.ONE * inv_s)
		ba.add_child(bmount)

		preview_back_meshes.clear()
		for wid in ["rifle", "shotgun"]:
			var wp := "res://assets/models/weapons/%s.glb" % wid
			if ResourceLoader.exists(wp):
				var ws: PackedScene = load(wp)
				if ws:
					var wi := ws.instantiate() as Node3D
					wi.position = Vector3(0.0, -0.035, -0.265)
					_apply_nearest_recursive(wi)
					bmount.add_child(wi)
					preview_back_meshes[wid] = wi

	if s_hips >= 0:
		var ha := BoneAttachment3D.new()
		ha.bone_name = skel.get_bone_name(s_hips)
		skel.add_child(ha)

		preview_belt_pistol_node = Node3D.new()
		var p_fwd := Vector3(0.05, -0.97, 0.24).normalized()
		var p_side := Vector3(-1.0, 0.0, 0.0)
		var p_up := p_fwd.cross(p_side).normalized()
		preview_belt_pistol_node.position = Vector3(-0.145, -0.048, 0.012) * inv_s
		preview_belt_pistol_node.basis = Basis(p_side, p_up, p_fwd).orthonormalized().scaled(Vector3.ONE * inv_s)
		ha.add_child(preview_belt_pistol_node)

		var hbox := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.044, 0.068, 0.130)
		hbox.mesh = bm
		hbox.material_override = leather_mat
		hbox.position = Vector3(0.0, 0.048, 0.062)
		preview_belt_pistol_node.add_child(hbox)

		if ResourceLoader.exists("res://assets/models/weapons/glock.glb"):
			var gs: PackedScene = load("res://assets/models/weapons/glock.glb")
			if gs:
				var gi := gs.instantiate() as Node3D
				_apply_nearest_recursive(gi)
				preview_belt_pistol_node.add_child(gi)

		preview_belt_fl_node = Node3D.new()
		preview_belt_fl_node.position = Vector3(0.142, -0.035, 0.026) * inv_s
		preview_belt_fl_node.basis = Basis(Quaternion(Vector3.RIGHT, deg_to_rad(86.0))).scaled(Vector3.ONE * inv_s)
		ha.add_child(preview_belt_fl_node)

		var flm := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.017
		cm.bottom_radius = 0.015
		cm.height = 0.16
		cm.radial_segments = 10
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(0.18, 0.22, 0.28)
		fmat.metallic = 0.45
		flm.mesh = cm
		flm.material_override = fmat
		flm.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		preview_belt_fl_node.add_child(flm)

		preview_belt_knife_node = Node3D.new()
		var k_fwd := Vector3(0.985, -0.10, 0.11).normalized()
		var k_side := Vector3(0.0, 0.0, -1.0)
		var k_up := k_fwd.cross(k_side).normalized()
		preview_belt_knife_node.position = Vector3(-0.084, 0.044, -0.104) * inv_s
		preview_belt_knife_node.basis = Basis(k_side, k_up, k_fwd).orthonormalized().scaled(Vector3.ONE * (inv_s * 0.88))
		ha.add_child(preview_belt_knife_node)

		var sh_m := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.024, 0.042, 0.165)
		sh_m.mesh = sbm
		sh_m.material_override = leather_mat
		sh_m.position = Vector3(0.0, -0.004, 0.145)
		preview_belt_knife_node.add_child(sh_m)

		if ResourceLoader.exists("res://assets/models/weapons/knife.glb"):
			var ks: PackedScene = load("res://assets/models/weapons/knife.glb")
			if ks:
				var ki := ks.instantiate() as Node3D
				_apply_nearest_recursive(ki)
				preview_belt_knife_node.add_child(ki)


func _sync_preview_3d_holsters() -> void:
	var back_id := get_back_weapon_id()
	for wid in preview_back_meshes.keys():
		var wn: Node3D = preview_back_meshes[wid]
		if is_instance_valid(wn):
			wn.visible = (String(wid) == back_id)
	if preview_belt_pistol_node:
		preview_belt_pistol_node.visible = (get_belt_pistol_id() == "glock")
	if preview_belt_fl_node:
		preview_belt_fl_node.visible = has_belt_flashlight()
	if preview_belt_knife_node:
		preview_belt_knife_node.visible = (get_belt_knife_id() == "combat_knife")


func _apply_nearest_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var dup := mat.duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					dup.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
					mi.set_surface_override_material(s, dup)
	for c in node.get_children():
		_apply_nearest_recursive(c)


func _find_node_of_class(node: Node, target_class: String) -> Node:
	if node.get_class() == target_class:
		return node
	for c in node.get_children():
		var r := _find_node_of_class(c, target_class)
		if r:
			return r
	return null


func _on_btn_primary_pressed() -> void:
	if selected_id == "":
		return
	var loc := _find_item_location(selected_id)
	if loc.is_empty():
		return
	var zone := String(loc["zone"])
	var idx := int(loc["idx"])
	var it: Dictionary = loc["item"]
	var st := String(it.get("slot_type", "pocket"))
	if zone == "chest" and chest_open:
		if st in ["back", "belt_pistol", "belt_flashlight", "belt_knife"]:
			if st == "back" or st == "belt_knife":
				spin_miriam_to(PI)
			move_item_between("chest", idx, st, -1)
			return
		elif st == "pocket":
			var fp := _find_first_empty_slot("pocket")
			if fp >= 0:
				move_item_between("chest", idx, "pocket", fp)
			else:
				show_notice("Bolsos cheios (%d/%d)!" % [get_used_pockets(), pocket_capacity], 2.0, true)
			return
	use_item_by_id(selected_id)


func _on_btn_store_pressed() -> void:
	if not chest_open or selected_id == "":
		return
	var loc := _find_item_location(selected_id)
	if loc.is_empty():
		return
	var zone := String(loc["zone"])
	var idx := int(loc["idx"])
	if zone == "chest":
		return
	var fc := _find_first_empty_slot("chest")
	if fc < 0:
		show_notice("Baú de Suprimentos está cheio!", 1.8, true)
		return
	move_item_between(zone, idx, "chest", fc)


func _refresh_all_views() -> void:
	_refresh_dock_weapon_visual()
	if lbl_pockets_title:
		lbl_pockets_title.text = "BOLSOS (%d/%d) — Upgrades futuros liberam até %d espaços" % [get_used_pockets(), pocket_capacity, MAX_POCKET_CAPACITY]
	if lbl_chest_count:
		lbl_chest_count.text = "%d/%d" % [get_used_chest(), CHEST_CAPACITY]
		lbl_chest_count.visible = chest_open
	if lbl_right_title:
		lbl_right_title.text = "BAÚ DE SUPRIMENTOS" if chest_open else "EQUIPAMENTO EM CAMPO"
	if lbl_modal_title:
		lbl_modal_title.text = "EQUIPAMENTO 3D & BAÚ DE SUPRIMENTOS" if chest_open else "EQUIPAMENTO 3D — MIRIAM"
	if chest_grid_wrap:
		chest_grid_wrap.visible = chest_open
	if field_locked_notice:
		field_locked_notice.visible = not chest_open

	if lbl_drag_guide:
		if not drag_item.is_empty():
			var st := String(drag_item.get("slot_type", "pocket"))
			lbl_drag_guide.text = "ARRASTANDO %s → ENCAIXE EM: %s" % [String(drag_item.get("short", "")).to_upper(), String(SLOT_LABELS.get(st, ""))]
			lbl_drag_guide.add_theme_color_override("font_color", Color("#fde047"))
		else:
			lbl_drag_guide.text = "Gire Miriam 360° e arraste armas/itens para Costas, Cinto ou Bolsos"
			lbl_drag_guide.add_theme_color_override("font_color", Color("#c9a15a"))

	for sc in pocket_slot_ctrls:
		sc.queue_redraw()
	for cc in chest_slot_ctrls:
		cc.queue_redraw()
	if body_overlay:
		if preview_vp and body_overlay.size.x >= 64.0 and body_overlay.size.y >= 64.0:
			var want_sz := Vector2i(
				clampi(int(round(body_overlay.size.x)), 240, 640),
				clampi(int(round(body_overlay.size.y)), 200, 640)
			)
			if abs(preview_vp.size.x - want_sz.x) >= 4 or abs(preview_vp.size.y - want_sz.y) >= 4:
				preview_vp.size = want_sz
		body_overlay.queue_redraw()
	_refresh_inspector()
	_update_panel_drop_highlights()


func _refresh_inspector() -> void:
	if not insp_title:
		return
	var loc := _find_item_location(selected_id)
	var it: Dictionary = drag_item if not drag_item.is_empty() else (loc.get("item", {}) as Dictionary)
	var zone: String = drag_source_zone if not drag_item.is_empty() else String(loc.get("zone", ""))

	if it.is_empty():
		insp_title.text = "Selecione ou arraste um item"
		insp_slot_badge.text = ""
		insp_desc.text = "Clique e arraste armas para as Costas ou Cinto da Miriam 3D, ou organize itens nos Bolsos e Baú."
		if insp_icon_rect:
			insp_icon_rect.texture = null
		btn_primary.disabled = true
		btn_store.disabled = true
		return

	var st := String(it.get("slot_type", "pocket"))
	var cat := String(it.get("category", "gear"))
	insp_title.text = String(it.get("name", ""))
	insp_slot_badge.text = "[%s]" % String(SLOT_LABELS.get(st, "ITEM"))
	insp_desc.text = String(it.get("desc", ""))
	if insp_icon_rect:
		insp_icon_rect.texture = item_icon_textures.get(String(it.get("icon_key", it.get("id", ""))), null)

	if cat == "upgrade":
		btn_primary.text = "INSTALAR UPGRADE (+2 BOLSOS)"
		btn_primary.disabled = (pocket_capacity >= MAX_POCKET_CAPACITY)
	elif zone == "chest" and chest_open:
		if st == "back":
			btn_primary.text = "COLOCAR NAS COSTAS"
		elif st == "belt_pistol":
			btn_primary.text = "COLOCAR NO CINTO DIR."
		elif st == "belt_flashlight":
			btn_primary.text = "COLOCAR NO CINTO ESQ."
		elif st == "belt_knife":
			btn_primary.text = "COLOCAR NA BAINHA"
		else:
			btn_primary.text = "MOVER PARA OS BOLSOS"
		btn_primary.disabled = false
	elif cat == "weapon":
		var active := String(it.get("id", "")) == equipped_weapon_id
		btn_primary.text = "EMPUNHADA ✓" if active else "EMPUNHAR ARMA"
		btn_primary.disabled = active
	elif cat == "heal":
		btn_primary.text = "USAR CURA"
		btn_primary.disabled = (_hp >= _max_hp) or _is_dead
	else:
		btn_primary.text = "EQUIPADO NO CORPO" if zone != "pocket" else "NO BOLSO"
		btn_primary.disabled = true

	btn_store.visible = chest_open
	btn_store.disabled = (not chest_open) or (zone == "chest")


func _refresh_dock_weapon_visual() -> void:
	if not dock_weapon_icon:
		return
	var tex: Texture2D = item_icon_textures.get(equipped_weapon_id, null)
	dock_weapon_icon.texture = tex
	dock_weapon_icon.visible = tex != null


func _fit_case_shell_to_viewport() -> void:
	if not case_shell:
		return
	var vp_sz := get_viewport().get_visible_rect().size if get_viewport() else Vector2(1280, 720)
	var half_w := clampf((vp_sz.x - 40.0) * 0.5, 420.0, 520.0)
	var half_h := clampf((vp_sz.y - 36.0) * 0.5, 290.0, 318.0)
	case_shell.offset_left = -half_w
	case_shell.offset_right = half_w
	case_shell.offset_top = -half_h
	case_shell.offset_bottom = half_h
	case_shell.pivot_offset = Vector2.ZERO
	case_shell.scale = Vector2.ONE


func open_case(with_chest: bool = false) -> void:
	if _is_dead or _is_grabbed:
		return
	if is_open and chest_open == with_chest:
		return
	is_open = true
	chest_open = with_chest
	if _case_tween and _case_tween.is_valid():
		_case_tween.kill()
		_case_tween = null
	if help_panel:
		help_panel.visible = false
	clear_notice()
	if case_backdrop:
		case_backdrop.color = Color(0.02, 0.03, 0.05, 0.86)
		case_backdrop.visible = true
	if portrait_dock:
		portrait_dock.visible = false
	if noise_meter:
		noise_meter.visible = false
	if re4_dock:
		re4_dock.visible = false
	if chest_world_prompt:
		chest_world_prompt.visible = false
	if preview_vp and DisplayServer.get_name() != "headless":
		preview_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if case_shell:
		_fit_case_shell_to_viewport()
		case_shell.modulate.a = 0.0
		_case_tween = case_shell.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		_case_tween.tween_property(case_shell, "modulate:a", 1.0, 0.11)
	_sync_preview_3d_holsters()
	_refresh_all_views()
	play_ui_click.emit(1.04)
	case_toggled.emit(true)


func close_case() -> void:
	if not is_open:
		return
	if _case_tween and _case_tween.is_valid():
		_case_tween.kill()
		_case_tween = null
	cancel_drag()
	is_open = false
	chest_open = false
	_spin_dragging = false
	if preview_vp:
		preview_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if case_shell:
		case_shell.scale = Vector2.ONE
		case_shell.modulate.a = 1.0
	if case_backdrop:
		case_backdrop.visible = false
	if portrait_dock:
		portrait_dock.visible = true
	if re4_dock:
		re4_dock.visible = true
	if noise_meter:
		noise_meter.visible = not _is_dead
	play_ui_click.emit(0.90)
	case_toggled.emit(false)


func toggle_case(with_chest: bool = false) -> void:
	if is_open:
		close_case()
	else:
		open_case(with_chest)


func handle_escape_in_case() -> bool:
	if not is_open:
		return false
	if not drag_item.is_empty():
		cancel_drag()
		return true
	close_case()
	return true


func toggle_help_panel() -> void:
	if help_panel:
		help_panel.visible = not help_panel.visible


func trigger_grapple_tap_feedback() -> void:
	if grapple_prompt:
		grapple_prompt.trigger_tap_pulse()


func clear_notice() -> void:
	_hint_timer = 0.0
	if lbl_hint:
		lbl_hint.text = ""
	if toast_panel:
		toast_panel.visible = false


func reset_visual_feedback() -> void:
	clear_notice()
	_damage_flash_alpha = 0.0
	_portrait_shake_timer = 0.0
	if damage_flash:
		damage_flash.color = Color(0.62, 0.04, 0.06, 0.0)
	if portrait_dock:
		portrait_dock.offset_left = _portrait_base_left
		portrait_dock.offset_right = _portrait_base_left + PORTRAIT_BOX_SIZE
	if grapple_prompt:
		grapple_prompt.visible = false
		grapple_prompt.progress = 0.0
		grapple_prompt.tap_kick = 0.0
	if chest_world_prompt:
		chest_world_prompt.visible = false


func show_notice(msg: String, duration: float = 1.8, force: bool = false) -> void:
	var now := Time.get_ticks_msec()
	if (not force) and (now - _last_notice_msec < 600) and lbl_hint and lbl_hint.text == msg:
		return
	_last_notice_msec = now
	if lbl_hint:
		lbl_hint.text = msg
	if toast_panel:
		toast_panel.visible = msg != ""
	_hint_timer = duration


func trigger_damage_flash(alpha: float) -> void:
	_damage_flash_alpha = maxf(_damage_flash_alpha, alpha)
	if alpha > 0.15:
		_portrait_shake_timer = 0.42


func set_death_banner_visible(vis: bool) -> void:
	if death_banner:
		death_banner.visible = vis


func set_chest_world_prompt(show_it: bool, screen_pos: Vector2) -> void:
	_chest_prompt_visible = show_it
	_chest_prompt_pos = screen_pos
	if chest_world_prompt:
		var vis := show_it and (not is_open) and (not _is_dead) and (not _is_grabbed) and screen_pos.x >= 0.0 and screen_pos.y >= 0.0
		chest_world_prompt.visible = vis
		if vis:
			var vp_sz := get_viewport().get_visible_rect().size if get_viewport() else Vector2(1280, 720)
			chest_world_prompt.position = Vector2(
				clampf(screen_pos.x - 86.0, 14.0, vp_sz.x - 190.0),
				clampf(screen_pos.y - 44.0, 14.0, vp_sz.y - 80.0)
			)


func _update_portrait_widget(delta: float) -> void:
	if not portrait_rect or not portrait_frame:
		return
	_pulse_time += delta
	var eff_hp := 0 if _is_dead else clampi(_hp, 0, 3)
	var ptex: Texture2D = portrait_textures.get(eff_hp, null)
	if ptex and portrait_rect.texture != ptex:
		portrait_rect.texture = ptex
	var col := Color("#465264")
	if eff_hp == 2:
		col = Color("#8f5e2c")
	elif eff_hp == 1:
		var pulse := 0.65 + 0.35 * sin(_pulse_time * 7.0)
		col = Color(0.82 * pulse, 0.16 * pulse, 0.20 * pulse)
	elif eff_hp <= 0:
		col = Color("#5a1c22")
	var sb := portrait_frame.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		sb.border_color = col
	if _portrait_shake_timer > 0.0 and portrait_dock:
		_portrait_shake_timer = maxf(0.0, _portrait_shake_timer - delta)
		var sx := sin(_portrait_shake_timer * 65.0) * 6.0 * (_portrait_shake_timer / 0.42)
		portrait_dock.offset_left = _portrait_base_left + sx
		portrait_dock.offset_right = _portrait_base_left + PORTRAIT_BOX_SIZE + sx
	elif portrait_dock:
		portrait_dock.offset_left = _portrait_base_left
		portrait_dock.offset_right = _portrait_base_left + PORTRAIT_BOX_SIZE


func sync_hud_state(
	delta: float,
	mode_str: String,
	pose_str: String,
	hp_val: int,
	max_hp_val: int,
	dead: bool,
	weapon_id: String,
	weapon_name: String,
	weapon_caliber: String,
	ammo_prefix: String,
	mag_ammo: int,
	mag_max: int,
	focus_val: float,
	aiming: bool,
	z_hp: int,
	z_max_hp: int,
	z_dead: bool,
	z_ragdoll: bool = false,
	grabbed: bool = false,
	grab_prog: float = 0.0,
	grab_screen_pos: Vector2 = Vector2(-1.0, -1.0),
	noise_val: float = 0.0,
	z_ai_state: int = 0
) -> void:
	var changed := (_hp != hp_val) or (_is_dead != dead) or (_mag_ammo != mag_ammo) or (equipped_weapon_id != weapon_id)
	_hp = hp_val
	_max_hp = max_hp_val
	_is_dead = dead
	_noise_level = noise_val
	_zombie_ai_state = z_ai_state
	_weapon_name = weapon_name
	_weapon_caliber = weapon_caliber
	_weapon_ammo_prefix = ammo_prefix
	_mag_ammo = mag_ammo
	_mag_size = mag_max
	_aim_focus = focus_val
	_is_aiming = aiming
	_zombie_hp = z_hp
	_zombie_max_hp = z_max_hp
	_zombie_dead = z_dead
	_zombie_ragdoll = z_ragdoll
	_is_grabbed = grabbed
	_grab_progress = grab_prog
	_mode_label = mode_str
	_pose_label = pose_str

	if equipped_weapon_id != weapon_id:
		set_equipped_weapon_visual(weapon_id)
	elif changed:
		_refresh_dock_weapon_visual()
		if is_open:
			_refresh_inspector()

	_update_portrait_widget(delta)

	if noise_meter:
		noise_meter.visible = (not _is_dead) and (not is_open)
		noise_meter.level = _noise_level
		noise_meter.alert_state = _zombie_ai_state
		noise_meter.t_phase += maxf(delta, 0.016)
		noise_meter.queue_redraw()

	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0 and toast_panel:
			toast_panel.visible = false

	if damage_flash:
		var base_blood := 0.16 if _is_dead else (0.09 if _hp == 1 else (0.035 if _hp == 2 else 0.0))
		_damage_flash_alpha = move_toward(_damage_flash_alpha, base_blood, 1.4 * delta)
		damage_flash.color = Color(0.62, 0.04, 0.06, _damage_flash_alpha)

	if lbl_help_mode:
		lbl_help_mode.text = "LIMIAR 2 • %s (%s) [H: ocultar]" % [_mode_label, _pose_label]

	if lbl_ammo_big:
		if weapon_id == "combat_knife":
			lbl_ammo_big.text = "∞"
			lbl_ammo_big.add_theme_color_override("font_color", Color("#cbd5e1"))
		else:
			lbl_ammo_big.text = "--" if weapon_id == "" else ("%02d" % _mag_ammo)
			lbl_ammo_big.add_theme_color_override("font_color", Color("#f87171") if _mag_ammo == 0 else Color("#f1f5f9"))
	if lbl_ammo_reserve:
		if weapon_id == "combat_knife":
			lbl_ammo_reserve.text = "LÂMINA"
		else:
			lbl_ammo_reserve.text = "" if weapon_id == "" else ("/ %d" % get_reserve_ammo(_weapon_ammo_prefix))

	if focus_bar_wrap and focus_bar_fill:
		var show_focus := _is_aiming and (not _is_dead) and (not _is_grabbed)
		focus_bar_wrap.visible = show_focus
		if show_focus:
			var track_w := maxf(focus_bar_wrap.size.x, 188.0)
			focus_bar_fill.size = Vector2(clampf(_aim_focus, 0.0, 1.0) * track_w, 3.0)
			if _aim_focus >= 0.90:
				focus_bar_fill.color = Color("#dc2626")
			else:
				focus_bar_fill.color = Color("#c8b698").lerp(Color("#d99a4e"), _aim_focus)

	if grapple_prompt:
		var show_grab := _is_grabbed and (not _is_dead) and (not is_open)
		grapple_prompt.visible = show_grab
		if show_grab:
			grapple_prompt.progress = _grab_progress
			grapple_prompt.pulse_t += maxf(delta, 0.016)
			grapple_prompt.tap_kick = move_toward(grapple_prompt.tap_kick, 0.0, 5.0 * maxf(delta, 0.016))
			var vp_sz := get_viewport().get_visible_rect().size if get_viewport() else Vector2(1280, 720)
			var pos_xy := Vector2(vp_sz.x * 0.56, vp_sz.y * 0.42)
			if grab_screen_pos.x >= 0.0 and grab_screen_pos.y >= 0.0:
				pos_xy = Vector2(
					clampf(grab_screen_pos.x + 112.0, 118.0, vp_sz.x - 130.0),
					clampf(grab_screen_pos.y - 54.0, 48.0, vp_sz.y - 160.0)
				)
			grapple_prompt.position = pos_xy
			grapple_prompt.queue_redraw()


func run_inventory_self_check() -> Dictionary:
	reset_case_defaults()
	chest_open = true
	# 1. Consumo de municao dos bolsos
	var a9 := consume_reserve_ammo("ammo_9mm", 4) == 4
	var a12 := consume_reserve_ammo("ammo_shotgun", 2) == 2
	var ammo_ok := a9 and a12

	# 2. Arrastar Rifle M4 do Bau -> Costas (troca automatica com a Escopeta!)
	var swapped_back := move_item_between("chest", 0, "back", -1) and (get_back_weapon_id() == "rifle") and (String(chest_slots[0].get("id", "")) == "shotgun")
	# 3. Bloqueio de encaixe invalido (tentar colocar Escopeta do Bau no Cinto Arma Curta deve recusar!)
	var blocks_wrong_slot := not move_item_between("chest", 0, "belt_pistol", -1)
	# 4. Upgrade de espaco: instalar Pochete Tatica expande bolsos de 6 -> 8!
	var upgrade_ok := use_item_by_id("pouch_upgrade") and (pocket_capacity == 8)
	# 5. Girar Miriam 3D para as Costas (PI) e conferir SubViewport 3D + 4 marcadores (incluindo Bainha da Faca!)
	spin_miriam_to(PI)
	var sheath_move_ok := (get_belt_knife_id() == "combat_knife") and move_item_between("belt_knife", -1, "chest", 15) and (get_belt_knife_id() == "") and move_item_between("chest", 15, "belt_knife", -1) and (get_belt_knife_id() == "combat_knife")
	var has_3d_preview := (preview_vp != null) and (turntable_root != null) and (marker_back != null) and (marker_belt_pistol != null) and (marker_belt_fl != null) and (marker_belt_knife != null)

	var portraits_ok := portrait_textures.size() == 4
	var icons_ok := item_icon_textures.size() == 11
	var hud_clean_ok := (portrait_dock != null) and (grapple_prompt != null) and (help_panel != null) and (not help_panel.visible)

	chest_open = false
	reset_case_defaults()
	return {
		"grid_size": "RPG-3D(6->10)+Chest(6x4)",
		"pocket_capacity": pocket_capacity,
		"chest_capacity": CHEST_CAPACITY,
		"portraits_loaded": portrait_textures.size(),
		"icons_loaded": item_icon_textures.size(),
		"ammo_consume_ok": ammo_ok,
		"swap_back_weapon_ok": swapped_back,
		"blocks_wrong_slot_ok": blocks_wrong_slot,
		"upgrade_pockets_ok": upgrade_ok,
		"knife_sheath_slot_ok": sheath_move_ok,
		"miriam_3d_turntable_ok": has_3d_preview,
		"hud_clean_ok": hud_clean_ok,
		"all_ok": ammo_ok and swapped_back and blocks_wrong_slot and upgrade_ok and sheath_move_ok and has_3d_preview and portraits_ok and icons_ok and hud_clean_ok,
	}
