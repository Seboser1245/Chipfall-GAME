extends SceneTree
func _init():
	var s = load("res://assets/models/chip.glb")
	var mi = s.instantiate()
	var m = null
	for c in mi.get_children():
		if c is MeshInstance3D:
			m = c.mesh
			break
	if m == null:
		m = mi.mesh
	print("AABB ", m.get_aabb())
	quit()
