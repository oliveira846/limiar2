extends CanvasLayer
class_name AttacheHUD

# HUD Tatica estilo Resident Evil 4 + Maleta Encaixavel 6x4 (Limiar 2 — Fase 0)
# - Canto inferior direito: Monitor Vital ECG animado (SAUDAVEL/ATENCAO/PERIGO/MORTA) + Municao 9mm ligada a maleta + Barra de Foco do Cone.
# - Tecla [TAB] ou [I]: Abre a Maleta Tatica 6x4 (pegar, encaixar, girar 90 deg com R/Botao Dir., usar cura, descartar).
# - Segue estritamente ERR-007 (auto-colisao + nudge na rotacao) e ERR-009 (cancelar drag restaura posicao/rotacao original!).

signal item_used(item_id: String, heal_amount: int)
signal case_toggled(is_open: bool)
signal play_ui_click(pitch: float)

const GRID_COLS: int = 6
const GRID_ROWS: int = 4
const CELL_PX: int = 68

var is_open: bool = false
var items: Array[Dictionary] = []
var selected_id: String = "pistol_9mm"

# Estado de arraste/encaixe na maleta
var _held_item: Dictionary = {}
var _held_orig_x: int = 0
var _held_orig_y: int = 0
var _held_orig_rot: bool = false
var _hover_cell: Vector2i = Vector2i(0, 0)

# Estado sincronizado do combate
var _hp: int = 3
var _max_hp: int = 3
var _mag_ammo: int = 12
var _mag_size: int = 12
var _aim_focus: float = 0.0
var _is_aiming: bool = false
var _is_dead: bool = false
var _zombie_hp: int = 4
var _zombie_max_hp: int = 4
var _zombie_dead: bool = false
var _pose_label: String = "Parada (Feminina)"
var _mode_label: String = ""
var _damage_flash_alpha: float = 0.0
var _hint_timer: float = 0.0
var _last_notice_msec: int = 0

# Nos de UI
var damage_flash: ColorRect
var lbl_mode: Label
var lbl_pose_top: Label
var lbl_hint: Label
var death_banner: PanelContainer
var ecg_widget: EcgMonitor
var lbl_ammo_big: Label
var lbl_ammo_reserve: Label
var lbl_focus_tag: Label
var focus_bar_fill: ColorRect
var focus_bar_track: PanelContainer
var lbl_zombie_mini: Label
var btn_case_pill: Button

# Modal da Maleta RE4
var case_backdrop: ColorRect
var case_shell: PanelContainer
var lbl_case_cap: Label
var grid_canvas: AttacheGridCanvas
var lbl_insp_name: Label
var lbl_insp_meta: Label
var lbl_insp_desc: Label
var lbl_insp_ecg: Label
var btn_use: Button
var btn_move: Button
var btn_rotate: Button
var btn_discard: Button
var btn_close_case: Button


