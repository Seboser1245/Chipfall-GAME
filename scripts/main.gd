extends Node3D
## Root of the game scene.

@onready var sun: DirectionalLight3D = $Sun


func _enter_tree() -> void:
	GameState.reset()


func _ready() -> void:
	randomize()
	sun.rotation_degrees = Vector3(-50.0, 34.0, 0.0)
	# Restore the last run, if any. The tree re-applies its modifiers on the
	# `save_loaded` signal; the chip field re-registers its own count.
	GameState.load_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		GameState.save_game()
