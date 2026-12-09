extends CanvasLayer
class_name AttacheHUD

signal case_toggled(is_open: bool)
signal item_used(item_id: String, heal_amount: int)
signal weapon_equipped(weapon_id: String)
signal play_ui_click(pitch: float)

const GRID_COLS: int = 8
const GRID_ROWS: int = 5
const CELL_PX: int = 54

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

var is_open: bool = false
var items: Array[Dictionary] = []
var selected_id: String = "glock"
var equipped_weapon_id: String = "glock"
var _held_item: Dictionary = {}
var _held_orig_x: int = 0
var _held_orig_y: int = 0
var _held_orig_rot: bool = false
var _hover_cell: Vector2i = Vector2i(0, 0)

# Texturas carregadas (4 retratos de vida + 11 icones ilustrados da maleta)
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

# Nos principais de UI (HUD Ultra-Clean Minimalista — Previews 1, 2 e 5)
var root_ctrl: Control
var damage_flash: ColorRect
var toast_panel: PanelContainer
var lbl_hint: Label
var help_panel: PanelContainer
var lbl_help_mode: Label
var death_banner: PanelContainer
var grapple_prompt: GrapplePromptRing

# Canto Inferior Esquerdo — SOMENTE O ROSTO DA MIRIAM (zero texto, zero barra!)
var portrait_dock: PanelContainer
var portrait_frame: PanelContainer
var portrait_rect: TextureRect
var _portrait_base_left: float = 18.0
const PORTRAIT_BOX_SIZE: float = 84.0
var noise_meter: NoiseWaveMeter
var _noise_level: float = 0.0
var _zombie_ai_state: int = 0

# Canto Inferior Direito — Capsula Minimalista (mini icone + municao + [TAB] + linha foco)
var re4_dock: PanelContainer
var dock_weapon_icon: TextureRect
var lbl_ammo_big: Label
var lbl_ammo_reserve: Label
var focus_bar_wrap: Control
var focus_bar_fill: ColorRect
var btn_open_case: Button

# Modal da Maleta Tatica RE4 (8x5)
var case_backdrop: ColorRect
var case_shell: PanelContainer
var grid_canvas: AttacheGridCanvas
var lbl_case_capacity: Label
var insp_icon_rect: TextureRect
var insp_title: Label
var insp_meta: Label
var insp_desc: Label
var insp_status: Label
var btn_use: Button
var btn_move: Button
var btn_rotate: Button
var btn_discard: Button


class NoiseWaveMeter extends Control:
	var level: float = 0.0
	var alert_state: int = 0  # 0=patrol, 1=investigate(heard!), 2=chase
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

		# Disco escuro translúcido de leitura diegética
		draw_circle(center, base_r + 6.0, Color(0.03, 0.04, 0.06, 0.72))

		# Trilha do anel base
		draw_arc(center, base_r, 0.0, TAU, 40, Color(0.28, 0.34, 0.42, 0.65), 4.5, true)

		# Arco de progresso de empurrao ([E] AFASTAR)
		var p := clampf(progress, 0.0, 1.0)
		if p > 0.005:
			var arc_col := Color("#d99a4e").lerp(Color("#ef4444"), p)
			if tap_kick > 0.2:
				arc_col = arc_col.lightened(0.32 * tap_kick)
			draw_arc(center, base_r, -PI * 0.5, -PI * 0.5 + TAU * p, 40, arc_col, 5.2, true)
			draw_arc(center, base_r, -PI * 0.5, -PI * 0.5 + TAU * p, 40, Color(arc_col.r, arc_col.g, arc_col.b, 0.28), 9.0, true)

		# Keycap central [E] com pulso de urgencia
		var k_half := 15.5 + tap_kick * 2.0
		var krect := Rect2(center.x - k_half, center.y - k_half, k_half * 2.0, k_half * 2.0)
		var k_bg := Color("#161d28").lerp(Color("#3b1518"), 0.35 + 0.35 * sin(pulse_t * 10.0))
		var k_border := Color("#e8d5b5") if tap_kick > 0.15 else Color("#d99a4e")
		draw_rect(krect, k_bg, true)
		draw_rect(krect, k_border, false, 2.0)

		var fnt := ThemeDB.fallback_font
		if fnt:
			draw_string(fnt, Vector2(center.x - 12.0, center.y + 7.0), "E", HORIZONTAL_ALIGNMENT_CENTER, 24, 20, Color("#f8fafc"))
			# Micro-rotulo AFASTAR abaixo do anel com sombra discreta
			var lbl_y := center.y + base_r + 22.0
			draw_string(fnt, Vector2(1.0, lbl_y + 1.0), "AFASTAR", HORIZONTAL_ALIGNMENT_CENTER, int(size.x), 11, Color(0.0, 0.0, 0.0, 0.85))
			draw_string(fnt, Vector2(0.0, lbl_y), "AFASTAR", HORIZONTAL_ALIGNMENT_CENTER, int(size.x), 11, Color("#e8d5b5"))


