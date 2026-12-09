extends Control
class_name CharacterEditorPS1

## Editor Visual 3D da Personagem (Miriam) — Limiar 2
## Permite ajustar ao vivo braços/ossos por animação, encaixe de armas/coldres e física anti-gelo,
## testar WASD/corrida no próprio estúdio e salvar direto em res://assets/data/character_overrides.json.

const ANIM_LABELS: Dictionary = {
	"Idle_Female": "Parada (Pistola)",
	"Walk_Female": "Andando (Pistola)",
	"Run_Female": "Correndo (Pistola)",
	"Crouch_Idle": "Agachada Parada (Pistola)",
	"Crouch_Walk": "Agachada Andando (Pistola)",
	"Aim_Idle": "Mirando Parada (Pistola)",
	"Pistol_Walk": "Mirando Andando (Pistola)",
	"Crouch_Pistol_Aim": "Mirando Agachada (Pistola)",
	"Crouch_Pistol_Walk": "Mirando Andando Agachada",
	"LongGun_Idle": "Parada (Rifle / Escopeta)",
	"LongGun_Walk": "Andando (Rifle / Escopeta)",
	"LongGun_Run": "Correndo (Rifle / Escopeta)",
	"LongGun_Aim": "Mirando (Rifle / Escopeta)",
	"LongGun_Aim_Walk": "Mirando Andando (Rifle/Esc.)",
	"Crouch_LongGun_Idle": "Agachada (Rifle / Escopeta)",
	"Crouch_LongGun_Walk": "Agachada Andando (Rifle/Esc.)",
	"Crouch_LongGun_Aim": "Agachada Mirando (Rifle/Esc.)",
	"Knife_Idle": "Parada (Faca de Combate)",
	"Knife_Slash_1": "Golpe de Faca 1",
	"Knife_Slash_2": "Golpe de Faca 2",
	"Crouch_Knife_Idle": "Agachada Parada (Faca)",
	"Crouch_Knife_Slash": "Agachada Golpe (Faca)",
	"Reload_Pistol": "Recarregando",
	"Grab_Struggle": "Agarrão do Zumbi",
	"Shove_Push": "Empurrão no Zumbi",
	"Death_Fall": "Morte (Queda no Chão)",
	"Shoot_Recoil": "Recuo de Disparo (Pistola)",
	"LongGun_Recoil": "Recuo de Disparo (Rifle/Esc.)",
	"Hit_Bite": "Reação de Mordida",
	"Aim_Turn_Left": "Girando Mira Esq. (Pistola)",
	"Aim_Turn_Right": "Girando Mira Dir. (Pistola)",
	"Crouch_Turn_Left": "Girando Agachada Esq. (Pistola)",
	"Crouch_Turn_Right": "Girando Agachada Dir. (Pistola)",
	"LongGun_Turn_Left": "Girando Mira Esq. (Rifle/Esc.)",
	"LongGun_Turn_Right": "Girando Mira Dir. (Rifle/Esc.)",
	"Crouch_LongGun_Aim_Walk": "Agachada Mirando Andando (Rifle/Esc.)",
	"Crouch_LongGun_Turn_Left": "Girando Agachada Esq. (Rifle/Esc.)",
	"Crouch_LongGun_Turn_Right": "Girando Agachada Dir. (Rifle/Esc.)",
}

const ANIM_PRIORITY: Array[String] = [
	"Idle_Female", "Walk_Female", "Run_Female",
	"Crouch_Idle", "Crouch_Walk",
	"Aim_Idle", "Pistol_Walk", "Crouch_Pistol_Aim",
	"LongGun_Idle", "LongGun_Walk", "LongGun_Run", "LongGun_Aim",
	"Crouch_LongGun_Idle", "Crouch_LongGun_Aim",
	"Knife_Idle", "Knife_Slash_1", "Knife_Slash_2",
	"Crouch_Knife_Idle", "Crouch_Knife_Slash",
	"Reload_Pistol", "Grab_Struggle", "Shove_Push", "Death_Fall",
]

const EQUIP_ITEMS: Array = [
	{"key": "glock", "label": "Pistola (Mão)", "weapon": "glock"},
	{"key": "rifle", "label": "Rifle M4 (Mão)", "weapon": "rifle"},
	{"key": "shotgun", "label": "Escopeta (Mão)", "weapon": "shotgun"},
	{"key": "combat_knife", "label": "Faca (Mão)", "weapon": "combat_knife"},
	{"key": "flashlight", "label": "Lanterna (Mão)", "weapon": "glock"},
	{"key": "back_holster", "label": "Coldre Costas", "weapon": "glock"},
	{"key": "belt_pistol", "label": "Coldre Cinto Dir.", "weapon": "rifle"},
	{"key": "belt_knife", "label": "Bainha Faca", "weapon": "glock"},
]

const MOVE_SPECS: Array = [
	{"key": "walk_speed", "label": "Velocidade Andando (m/s)", "min": 1.2, "max": 3.5, "step": 0.05},
	{"key": "run_speed", "label": "Velocidade Correndo (m/s)", "min": 2.5, "max": 6.0, "step": 0.05},
	{"key": "crouch_speed", "label": "Velocidade Agachada (m/s)", "min": 0.8, "max": 2.4, "step": 0.05},
	{"key": "accel", "label": "Arrancada / Aceleração", "min": 8.0, "max": 35.0, "step": 0.5},
	{"key": "decel", "label": "Frenagem ao Parar", "min": 12.0, "max": 45.0, "step": 0.5},
	{"key": "turn_speed", "label": "Velocidade de Giro", "min": 8.0, "max": 30.0, "step": 0.5},
	{"key": "turn_traction", "label": "Tração Anti-Gelo (Troca Dir.)", "min": 15.0, "max": 60.0, "step": 1.0},
]

var vp_container: SubViewportContainer
var sub_vp: SubViewport
var studio_root: Node3D
var camera: Camera3D
var player: PlayerPS1
var joint_marker: MeshInstance3D

