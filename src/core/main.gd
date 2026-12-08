extends Node2D

## Main orchestrator for Limiar 2 Vertical Slice (Ala Leste — Hospital Santa Áurea, 1998).

var level: Node2D
var player: CharacterBody2D
var eco: CharacterBody2D
var iso_camera: Camera2D
var paced_aim: Node2D
var hud: Control
var grid_inventory: Control
var crt_overlay: ColorRect
var canvas_modulate: CanvasModulate


func _ready() -> void:
	_build_scene_tree()


func _build_scene_tree() -> void:
	# Deep Eastward/Signalis cold-indigo ambient darkness so lights & flashlight sculpt the space
	canvas_modulate = CanvasModulate.new()
	canvas_modulate.color = Color(0.24, 0.30, 0.39, 1.0)
	add_child(canvas_modulate)

	var level_script: Script = load("res://src/world/iso_level.gd")
	level = Node2D.new()
	level.name = "IsoLevel"
	level.set_script(level_script)
	add_child(level)

	var aim_script: Script = load("res://src/combat/paced_aim.gd")
	paced_aim = Node2D.new()
	paced_aim.name = "PacedAim"
	paced_aim.set_script(aim_script)
	add_child(paced_aim)

	var cam_script: Script = load("res://src/world/iso_camera.gd")
	iso_camera = Camera2D.new()
	iso_camera.name = "IsoCamera"
	iso_camera.set_script(cam_script)
	add_child(iso_camera)

	var player_script: Script = load("res://src/entities/player.gd")
	player = CharacterBody2D.new()
	player.name = "Miriam"
	player.set_script(player_script)
	player.position = level.player_spawn
	player.paced_aim = paced_aim
	player.iso_camera = iso_camera
	player.interactables = level.interactables
	level.y_sort.add_child(player)

	var eco_script: Script = load("res://src/entities/enemy_eco.gd")
	eco = CharacterBody2D.new()
	eco.name = "EcoAlaLeste"
	eco.set_script(eco_script)
	level.y_sort.add_child(eco)
	eco.setup(player, level.eco_waypoints)

	iso_camera.setup(player)

	# Wire world events
	player.shot_fired.connect(_on_player_shot)
	player.damaged.connect(_on_player_damaged)
	level.door_unlocked.connect(_on_door_unlocked)

	# Post-process CanvasLayer (below crisp UI text!)
	var post_layer := CanvasLayer.new()
	post_layer.name = "AtmosphereLayer"
	post_layer.layer = 10
	add_child(post_layer)

	var crt_script: Script = load("res://src/ui/crt_overlay.gd")
	crt_overlay = ColorRect.new()
	crt_overlay.name = "HorrorPost"
	crt_overlay.set_script(crt_script)
	post_layer.add_child(crt_overlay)

	# Crisp UI CanvasLayer (above post-process so text & grid icons stay 100% sharp!)
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "UILayer"
	ui_layer.layer = 20
	add_child(ui_layer)

	var hud_script: Script = load("res://src/ui/hud.gd")
	hud = Control.new()
	hud.name = "HUD"
	hud.set_script(hud_script)
	hud.paced_aim = paced_aim
	hud.start_requested.connect(_on_start_requested)
	hud.restart_requested.connect(_on_restart_requested)
	ui_layer.add_child(hud)

	var inv_script: Script = load("res://src/ui/grid_inventory.gd")
	grid_inventory = Control.new()
	grid_inventory.name = "GridInventory"
	grid_inventory.set_script(inv_script)
	ui_layer.add_child(grid_inventory)


var _inv_key_held: bool = false
var _last_inv_toggle_ms: int = 0


func _input(event: InputEvent) -> void:
	if GameState.title_active or GameState.game_over or GameState.slice_finished or GameState.document_open or GameState.exit_unlocking:
		return
	if event is InputEventKey:
		var k: int = event.keycode
		var pk: int = event.physical_keycode
		var is_inv_key: bool = k in [KEY_TAB, KEY_I] or pk in [KEY_TAB, KEY_I] or event.is_action("inventory")
		if is_inv_key:
			if event.pressed and not event.echo:
				var now_ms: int = Time.get_ticks_msec()
				if not _inv_key_held and (now_ms - _last_inv_toggle_ms) >= 140:
					_inv_key_held = true
					_last_inv_toggle_ms = now_ms
					GameState.set_inventory_open(not GameState.inventory_open)
				get_viewport().set_input_as_handled()
			elif not event.pressed:
				_inv_key_held = false
				get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var want_hidden: bool = not GameState.is_world_paused()
	var target_mode: Input.MouseMode = Input.MOUSE_MODE_HIDDEN if want_hidden else Input.MOUSE_MODE_VISIBLE
	if Input.get_mouse_mode() != target_mode:
		Input.set_mouse_mode(target_mode)

	if crt_overlay != null:
		var danger: float = eco.get_danger_proximity() if is_instance_valid(eco) else 0.0
		var focus_v: float = float(paced_aim.focus) if is_instance_valid(paced_aim) and paced_aim.is_aiming else 0.0
		crt_overlay.set_atmosphere_state(danger, focus_v)


func _on_start_requested() -> void:
	GameState.title_active = false
	GameState.modal_close_cooldown = 0.20
	GameState.play_sfx("ui_confirm", -4.0)
	GameState.notify("ALA LESTE — USE [RMB/ESPAÇO] PARA MIRA CADENCIADA · [TAB] GRADE", Color(0.58, 0.94, 0.82))


func _on_restart_requested() -> void:
	GameState.title_active = false
	GameState.reset_run()
	get_tree().reload_current_scene()


func _on_player_shot(origin: Vector2, _is_crit: bool) -> void:
	if is_instance_valid(eco) and eco.has_method("alert_to_position"):
		eco.alert_to_position(origin)


func _on_player_damaged(intensity: float) -> void:
	if crt_overlay != null:
		crt_overlay.trigger_damage_flash(intensity)


func _on_door_unlocked() -> void:
	GameState.exit_unlocking = true
	await get_tree().create_timer(0.85).timeout
	if is_inside_tree() and not GameState.game_over:
		GameState.exit_unlocking = false
		GameState.slice_finished = true
		GameState.slice_completed.emit(GameState.stats)
