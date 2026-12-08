extends Node3D
## Casino floor layout. Walls, carpet and lighting are built here; furniture
## comes from the Blender kit in assets/models.

const WALL_HEIGHT := 5.5
const WALL_THICK := 0.6
const HALL_HX := 18.0
const HALL_HZ := 15.0

const KIT_SLOTS: Array[PackedScene] = [
	preload("res://assets/models/slot_a.glb"),
	preload("res://assets/models/slot_b.glb"),
	preload("res://assets/models/slot_c.glb"),
]
const KIT_ROULETTE := preload("res://assets/models/roulette_table.glb")
const KIT_CARD := preload("res://assets/models/card_table.glb")
const KIT_BAR := preload("res://assets/models/bar_counter.glb")
const KIT_STOOL := preload("res://assets/models/bar_stool.glb")
const KIT_CHANDELIER := preload("res://assets/models/chandelier.glb")
const KIT_ELEVATOR := preload("res://assets/models/elevator_doors.glb")
const KIT_PILLAR := preload("res://assets/models/pillar.glb")

var _mat_wall: StandardMaterial3D
var _mat_trim: StandardMaterial3D
var _mat_carpet: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_ceiling: StandardMaterial3D


func _ready() -> void:
	_make_materials()
	_build_outer()
	_build_side_room()
	_build_doorway()
	_build_furniture()
	_build_lights()


func _make_materials() -> void:
	_mat_wall = _mat(Color(0.19, 0.045, 0.065), 0.05, 0.9)
	_mat_trim = _mat(Color(0.78, 0.58, 0.22), 0.95, 0.25)
	_mat_carpet = _mat(Color(0.05, 0.13, 0.1), 0.0, 1.0)
	_mat_wood = _mat(Color(0.09, 0.045, 0.025), 0.05, 0.55)
	_mat_ceiling = _mat(Color(0.035, 0.028, 0.03), 0.0, 0.95)


func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


func _build_outer() -> void:
	_box(Vector3(0, WALL_HEIGHT * 0.5, -HALL_HZ), Vector3(HALL_HX * 2.6, WALL_HEIGHT, WALL_THICK), _mat_wall)
	_box(Vector3(0, WALL_HEIGHT * 0.5, HALL_HZ), Vector3(HALL_HX * 2.6, WALL_HEIGHT, WALL_THICK), _mat_wall)
	_box(Vector3(-HALL_HX, WALL_HEIGHT * 0.5, 0), Vector3(WALL_THICK, WALL_HEIGHT, HALL_HZ * 2.6), _mat_wall)

	# east wall, split around the doorway (gap z: -2 .. 2)
	_box(Vector3(HALL_HX, WALL_HEIGHT * 0.5, -8.5), Vector3(WALL_THICK, WALL_HEIGHT, 13.0), _mat_wall)
	_box(Vector3(HALL_HX, WALL_HEIGHT * 0.5, 8.5), Vector3(WALL_THICK, WALL_HEIGHT, 13.0), _mat_wall)

	# ceiling so the room reads as an interior
	_box(Vector3(0, WALL_HEIGHT + 0.15, 0), Vector3(HALL_HX * 2.7, 0.3, HALL_HZ * 2.7), _mat_ceiling, false)

	# dark wood wainscot + gold rail around the hall
	var inset := 0.34
	_box(Vector3(0, 0.58, -HALL_HZ + inset), Vector3(HALL_HX * 2.4, 1.16, 0.08), _mat_wood, false)
	_box(Vector3(0, 0.58, HALL_HZ - inset), Vector3(HALL_HX * 2.4, 1.16, 0.08), _mat_wood, false)
	_box(Vector3(-HALL_HX + inset, 0.58, 0), Vector3(0.08, 1.16, HALL_HZ * 2.4), _mat_wood, false)
	_box(Vector3(HALL_HX - inset, 0.58, -8.5), Vector3(0.08, 1.16, 13.0), _mat_wood, false)
	_box(Vector3(HALL_HX - inset, 0.58, 8.5), Vector3(0.08, 1.16, 13.0), _mat_wood, false)

	_box(Vector3(0, 1.18, -HALL_HZ + inset), Vector3(HALL_HX * 2.4, 0.05, 0.12), _mat_trim, false)
	_box(Vector3(0, 1.18, HALL_HZ - inset), Vector3(HALL_HX * 2.4, 0.05, 0.12), _mat_trim, false)
	_box(Vector3(-HALL_HX + inset, 1.18, 0), Vector3(0.12, 0.05, HALL_HZ * 2.4), _mat_trim, false)


