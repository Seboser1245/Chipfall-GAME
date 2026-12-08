extends CanvasLayer
## Minimal HUD: wallet and skill points in the top corners, a tiny level/XP
## readout under the skill points, the interaction prompt and transient toasts.
## The old bottom control legend is gone; press H for two small tooltips that
## explain the tool moves and the less obvious keys.

@onready var remaining_value: Label = $Root/RemainingValue
@onready var inventory_value: Label = $Root/InventoryValue
@onready var skill_value: Label = $Root/SkillValue
@onready var level_value: Label = $Root/LevelValue
@onready var xp_bar: ProgressBar = $Root/XPBar
@onready var prompt: Label = $Root/Prompt
@onready var toast: Label = $Root/Toast

var _field: Node = null
var _chip_tween: Tween
var _toast_tween: Tween
var _poll: float = 0.0
var _help_root: Control
var _help_cards: Array[Control] = []
var _help_open: bool = false


func _ready() -> void:
	GameState.remaining_chips_changed.connect(_on_remaining_chips_changed)
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.skill_points_changed.connect(_on_skill_points_changed)
	GameState.level_changed.connect(_on_level_changed)
	GameState.xp_changed.connect(_on_xp_changed)
	GameState.notice.connect(_show_toast)

	_on_remaining_chips_changed(GameState.remaining_chips)
	_on_inventory_changed(GameState.inventory, GameState.max_inventory())
	_on_skill_points_changed(GameState.skill_points)
	_on_level_changed(GameState.level)
	_on_xp_changed(GameState.xp, GameState.xp_required())
	prompt.text = ""
	toast.modulate.a = 0.0
	_style_xp_bar()
	_build_help()


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.08
	var player = get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("peek_interact"):
		prompt.text = _prompt_text(player.peek_interact())
	else:
		prompt.text = ""


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("help"):
		return
	if GameState.modal_open():
		return
	_help_open = not _help_open
	for card in _help_cards:
		card.visible = _help_open
	get_viewport().set_input_as_handled()


# --- XP readout ------------------------------------------------------------

func _style_xp_bar() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.04, 0.07, 0.62)
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.96, 0.78, 0.38, 0.92)
	fill.set_corner_radius_all(2)
	xp_bar.add_theme_stylebox_override("background", bg)
	xp_bar.add_theme_stylebox_override("fill", fill)


# --- hidden help tooltips --------------------------------------------------

func _build_help() -> void:
	_help_root = Control.new()
	_help_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_help_root)

	# Two separate cards: one for how the tools behave, one for the fiddly keys.
	# They size themselves to their text and are stacked into the bottom-right
	# corner by _layout_help(), so nothing can clip or overlap.
	var tools := _help_card(
		"TOOL MOVES",
		"HAND    click / F   grab the chip you aim at\nMAGNET  click / F   pull every chip in reach\nG       swap hand \u2194 magnet"
	)
	tools.visible = false

	var keys := _help_card(
		"OTHER KEYS",
		"TAB   proficiencies        E   tables / exchange\nQ / R abilities            WHEEL   bet\nSHIFT sprint               SPACE   jump\nF1    lights   F2  admin   ESC     pause"
	)
	keys.visible = false
	_help_cards = [tools, keys]

	# The only always-visible marker: a dim H in the corner, outlined so it
	# reads on both the bright chip pile and the dark ceiling.
	var hint := Label.new()
	hint.text = "H"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(1.0, 0.93, 0.75, 0.42))
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	hint.add_theme_constant_override("outline_size", 4)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.anchor_left = 1.0
	hint.anchor_top = 1.0
	hint.anchor_right = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -40.0
	hint.offset_top = -20.0
	hint.offset_right = -24.0
	hint.offset_bottom = -4.0
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_root.add_child(hint)

	get_viewport().size_changed.connect(_layout_help)
	_layout_help.call_deferred()


## Stack the cards up from the bottom-right corner using their natural size.
func _layout_help() -> void:
	if _help_root == null or _help_cards.size() < 2:
		return
	var vp := get_viewport().get_visible_rect().size
	for card in _help_cards:
		card.reset_size()
	var first: Control = _help_cards[0]
	var second: Control = _help_cards[1]
	var gap := 8.0
	var margin := 22.0
	var top := vp.y - margin - second.size.y - gap - first.size.y
	first.position = Vector2(vp.x - margin - first.size.x, top)
	second.position = Vector2(vp.x - margin - second.size.x, top + first.size.y + gap)


func _help_card(title: String, body: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.030, 0.045, 0.84)
	sb.border_color = Color(0.96, 0.78, 0.38, 0.22)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 9
	card.add_theme_stylebox_override("panel", sb)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)

	var head := Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 10)
	head.add_theme_color_override("font_color", Color(0.96, 0.78, 0.38, 0.75))
	box.add_child(head)

	var text := Label.new()
	text.text = body
	text.add_theme_font_size_override("font_size", 11)
	text.add_theme_color_override("font_color", Color(0.80, 0.77, 0.86, 0.82))
	box.add_child(text)
	_help_root.add_child(card)
	return card


# --- prompt ----------------------------------------------------------------

func _prompt_text(kind: String) -> String:
	match kind:
		"slot":
			return "E — SPIN SLOTS  ·  BET %s SP" % _format_int(GameState.bet)
		"roulette":
			return "E — SPIN RED  ·  BET %s SP" % _format_int(GameState.bet)
		"exchange":
			if GameState.inventory > 0:
				return "E — CASH EXCHANGE  ·  DISPOSE %s CHIPS" % _format_int(GameState.inventory)
			return "E — CASH EXCHANGE  ·  INVENTORY EMPTY"
		"card":
			return "E — SIT DOWN"
		"bar":
			return "E — ORDER A DRINK"
		_:
			return ""


# --- signals ---------------------------------------------------------------

func _on_remaining_chips_changed(total: int) -> void:
	remaining_value.text = _format_int(total)


func _on_inventory_changed(count: int, capacity: int) -> void:
	inventory_value.text = "INVENTORY  %s / %s" % [_format_int(count), _format_int(capacity)]
	if count >= capacity:
		inventory_value.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4, 1.0))
	else:
		inventory_value.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78, 1.0))
	if _chip_tween != null and _chip_tween.is_valid():
		_chip_tween.kill()
	_chip_tween = create_tween()
	_chip_tween.tween_property(inventory_value, "modulate", Color(1.6, 1.4, 1.1, 1.0), 0.05)
	_chip_tween.tween_property(inventory_value, "modulate", Color.WHITE, 0.22)


func _on_skill_points_changed(total: int) -> void:
	skill_value.text = _format_int(total)


func _on_level_changed(level: int) -> void:
	level_value.text = "LV %d" % level


func _on_xp_changed(current: float, required: float) -> void:
	xp_bar.max_value = maxf(required, 0.001)
	xp_bar.value = current


func _show_toast(text: String, tone: int) -> void:
	toast.text = text
	match tone:
		1:
			toast.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5, 1.0))
		2:
			toast.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45, 1.0))
		_:
			toast.add_theme_color_override("font_color", Color(0.86, 0.86, 0.95, 1.0))
	toast.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.5)


func _format_int(value: int) -> String:
	var text := str(value)
	var out := ""
	var count := 0
	for i in range(text.length() - 1, -1, -1):
		out = text[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
