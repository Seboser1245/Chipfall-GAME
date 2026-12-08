extends CanvasLayer
## Proficiencies-style skill tree.
## Everything is custom-drawn on one Control: full-screen dark metal backdrop,
## seven framed branch columns, connected node chains, an icon on every node,
## lock states, hover tooltips, and click-to-purchase that applies real Stat mods.

const BRANCH_COUNT := 7
const TIERS := 4

const BRANCH_ICONS := [
	["magnet", "reel", "bolt"],
	["clover", "dice", "star"],
	["bolt", "boot", "arrow"],
	["coin", "star", "diamond"],
	["reel", "coin", "bolt"],
	["magnet", "bolt", "arrow"],
	["crown", "rune", "star"],
]

const C_BG := Color(0.016, 0.013, 0.020, 0.985)
const C_PANEL := Color(0.030, 0.025, 0.036, 0.94)
const C_BAR := Color(0.034, 0.029, 0.040, 1.0)
const C_TEXT := Color(0.86, 0.82, 0.90, 1.0)
const C_MUTED := Color(0.50, 0.46, 0.56, 1.0)
const C_GOLD := Color(0.96, 0.78, 0.38, 1.0)
const C_LOCK := Color(0.38, 0.35, 0.43, 1.0)

var _data: SkillTreeData
var _root: Control
var _pos: Dictionary = {}
var _node_r: float = 14.0
var _hovered_id: String = ""
var _mouse: Vector2 = Vector2.ZERO
var _ready_done: bool = false
var _prestige_rect: Rect2 = Rect2()
var _prestige_confirm_until: float = 0.0


func _ready() -> void:
	_data = SkillTreeData.new()
	_root = get_node_or_null("Root") as Control
	if _root == null:
		push_error("SkillTreeUI: Root control missing")
		return
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.draw.connect(_draw_tree)

	add_to_group("skill_tree")
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_apply_owned_mods()
	GameState.skill_points_changed.connect(_on_dirty)
	GameState.node_level_changed.connect(_on_node_changed)
	GameState.prestige_changed.connect(_on_prestige)
	GameState.save_loaded.connect(_on_save_loaded)
	_ready_done = true


func _on_prestige(_marks: int) -> void:
	_apply_owned_mods()
	_root.queue_redraw()


func _on_save_loaded() -> void:
	_apply_owned_mods()
	_root.queue_redraw()


func _on_dirty(_value: int = 0) -> void:
	if _root != null:
		_root.queue_redraw()


func _on_node_changed(_id: String, _level: int) -> void:
	_on_dirty(0)


# ---------------------------------------------------------------- input ------

func _input(event: InputEvent) -> void:
	if not _ready_done:
		return
	if not visible:
		if event.is_action_pressed("skill_tree"):
			_open()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("skill_tree") or event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		_mouse = event.position
		_update_hover(_mouse)
		if _hovered_id != "":
			_root.queue_redraw()
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _prestige_rect.has_point(event.position):
				_try_prestige()
				get_viewport().set_input_as_handled()
				return
			var id: String = _node_at(event.position)
			if id != "":
				_try_purchase(_data.get_node(id))
			get_viewport().set_input_as_handled()
			return


func _open() -> void:
	if visible:
		return
	if GameState.modal_open():
		return
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.push_modal()
	_mouse = get_viewport().get_mouse_position()
	_rebuild_layout()
	_update_hover(_mouse)
	_root.queue_redraw()


func _close() -> void:
	if not visible:
		return
	visible = false
	_hovered_id = ""
	GameState.pop_modal()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- layout -----