class AttacheGridCanvas extends Control:
	var hud_owner: AttacheHUD

	func _init() -> void:
		custom_minimum_size = Vector2(GRID_COLS * CELL_PX, GRID_ROWS * CELL_PX)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if not hud_owner or not hud_owner.is_open:
			return
		if event is InputEventMouseMotion:
			hud_owner._on_grid_mouse_move(event.position)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				hud_owner._on_grid_left_click(event.position)
				accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				hud_owner._on_grid_right_click(event.position)
				accept_event()

	func _draw() -> void:
		if not hud_owner:
			return
		var total_rect := Rect2(Vector2.ZERO, size)
		draw_rect(total_rect, Color("#090e15"), true)

		# Grade 8x5 estilo maleta de espuma tatica RE4
		for gy in range(GRID_ROWS):
			for gx in range(GRID_COLS):
				var cr := Rect2(gx * CELL_PX + 2, gy * CELL_PX + 2, CELL_PX - 4, CELL_PX - 4)
				draw_rect(cr, Color("#0f1722"), true)
				draw_rect(cr, Color("#1f2e42"), false, 1.0)

		for it in hud_owner.items:
			if hud_owner._is_holding_item(it):
				continue
			var is_sel := String(it["id"]) == hud_owner.selected_id
			_draw_item_card(it, int(it["x"]), int(it["y"]), bool(it["rotated"]), is_sel, false, true)

		if not hud_owner._held_item.is_empty():
			var hx := hud_owner._hover_cell.x
			var hy := hud_owner._hover_cell.y
			var rot := bool(hud_owner._held_item["rotated"])
			var fits := hud_owner.can_place(hud_owner._held_item, hx, hy, rot, String(hud_owner._held_item["id"]))
			_draw_item_card(hud_owner._held_item, hx, hy, rot, true, true, fits)

	func _draw_item_card(it: Dictionary, gx: int, gy: int, rotated: bool, selected: bool, is_ghost: bool, valid_fit: bool) -> void:
		var dims := hud_owner.get_item_dims(it, rotated)
		var rect := Rect2(gx * CELL_PX + 3, gy * CELL_PX + 3, dims.x * CELL_PX - 6, dims.y * CELL_PX - 6)
		var cat := String(it.get("category", "gear"))

		var bg := Color("#172230")
		var accent := Color("#60a5fa")
		if cat == "weapon":
			bg = Color("#1b2433")
			accent = Color("#94a3b8")
		elif cat == "ammo":
			bg = Color("#24291b")
			accent = Color("#d8a84a")
		elif cat == "heal":
			bg = Color("#122a22")
			accent = Color("#34d399")
		elif cat == "key":
			bg = Color("#2c2315")
			accent = Color("#f5c249")

		var is_eq := bool(it.get("equipped", false))
		if is_ghost:
			bg = Color(0.12, 0.45, 0.28, 0.76) if valid_fit else Color(0.58, 0.12, 0.14, 0.80)
			accent = Color("#4ade80") if valid_fit else Color("#f87171")
		elif is_eq and cat == "weapon":
			bg = Color("#222b38")
			accent = Color("#f5c249")
		elif selected:
			bg = bg.lightened(0.14)

		draw_rect(rect, bg, true)
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 3), Color(accent.r, accent.g, accent.b, 0.85), true)
		var border_col := Color("#fde047") if (selected and not is_ghost) else accent
		draw_rect(rect, border_col, false, 2.4 if selected else 1.3)

		# Icone PNG ilustrado real com suporte total a rotacao 90 deg!
		var icon_key := String(it.get("icon_key", it.get("id", "")))
		var tex: Texture2D = hud_owner.item_icon_textures.get(icon_key, null)
		if tex:
			var pad_x := 4.0 if dims.y == 1 else 6.0
			var pad_top := 11.0 if dims.y == 1 else 14.0
			var pad_bot := 4.0 if dims.y == 1 else 12.0
			var inner_w := maxf(16.0, rect.size.x - pad_x * 2.0)
			var inner_h := maxf(16.0, rect.size.y - pad_top - pad_bot)
			var center := Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + pad_top + inner_h * 0.5)
			var ts := tex.get_size()
			var avail_w := inner_h if rotated else inner_w
			var avail_h := inner_w if rotated else inner_h
			var sc := minf(avail_w / maxf(ts.x, 1.0), avail_h / maxf(ts.y, 1.0))
			var dw := ts.x * sc
			var dh := ts.y * sc
			var tint := Color(1.0, 1.0, 1.0, 0.90 if is_ghost else 1.0)
			if rotated:
				draw_set_transform(center, PI * 0.5, Vector2.ONE)
				draw_texture_rect(tex, Rect2(-dw * 0.5, -dh * 0.5, dw, dh), false, tint)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_texture_rect(tex, Rect2(center.x - dw * 0.5, center.y - dh * 0.5, dw, dh), false, tint)

		var fnt := ThemeDB.fallback_font
		if fnt:
			var short_name := String(it.get("short", it.get("name", "")))
			draw_string(fnt, Vector2(rect.position.x + 5, rect.position.y + 13), short_name, HORIZONTAL_ALIGNMENT_LEFT, int(rect.size.x - 8), 10, Color(0.92, 0.95, 0.99))
			if is_eq:
				draw_string(fnt, Vector2(rect.position.x + 5, rect.end.y - 4), "EQ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fde047"))
			var qty := int(it.get("qty", 0))
			if qty > 0:
				draw_string(fnt, Vector2(rect.end.x - 26, rect.end.y - 4), "%d" % qty, HORIZONTAL_ALIGNMENT_RIGHT, 22, 12, Color("#fde68a"))
			elif cat == "weapon" and is_eq:
				var mtxt := "%d/%d" % [hud_owner._mag_ammo, hud_owner._mag_size]
				draw_string(fnt, Vector2(rect.end.x - 40, rect.end.y - 4), mtxt, HORIZONTAL_ALIGNMENT_RIGHT, 36, 10, Color("#e2e8f0"))


func _ready() -> void:
	layer = 20
	_load_ui_textures()
	reset_case_defaults()
	_build_ui()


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


