extends MultiMeshInstance3D
## Stacked-column coin sea (One Million Coins style).
## Millions of pickable coins live in a 2D column-height grid; only exposed
## surface coins are placed in the MultiMesh, and a HeightMapShape3D provides
## real-time collision against the stacks.

@export var collect_radius: float = 0.9
@export var suction_accel: float = 56.0
@export var max_suction_speed: float = 38.0
@export var hall_half: float = 19.4
@export var void_half: float = 8.0
@export var top_floor_y: float = 18.0

const CoinMeshBuilder = preload("res://scripts/coin_mesh.gd")
const CHIP_SCENE := preload("res://assets/models/chip.glb")
const CHIP_COLOR_TEX := preload("res://assets/textures/chip_color.png")
const CHIP_NORMAL_TEX := preload("res://assets/textures/chip_normal.png")
const FACE_TEX := preload("res://assets/textures/chip_face.png")
const CHIP_SHADER := preload("res://shaders/chip.gdshader")
const CURSOR_SHADER := preload("res://shaders/chip_cursor.gdshader")
const CORE_SHADER := preload("res://shaders/chip_column.gdshader")

const COIN_RADIUS := 0.28
const COIN_THICK := 0.085
const GRID_STEP := 0.54
## Slightly narrower than the coins so the real chip meshes still define the
## silhouette; adjacent cores overlap a hair and leave no air gaps.
const CORE_RADIUS := GRID_STEP * 0.504
const MAX_VISIBLE := 65536
## Chips allowed in the air at once. This is a safety cap only — the actual
## clicks-per-second limit is gone, so fast clicking always feels responsive.
const MAX_IN_FLIGHT := 96
const MAX_WALL_COLLIDERS := 768
## Machines whose tops poke out of the chip sea get an apron carved around them
## (see `_carve_machine_clearance`). Machines buried deeper than this stay put.
## A machine's floor slab is 0.4 m thick; keep carved columns clear of it so
## the chips cannot poke through the deck around a cabinet.
const CLEAR_BELOW_FLOOR := 0.45
const SPAWN_POS := Vector2(1.0, 14.0)
const SPAWN_CLEAR_R := 3.4
## Wide, gentle ramp out of the start pocket. With a 3.8 m dune wall this keeps
## the climb under ~25 degrees, so the player can always walk up and out.
const SPAWN_SLOPE_R := 16.0

## Dark backing deck at the exact bottom of layer 0 chips.
## Layer 0 chip center is at (0.5 * COIN_THICK), so bottom is at 0.0 for centered mesh.
## If imported GLB has different origin, this still covers it.
const DECK_Y_OFFSET := 0.0

const SLOT_FREE := 0
const SLOT_EXPOSED := 1
const SLOT_FLYING := 2

var _grid_n: int = 0
var _origin_xz: Vector2 = Vector2.ZERO
var _col_h: PackedInt32Array = PackedInt32Array()
var _col_jitter_x: PackedFloat32Array = PackedFloat32Array()
var _col_jitter_z: PackedFloat32Array = PackedFloat32Array()
var _col_seed: PackedInt32Array = PackedInt32Array()
var _col_slots: Array = [] # Array of Dictionary {layer: slot_idx}

# MultiMesh slot pool
var _slot_state: PackedByteArray = PackedByteArray()
var _slot_pos: PackedVector3Array = PackedVector3Array()
var _slot_rot: PackedVector3Array = PackedVector3Array()
var _slot_vel: PackedVector3Array = PackedVector3Array()
var _slot_val: PackedInt32Array = PackedInt32Array()
var _slot_col: PackedInt32Array = PackedInt32Array()
var _slot_layer: PackedInt32Array = PackedInt32Array()
var _free_slots: PackedInt32Array = PackedInt32Array()
var _exposed_list: PackedInt32Array = PackedInt32Array()
var _flying: PackedInt32Array = PackedInt32Array()

# Collision heightmap + solid boundary boxes
var _hm_shape: HeightMapShape3D
var _hm_data: PackedFloat32Array = PackedFloat32Array()
var _wall_shapes: Array[CollisionShape3D] = []
var _chip_scale_vec: Vector3 = Vector3.ONE

var _chip_mat: ShaderMaterial
var _far_mat: ShaderMaterial
var _far_mm: MultiMesh
var _far_node: MultiMeshInstance3D
var _core_mm: MultiMesh
var _core_node: MultiMeshInstance3D
var _slot_color: PackedColorArray = PackedColorArray()
var _last_lod_pos: Vector3 = Vector3(1e9, 1e9, 1e9)
var _lod_dirty: bool = true
var _cursor: MeshInstance3D
var _cursor_timer: float = 0.0
var _player: Node3D
var _total_remaining: int = 0

# Batched column updates. A single magnet/ability click can pop dozens or
# hundreds of chips; rebuilding the exposed list and the collision heightmap
# once per chip is what used to freeze the game. Coalesce both into one pass.
var _dirty_cells: Dictionary = {}
var _exposed_dirty: bool = false

# Magnet tool
var _magnet_ring: MeshInstance3D
var _magnet_ring_mat: StandardMaterial3D
var _magnet_ring_t: float = 0.0
var _magnet_ring_max: float = 5.0

# Auto-pickup
var _auto_timer: float = 0.5

# Dumped-chip particles (Cartesian stream from the player)
const DUMP_MAX := 160
var _dump_mm: MultiMesh
var _dump_pos: PackedVector3Array = PackedVector3Array()
var _dump_vel: PackedVector3Array = PackedVector3Array()
var _dump_rot: PackedVector3Array = PackedVector3Array()
var _dump_ground: PackedFloat32Array = PackedFloat32Array()
var _dump_life: PackedFloat32Array = PackedFloat32Array()
var _dump_active: PackedInt32Array = PackedInt32Array()
var _dump_free: PackedInt32Array = PackedInt32Array()
var _dump_color: PackedColorArray = PackedColorArray()