func _rebuild_layout() -> void:
	_pos.clear()
	var size: Vector2 = _root.size
	if size.x < 8.0 or size.y < 8.0:
		size = Vector2(1280.0, 720.0)
	var col_w: float = size.x / float(BRANCH_COUNT)

	# How many nodes share the busiest tier? Decides node radius so circles fit.
	var max_tier_count: int = 1
	for branch: int in range(BRANCH_COUNT):
		var counts: Array[int] = [0, 0, 0, 0]
		var arr: Array = _data.get_branch_nodes(branch)
		for node_var in arr:
			var node: Dictionary = node_var
			var tier: int = clampi(int(node.get("tier", 0)), 0, TIERS - 1)
			counts[tier] += 1
		for c: int in counts:
			max_tier_count = maxi(max_tier_count, c)

	var usable: float = col_w - 32.0
	_node_r = clampf(usable / (float(max_tier_count) * 2.20), 10.0, 16.0)

	var top_y: float = 172.0
	var bottom_y: float = size.y - 98.0
	var row_gap: float = (bottom_y - top_y) / float(TIERS - 1)

	for branch: int in range(BRANCH_COUNT):
		var col_left: float = float(branch) * col_w
		var center_x: float = col_left + col_w * 0.5
		var arr: Array = _data.get_branch_nodes(branch)
		var tiers: Array = [[], [], [], []]
		for node_var in arr:
			var node: Dictionary = node_var
			var tier: int = clampi(int(node.get("tier", 0)), 0, TIERS - 1)
			(tiers[tier] as Array).append(node)

		for tier: int in range(TIERS):
			var list: Array = tiers[tier]
			var count: int = list.size()
			if count == 0:
				continue

			# Desired x: drift toward the average of already-placed parents so
			# chains hang roughly vertically. Roots fan out evenly.
			var desired: Array = []
			var root_i: int = 0
			for node_var in list:
				var node: Dictionary = node_var
				var dx: float = center_x
				var parents: Array = node.get("parents", [])
				var sum: float = 0.0
				var pcount: int = 0
				for pid in parents:
					var key: String = str(pid)
					if _pos.has(key):
						sum += (_pos[key] as Vector2).x
						pcount += 1
				if pcount > 0:
					dx = sum / float(pcount)
				else:
					dx = center_x + (float(root_i) - float(count - 1) * 0.5) * (usable / float(maxi(count, 1)))
					root_i += 1
				desired.append({"node": node, "x": dx})

			desired.sort_custom(func(a: Variant, b: Variant) -> bool:
				return float(a["x"]) < float(b["x"]))

			for i: int in range(count):
				var entry: Dictionary = desired[i]
				var node: Dictionary = entry["node"]
				var nx: float = center_x - usable * 0.5 + usable * ((float(i) + 0.5) / float(count))
				var ny: float = top_y + row_gap * float(tier)
				_pos[str(node["id"])] = Vector2(nx, ny)


func _node_at(point: Vector2) -> String:
	var best: String = ""
	var best_d: float = _node_r + 4.0
	for key_var in _pos.keys():
		var key: String = str(key_var)
		var c: Vector2 = _pos[key]
		var d: float = c.distance_to(point)
		if d < best_d:
			best_d = d
			best = key
	return best


func _update_hover(point: Vector2) -> void:
	var found: String = _node_at(point)
	if found != _hovered_id:
		_hovered_id = found
		_root.queue_redraw()


# --------------------------------------------------------------- state ------

func _node_state(node: Dictionary) -> int:
	## 0 = locked (prereq/prestige), 1 = unlocked but too expensive,
	## 2 = affordable, 3 = maxed.
	var id: String = str(node["id"])
	var level: int = GameState.get_node_level(id)
	var max_level: int = int(node.get("max_level", 1))
	if level >= max_level:
		return 3
	var req_prestige: int = int(node.get("requires_prestige", 0))
	if req_prestige > 0 and GameState.prestige_marks < req_prestige:
		return 0
	var parents: Array = node.get("parents", [])
	for pid in parents:
		if GameState.get_node_level(str(pid)) <= 0:
			return 0
	if GameState.skill_points >= _data.node_cost(node, level):
		return 2
	return 1


func _can_purchase(node: Dictionary) -> bool:
	return _node_state(node) == 2


func _try_purchase(node: Dictionary) -> void:
	if node.is_empty():
		return
	var id: String = str(node["id"])
	var state: int = _node_state(node)
	if state == 0:
		GameState.notice.emit("Locked - unlock its prerequisite first", 0)
		return
	if state == 3:
		return
	var level: int = GameState.get_node_level(id)
	var cost: int = _data.node_cost(node, level)
	if not GameState.spend_skill_points(cost):
		GameState.notice.emit("Not enough skill points", 0)
		return
	var level2: int = level + 1
	GameState.set_node_level(id, level2)
	if id == "magnet_1":
		GameState.set_magnet_unlocked(true)
	if node.has("ability"):
		GameState.unlock_ability(str(node["ability"]))
	_apply_node_mods(node, level2)
	GameState.notice.emit("%s  %d/%d  (−%d SP)" % [str(node["name"]), level2, int(node.get("max_level", 1)), cost], 1)
	_root.queue_redraw()


