extends Node2D

## Diegetic world interactable (lore files, tape recorder, grid pickups, Setor B locked door).

signal interacted(interactable: Node2D)

@export var interact_id: String = ""
@export var prompt_label: String = "Examinar"
@export var interact_type: String = "lore" # lore | pickup | door
@export var payload_id: String = ""
@export var payload_qty: int = 1
@export var interact_radius: float = 42.0

var consumed: bool = false
var _highlighted: bool = false
var _pulse_t: float = 0.0


func _process(delta: float) -> void:
	if consumed:
		return
	_pulse_t += delta
	if _highlighted or interact_type == "pickup":
		queue_redraw()


func set_highlighted(active: bool) -> void:
	if _highlighted != active:
		_highlighted = active
		queue_redraw()


func trigger_interact() -> void:
	if consumed:
		return
	match interact_type:
		"lore":
			GameState.open_lore_document(payload_id)
		"pickup":
			if GameState.add_world_item(payload_id, payload_qty):
				var item_def: Dictionary = GameState.ITEM_DB.get(payload_id, {})
				var iname: String = str(item_def.get("name", payload_id))
				var suffix: String = " (+%d)" % payload_qty if payload_qty > 1 else ""
				GameState.notify("COLETADO: %s%s" % [iname, suffix], Color(0.56, 0.94, 0.82))
				consumed = true
				visible = false
				set_highlighted(false)
		"door":
			interacted.emit(self)


func _draw() -> void:
	if consumed:
		return
	# Subtle glinting beacon on collectibles so players notice them inside flashlight cone
	if interact_type == "pickup":
		var glint: float = 0.45 + 0.45 * sin(_pulse_t * 4.2)
		var glint_col: Color = Color(0.52, 0.95, 0.82, glint) if payload_id == "keycard_b" else Color(0.96, 0.80, 0.48, glint * 0.85)
		draw_circle(Vector2(0, -10), 2.2, glint_col)

	if not _highlighted or GameState.is_world_paused():
		return

	var font: Font = ThemeDB.fallback_font
	var text: String = "[E] %s" % prompt_label
	var text_w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var box_w: float = text_w + 10.0
	var box_pos := Vector2(-box_w * 0.5, -38.0 + sin(_pulse_t * 5.0) * 1.2)
	var rect := Rect2(IsoMath.snap_pixel(box_pos), Vector2(box_w, 13.0))

	draw_rect(rect, Color(0.05, 0.08, 0.11, 0.92), true)
	draw_rect(rect, Color(0.45, 0.84, 0.72, 0.88), false, 1.0)
	draw_string(font, rect.position + Vector2(5, 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.90, 0.96, 0.94, 1.0))
