extends Node3D
## Industrial casino atrium: four floors, a central void, steel railings,
## switchback stairs, bare industrial lights, machines on every level.
## Chips are handled separately by PickupField.

const FLOORS := 4
const FH := 6.0
const HALF := 20.0
const VOID_HALF := 8.0
const SLAB := 0.4
const WALL_H := FLOORS * FH + 1.0

const SLOTS: Array[PackedScene] = [
	preload("res://assets/models/slot_a.glb"),
	preload("res://assets/models/slot_b.glb"),
	preload("res://assets/models/slot_c.glb"),
]
const ROULETTE := preload("res://assets/models/roulette_table.glb")
const CARD := preload("res://assets/models/card_table.glb")
const BAR := preload("res://assets/models/bar_counter.glb")
const STOOL := preload("res://assets/models/bar_stool.glb")
const WHEEL_SHADER := preload("res://shaders/roulette_wheel.gdshader")

const SLOT_SYMBOLS: Array[String] = ["CHERRY", "LEMON", "BAR", "BELL", "SEVEN", "WILD"]

## 3D table-animation state (reels + wheel) driven by Tables signals.
## Each machine body carries a unique uid; only the cabinet that was played
## animates, never the whole bank.
var _machine_uid: int = 0
var _last_machine_uid: int = -1
var _slot_labels: Array[Label3D] = []
var _slot_label_uids: Array[int] = []
var _slot_spin_uid: int = -1
var _slot_spinning: bool = false
var _slot_spin_time: float = 0.0
var _slot_tick: float = 0.0
var _slot_sound_t: float = 0.0
var _slot_result_text: String = ""

var _roulette_wheels: Array[Node3D] = []
var _roulette_balls: Array[MeshInstance3D] = []
var _roulette_centers: Array[Vector3] = []
var _roulette_uids: Array[int] = []
var _roulette_spin_uid: int = -1
var _roulette_spinning: bool = false
var _roulette_time: float = 0.0
var _roulette_duration: float = 2.35
var _roulette_result: int = 0

## The chip dome in the void is solid enough to stand against: a cone collider
## keeps the player from wading inside it.
const MOUND_CENTER := Vector2(0.0, 2.5)
const MOUND_RADIUS := 8.4
const MOUND_PEAK := 10.5

var _mat_concrete: StandardMaterial3D
var _mat_concrete_dark: StandardMaterial3D
var _mat_steel: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_bulb: StandardMaterial3D
var _mat_steel_grime: StandardMaterial3D
var _mat_steel_bright: StandardMaterial3D
var _mat_hazard: StandardMaterial3D
var _mat_intake: StandardMaterial3D
var _mat_intake_inner: StandardMaterial3D
var _mat_glow_amber: StandardMaterial3D
var _tex_hazard: ImageTexture
var _tex_grime: ImageTexture

## Machine footprints used by the chip field: it carves the coin columns inside
## these boxes so no chip is ever stuck inside a cabinet or the exchange booth.
var machine_footprints: Array[Dictionary] = []
const MACHINE_APRON := 0.75


func _ready() -> void:
	add_to_group("atrium")
	_make_materials()
	_build_floors()
	_build_walls()
	_build_columns()
	_build_railings()
	_build_stairs()
	_build_ceiling()
	_build_lights()
	_build_machines()
	if not Tables.spin_started.is_connected(_on_spin_started):
		Tables.spin_started.connect(_on_spin_started)
	if not Tables.spin_finished.is_connected(_on_spin_finished):
		Tables.spin_finished.connect(_on_spin_finished)


func _process(delta: float) -> void:
	_tick_slot_anim(delta)
	_tick_roulette_anim(delta)


