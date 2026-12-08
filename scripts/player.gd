extends CharacterBody3D
## Minecraft-style first-person controller. No body, no third person —
## the camera is the player.

@export var move_speed: float = 6.5
@export var sprint_multiplier: float = 1.6
@export var acceleration: float = 60.0
@export var gravity: float = 24.0
@export var mouse_sensitivity: float = 0.0022
@export var pitch_limit: float = 1.45
## Click reach in metres; the tree raises this later.
@export var collect_reach: float = 3.8
## How far you can reach to press E on a machine.
@export var interact_reach: float = 3.4

const MAGNET_TOOL_SCENE := preload("res://assets/models/magnet.fbx")
const TOOL_BASE := Vector3(0.36, -0.26, -0.52)

var _yaw: float = 0.0
var _pitch: float = -0.18
var _tool: Node3D
var _tool_pulse: float = 0.0
var _tool_time: float = 0.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera


func _ready() -> void:
	add_to_group("player")
	var lamp := get_node_or_null("Light")
	if lamp != null:
		lamp.add_to_group("light_player")
	camera.current = true
	_apply_look()
	_build_tool()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## First-person magnet viewmodel. Hidden until the tree unlock is bought; the
## supplied FBX is tiny (2 cm), so it is scaled up and mounted low-right.
func _build_tool() -> void:
	_tool = Node3D.new()
	_tool.name = "MagnetTool"
	camera.add_child(_tool)
	_tool.position = TOOL_BASE
	_tool.rotation_degrees = Vector3(-10.0, -22.0, -8.0)
	var inst: Node3D = MAGNET_TOOL_SCENE.instantiate() as Node3D
	if inst != null:
		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = Color(0.52, 0.10, 0.10)
		body_mat.metallic = 0.80
		body_mat.roughness = 0.26
		body_mat.emission_enabled = true
		body_mat.emission = Color(1.0, 0.18, 0.12)
		body_mat.emission_energy_multiplier = 0.12
		body_mat.no_depth_test = true
		body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		body_mat.disable_receive_shadows = true

		var trim_mat := StandardMaterial3D.new()
		trim_mat.albedo_color = Color(0.20, 0.62, 0.85)
		trim_mat.metallic = 0.55
		trim_mat.roughness = 0.18
		trim_mat.emission_enabled = true
		trim_mat.emission = Color(0.35, 0.85, 1.0)
		trim_mat.emission_energy_multiplier = 1.0
		trim_mat.no_depth_test = true
		trim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		trim_mat.disable_receive_shadows = true

		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var is_trim: bool = str(mi.name).contains("001")
			mi.material_override = trim_mat if is_trim else body_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tool.add_child(inst)
		# The FBX carries a large baked root scale, so normalise it to a fixed
		# viewmodel size instead of guessing a scale factor.
		var inv: Transform3D = _tool.global_transform.affine_inverse()
		var box := AABB()
		var first := true
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi2 := m as MeshInstance3D
			var b: AABB = (inv * mi2.global_transform) * mi2.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		if not first and box.size.length() > 0.00001:
			var biggest: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
			var s: float = 0.22 / biggest
			var c: Vector3 = box.get_center()
			inst.scale = Vector3.ONE * s
			inst.position = -c * s
	_tool.visible = GameState.magnet_unlocked


func _process(delta: float) -> void:
	if _tool == null:
		return
	# The magnet is only in your hands while it is the active tool.
	_tool.visible = GameState.magnet_unlocked and GameState.active_tool == "magnet"
	if not _tool.visible:
		return
	_tool_time += delta
	_tool_pulse = maxf(0.0, _tool_pulse - delta * 2.6)
	var bob := sin(_tool_time * 2.2) * 0.004
	var sway := sin(_tool_time * 1.3) * 0.003
	_tool.position = TOOL_BASE + Vector3(sway, bob, -_tool_pulse * 0.05)
	_tool.rotation_degrees = Vector3(-10.0 - _tool_pulse * 10.0, -22.0, -8.0)