func _ready() -> void:
	randomize()
	add_to_group("pickup_field")
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_init_pool()
	_build_mesh()
	_build_grid()
	# Machines sit on the floors inside the chip sea. Clear the columns that
	# poke into a cabinet (or cover its base) so no chip is ever unreachable.
	var carved := _carve_machine_clearance()
	if carved > 0:
		print("CARVE_DIAG removed=%d remaining=%d" % [carved, _total_remaining - carved])
		_total_remaining -= carved
	_build_deck()
	_build_cores()
	_build_collision()
	_rebuild_all_exposed()
	_build_cursor()
	_build_magnet_ring()
	_build_dump_pool()
	GameState.chip_dumped.connect(_on_chip_dumped)
	GameState.register_field_chips(_total_remaining)


func _process(delta: float) -> void:
	if multimesh == null:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	if _lod_dirty or _player.global_position.distance_squared_to(_last_lod_pos) > 2.25:
		_refresh_lod()
	if not _flying.is_empty():
		_advance(delta)
	_flush_batch()
	_tick_cursor(delta)
	_tick_magnet(delta)
	_tick_auto(delta)
	_tick_dump(delta)


# --- setup -----------------------------------------------------------------

func _init_pool() -> void:
	_slot_state.resize(MAX_VISIBLE)
	_slot_state.fill(SLOT_FREE)
	_slot_pos.resize(MAX_VISIBLE)
	_slot_rot.resize(MAX_VISIBLE)
	_slot_vel.resize(MAX_VISIBLE)
	_slot_val.resize(MAX_VISIBLE)
	_slot_col.resize(MAX_VISIBLE)
	_slot_layer.resize(MAX_VISIBLE)
	_slot_color.resize(MAX_VISIBLE)
	_free_slots.resize(MAX_VISIBLE)
	for i in MAX_VISIBLE:
		_free_slots[i] = MAX_VISIBLE - 1 - i


func _build_mesh() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mesh := _first_mesh(CHIP_SCENE)
	if mesh == null:
		mesh = CoinMeshBuilder.build(COIN_RADIUS, COIN_THICK, 10)
		_chip_scale_vec = Vector3.ONE
	else:
		var aabb := mesh.get_aabb()
		var r := maxf(aabb.size.x, aabb.size.z) * 0.5
		var sx := (COIN_RADIUS / maxf(r, 0.01))
		var sy := (COIN_THICK / maxf(aabb.size.y, 0.01))
		_chip_scale_vec = Vector3(sx, sy, sx)
	_chip_mat = ShaderMaterial.new()
	_chip_mat.shader = CHIP_SHADER
	_chip_mat.set_shader_parameter("has_albedo", true)
	_chip_mat.set_shader_parameter("albedo_tex", CHIP_COLOR_TEX)
	_chip_mat.set_shader_parameter("has_normal", true)
	_chip_mat.set_shader_parameter("normal_tex", CHIP_NORMAL_TEX)
	_chip_mat.set_shader_parameter("albedo_color", Color.WHITE)
	_chip_mat.set_shader_parameter("metallic", 0.45)
	_chip_mat.set_shader_parameter("roughness", 0.34)
	_chip_mat.set_shader_parameter("vertex_tint", true)
	_chip_mat.set_shader_parameter("glow", 0.05)
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, _chip_mat)
	mm.mesh = mesh
	mm.instance_count = MAX_VISIBLE
	var hidden := Transform3D(Basis(), Vector3(0.0, -500.0, 0.0))
	for i in MAX_VISIBLE:
		mm.set_instance_transform(i, hidden)
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Far LOD: lightweight 8-segment procedural coin for chips > 9 m away
	_far_mat = ShaderMaterial.new()
	_far_mat.shader = CHIP_SHADER
	_far_mat.set_shader_parameter("has_albedo", true)
	_far_mat.set_shader_parameter("albedo_tex", FACE_TEX)
	_far_mat.set_shader_parameter("has_normal", false)
	_far_mat.set_shader_parameter("albedo_color", Color.WHITE)
	_far_mat.set_shader_parameter("metallic", 0.45)
	_far_mat.set_shader_parameter("roughness", 0.34)
	_far_mat.set_shader_parameter("vertex_tint", true)
	_far_mat.set_shader_parameter("glow", 0.05)
	var far_mesh := CoinMeshBuilder.build(COIN_RADIUS, COIN_THICK, 8)
	for i in far_mesh.get_surface_count():
		far_mesh.surface_set_material(i, _far_mat)
	_far_mm = MultiMesh.new()
	_far_mm.transform_format = MultiMesh.TRANSFORM_3D
	_far_mm.use_colors = true
	_far_mm.mesh = far_mesh
	_far_mm.instance_count = MAX_VISIBLE
	_far_mm.visible_instance_count = 0
	_far_node = MultiMeshInstance3D.new()
	_far_node.multimesh = _far_mm
	_far_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_far_node)


func _first_mesh(scene: PackedScene) -> Mesh:
	if scene == null:
		return null
	var inst: Node = scene.instantiate()
	var mesh: Mesh = null
	for child in inst.find_children("*", "MeshInstance3D", true, false):
		mesh = (child as MeshInstance3D).mesh
		break
	inst.free()
	return mesh


func _build_grid() -> void:
	_grid_n = int(floor((hall_half * 2.0) / GRID_STEP))
	var span := float(_grid_n - 1) * GRID_STEP
	_origin_xz = Vector2(-span * 0.5, -span * 0.5)
	var total_cols := _grid_n * _grid_n
	_col_h.resize(total_cols)
	_col_jitter_x.resize(total_cols)
	_col_jitter_z.resize(total_cols)
	_col_seed.resize(total_cols)
	_col_slots.resize(total_cols)
	_total_remaining = 0

	for ix in _grid_n:
		var x := _origin_xz.x + float(ix) * GRID_STEP
		for iz in _grid_n:
			var z := _origin_xz.y + float(iz) * GRID_STEP
			var c := ix * _grid_n + iz
			_col_jitter_x[c] = randf_range(-0.045, 0.045)
			_col_jitter_z[c] = randf_range(-0.045, 0.045)
			_col_seed[c] = randi()
			_col_slots[c] = {}

			var target_y := _initial_height(x, z)
			var count := maxi(0, int(round(target_y / COIN_THICK)))
			_col_h[c] = count
			_total_remaining += count