func _make_materials() -> void:
	_mat_concrete = _mat(Color(0.27, 0.27, 0.285), 0.0, 0.92)
	_mat_concrete_dark = _mat(Color(0.095, 0.095, 0.105), 0.0, 0.95)
	_mat_steel = _mat(Color(0.16, 0.17, 0.19), 0.85, 0.38)
	_mat_gold = _mat(Color(0.85, 0.62, 0.18), 0.95, 0.22)
	_mat_bulb = _mat(Color(1.0, 0.92, 0.75), 0.0, 0.3)
	_mat_bulb.emission_enabled = true
	_mat_bulb.emission = Color(1.0, 0.88, 0.66)
	_mat_bulb.emission_energy_multiplier = 4.0

	# Cash-exchange dispenser materials: brushed steel, a hazard band and an
	# amber intake glow. Textures are generated at load so the project stays
	# asset-free.
	_tex_grime = _make_grime_texture()
	_tex_hazard = _make_hazard_texture()

	_mat_steel_grime = _mat(Color(0.42, 0.44, 0.47), 0.82, 0.44)
	_mat_steel_grime.albedo_texture = _tex_grime
	_mat_steel_grime.uv1_scale = Vector3(2.0, 2.0, 2.0)

	_mat_steel_bright = _mat(Color(0.56, 0.58, 0.62), 0.9, 0.3)
	_mat_steel_bright.albedo_texture = _tex_grime
	_mat_steel_bright.uv1_scale = Vector3(1.2, 1.2, 1.2)

	_mat_hazard = _mat(Color(1.0, 1.0, 1.0), 0.25, 0.6)
	_mat_hazard.albedo_texture = _tex_hazard
	_mat_hazard.uv1_scale = Vector3(6.0, 1.0, 1.0)

	_mat_intake = _mat(Color(0.02, 0.02, 0.025), 0.5, 0.7)
	_mat_intake_inner = _mat(Color(0.015, 0.012, 0.01), 0.35, 0.85)
	_mat_intake_inner.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_glow_amber = _mat(Color(1.0, 0.55, 0.14), 0.0, 0.4)
	_mat_glow_amber.emission_enabled = true
	_mat_glow_amber.emission = Color(1.0, 0.42, 0.08)
	_mat_glow_amber.emission_energy_multiplier = 3.2


func _make_hazard_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var stripe := int(floor(float(x + y) / 10.0)) % 2
			img.set_pixel(x, y, Color(1.0, 0.78, 0.10) if stripe == 0 else Color(0.05, 0.05, 0.06))
	return ImageTexture.create_from_image(img)


## Brushed-metal sheet: vertical grain, panel seams every 64 px and a handful
## of darker scuffs. Reads as worn industrial steel instead of flat noise.
func _make_grime_texture() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var grain := PackedFloat32Array()
	grain.resize(256)
	for x in 256:
		grain[x] = rng.randf_range(0.70, 1.0)
	for y in 256:
		for x in 256:
			var v := grain[x] * rng.randf_range(0.94, 1.0)
			# horizontal panel seams
			if y % 64 < 2:
				v *= 0.5
			# occasional pitting / scuffs
			if (x * 13 + y * 7) % 233 == 0:
				v *= 0.55
			img.set_pixel(x, y, Color(v, v, v))
	return ImageTexture.create_from_image(img)


func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


# --- structure -------------------------------------------------------------

func _build_floors() -> void:
	# ground plate is full: the void only starts above it
	_box(Vector3(0, -SLAB * 0.5, 0), Vector3(HALF * 2, SLAB, HALF * 2), _mat_concrete)

	var ring := HALF - VOID_HALF
	for f in range(1, FLOORS):
		var y := f * FH
		var cy := y - SLAB * 0.5
		_box(Vector3(0, cy, -(VOID_HALF + ring * 0.5)), Vector3(HALF * 2, SLAB, ring), _mat_concrete)
		_box(Vector3(0, cy, VOID_HALF + ring * 0.5), Vector3(HALF * 2, SLAB, ring), _mat_concrete)
		_box(Vector3(-(VOID_HALF + ring * 0.5), cy, 0), Vector3(ring, SLAB, VOID_HALF * 2), _mat_concrete)
		_box(Vector3(VOID_HALF + ring * 0.5, cy, 0), Vector3(ring, SLAB, VOID_HALF * 2), _mat_concrete)

		# gold lip around the void edge
		_lip(Vector3(0, y + 0.015, -VOID_HALF + 0.09), Vector3(VOID_HALF * 2, 0.03, 0.18))
		_lip(Vector3(0, y + 0.015, VOID_HALF - 0.09), Vector3(VOID_HALF * 2, 0.03, 0.18))
		_lip(Vector3(-VOID_HALF + 0.09, y + 0.015, 0), Vector3(0.18, 0.03, VOID_HALF * 2 - 0.36))
		_lip(Vector3(VOID_HALF - 0.09, y + 0.015, 0), Vector3(0.18, 0.03, VOID_HALF * 2 - 0.36))

	# slab bands on the outside of the building, so the floors read from below
	for f in range(1, FLOORS):
		var y := f * FH - 0.2
		_box(Vector3(0, y, -HALF - 0.05), Vector3(HALF * 2 + 1.2, 0.55, 0.5), _mat_steel, false)
		_box(Vector3(0, y, HALF + 0.05), Vector3(HALF * 2 + 1.2, 0.55, 0.5), _mat_steel, false)