func reset_case_defaults() -> void:
	_held_item = {}
	equipped_weapon_id = "glock"
	selected_id = "glock"
	items = [
		{
			"id": "glock",
			"icon_key": "glock",
			"name": "Pistola Glock 19",
			"short": "Glock 19",
			"desc": "Arma padrão 9mm (pente 12). Foco rápido e estável em movimento; perfeita para tiros precisos.",
			"category": "weapon",
			"w": 2, "h": 2, "x": 0, "y": 0, "rotated": false,
			"equipped": true, "qty": 0, "can_discard": false,
		},
		{
			"id": "rifle",
			"icon_key": "rifle",
			"name": "Rifle M4 5.56",
			"short": "Rifle M4",
			"desc": "Carabina tática 5.56mm (pente 20). Alta cadência, dano 2× (crítico 3×) e excelente alcance.",
			"category": "weapon",
			"w": 4, "h": 2, "x": 2, "y": 0, "rotated": false,
			"equipped": false, "qty": 0, "can_discard": false,
		},
		{
			"id": "ammo_9mm",
			"icon_key": "ammo_9mm",
			"name": "Munição 9mm (Glock)",
			"short": "9mm",
			"desc": "Cartuchos 9mm Parabellum usados automaticamente ao recarregar a Glock 19 [R].",
			"category": "ammo",
			"w": 2, "h": 1, "x": 6, "y": 0, "rotated": false,
			"equipped": false, "qty": 24, "can_discard": true,
		},
		{
			"id": "ammo_rifle",
			"icon_key": "ammo_rifle",
			"name": "Munição 5.56 (Rifle)",
			"short": "5.56mm",
			"desc": "Cartuchos militares 5.56×45mm usados automaticamente ao recarregar o Rifle M4 [R].",
			"category": "ammo",
			"w": 2, "h": 1, "x": 6, "y": 1, "rotated": false,
			"equipped": false, "qty": 40, "can_discard": true,
		},
		{
			"id": "shotgun",
			"icon_key": "shotgun",
			"name": "Escopeta Cano Duplo",
			"short": "Escopeta 12ga",
			"desc": "Escopeta clássica cano duplo (2 cartuchos). Dispara 5 balins simultâneos e arremessa zumbis em ragdoll!",
			"category": "weapon",
			"w": 4, "h": 1, "x": 0, "y": 2, "rotated": false,
			"equipped": false, "qty": 0, "can_discard": false,
		},
		{
			"id": "ammo_shotgun",
			"icon_key": "ammo_shotgun",
			"name": "Cartuchos 12ga",
			"short": "12ga",
			"desc": "Cartuchos de escopeta calibre 12 usados automaticamente ao recarregar a Escopeta [R].",
			"category": "ammo",
			"w": 2, "h": 1, "x": 4, "y": 2, "rotated": false,
			"equipped": false, "qty": 12, "can_discard": true,
		},
		{
			"id": "first_aid_spray",
			"icon_key": "first_aid_spray",
			"name": "Spray Primeiros Socorros",
			"short": "Spray",
			"desc": "Restaura 100% da saúde de Miriam (3/3 SAUDÁVEL), limpando ferimentos graves.",
			"category": "heal",
			"heal": 3,
			"w": 1, "h": 2, "x": 6, "y": 2, "rotated": false,
			"equipped": false, "qty": 1, "can_discard": true,
		},
		{
			"id": "combat_knife",
			"icon_key": "combat_knife",
			"name": "Faca de Combate",
			"short": "Faca",
			"desc": "Lâmina tática de reserva contra emergências sem munição.",
			"category": "gear",
			"w": 1, "h": 2, "x": 7, "y": 2, "rotated": false,
			"equipped": false, "qty": 0, "can_discard": false,
		},
		{
			"id": "flashlight",
			"icon_key": "flashlight",
			"name": "Lanterna Tática LED",
			"short": "Lanterna",
			"desc": "Apoio na mão esquerda em postura Harries. Pressione [F] para alternar.",
			"category": "gear",
			"w": 2, "h": 1, "x": 0, "y": 3, "rotated": false,
			"equipped": true, "qty": 0, "can_discard": false,
		},
		{
			"id": "green_herb",
			"icon_key": "green_herb",
			"name": "Erva Verde Medicinal",
			"short": "Erva",
			"desc": "Restaura +1 nível de saúde de Miriam (trata uma mordida leve).",
			"category": "heal",
			"heal": 1,
			"w": 1, "h": 1, "x": 2, "y": 3, "rotated": false,
			"equipped": false, "qty": 1, "can_discard": true,
		},
		{
			"id": "warehouse_key",
			"icon_key": "warehouse_key",
			"name": "Chave do Setor B",
			"short": "Chave",
			"desc": "Chave pesada de latão da porta metálica industrial do depósito.",
			"category": "key",
			"w": 1, "h": 1, "x": 3, "y": 3, "rotated": false,
			"equipped": false, "qty": 0, "can_discard": false,
		},
	]
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()


func set_equipped_weapon_visual(weapon_id: String) -> void:
	equipped_weapon_id = weapon_id
	for it in items:
		if String(it.get("category", "")) == "weapon":
			it["equipped"] = (String(it["id"]) == weapon_id)
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()
	_refresh_dock_weapon_visual()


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
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	return sb


func _style_button(btn: Button, bg: Color, hover_bg: Color, border: Color, font_col: Color = Color("#e2e8f0")) -> void:
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 4, 1, 8, 5))
	btn.add_theme_stylebox_override("hover", _make_panel_style(hover_bg, border.lightened(0.25), 4, 1, 8, 5))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.20), border, 4, 1, 8, 5))
	btn.add_theme_stylebox_override("disabled", _make_panel_style(Color("#111722"), Color("#243040"), 4, 1, 8, 5))
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_color_override("font_disabled_color", Color("#475569"))