## Solid dark deck under the entire chip field. Fills every gap between
## discs so you never see the void through the pile.
## Extended to cover the full atrium including central void with margin.
func _build_deck() -> void:
	var span := hall_half * 2.0 + 8.0  # Extra margin to cover void edges
	var plane := PlaneMesh.new()
	plane.size = Vector2(span, span)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.04, 0.025, 0.015)
	mat.roughness = 0.98
	mat.metallic = 0.0
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	mi.position = Vector3(0.0, DECK_Y_OFFSET, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	# Extra: solid cylinder under the central void area (r < void_half + 2)
	# Guarantees zero gaps in the dome center even if column grid is sparse there.
	var cyl_mesh := CylinderMesh.new()
	cyl_mesh.height = 0.02
	cyl_mesh.top_radius = void_half + 2.0
	cyl_mesh.bottom_radius = void_half + 2.0
	var cyl_mat := mat.duplicate() as StandardMaterial3D
	cyl_mat.albedo_color = Color(0.03, 0.02, 0.01)
	var cyl_mi := MeshInstance3D.new()
	cyl_mi.mesh = cyl_mesh
	cyl_mi.material_override = cyl_mat
	cyl_mi.position = Vector3(0.0, DECK_Y_OFFSET + 0.01, 0.0)
	cyl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cyl_mi)


## One cheap cylinder per column fills the space beneath the exposed top/side
## chips. The shader paints a coin-edge band for every layer, so the whole pile
## reads as solid stacks with no black gaps all the way down.
func _build_cores() -> void:
	var cyl := CylinderMesh.new()
	cyl.height = 1.0
	cyl.top_radius = CORE_RADIUS
	cyl.bottom_radius = CORE_RADIUS
	cyl.radial_segments = 16
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cyl
	var total := _grid_n * _grid_n
	mm.instance_count = total
	mm.visible_instance_count = total

	var mat := ShaderMaterial.new()
	mat.shader = CORE_SHADER
	mat.set_shader_parameter("coin_thick", COIN_THICK)

	_core_node = MultiMeshInstance3D.new()
	_core_node.multimesh = mm
	_core_node.material_override = mat
	_core_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core_node.extra_cull_margin = 2.0
	add_child(_core_node)
	_core_mm = mm

	for ix in _grid_n:
		for iz in _grid_n:
			_update_core(ix * _grid_n + iz)


func _update_core(c: int) -> void:
	if _core_mm == null:
		return
	var ix := c / _grid_n
	var iz := c % _grid_n
	var cx := _origin_xz.x + float(ix) * GRID_STEP
	var cz := _origin_xz.y + float(iz) * GRID_STEP
	var h := float(_col_h[c]) * COIN_THICK
	if h <= 0.001:
		var tiny := Basis().scaled(Vector3(0.001, 0.001, 0.001))
		_core_mm.set_instance_transform(c, Transform3D(tiny, Vector3(cx, -100.0, cz)))
		return
	var basis := Basis().scaled(Vector3(1.0, h, 1.0))
	_core_mm.set_instance_transform(c, Transform3D(basis, Vector3(cx, h * 0.5, cz)))


func _initial_height(x: float, z: float) -> float:
	# Organic rolling dunes of stacked coins filling the entire atrium up to
	# ~20.5-23.2 m, except for a tiny cleared pocket around the top-floor spawn.
	var h := top_floor_y + 4.0  # Raised base height for more "buried" feel
	h += 1.8 * sin(x * 0.19 + 0.5) * cos(z * 0.17 - 0.3)
	h += 0.9 * sin(x * 0.44 - z * 0.39 + 1.4)
	h += 0.35 * sin(x * 0.95 + z * 0.88 - 0.8)
	# Central void: massive dome rising well above the ring, no hollows.
	var r_center := sqrt(x * x + z * z)
	if r_center < void_half + 2.0:
		# Steeper, taller dome: 2.5m peak at center, smooth falloff
		var t := r_center / (void_half + 2.0)
		h += 2.5 * (1.0 - t * t)  # Quadratic falloff = fuller center

	# Tiny spawn pocket at (0, 14) on the top floor (y = 18.0)
	var d_spawn := Vector2(x, z).distance_to(SPAWN_POS)
	if d_spawn < SPAWN_CLEAR_R:
		return top_floor_y
	if d_spawn < SPAWN_SLOPE_R:
		var t := (d_spawn - SPAWN_CLEAR_R) / (SPAWN_SLOPE_R - SPAWN_CLEAR_R)
		t = t * t * (3.0 - 2.0 * t)
		return lerpf(top_floor_y, h, t)
	return h


## Carve a walkable apron around the slot rows and exchange booths that stand in
## the start bowl, lowering their columns to just under the floor slab. No chip
## is then trapped inside a cabinet.
##
## Only these machines are carved: the tables are sunk into the dune by design,
## the far slot row stays buried, and carving a shaft into the open dune would
## leave a one-way pit. The start bowl's trench joins the spawn pocket, so a
## player who drops into it can always walk back out.
func _carve_machine_clearance() -> int:
	var atrium := get_tree().get_first_node_in_group("atrium")
	if atrium == null or not atrium.has_method("machine_zones"):
		return 0
	var removed := 0
	for z_var in atrium.machine_zones():
		var zone: Dictionary = z_var
		var kind := str(zone.get("kind", ""))
		if kind != "slot" and kind != "exchange":
			continue
		var pos: Vector3 = zone.get("pos", Vector3.ZERO)
		var half: Vector2 = zone.get("half", Vector2.ZERO)
		# Every floor shares the same footprint, so match by height too: only
		# the row standing on the walkable top floor may be carved.
		if absf(pos.y - top_floor_y) > 1.0:
			continue
		if Vector2(pos.x, pos.z).distance_to(SPAWN_POS) > SPAWN_SLOPE_R:
			continue
		var floor_y: float = pos.y
		# Keep the column fully below the floor slab. A chip left flush with
		# the floor is hidden by the cabinet yet still counted, which used to
		# make 100% completion impossible.
		var keep := maxi(0, int(floor((floor_y - CLEAR_BELOW_FLOOR) / COIN_THICK)))
		var ix0 := clampi(int(ceil((pos.x - half.x - _origin_xz.x) / GRID_STEP)), 0, _grid_n - 1)
		var ix1 := clampi(int(floor((pos.x + half.x - _origin_xz.x) / GRID_STEP)), 0, _grid_n - 1)
		var iz0 := clampi(int(ceil((pos.z - half.y - _origin_xz.y) / GRID_STEP)), 0, _grid_n - 1)
		var iz1 := clampi(int(floor((pos.z + half.y - _origin_xz.y) / GRID_STEP)), 0, _grid_n - 1)
		for ix in range(ix0, ix1 + 1):
			for iz in range(iz0, iz1 + 1):
				var c := ix * _grid_n + iz
				var h := _col_h[c]
				if h <= 0 or h <= keep:
					continue
				removed += h - keep
				_col_h[c] = keep
	return removed