# Estado da câmera orbital do estúdio (inicia no ângulo exato 3/4 do jogo!)
var _cam_yaw: float = 0.7854
var _cam_pitch: float = 0.62
var _cam_dist: float = 3.45
var _cam_target_y: float = 0.96
var _orbit_dragging: bool = false
var _pan_dragging: bool = false
var _last_mouse: Vector2 = Vector2.ZERO

# Estado de edição
var _data: Dictionary = {}
var _anim_names: Array[String] = []
var _selected_anim: String = "Idle_Female"
var _selected_bone: String = "RightArm"
var _selected_equip: String = "glock"
var _playing: bool = true
var _play_speed: float = 1.0
var _anim_time: float = 0.0
var _show_joint_marker: bool = false
var _test_play_mode: bool = false
var _syncing_ui: bool = false
var _status_timer: float = 0.0
var _capture_shot_path: String = ""
var _capture_anim_name: String = ""

# Referências UI
var lbl_status: Label
var anim_opt: OptionButton
var timeline_slider: HSlider
var lbl_time: Label
var btn_play: Button
var btn_test_wasd: Button
var btn_marker_toggle: CheckButton
var bone_buttons: Dictionary = {}
var equip_buttons: Dictionary = {}
var weapon_buttons: Dictionary = {}
var bone_sliders: Array[HSlider] = []
var bone_val_labels: Array[Label] = []
var eq_pos_sliders: Array[HSlider] = []
var eq_pos_labels: Array[Label] = []
var eq_rot_sliders: Array[HSlider] = []
var eq_rot_labels: Array[Label] = []
var move_sliders: Dictionary = {}
var move_val_labels: Dictionary = {}
var lbl_test_hint: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var user_args := OS.get_cmdline_user_args()
	for i in range(user_args.size()):
		if user_args[i] == "--capture-editor" and i + 1 < user_args.size():
			_capture_shot_path = user_args[i + 1]
		elif user_args[i] == "--capture-anim" and i + 1 < user_args.size():
			_capture_anim_name = user_args[i + 1]

	_build_ui_and_viewport()
	_build_studio_world()
	_data = player.load_character_overrides(true)
	_populate_animation_list()
	_set_camera_preset("game_34")
	_select_bone("RightArm")
	_select_equip("glock")
	_sync_move_sliders_from_data()
	_apply_live_pose()
	_show_status("Pronto! Arraste Miriam com o mouse, ajuste os sliders e clique em SALVAR NO JOGO.", Color("#a7f3d0"))

	if _capture_shot_path != "":
		call_deferred("_run_editor_capture")


func _make_style(bg: Color, border: Color, radius: int = 5, bw: int = 1, pad_h: int = 10, pad_v: int = 7) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _style_btn(btn: Button, accent: bool = false, compact: bool = false) -> void:
	var ph := 8 if compact else 11
	var pv := 4 if compact else 6
	if accent:
		btn.add_theme_stylebox_override("normal", _make_style(Color("#3a2b10"), Color("#e8be63"), 4, 2, ph, pv))
		btn.add_theme_stylebox_override("hover", _make_style(Color("#523c16"), Color("#fde047"), 4, 2, ph, pv))
		btn.add_theme_stylebox_override("pressed", _make_style(Color("#2a1e0a"), Color("#f5c249"), 4, 2, ph, pv))
		btn.add_theme_color_override("font_color", Color("#fef3c7"))
	else:
		btn.add_theme_stylebox_override("normal", _make_style(Color("#141c27"), Color("#334459"), 4, 1, ph, pv))
		btn.add_theme_stylebox_override("hover", _make_style(Color("#1d2838"), Color("#6b83a1"), 4, 1, ph, pv))
		btn.add_theme_stylebox_override("pressed", _make_style(Color("#243347"), Color("#e8be63"), 4, 2, ph, pv))
		btn.add_theme_color_override("font_color", Color("#e2e8f0"))
	btn.add_theme_font_size_override("font_size", 11 if compact else 12)


func _set_btn_active(btn: Button, active: bool) -> void:
	if active:
		btn.add_theme_stylebox_override("normal", _make_style(Color("#243247"), Color("#e8be63"), 4, 2, 8, 5))
		btn.add_theme_color_override("font_color", Color("#fef3c7"))
	else:
		_style_btn(btn, false, true)