class EcgMonitor extends Control:
	var hp: int = 3
	var max_hp: int = 3
	var phase: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(150, 50)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		var spd := 0.0 if hp <= 0 else (1.15 if hp == 3 else (1.75 if hp == 2 else 2.60))
		phase = fmod(phase + delta * spd, 1.0)
		queue_redraw()

	func _get_vital_color() -> Color:
		if hp <= 0:
			return Color("#ef4444")
		if hp == 1:
			return Color("#f43f5e")
		if hp == 2:
			return Color("#f59e0b")
		return Color("#34d399")

	func _get_vital_text() -> String:
		if hp <= 0:
			return "MORTA  0/3"
		if hp == 1:
			return "PERIGO 1/3"
		if hp == 2:
			return "ATENÇÃO 2/3"
		return "SAUDÁVEL 3/3"

	func _ecg_wave(u: float) -> float:
		if hp <= 0:
			return 0.0
		var x := fmod(u, 1.0)
		if x < 0.14 or x > 0.56:
			return 0.0
		if x < 0.22:
			return sin((x - 0.14) / 0.08 * PI) * 0.18
		if x < 0.27:
			return -sin((x - 0.22) / 0.05 * PI) * 0.24
		if x < 0.34:
			return sin((x - 0.27) / 0.07 * PI) * (1.0 if hp == 3 else 0.88)
		if x < 0.40:
			return -sin((x - 0.34) / 0.06 * PI) * 0.42
		if x < 0.56:
			return sin((x - 0.40) / 0.16 * PI) * 0.28
		return 0.0

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var col := _get_vital_color()
		# Fundo de vidro escuro tipo osciloscopio RE4
		draw_rect(r, Color(0.03, 0.05, 0.07, 0.96), true)
		# Grade sutil de osciloscopio
		var gcol := Color(col.r, col.g, col.b, 0.13)
		for gx in range(12, int(size.x), 14):
			draw_line(Vector2(gx, 2), Vector2(gx, size.y - 2), gcol, 1.0)
		for gy in range(10, int(size.y), 12):
			draw_line(Vector2(2, gy), Vector2(size.x - 2, gy), gcol, 1.0)

		# Onda ECG deslizante
		var mid_y := size.y * 0.58
		var amp := size.y * 0.36
		var prev_pt := Vector2(4.0, mid_y)
		var steps := 44
		for i in range(steps + 1):
			var frac := float(i) / float(steps)
			var px := lerpf(4.0, size.x - 4.0, frac)
			var py := mid_y - _ecg_wave(frac - phase + 1.0) * amp
			var cur_pt := Vector2(px, py)
			if i > 0:
				var tail := clampf(1.0 - fmod(phase - frac + 1.0, 1.0) * 1.15, 0.22, 1.0)
				draw_line(prev_pt, cur_pt, Color(col.r, col.g, col.b, tail), 2.0)
			prev_pt = cur_pt

		# Borda e rotulo colorblind-safe no topo do monitor
		draw_rect(r, Color(col.r, col.g, col.b, 0.55), false, 1.5)
		var fnt := ThemeDB.fallback_font
		if fnt:
			draw_string(fnt, Vector2(6, 13), _get_vital_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)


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
		# Espuma interna escura da maleta RE4
		draw_rect(total_rect, Color("#0a0f16"), true)

		# 6x4 slots com rebaixo de espuma
		for gy in range(GRID_ROWS):
			for gx in range(GRID_COLS):
				var cr := Rect2(gx * CELL_PX + 2, gy * CELL_PX + 2, CELL_PX - 4, CELL_PX - 4)
				draw_rect(cr, Color("#0f1722"), true)
				draw_rect(cr, Color("#1f2e42"), false, 1.0)

		# Itens encaixados na maleta
		for it in hud_owner.items:
			if hud_owner._is_holding_item(it):
				continue
			var is_sel := String(it["id"]) == hud_owner.selected_id
			_draw_item_card(it, int(it["x"]), int(it["y"]), bool(it["rotated"]), is_sel, false, true)

		# Fantasma de encaixe do item segurado pelo cursor!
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

		var bg := Color("#1a2534")
		var accent := Color("#60a5fa")
		if cat == "weapon":
			bg = Color("#1c2432")
			accent = Color("#94a3b8")
		elif cat == "ammo":
			bg = Color("#24291b")
			accent = Color("#d8a84a")
		elif cat == "heal":
			bg = Color("#132b24")
			accent = Color("#34d399")
		elif cat == "key":
			bg = Color("#2c2315")
			accent = Color("#f5c249")

		if is_ghost:
			bg = Color(0.12, 0.45, 0.28, 0.72) if valid_fit else Color(0.58, 0.12, 0.14, 0.78)
			accent = Color("#4ade80") if valid_fit else Color("#f87171")
		elif selected:
			bg = bg.lightened(0.14)

		draw_rect(rect, bg, true)
		# Friso metalico superior + borda de selecao
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 4), Color(accent.r, accent.g, accent.b, 0.75), true)
		var border_col := Color("#f5c85c") if (selected and not is_ghost) else accent
		draw_rect(rect, border_col, false, 2.5 if selected else 1.4)

		# Silhueta desenhada do item (zero caixinhas genericas vazias!)
		_draw_item_glyph(String(it["id"]), rect, rotated, accent)

		# Rotulo curto + contagem/equipado nos cantos
		var fnt := ThemeDB.fallback_font
		if fnt:
			var short_name := String(it.get("short", it.get("name", "")))
			draw_string(fnt, Vector2(rect.position.x + 6, rect.position.y + 16), short_name, HORIZONTAL_ALIGNMENT_LEFT, int(rect.size.x - 10), 11, Color(0.92, 0.95, 0.99))
			if bool(it.get("equipped", false)):
				draw_string(fnt, Vector2(rect.position.x + 6, rect.end.y - 6), "EQ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#f5c85c"))
			var qty := int(it.get("qty", 0))
			if qty > 0:
				var qtxt := "%d" % qty
				draw_string(fnt, Vector2(rect.end.x - 28, rect.end.y - 6), qtxt, HORIZONTAL_ALIGNMENT_RIGHT, 24, 13, Color("#fde68a"))
			elif String(it["id"]) == "pistol_9mm":
				var mtxt := "%d/%d" % [hud_owner._mag_ammo, hud_owner._mag_size]
				draw_string(fnt, Vector2(rect.end.x - 42, rect.end.y - 6), mtxt, HORIZONTAL_ALIGNMENT_RIGHT, 38, 11, Color("#cbd5e1"))

	func _draw_item_glyph(id: String, r: Rect2, rotated: bool, accent: Color) -> void:
		var c := r.get_center() + Vector2(0, 4)
		var s := minf(r.size.x, r.size.y)
		if id == "pistol_9mm":
			if not rotated:
				# Silhueta horizontal de pistola 9mm + modulo laser vermelho
				draw_rect(Rect2(c.x - 44, c.y - 16, 86, 17), Color("#64748b"), true)
				draw_rect(Rect2(c.x - 40, c.y - 14, 78, 5), Color("#94a3b8"), true)
				draw_rect(Rect2(c.x + 18, c.y + 1, 20, 7), Color("#ef4444"), true)
				draw_rect(Rect2(c.x - 38, c.y + 1, 20, 32), Color("#334155"), true)
				draw_rect(Rect2(c.x - 18, c.y + 1, 18, 12), Color("#475569"), false, 2.0)
			else:
				draw_rect(Rect2(c.x - 16, c.y - 42, 17, 84), Color("#64748b"), true)
				draw_rect(Rect2(c.x + 1, c.y - 36, 30, 20), Color("#334155"), true)
				draw_rect(Rect2(c.x + 1, c.y + 18, 7, 18), Color("#ef4444"), true)
		elif id == "flashlight":
			if not rotated:
				draw_rect(Rect2(c.x - 36, c.y - 7, 56, 14), Color("#475569"), true)
				draw_rect(Rect2(c.x + 20, c.y - 10, 12, 20), Color("#64748b"), true)
				draw_rect(Rect2(c.x + 32, c.y - 9, 5, 18), Color("#fde047"), true)
			else:
				draw_rect(Rect2(c.x - 7, c.y - 34, 14, 52), Color("#475569"), true)
				draw_rect(Rect2(c.x - 10, c.y + 18, 20, 12), Color("#64748b"), true)
				draw_rect(Rect2(c.x - 9, c.y + 30, 18, 5), Color("#fde047"), true)
		elif id.begins_with("ammo_"):
			var bw := 54.0 if not rotated else 28.0
			var bh := 26.0 if not rotated else 52.0
			draw_rect(Rect2(c.x - bw * 0.5, c.y - bh * 0.5, bw, bh), Color("#4d5d33"), true)
			draw_rect(Rect2(c.x - bw * 0.5, c.y - 3, bw, 7), Color("#eab308"), true)
			draw_rect(Rect2(c.x - bw * 0.5, c.y - bh * 0.5, bw, bh), Color("#a3b18a"), false, 1.5)
		elif id == "first_aid_spray":
			var sw := 24.0 if not rotated else 48.0
			var sh := 52.0 if not rotated else 24.0
			draw_rect(Rect2(c.x - sw * 0.5, c.y - sh * 0.5, sw, sh), Color("#e2e8f0"), true)
			draw_rect(Rect2(c.x - sw * 0.5, c.y - sh * 0.5, sw, 10), Color("#10b981"), true)
			draw_rect(Rect2(c.x - 3, c.y - 8, 6, 18), Color("#10b981"), true)
			draw_rect(Rect2(c.x - 9, c.y - 2, 18, 6), Color("#10b981"), true)
		elif id == "green_herb":
			var rad := s * 0.24
			draw_circle(c + Vector2(-7, 2), rad * 0.72, Color("#22c55e"))
			draw_circle(c + Vector2(7, 2), rad * 0.72, Color("#16a34a"))
			draw_circle(c + Vector2(0, -6), rad * 0.80, Color("#4ade80"))
			draw_line(c + Vector2(0, -4), c + Vector2(0, 14), Color("#15803d"), 2.5)
		elif id == "combat_knife":
			if not rotated:
				draw_rect(Rect2(c.x - 5, c.y - 46, 10, 56), Color("#cbd5e1"), true)
				draw_rect(Rect2(c.x - 10, c.y + 10, 20, 5), Color("#94a3b8"), true)
				draw_rect(Rect2(c.x - 5, c.y + 15, 10, 28), Color("#334155"), true)
			else:
				draw_rect(Rect2(c.x - 46, c.y - 5, 56, 10), Color("#cbd5e1"), true)
				draw_rect(Rect2(c.x + 10, c.y - 10, 5, 20), Color("#94a3b8"), true)
				draw_rect(Rect2(c.x + 15, c.y - 5, 28, 10), Color("#334155"), true)
		elif id == "warehouse_key":
			draw_circle(c + Vector2(-8, 0), 8.0, accent)
			draw_circle(c + Vector2(-8, 0), 3.5, Color("#2c2315"))
			draw_rect(Rect2(c.x, c.y - 2.5, 18, 5), accent, true)
			draw_rect(Rect2(c.x + 10, c.y + 2, 3, 6), accent, true)
			draw_rect(Rect2(c.x + 15, c.y + 2, 3, 5), accent, true)