func _build_collision() -> void:
	_hm_shape = HeightMapShape3D.new()
	_hm_shape.map_width = _grid_n
	_hm_shape.map_depth = _grid_n
	_hm_data.resize(_grid_n * _grid_n)
	for ix in _grid_n:
		for iz in _grid_n:
			var c := ix * _grid_n + iz
			# HeightMapShape3D indexes [z * width + x]
			_hm_data[iz * _grid_n + ix] = float(_col_h[c]) * COIN_THICK
	_hm_shape.map_data = _hm_data

	var cs := CollisionShape3D.new()
	cs.shape = _hm_shape
	cs.scale = Vector3(GRID_STEP, 1.0, GRID_STEP)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("chip_surface", true)
	body.add_child(cs)

	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(GRID_STEP, 1.0, GRID_STEP)
	for i in MAX_WALL_COLLIDERS:
		var wcs := CollisionShape3D.new()
		wcs.shape = box_shape
		wcs.disabled = true
		body.add_child(wcs)
		_wall_shapes.append(wcs)

	add_child(body)
	_refresh_wall_colliders()


func _refresh_wall_colliders() -> void:
	var w_idx := 0
	var floor_h_count := int(round(top_floor_y / COIN_THICK))
	for ix in _grid_n:
		for iz in _grid_n:
			if w_idx >= MAX_WALL_COLLIDERS:
				break
			var c := ix * _grid_n + iz
			var h := _col_h[c]
			if h <= floor_h_count:
				continue
			var min_n := _col_min_neighbor(ix, iz)
			if min_n < h:
				var cx := _origin_xz.x + float(ix) * GRID_STEP
				var cz := _origin_xz.y + float(iz) * GRID_STEP
				var box_h := float(h - floor_h_count) * COIN_THICK
				var wcs := _wall_shapes[w_idx]
				wcs.disabled = false
				wcs.scale = Vector3(1.0, maxf(box_h, 0.1), 1.0)
				wcs.position = Vector3(cx, top_floor_y + box_h * 0.5, cz)
				w_idx += 1
	for i in range(w_idx, MAX_WALL_COLLIDERS):
		_wall_shapes[i].disabled = true


func _update_collision_cell(ix: int, iz: int) -> void:
	var c := ix * _grid_n + iz
	_hm_data[iz * _grid_n + ix] = float(_col_h[c]) * COIN_THICK
	_hm_shape.map_data = _hm_data
	_refresh_wall_colliders()


## Apply every queued column change in one pass: one exposed-list rebuild and
## one heightmap upload/collider refresh per click instead of per chip.
func _flush_batch() -> void:
	if _exposed_dirty:
		_exposed_dirty = false
		_rebuild_exposed_list()
	if _dirty_cells.is_empty():
		return
	for key in _dirty_cells.keys():
		var c: int = int(key)
		var ix := c / _grid_n
		var iz := c % _grid_n
		_hm_data[iz * _grid_n + ix] = float(_col_h[c]) * COIN_THICK
	_dirty_cells.clear()
	_hm_shape.map_data = _hm_data
	_refresh_wall_colliders()


# --- persistence -----------------------------------------------------------

## Compact snapshot of every column height. Jitter and denomination are visual
## only, so only the heights need to be stored to keep picked chips picked.
func save_state() -> Dictionary:
	return {"grid_n": _grid_n, "heights": Array(_col_h)}