func _build_ui() -> void:
	root_ctrl = Control.new()
	root_ctrl.name = "AttacheHUDRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# 1. Flash de sangue nas bordas quando Miriam leva mordida
	damage_flash = ColorRect.new()
	damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_flash.color = Color(0.62, 0.04, 0.06, 0.0)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(damage_flash)

	# 2. Toast efemero discreto no topo-centro (100% invisivel quando ocioso — HUD limpa!)
	toast_panel = PanelContainer.new()
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.anchor_left = 0.5
	toast_panel.anchor_right = 0.5
	toast_panel.anchor_top = 0.0
	toast_panel.anchor_bottom = 0.0
	toast_panel.offset_left = -220
	toast_panel.offset_right = 220
	toast_panel.offset_top = 14
	toast_panel.offset_bottom = 42
	toast_panel.visible = false
	toast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.05, 0.08, 0.78), Color("#3c4b5e"), 4, 1, 12, 5))
	root_ctrl.add_child(toast_panel)

	lbl_hint = Label.new()
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hint.add_theme_font_size_override("font_size", 11)
	lbl_hint.add_theme_color_override("font_color", Color("#e8d5b5"))
	lbl_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_child(lbl_hint)

	# 2b. Painel opcional de atalhos (comeca OCULTO — jogador alterna com [H] quando quiser!)
	help_panel = PanelContainer.new()
	help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_panel.anchor_left = 0.0
	help_panel.anchor_right = 0.0
	help_panel.anchor_top = 0.0
	help_panel.anchor_bottom = 0.0
	help_panel.offset_left = 18
	help_panel.offset_top = 18
	help_panel.visible = false
	help_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.06, 0.09, 0.86), Color("#384c66"), 5, 1, 12, 8))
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
	hbody.text = "WASD: Andar | Shift: Correr | Ctrl/C: Agachar | 1/2/3: Glock/Rifle/12ga\nDir./Q: Focar Cone | Esq.: Atirar | R: Recarregar | E/Espaço: Afastar Zumbi\nTAB: Maleta RE4 | F: Lanterna | B: Testar Agarrão | T: Reiniciar | F1-F3: Res."
	hbody.add_theme_font_size_override("font_size", 10)
	hbody.add_theme_color_override("font_color", Color("#cbd5e1"))
	hbody.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hvb.add_child(hbody)

	# 3. CANTO INFERIOR ESQUERDO — SOMENTE O ROSTO DA MIRIAM (ZERO texto, ZERO barras!)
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

	# Micro-medidor acustico minimalista (5 barras silenciosas ao lado do retrato — sem texto!)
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

	# 4. CANTO INFERIOR DIREITO — CAPSULA MINIMALISTA (Icone + Municao + [TAB] + Linha Foco sob demanda!)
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
	btn_open_case.pressed.connect(func(): toggle_case())
	dock_row.add_child(btn_open_case)

	# Linha ultrafina de foco (3px) — aparece SOMENTE enquanto mira (Preview 2)!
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

	# 5. PROMPT DIEGETICO DE AGARRAO ([E] AFASTAR — Preview 5)
	grapple_prompt = GrapplePromptRing.new()
	grapple_prompt.name = "GrapplePromptRing"
	root_ctrl.add_child(grapple_prompt)

	# 6. Banner de Morte no topo (mantem centro 100% livre para assistir o zumbi devorando o corpo!)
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

	# 7. MODAL DA MALETA TATICA 8x5 ESTILO RESIDENT EVIL 4 (bloqueia cliques do jogo enquanto aberta!)
	case_backdrop = ColorRect.new()
	case_backdrop.name = "AttacheBackdrop"
	case_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	case_backdrop.color = Color(0.02, 0.03, 0.06, 0.72)
	case_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	case_backdrop.visible = false
	root_ctrl.add_child(case_backdrop)

	case_shell = PanelContainer.new()
	case_shell.name = "AttacheCaseShell"
	case_shell.anchor_left = 0.5
	case_shell.anchor_right = 0.5
	case_shell.anchor_top = 0.5
	case_shell.anchor_bottom = 0.5
	case_shell.offset_left = -384
	case_shell.offset_right = 384
	case_shell.offset_top = -222
	case_shell.offset_bottom = 222
	case_shell.add_theme_stylebox_override("panel", _make_panel_style(Color("#121924"), Color("#8ba2bd"), 10, 2, 16, 14))
	case_backdrop.add_child(case_shell)

	var shell_vb := VBoxContainer.new()
	shell_vb.add_theme_constant_override("separation", 10)
	case_shell.add_child(shell_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	shell_vb.add_child(hdr)

	var case_title := Label.new()
	case_title.text = "▪ MALETA TÁTICA 8×5 — MIRIAM (ESTILO RE4)"
	case_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	case_title.add_theme_font_size_override("font_size", 14)
	case_title.add_theme_color_override("font_color", Color("#f5c85c"))
	hdr.add_child(case_title)

	lbl_case_capacity = Label.new()
	lbl_case_capacity.text = "ESPAÇO: 30/40"
	lbl_case_capacity.add_theme_font_size_override("font_size", 12)
	lbl_case_capacity.add_theme_color_override("font_color", Color("#93c5fd"))
	hdr.add_child(lbl_case_capacity)

	var btn_close := Button.new()
	btn_close.text = "✕ FECHAR [TAB]"
	btn_close.focus_mode = Control.FOCUS_NONE
	btn_close.add_theme_font_size_override("font_size", 11)
	_style_button(btn_close, Color("#1f2937"), Color("#374151"), Color("#64748b"), Color("#f8fafc"))
	btn_close.pressed.connect(func(): close_case())
	hdr.add_child(btn_close)

	var body_hb := HBoxContainer.new()
	body_hb.add_theme_constant_override("separation", 14)
	shell_vb.add_child(body_hb)

	var grid_frame := PanelContainer.new()
	grid_frame.add_theme_stylebox_override("panel", _make_panel_style(Color("#070b11"), Color("#b49346"), 6, 2, 6, 6))
	body_hb.add_child(grid_frame)

	grid_canvas = AttacheGridCanvas.new()
	grid_canvas.hud_owner = self
	grid_frame.add_child(grid_canvas)

	# Painel Inspetor Direito com icone ampliado + Equipar/Usar + Mover/Girar/Descartar
	var insp_panel := PanelContainer.new()
	insp_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#0c131d"), Color("#2c3e55"), 6, 1, 12, 10))
	body_hb.add_child(insp_panel)

	var insp_vb := VBoxContainer.new()
	insp_vb.add_theme_constant_override("separation", 6)
	insp_panel.add_child(insp_vb)

	var prev_box := PanelContainer.new()
	prev_box.custom_minimum_size = Vector2(0, 62)
	prev_box.add_theme_stylebox_override("panel", _make_panel_style(Color("#080d14"), Color("#243347"), 5, 1, 6, 4))
	insp_vb.add_child(prev_box)

	insp_icon_rect = TextureRect.new()
	insp_icon_rect.custom_minimum_size = Vector2(180, 52)
	insp_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	insp_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	prev_box.add_child(insp_icon_rect)

	insp_title = Label.new()
	insp_title.text = "Pistola Glock 19"
	insp_title.add_theme_font_size_override("font_size", 14)
	insp_title.add_theme_color_override("font_color", Color("#f8fafc"))
	insp_vb.add_child(insp_title)

	insp_meta = Label.new()
	insp_meta.text = "2×2 (4 espaços) • ARMA"
	insp_meta.add_theme_font_size_override("font_size", 11)
	insp_meta.add_theme_color_override("font_color", Color("#d8a84a"))
	insp_vb.add_child(insp_meta)

	insp_desc = Label.new()
	insp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	insp_desc.custom_minimum_size = Vector2(210, 54)
	insp_desc.add_theme_font_size_override("font_size", 11)
	insp_desc.add_theme_color_override("font_color", Color("#cbd5e1"))
	insp_vb.add_child(insp_desc)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_vb.add_child(spacer)

	btn_use = Button.new()
	btn_use.text = "USAR / EQUIPAR"
	btn_use.focus_mode = Control.FOCUS_NONE
	btn_use.add_theme_font_size_override("font_size", 12)
	_style_button(btn_use, Color("#143529"), Color("#1d513e"), Color("#34d399"), Color("#ecfdf5"))
	btn_use.pressed.connect(_on_btn_use_pressed)
	insp_vb.add_child(btn_use)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	insp_vb.add_child(act_row)

	btn_move = Button.new()
	btn_move.text = "MOVER"
	btn_move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_move.focus_mode = Control.FOCUS_NONE
	btn_move.add_theme_font_size_override("font_size", 11)
	_style_button(btn_move, Color("#17253a"), Color("#243957"), Color("#60a5fa"), Color("#eff6ff"))
	btn_move.pressed.connect(_on_btn_move_pressed)
	act_row.add_child(btn_move)

	btn_rotate = Button.new()
	btn_rotate.text = "GIRAR [R]"
	btn_rotate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rotate.focus_mode = Control.FOCUS_NONE
	btn_rotate.add_theme_font_size_override("font_size", 11)
	_style_button(btn_rotate, Color("#242014"), Color("#3b331d"), Color("#d8a84a"), Color("#fef3c7"))
	btn_rotate.pressed.connect(func(): rotate_active_item())
	act_row.add_child(btn_rotate)

	btn_discard = Button.new()
	btn_discard.text = "DESCARTAR"
	btn_discard.focus_mode = Control.FOCUS_NONE
	btn_discard.add_theme_font_size_override("font_size", 11)
	_style_button(btn_discard, Color("#2c1418"), Color("#481d24"), Color("#f87171"), Color("#fee2e2"))
	btn_discard.pressed.connect(_on_btn_discard_pressed)
	insp_vb.add_child(btn_discard)

	insp_status = Label.new()
	insp_status.text = "9mm: 24 • 5.56: 40 • 12ga: 12"
	insp_status.add_theme_font_size_override("font_size", 10)
	insp_status.add_theme_color_override("font_color", Color("#93c5fd"))
	insp_vb.add_child(insp_status)

	var tip := Label.new()
	tip.text = "Clique esq.: pegar/encaixar • Clique dir. em arma: equipar (ou cura: usar) • [R]: girar 90° • [ESC]: cancelar/fechar"
	tip.add_theme_font_size_override("font_size", 11)
	tip.add_theme_color_override("font_color", Color("#94a3b8"))
	shell_vb.add_child(tip)

	_refresh_inspector()
	_refresh_dock_weapon_visual()


func get_item_dims(it: Dictionary, rotated: bool) -> Vector2i:
	var w := int(it.get("w", 1))
	var h := int(it.get("h", 1))
	return Vector2i(h, w) if rotated else Vector2i(w, h)


func get_item_by_id(id: String) -> Dictionary:
	for it in items:
		if String(it.get("id", "")) == id:
			return it
	return {}


func _is_holding_item(it: Dictionary) -> bool:
	return (not _held_item.is_empty()) and String(_held_item.get("id", "")) == String(it.get("id", ""))


func can_place(it: Dictionary, gx: int, gy: int, rotated: bool, ignore_id: String = "") -> bool:
	var dims := get_item_dims(it, rotated)
	if gx < 0 or gy < 0 or gx + dims.x > GRID_COLS or gy + dims.y > GRID_ROWS:
		return false
	for other in items:
		var oid := String(other.get("id", ""))
		if oid == ignore_id:
			continue
		var odims := get_item_dims(other, bool(other.get("rotated", false)))
		var ox := int(other.get("x", 0))
		var oy := int(other.get("y", 0))
		if gx < ox + odims.x and gx + dims.x > ox and gy < oy + odims.y and gy + dims.y > oy:
			return false
	return true


func get_used_cells() -> int:
	var total := 0
	for it in items:
		total += int(it.get("w", 1)) * int(it.get("h", 1))
	return total


func get_reserve_ammo(ammo_prefix: String = "ammo_9mm") -> int:
	var total := 0
	for it in items:
		if String(it.get("category", "")) == "ammo" and String(it.get("id", "")).begins_with(ammo_prefix):
			total += int(it.get("qty", 0))
	return total


func get_total_reserve_ammo() -> int:
	return get_reserve_ammo(_weapon_ammo_prefix)


func consume_reserve_ammo(ammo_prefix: String, needed: int) -> int:
	var taken := 0
	var to_remove: Array[int] = []
	for i in range(items.size()):
		if taken >= needed:
			break
		var it := items[i]
		if String(it.get("category", "")) != "ammo":
			continue
		if not String(it.get("id", "")).begins_with(ammo_prefix):
			continue
		var q := int(it.get("qty", 0))
		if q <= 0:
			continue
		var take_here := mini(needed - taken, q)
		it["qty"] = q - take_here
		taken += take_here
		if int(it["qty"]) <= 0:
			to_remove.append(i)
	for j in range(to_remove.size() - 1, -1, -1):
		var rm_idx := to_remove[j]
		var rm_id := String(items[rm_idx]["id"])
		items.remove_at(rm_idx)
		if selected_id == rm_id:
			selected_id = equipped_weapon_id
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()
	return taken


func equip_weapon_from_ui(weapon_id: String) -> bool:
	var it := get_item_by_id(weapon_id)
	if it.is_empty() or String(it.get("category", "")) != "weapon":
		return false
	set_equipped_weapon_visual(weapon_id)
	play_ui_click.emit(1.16)
	weapon_equipped.emit(weapon_id)
	return true


func pick_up_item(it: Dictionary) -> void:
	if it.is_empty():
		return
	_held_item = it
	_held_orig_x = int(it["x"])
	_held_orig_y = int(it["y"])
	_held_orig_rot = bool(it["rotated"])
	_hover_cell = Vector2i(_held_orig_x, _held_orig_y)
	selected_id = String(it["id"])
	play_ui_click.emit(1.08)
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()


func cancel_held_item() -> void:
	if _held_item.is_empty():
		return
	# ERR-009: sempre restaura x, y e rotated originais antes de soltar!
	_held_item["x"] = _held_orig_x
	_held_item["y"] = _held_orig_y
	_held_item["rotated"] = _held_orig_rot
	_held_item = {}
	play_ui_click.emit(0.86)
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()


func rotate_active_item() -> bool:
	if not _held_item.is_empty():
		_held_item["rotated"] = not bool(_held_item["rotated"])
		play_ui_click.emit(1.18)
		if grid_canvas:
			grid_canvas.queue_redraw()
		_refresh_inspector()
		return true

	var it := get_item_by_id(selected_id)
	if it.is_empty():
		return false
	var new_rot := not bool(it["rotated"])
	var ox := int(it["x"])
	var oy := int(it["y"])
	# ERR-007: ignora o proprio item e compensa bordas automaticamente
	for off in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(-3, 0), Vector2i(0, -3)]:
		var nx: int = ox + off.x
		var ny: int = oy + off.y
		if can_place(it, nx, ny, new_rot, String(it["id"])):
			it["x"] = nx
			it["y"] = ny
			it["rotated"] = new_rot
			play_ui_click.emit(1.18)
			if grid_canvas:
				grid_canvas.queue_redraw()
			_refresh_inspector()
			return true
	show_notice("Sem espaço para girar aqui — clique para mover o item!", 1.8)
	return false


