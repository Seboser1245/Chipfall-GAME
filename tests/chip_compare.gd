extends Node3D
## Side-by-side render: baked field chip (left) vs full-detail hero chip
## (right), so the LOD swap can be judged directly.

func _ready() -> void:
	var a: Node3D = load("res://assets/models/chip.glb").instantiate()
	a.position = Vector3(-0.22, 0.0, 0.0)
	add_child(a)

	var b: Node3D = load("res://assets/models/chip_detail.glb").instantiate()
	b.position = Vector3(0.22, 0.0, 0.0)
	add_child(b)

	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4, 4)
	floor.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.12, 0.10, 0.11)
	fm.roughness = 0.9
	floor.material_override = fm
	add_child(floor)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 0.42, 0.62)
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.02, 0.0))
	cam.fov = 52.0
	cam.current = true

	var key := OmniLight3D.new()
	key.position = Vector3(0.35, 1.1, 0.75)
	key.light_energy = 2.6
	key.omni_range = 6.0
	key.light_color = Color(1.0, 0.92, 0.78)
	add_child(key)

	var fill := OmniLight3D.new()
	fill.position = Vector3(-0.8, 0.7, 0.5)
	fill.light_energy = 1.1
	fill.omni_range = 5.0
	fill.light_color = Color(0.75, 0.82, 1.0)
	add_child(fill)

	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://_captures")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir.path_join("chip_compare.png"))
	print("COMPARE_OK")
	get_tree().quit()