func _apply_node_mods(node: Dictionary, level: int) -> void:
	var id: String = str(node["id"])
	var mods: Array = node.get("mods", [])
	if mods.is_empty():
		# The magnet unlock node's effect is the unlock itself (handled by the
		# purchaser), so it needs no fallback stat bump.
		if id == "magnet_1":
			return
		# Ability nodes unlock a Q/R skill; the unlock is the effect.
		if node.has("ability"):
			GameState.unlock_ability(str(node["ability"]))
			return
		# Every node must do something. Nodes whose fancy effect lives in game
		# logic still get a small branch-appropriate stat bump so purchasing is
		# never a no-op.
		var fb_stat: String = ""
		var fb_flat: float = 0.0
		var fb_factor: float = 1.0
		match int(node["branch"]):
			0:
				fb_stat = "collect_reach"
				fb_flat = 0.05
			1:
				fb_stat = "luck"
				fb_flat = 0.005
			2:
				fb_stat = "move_speed"
				fb_flat = 0.10
			3:
				fb_stat = "chip_value"
				fb_factor = 1.02
			4:
				fb_stat = "slot_payout"
				fb_factor = 1.02
			5:
				fb_stat = "magnet_pull"
				fb_flat = 0.5
			6:
				fb_stat = "xp_gain"
				fb_factor = 1.02
		if fb_stat != "":
			Stats.add_modifier(fb_stat, fb_flat * float(level), pow(fb_factor, float(level)), "skill_%s_%s" % [id, fb_stat])
		return
	for mod_var in mods:
		var mod: Dictionary = mod_var
		var stat: String = str(mod["stat"])
		var flat: float = float(mod.get("flat", 0.0)) * float(level)
		var factor: float = pow(float(mod.get("factor", 1.0)), float(level))
		var source: String = "skill_%s_%s" % [id, stat]
		Stats.add_modifier(stat, flat, factor, source)


func _apply_owned_mods() -> void:
	Stats.remove_prefix("skill_")
	for node_var in _data.get_all_nodes():
		var node: Dictionary = node_var
		var level: int = GameState.get_node_level(str(node["id"]))
		if level > 0:
			if str(node["id"]) == "magnet_1":
				GameState.set_magnet_unlocked(true)
			_apply_node_mods(node, level)
	_apply_prestige_globals()


## Global multipliers from the PRESTIGE branch. Recomputed (never stacked) so
## they stay correct across prestige resets and save loads.
func _apply_prestige_globals() -> void:
	var marks: int = GameState.prestige_marks
	var factor: float = 1.0
	var blood: int = GameState.get_node_level("prestige_4")
	if blood > 0 and marks > 0:
		factor *= pow(1.1, float(marks)) * (1.0 + 0.1 * float(blood - 1))
	if GameState.get_node_level("prestige_6") > 0:
		factor *= 1.0 + 0.05 * float(marks)
	if GameState.get_node_level("prestige_7") > 0:
		factor *= 1.5
	if GameState.get_node_level("prestige_11") > 0:
		factor *= 2.0
	if GameState.get_node_level("prestige_17") > 0:
		factor *= 2.0
	Stats.add_global_factor(factor, "prestige_global")


# ---------------------------------------------------------------- admin -----

## Admin panel: buy every node to max, unlock the magnet + abilities, and apply
## all modifiers. Does not spend skill points.
func admin_unlock_all() -> void:
	for node_var in _data.get_all_nodes():
		var node: Dictionary = node_var
		var id: String = str(node["id"])
		var max_level: int = int(node.get("max_level", 1))
		GameState.set_node_level(id, max_level)
		if id == "magnet_1":
			GameState.set_magnet_unlocked(true)
		if node.has("ability"):
			GameState.unlock_ability(str(node["ability"]))
		_apply_node_mods(node, max_level)
	_apply_prestige_globals()
	if _root != null:
		_root.queue_redraw()


## Admin panel: wipe the tree, its modifiers, the magnet unlock and abilities.
func admin_reset_tree() -> void:
	Stats.remove_prefix("skill_")
	Stats.add_global_factor(1.0, "prestige_global")
	GameState.clear_node_levels()
	GameState.clear_abilities()
	GameState.set_magnet_unlocked(false)
	GameState.set_active_tool("hand")
	if _root != null:
		_root.queue_redraw()


# ------------------------------------------------------------- drawing ------

func _draw_tree() -> void:
	var size: Vector2 = _root.size
	if size.x < 8.0:
		return
	_draw_backdrop(size)
	_rebuild_layout()
	_draw_columns(size)
	_draw_connections()
	_draw_nodes()
	_draw_header(size)
	_draw_prestige(size)
	_draw_footer(size)
	if _hovered_id != "":
		_draw_tooltip(_data.get_node(_hovered_id), size)