func _ready() -> void:
	layer = 10
	reset_case_defaults()
	_build_hud_ui()
	_build_attache_modal()
	_refresh_inspector()


func reset_case_defaults() -> void:
	_held_item = {}
	items = [
		{
			"id": "pistol_9mm", "name": "Pistola Tática 9mm", "short": "9mm",
			"w": 3, "h": 2, "x": 0, "y": 0, "rotated": false,
			"category": "weapon", "equipped": true, "qty": 0, "max_stack": 0,
			"desc": "Pistola de serviço com mira focável. Segura o foco para disparo crítico (2× dano).",
		},
		{
			"id": "flashlight", "name": "Lanterna Tática", "short": "Lanterna",
			"w": 2, "h": 1, "x": 0, "y": 2, "rotated": false,
			"category": "gear", "equipped": true, "qty": 0, "max_stack": 0,
			"desc": "Lanterna militar acoplada à empunhadura Harries. Tecla [F] liga/desliga.",
		},
		{
			"id": "ammo_9mm_a", "name": "Munição 9mm Parabellum", "short": "9mm",
			"w": 2, "h": 1, "x": 3, "y": 0, "rotated": false,
			"category": "ammo", "equipped": false, "qty": 24, "max_stack": 24,
			"desc": "Caixa de cartuchos 9mm. Consumida automaticamente ao recarregar com [R].",
		},
		{
			"id": "first_aid_spray", "name": "Spray Primeiros Socorros", "short": "Spray",
			"w": 1, "h": 2, "x": 3, "y": 1, "rotated": false,
			"category": "heal", "equipped": false, "qty": 1, "max_stack": 1,
			"heal": 3,
			"desc": "Restaura 100% da saúde de Miriam (3/3 SAUDÁVEL), tratando mordidas graves.",
		},
		{
			"id": "green_herb", "name": "Erva Verde Medicinal", "short": "Erva",
			"w": 1, "h": 1, "x": 4, "y": 1, "rotated": false,
			"category": "heal", "equipped": false, "qty": 1, "max_stack": 1,
			"heal": 1,
			"desc": "Cura leve (+1 HP). Ótima para recuperar após a primeira mordida.",
		},
		{
			"id": "combat_knife", "name": "Faca de Combate", "short": "Faca",
			"w": 1, "h": 3, "x": 5, "y": 0, "rotated": false,
			"category": "weapon", "equipped": false, "qty": 0, "max_stack": 0,
			"desc": "Lâmina reserva de aço escovado. Encaixa na vertical (1×3) ou horizontal (3×1).",
		},
		{
			"id": "warehouse_key", "name": "Chave do Depósito B", "short": "Chave",
			"w": 1, "h": 1, "x": 2, "y": 2, "rotated": false,
			"category": "key", "equipped": false, "qty": 0, "max_stack": 0,
			"desc": "Chave de latão enferrujada encontrada na bancada do depósito.",
		},
	]
	selected_id = "pistol_9mm"
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()