func _build_walls() -> void:
	var t := 0.6
	_box(Vector3(0, WALL_H * 0.5, -HALF - t * 0.5), Vector3(HALF * 2 + t * 2, WALL_H, t), _mat_concrete)
	_box(Vector3(0, WALL_H * 0.5, HALF + t * 0.5), Vector3(HALF * 2 + t * 2, WALL_H, t), _mat_concrete)
	_box(Vector3(-HALF - t * 0.5, WALL_H * 0.5, 0), Vector3(t, WALL_H, HALF * 2 + t * 2), _mat_concrete)
	_box(Vector3(HALF + t * 0.5, WALL_H * 0.5, 0), Vector3(t, WALL_H, HALF * 2 + t * 2), _mat_concrete)

	# pilasters every 5 m, gives the concrete some scale
	for f in FLOORS:
		for i in range(-3, 4):
			var p := i * 5.0
			_box(Vector3(p, f * FH + 2.5, -HALF + 0.15), Vector3(0.45, 5.0, 0.3), _mat_concrete_dark, false)
			_box(Vector3(p, f * FH + 2.5, HALF - 0.15), Vector3(0.45, 5.0, 0.3), _mat_concrete_dark, false)
			_box(Vector3(-HALF + 0.15, f * FH + 2.5, p), Vector3(0.3, 5.0, 0.45), _mat_concrete_dark, false)
			_box(Vector3(HALF - 0.15, f * FH + 2.5, p), Vector3(0.3, 5.0, 0.45), _mat_concrete_dark, false)


func _build_columns() -> void:
	# four steel columns rise through the void corners and tie the floors
	# together, so the slabs do not read as floating boxes
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(sx * (VOID_HALF + 0.45), WALL_H * 0.5, sz * (VOID_HALF + 0.45)),
				Vector3(0.5, WALL_H, 0.5), _mat_steel)


func _build_railings() -> void:
	for f in range(1, FLOORS):
		var y := f * FH
		var east_landing := f % 2 == 1

		# the void is fenced all the way round; the landing punches a gap in
		# the east or west rail so you can step straight onto the ring
		_rail_x(Vector3(-VOID_HALF, y, VOID_HALF), Vector3(VOID_HALF, y, VOID_HALF))
		_rail_x(Vector3(-VOID_HALF, y, -VOID_HALF), Vector3(VOID_HALF, y, -VOID_HALF))
		if east_landing:
			_rail_z(Vector3(VOID_HALF, y, -3.0), Vector3(VOID_HALF, y, VOID_HALF))
			_rail_z(Vector3(-VOID_HALF, y, -VOID_HALF), Vector3(-VOID_HALF, y, VOID_HALF))
		else:
			_rail_z(Vector3(VOID_HALF, y, -VOID_HALF), Vector3(VOID_HALF, y, VOID_HALF))
			_rail_z(Vector3(-VOID_HALF, y, -3.0), Vector3(-VOID_HALF, y, VOID_HALF))

		# south edge of the landing
		var cx := 6.25 if east_landing else -6.25
		_rail_x(Vector3(cx - 1.75, y, -3.0), Vector3(cx + 1.75, y, -3.0))