func _draw_backdrop(size: Vector2) -> void:
	_root.draw_rect(Rect2(Vector2.ZERO, size), C_BG)
	# faint industrial grid
	var step: float = 64.0
	var gx: float = 0.0
	while gx < size.x:
		_root.draw_line(Vector2(gx, 0.0), Vector2(gx, size.y), Color(0.30, 0.24, 0.14, 0.035), 1.0)
		gx += step
	var gy: float = 0.0
	while gy < size.y:
		_root.draw_line(Vector2(0.0, gy), Vector2(size.x, gy), Color(0.30, 0.24, 0.14, 0.035), 1.0)
		gy += step
	# vignette
	for i: int in range(6):
		var a: float = 0.030 - float(i) * 0.005
		var inset: float = float(i) * 10.0
		_root.draw_rect(Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0), Color(0, 0, 0, a), false, 10.0)


func _draw_columns(size: Vector2) -> void:
	var col_w: float = size.x / float(BRANCH_COUNT)
	for branch: int in range(BRANCH_COUNT):
		var col: Color = SkillTreeData.BRANCH_COLORS[branch]
		var left: float = float(branch) * col_w
		var frame: Rect2 = Rect2(left + 4.0, 58.0, col_w - 8.0, size.y - 118.0)
		_root.draw_rect(frame, C_PANEL)
		_root.draw_rect(frame, Color(col.r, col.g, col.b, 0.20), false, 1.0)

		# corner accents
		var acc: float = 12.0
		var c: Color = Color(col.r, col.g, col.b, 0.65)
		_root.draw_line(frame.position, frame.position + Vector2(acc, 0), c, 2.0)
		_root.draw_line(frame.position, frame.position + Vector2(0, acc), c, 2.0)
		_root.draw_line(frame.position + Vector2(frame.size.x - acc, 0), frame.position + Vector2(frame.size.x, 0), c, 2.0)
		_root.draw_line(frame.position + Vector2(frame.size.x, 0), frame.position + Vector2(frame.size.x, acc), c, 2.0)
		_root.draw_line(frame.position + Vector2(0, frame.size.y - acc), frame.position + Vector2(0, frame.size.y), c, 2.0)
		_root.draw_line(frame.position + Vector2(0, frame.size.y), frame.position + Vector2(acc, frame.size.y), c, 2.0)
		_root.draw_line(frame.position + Vector2(frame.size.x, frame.size.y - acc), frame.position + Vector2(frame.size.x, frame.size.y), c, 2.0)
		_root.draw_line(frame.position + Vector2(frame.size.x - acc, frame.size.y), frame.position + Vector2(frame.size.x, frame.size.y), c, 2.0)

		# header plate
		var head: Rect2 = Rect2(left + 8.0, 64.0, col_w - 16.0, 34.0)
		_root.draw_rect(head, Color(col.r, col.g, col.b, 0.14))
		_root.draw_rect(head, Color(col.r, col.g, col.b, 0.55), false, 1.5)
		_icon(str(BRANCH_ICONS[branch][0]), head.position + Vector2(18.0, 17.0), 10.0, col)
		var name: String = SkillTreeData.BRANCH_NAMES[branch]
		var f: Font = ThemeDB.fallback_font
		var tw: float = f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_root.draw_string(f, head.position + Vector2((head.size.x - tw) * 0.5 + 8.0, 22.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col.r, col.g, col.b, 1.0))
		# owned count
		var owned: int = 0
		var total: int = 0
		for node_var in _data.get_branch_nodes(branch):
			var node: Dictionary = node_var
			total += 1
			if GameState.get_node_level(str(node["id"])) > 0:
				owned += 1
		var count_txt: String = "%d/%d" % [owned, total]
		var cw: float = f.get_string_size(count_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		_root.draw_string(f, head.position + Vector2(head.size.x - cw - 6.0, 22.0), count_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(col.r, col.g, col.b, 0.7))


func _draw_connections() -> void:
	for node_var in _data.get_all_nodes():
		var node: Dictionary = node_var
		var id: String = str(node["id"])
		if not _pos.has(id):
			continue
		var branch: int = int(node["branch"])
		var base: Color = SkillTreeData.BRANCH_COLORS[branch]
		var to: Vector2 = _pos[id]
		var parents: Array = node.get("parents", [])
		for pid in parents:
			var pkey: String = str(pid)
			if not _pos.has(pkey):
				continue
			var from: Vector2 = _pos[pkey]
			var both: bool = GameState.get_node_level(pkey) > 0 and GameState.get_node_level(id) > 0
			var col: Color = Color(base.r, base.g, base.b, 0.80 if both else 0.34)
			var width: float = 2.4 if both else 1.4
			_draw_curve(from, to, col, width)


func _draw_curve(a: Vector2, b: Vector2, col: Color, width: float) -> void:
	var dy: float = b.y - a.y
	var c1: Vector2 = a + Vector2(0.0, dy * 0.35)
	var c2: Vector2 = b - Vector2(0.0, dy * 0.35)
	var prev: Vector2 = a
	var steps: int = 14
	for i: int in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		var u: float = 1.0 - t
		var p: Vector2 = a * (u * u * u) + c1 * (3.0 * u * u * t) + c2 * (3.0 * u * t * t) + b * (t * t * t)
		_root.draw_line(prev, p, col, width)
		prev = p


func _draw_nodes() -> void:
	for node_var in _data.get_all_nodes():
		var node: Dictionary = node_var
		var id: String = str(node["id"])
		if not _pos.has(id):
			continue
		_draw_node(node, _pos[id])


func _draw_node(node: Dictionary, c: Vector2) -> void:
	var id: String = str(node["id"])
	var branch: int = int(node["branch"])
	var col: Color = SkillTreeData.BRANCH_COLORS[branch]
	var level: int = GameState.get_node_level(id)
	var max_level: int = int(node.get("max_level", 1))
	var state: int = _node_state(node)
	var r: float = _node_r

	if state == 2:
		_root.draw_circle(c, r + 5.0, Color(col.r, col.g, col.b, 0.14))
	elif state == 3:
		_root.draw_circle(c, r + 4.0, Color(1.0, 0.86, 0.4, 0.08))

	var fill: Color = Color(0.045, 0.038, 0.055, 1.0)
	if level > 0:
		fill = col.darkened(0.66)
	elif state == 2:
		fill = col.darkened(0.80)
	_root.draw_circle(c, r, fill)

	var border: Color = Color(0.20, 0.18, 0.24, 1.0)
	if state == 1:
		border = col.darkened(0.25)
	elif state == 2:
		border = col
	elif state == 3:
		border = Color(1.0, 0.86, 0.4, 1.0)
	if _hovered_id == id:
		border = Color(1.0, 1.0, 1.0, 1.0)
	_root.draw_arc(c, r, 0.0, TAU, 28, border, 2.0)

	if state == 0:
		_icon("lock", c, r * 0.60, C_LOCK)
	else:
		var icon_col: Color = Color(0.82, 0.79, 0.88, 1.0)
		if level > 0:
			icon_col = Color(1.0, 0.97, 0.90, 1.0)
		elif state == 1:
			icon_col = col.lightened(0.10)
		elif state == 2:
			icon_col = col.lightened(0.35)
		_icon(_icon_for(node), c, r * 0.66, icon_col)

	if level >= max_level:
		_root.draw_circle(c + Vector2(r * 0.74, -r * 0.74), 3.0, Color(1.0, 0.86, 0.4, 1.0))

	# level tag
	var label: String = "%d/%d" % [level, max_level]
	var f: Font = ThemeDB.fallback_font
	var fs: int = 10
	var sz: Vector2 = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	_root.draw_string(f, c + Vector2(-sz.x * 0.5, r + 19.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.r, col.g, col.b, 0.92))


func _icon_for(node: Dictionary) -> String:
	var id: String = str(node["id"])
	var branch: int = int(node["branch"])
	var idx: int = 0
	var parts: PackedStringArray = id.split("_")
	if parts.size() > 1:
		idx = int(parts[1]) - 1
	var set: Array = BRANCH_ICONS[branch]
	return str(set[idx % set.size()])


func _draw_header(size: Vector2) -> void:
	_root.draw_rect(Rect2(0.0, 0.0, size.x, 52.0), C_BAR)
	_root.draw_line(Vector2(0.0, 52.0), Vector2(size.x, 52.0), Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.65), 2.0)
	_root.draw_line(Vector2(0.0, 55.0), Vector2(size.x, 55.0), Color(0.0, 0.0, 0.0, 0.5), 2.0)

	var f: Font = ThemeDB.fallback_font
	_root.draw_string(f, Vector2(28.0, 38.0), "PROFICIENCIES", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(0.05, 0.04, 0.02, 0.85))
	_root.draw_string(f, Vector2(26.0, 36.0), "PROFICIENCIES", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.98))

	var sp_text: String = "SKILL POINTS  %s" % _format_int(GameState.skill_points)
	var sp_w: float = f.get_string_size(sp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	_root.draw_string(f, Vector2(size.x - sp_w - 28.0, 35.0), sp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, C_GOLD)
	_root.draw_circle(Vector2(size.x - sp_w - 42.0, 28.0), 7.0, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.18))
	_root.draw_arc(Vector2(size.x - sp_w - 42.0, 28.0), 7.0, 0.0, TAU, 18, C_GOLD, 1.5)

	var chip_text: String = "CHIPS  %s" % _format_int(GameState.remaining_chips)
	var chip_w: float = f.get_string_size(chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_root.draw_string(f, Vector2(size.x - sp_w - 58.0 - chip_w, 34.0), chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_MUTED)


func _try_prestige() -> void:
	if not GameState.can_prestige():
		GameState.notice.emit("Reach level %d to prestige." % GameState.PRESTIGE_LEVEL, 0)
		return
	var now: int = Time.get_ticks_msec()
	if float(now) > _prestige_confirm_until:
		_prestige_confirm_until = float(now) + 4000.0
		GameState.notice.emit("Click PRESTIGE again to confirm — the run resets.", 2)
		_root.queue_redraw()
		return
	_prestige_confirm_until = 0.0
	GameState.prestige()
	_rebuild_layout()
	_root.queue_redraw()


func _draw_prestige(size: Vector2) -> void:
	var w: float = 640.0
	var h: float = 38.0
	var rect := Rect2((size.x - w) * 0.5, 104.0, w, h)
	_prestige_rect = rect
	var can: bool = GameState.can_prestige()
	var confirming: bool = float(Time.get_ticks_msec()) <= _prestige_confirm_until
	var border: Color = Color(1.0, 0.55, 0.35, 0.95) if confirming else (C_GOLD if can else Color(0.42, 0.38, 0.46, 0.9))
	_root.draw_rect(rect, Color(0.055, 0.042, 0.048, 0.97))
	_root.draw_rect(rect, border, false, 1.5)
	var f: Font = ThemeDB.fallback_font
	var label: String = ""
	if confirming:
		label = "CLICK AGAIN TO CONFIRM — RESETS LEVEL, CHIPS & TREE"
	elif can:
		label = "PRESTIGE NOW  ·  RESETS THE RUN  ·  KEEPS PRESTIGE NODES  ·  MARKS %d" % GameState.prestige_marks
	else:
		label = "PRESTIGE  ·  REACH LEVEL %d  (LEVEL %d)  ·  MARKS %d" % [GameState.PRESTIGE_LEVEL, GameState.level, GameState.prestige_marks]
	var col: Color = Color(1.0, 0.62, 0.40) if confirming else (C_GOLD if can else C_MUTED)
	var tw: float = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_root.draw_string(f, rect.position + Vector2((rect.size.x - tw) * 0.5, 25.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)


func _draw_footer(size: Vector2) -> void:
	_root.draw_line(Vector2(0.0, size.y - 44.0), Vector2(size.x, size.y - 44.0), Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.20), 1.0)
	var hint: String = "TAB / ESC  CLOSE        LEFT CLICK  PURCHASE        CHIP ICON  OWNED        PADLOCK  LOCKED"
	var f: Font = ThemeDB.fallback_font
	var tw: float = f.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_root.draw_string(f, Vector2((size.x - tw) * 0.5, size.y - 20.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, C_MUTED)


func _draw_tooltip(node: Dictionary, size: Vector2) -> void:
	if node.is_empty():
		return
	var branch: int = int(node["branch"])
	var col: Color = SkillTreeData.BRANCH_COLORS[branch]
	var id: String = str(node["id"])
	var level: int = GameState.get_node_level(id)
	var max_level: int = int(node.get("max_level", 1))
	var state: int = _node_state(node)

	var w: float = 340.0
	var h: float = 190.0
	var pos: Vector2 = _mouse + Vector2(22.0, 18.0)
	pos.x = clampf(pos.x, 8.0, size.x - w - 8.0)
	pos.y = clampf(pos.y, 8.0, size.y - h - 8.0)
	var rect: Rect2 = Rect2(pos, Vector2(w, h))

	_root.draw_rect(rect, Color(0.035, 0.028, 0.045, 0.98))
	_root.draw_rect(rect, Color(col.r, col.g, col.b, 0.90), false, 2.0)
	_root.draw_rect(Rect2(pos, Vector2(w, 34.0)), Color(col.r, col.g, col.b, 0.16))

	var f: Font = ThemeDB.fallback_font
	_root.draw_string(f, pos + Vector2(14.0, 23.0), str(node["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(col.r, col.g, col.b, 1.0))
	_root.draw_string(f, pos + Vector2(w - 92.0, 23.0), SkillTreeData.BRANCH_NAMES[branch], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(col.r, col.g, col.b, 0.65))

	_root.draw_multiline_string(f, pos + Vector2(14.0, 56.0), str(node.get("desc", "")), HORIZONTAL_ALIGNMENT_LEFT, w - 28.0, 13, 4, C_TEXT)

	_root.draw_string(f, pos + Vector2(14.0, h - 44.0), "COST  %d SP" % _data.node_cost(node, level), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.70, 1.0, 0.70, 1.0))
	_root.draw_string(f, pos + Vector2(14.0, h - 24.0), "LEVEL  %d / %d" % [level, max_level], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, C_MUTED)

	var req: String = ""
	var parents: Array = node.get("parents", [])
	if parents.size() > 0:
		var names: Array[String] = []
		for pid in parents:
			var pn: Dictionary = _data.get_node(str(pid))
			if not pn.is_empty():
				names.append(str(pn["name"]))
		req = "REQUIRES  " + ", ".join(names)
	var req_prestige: int = int(node.get("requires_prestige", 0))
	if req_prestige > 0:
		if req != "":
			req += "   "
		req += "PRESTIGE %d" % req_prestige
	if req != "":
		_root.draw_string(f, pos + Vector2(14.0, h - 74.0), req, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.72, 0.62, 0.82, 1.0))

	var status: String = ""
	var status_col: Color = C_MUTED
	if state == 3:
		status = "MAXED"
		status_col = Color(1.0, 0.86, 0.4, 1.0)
	elif state == 2:
		status = "CLICK TO UNLOCK"
		status_col = Color(0.70, 1.0, 0.70, 1.0)
	elif state == 1:
		status = "NEED %d SP" % _data.node_cost(node, level)
		status_col = Color(1.0, 0.55, 0.45, 1.0)
	else:
		status = "LOCKED"
		status_col = Color(0.75, 0.32, 0.32, 1.0)
	var sw: float = f.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_root.draw_string(f, pos + Vector2(w - sw - 14.0, h - 24.0), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, status_col)


# ---------------------------------------------------------------- icons -----

func _icon(kind: String, c: Vector2, s: float, col: Color) -> void:
	var w: float = maxf(1.5, s * 0.17)
	match kind:
		"hand":
			_root.draw_rect(Rect2(c + Vector2(-0.44, -0.12) * s, Vector2(0.88, 0.70) * s), col)
			for i: int in range(4):
				var x: float = -0.40 + float(i) * 0.22
				_root.draw_rect(Rect2(c + Vector2(x, -0.62) * s, Vector2(0.15, 0.58) * s), col)
			_root.draw_rect(Rect2(c + Vector2(-0.62, -0.02) * s, Vector2(0.20, 0.36) * s), col)
		"magnet":
			_root.draw_line(c + Vector2(-0.44, -0.55) * s, c + Vector2(-0.44, 0.18) * s, col, w)
			_root.draw_line(c + Vector2(0.44, -0.55) * s, c + Vector2(0.44, 0.18) * s, col, w)
			_root.draw_arc(c + Vector2(0.0, 0.18) * s, 0.44 * s, 0.0, PI, 16, col, w)
			_root.draw_rect(Rect2(c + Vector2(-0.55, -0.66) * s, Vector2(0.22, 0.18) * s), col)
			_root.draw_rect(Rect2(c + Vector2(0.33, -0.66) * s, Vector2(0.22, 0.18) * s), col)
		"arrow":
			_root.draw_line(c + Vector2(0.0, 0.55) * s, c + Vector2(0.0, -0.35) * s, col, w)
			_root.draw_colored_polygon(_poly([Vector2(-0.40, -0.20), Vector2(0.0, -0.72), Vector2(0.40, -0.20)], c, s), col)
		"bolt":
			_root.draw_colored_polygon(_poly([Vector2(-0.12, -1.0), Vector2(0.50, -0.12), Vector2(0.12, -0.12), Vector2(0.34, 1.0), Vector2(-0.50, 0.08), Vector2(-0.06, 0.08)], c, s), col)
		"boot":
			_root.draw_colored_polygon(_poly([Vector2(-0.48, -0.62), Vector2(0.10, -0.62), Vector2(0.10, 0.12), Vector2(0.58, 0.26), Vector2(0.58, 0.60), Vector2(-0.48, 0.60)], c, s), col)
		"clover":
			var rr: float = 0.30 * s
			_root.draw_circle(c + Vector2(0.0, -0.30) * s, rr, col)
			_root.draw_circle(c + Vector2(-0.32, 0.04) * s, rr, col)
			_root.draw_circle(c + Vector2(0.32, 0.04) * s, rr, col)
			_root.draw_line(c + Vector2(0.0, 0.24) * s, c + Vector2(0.0, 0.78) * s, col, w)
		"dice":
			_root.draw_rect(Rect2(c + Vector2(-0.56, -0.56) * s, Vector2(1.12, 1.12) * s), col, false, w)
			_root.draw_circle(c + Vector2(-0.26, -0.26) * s, 0.09 * s, col)
			_root.draw_circle(c + Vector2(0.26, 0.26) * s, 0.09 * s, col)
			_root.draw_circle(c, 0.09 * s, col)
		"coin":
			_root.draw_arc(c, 0.66 * s, 0.0, TAU, 26, col, w)
			_root.draw_arc(c, 0.38 * s, 0.0, TAU, 20, col, w * 0.8)
			for i: int in range(8):
				var a: float = float(i) * TAU / 8.0
				var dir: Vector2 = Vector2(cos(a), sin(a))
				_root.draw_line(c + dir * 0.46 * s, c + dir * 0.58 * s, col, w * 0.7)
		"star":
			_root.draw_colored_polygon(_star(c, s * 0.72, s * 0.30, 5), col)
		"diamond":
			_root.draw_colored_polygon(_poly([Vector2(0.0, -0.78), Vector2(0.58, 0.0), Vector2(0.0, 0.78), Vector2(-0.58, 0.0)], c, s), col)
		"reel":
			_root.draw_rect(Rect2(c + Vector2(-0.56, -0.62) * s, Vector2(1.12, 1.24) * s), col, false, w)
			for i: int in range(3):
				var y: float = -0.30 + float(i) * 0.30
				_root.draw_line(c + Vector2(-0.42, y) * s, c + Vector2(0.42, y) * s, col, w * 0.7)
		"cherry":
			_root.draw_circle(c + Vector2(-0.30, 0.36) * s, 0.28 * s, col)
			_root.draw_circle(c + Vector2(0.30, 0.36) * s, 0.28 * s, col)
			_root.draw_line(c + Vector2(-0.28, 0.12) * s, c + Vector2(0.10, -0.62) * s, col, w)
			_root.draw_line(c + Vector2(0.28, 0.12) * s, c + Vector2(0.10, -0.62) * s, col, w)
		"seven":
			var f: Font = ThemeDB.fallback_font
			var fs: int = int(maxf(12.0, s * 2.1))
			var sz: Vector2 = f.get_string_size("7", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			_root.draw_string(f, c + Vector2(-sz.x * 0.5, sz.y * 0.34), "7", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		"wheel":
			_root.draw_arc(c, 0.70 * s, 0.0, TAU, 26, col, w)
			_root.draw_arc(c, 0.20 * s, 0.0, TAU, 14, col, w * 0.8)
			for i: int in range(8):
				var a: float = float(i) * TAU / 8.0
				var dir: Vector2 = Vector2(cos(a), sin(a))
				_root.draw_line(c + dir * 0.22 * s, c + dir * 0.68 * s, col, w * 0.65)
		"crown":
			_root.draw_colored_polygon(_poly([Vector2(-0.70, 0.46), Vector2(-0.70, -0.34), Vector2(-0.36, 0.06), Vector2(0.0, -0.60), Vector2(0.36, 0.06), Vector2(0.70, -0.34), Vector2(0.70, 0.46)], c, s), col)
		"rune":
			var pts: PackedVector2Array = _poly([Vector2(-0.40, 0.62), Vector2(0.0, -0.70), Vector2(0.40, 0.62)], c, s)
			_root.draw_polyline(pts, col, w)
			_root.draw_line(c + Vector2(-0.24, 0.12) * s, c + Vector2(0.24, 0.12) * s, col, w * 0.8)
		"lock":
			_root.draw_arc(c + Vector2(0.0, -0.12) * s, 0.30 * s, PI, TAU, 14, col, w)
			_root.draw_rect(Rect2(c + Vector2(-0.42, 0.02) * s, Vector2(0.84, 0.58) * s), col)
			_root.draw_circle(c + Vector2(0.0, 0.24) * s, 0.10 * s, Color(0.02, 0.02, 0.03, 0.9))


func _poly(points: Array, c: Vector2, s: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p_var in points:
		var p: Vector2 = p_var
		out.append(c + p * s)
	return out


func _star(c: Vector2, outer: float, inner: float, points: int) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var total: int = points * 2
	for i: int in range(total):
		var ang: float = -PI * 0.5 + float(i) * PI / float(points)
		var rad: float = outer if i % 2 == 0 else inner
		out.append(c + Vector2(cos(ang), sin(ang)) * rad)
	return out


# ---------------------------------------------------------------- fmt -------

func _format_int(value: int) -> String:
	var text: String = str(value)
	var out: String = ""
	var count: int = 0
	for i: int in range(text.length() - 1, -1, -1):
		out = text[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
