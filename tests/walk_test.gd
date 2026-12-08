extends Node
## Headless-ish traversal check: drives the real player up the real stairs with
## the real input map, and prints where it ends up.

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.8).timeout
	var p: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		print("WALK_FAIL no player")
		get_tree().quit()
		return

	await _walk(p, Vector3(-8.2, 0.1, -6.6), -PI * 0.5, 3.2, "flight1")
	await _walk(p, null, -PI * 0.5, 0.8, "exit1")
	await _walk(p, null, 0.0, 1.1, "ring1")
	await _walk(p, Vector3(6.0, 6.15, -4.0), PI * 0.5, 3.2, "flight2")
	await _walk(p, null, PI * 0.5, 0.8, "exit2")
	await _walk(p, null, 0.0, 1.1, "ring2")
	await _walk(p, Vector3(-6.0, 12.15, -6.6), -PI * 0.5, 3.2, "flight3")
	await _walk(p, null, -PI * 0.5, 0.8, "exit3")
	await _walk(p, null, 0.0, 1.1, "ring3")

	# stepping off a ring should drop you back down, not trap you
	p.global_position = Vector3(0.0, 6.2, -7.0)
	await get_tree().create_timer(2.5).timeout
	print("WALK_FALL y=", snappedf(p.global_position.y, 0.01))

	get_tree().quit()


func _walk(p: Node3D, pos, yaw: float, seconds: float, label: String) -> void:
	if pos != null:
		p.global_position = pos
	p.set("_yaw", yaw)
	p.set("_pitch", 0.0)
	await get_tree().create_timer(0.2).timeout
	Input.action_press("move_forward")
	await get_tree().create_timer(seconds).timeout
	Input.action_release("move_forward")
	await get_tree().create_timer(0.2).timeout
	var hit = p.get_last_slide_collision()
	var hit_desc := "none"
	if hit != null:
		hit_desc = "%s @ %s n=%s" % [hit.get_collider(), hit.get_position().snapped(Vector3.ONE * 0.01), hit.get_normal().snapped(Vector3.ONE * 0.01)]
	print("WALK ", label, " pos=", p.global_position.snapped(Vector3.ONE * 0.01), " hit=", hit_desc)