func _build_ui_and_viewport() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#0a0e14")
	add_child(bg)

	var main_row := HBoxContainer.new()
	main_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_row.add_theme_constant_override("separation", 8)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)
	margin.add_child(main_row)

	# === COLUNA ESQUERDA: PALCO 3D INTERATIVO + TIMELINE ===
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 2.05
	left_col.add_theme_constant_override("separation", 6)
	main_row.add_child(left_col)

	# Barra superior do palco: presets de câmera
	var cam_bar_panel := PanelContainer.new()
	cam_bar_panel.add_theme_stylebox_override("panel", _make_style(Color("#101620"), Color("#29374a"), 5, 1, 8, 5))
	left_col.add_child(cam_bar_panel)
	var cam_bar := HBoxContainer.new()
	cam_bar.add_theme_constant_override("separation", 5)
	cam_bar_panel.add_child(cam_bar)

	var lbl_cam := Label.new()
	lbl_cam.text = "CÂMERA:"
	lbl_cam.add_theme_font_size_override("font_size", 11)
	lbl_cam.add_theme_color_override("font_color", Color("#d9a94c"))
	cam_bar.add_child(lbl_cam)

	for cp in [
		["game_34", "3/4 do Jogo"],
		["front", "Frente"],
		["right", "Lado Dir."],
		["left", "Lado Esq."],
		["back", "Costas"],
		["hands", "Close Mãos"],
	]:
		var b := Button.new()
		b.text = String(cp[1])
		_style_btn(b, false, true)
		var pid: String = String(cp[0])
		b.pressed.connect(func(): _set_camera_preset(pid))
		cam_bar.add_child(b)

	var sp_cam := Control.new()
	sp_cam.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cam_bar.add_child(sp_cam)

	btn_marker_toggle = CheckButton.new()
	btn_marker_toggle.text = "Ponto no Osso"
	btn_marker_toggle.button_pressed = false
	btn_marker_toggle.add_theme_font_size_override("font_size", 11)
	btn_marker_toggle.toggled.connect(func(v: bool):
		_show_joint_marker = v
		if joint_marker:
			joint_marker.visible = v and (not _test_play_mode)
	)
	cam_bar.add_child(btn_marker_toggle)

	# Moldura do SubViewport 3D
	var vp_frame := PanelContainer.new()
	vp_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.add_theme_stylebox_override("panel", _make_style(Color("#070a10"), Color("#334459"), 5, 1, 2, 2))
	left_col.add_child(vp_frame)

	vp_container = SubViewportContainer.new()
	vp_container.stretch = true
	vp_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_container.gui_input.connect(_on_viewport_gui_input)
	vp_frame.add_child(vp_container)

	sub_vp = SubViewport.new()
	sub_vp.own_world_3d = true
	sub_vp.handle_input_locally = false
	sub_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp_container.add_child(sub_vp)

	# Barra inferior: Timeline + Arma na mão + Testar WASD
	var bottom_panel := PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", _make_style(Color("#101620"), Color("#29374a"), 5, 1, 10, 7))
	left_col.add_child(bottom_panel)
	var bot_v := VBoxContainer.new()
	bot_v.add_theme_constant_override("separation", 6)
	bottom_panel.add_child(bot_v)

	# Linha 1: Play / Pause / Timeline / Velocidade
	var play_row := HBoxContainer.new()
	play_row.add_theme_constant_override("separation", 6)
	bot_v.add_child(play_row)

	btn_play = Button.new()
	btn_play.text = "⏸ Pausar"
	btn_play.custom_minimum_size = Vector2(86, 0)
	_style_btn(btn_play, false, true)
	btn_play.pressed.connect(func():
		_playing = not _playing
		btn_play.text = "⏸ Pausar" if _playing else "▶ Tocar"
	)
	play_row.add_child(btn_play)

	for spd_pair in [[0.25, "0.25×"], [0.5, "0.5×"], [1.0, "1×"]]:
		var bs := Button.new()
		bs.text = String(spd_pair[1])
		_style_btn(bs, false, true)
		var sv: float = float(spd_pair[0])
		bs.pressed.connect(func(): _play_speed = sv)
		play_row.add_child(bs)

	timeline_slider = HSlider.new()
	timeline_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline_slider.min_value = 0.0
	timeline_slider.max_value = 1.0
	timeline_slider.step = 0.005
	timeline_slider.value_changed.connect(func(v: float):
		if not _syncing_ui:
			_playing = false
			btn_play.text = "▶ Tocar"
			_anim_time = v
			_apply_live_pose()
	)
	play_row.add_child(timeline_slider)

	lbl_time = Label.new()
	lbl_time.text = "0.00s"
	lbl_time.custom_minimum_size = Vector2(54, 0)
	lbl_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_time.add_theme_font_size_override("font_size", 11)
	lbl_time.add_theme_color_override("font_color", Color("#94a3b8"))
	play_row.add_child(lbl_time)

	# Linha 2: Arma na mão + Lanterna + Botão Testar WASD
	var gear_row := HBoxContainer.new()
	gear_row.add_theme_constant_override("separation", 5)
	bot_v.add_child(gear_row)

	var lbl_w := Label.new()
	lbl_w.text = "ARMA:"
	lbl_w.add_theme_font_size_override("font_size", 11)
	lbl_w.add_theme_color_override("font_color", Color("#d9a94c"))
	gear_row.add_child(lbl_w)

	for wp in [
		["glock", "Pistola"],
		["rifle", "Rifle M4"],
		["shotgun", "Escopeta"],
		["combat_knife", "Faca"],
		["", "Nenhuma"],
	]:
		var bw := Button.new()
		bw.text = String(wp[1])
		_style_btn(bw, false, true)
		var wid: String = String(wp[0])
		bw.pressed.connect(func(): _equip_preview_weapon(wid))
		gear_row.add_child(bw)
		weapon_buttons[wid] = bw

	var btn_fl := Button.new()
	btn_fl.text = "Lanterna"
	_style_btn(btn_fl, false, true)
	btn_fl.pressed.connect(func():
		if player:
			player.toggle_flashlight()
			_apply_live_pose()
	)
	gear_row.add_child(btn_fl)

	var sp_g := Control.new()
	sp_g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_row.add_child(sp_g)

	btn_test_wasd = Button.new()
	btn_test_wasd.text = "🎮 Testar WASD / Correr Aqui"
	_style_btn(btn_test_wasd, true, true)
	btn_test_wasd.pressed.connect(_toggle_test_play_mode)
	gear_row.add_child(btn_test_wasd)

	lbl_test_hint = Label.new()
	lbl_test_hint.text = "Dica: Arraste o mouse na Miriam para girar 360° • Scroll dá zoom • Botão direito sobe/desce a câmera"
	lbl_test_hint.add_theme_font_size_override("font_size", 11)
	lbl_test_hint.add_theme_color_override("font_color", Color("#8fa3bc"))
	bot_v.add_child(lbl_test_hint)

	# === COLUNA DIREITA: PAINEL DE CONTROLES (3 ABAS) ===
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(410, 0)
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	right_panel.add_theme_stylebox_override("panel", _make_style(Color("#101620"), Color("#334459"), 6, 1, 10, 10))
	main_row.add_child(right_panel)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_v)

	# Cabeçalho + Botões Salvar / Restaurar sempre visíveis
	var title := Label.new()
	title.text = "EDITOR VISUAL DA MIRIAM 3D"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("#f1e4cc"))
	right_v.add_child(title)

	var top_actions := HBoxContainer.new()
	top_actions.add_theme_constant_override("separation", 6)
	right_v.add_child(top_actions)

	var btn_save := Button.new()
	btn_save.text = "💾 SALVAR NO JOGO"
	btn_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_btn(btn_save, true, false)
	btn_save.pressed.connect(_on_save_pressed)
	top_actions.add_child(btn_save)

	var btn_restore := Button.new()
	btn_restore.text = "↺ Restaurar Padrão"
	_style_btn(btn_restore, false, false)
	btn_restore.pressed.connect(_on_restore_defaults_pressed)
	top_actions.add_child(btn_restore)

	lbl_status = Label.new()
	lbl_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_status.add_theme_font_size_override("font_size", 11)
	lbl_status.add_theme_color_override("font_color", Color("#a7f3d0"))
	right_v.add_child(lbl_status)

	# Abas
	var tabs := TabContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_stylebox_override("panel", _make_style(Color("#0c1119"), Color("#29374a"), 5, 1, 8, 8))
	tabs.add_theme_stylebox_override("tab_selected", _make_style(Color("#1f2c3d"), Color("#d9a94c"), 4, 1, 10, 5))
	tabs.add_theme_stylebox_override("tab_unselected", _make_style(Color("#101620"), Color("#243040"), 4, 1, 10, 5))
	tabs.add_theme_font_size_override("font_size", 11)
	right_v.add_child(tabs)

	tabs.add_child(_build_tab_poses())
	tabs.add_child(_build_tab_equipment())
	tabs.add_child(_build_tab_movement())
	tabs.set_tab_title(0, "1. Poses & Braços")
	tabs.set_tab_title(1, "2. Armas & Coldres")
	tabs.set_tab_title(2, "3. Movimento")


