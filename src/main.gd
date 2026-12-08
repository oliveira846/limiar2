extends Node

@onready var reception_world: ReceptionWorld = $ReceptionWorld
@onready var hud_ui: HudUI = $HudUI


func _ready() -> void:
	hud_ui.bind_world(reception_world)
