extends SceneTree

## Automated headless verification suite for Limiar 2 core systems:
## - IsoMath 2:1 projection roundtrip
## - 6x4 Grid Inventory (placement, collision, rotation, stack combine, Voss-9 reload, full-grid guard)
## - Mira Cadenciada (focus convergence, movement cap, lock >= 0.88, recoil drop)

var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _initialize() -> void:
	# Detect whether project is currently in preview/ or promoted to src/
	var base: String = "res://src" if ResourceLoader.exists("res://src/autoload/iso_math.gd") else "res://preview"
	print("Running Limiar 2 verification suite against: ", base)

	# 1. IsoMath roundtrip
	var iso_script: Script = load("%s/autoload/iso_math.gd" % base)
	var iso: Node = iso_script.new()
	var g_in := Vector2(4.5, 3.25)
	var screen_p: Vector2 = iso.grid_to_iso(g_in)
	var g_out: Vector2 = iso.iso_to_grid(screen_p)
	_assert(g_in.distance_to(g_out) < 0.001, "IsoMath grid_to_iso <-> iso_to_grid roundtrip")
	iso.free()

	# 2. GameState 6x4 Grid Inventory
	var gs_script: Script = load("%s/autoload/game_state.gd" % base)
	var gs: Node = gs_script.new()
	gs.reset_run()
	_assert(gs.get_used_cells() == 8, "Initial 6x4 grid occupancy is 8 cells (2x1 + 2x1 + 1x1 + 1x1 + 1x2)")
	_assert(gs.get_reserve_ammo() == 8, "Initial reserve ammo matches 9mm stack in grid")

	# Rotate 1x2 medkit -> 2x1 at (4, 0)
	var med: Dictionary = gs.get_item_at_cell(3, 0)
	_assert(str(med.get("id", "")) == "medkit", "Medkit (1x2) placed at (3,0)")
	var moved_rot: bool = gs.move_item(int(med["uid"]), 4, 0, true)
	_assert(moved_rot and gs.get_item_size(gs.get_item_by_uid(int(med["uid"]))) == Vector2i(2, 1), "Medkit rotated 1x2 -> 2x1 and placed at (4,0)")

	# Collision check: trying to place medkit overlapping pistol at (0,0) must fail
	var bad_move: bool = gs.move_item(int(med["uid"]), 0, 0, true)
	_assert(not bad_move, "Grid collision blocks overlapping placement")

	# Combine ammo onto pistol after firing 2 shots
	_assert(gs.consume_mag_round() and gs.consume_mag_round(), "Consumed 2 rounds from Voss-9 (7 -> 5)")
	var pistol: Dictionary = gs.get_item_at_cell(0, 0)
	var ammo: Dictionary = gs.get_item_at_cell(2, 0)
	var comb: Dictionary = gs.try_combine_items(int(ammo["uid"]), int(pistol["uid"]))
	_assert(bool(comb["ok"]) and gs.ammo_in_mag == 8 and gs.get_reserve_ammo() == 5, "Combining 9mm onto Voss-9 reloads mag to 8/8 and deducts 3 from grid")

	# Pickup keycard
	_assert(gs.add_world_item("keycard_b", 1) and gs.has_item_id("keycard_b"), "World pickup keycard_b placed in free grid cell")

	# Fill remaining cells to 24/24 (1x2 medkits + final 1x1 slot) until grid rejects overflow
	var added_count: int = 0
	while gs.add_world_item("medkit", 1):
		added_count += 1
		if added_count > 20:
			break
	while gs.add_world_item("tape_elisa", 1):
		added_count += 1
		if added_count > 30:
			break
	_assert(added_count > 0 and gs.get_used_cells() == 24 and not gs.add_world_item("medkit", 1), "Grid inventory reaches 24/24 and physically rejects pickup when full")
	# Ensure partial-stack overflow (20 > 11 stack space with 0 free cells) does NOT mutate existing ammo stack
	var ammo_before: int = gs.get_reserve_ammo()
	var partial_ok: bool = gs.add_world_item("ammo_9mm", 20)
	_assert(not partial_ok and gs.get_reserve_ammo() == ammo_before, "Atomic pickup check prevents partial-stack infinite ammo exploit when grid full")
	gs.free()

	# 3. Mira Cadenciada (PacedAim)
	var aim_script: Script = load("%s/combat/paced_aim.gd" % base)
	var aim: Node2D = aim_script.new()
	for _i in range(20):
		aim.update_aim(0.05, true, 0.9, Vector2.ZERO, Vector2(100, 0), false, 0.0)
	_assert(not aim.is_locked() and aim.focus <= 0.73, "Moving while aiming caps focus below Trava Cadenciada")
	for _i in range(15):
		aim.update_aim(0.05, true, 0.0, Vector2.ZERO, Vector2(100, 0), false, 0.0)
	_assert(aim.is_locked() and aim.focus >= aim.LOCK_THRESHOLD, "Standing steady achieves Trava Cadenciada (focus >= 0.88)")
	var locked_spread: float = aim.get_spread_radians()
	aim.apply_recoil()
	_assert(not aim.is_locked() and aim.get_spread_radians() > locked_spread * 2.0, "Firing recoil breaks lock and widens spread")
	aim.free()

	if _failures > 0:
		printerr("VERIFICATION FAILED with %d failure(s)." % _failures)
		quit(1)
	else:
		print("ALL LIMIAR 2 SYSTEM VERIFICATIONS PASSED.")
		quit(0)
