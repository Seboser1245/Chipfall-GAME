extends CanvasLayer
## Live tuning panel. F1 opens/closes it, mouse is released while it is open.
## Every value updates the world immediately; COPY puts the current numbers on
## the clipboard so they can be pasted straight into chat.

const ACCENT := Color(0.96, 0.76, 0.32)
const PANEL_BG := Color(0.055, 0.05, 0.06, 0.94)

var _panel: PanelContainer
var _box: VBoxContainer
var _fps: Label
var _rows: Array[Dictionary] = []
var _defaults: Dictionary = {}

var _env: Environment
var _sun: DirectionalLight3D
var _fields: Array[Node] = []
var _player_light: OmniLight3D


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_grab_nodes()
	_build()
	_panel.visible = false


func _grab_nodes() -> void:
	var main := get_parent()
	var we := main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null:
		_env = we.environment
	_sun = main.get_node_or_null("Sun") as DirectionalLight3D
	_fields = get_tree().get_nodes_in_group("pickup_field")
	var pl := get_tree().get_nodes_in_group("light_player")
	if pl.size() > 0:
		_player_light = pl[0] as OmniLight3D


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -410.0
	_panel.offset_right = -14.0
	_panel.offset_top = 14.0
	_panel.offset_bottom = 14.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = Color(ACCENT, 0.55)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_panel)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	_panel.add_child(_box)

	var title := Label.new()
	title.text = "LIGHT DEV PANEL"
	title.add_theme_color_override("font_color", ACCENT)
	title.add_theme_font_size_override("font_size", 18)
	_box.add_child(title)

	var hint := Label.new()
	hint.text = "F1 close   ·   COPY gives you the numbers"
	hint.add_theme_color_override("font_color", Color(0.65, 0.6, 0.58))
	hint.add_theme_font_size_override("font_size", 12)
	_box.add_child(hint)

	_add_slider("Ambient", 0.0, 3.0, 0.05, _env.ambient_light_energy if _env else 1.0, func(v): _env.ambient_light_energy = v)
	_add_slider("Sun", 0.0, 5.0, 0.05, _sun.light_energy if _sun else 1.35, func(v): if _sun: _sun.light_energy = v)
	_add_slider("Chandelier", 0.0, 12.0, 0.1, _group_energy("light_chandelier"), _set_group_energy.bind("light_chandelier"))
	_add_slider("Wall lamps", 0.0, 8.0, 0.1, _group_energy("light_wall"), _set_group_energy.bind("light_wall"))
	_add_slider("Player light", 0.0, 8.0, 0.1, _player_light.light_energy if _player_light else 1.4, _set_player_energy)
	_add_slider("Chip glow", 0.0, 1.0, 0.01, 0.045, _set_chip_glow)
	_add_slider("Fog density", 0.0, 0.06, 0.001, _env.fog_density if _env else 0.012, func(v): if _env: _env.fog_density = v)
	_add_slider("Exposure", 0.2, 3.0, 0.05, _env.tonemap_exposure if _env else 1.0, func(v): if _env: _env.tonemap_exposure = v)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	_box.add_child(spacer)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	_box.add_child(buttons)

	buttons.add_child(_button("COPY", func(): DisplayServer.clipboard_set(_report())))
	buttons.add_child(_button("RESET", _reset))

	_fps = Label.new()
	_fps.add_theme_color_override("font_color", Color(0.6, 0.75, 0.6))
	_fps.add_theme_font_size_override("font_size", 12)
	_box.add_child(_fps)


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(90, 30)
	b.pressed.connect(cb)
	return b


func _add_slider(label: String, minv: float, maxv: float, step: float, value: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var name_label := Label.new()
	name_label.text = label
	name_label.custom_minimum_size = Vector2(96, 0)
	name_label.add_theme_font_size_override("font_size", 13)
	row.add_child(name_label)

	var slider := HSlider.new()
	slider.min_value = minv
	slider.max_value = maxv
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(170, 18)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var value_label := Label.new()
	value_label.text = _fmt(value)
	value_label.custom_minimum_size = Vector2(52, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_color_override("font_color", ACCENT)
	value_label.add_theme_font_size_override("font_size", 13)
	row.add_child(value_label)

	slider.value_changed.connect(func(v: float):
		value_label.text = _fmt(v)
		cb.call(v)
	)

	_box.add_child(row)
	_rows.append({"label": label, "slider": slider, "value": value_label})
	_defaults[label] = value


func _fmt(v: float) -> String:
	return ("%.3f" % v).trim_suffix("0").trim_suffix("0").trim_suffix(".")


func _group_energy(group: String) -> float:
	var nodes := get_tree().get_nodes_in_group(group)
	if nodes.is_empty():
		return 0.0
	return (nodes[0] as OmniLight3D).light_energy


func _set_group_energy(v: float, group: String) -> void:
	for n in get_tree().get_nodes_in_group(group):
		var l := n as OmniLight3D
		if l != null:
			l.light_energy = v


func _set_player_energy(v: float) -> void:
	if _player_light != null:
		_player_light.light_energy = v


func _set_chip_glow(v: float) -> void:
	for f in _fields:
		if f.has_method("set_chip_glow"):
			f.set_chip_glow(v)


func _reset() -> void:
	for row in _rows:
		var label: String = row["label"]
		(row["slider"] as HSlider).value = _defaults[label]


func _report() -> String:
	var parts: Array[String] = []
	for row in _rows:
		parts.append("%s=%s" % [row["label"], _fmt((row["slider"] as HSlider).value)])
	return " | ".join(PackedStringArray(parts))


func _process(_delta: float) -> void:
	if _fps != null:
		_fps.text = "FPS %d" % Engine.get_frames_per_second()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		_toggle()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and _panel.visible:
		_toggle()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	var opening := not _panel.visible
	_panel.visible = opening
	if opening:
		GameState.push_modal()
	else:
		GameState.pop_modal()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _panel.visible else Input.MOUSE_MODE_CAPTURED