func _build_tab_poses() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "1. Poses & Braços"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)

	var l_anim := Label.new()
	l_anim.text = "1. Escolha a Animação:"
	l_anim.add_theme_font_size_override("font_size", 12)
	l_anim.add_theme_color_override("font_color", Color("#d9a94c"))
	box.add_child(l_anim)

	anim_opt = OptionButton.new()
	anim_opt.add_theme_font_size_override("font_size", 12)
	anim_opt.item_selected.connect(func(idx: int):
		if idx >= 0 and idx < _anim_names.size():
			_select_animation(_anim_names[idx])
	)
	box.add_child(anim_opt)

	var l_bone := Label.new()
	l_bone.text = "2. Clique no Osso que quer ajustar:"
	l_bone.add_theme_font_size_override("font_size", 12)
	l_bone.add_theme_color_override("font_color", Color("#d9a94c"))
	box.add_child(l_bone)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	box.add_child(grid)

	for eb in PlayerPS1.EDITABLE_BONES:
		var k: String = String(eb["key"])
		var lbl: String = String(eb["label"])
		var bb := Button.new()
		bb.text = lbl
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_btn(bb, false, true)
		bb.pressed.connect(func(): _select_bone(k))
		grid.add_child(bb)
		bone_buttons[k] = bb

	var l_rot := Label.new()
	l_rot.text = "3. Arraste os controles (em graus):"
	l_rot.add_theme_font_size_override("font_size", 12)
	l_rot.add_theme_color_override("font_color", Color("#d9a94c"))
	box.add_child(l_rot)

	var axis_names := [
		"Frente / Trás (X)",
		"Girar Dentro / Fora (Y)",
		"Abaixar / Abrir Lateral (Z)",
	]
	bone_sliders.clear()
	bone_val_labels.clear()
	for ai in range(3):
		var row_v := VBoxContainer.new()
		row_v.add_theme_constant_override("separation", 2)
		box.add_child(row_v)

		var hdr := HBoxContainer.new()
		row_v.add_child(hdr)
		var al := Label.new()
		al.text = axis_names[ai]
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		al.add_theme_font_size_override("font_size", 11)
		al.add_theme_color_override("font_color", Color("#cbd5e1"))
		hdr.add_child(al)

		var vl := Label.new()
		vl.text = "0.0°"
		vl.custom_minimum_size = Vector2(54, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.add_theme_font_size_override("font_size", 11)
		vl.add_theme_color_override("font_color", Color("#fde68a"))
		hdr.add_child(vl)
		bone_val_labels.append(vl)

		var s_row := HBoxContainer.new()
		s_row.add_theme_constant_override("separation", 5)
		row_v.add_child(s_row)

		var sl := HSlider.new()
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.min_value = -90.0
		sl.max_value = 90.0
		sl.step = 0.5
		sl.value = 0.0
		var axis_idx := ai
		sl.value_changed.connect(func(v: float):
			if not _syncing_ui:
				_set_current_bone_axis(axis_idx, v)
		)
		s_row.add_child(sl)
		bone_sliders.append(sl)

		var b0 := Button.new()
		b0.text = "↺"
		b0.tooltip_text = "Zerar este eixo (0°)"
		b0.custom_minimum_size = Vector2(28, 0)
		_style_btn(b0, false, true)
		b0.pressed.connect(func():
			bone_sliders[axis_idx].value = 0.0
		)
		s_row.add_child(b0)

	var sep := HSeparator.new()
	box.add_child(sep)

	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 6)
	box.add_child(q_row)

	var b_zero_bone := Button.new()
	b_zero_bone.text = "Zerar Este Osso"
	b_zero_bone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_btn(b_zero_bone, false, true)
	b_zero_bone.pressed.connect(_on_zero_current_bone)
	q_row.add_child(b_zero_bone)

	var b_zero_anim := Button.new()
	b_zero_anim.text = "Zerar Animação Atual"
	b_zero_anim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_btn(b_zero_anim, false, true)
	b_zero_anim.pressed.connect(_on_zero_current_anim)
	q_row.add_child(b_zero_anim)

	var b_copy_stand := Button.new()
	b_copy_stand.text = "📋 Copiar Braços → Parada + Andar + Correr"
	_style_btn(b_copy_stand, false, true)
	b_copy_stand.pressed.connect(func():
		_copy_arm_offsets_to(["Idle_Female", "Walk_Female", "Run_Female"])
	)
	box.add_child(b_copy_stand)

	var b_copy_crouch := Button.new()
	b_copy_crouch.text = "📋 Copiar Braços → Agachada (Parada + Andar)"
	_style_btn(b_copy_crouch, false, true)
	b_copy_crouch.pressed.connect(func():
		_copy_arm_offsets_to(["Crouch_Idle", "Crouch_Walk"])
	)
	box.add_child(b_copy_crouch)

	return scroll


