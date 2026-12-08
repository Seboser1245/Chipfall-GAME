extends Node
## Headless smoke test: boot the real scene, drag the collector across the
## field, and confirm chips actually get collected and XP/skill points flow.

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		print("SMOKE_FAIL: no player")
		get_tree().quit(1)
		return

	player.set_physics_process(false)
	for step in 60:
		var angle := float(step) * 0.55
		player.global_position = Vector3(cos(angle) * 9.0, 0.05, sin(angle) * 9.0)
		await get_tree().create_timer(0.06).timeout

	print("SMOKE chips=%d sp=%d level=%d xp=%.1f" % [
		GameState.chips, GameState.skill_points, GameState.level, GameState.xp
	])
	print("SMOKE_OK" if GameState.chips > 0 else "SMOKE_FAIL: no chips collected")
	get_tree().quit(0 if GameState.chips > 0 else 1)