func use_item_by_id(id: String) -> bool:
	var idx := -1
	for i in range(items.size()):
		if String(items[i]["id"]) == id:
			idx = i
			break
	if idx < 0:
		return false
	var it := items[idx]
	var cat := String(it.get("category", ""))
	if cat == "weapon":
		return equip_weapon_from_ui(id)
	if cat != "heal":
		return false
	if _is_dead or _hp >= _max_hp:
		show_notice("Miriam já está com a saúde cheia (3/3)!", 1.8)
		return false
	var heal_amt := int(it.get("heal", 1))
	items.remove_at(idx)
	if not _held_item.is_empty() and String(_held_item["id"]) == id:
		_held_item = {}
	selected_id = equipped_weapon_id
	item_used.emit(id, heal_amt)
	play_ui_click.emit(1.24)
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()
	return true


func _find_item_at_cell(cell: Vector2i) -> Dictionary:
	for it in items:
		var dims := get_item_dims(it, bool(it["rotated"]))
		var ix := int(it["x"])
		var iy := int(it["y"])
		if cell.x >= ix and cell.x < ix + dims.x and cell.y >= iy and cell.y < iy + dims.y:
			return it
	return {}


func _on_grid_mouse_move(local_pos: Vector2) -> void:
	var cx := clampi(int(floor(local_pos.x / float(CELL_PX))), 0, GRID_COLS - 1)
	var cy := clampi(int(floor(local_pos.y / float(CELL_PX))), 0, GRID_ROWS - 1)
	if _hover_cell != Vector2i(cx, cy):
		_hover_cell = Vector2i(cx, cy)
		if grid_canvas and not _held_item.is_empty():
			grid_canvas.queue_redraw()