func _build_stairs() -> void:
	# switchback flights hugging the north edge of the void
	_flight(-7.5, 4.5, -6.6, 0.0)
	_landing(Vector3(6.25, FH, -5.5), Vector3(3.5, SLAB, 5.0))
	_flight(4.5, -4.5, -4.0, FH)
	_landing(Vector3(-6.25, 2.0 * FH, -5.5), Vector3(3.5, SLAB, 5.0))
	_flight(-7.5, 4.5, -6.6, 2.0 * FH)
	_landing(Vector3(6.25, 3.0 * FH, -5.5), Vector3(3.5, SLAB, 5.0))


func _build_ceiling() -> void:
	_box(Vector3(0, WALL_H + 0.2, 0), Vector3(HALF * 2 + 2, 0.4, HALF * 2 + 2), _mat_concrete_dark, false)

	# roof beams
	for i in range(-4, 5):
		_box(Vector3(i * 4.0, WALL_H - 0.25, 0), Vector3(0.35, 0.5, HALF * 2), _mat_steel, false)


# --- lights ----------------------------------------------------------------

func _build_lights() -> void:
	for f in FLOORS:
		var y := f * FH + 5.1
		for p in [Vector2(-13, -13), Vector2(13, 13)]:
			_bulb(Vector3(p.x, y, p.y), 1.7, 15.0, "light_wall")
		# strip lights over the slot banks so the cabinets read against the wall
		_bulb(Vector3(0, f * FH + 4.6, -HALF + 2.2), 2.6, 15.0, "light_wall")
		_bulb(Vector3(0, f * FH + 4.6, HALF - 2.2), 2.6, 15.0, "light_wall")
		# Shaft light down the void — but never inside the chip dome. Ground and
		# first floor are buried, so the pile is lit only from outside.
		if f >= 2:
			_light(Vector3(0, f * FH + 4.3, 0), 2.9, 21.0, Color(1.0, 0.86, 0.62), "light_chandelier")


func _bulb(pos: Vector3, energy: float, glow: float, group: String) -> void:
	_light(pos, energy, glow, Color(1.0, 0.9, 0.72), group)

	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.22
	mi.mesh = sm
	mi.material_override = _mat_bulb
	mi.position = pos
	add_child(mi)


func _light(pos: Vector3, energy: float, glow: float, color: Color, group: String) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = glow
	light.omni_attenuation = 1.25
	light.shadow_enabled = false
	add_child(light)
	light.add_to_group(group)


# --- machines --------------------------------------------------------------

# --- the chip dome ---------------------------------------------------------

func _build_mound_collider() -> void:
	# Cone hull: base ring at floor level plus the apex. The slope is steeper
	# than the player's floor angle, so you slide off instead of climbing in.
	var pts := PackedVector3Array()
	var segments := 24
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(Vector3(cos(a) * MOUND_RADIUS, 0.0, sin(a) * MOUND_RADIUS))
	pts.append(Vector3(0.0, MOUND_PEAK, 0.0))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(MOUND_CENTER.x, 0.0, MOUND_CENTER.y)
	body.add_child(cs)
	add_child(body)