## Restore a saved column-height grid and rebuild every derived structure:
## painted cores, collision heightmap/walls, exposed surface and the HUD count.
func apply_saved_state(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	if int(data.get("grid_n", 0)) != _grid_n:
		return false
	var heights: Variant = data.get("heights", null)
	if not (heights is Array):
		return false
	var arr: Array = heights
	if arr.size() != _col_h.size():
		return false

	_total_remaining = 0
	for c in _col_h.size():
		var h: int = maxi(0, int(arr[c]))
		_col_h[c] = h
		_total_remaining += h

	# Older saves can contain chips that were baked into the slot cabinets or
	# the exchange booth. Re-carve the clearance on every load so those stuck
	# chips are removed from the count instead of blocking completion forever.
	var carved := _carve_machine_clearance()
	if carved > 0:
		print("CARVE_DIAG load_removed=%d remaining=%d" % [carved, _total_remaining - carved])
		_total_remaining -= carved

	# Drop every existing allocation so the rebuild below starts from a clean
	# slate (no stale flying slots, no leaked multimesh instances).
	for c in _col_slots.size():
		_col_slots[c] = {}
	_slot_state.fill(SLOT_FREE)
	_free_slots.resize(MAX_VISIBLE)
	for i in MAX_VISIBLE:
		_free_slots[i] = MAX_VISIBLE - 1 - i
	_flying.clear()
	_dirty_cells.clear()
	_exposed_dirty = false

	for ix in _grid_n:
		for iz in _grid_n:
			var c := ix * _grid_n + iz
			_update_core(c)
			_hm_data[iz * _grid_n + ix] = float(_col_h[c]) * COIN_THICK
	_hm_shape.map_data = _hm_data
	_refresh_wall_colliders()
	_rebuild_all_exposed()
	GameState.set_remaining_chips(_total_remaining)
	return true


# --- exposed-only MultiMesh management -------------------------------------

func _col_min_neighbor(ix: int, iz: int) -> int:
	var m := _col_h[ix * _grid_n + iz]
	if ix > 0:
		m = mini(m, _col_h[(ix - 1) * _grid_n + iz])
	if ix < _grid_n - 1:
		m = mini(m, _col_h[(ix + 1) * _grid_n + iz])
	if iz > 0:
		m = mini(m, _col_h[ix * _grid_n + (iz - 1)])
	if iz < _grid_n - 1:
		m = mini(m, _col_h[ix * _grid_n + (iz + 1)])
	return m


func _rebuild_all_exposed() -> void:
	for ix in _grid_n:
		for iz in _grid_n:
			_sync_column_exposed(ix, iz)
	_rebuild_exposed_list()


func _sync_column_exposed(ix: int, iz: int) -> void:
	var c := ix * _grid_n + iz
	var h := _col_h[c]
	var slots: Dictionary = _col_slots[c]
	if h <= 0:
		for layer in slots.keys():
			_free_slot(slots[layer])
		slots.clear()
		return

	var min_n := _col_min_neighbor(ix, iz)
	var start_layer := maxi(0, mini(min_n - 1, h - 2))
	var end_layer := h - 1

	# Free any slots outside [start_layer, end_layer]
	for layer in slots.keys():
		if layer < start_layer or layer > end_layer:
			_free_slot(slots[layer])
			slots.erase(layer)

	# Allocate newly exposed layers
	var cx := _origin_xz.x + float(ix) * GRID_STEP + _col_jitter_x[c]
	var cz := _origin_xz.y + float(iz) * GRID_STEP + _col_jitter_z[c]
	for layer in range(start_layer, end_layer + 1):
		if slots.has(layer):
			continue
		if _free_slots.is_empty():
			break
		var s := _free_slots[_free_slots.size() - 1]
		_free_slots.remove_at(_free_slots.size() - 1)
		slots[layer] = s
		_slot_state[s] = SLOT_EXPOSED
		_slot_col[s] = c
		_slot_layer[s] = layer

		# Deterministic per-(col, layer) jitter & denomination
		var hsh := int(abs((_col_seed[c] * 73856093) ^ (layer * 19349663)))
		var jx := float((hsh % 101) - 50) * 0.00055
		var jz := float(((hsh / 101) % 101) - 50) * 0.00055
		var yaw := float(hsh % 360) * 0.0174533
		var pos := Vector3(cx + jx, (float(layer) + 0.5) * COIN_THICK, cz + jz)
		var rot := Vector3(0.0, yaw, 0.0)
		_slot_pos[s] = pos
		_slot_rot[s] = rot
		_slot_vel[s] = Vector3.ZERO

		var val := _denom_from_hash(hsh)
		_slot_val[s] = val
		var shade := 0.88 if layer < end_layer else 1.0
		var col := _chip_color(val, hsh)
		var final_col := Color(col.r * shade, col.g * shade, col.b * shade, 1.0)
		_slot_color[s] = final_col
		multimesh.set_instance_color(s, final_col)
		_write_instance(s, pos, rot, 1.0)


func _free_slot(s: int) -> void:
	if _slot_state[s] == SLOT_FREE:
		return
	_slot_state[s] = SLOT_FREE
	_free_slots.append(s)


func _rebuild_exposed_list() -> void:
	_exposed_list.clear()
	for i in MAX_VISIBLE:
		if _slot_state[i] == SLOT_EXPOSED:
			_exposed_list.append(i)
	_lod_dirty = true


func _refresh_lod() -> void:
	if _player == null or multimesh == null or _far_mm == null:
		return
	_lod_dirty = false
	_last_lod_pos = _player.global_position
	var near_n := 0
	var far_n := 0
	var near_r_sq := 81.0 # 9 m radius for full cheap-black chip.glb

	for s in _exposed_list:
		if _slot_state[s] != SLOT_EXPOSED:
			continue
		var pos := _slot_pos[s]
		var rot := _slot_rot[s]
		var col := _slot_color[s]
		if pos.distance_squared_to(_last_lod_pos) <= near_r_sq:
			var basis := Basis.from_euler(rot).scaled(_chip_scale_vec)
			multimesh.set_instance_transform(near_n, Transform3D(basis, pos))
			multimesh.set_instance_color(near_n, col)
			near_n += 1
		else:
			var basis := Basis.from_euler(rot)
			_far_mm.set_instance_transform(far_n, Transform3D(basis, pos))
			_far_mm.set_instance_color(far_n, col)
			far_n += 1

	for s in _flying:
		var pos := _slot_pos[s]
		var rot := _slot_rot[s]
		var col := _slot_color[s]
		var basis := Basis.from_euler(rot).scaled(_chip_scale_vec)
		multimesh.set_instance_transform(near_n, Transform3D(basis, pos))
		multimesh.set_instance_color(near_n, col)
		_slot_col[s] = near_n # reuse _slot_col for flying mm index
		near_n += 1

	multimesh.visible_instance_count = near_n
	_far_mm.visible_instance_count = far_n


func _denom_from_hash(hsh: int) -> int:
	var r := float(hsh % 1000) / 1000.0
	if r > 0.982:
		return 100
	if r > 0.942:
		return 25
	if r > 0.862:
		return 5
	return 1


func _chip_color(value: int, hsh: int) -> Color:
	match value:
		100:
			return Color(0.95, 0.96, 1.0)
		25:
			return Color(0.28, 0.62, 0.78)
		5:
			return Color(0.92, 0.30, 0.30)
		_:
			var v := float(hsh % 100) / 100.0
			return Color(1.0, 0.74 + v * 0.12, 0.20 + v * 0.12)


# --- interaction & suction -------------------------------------------------

## Clean crosshair pick. The crosshair ray must actually land on the chip
## surface (the heightmap body); then we grab the exposed chip at that exact
## spot. Bare deck / concrete slab has no chip_surface meta, so clicking the
## grey floor can never pull a chip out of a neighbouring stack.
func _find_target(cam: Camera3D, reach: float) -> int:
	if _total_remaining <= 0:
		return -1
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * reach)
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return -1
	var col: Object = hit.get("collider")
	if col == null or not col.has_meta("chip_surface"):
		return -1

	var point: Vector3 = hit["position"]
	var best := -1
	var best_d := COIN_RADIUS * COIN_RADIUS * 1.44
	for s in _exposed_list:
		if _slot_state[s] != SLOT_EXPOSED:
			continue
		var d := _slot_pos[s].distance_squared_to(point)
		if d < best_d:
			best_d = d
			best = s
	return best