func _build_tab_equipment() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "2. Armas & Coldres"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 7)
	scroll.add_child(box)

	var l1 := Label.new()
	l1.text = "Escolha a Arma, Lanterna ou Coldre:"
	l1.add_theme_font_size_override("font_size", 12)
	l1.add_theme_color_override("font_color", Color("#d9a94c"))
	box.add_child(l1)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	box.add_child(grid)

	for it in EQUIP_ITEMS:
		var k: String = String(it["key"])
		var b := Button.new()
		b.text = String(it["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_btn(b, false, true)
		b.pressed.connect(func(): _select_equip(k))
		grid.add_child(b)
		equip_buttons[k] = b

	var l2 := Label.new()
	l2.text = "Posição (em centímetros):"
	l2.add_theme_font_size_override("font_size", 12)
	l2.add_theme_color_override("font_color", Color("#d9a94c"))
	box.add_child(l2)

	eq_pos_sliders.clear()
	eq_pos_labels.clear()
	var p_names := ["Esquerda / Direita (X)", "Baixo / Cima (Y)", "Trás / Frente (Z)"]
	for pi in range(3):
		var r := VBoxContainer.new()
		r.add_theme_constant_override("separation", 2)
		box.add_child(r)
		var h := HBoxContainer.new()
		r.add_child(h)
		var al := Label.new()
		al.text = p_names[pi]
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		al.add_theme_font_size_override("font_size", 11)
		h.add_child(al)
		var vl := Label.new()
		vl.text = "0.0 cm"
		vl.custom_minimum_size = Vector2(58, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.add_theme_font_size_override("font_size", 11)
		vl.add_theme_color_override("font_color", Color("#fde68a"))
		h.add_child(vl)
		eq_pos_labels.append(vl)

		var sl := HSlider.new()
		sl.min_value = -15.0
		sl.max_value = 15.0
		sl.step = 0.2
		var idx := pi
		sl.value_changed.connect(func(v: float):
			if not _syncing_ui:
				_set_current_equip_val("pos", idx, v / 100.0)
		)
		r.add_child(sl)
		eq_pos_sliders.append(sl)

	var l3 := Label.new()
	l3.text = "Rotação (em graus):"
	l3.add_theme_font_size_override("font_size", 12)
	l3.add_theme_color_override("font_color", Color("#d9a94c"))
	box.add_child(l3)

	eq_rot_sliders.clear()
	eq_rot_labels.clear()
	var r_names := ["Inclinar (X)", "Girar (Y)", "Tombar (Z)"]
	for ri in range(3):
		var r := VBoxContainer.new()
		r.add_theme_constant_override("separation", 2)
		box.add_child(r)
		var h := HBoxContainer.new()
		r.add_child(h)
		var al := Label.new()
		al.text = r_names[ri]
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		al.add_theme_font_size_override("font_size", 11)
		h.add_child(al)
		var vl := Label.new()
		vl.text = "0.0°"
		vl.custom_minimum_size = Vector2(58, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.add_theme_font_size_override("font_size", 11)
		vl.add_theme_color_override("font_color", Color("#fde68a"))
		h.add_child(vl)
		eq_rot_labels.append(vl)

		var sl := HSlider.new()
		sl.min_value = -60.0
		sl.max_value = 60.0
		sl.step = 0.5
		var idx := ri
		sl.value_changed.connect(func(v: float):
			if not _syncing_ui:
				_set_current_equip_val("rot", idx, v)
		)
		r.add_child(sl)
		eq_rot_sliders.append(sl)

	var b_z := Button.new()
	b_z.text = "Zerar Item Atual"
	_style_btn(b_z, false, true)
	b_z.pressed.connect(func():
		var eq: Dictionary = _data.get("equipment", {})
		eq.erase(_selected_equip)
		_data["equipment"] = eq
		player.apply_overrides_dict(_data)
		_sync_equip_sliders_from_data()
		_apply_live_pose()
		_show_status("Item zerado para o padrão.", Color("#fde68a"))
	)
	box.add_child(b_z)

	return scroll


func _build_tab_movement() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "3. Movimento"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)

	var intro := Label.new()
	intro.text = "Ajuste a resposta da Miriam ao andar, correr e inverter direção. Clique em '🎮 Testar WASD' embaixo para sentir na hora!"
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 11)
	intro.add_theme_color_override("font_color", Color("#94a3b8"))
	box.add_child(intro)

	move_sliders.clear()
	move_val_labels.clear()
	for spec in MOVE_SPECS:
		var k: String = String(spec["key"])
		var r := VBoxContainer.new()
		r.add_theme_constant_override("separation", 2)
		box.add_child(r)

		var h := HBoxContainer.new()
		r.add_child(h)
		var al := Label.new()
		al.text = String(spec["label"])
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		al.add_theme_font_size_override("font_size", 11)
		h.add_child(al)

		var vl := Label.new()
		vl.text = "0.0"
		vl.custom_minimum_size = Vector2(54, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.add_theme_font_size_override("font_size", 11)
		vl.add_theme_color_override("font_color", Color("#fde68a"))
		h.add_child(vl)
		move_val_labels[k] = vl

		var sl := HSlider.new()
		sl.min_value = float(spec["min"])
		sl.max_value = float(spec["max"])
		sl.step = float(spec["step"])
		sl.value_changed.connect(func(v: float):
			if not _syncing_ui:
				_data["movement"][k] = v
				move_val_labels[k].text = "%.2f" % v
				player.apply_overrides_dict(_data)
		)
		r.add_child(sl)
		move_sliders[k] = sl

	var b_rm := Button.new()
	b_rm.text = "Restaurar Movimento Padrão Anti-Gelo"
	_style_btn(b_rm, false, true)
	b_rm.pressed.connect(func():
		_data["movement"] = player.get_default_overrides()["movement"]
		player.apply_overrides_dict(_data)
		_sync_move_sliders_from_data()
		_show_status("Movimento anti-gelo restaurado.", Color("#fde68a"))
	)
	box.add_child(b_rm)

	return scroll


func _build_studio_world() -> void:
	studio_root = Node3D.new()
	studio_root.name = "StudioWorld"
	sub_vp.add_child(studio_root)

	# Ambiente escuro industrial (combina com o depósito do jogo!)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0c111a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#5a6c85")
	env.ambient_light_energy = 0.72
	var we := WorldEnvironment.new()
	we.environment = env
	studio_root.add_child(we)

	# Iluminação 3 pontos nítida para enxergar braços, mãos e armas sem sombra escura demais
	var key_l := DirectionalLight3D.new()
	key_l.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	key_l.light_color = Color("#ffe7c2")
	key_l.light_energy = 1.45
	key_l.shadow_enabled = true
	studio_root.add_child(key_l)

	var fill_l := DirectionalLight3D.new()
	fill_l.rotation_degrees = Vector3(-26.0, -135.0, 0.0)
	fill_l.light_color = Color("#7ea6d8")
	fill_l.light_energy = 0.65
	studio_root.add_child(fill_l)

	# Piso quadriculado industrial 14x14m com colisão sólida para testar WASD/corrida
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(14.0, 0.4, 14.0)
	floor_col.shape = fbox
	floor_col.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(floor_col)
	studio_root.add_child(floor_body)

	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14.0, 14.0)
	floor_mesh.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("#18202c")
	fmat.roughness = 0.85
	floor_mesh.material_override = fmat
	studio_root.add_child(floor_mesh)

	# Grade métrica 1x1m no piso (ajuda a ver claramente que os pés NÃO deslizam!)
	var grid_imm := ImmediateMesh.new()
	var grid_mi := MeshInstance3D.new()
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.vertex_color_use_as_albedo = true
	grid_mi.mesh = grid_imm
	grid_mi.material_override = gmat
	grid_imm.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(-7, 8):
		var c := Color("#d9a94c") if i == 0 else Color("#28364a")
		grid_imm.surface_set_color(c)
		grid_imm.surface_add_vertex(Vector3(float(i), 0.004, -7.0))
		grid_imm.surface_set_color(c)
		grid_imm.surface_add_vertex(Vector3(float(i), 0.004, 7.0))
		grid_imm.surface_set_color(c)
		grid_imm.surface_add_vertex(Vector3(-7.0, 0.004, float(i)))
		grid_imm.surface_set_color(c)
		grid_imm.surface_add_vertex(Vector3(7.0, 0.004, float(i)))
	grid_imm.surface_end()
	studio_root.add_child(grid_mi)

	# Protagonista real (100% igual ao jogo!)
	player = PlayerPS1.new()
	player.name = "MiriamEditor"
	studio_root.add_child(player)
	player.equip_weapon("glock", false)

	# Marcador sutil no osso selecionado (ativável pelo botão 'Ponto no Osso')
	joint_marker = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.022
	sm.height = 0.044
	joint_marker.mesh = sm
	var jmat := StandardMaterial3D.new()
	jmat.albedo_color = Color(0.99, 0.88, 0.28, 0.78)
	jmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jmat.emission_enabled = true
	jmat.emission = Color("#f59e0b")
	jmat.emission_energy_multiplier = 2.2
	jmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jmat.no_depth_test = true
	joint_marker.material_override = jmat
	joint_marker.visible = false
	studio_root.add_child(joint_marker)

	camera = Camera3D.new()
	camera.fov = 38.0
	camera.near = 0.08
	camera.far = 60.0
	studio_root.add_child(camera)
	_update_camera_transform()


func _populate_animation_list() -> void:
	_anim_names.clear()
	anim_opt.clear()
	if not player or not player.anim_player:
		return
	var raw_list := Array(player.anim_player.get_animation_list())
	var seen: Dictionary = {}
	for pref in ANIM_PRIORITY:
		if pref in raw_list:
			_anim_names.append(pref)
			seen[pref] = true
	for a in raw_list:
		var s := String(a)
		if not seen.has(s):
			_anim_names.append(s)
	for s in _anim_names:
		var friendly: String = String(ANIM_LABELS.get(s, s))
		anim_opt.add_item("%s  [%s]" % [friendly, s])
	if _anim_names.size() > 0:
		_selected_anim = _anim_names[0]
		anim_opt.select(0)
	_update_weapon_button_highlights()


func _select_animation(aname: String) -> void:
	_selected_anim = aname
	_anim_time = 0.0
	var low := aname.to_lower()
	if "longgun" in low and not player.is_using_long_gun():
		_equip_preview_weapon("rifle")
	elif "knife" in low and player.current_weapon_id != "combat_knife":
		_equip_preview_weapon("combat_knife")
	elif (not ("longgun" in low)) and (not ("knife" in low)) and player.current_weapon_id != "glock":
		_equip_preview_weapon("glock")
	_sync_bone_sliders_from_data()
	_apply_live_pose()


func _select_bone(bone_key: String) -> void:
	_selected_bone = bone_key
	for k in bone_buttons.keys():
		_set_btn_active(bone_buttons[k], String(k) == bone_key)
	_sync_bone_sliders_from_data()
	_update_joint_marker()


func _select_equip(eq_key: String) -> void:
	_selected_equip = eq_key
	for k in equip_buttons.keys():
		_set_btn_active(equip_buttons[k], String(k) == eq_key)
	for it in EQUIP_ITEMS:
		if String(it["key"]) == eq_key:
			_equip_preview_weapon(String(it["weapon"]))
			break
	_sync_equip_sliders_from_data()
	_apply_live_pose()


func _equip_preview_weapon(wid: String) -> void:
	if not player:
		return
	if wid == "":
		player.set_body_loadout("", "", player.belt_flashlight_equipped, "")
		player.current_weapon_id = ""
		player._apply_active_weapon_rig()
	else:
		player.set_body_loadout("shotgun" if wid != "rifle" else "rifle", "glock", true, "combat_knife")
		player.equip_weapon(wid, false, true)
	_update_weapon_button_highlights()
	_apply_live_pose()


func _update_weapon_button_highlights() -> void:
	if not player:
		return
	for wid in weapon_buttons.keys():
		_set_btn_active(weapon_buttons[wid], String(wid) == player.current_weapon_id)


func _get_bone_offset_vec(anim_name: String, bone_key: String) -> Vector3:
	var bo: Dictionary = _data.get("bone_offsets", {})
	if bo.has(anim_name) and bo[anim_name] is Dictionary:
		var ad: Dictionary = bo[anim_name]
		if ad.has(bone_key) and ad[bone_key] is Array and (ad[bone_key] as Array).size() >= 3:
			var arr: Array = ad[bone_key]
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


func _set_current_bone_axis(axis_idx: int, deg_val: float) -> void:
	if not _data.has("bone_offsets") or not (_data["bone_offsets"] is Dictionary):
		_data["bone_offsets"] = {}
	var bo: Dictionary = _data["bone_offsets"]
	if not bo.has(_selected_anim) or not (bo[_selected_anim] is Dictionary):
		bo[_selected_anim] = {}
	var ad: Dictionary = bo[_selected_anim]
	var cur := _get_bone_offset_vec(_selected_anim, _selected_bone)
	if axis_idx == 0:
		cur.x = deg_val
	elif axis_idx == 1:
		cur.y = deg_val
	else:
		cur.z = deg_val
	if cur.length() < 0.05:
		ad.erase(_selected_bone)
		if ad.is_empty():
			bo.erase(_selected_anim)
	else:
		ad[_selected_bone] = [snappedf(cur.x, 0.5), snappedf(cur.y, 0.5), snappedf(cur.z, 0.5)]
	bone_val_labels[axis_idx].text = "%.1f°" % deg_val
	player.apply_overrides_dict(_data)
	_apply_live_pose()


func _sync_bone_sliders_from_data() -> void:
	_syncing_ui = true
	var v := _get_bone_offset_vec(_selected_anim, _selected_bone)
	var vals := [v.x, v.y, v.z]
	for i in range(3):
		bone_sliders[i].value = vals[i]
		bone_val_labels[i].text = "%.1f°" % vals[i]
	_syncing_ui = false


func _set_current_equip_val(kind: String, axis_idx: int, val: float) -> void:
	if not _data.has("equipment") or not (_data["equipment"] is Dictionary):
		_data["equipment"] = {}
	var eq: Dictionary = _data["equipment"]
	if not eq.has(_selected_equip) or not (eq[_selected_equip] is Dictionary):
		eq[_selected_equip] = {"pos": [0.0, 0.0, 0.0], "rot": [0.0, 0.0, 0.0]}
	var entry: Dictionary = eq[_selected_equip]
	var arr: Array = entry.get(kind, [0.0, 0.0, 0.0])
	while arr.size() < 3:
		arr.append(0.0)
	arr[axis_idx] = snappedf(val, 0.001 if kind == "pos" else 0.5)
	entry[kind] = arr
	if kind == "pos":
		eq_pos_labels[axis_idx].text = "%.1f cm" % (val * 100.0)
	else:
		eq_rot_labels[axis_idx].text = "%.1f°" % val
	player.apply_overrides_dict(_data)
	_apply_live_pose()


func _sync_equip_sliders_from_data() -> void:
	_syncing_ui = true
	var eq: Dictionary = _data.get("equipment", {})
	var entry: Dictionary = eq.get(_selected_equip, {"pos": [0.0, 0.0, 0.0], "rot": [0.0, 0.0, 0.0]})
	var pv: Array = entry.get("pos", [0.0, 0.0, 0.0])
	var rv: Array = entry.get("rot", [0.0, 0.0, 0.0])
	for i in range(3):
		var cm := (float(pv[i]) if i < pv.size() else 0.0) * 100.0
		eq_pos_sliders[i].value = cm
		eq_pos_labels[i].text = "%.1f cm" % cm
		var dg := float(rv[i]) if i < rv.size() else 0.0
		eq_rot_sliders[i].value = dg
		eq_rot_labels[i].text = "%.1f°" % dg
	_syncing_ui = false


func _sync_move_sliders_from_data() -> void:
	_syncing_ui = true
	var mv: Dictionary = _data.get("movement", {})
	for spec in MOVE_SPECS:
		var k: String = String(spec["key"])
		var v := float(mv.get(k, 0.0))
		if move_sliders.has(k):
			(move_sliders[k] as HSlider).value = v
			(move_val_labels[k] as Label).text = "%.2f" % v
	_syncing_ui = false


func _on_zero_current_bone() -> void:
	var bo: Dictionary = _data.get("bone_offsets", {})
	if bo.has(_selected_anim) and bo[_selected_anim] is Dictionary:
		(bo[_selected_anim] as Dictionary).erase(_selected_bone)
		if (bo[_selected_anim] as Dictionary).is_empty():
			bo.erase(_selected_anim)
	player.apply_overrides_dict(_data)
	_sync_bone_sliders_from_data()
	_apply_live_pose()
	_show_status("Osso zerado nesta animação.", Color("#fde68a"))


func _on_zero_current_anim() -> void:
	var bo: Dictionary = _data.get("bone_offsets", {})
	bo.erase(_selected_anim)
	player.apply_overrides_dict(_data)
	_sync_bone_sliders_from_data()
	_apply_live_pose()
	_show_status("Todos os ossos desta animação foram zerados.", Color("#fde68a"))


func _copy_arm_offsets_to(targets: Array) -> void:
	var bo: Dictionary = _data.get("bone_offsets", {})
	var src: Dictionary = bo.get(_selected_anim, {})
	var arm_keys := ["LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand"]
	for t in targets:
		var tn := String(t)
		if tn == _selected_anim:
			continue
		if not bo.has(tn) or not (bo[tn] is Dictionary):
			bo[tn] = {}
		var td: Dictionary = bo[tn]
		for ak in arm_keys:
			if src.has(ak):
				td[ak] = (src[ak] as Array).duplicate()
			else:
				td.erase(ak)
		if td.is_empty():
			bo.erase(tn)
	_data["bone_offsets"] = bo
	player.apply_overrides_dict(_data)
	_show_status("Ajustes de braços copiados para %d animações! Clique em SALVAR." % targets.size(), Color("#a7f3d0"))


func _on_save_pressed() -> void:
	if player.save_character_overrides(_data):
		_show_status("✔ SALVO! Abra JOGAR_PREVIEW_3D.bat (ou aperte F5 dentro do jogo) para ver na hora.", Color("#4ade80"))
	else:
		_show_status("Erro ao salvar character_overrides.json!", Color("#f87171"))


func _on_restore_defaults_pressed() -> void:
	_data = player.get_default_overrides()
	player.apply_overrides_dict(_data)
	_sync_bone_sliders_from_data()
	_sync_equip_sliders_from_data()
	_sync_move_sliders_from_data()
	_apply_live_pose()
	_show_status("Padrões limpos restaurados (clique em SALVAR NO JOGO para gravar).", Color("#fde68a"))


func _toggle_test_play_mode() -> void:
	_test_play_mode = not _test_play_mode
	if btn_test_wasd:
		btn_test_wasd.release_focus()
	if _test_play_mode:
		btn_test_wasd.text = "⏹ Voltar para Edição de Pose"
		lbl_test_hint.text = "MODO TESTE ATIVO: WASD andar • Shift correr • Ctrl agachar • Teste trocar de direção rápido (anti-gelo)!"
		lbl_test_hint.add_theme_color_override("font_color", Color("#fde047"))
		player.position = Vector3.ZERO
		player.velocity = Vector3.ZERO
		player.set_crouching(false)
		player.set_aiming(false)
		_set_camera_preset("game_34")
		if joint_marker:
			joint_marker.visible = false
	else:
		btn_test_wasd.text = "🎮 Testar WASD / Correr Aqui"
		lbl_test_hint.text = "Dica: Arraste o mouse na Miriam para girar 360° • Scroll dá zoom • Botão direito sobe/desce a câmera"
		lbl_test_hint.add_theme_color_override("font_color", Color("#8fa3bc"))
		player.position = Vector3.ZERO
		player.velocity = Vector3.ZERO
		player.set_facing_yaw(0.0)
		player.set_crouching(false)
		player.set_aiming(false)
		_apply_live_pose()
		if joint_marker:
			joint_marker.visible = _show_joint_marker


func _set_camera_preset(preset: String) -> void:
	match preset:
		"game_34":
			_cam_yaw = 0.7854
			_cam_pitch = 0.62
			_cam_dist = 3.55
			_cam_target_y = 0.96
		"front":
			_cam_yaw = 0.0
			_cam_pitch = 0.14
			_cam_dist = 2.45
			_cam_target_y = 1.02
		"right":
			_cam_yaw = -PI * 0.5
			_cam_pitch = 0.14
			_cam_dist = 2.45
			_cam_target_y = 1.02
		"left":
			_cam_yaw = PI * 0.5
			_cam_pitch = 0.14
			_cam_dist = 2.45
			_cam_target_y = 1.02
		"back":
			_cam_yaw = PI
			_cam_pitch = 0.16
			_cam_dist = 2.45
			_cam_target_y = 1.02
		"hands":
			_cam_yaw = 0.35
			_cam_pitch = 0.12
			_cam_dist = 1.35
			_cam_target_y = 1.15
	_update_camera_transform()


func _update_camera_transform() -> void:
	if not camera:
		return
	var focus := (player.global_position if player else Vector3.ZERO) + Vector3(0.0, _cam_target_y, 0.0)
	var cp := cos(_cam_pitch)
	var sp := sin(_cam_pitch)
	var offset := Vector3(sin(_cam_yaw) * cp, sp, cos(_cam_yaw) * cp) * _cam_dist
	camera.position = focus + offset
	camera.look_at(focus, Vector3.UP)


func _on_viewport_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_orbit_dragging = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_pan_dragging = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - 0.24, 0.95, 6.5)
			_update_camera_transform()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + 0.24, 0.95, 6.5)
			_update_camera_transform()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var d := mm.position - _last_mouse
		_last_mouse = mm.position
		if _orbit_dragging:
			_cam_yaw -= d.x * 0.010
			_cam_pitch = clampf(_cam_pitch + d.y * 0.008, -0.15, 1.25)
			_update_camera_transform()
		elif _pan_dragging:
			_cam_target_y = clampf(_cam_target_y + d.y * 0.004, 0.35, 1.65)
			_update_camera_transform()