func _build_machines() -> void:
	for f in FLOORS:
		var y := f * FH

		# slot banks along the north and south walls (bigger cabinets)
		var z_n := -HALF + 1.35
		var z_s := HALF - 1.35
		for i in 7:
			var x := -9.0 + i * 3.0
			_place(SLOTS[i % SLOTS.size()], Vector3(x, y, z_n), 0.0, Vector3(1.5, 2.85, 1.25), "slot", 1.65)
			_add_slot_display(Vector3(x, y + 3.05, z_n), _last_machine_uid)
			_place(SLOTS[(i + 1) % SLOTS.size()], Vector3(x, y, z_s), 180.0, Vector3(1.5, 2.85, 1.25), "slot", 1.65)
			_add_slot_display(Vector3(x, y + 3.05, z_s), _last_machine_uid)

		# tables in the corners of the ring
		_place(ROULETTE, Vector3(-13.0, y, 13.0), 0.0, Vector3(1.25, 1.05, 2.45), "roulette")
		_add_roulette_wheel(Vector3(-13.0, y + 1.12, 13.0), _last_machine_uid)
		_place(ROULETTE, Vector3(13.0, y, -13.0), 90.0, Vector3(1.25, 1.05, 2.45), "roulette")
		_add_roulette_wheel(Vector3(13.0, y + 1.12, -13.0), _last_machine_uid)
		_place(CARD, Vector3(13.0, y, 13.0), 0.0, Vector3(2.0, 1.0, 2.0), "card")
		_place(CARD, Vector3(-13.0, y, -13.0), 0.0, Vector3(2.0, 1.0, 2.0), "card")

		# cash exchange booth on every floor (west side) — dispose of chips only
		_build_exchange_booth(Vector3(-16.5, y, 0.0))

	# extra cash exchange right inside the top-floor spawn pocket
	_build_exchange_booth(Vector3(2.6, (FLOORS - 1) * FH, 14.0), -90.0)

	# bar only on the ground floor, east side
	_place(BAR, Vector3(16.0, 0, 0.0), 90.0, Vector3(7.0, 1.1, 1.2), "bar")
	for i in 4:
		_place(STOOL, Vector3(14.4, 0, -3.0 + i * 2.0), 0.0, Vector3(0.5, 0.85, 0.5))


func _build_exchange_booth(pos: Vector3, sign_yaw: float = 90.0) -> void:
	# Industrial chip shredder: brushed-steel cabinet, gold trim, hazard plinth,
	# a conical intake funnel with an amber throat, and a lit sign on both long
	# faces so it reads from either approach. `sign_yaw` is kept for the call
	# sites; the booth itself is symmetric.
	var body := _body(pos + Vector3(0.0, 0.75, 0.0), Vector3(1.6, 1.5, 2.8))
	body.set_meta("machine", "exchange")
	body.set_meta("machine_uid", _next_machine_uid())
	machine_footprints.append({
		"pos": pos,
		"half": Vector2(0.8 + MACHINE_APRON, 1.4 + MACHINE_APRON),
		"height": 2.4,
		"kind": "exchange",
	})

	# Cabinet shell, plinth, hazard band and gold waistline
	_box(pos + Vector3(0.0, 0.62, 0.0), Vector3(1.42, 1.02, 2.62), _mat_steel_grime, false)
	_box(pos + Vector3(0.0, 0.08, 0.0), Vector3(1.52, 0.16, 2.70), _mat_steel, false)
	_box(pos + Vector3(0.0, 0.24, 0.0), Vector3(1.50, 0.14, 2.68), _mat_hazard, false)
	_box(pos + Vector3(0.0, 1.10, 0.0), Vector3(1.50, 0.06, 2.68), _mat_gold, false)

	# Counter top and the conical intake hopper
	_box(pos + Vector3(0.0, 1.18, 0.0), Vector3(1.60, 0.10, 2.78), _mat_steel_bright, false)
	_frustum(pos + Vector3(0.0, 1.505, 0.0), 0.62, 0.30, 0.55, _mat_steel_bright)
	_frustum(pos + Vector3(0.0, 1.500, 0.0), 0.585, 0.28, 0.52, _mat_intake_inner)
	_torus(pos + Vector3(0.0, 1.785, 0.0), 0.62, 0.035, _mat_gold)
	_torus(pos + Vector3(0.0, 1.32, 0.0), 0.30, 0.028, _mat_glow_amber)
	_box(pos + Vector3(0.0, 1.255, 0.0), Vector3(0.42, 0.02, 0.42), _mat_glow_amber, false)

	# Both long faces: inset sign board, amber status strip, payout tray, rivets
	for side_i in 2:
		var side: float = -1.0 if side_i == 0 else 1.0
		var x: float = side * 0.715
		var yaw: float = 90.0 if side > 0.0 else -90.0

		_box(pos + Vector3(x, 0.80, 0.0), Vector3(0.03, 0.46, 1.92), _mat_intake, false)
		_box(pos + Vector3(x + side * 0.012, 1.045, 0.0), Vector3(0.02, 0.03, 1.70), _mat_glow_amber, false)

		_box(pos + Vector3(side * 0.79, 0.44, 0.0), Vector3(0.20, 0.09, 0.95), _mat_gold, false)
		_box(pos + Vector3(side * 0.79, 0.395, 0.0), Vector3(0.16, 0.02, 0.85), _mat_intake, false)

		for i in 5:
			var z := -1.10 + float(i) * 0.55
			_box(pos + Vector3(x + side * 0.02, 1.06, z), Vector3(0.04, 0.04, 0.04), _mat_gold, false)

		var sign_lbl := Label3D.new()
		sign_lbl.text = "CASH EXCHANGE"
		sign_lbl.font_size = 44
		sign_lbl.pixel_size = 0.0032
		sign_lbl.modulate = Color(1.0, 0.86, 0.48)
		sign_lbl.outline_size = 10
		sign_lbl.outline_modulate = Color(0.04, 0.025, 0.01, 0.95)
		sign_lbl.position = pos + Vector3(x + side * 0.03, 0.88, 0.0)
		sign_lbl.rotation_degrees.y = yaw
		add_child(sign_lbl)

		var sub_lbl := Label3D.new()
		sub_lbl.text = "DISPOSE CHIPS · NO PAYOUT"
		sub_lbl.font_size = 20
		sub_lbl.pixel_size = 0.0032
		sub_lbl.modulate = Color(0.88, 0.82, 0.68)
		sub_lbl.outline_size = 6
		sub_lbl.outline_modulate = Color(0.04, 0.025, 0.01, 0.9)
		sub_lbl.position = pos + Vector3(x + side * 0.03, 0.68, 0.0)
		sub_lbl.rotation_degrees.y = yaw
		add_child(sub_lbl)