func try_click(cam: Camera3D, reach: float) -> bool:
	if _player == null or _total_remaining <= 0:
		return false
	if GameState.is_inventory_full():
		GameState.notice.emit(
			"Inventory full (%d/%d)! Dump chips at a Cash Exchange." % [GameState.inventory, GameState.max_inventory()],
			2
		)
		return false

	var capacity := maxi(1, Stats.get_int("pickup_capacity"))
	var room := GameState.max_inventory() - GameState.inventory - _flying.size()
	if room <= 0 or _flying.size() >= MAX_IN_FLIGHT:
		return false

	var best := _find_target(cam, reach)
	if best == -1:
		return false

	# `hand_pull` is how many chips one hand click grabs (default 1; the
	# Two-Handed Grab ability raises it). `pickup_capacity` is the extra
	# chips-per-click stat: every rank adds one chip to the same click, for
	# both tools, so "Greedy Grip" is felt on the very next click.
	var hand_pull := maxi(1, Stats.get_int("hand_pull"))
	var pull := mini(hand_pull + capacity - 1, room)

	var center := _slot_pos[best]
	_pop_and_launch(best)

	var left := pull - 1
	if left > 0:
		var candidates: Array[int] = []
		for s in _exposed_list:
			if _slot_state[s] == SLOT_EXPOSED and _slot_pos[s].distance_squared_to(center) < 2.25:
				candidates.append(s)
		for s in candidates:
			if left <= 0:
				break
			if _slot_state[s] == SLOT_EXPOSED:
				_pop_and_launch(s)
				left -= 1
	_flush_batch()
	return true


func _pop_and_launch(s: int) -> void:
	if _slot_state[s] != SLOT_EXPOSED:
		return
	var c := _slot_col[s]
	var ix := c / _grid_n
	var iz := c % _grid_n
	var top_layer := _col_h[c] - 1
	if top_layer < 0:
		return

	# Always pop from the top of that column so no floating coins ever remain
	var slots: Dictionary = _col_slots[c]
	var top_s: int = slots.get(top_layer, -1)
	if top_s == -1:
		return

	slots.erase(top_layer)
	_col_h[c] = top_layer
	_total_remaining -= 1
	_update_core(c)
	_dirty_cells[c] = true

	_slot_state[top_s] = SLOT_FLYING
	_slot_vel[top_s] = Vector3.ZERO
	_flying.append(top_s)

	# Refresh 3x3 columns around (ix, iz) to expose newly uncovered coins
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var nx := ix + dx
			var nz := iz + dz
			if nx >= 0 and nx < _grid_n and nz >= 0 and nz < _grid_n:
				_sync_column_exposed(nx, nz)
	_exposed_dirty = true


func _advance(delta: float) -> void:
	var target := _player.global_position + Vector3(0.0, 0.9, 0.0)
	var accel := Stats.get_stat("suction_accel")
	var top_speed := Stats.get_stat("max_suction_speed")
	var i := _flying.size() - 1
	while i >= 0:
		var s := _flying[i]
		var pos := _slot_pos[s]
		var rot := _slot_rot[s]
		var to_target := target - pos
		var dist := to_target.length()

		if dist <= collect_radius:
			_collect(s)
			_flying.remove_at(i)
			i -= 1
			continue

		var dir := to_target / maxf(dist, 0.001)
		var vel := _slot_vel[s] + dir * accel * delta
		if vel.length() > top_speed:
			vel = vel.normalized() * top_speed
		_slot_vel[s] = vel

		pos += vel * delta
		rot.y += delta * 8.0
		_slot_pos[s] = pos
		_slot_rot[s] = rot
		var mm_i := _slot_col[s]
		if mm_i >= 0 and mm_i < multimesh.visible_instance_count:
			_write_instance(mm_i, pos, rot, 1.0)
		i -= 1


func _collect(s: int, value_mult: float = 1.0) -> void:
	if _slot_state[s] == SLOT_FREE:
		return
	var val := _slot_val[s]
	_slot_state[s] = SLOT_FREE
	_free_slots.append(s)
	_lod_dirty = true
	GameState.decrement_remaining_chips()
	GameState.collect_chip(float(val) * value_mult)


func set_chip_glow(g: float) -> void:
	if _chip_mat != null:
		_chip_mat.set_shader_parameter("glow", g)
	if _far_mat != null:
		_far_mat.set_shader_parameter("glow", g)


func _write_instance(idx: int, pos: Vector3, rot: Vector3, s: float) -> void:
	var basis := Basis.from_euler(rot).scaled(_chip_scale_vec * s)
	multimesh.set_instance_transform(idx, Transform3D(basis, pos))


func _build_cursor() -> void:
	_cursor = MeshInstance3D.new()
	var disk := PlaneMesh.new()
	disk.size = Vector2(COIN_RADIUS * 2.15, COIN_RADIUS * 2.15)
	_cursor.mesh = disk
	var mat := ShaderMaterial.new()
	mat.shader = CURSOR_SHADER
	_cursor.material_override = mat
	_cursor.top_level = true
	_cursor.visible = false
	add_child(_cursor)


func _tick_cursor(delta: float) -> void:
	if _cursor == null:
		return
	_cursor_timer -= delta
	if _cursor_timer > 0.0:
		return
	_cursor_timer = 0.05
	if _player == null:
		_cursor.visible = false
		return
	var cam := _player.get_node_or_null("Head/Camera") as Camera3D
	if cam == null:
		return
	var reach := Stats.get_stat("collect_reach")
	var s := _find_target(cam, reach)
	if s == -1:
		_cursor.visible = false
	else:
		_cursor.visible = true
		# Sit just above the chip surface so the disk renders on top without
		# z-fighting with the chip face.
		_cursor.global_position = _slot_pos[s] + Vector3(0.0, COIN_THICK * 0.6, 0.0)


# ------------------------------------------------------------ magnet tool ----

func _build_magnet_ring() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.94
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 8
	_magnet_ring_mat = StandardMaterial3D.new()
	_magnet_ring_mat.albedo_color = Color(0.35, 0.85, 1.0, 0.85)
	_magnet_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_magnet_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_magnet_ring_mat.emission_enabled = true
	_magnet_ring_mat.emission = Color(0.30, 0.80, 1.0)
	_magnet_ring_mat.emission_energy_multiplier = 2.5
	_magnet_ring = MeshInstance3D.new()
	_magnet_ring.mesh = torus
	_magnet_ring.material_override = _magnet_ring_mat
	_magnet_ring.top_level = true
	_magnet_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_magnet_ring.visible = false
	add_child(_magnet_ring)


