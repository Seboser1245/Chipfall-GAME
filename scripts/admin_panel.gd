extends CanvasLayer
## Admin / cheat panel for testing. F2 opens and closes it.
## Everything here is a shortcut: grant currency, unlock the whole tree, jump
## the player around, or reset the run. Nothing in here is needed to play.

const ACCENT := Color(0.55, 0.95, 0.75)
const WARN := Color(1.0, 0.62, 0.45)
const PANEL_BG := Color(0.045, 0.055, 0.05, 0.96)

var _panel: PanelContainer
var _status: Label
var _notice: Label
var _tree: Node


func _ready() -> void:
	layer = 99
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_tree = get_tree().get_first_node_in_group("skill_tree")
	_build()
	_panel.visible = false


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.0
	_panel.anchor_right = 0.0
	_panel.offset_left = 14.0
	_panel.offset_right = 386.0
	_panel.offset_top = 14.0
	_panel.offset_bottom = 14.0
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

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)

	var title := Label.new()
	title.text = "ADMIN PANEL"
	title.add_theme_color_override("font_color", ACCENT)
	title.add_theme_font_size_override("font_size", 18)
	box.add_child(title)

	var hint := Label.new()
	hint.text = "F2 close   ·   testing shortcuts, not a real feature"
	hint.add_theme_color_override("font_color", Color(0.62, 0.66, 0.62))
	hint.add_theme_font_size_override("font_size", 12)
	box.add_child(hint)

	_status = Label.new()
	_status.add_theme_color_override("font_color", Color(0.82, 0.88, 0.82))
	_status.add_theme_font_size_override("font_size", 13)
	box.add_child(_status)

	_add_grid(box, [
		["+10 SP", func(): _grant_sp(10)],
		["+100 SP", func(): _grant_sp(100)],
		["+1 LEVEL", _level_up],
		["+1,000 CHIPS", func(): GameState.add_chips(1000.0)],
		["UNLOCK MAGNET", _unlock_magnet],
		["TOGGLE TOOL", _toggle_tool],
		["FILL BAG", _fill_inventory],
		["EMPTY BAG", _empty_inventory],
		["UNLOCK ALL NODES", _unlock_all],
		["RESET TREE", _reset_tree],
		["TELEPORT SPAWN", _teleport_spawn],
		["TELEPORT FLOOR", _teleport_floor],
		["SAVE GAME", _save],
		["LOAD GAME", _load],
		["PRESTIGE", _prestige],
		["DELETE SAVE", _delete_save],
	])

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	box.add_child(spacer)

	var wide := HBoxContainer.new()
	wide.add_theme_constant_override("separation", 8)
	box.add_child(wide)
	wide.add_child(_button("GOD: ALL STATS", _max_stats))
	wide.add_child(_button("RESET RUN", _reset_run))

	_notice = Label.new()
	_notice.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
	_notice.add_theme_font_size_override("font_size", 12)
	_notice.text = ""
	box.add_child(_notice)


func _add_grid(parent: VBoxContainer, entries: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	for entry in entries:
		var pair: Array = entry
		grid.add_child(_button(str(pair[0]), pair[1]))


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(168, 30)
	b.pressed.connect(func():
		cb.call()
		_flash(text)
	)
	return b


func _flash(action: String) -> void:
	if _notice != null:
		_notice.text = "> " + action
	_update_status()


# --- actions ---------------------------------------------------------------

func _grant_sp(amount: int) -> void:
	GameState.grant_skill_points(amount)


func _level_up() -> void:
	GameState.add_xp(maxf(1.0, GameState.xp_required() - GameState.xp))


func _unlock_magnet() -> void:
	GameState.set_magnet_unlocked(true)
	GameState.notice.emit("Admin: magnet unlocked", 1)


func _toggle_tool() -> void:
	var tool := GameState.toggle_tool()
	GameState.notice.emit("TOOL: %s" % tool.to_upper(), 0)


func _fill_inventory() -> void:
	GameState.inventory = GameState.max_inventory()
	GameState.inventory_changed.emit(GameState.inventory, GameState.max_inventory())


func _empty_inventory() -> void:
	GameState.empty_inventory()


func _unlock_all() -> void:
	if _tree != null and _tree.has_method("admin_unlock_all"):
		_tree.admin_unlock_all()
		GameState.notice.emit("Admin: every proficiency unlocked", 1)


func _reset_tree() -> void:
	if _tree != null and _tree.has_method("admin_reset_tree"):
		_tree.admin_reset_tree()
		GameState.notice.emit("Admin: tree reset", 0)


func _max_stats() -> void:
	# One big, obviously-temporary multiplier on the stats that matter for a
	# test run. RESET RUN clears it.
	Stats.add_modifier("chip_value", 0.0, 5.0, "admin_god")
	Stats.add_modifier("xp_gain", 0.0, 5.0, "admin_god")
	Stats.add_modifier("magnet_pull", 50.0, 2.0, "admin_god")
	Stats.add_modifier("hand_pull", 10.0, 2.0, "admin_god")
	Stats.add_modifier("collect_reach", 4.0, 1.5, "admin_god")
	GameState.notice.emit("Admin: god stats ON (RESET RUN to clear)", 1)


func _teleport_spawn() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	player.global_position = Vector3(1.0, 18.4, 14.0)
	player.set("velocity", Vector3.ZERO)
	GameState.notice.emit("Admin: teleported to spawn", 0)


func _teleport_floor() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	player.global_position = Vector3(0.0, 0.6, 14.0)
	player.set("velocity", Vector3.ZERO)
	GameState.notice.emit("Admin: teleported to ground floor", 0)


func _reset_run() -> void:
	Stats.reset()
	GameState.reset()
	GameState.delete_save()
	get_tree().reload_current_scene()


func _save() -> void:
	var ok := GameState.save_game()
	GameState.notice.emit("Admin: save %s" % ("written" if ok else "failed"), 1 if ok else 2)


func _load() -> void:
	var ok := GameState.load_game()
	GameState.notice.emit("Admin: save %s" % ("loaded" if ok else "missing or invalid"), 1 if ok else 2)


func _prestige() -> void:
	# Admin shortcut: force the level gate so prestige can be tested instantly.
	if not GameState.can_prestige():
		GameState.level = GameState.PRESTIGE_LEVEL
		GameState.level_changed.emit(GameState.level)
	GameState.prestige()


func _delete_save() -> void:
	GameState.delete_save()
	GameState.notice.emit("Admin: save deleted", 0)


# --- ui --------------------------------------------------------------------

func _update_status() -> void:
	if _status == null:
		return
	_status.text = "CHIPS %s   SP %d   LV %d   BAG %d/%d\nFIELD %s   TOOL %s   MAGNET %s" % [
		_fmt_money(GameState.chips),
		GameState.skill_points,
		GameState.level,
		GameState.inventory,
		GameState.max_inventory(),
		_fmt_int(GameState.remaining_chips),
		GameState.active_tool.to_upper(),
		"YES" if GameState.magnet_unlocked else "NO",
	]


func _fmt_money(value: float) -> String:
	if value >= 1000000.0:
		return "%.2fM" % (value / 1000000.0)
	return _fmt_int(int(floor(value)))


func _fmt_int(value: int) -> String:
	var text := str(value)
	var out := ""
	var count := 0
	for i in range(text.length() - 1, -1, -1):
		out = text[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out


func _process(_delta: float) -> void:
	if _panel != null and _panel.visible:
		_update_status()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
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
		_update_status()
	else:
		GameState.pop_modal()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _panel.visible else Input.MOUSE_MODE_CAPTURED
