extends CanvasLayer
## ESC pause screen: resume, save, quit. It only opens when no other modal
## (skill tree, dev panel, admin panel) is up, so ESC keeps closing those.

const GOLD := Color(0.96, 0.78, 0.38)
const TEXT := Color(0.88, 0.84, 0.90)
const MUTED := Color(0.58, 0.54, 0.62)

var _panel: PanelContainer
var _saved_lbl: Label


func _ready() -> void:
	layer = 98
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.58)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(470, 0)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.038, 0.052, 0.97)
	sb.border_color = Color(GOLD, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 22
	sb.content_margin_bottom = 24
	_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)

	var title := Label.new()
	title.text = "PAUSED"
	title.add_theme_color_override("font_color", GOLD)
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var sub := Label.new()
	sub.text = "THE HOUSE WAITS."
	sub.add_theme_color_override("font_color", MUTED)
	sub.add_theme_font_size_override("font_size", 12)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	box.add_child(_spacer(6))
	box.add_child(_button("RESUME", _close))
	box.add_child(_button("SAVE GAME", _save))
	box.add_child(_button("QUIT TO DESKTOP", _quit))

	_saved_lbl = Label.new()
	_saved_lbl.text = ""
	_saved_lbl.add_theme_color_override("font_color", Color(0.65, 0.95, 0.70))
	_saved_lbl.add_theme_font_size_override("font_size", 12)
	_saved_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_saved_lbl)

	box.add_child(_spacer(4))
	var hint := Label.new()
	hint.text = "WASD move · MOUSE look · CLICK/F use tool · G hand/magnet\nQ/R abilities · E tables · TAB proficiencies · H hints\nF1 lights · F2 admin · ESC pause"
	hint.add_theme_color_override("font_color", MUTED)
	hint.add_theme_font_size_override("font_size", 11)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)

	# CC BY attribution, kept small at the bottom of the pause panel.
	box.add_child(_spacer(10))
	var credits := Label.new()
	credits.text = "CREDITS · 3D models from Sketchfab (CC BY 4.0)\n\"Magnet\" — HanSoloSnipe · \"Roulette Table 2\" — crittaa\n\"Slot_machine\" — morrrtu1o · engine: Godot 4.7.2"
	credits.add_theme_color_override("font_color", Color(MUTED, 0.8))
	credits.add_theme_font_size_override("font_size", 10)
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(credits)


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call()
	)
	return b


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if visible:
		_close()
		get_viewport().set_input_as_handled()
		return
	if GameState.modal_open():
		return
	_open()
	get_viewport().set_input_as_handled()


func _open() -> void:
	visible = true
	get_tree().paused = true
	GameState.push_modal()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _saved_lbl != null:
		_saved_lbl.text = ""


func _close() -> void:
	visible = false
	get_tree().paused = false
	GameState.pop_modal()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _save() -> void:
	var ok := GameState.save_game()
	if _saved_lbl != null:
		_saved_lbl.text = "Saved." if ok else "Save failed."


func _quit() -> void:
	GameState.save_game()
	Sfx.stop_all()
	get_tree().quit()