## F key / left click once unlocked. Pulls the top chip off nearby columns,
## up to the magnet's pull count. Instant: no cooldown on the tool itself.
func activate_magnet() -> bool:
	if _player == null:
		return false
	if not GameState.magnet_unlocked:
		GameState.notice.emit("Magnet not unlocked — buy Field Coil in PROFICIENCIES", 0)
		return false
	var room := GameState.max_inventory() - GameState.inventory - _flying.size()
	if room <= 0:
		GameState.notice.emit("Inventory full — dump chips first", 2)
		return false

	var radius := Stats.get_stat("magnet_radius")
	_magnet_ring_max = radius
	_magnet_ring_t = 0.001
	_magnet_ring.visible = true
	_magnet_ring.scale = Vector3.ONE * 0.1
	_magnet_ring.global_position = _player.global_position + Vector3(0.0, 0.12, 0.0)
	_magnet_ring_mat.albedo_color = Color(0.35, 0.85, 1.0, 0.85)
	_magnet_ring_mat.emission = Color(0.30, 0.80, 1.0)

	var origin := _player.global_position
	var capacity := maxi(1, Stats.get_int("pickup_capacity"))
	var pull := mini(room, maxi(1, Stats.get_int("magnet_pull") + capacity - 1))
	var pulled := _pull_from_radius(origin, radius, pull)
	_flush_batch()
	if pulled <= 0:
		GameState.notice.emit("Nothing in magnet range", 0)
		return false

	GameState.notice.emit("MAGNET — pulled %d chips" % pulled, 1)
	return true


## Pull the top chip off up to `want` columns inside `radius` of `origin`.
func _pull_from_radius(origin: Vector3, radius: float, want: int) -> int:
	var r2 := radius * radius
	var cols: Dictionary = {}
	for s in _exposed_list:
		if _slot_state[s] == SLOT_EXPOSED and _slot_pos[s].distance_squared_to(origin) <= r2:
			cols[_slot_col[s]] = true

	var top_speed := Stats.get_stat("max_suction_speed")
	var pulled := 0
	for c_var in cols.keys():
		if pulled >= want:
			break
		var c: int = int(c_var)
		var h := _col_h[c]
		if h <= 0:
			continue
		var slots: Dictionary = _col_slots[c]
		var top_s: int = slots.get(h - 1, -1)
		if top_s == -1:
			continue
		_pop_and_launch(top_s)
		pulled += 1
		if not _flying.is_empty():
			var fs: int = _flying[_flying.size() - 1]
			var dirv := (origin + Vector3(0.0, 1.0, 0.0) - _slot_pos[fs]).normalized()
			_slot_vel[fs] = dirv * top_speed * 0.65
	return pulled


## Remove the top chip of a column and bank it immediately, with no in-flight
## animation. Used by Gold Rush, which vacuums chips instantly. This keeps the
## column height, the painted core and the heightmap in sync — collecting an
## exposed slot without popping its column would leave a ghost stack behind.
func _pop_column_and_collect(c: int, value_mult: float) -> bool:
	var h := _col_h[c]
	if h <= 0:
		return false
	var slots: Dictionary = _col_slots[c]
	var top_layer := h - 1
	var top_s: int = slots.get(top_layer, -1)
	if top_s == -1:
		return false
	slots.erase(top_layer)
	_col_h[c] = top_layer
	_total_remaining -= 1
	_update_core(c)
	_dirty_cells[c] = true

	var ix := c / _grid_n
	var iz := c % _grid_n
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var nx := ix + dx
			var nz := iz + dz
			if nx >= 0 and nx < _grid_n and nz >= 0 and nz < _grid_n:
				_sync_column_exposed(nx, nz)
	_exposed_dirty = true
	_collect(top_s, value_mult)
	return true


## ABILITY (Q) — Pulse Nova. A big shockwave that yanks a huge handful of
## chips out of every column around you. Has a skill recharge, unlike the tool.
func pulse_nova() -> bool:
	if _player == null:
		return false
	if not GameState.has_ability("pulse_nova"):
		GameState.notice.emit("Pulse Nova not unlocked", 0)
		return false
	var room := GameState.max_inventory() - GameState.inventory - _flying.size()
	if room <= 0:
		GameState.notice.emit("Inventory full — dump chips first", 2)
		return false

	var origin := _player.global_position
	var radius := Stats.get_stat("magnet_radius") * 2.0
	var want := mini(room, maxi(1, Stats.get_int("magnet_pull") * 4))
	var pulled := _pull_from_radius(origin, radius, want)
	_flush_batch()
	if pulled <= 0:
		GameState.notice.emit("Pulse Nova found nothing", 0)
		return false

	_magnet_ring_max = radius
	_magnet_ring_t = 0.001
	_magnet_ring.visible = true
	_magnet_ring.scale = Vector3.ONE * 0.1
	_magnet_ring.global_position = origin + Vector3(0.0, 0.12, 0.0)
	_magnet_ring_mat.albedo_color = Color(0.45, 0.90, 1.0, 0.95)
	_magnet_ring_mat.emission = Color(0.35, 0.85, 1.0)
	Sfx.play("nova")
	GameState.notice.emit("PULSE NOVA — %d chips" % pulled, 1)
	return true