func _make_steel_panel(bg: Color, border: Color, border_px: int = 2, radius: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_px)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


func _style_tactical_button(btn: Button, accent: Color = Color("#d8a84a")) -> void:
	var n := _make_steel_panel(Color("#151e2b"), Color(accent.r, accent.g, accent.b, 0.65), 1, 3)
	n.shadow_size = 2
	var h := _make_steel_panel(Color("#1f2c3f"), accent, 2, 3)
	h.shadow_size = 4
	var p := _make_steel_panel(Color("#0e1520"), accent, 2, 3)
	p.content_margin_top = 8
	p.content_margin_bottom = 6
	var d := _make_steel_panel(Color("#10151d"), Color(0.3, 0.35, 0.42, 0.35), 1, 3)
	d.shadow_size = 0
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("disabled", d)
	btn.add_theme_color_override("font_color", Color("#edf2f7"))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.50, 0.58))
	btn.add_theme_font_size_override("font_size", 12)


func _build_hud_ui() -> void:
	# Flash vermelho de mordida
	damage_flash = ColorRect.new()
	damage_flash.name = "DamageFlash"
	damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_flash.color = Color(0.62, 0.04, 0.06, 0.0)
	add_child(damage_flash)

	# Topo Esquerdo: discreto (zona/resolucao/pose + aviso debounced)
	var top_panel := PanelContainer.new()
	top_panel.name = "TopInfoBadge"
	top_panel.position = Vector2(14, 12)
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tsb := _make_steel_panel(Color(0.05, 0.07, 0.11, 0.84), Color(0.84, 0.64, 0.28, 0.72), 1, 3)
	tsb.border_width_left = 4
	top_panel.add_theme_stylebox_override("panel", tsb)
	add_child(top_panel)

	var tvb := VBoxContainer.new()
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_theme_constant_override("separation", 2)
	top_panel.add_child(tvb)

	var title := Label.new()
	title.text = "● LIMIAR 2 — DEPÓSITO SETOR B (PS1 / RE4)"
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color("#f2c86b"))
	tvb.add_child(title)

	lbl_mode = Label.new()
	lbl_mode.add_theme_font_size_override("font_size", 10)
	lbl_mode.add_theme_color_override("font_color", Color("#b8c7dc"))
	tvb.add_child(lbl_mode)

	lbl_pose_top = Label.new()
	lbl_pose_top.add_theme_font_size_override("font_size", 10)
	lbl_pose_top.add_theme_color_override("font_color", Color("#67d5b5"))
	tvb.add_child(lbl_pose_top)

	lbl_hint = Label.new()
	lbl_hint.add_theme_font_size_override("font_size", 11)
	lbl_hint.add_theme_color_override("font_color", Color("#fb923c"))
	lbl_hint.visible = false
	tvb.add_child(lbl_hint)

	# CANTO INFERIOR DIREITO: HUD DE COMBATE ESTILO RESIDENT EVIL 4 (ECG + 9mm + FOCO + MALETA!)
	var re4_dock := PanelContainer.new()
	re4_dock.name = "RE4CombatDock"
	re4_dock.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	re4_dock.offset_left = -334
	re4_dock.offset_right = -14
	re4_dock.offset_top = -126
	re4_dock.offset_bottom = -42
	re4_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dsb := _make_steel_panel(Color(0.055, 0.075, 0.11, 0.90), Color("#465973"), 2, 5)
	dsb.border_width_right = 4
	dsb.border_color = Color("#d8a84a")
	re4_dock.add_theme_stylebox_override("panel", dsb)
	add_child(re4_dock)

	var dock_hb := HBoxContainer.new()
	dock_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_hb.add_theme_constant_override("separation", 10)
	re4_dock.add_child(dock_hb)

	# Coluna esquerda do dock: Monitor Vital ECG + barra de Foco do Cone
	var left_v := VBoxContainer.new()
	left_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_v.add_theme_constant_override("separation", 4)
	dock_hb.add_child(left_v)

	ecg_widget = EcgMonitor.new()
	ecg_widget.name = "RE4EcgMonitor"
	left_v.add_child(ecg_widget)

	var focus_row := HBoxContainer.new()
	focus_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_row.add_theme_constant_override("separation", 6)
	left_v.add_child(focus_row)

	lbl_focus_tag = Label.new()
	lbl_focus_tag.text = "FOCO"
	lbl_focus_tag.add_theme_font_size_override("font_size", 10)
	lbl_focus_tag.add_theme_color_override("font_color", Color("#cbd5e1"))
	focus_row.add_child(lbl_focus_tag)

	focus_bar_track = PanelContainer.new()
	focus_bar_track.custom_minimum_size = Vector2(96, 10)
	focus_bar_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ft_sb := StyleBoxFlat.new()
	ft_sb.bg_color = Color("#090e15")
	ft_sb.border_color = Color("#334155")
	ft_sb.set_border_width_all(1)
	focus_bar_track.add_theme_stylebox_override("panel", ft_sb)
	focus_row.add_child(focus_bar_track)

	focus_bar_fill = ColorRect.new()
	focus_bar_fill.color = Color("#f59e0b")
	focus_bar_fill.custom_minimum_size = Vector2(0, 8)
	focus_bar_fill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	focus_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_bar_track.add_child(focus_bar_fill)

	# Coluna direita do dock: Municao 9mm (grande e legivel em 200ms) + botao [TAB] MALETA
	var right_v := VBoxContainer.new()
	right_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 2)
	dock_hb.add_child(right_v)

	var ammo_hb := HBoxContainer.new()
	ammo_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_hb.alignment = BoxContainer.ALIGNMENT_END
	ammo_hb.add_theme_constant_override("separation", 4)
	right_v.add_child(ammo_hb)

	lbl_ammo_big = Label.new()
	lbl_ammo_big.text = "12"
	lbl_ammo_big.add_theme_font_size_override("font_size", 24)
	lbl_ammo_big.add_theme_color_override("font_color", Color("#f8fafc"))
	lbl_ammo_big.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl_ammo_big.add_theme_constant_override("outline_size", 3)
	ammo_hb.add_child(lbl_ammo_big)

	lbl_ammo_reserve = Label.new()
	lbl_ammo_reserve.text = "/ 24"
	lbl_ammo_reserve.add_theme_font_size_override("font_size", 13)
	lbl_ammo_reserve.add_theme_color_override("font_color", Color("#d8a84a"))
	ammo_hb.add_child(lbl_ammo_reserve)

	lbl_zombie_mini = Label.new()
	lbl_zombie_mini.text = "Zumbi: 4/4"
	lbl_zombie_mini.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_zombie_mini.add_theme_font_size_override("font_size", 10)
	lbl_zombie_mini.add_theme_color_override("font_color", Color("#94a3b8"))
	right_v.add_child(lbl_zombie_mini)

	btn_case_pill = Button.new()
	btn_case_pill.text = "[TAB] MALETA"
	btn_case_pill.focus_mode = Control.FOCUS_NONE
	_style_tactical_button(btn_case_pill, Color("#d8a84a"))
	btn_case_pill.pressed.connect(toggle_case)
	right_v.add_child(btn_case_pill)

	# Banner de Morte (3/3 Mordidas)
	death_banner = PanelContainer.new()
	death_banner.name = "DeathBanner"
	death_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_banner.set_anchors_preset(Control.PRESET_CENTER)
	death_banner.offset_left = -250
	death_banner.offset_right = 250
	death_banner.offset_top = -46
	death_banner.offset_bottom = 46
	var dbsb := _make_steel_panel(Color(0.14, 0.02, 0.03, 0.94), Color("#ef4444"), 3, 4)
	death_banner.add_theme_stylebox_override("panel", dbsb)
	death_banner.visible = false
	add_child(death_banner)

	var d_lbl := Label.new()
	d_lbl.text = "MIRIAM FOI MORDIDA (3/3)\nPressione [T] ou [Enter] para reiniciar"
	d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	d_lbl.add_theme_font_size_override("font_size", 15)
	d_lbl.add_theme_color_override("font_color", Color("#fecaca"))
	death_banner.add_child(d_lbl)

	# Rodape discreto (62% alpha para nao competir com a HUD tatica RE4!)
	var bot_panel := PanelContainer.new()
	bot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_panel.offset_left = 14
	bot_panel.offset_right = -14
	bot_panel.offset_bottom = -8
	bot_panel.offset_top = -34
	var bsb := _make_steel_panel(Color(0.04, 0.055, 0.085, 0.68), Color(0.24, 0.34, 0.48, 0.48), 1, 2)
	bsb.shadow_size = 0
	bsb.content_margin_top = 4
	bsb.content_margin_bottom = 4
	bot_panel.add_theme_stylebox_override("panel", bsb)
	add_child(bot_panel)

	var help := Label.new()
	help.text = "WASD: Andar | Shift: Correr | Ctrl/C: Agachar | Segurar Dir./Q: Focar Cone | Esq./Espaço: Atirar | R: Recarregar | TAB/I: Maleta RE4 | F: Lanterna | B: Testar Mordida | T: Reiniciar | V: Câmera"
	help.add_theme_font_size_override("font_size", 10)
	help.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90, 0.78))
	help.clip_text = true
	help.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bot_panel.add_child(help)