func _on_grid_left_click(local_pos: Vector2) -> void:
	var cell := Vector2i(
		clampi(int(floor(local_pos.x / float(CELL_PX))), 0, GRID_COLS - 1),
		clampi(int(floor(local_pos.y / float(CELL_PX))), 0, GRID_ROWS - 1)
	)
	_hover_cell = cell
	if _held_item.is_empty():
		var hit := _find_item_at_cell(cell)
		if not hit.is_empty():
			pick_up_item(hit)
	else:
		var rot := bool(_held_item["rotated"])
		if can_place(_held_item, cell.x, cell.y, rot, String(_held_item["id"])):
			_held_item["x"] = cell.x
			_held_item["y"] = cell.y
			selected_id = String(_held_item["id"])
			_held_item = {}
			play_ui_click.emit(0.95)
			if grid_canvas:
				grid_canvas.queue_redraw()
			_refresh_inspector()
		else:
			play_ui_click.emit(0.65)
			show_notice("Espaço ocupado! Gire com [R] ou escolha outro slot.", 1.6)


func _on_grid_right_click(local_pos: Vector2) -> void:
	if not _held_item.is_empty():
		rotate_active_item()
		return
	var cell := Vector2i(
		clampi(int(floor(local_pos.x / float(CELL_PX))), 0, GRID_COLS - 1),
		clampi(int(floor(local_pos.y / float(CELL_PX))), 0, GRID_ROWS - 1)
	)
	var hit := _find_item_at_cell(cell)
	if not hit.is_empty():
		selected_id = String(hit["id"])
		var cat := String(hit.get("category", ""))
		if cat == "heal" or cat == "weapon":
			if not use_item_by_id(selected_id):
				if grid_canvas:
					grid_canvas.queue_redraw()
				_refresh_inspector()
		else:
			rotate_active_item()