## ABILITY (R) — Gold Rush. Instantly vacuums nearby chips and pays 3x value
## for every one of them. Long recharge, big payoff.
func gold_rush() -> bool:
	if _player == null:
		return false
	if not GameState.has_ability("gold_rush"):
		GameState.notice.emit("Gold Rush not unlocked", 0)
		return false
	var room := GameState.max_inventory() - GameState.inventory - _flying.size()
	if room <= 0:
		GameState.notice.emit("Inventory full — dump chips first", 2)
		return false

	var origin := _player.global_position
	var radius := 8.0
	var want := mini(room, maxi(1, Stats.get_int("hand_pull") * 12))
	var r2 := radius * radius
	var cols: Dictionary = {}
	for s in _exposed_list:
		if _slot_state[s] != SLOT_EXPOSED:
			continue
		if _slot_pos[s].distance_squared_to(origin) > r2:
			continue
		cols[_slot_col[s]] = true
		if cols.size() >= want:
			break
	if cols.is_empty():
		GameState.notice.emit("Gold Rush found nothing", 0)
		return false

	var taken := 0
	for c_var in cols.keys():
		if _pop_column_and_collect(int(c_var), 3.0):
			taken += 1
	_flush_batch()

	_magnet_ring_max = radius
	_magnet_ring_t = 0.001
	_magnet_ring.visible = true
	_magnet_ring.scale = Vector3.ONE * 0.1
	_magnet_ring.global_position = origin + Vector3(0.0, 0.12, 0.0)
	_magnet_ring_mat.albedo_color = Color(1.0, 0.82, 0.30, 0.95)
	_magnet_ring_mat.emission = Color(1.0, 0.75, 0.25)
	Sfx.play("gold")
	GameState.notice.emit("GOLD RUSH — %d chips ×3 value" % taken, 1)
	return true


func _tick_magnet(delta: float) -> void:
	if _magnet_ring == null or _magnet_ring_t <= 0.0:
		return
	_magnet_ring_t += delta
	var p := clampf(_magnet_ring_t / 0.55, 0.0, 1.0)
	var s := lerpf(0.12, _magnet_ring_max, p)
	_magnet_ring.scale = Vector3(s, 1.0, s)
	_magnet_ring_mat.albedo_color.a = 0.85 * (1.0 - p)
	_magnet_ring_mat.emission_energy_multiplier = 2.5 * (1.0 - p)
	if p >= 1.0:
		_magnet_ring.visible = false
		_magnet_ring_t = 0.0


# ------------------------------------------------------------- auto tool -----

func _tick_auto(delta: float) -> void:
	var rate := Stats.get_stat("auto_pickup")
	if rate <= 0.0 or _player == null:
		return
	if GameState.is_inventory_full():
		return
	_auto_timer -= delta * rate
	if _auto_timer > 0.0:
		return
	_auto_timer = 1.0

	var origin := _player.global_position
	var best := -1
	var best_d := 400.0
	for s in _exposed_list:
		if _slot_state[s] != SLOT_EXPOSED:
			continue
		var d := _slot_pos[s].distance_squared_to(origin)
		if d < best_d:
			best_d = d
			best = s
	if best != -1:
		_pop_and_launch(best)
		_flush_batch()


# ------------------------------------------------------------ dump stream ----

func _build_dump_pool() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = CoinMeshBuilder.build(COIN_RADIUS, COIN_THICK, 8)
	mm.instance_count = DUMP_MAX
	mm.visible_instance_count = 0

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = FACE_TEX
	mat.vertex_color_use_as_albedo = true
	mat.metallic = 0.55
	mat.roughness = 0.38

	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_dump_mm = mm

	_dump_pos.resize(DUMP_MAX)
	_dump_vel.resize(DUMP_MAX)
	_dump_rot.resize(DUMP_MAX)
	_dump_ground.resize(DUMP_MAX)
	_dump_life.resize(DUMP_MAX)
	_dump_color.resize(DUMP_MAX)
	_dump_active.clear()
	_dump_free.clear()
	for i in range(DUMP_MAX - 1, -1, -1):
		_dump_free.append(i)


func _on_chip_dumped() -> void:
	if _player == null or _dump_mm == null or _dump_free.is_empty():
		return
	# Keep the stream small, low and short-lived so it never blankets the view.
	if _dump_active.size() >= 18:
		return
	var idx: int = _dump_free[_dump_free.size() - 1]
	_dump_free.remove_at(_dump_free.size() - 1)

	var cam := _player.get_node_or_null("Head/Camera") as Camera3D
	var fwd := Vector3.FORWARD
	var right := Vector3.RIGHT
	if cam != null:
		fwd = -cam.global_transform.basis.z
		right = cam.global_transform.basis.x
	# Spawn at waist height in front of the player, not at the eye — chips then
	# fall out of frame instead of filling it.
	var origin := _player.global_position + Vector3(0.0, 0.55, 0.0) + fwd * 0.5 + right * randf_range(-0.22, 0.22)
	_dump_pos[idx] = origin
	_dump_vel[idx] = fwd * 0.8 + right * randf_range(-0.35, 0.35) + Vector3(0.0, -0.5 + randf_range(-0.2, 0.2), 0.0)
	_dump_rot[idx] = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	_dump_ground[idx] = _player.global_position.y + 0.02
	_dump_life[idx] = 0.7 + randf() * 0.5
	var denoms: Array[int] = [1, 1, 1, 5, 25, 100]
	_dump_color[idx] = _chip_color(denoms[randi() % denoms.size()], randi())
	_dump_active.append(idx)


func _tick_dump(delta: float) -> void:
	if _dump_mm == null or _dump_active.is_empty():
		return
	var write := 0
	var i := _dump_active.size() - 1
	while i >= 0:
		var idx := _dump_active[i]
		_dump_life[idx] -= delta
		if _dump_life[idx] <= 0.0:
			_dump_active.remove_at(i)
			_dump_free.append(idx)
			i -= 1
			continue

		var p := _dump_pos[idx]
		var v := _dump_vel[idx]
		v.y -= 12.0 * delta
		p += v * delta
		var floor_y: float = _dump_ground[idx] + 0.05
		if p.y <= floor_y:
			p.y = floor_y
			if absf(v.y) > 1.2:
				v.y = -v.y * 0.28
				v.x *= 0.7
				v.z *= 0.7
			else:
				v = Vector3.ZERO
		_dump_pos[idx] = p
		_dump_vel[idx] = v
		var r := _dump_rot[idx]
		r.x += delta * 7.0
		r.y += delta * 5.0
		_dump_rot[idx] = r

		var basis := Basis.from_euler(r).scaled(_chip_scale_vec)
		_dump_mm.set_instance_transform(write, Transform3D(basis, p))
		_dump_mm.set_instance_color(write, _dump_color[idx])
		write += 1
		i -= 1
	_dump_mm.visible_instance_count = write