func _build_attache_modal() -> void:
	# Fundo escuro que bloqueia cliques no mundo 3D enquanto a Maleta RE4 esta aberta!
	case_backdrop = ColorRect.new()
	case_backdrop.name = "AttacheBackdrop"
	case_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	case_backdrop.color = Color(0.02, 0.03, 0.05, 0.62)
	case_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	case_backdrop.visible = false
	add_child(case_backdrop)

	# Carcaca metalica da Maleta RE4 centralizada
	case_shell = PanelContainer.new()
	case_shell.name = "RE4AttacheCase"
	case_shell.set_anchors_preset(Control.PRESET_CENTER)
	case_shell.offset_left = -362
	case_shell.offset_right = 362
	case_shell.offset_top = -206
	case_shell.offset_bottom = 206
	var csb := _make_steel_panel(Color("#121923"), Color("#526680"), 3, 8)
	csb.border_color = Color("#8fa3bc")
	csb.content_margin_left = 18
	csb.content_margin_right = 18
	csb.content_margin_top = 14
	csb.content_margin_bottom = 14
	case_shell.add_theme_stylebox_override("panel", csb)
	case_backdrop.add_child(case_shell)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 10)
	case_shell.add_child(main_vb)

	# Cabecalho da maleta (trava de latao + titulo + ocupacao + botao fechar)
	var header_hb := HBoxContainer.new()
	header_hb.add_theme_constant_override("separation", 10)
	main_vb.add_child(header_hb)

	var h_title := Label.new()
	h_title.text = "▪ MALETA TÁTICA — MIRIAM (ESTILO RE4)"
	h_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_title.add_theme_font_size_override("font_size", 15)
	h_title.add_theme_color_override("font_color", Color("#f2c86b"))
	header_hb.add_child(h_title)

	lbl_case_cap = Label.new()
	lbl_case_cap.text = "ESPAÇO: 16/24"
	lbl_case_cap.add_theme_font_size_override("font_size", 12)
	lbl_case_cap.add_theme_color_override("font_color", Color("#93c5fd"))
	header_hb.add_child(lbl_case_cap)

	btn_close_case = Button.new()
	btn_close_case.text = "✕ FECHAR [TAB]"
	btn_close_case.focus_mode = Control.FOCUS_NONE
	_style_tactical_button(btn_close_case, Color("#94a3b8"))
	btn_close_case.pressed.connect(close_case)
	header_hb.add_child(btn_close_case)

	# Corpo principal: Esquerda = Grade 6x4 | Direita = Cartao Inspetor & Acoes
	var body_hb := HBoxContainer.new()
	body_hb.add_theme_constant_override("separation", 16)
	main_vb.add_child(body_hb)

	var grid_frame := PanelContainer.new()
	var gfsb := _make_steel_panel(Color("#080c12"), Color("#d8a84a"), 2, 4)
	gfsb.content_margin_left = 6
	gfsb.content_margin_right = 6
	gfsb.content_margin_top = 6
	gfsb.content_margin_bottom = 6
	grid_frame.add_theme_stylebox_override("panel", gfsb)
	body_hb.add_child(grid_frame)

	grid_canvas = AttacheGridCanvas.new()
	grid_canvas.name = "AttacheGrid6x4"
	grid_canvas.hud_owner = self
	grid_frame.add_child(grid_canvas)

	# Painel Inspetor Direito
	var insp_panel := PanelContainer.new()
	insp_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var isb := _make_steel_panel(Color("#0d131d"), Color("#33455c"), 1, 4)
	insp_panel.add_theme_stylebox_override("panel", isb)
	body_hb.add_child(insp_panel)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 7)
	insp_panel.add_child(ivb)

	lbl_insp_name = Label.new()
	lbl_insp_name.text = "Pistola Tática 9mm"
	lbl_insp_name.add_theme_font_size_override("font_size", 14)
	lbl_insp_name.add_theme_color_override("font_color", Color("#f8fafc"))
	ivb.add_child(lbl_insp_name)

	lbl_insp_meta = Label.new()
	lbl_insp_meta.text = "3×2 • 6 espaços • EQUIPADO"
	lbl_insp_meta.add_theme_font_size_override("font_size", 11)
	lbl_insp_meta.add_theme_color_override("font_color", Color("#d8a84a"))
	ivb.add_child(lbl_insp_meta)

	lbl_insp_desc = Label.new()
	lbl_insp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_insp_desc.custom_minimum_size = Vector2(210, 74)
	lbl_insp_desc.add_theme_font_size_override("font_size", 11)
	lbl_insp_desc.add_theme_color_override("font_color", Color("#cbd5e1"))
	ivb.add_child(lbl_insp_desc)

	btn_use = Button.new()
	btn_use.text = "USAR ITEM"
	btn_use.focus_mode = Control.FOCUS_NONE
	_style_tactical_button(btn_use, Color("#34d399"))
	btn_use.pressed.connect(_on_btn_use_pressed)
	ivb.add_child(btn_use)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	ivb.add_child(act_row)

	btn_move = Button.new()
	btn_move.text = "MOVER"
	btn_move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_move.focus_mode = Control.FOCUS_NONE
	_style_tactical_button(btn_move, Color("#60a5fa"))
	btn_move.pressed.connect(_on_btn_move_pressed)
	act_row.add_child(btn_move)

	btn_rotate = Button.new()
	btn_rotate.text = "GIRAR [R]"
	btn_rotate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rotate.focus_mode = Control.FOCUS_NONE
	_style_tactical_button(btn_rotate, Color("#d8a84a"))
	btn_rotate.pressed.connect(rotate_active_item)
	act_row.add_child(btn_rotate)

	btn_discard = Button.new()
	btn_discard.text = "DESCARTAR"
	btn_discard.focus_mode = Control.FOCUS_NONE
	_style_tactical_button(btn_discard, Color("#f87171"))
	btn_discard.pressed.connect(_on_btn_discard_pressed)
	ivb.add_child(btn_discard)

	lbl_insp_ecg = Label.new()
	lbl_insp_ecg.add_theme_font_size_override("font_size", 11)
	lbl_insp_ecg.add_theme_color_override("font_color", Color("#34d399"))
	ivb.add_child(lbl_insp_ecg)

	var footer := Label.new()
	footer.text = "Clique em um item para pegar e encaixar na grade • [R] ou Botão Dir. gira 90° • [ESC] cancela encaixe ou fecha"
	footer.add_theme_font_size_override("font_size", 11)
	footer.add_theme_color_override("font_color", Color("#94a3b8"))
	main_vb.add_child(footer)