func _unhandled_input(event: InputEvent) -> void:
	if _test_play_mode and event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.keycode == KEY_C or ke.keycode == KEY_CTRL):
			player.toggle_crouch()


func _apply_live_pose() -> void:
	if not player or not player.anim_player or _selected_anim == "":
		return
	var anim_res := player.anim_player.get_animation(_selected_anim)
	var alen := maxf(anim_res.length, 0.05) if anim_res else 1.0
	_syncing_ui = true
	timeline_slider.max_value = alen
	timeline_slider.value = clampf(_anim_time, 0.0, alen)
	lbl_time.text = "%.2fs" % _anim_time
	_syncing_ui = false
	player.apply_editor_preview_pose(_selected_anim, _anim_time)
	_update_joint_marker()


func _update_joint_marker() -> void:
	if not joint_marker or not player:
		return
	joint_marker.visible = _show_joint_marker and (not _test_play_mode)
	if joint_marker.visible:
		joint_marker.global_position = player.get_editable_bone_world_pos(_selected_bone)


func _show_status(msg: String, col: Color) -> void:
	if lbl_status:
		lbl_status.text = msg
		lbl_status.add_theme_color_override("font_color", col)
	_status_timer = 6.0


func _process(delta: float) -> void:
	if _test_play_mode and player and camera:
		player.step_movement(delta, camera.global_basis)
		# Mantém Miriam dentro do piso do estúdio 14x14m
		player.position.x = clampf(player.position.x, -5.8, 5.8)
		player.position.z = clampf(player.position.z, -5.8, 5.8)
		_update_camera_transform()
		return

	if _playing and player and player.anim_player and _selected_anim != "":
		var anim_res := player.anim_player.get_animation(_selected_anim)
		var alen := maxf(anim_res.length, 0.05) if anim_res else 1.0
		_anim_time = fposmod(_anim_time + delta * _play_speed, alen)
		_apply_live_pose()


func _run_editor_capture() -> void:
	if _capture_anim_name != "" and _capture_anim_name in _anim_names:
		var idx := _anim_names.find(_capture_anim_name)
		anim_opt.select(idx)
		_select_animation(_capture_anim_name)
		_playing = false
		_anim_time = 0.28
		_apply_live_pose()
	for _i in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(_capture_shot_path)
	get_tree().quit(0)