func _on_btn_use_pressed() -> void:
	use_item_by_id(selected_id)


func _on_btn_move_pressed() -> void:
	if not _held_item.is_empty():
		cancel_held_item()
		return
	var it := get_item_by_id(selected_id)
	if not it.is_empty():
		pick_up_item(it)


func _on_btn_discard_pressed() -> void:
	var idx := -1
	for i in range(items.size()):
		if String(items[i]["id"]) == selected_id:
			idx = i
			break
	if idx < 0:
		return
	var it := items[idx]
	if not bool(it.get("can_discard", false)):
		show_notice("Item essencial — não pode ser descartado!", 1.8)
		return
	if _is_holding_item(it):
		_held_item = {}
	items.remove_at(idx)
	selected_id = equipped_weapon_id
	play_ui_click.emit(0.75)
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()


func _refresh_dock_weapon_visual() -> void:
	if dock_weapon_icon:
		dock_weapon_icon.texture = item_icon_textures.get(equipped_weapon_id, null)


func toggle_help_overlay() -> void:
	if help_panel:
		help_panel.visible = not help_panel.visible


func pulse_grapple_tap() -> void:
	if grapple_prompt:
		grapple_prompt.trigger_tap_pulse()


func _refresh_inspector() -> void:
	if not insp_title:
		return
	var used := get_used_cells()
	var cap_total := GRID_COLS * GRID_ROWS
	if lbl_case_capacity:
		lbl_case_capacity.text = "ESPAÇO: %d/%d" % [used, cap_total]
		lbl_case_capacity.add_theme_color_override("font_color", Color("#f87171") if used >= cap_total else Color("#93c5fd"))

	var it := _held_item if not _held_item.is_empty() else get_item_by_id(selected_id)
	if it.is_empty():
		insp_title.text = "Nenhum item"
		insp_meta.text = ""
		insp_desc.text = "Clique em um item na grade para inspecionar, equipar ou reorganizar."
		if insp_icon_rect:
			insp_icon_rect.texture = null
		btn_use.disabled = true
		btn_move.disabled = true
		btn_rotate.disabled = true
		btn_discard.disabled = true
		return

	var dims := get_item_dims(it, bool(it.get("rotated", false)))
	var cat := String(it.get("category", "gear"))
	var cat_pt := "ARMA" if cat == "weapon" else ("MUNIÇÃO" if cat == "ammo" else ("CURA" if cat == "heal" else ("CHAVE" if cat == "key" else "EQUIP.")))
	insp_title.text = String(it.get("name", ""))
	insp_meta.text = "%d×%d (%d espaços) • %s" % [dims.x, dims.y, dims.x * dims.y, cat_pt]
	insp_desc.text = String(it.get("desc", ""))
	if insp_icon_rect:
		insp_icon_rect.texture = item_icon_textures.get(String(it.get("icon_key", it.get("id", ""))), null)

	if cat == "weapon":
		var already_eq := bool(it.get("equipped", false))
		btn_use.text = "EQUIPADA ✓" if already_eq else "EQUIPAR ARMA"
		btn_use.disabled = already_eq
		_style_button(btn_use, Color("#2c2310"), Color("#423518"), Color("#f5c249"), Color("#fef3c7"))
	elif cat == "heal":
		btn_use.text = "USAR ITEM"
		btn_use.disabled = (_hp >= _max_hp) or _is_dead
		_style_button(btn_use, Color("#143529"), Color("#1d513e"), Color("#34d399"), Color("#ecfdf5"))
	else:
		btn_use.text = "USAR ITEM"
		btn_use.disabled = true

	btn_move.text = "CANCELAR [ESC]" if not _held_item.is_empty() else "MOVER"
	btn_move.disabled = false
	btn_rotate.disabled = false
	btn_discard.disabled = not bool(it.get("can_discard", false))

	if insp_status:
		var st_str := "MORTA (0/3)" if _is_dead else ("SAUDÁVEL (3/3)" if _hp >= 3 else ("FERIDA (2/3)" if _hp == 2 else "CRÍTICA (1/3)"))
		insp_status.text = "%s | 9mm:%d • 5.56:%d • 12ga:%d" % [
			st_str,
			get_reserve_ammo("ammo_9mm"),
			get_reserve_ammo("ammo_rifle"),
			get_reserve_ammo("ammo_shotgun"),
		]
		var st_col := Color("#4ade80") if _hp >= 3 else (Color("#f59e0b") if _hp == 2 else Color("#f87171"))
		insp_status.add_theme_color_override("font_color", st_col)