# ==============================================================================
# LOGICA DA GRADE 6x4 ESTILO RESIDENT EVIL 4 (ERR-007 & ERR-009 SEGUROS!)
# ==============================================================================

func get_item_dims(it: Dictionary, rotated: bool) -> Vector2i:
	var w := int(it.get("w", 1))
	var h := int(it.get("h", 1))
	return Vector2i(h, w) if rotated else Vector2i(w, h)


func get_item_by_id(id: String) -> Dictionary:
	for it in items:
		if String(it["id"]) == id:
			return it
	return {}


func _is_holding_item(it: Dictionary) -> bool:
	return (not _held_item.is_empty()) and String(_held_item["id"]) == String(it["id"])


func can_place(it: Dictionary, gx: int, gy: int, rotated: bool, ignore_id: String = "") -> bool:
	var dims := get_item_dims(it, rotated)
	if gx < 0 or gy < 0 or gx + dims.x > GRID_COLS or gy + dims.y > GRID_ROWS:
		return false
	for other in items:
		var oid := String(other["id"])
		if oid == ignore_id:
			continue
		var od := get_item_dims(other, bool(other["rotated"]))
		var ox := int(other["x"])
		var oy := int(other["y"])
		var overlap := not (gx + dims.x <= ox or gx >= ox + od.x or gy + dims.y <= oy or gy >= oy + od.y)
		if overlap:
			return false
	return true


