extends CanvasLayer
## Title card. It blocks the player until dismissed, then hands the mouse back.
## Click or press Enter/Space/Escape to enter the atrium.

const GOLD := Color(0.98, 0.80, 0.40)
const TEXT := Color(0.88, 0.84, 0.90)
const MUTED := Color(0.56, 0.52, 0.60)

var _active: bool = true


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	GameState.push_modal()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.012, 0.020, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 14)
	root.add_child(box)

	var title := Label.new()
	title.text = "CHIPFALL"
	title.add_theme_color_override("font_color", GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.01, 0.95))
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_font_size_override("font_size", 96)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var sub := Label.new()
	sub.text = "A FIRST-PERSON CHIP COLLECTOR"
	sub.add_theme_color_override("font_color", TEXT)
	sub.add_theme_font_size_override("font_size", 17)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var state := Label.new()
	state.text = "WELCOME BACK — SAVE FOUND" if GameState.has_save() else "NEW RUN — 1,278,213 CHIPS AWAIT"
	state.add_theme_color_override("font_color", MUTED)
	state.add_theme_font_size_override("font_size", 13)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(state)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	box.add_child(gap)

	var enter := Button.new()
	enter.text = "ENTER THE ATRIUM"
	enter.custom_minimum_size = Vector2(320, 52)
	enter.add_theme_font_size_override("font_size", 20)
	enter.pressed.connect(dismiss)
	box.add_child(enter)

	var hint := Label.new()
	hint.text = "CLICK OR PRESS ENTER"
	hint.add_theme_color_override("font_color", MUTED)
	hint.add_theme_font_size_override("font_size", 12)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)

	var controls := Label.new()
	controls.text = "WASD move · MOUSE look · CLICK/F use tool · G hand/magnet · Q/R abilities\nTAB proficiencies · H hints · F1 lights · F2 admin · ESC pause"
	controls.add_theme_color_override("font_color", Color(MUTED, 0.85))
	controls.add_theme_font_size_override("font_size", 11)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(controls)

	# CC BY requires visible attribution; full text lives in CREDITS.md.
	var credits := Label.new()
	credits.text = "3D models: \"Magnet\" — HanSoloSnipe · \"Roulette Table 2\" — crittaa\n\"Slot_machine\" — morrrtu1o (Sketchfab, CC BY 4.0)"
	credits.add_theme_color_override("font_color", Color(MUTED, 0.72))
	credits.add_theme_font_size_override("font_size", 10)
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(credits)


func _input(event: InputEvent) -> void:
	if not _active:
		return
	var go := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		go = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE or event.keycode == KEY_ESCAPE:
			go = true
	if go:
		dismiss()
		get_viewport().set_input_as_handled()


func dismiss() -> void:
	if not _active:
		return
	_active = false
	visible = false
	GameState.pop_modal()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play("level")