## Open-ended cone: used for the hopper funnel.
func _frustum(pos: Vector3, top_r: float, bot_r: float, height: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = 32
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _torus(pos: Vector3, radius: float, tube: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - tube
	mesh.outer_radius = radius + tube
	mesh.rings = 48
	mesh.ring_segments = 8
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# --- machine animation ------------------------------------------------------

func _add_slot_display(pos: Vector3, uid: int) -> void:
	var lbl := Label3D.new()
	lbl.text = "·   ·   ·"
	lbl.font_size = 64
	lbl.outline_size = 18
	lbl.modulate = Color(1.0, 0.86, 0.45, 1.0)
	lbl.outline_modulate = Color(0.02, 0.015, 0.01, 0.95)
	lbl.pixel_size = 0.0030
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.position = pos
	add_child(lbl)
	_slot_labels.append(lbl)
	_slot_label_uids.append(uid)


func _add_roulette_wheel(center: Vector3, uid: int) -> void:
	var root := Node3D.new()
	root.position = center
	add_child(root)

	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.height = 0.06
	cyl.top_radius = 0.62
	cyl.bottom_radius = 0.62
	cyl.radial_segments = 40
	cyl.cap_top = true
	cyl.cap_bottom = false
	disc.mesh = cyl
	var mat := ShaderMaterial.new()
	mat.shader = WHEEL_SHADER
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	_roulette_wheels.append(root)

	var ball := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.05
	sph.height = 0.10
	ball.mesh = sph
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.95, 0.95, 1.0)
	bmat.metallic = 0.9
	bmat.roughness = 0.18
	bmat.emission_enabled = true
	bmat.emission = Color(0.9, 0.9, 1.0)
	bmat.emission_energy_multiplier = 1.5
	ball.material_override = bmat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	ball.global_position = center + Vector3(0.42, 0.07, 0.0)
	_roulette_balls.append(ball)
	_roulette_centers.append(center)
	_roulette_uids.append(uid)


func _on_spin_started(game: String, uid: int) -> void:
	if game == "slots":
		_slot_spinning = true
		_slot_spin_uid = uid
		_slot_spin_time = 1.5
		_slot_tick = 0.0
		_slot_sound_t = 0.0
	elif game == "roulette":
		_roulette_spinning = true
		_roulette_spin_uid = uid
		_roulette_time = 0.0
		_roulette_result = 0


func _on_spin_finished(result: Dictionary) -> void:
	var game: String = str(result.get("game", ""))
	var uid: int = int(result.get("uid", -1))
	if game == "slots":
		var reels: Array = result.get("reels", [])
		_slot_result_text = "   ".join(reels)
		_set_slot_text(uid, _slot_result_text)
		_slot_spinning = false
		_slot_spin_uid = -1
	elif game == "roulette":
		_roulette_result = int(result.get("number", 0))
		if not _roulette_spinning:
			_settle_roulette_balls(uid)


## Write a result only onto the cabinet(s) that were played. uid -1 means the
## machine id is unknown (tests / debug) and every display is updated.
func _set_slot_text(uid: int, text: String) -> void:
	for i in _slot_labels.size():
		if uid == -1 or _slot_label_uids[i] == uid:
			_slot_labels[i].text = text


func _tick_slot_anim(delta: float) -> void:
	if not _slot_spinning:
		return
	_slot_spin_time -= delta
	_slot_tick -= delta
	_slot_sound_t -= delta
	if _slot_sound_t <= 0.0:
		_slot_sound_t = 0.15
		Sfx.play("slot_tick", randf_range(0.92, 1.08))
	if _slot_tick <= 0.0:
		_slot_tick = 0.07
		var txt := "%s   %s   %s" % [
			SLOT_SYMBOLS[randi() % SLOT_SYMBOLS.size()],
			SLOT_SYMBOLS[randi() % SLOT_SYMBOLS.size()],
			SLOT_SYMBOLS[randi() % SLOT_SYMBOLS.size()],
		]
		_set_slot_text(_slot_spin_uid, txt)
	if _slot_spin_time <= 0.0:
		_slot_spinning = false


func _roulette_indices(uid: int) -> Array[int]:
	var out: Array[int] = []
	for i in _roulette_wheels.size():
		if uid == -1 or _roulette_uids[i] == uid:
			out.append(i)
	return out


func _tick_roulette_anim(delta: float) -> void:
	if not _roulette_spinning:
		return
	_roulette_time = minf(_roulette_time + delta, _roulette_duration)
	var p: float = _roulette_time / _roulette_duration
	var eased: float = 1.0 - pow(1.0 - p, 3.0)
	var ang: float = eased * TAU * 7.0
	for i in _roulette_indices(_roulette_spin_uid):
		_roulette_wheels[i].rotation.y = ang
		var a: float = -ang * 1.35 + float(i) * 0.7
		_roulette_balls[i].global_position = _roulette_centers[i] + Vector3(cos(a) * 0.42, 0.07, sin(a) * 0.42)
	if p >= 1.0:
		_roulette_spinning = false
		_settle_roulette_balls(_roulette_spin_uid)


func _settle_roulette_balls(uid: int) -> void:
	var ang: float = float(_roulette_result) / 37.0 * TAU
	for i in _roulette_indices(uid):
		_roulette_balls[i].global_position = _roulette_centers[i] + Vector3(cos(ang) * 0.42, 0.07, sin(ang) * 0.42)


# --- helpers ---------------------------------------------------------------

func _next_machine_uid() -> int:
	var uid := _machine_uid
	_machine_uid += 1
	return uid


func _place(scene: PackedScene, pos: Vector3, yaw_deg: float, collider: Vector3 = Vector3.ZERO, kind: String = "", scale_mult: float = 1.0) -> Node3D:
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	if scale_mult != 1.0:
		inst.scale = Vector3.ONE * scale_mult
	add_child(inst)

	_last_machine_uid = -1
	if collider != Vector3.ZERO:
		# The model is scaled, so its collider and the chip-clearing footprint
		# must be too — otherwise the cabinet's real volume is much bigger than
		# the box we carve and chips stay embedded in it.
		var size := collider * scale_mult
		if int(absf(yaw_deg)) % 180 == 90:
			size = Vector3(size.z, size.y, size.x)
		var body := _body(pos + Vector3(0, size.y * 0.5, 0), size)
		if kind != "":
			var uid := _next_machine_uid()
			body.set_meta("machine", kind)
			body.set_meta("machine_uid", uid)
			_last_machine_uid = uid
			machine_footprints.append({
				"pos": pos,
				"half": Vector2(size.x * 0.5 + MACHINE_APRON, size.z * 0.5 + MACHINE_APRON),
				"height": size.y,
				"kind": kind,
			})
	return inst


## Read by the chip field (see `pickup_field._carve_machine_clearance`).
func machine_zones() -> Array[Dictionary]:
	return machine_footprints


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


func _lip(pos: Vector3, size: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var m := _mat_gold
	mesh.material = m
	mi.mesh = mesh
	mi.position = pos
	add_child(mi)


func _body(pos: Vector3, size: Vector3) -> StaticBody3D:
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
	return body


func _ramp_body(pos: Vector3, size: Vector3, rot_z: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.rotation.z = rot_z
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.add_child(cs)
	add_child(body)


# --- stairs ----------------------------------------------------------------

func _flight(x0: float, x1: float, z: float, y0: float) -> void:
	var run := x1 - x0
	var steps := 24
	var tread := run / float(steps)

	for s in steps:
		var t := (s + 0.5) / float(steps)
		_box(Vector3(x0 + run * t, y0 + FH * t - 0.06, z),
			Vector3(absf(tread) + 0.02, 0.12, 2.2), _mat_steel, false)

	# top threshold, so the last visible tread is flush with the landing
	_box(Vector3(x1 - 0.1, y0 + FH - 0.06, z), Vector3(0.6, 0.12, 2.2), _mat_steel, false)

	# one smooth invisible ramp under the steps. Its *top face* is aligned with
	# both the floor and the landing, so there is no lip to catch the capsule.
	var length := sqrt(run * run + FH * FH)
	var dir := 1.0 if run >= 0.0 else -1.0
	var ang := atan2(FH, absf(run)) * dir
	var normal := Vector2(-sin(ang), cos(ang))
	var mid := Vector3((x0 + x1) * 0.5, y0 + FH * 0.5, z)
	var centre := mid + Vector3(normal.x, normal.y, 0.0) * -0.1
	_ramp_body(centre, Vector3(length, 0.2, 2.2), ang)

	# stringers
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, 0.28, 0.12)
	bm.material = _mat_steel
	mi.mesh = bm
	mi.position = Vector3((x0 + x1) * 0.5, y0 + FH * 0.5 - 0.3, z - 1.12)
	mi.rotation.z = ang
	add_child(mi)


func _landing(top_center: Vector3, size: Vector3) -> void:
	_box(Vector3(top_center.x, top_center.y - size.y * 0.5, top_center.z), size, _mat_steel)


func _rail_x(a: Vector3, b: Vector3) -> void:
	var length := b.x - a.x
	var posts := maxi(2, int(absf(length) / 1.4))
	for i in posts + 1:
		var x := a.x + length * float(i) / float(posts)
		_box(Vector3(x, a.y + 0.55, a.z), Vector3(0.05, 1.1, 0.05), _mat_steel, false)
	_box(Vector3((a.x + b.x) * 0.5, a.y + 1.04, a.z), Vector3(absf(length), 0.06, 0.06), _mat_steel, false)
	_box(Vector3((a.x + b.x) * 0.5, a.y + 0.58, a.z), Vector3(absf(length), 0.04, 0.04), _mat_steel, false)
	_body(Vector3((a.x + b.x) * 0.5, a.y + 0.55, a.z), Vector3(absf(length), 1.1, 0.14))


func _rail_z(a: Vector3, b: Vector3) -> void:
	var length := b.z - a.z
	var posts := maxi(2, int(absf(length) / 1.4))
	for i in posts + 1:
		var z := a.z + length * float(i) / float(posts)
		_box(Vector3(a.x, a.y + 0.55, z), Vector3(0.05, 1.1, 0.05), _mat_steel, false)
	_box(Vector3(a.x, a.y + 1.04, (a.z + b.z) * 0.5), Vector3(0.06, 0.06, absf(length)), _mat_steel, false)
	_box(Vector3(a.x, a.y + 0.58, (a.z + b.z) * 0.5), Vector3(0.04, 0.04, absf(length)), _mat_steel, false)
	_body(Vector3(a.x, a.y + 0.55, (a.z + b.z) * 0.5), Vector3(0.14, 1.1, absf(length)))