func get_used_cells() -> int:
	var used := 0
	for it in items:
		used += int(it["w"]) * int(it["h"])
	return used


func get_total_reserve_ammo() -> int:
	var total := 0
	for it in items:
		if String(it.get("category", "")) == "ammo":
			total += int(it.get("qty", 0))
	return total


func consume_reserve_ammo(needed: int) -> int:
	var taken := 0
	for i in range(items.size() - 1, -1, -1):
		if taken >= needed:
			break
		var it := items[i]
		if String(it.get("category", "")) != "ammo":
			continue
		var avail := int(it.get("qty", 0))
		var pull := mini(avail, needed - taken)
		if pull > 0:
			it["qty"] = avail - pull
			taken += pull
			if int(it["qty"]) <= 0:
				items.remove_at(i)
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()
	return taken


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
	# ERR-007: ignora o proprio item e tenta compensacao de 1 celula nas bordas!
	for off in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-2, 0), Vector2i(0, -2)]:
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
	if String(it.get("category", "")) != "heal":
		return false
	if _is_dead or _hp >= _max_hp:
		show_notice("Miriam já está com a saúde cheia (3/3)!", 1.8)
		return false
	var heal_amt := int(it.get("heal", 1))
	items.remove_at(idx)
	if not _held_item.is_empty() and String(_held_item["id"]) == id:
		_held_item = {}
	selected_id = "pistol_9mm"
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
		if String(hit.get("category", "")) == "heal":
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
	var it := get_item_by_id(selected_id)
	if it.is_empty() or bool(it.get("equipped", false)) or String(it.get("category", "")) == "key":
		return
	for i in range(items.size()):
		if String(items[i]["id"]) == selected_id:
			items.remove_at(i)
			break
	_held_item = {}
	selected_id = "pistol_9mm"
	play_ui_click.emit(0.78)
	if grid_canvas:
		grid_canvas.queue_redraw()
	_refresh_inspector()


func _refresh_inspector() -> void:
	if not lbl_insp_name:
		return
	var used := get_used_cells()
	var total := GRID_COLS * GRID_ROWS
	if lbl_case_cap:
		lbl_case_cap.text = "ESPAÇO: %d/%d" % [used, total]
		lbl_case_cap.add_theme_color_override("font_color", Color("#f87171") if used >= total - 2 else Color("#93c5fd"))

	var it := _held_item if not _held_item.is_empty() else get_item_by_id(selected_id)
	if it.is_empty() and items.size() > 0:
		it = items[0]
		selected_id = String(it["id"])
	if it.is_empty():
		lbl_insp_name.text = "Maleta vazia"
		lbl_insp_meta.text = "—"
		lbl_insp_desc.text = ""
		return

	var dims := get_item_dims(it, bool(it["rotated"]))
	var cells := dims.x * dims.y
	var cat := String(it.get("category", "gear"))
	var tag := "EQUIPADO" if bool(it.get("equipped", false)) else ("CURA" if cat == "heal" else ("MUNIÇÃO" if cat == "ammo" else ("CHAVE" if cat == "key" else "ARMA")))
	lbl_insp_name.text = String(it["name"])
	lbl_insp_meta.text = "%d×%d (%d espaços) • %s" % [dims.x, dims.y, cells, tag]
	lbl_insp_desc.text = String(it.get("desc", ""))

	btn_use.disabled = (cat != "heal") or _is_dead or (_hp >= _max_hp)
	btn_move.text = "CANCELAR" if not _held_item.is_empty() else "MOVER"
	btn_discard.disabled = bool(it.get("equipped", false)) or (cat == "key")

	if lbl_insp_ecg:
		var st := "MORTA (0/3)" if _is_dead else ("PERIGO (1/3)" if _hp == 1 else ("ATENÇÃO (2/3)" if _hp == 2 else "SAUDÁVEL (3/3)"))
		lbl_insp_ecg.text = "Miriam: %s  •  Reserva 9mm: %d" % [st, get_total_reserve_ammo()]
		lbl_insp_ecg.add_theme_color_override("font_color", Color("#f87171") if _hp <= 1 else (Color("#f59e0b") if _hp == 2 else Color("#34d399")))


# ==============================================================================
# ABERTURA / FECHAMENTO DA MALETA E SINCRONIZACAO DA HUD EM TEMPO REAL
# ==============================================================================

func open_case() -> void:
	if is_open:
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
		lbl_hint.visible = false


func reset_visual_feedback() -> void:
	clear_notice()
	_damage_flash_alpha = 0.0
	if damage_flash:
		damage_flash.color = Color(0.62, 0.04, 0.06, 0.0)