func _build_side_room() -> void:
	_box(Vector3(30, WALL_HEIGHT * 0.5, 0), Vector3(WALL_THICK, WALL_HEIGHT, 14.6), _mat_wall)
	_box(Vector3(24, WALL_HEIGHT * 0.5, -7), Vector3(12.6, WALL_HEIGHT, WALL_THICK), _mat_wall)
	_box(Vector3(24, WALL_HEIGHT * 0.5, 7), Vector3(12.6, WALL_HEIGHT, WALL_THICK), _mat_wall)


func _build_doorway() -> void:
	_box(Vector3(HALL_HX, 0.15, -2.1), Vector3(0.9, 0.3, 0.5), _mat_trim)
	_box(Vector3(HALL_HX, 0.15, 2.1), Vector3(0.9, 0.3, 0.5), _mat_trim)
	_box(Vector3(HALL_HX, 4.1, 0), Vector3(0.9, 0.5, 4.7), _mat_trim)


func _build_furniture() -> void:
	# centre carpet
	_box(Vector3(0, 0.02, 0), Vector3(13.0, 0.04, 13.0), _mat_carpet, false)

	# slot machine rows along the north wall, facing into the room
	for i in 8:
		var x := -8.4 + i * 2.4
		_place(KIT_SLOTS[i % KIT_SLOTS.size()], Vector3(x, 0, -13.4), 0.0, Vector3(0.92, 1.75, 0.80))

	# slot machine row along the west wall (clear of the bar)
	for i in 5:
		var z := 4.6 + i * 2.2
		_place(KIT_SLOTS[i % KIT_SLOTS.size()], Vector3(-16.6, 0, z), 90.0, Vector3(0.92, 1.75, 0.80))

	# tables
	_place(KIT_ROULETTE, Vector3(-3.0, 0, 4.0), 0.0, Vector3(1.25, 1.05, 2.45))
	_place(KIT_CARD, Vector3(7.5, 0, 4.0), 0.0, Vector3(2.0, 1.0, 2.0))
	_place(KIT_CARD, Vector3(7.5, 0, -4.0), 180.0, Vector3(2.0, 1.0, 2.0))

	# bar along the west wall
	_place(KIT_BAR, Vector3(-16.0, 0, 0.0), 90.0, Vector3(7.0, 1.1, 1.2))
	for i in 4:
		_place(KIT_STOOL, Vector3(-14.4, 0, -3.0 + i * 2.0), 0.0, Vector3(0.5, 0.85, 0.5))

	# chandeliers
	_place(KIT_CHANDELIER, Vector3(0, 4.4, 0), 0.0)
	_place(KIT_CHANDELIER, Vector3(7.5, 4.4, 0), 0.0)

	# elevator to the next floor, in the side room
	_place(KIT_ELEVATOR, Vector3(29.5, 0, 0), -90.0, Vector3(2.7, 2.95, 0.3))

	# pillars
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_place(KIT_PILLAR, Vector3(8.5 * sx, 0, 8.5 * sz), 0.0, Vector3(1.1, 5.5, 1.1))


func _build_lights() -> void:
	_lamp(Vector3(0, 4.6, 0), 3.4, 18.0, Color(1, 0.86, 0.62), "light_chandelier")
	_lamp(Vector3(7.5, 4.6, 0), 2.4, 14.0, Color(1, 0.86, 0.62), "light_chandelier")
	_lamp(Vector3(-8.0, 4.6, -6.0), 1.8, 12.0, Color(1, 0.84, 0.6), "light_chandelier")
	_lamp(Vector3(8.0, 4.6, -6.0), 1.8, 12.0, Color(1, 0.84, 0.6), "light_chandelier")
	for p in [
		Vector3(-15.5, 3.8, -13.5), Vector3(15.5, 3.8, -13.5),
		Vector3(-15.5, 3.8, 13.5), Vector3(15.5, 3.8, 13.5),
		Vector3(-16.5, 3.8, 0.0), Vector3(28.5, 3.8, 0.0),
	]:
		_lamp(p, 1.7, 10.0, Color(1, 0.78, 0.5), "light_wall")


# --- helpers ---------------------------------------------------------------

func _place(scene: PackedScene, pos: Vector3, yaw_deg: float, collider: Vector3 = Vector3.ZERO) -> void:
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	add_child(inst)

	if collider != Vector3.ZERO:
		var size := collider
		if int(absf(yaw_deg)) % 180 == 90:
			size = Vector3(collider.z, collider.y, collider.x)
		_body(pos + Vector3(0, size.y * 0.5, 0), size)


func _box(pos: Vector3, size: Vector3, mat: Material, solid: bool = true) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	add_child(mi)

	if solid:
		_body(pos, size)


func _body(pos: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.add_child(cs)
	add_child(body)


func _lamp(pos: Vector3, energy: float, glow_range: float, color: Color, group: String = "") -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = glow_range
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	add_child(light)
	if group != "":
		light.add_to_group(group)
