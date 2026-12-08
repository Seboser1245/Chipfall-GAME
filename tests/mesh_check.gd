extends Node
## Sanity-check the procedural coin mesh: does it actually contain geometry?

func _ready() -> void:
	var builder = preload("res://scripts/coin_mesh.gd")
	var m: ArrayMesh = builder.build()
	print("MESH surfaces=", m.get_surface_count(), " aabb=", m.get_aabb())
	if m.get_surface_count() > 0:
		print("MESH vertex_count=", m.surface_get_array_len(0),
			" index_count=", m.surface_get_array_index_len(0))
	get_tree().quit()