func show_notice(msg: String, duration: float = 2.0, force: bool = false) -> void:
	var now := Time.get_ticks_msec()
	if (not force) and (now - _last_notice_msec < 600) and lbl_hint and lbl_hint.text == msg:
		return
	_last_notice_msec = now
	if lbl_hint:
		lbl_hint.text = msg
		lbl_hint.visible = true
	_hint_timer = duration


func trigger_damage_flash(alpha: float) -> void:
	_damage_flash_alpha = maxf(_damage_flash_alpha, alpha)


func set_death_banner_visible(vis: bool) -> void:
	if death_banner:
		death_banner.visible = vis


func sync_hud_state(
	delta: float,
	mode_str: String,
	pose_str: String,
	hp_val: int,
	max_hp_val: int,
	dead: bool,
	mag_ammo: int,
	mag_max: int,
	focus_val: float,
	aiming: bool,
	z_hp: int,
	z_max_hp: int,
	z_dead: bool
) -> void:
	var hp_or_dead_changed := (_hp != hp_val) or (_is_dead != dead) or (_mag_ammo != mag_ammo)
	_hp = hp_val
	_max_hp = max_hp_val
	_is_dead = dead
	_mag_ammo = mag_ammo
	_mag_size = mag_max
	_aim_focus = focus_val
	_is_aiming = aiming
	_zombie_hp = z_hp
	_zombie_max_hp = z_max_hp
	_zombie_dead = z_dead
	_mode_label = mode_str
	_pose_label = pose_str
	if is_open and hp_or_dead_changed:
		_refresh_inspector()
		if grid_canvas:
			grid_canvas.queue_redraw()

	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0 and lbl_hint:
			lbl_hint.visible = false

	if damage_flash:
		var base_blood := 0.16 if _is_dead else (0.09 if _hp == 1 else (0.035 if _hp == 2 else 0.0))
		_damage_flash_alpha = move_toward(_damage_flash_alpha, base_blood, 1.4 * delta)
		damage_flash.color = Color(0.62, 0.04, 0.06, _damage_flash_alpha)

	if lbl_mode:
		lbl_mode.text = _mode_label
	if lbl_pose_top:
		lbl_pose_top.text = "Pose: %s" % _pose_label
	if ecg_widget:
		ecg_widget.hp = 0 if _is_dead else _hp
		ecg_widget.max_hp = _max_hp
	if lbl_ammo_big:
		lbl_ammo_big.text = "%02d" % _mag_ammo
		lbl_ammo_big.add_theme_color_override("font_color", Color("#f87171") if _mag_ammo == 0 else Color("#f8fafc"))
	if lbl_ammo_reserve:
		lbl_ammo_reserve.text = "/ %d" % get_total_reserve_ammo()
	if lbl_zombie_mini:
		lbl_zombie_mini.text = "Zumbi: ABATIDO" if _zombie_dead else "Zumbi: HP %d/%d" % [_zombie_hp, _zombie_max_hp]
	if focus_bar_fill and lbl_focus_tag:
		var w_px := int(round(clampf(_aim_focus, 0.0, 1.0) * 94.0)) if _is_aiming else 0
		focus_bar_fill.custom_minimum_size = Vector2(w_px, 8)
		if _is_aiming and _aim_focus >= 0.90:
			focus_bar_fill.color = Color("#ef4444")
			lbl_focus_tag.text = "CRÍT!"
			lbl_focus_tag.add_theme_color_override("font_color", Color("#f87171"))
		elif _is_aiming:
			focus_bar_fill.color = Color("#f59e0b").lerp(Color("#fde047"), _aim_focus)
			lbl_focus_tag.text = "FOCO"
			lbl_focus_tag.add_theme_color_override("font_color", Color("#fde047"))
		else:
			focus_bar_fill.color = Color("#475569")
			lbl_focus_tag.text = "FOCO"
			lbl_focus_tag.add_theme_color_override("font_color", Color("#94a3b8"))


func run_inventory_self_check() -> Dictionary:
	"""Testa deterministicamente encaixe, rotacao 90 deg, colisao, cancelar-restaurar (ERR-009) e consumo de municao."""
	reset_case_defaults()
	var ammo_before := get_total_reserve_ammo()
	var pulled := consume_reserve_ammo(6)
	var ammo_ok := (pulled == 6) and (get_total_reserve_ammo() == ammo_before - 6)

	var knife := get_item_by_id("combat_knife")
	var orig_x := int(knife["x"])
	var orig_y := int(knife["y"])
	var orig_rot := bool(knife["rotated"])
	# Tenta mover faca para (0, 3) rotacionada 3x1 (espaco livre na ultima linha!)
	var can_fit_bottom := can_place(knife, 0, 3, true, "combat_knife")
	var blocks_overlap := not can_place(knife, 0, 0, true, "combat_knife")
	# Testa ERR-009: pegar, girar e cancelar deve restaurar estado original intacto!
	pick_up_item(knife)
	rotate_active_item()
	cancel_held_item()
	var cancel_restored := (int(knife["x"]) == orig_x) and (int(knife["y"]) == orig_y) and (bool(knife["rotated"]) == orig_rot) and _held_item.is_empty()

	reset_case_defaults()
	return {
		"grid_size": "%dx%d" % [GRID_COLS, GRID_ROWS],
		"item_count": items.size(),
		"used_cells": get_used_cells(),
		"ammo_consume_ok": ammo_ok,
		"can_fit_rotated_ok": can_fit_bottom,
		"blocks_overlap_ok": blocks_overlap,
		"cancel_restore_ok": cancel_restored,
		"all_ok": ammo_ok and can_fit_bottom and blocks_overlap and cancel_restored,
	}