func _notification(what: int) -> void:
	# Coming back from another window: regain the mouse unless the panel wants
	# it. On Windows a captured window that lost focus can still report
	# MOUSE_MODE_CAPTURED while the OS stopped feeding it motion, so force a
	# real release/re-capture instead of a no-op assignment.
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if not GameState.dev_panel_open:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if GameState.dev_panel_open:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch -= event.relative.y * mouse_sensitivity
		_pitch = clampf(_pitch, -pitch_limit, pitch_limit)
		_apply_look()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_try_collect()
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			GameState.raise_bet()
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			GameState.lower_bet()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("interact"):
		var target: Dictionary = peek_target()
		if not target.is_empty():
			Tables.interact(str(target["kind"]), int(target["uid"]))
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("magnet"):
		# F uses the active tool: hand grab in hand mode, magnet pulse in
		# magnet mode (once unlocked).
		_try_collect()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_tool"):
		var tool := GameState.toggle_tool()
		if tool == "magnet" and not GameState.magnet_unlocked:
			GameState.notice.emit("Magnet locked — buy Field Coil (30 SP)", 0)
		else:
			GameState.notice.emit("TOOL: %s" % tool.to_upper(), 0)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ability_1"):
		_use_ability("pulse_nova")
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ability_2"):
		_use_ability("gold_rush")
		get_viewport().set_input_as_handled()
		return

	# Any key press re-grabs the mouse, the same way Minecraft does. Without this
	# a window that started unfocused can sit there with a visible cursor and a
	# camera that will not turn. Never steal the mouse from a modal screen.
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action("skill_tree") or event.is_action("ui_cancel"):
			return
		var tree := get_tree().get_first_node_in_group("skill_tree")
		if tree != null and (tree as CanvasLayer).visible:
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input_vec.x, 0.0, input_vec.y).rotated(Vector3.UP, _yaw)

	var speed := Stats.get_stat("move_speed")
	if Input.is_action_pressed("sprint"):
		speed *= Stats.get_stat("sprint_mult")

	var wish := dir * speed
	velocity.x = move_toward(velocity.x, wish.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, wish.z, acceleration * delta)

	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = 7.0
		else:
			velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	move_and_slide()


func _apply_look() -> void:
	head.rotation = Vector3(_pitch, _yaw, 0.0)


func _try_collect() -> void:
	# The hand and the magnet are two tools you switch between with G. The
	# magnet only works once its Field Coil unlock is bought.
	if GameState.active_tool == "magnet" and GameState.magnet_unlocked:
		var field_m := get_tree().get_first_node_in_group("pickup_field")
		if field_m != null and field_m.has_method("activate_magnet"):
			if bool(field_m.activate_magnet()):
				_tool_pulse = 1.0
		return
	var reach := Stats.get_stat("collect_reach")
	for f in get_tree().get_nodes_in_group("pickup_field"):
		if f.has_method("try_click") and f.try_click(camera, reach):
			return


## Skill abilities (Q / R). These are the only pickup actions with a recharge.
func _use_ability(id: String) -> void:
	var def: Dictionary = GameState.ABILITIES.get(id, {})
	if def.is_empty():
		return
	var label := str(def.get("name", id))
	if not GameState.has_ability(id):
		GameState.notice.emit("%s not unlocked yet — see PROFICIENCIES" % label, 0)
		return
	if not GameState.ability_ready(id):
		GameState.notice.emit("%s recharging — %.1fs" % [label, GameState.ability_cooldown_left(id)], 0)
		return
	var field := get_tree().get_first_node_in_group("pickup_field")
	if field == null:
		return
	var ok := false
	match id:
		"pulse_nova":
			if field.has_method("pulse_nova"):
				ok = bool(field.pulse_nova())
		"gold_rush":
			if field.has_method("gold_rush"):
				ok = bool(field.gold_rush())
	if ok:
		GameState.start_ability_cooldown(id)
		_tool_pulse = 1.0


## The machine under the crosshair, with its unique id so the 3D cabinet can
## animate the one that was actually used.
func peek_target() -> Dictionary:
	var origin := camera.global_position
	var fwd := -camera.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * interact_reach)
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var collider = hit.get("collider")
	if collider != null and collider.has_meta("machine"):
		return {
			"kind": str(collider.get_meta("machine")),
			"uid": int(collider.get_meta("machine_uid", -1)),
		}
	return {}


## What machine is under the crosshair, if any. Used by the HUD prompt.
func peek_interact() -> String:
	return str(peek_target().get("kind", ""))