func open_case() -> void:
	if is_open or _is_dead or _is_grabbed:
		return
	is_open = true
	if case_backdrop:
		case_backdrop.visible = true
	if case_shell:
		case_shell.pivot_offset = case_shell.size * 0.5
		case_shell.scale = Vector2(0.95, 0.95)
		case_shell.modulate.a = 0.0
		var tw := case_shell.create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(case_shell, "scale", Vector2.ONE, 0.16)
		tw.tween_property(case_shell, "modulate:a", 1.0, 0.12)
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()
	play_ui_click.emit(1.02)
	case_toggled.emit(true)


func close_case() -> void:
	if not is_open:
		return
	cancel_held_item()
	is_open = false
	if case_backdrop:
		case_backdrop.visible = false
	play_ui_click.emit(0.90)
	case_toggled.emit(false)


func toggle_case() -> void:
	if is_open:
		close_case()
	else:
		open_case()


func handle_escape_in_case() -> bool:
	if not is_open:
		return false
	if not _held_item.is_empty():
		cancel_held_item()
		return true
	close_case()
	return true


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


func _update_portrait_widget(delta: float) -> void:
	if not portrait_rect or not portrait_frame:
		return
	_pulse_time += delta
	var eff_hp := 0 if _is_dead else clampi(_hp, 0, 3)
	var ptex: Texture2D = portrait_textures.get(eff_hp, null)
	if ptex and portrait_rect.texture != ptex:
		portrait_rect.texture = ptex

	# Moldura discreta (SEM texto de vida — o sangue no rosto fala sozinho!)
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

	# Shake de impacto no retrato ao tomar mordida!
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
			if grid_canvas:
				grid_canvas.queue_redraw()

	_update_portrait_widget(delta)

	if noise_meter:
		noise_meter.visible = not _is_dead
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
		lbl_ammo_big.text = "%02d" % _mag_ammo
		lbl_ammo_big.add_theme_color_override("font_color", Color("#f87171") if _mag_ammo == 0 else Color("#f1f5f9"))
	if lbl_ammo_reserve:
		lbl_ammo_reserve.text = "/ %d" % get_reserve_ammo(_weapon_ammo_prefix)

	# Linha ultrafina de foco visivel SOMENTE enquanto mira (Preview 2)!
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

	# Anel diegetico [E] AFASTAR — visivel SOMENTE durante agarrao do zumbi (Preview 5)!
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
	var a9 := consume_reserve_ammo("ammo_9mm", 4) == 4
	var a556 := consume_reserve_ammo("ammo_rifle", 5) == 5
	var a12 := consume_reserve_ammo("ammo_shotgun", 2) == 2
	var ammo_ok := a9 and a556 and a12

	var knife := get_item_by_id("combat_knife")
	var orig_x := int(knife["x"])
	var orig_y := int(knife["y"])
	var orig_rot := bool(knife["rotated"])
	# Tenta encaixar faca rotacionada 2x1 na linha livre 4
	var can_fit_bottom := can_place(knife, 0, 4, true, "combat_knife")
	var blocks_overlap := not can_place(knife, 0, 0, true, "combat_knife")
	# ERR-009: pegar, girar e cancelar deve restaurar tudo intacto
	pick_up_item(knife)
	rotate_active_item()
	cancel_held_item()
	var cancel_restored := (int(knife["x"]) == orig_x) and (int(knife["y"]) == orig_y) and (bool(knife["rotated"]) == orig_rot) and _held_item.is_empty()
	var portraits_ok := portrait_textures.size() == 4
	var icons_ok := item_icon_textures.size() == 11
	var hud_clean_ok := (portrait_dock != null) and (grapple_prompt != null) and (help_panel != null) and (not help_panel.visible)

	reset_case_defaults()
	return {
		"grid_size": "%dx%d" % [GRID_COLS, GRID_ROWS],
		"item_count": items.size(),
		"used_cells": get_used_cells(),
		"portraits_loaded": portrait_textures.size(),
		"icons_loaded": item_icon_textures.size(),
		"ammo_consume_ok": ammo_ok,
		"can_fit_rotated_ok": can_fit_bottom,
		"blocks_overlap_ok": blocks_overlap,
		"cancel_restore_ok": cancel_restored,
		"hud_clean_ok": hud_clean_ok,
		"all_ok": ammo_ok and can_fit_bottom and blocks_overlap and cancel_restored and portraits_ok and icons_ok and hud_clean_ok,
	}
