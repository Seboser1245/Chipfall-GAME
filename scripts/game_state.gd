extends Node
## Central economy + progression. Autoloaded as `GameState`.
##
## Two currencies, on purpose:
##   CHIPS        - soft, click them off the floor, wager them at the tables.
##   SKILL POINTS - rare, spent on the tree. Levels hand them out.
##
## Chip value and XP gain run through the `Stats` pipeline, so tree nodes and
## hand upgrades move the same numbers.

signal chips_changed(total: float)
signal skill_points_changed(total: int)
signal xp_changed(current: float, required: float)
signal level_changed(level: int)
signal skill_point_earned(amount: int)
signal chip_collected(value: float, crit: bool)
signal bet_changed(amount: int)
signal inventory_changed(count: int, capacity: int)
signal remaining_chips_changed(total: int)
signal node_level_changed(node_id: String, level: int)
## Emitted once per chip drained during a timed Cash Exchange dump.
signal chip_dumped
## Emitted when the active pickup tool changes ("hand" or "magnet").
signal tool_changed(tool: String)
## Emitted when a skill ability becomes available / goes on recharge.
signal ability_state_changed
## Emitted after a prestige reset, with the new mark total.
signal prestige_changed(marks: int)
## Emitted after a save file is applied, so the tree can re-apply its modifiers.
signal save_loaded
## tone: 0 = neutral, 1 = good, 2 = bad
signal notice(text: String, tone: int)

@export var xp_base: float = 34.0
@export var xp_growth: float = 1.225
@export var skill_points_per_level: int = 2
@export var starting_skill_points: int = 0

## Level needed before the run can be prestiged.
const PRESTIGE_LEVEL := 20
const SAVE_VERSION := 1
const SAVE_PATH := "user://chipfall_save.json"

const BET_STEPS: Array[int] = [1, 2, 5, 10, 25, 50, 100]

## Skill abilities. These are the ONLY things with a cooldown: the hand and
## magnet themselves always collect instantly, so clicking never waits.
const ABILITIES := {
	"pulse_nova": {"name": "PULSE NOVA", "key": "Q", "cooldown": 9.0},
	"gold_rush": {"name": "GOLD RUSH", "key": "R", "cooldown": 20.0},
}

var chips: float = 0.0
var lifetime_chips: float = 0.0
var inventory: int = 0
var remaining_chips: int = 0
var skill_points: int = 0
var level: int = 1
var xp: float = 0.0
var bet: int = 1
var prestige_marks: int = 0
var _node_levels: Dictionary = {}
## The magnet must be unlocked from the MAGNET tree branch (Field Coil) before
## it can be selected as a tool. Until then the hand is the only tool.
var magnet_unlocked: bool = false
## Active pickup tool: "hand" (grabs hand_pull chips per click) or "magnet"
## (pulls magnet_pull chips per pulse). Both are instant and cooldown-free;
## switch with G. Only the skill ABILITIES below have recharge timers.
var active_tool: String = "hand"

## Ability state. `_ability_cd` holds seconds remaining per ability id.
var _abilities: Dictionary = {}
var _ability_cd: Dictionary = {}

# Timed Cash Exchange dump state
var dumping: bool = false
var _dump_remaining: int = 0
var _dump_total: int = 0
var _dump_interval: float = 0.03
var _dump_timer: float = 0.0

## Number of open modal windows (dev panel, admin panel, skill tree). The
## player only grabs the mouse when this is zero.
var _modal_count: int = 0
## True while any modal panel is open; the player must not grab the mouse.
var dev_panel_open: bool = false
## Seconds since the last autosave tick.
var _autosave_timer: float = 0.0


func _ready() -> void:
	_setup_input_map()
	reset()


func _process(delta: float) -> void:
	_tick_abilities(delta)
	_tick_autosave(delta)
	if not dumping:
		return
	_dump_timer += delta
	while _dump_timer >= _dump_interval and _dump_remaining > 0:
		_dump_timer -= _dump_interval
		_dump_remaining -= 1
		inventory = maxi(0, inventory - 1)
		inventory_changed.emit(inventory, max_inventory())
		chip_dumped.emit()
	if _dump_remaining <= 0:
		dumping = false
		notice.emit("Disposed of %s chips." % _fmt(_dump_total), 0)


func _tick_autosave(delta: float) -> void:
	_autosave_timer += delta
	if _autosave_timer < 15.0:
		return
	_autosave_timer = 0.0
	save_game()


func _tick_abilities(delta: float) -> void:
	for key in _ability_cd.keys():
		var id := str(key)
		var left := float(_ability_cd[id])
		if left <= 0.0:
			continue
		left = maxf(0.0, left - delta)
		_ability_cd[id] = left
		if left <= 0.0:
			ability_state_changed.emit()


func reset() -> void:
	chips = 0.0
	lifetime_chips = 0.0
	inventory = 0
	remaining_chips = 0
	level = 1
	xp = 0.0
	skill_points = maxi(0, starting_skill_points)
	prestige_marks = 0
	bet = 1
	_node_levels.clear()
	magnet_unlocked = false
	active_tool = "hand"
	_abilities.clear()
	_ability_cd.clear()
	dumping = false
	_dump_remaining = 0
	_dump_timer = 0.0
	_modal_count = 0
	dev_panel_open = false
	_autosave_timer = 0.0
	chips_changed.emit(chips)
	inventory_changed.emit(inventory, max_inventory())
	remaining_chips_changed.emit(remaining_chips)
	skill_points_changed.emit(skill_points)
	level_changed.emit(level)
	xp_changed.emit(xp, xp_required())
	bet_changed.emit(bet)
	ability_state_changed.emit()


# --- chips & inventory -----------------------------------------------------

func max_inventory() -> int:
	return maxi(1, Stats.get_int("inventory_capacity"))


func is_inventory_full() -> bool:
	return inventory >= max_inventory()


func register_field_chips(count: int) -> void:
	remaining_chips += maxi(0, count)
	remaining_chips_changed.emit(remaining_chips)


## Authoritative setter used when a saved chip field is restored.
func set_remaining_chips(count: int) -> void:
	remaining_chips = maxi(0, count)
	remaining_chips_changed.emit(remaining_chips)


func decrement_remaining_chips() -> void:
	remaining_chips = maxi(0, remaining_chips - 1)
	remaining_chips_changed.emit(remaining_chips)


## One picked-up chip. `base` is the denomination on the chip; the Stats
## pipeline turns it into XP. Chips sit in inventory until disposed of at a
## Cash Exchange (which grants nothing, only frees space).
func collect_chip(base: float) -> void:
	var value := base * Stats.get_stat("chip_value")
	var crit := randf() < Stats.get_stat("crit_chance")
	if crit:
		value *= Stats.get_stat("crit_mult")
	inventory += 1
	chips += value
	lifetime_chips += value
	inventory_changed.emit(inventory, max_inventory())
	chips_changed.emit(chips)
	chip_collected.emit(value, crit)
	# XP scales sub-linearly with denomination so 100-chips do not skip levels.
	# Deliberately thin: levels are meant to be a slow, 45-60 minute climb.
	add_xp((0.25 + sqrt(value) * 0.6) * Stats.get_stat("xp_gain"))


## Starts a timed dump at the Cash Exchange. Chips drain one at a time and
## each drain emits `chip_dumped`, which the field turns into a visual stream.
func begin_dump() -> bool:
	if dumping:
		return false
	if inventory <= 0:
		notice.emit("Inventory is already empty.", 0)
		return false
	dumping = true
	_dump_total = inventory
	_dump_remaining = inventory
	var duration := clampf(0.35 + float(inventory) * 0.03, 0.35, 2.2)
	_dump_interval = duration / float(maxi(inventory, 1))
	_dump_timer = 0.0
	notice.emit("Disposing %s chips..." % _fmt(inventory), 0)
	return true


## Cash exchange: disposes of all chips in inventory. Grants NOTHING.
func empty_inventory() -> int:
	if inventory <= 0:
		notice.emit("Inventory is already empty.", 0)
		return 0
	var dumped := inventory
	inventory = 0
	inventory_changed.emit(inventory, max_inventory())
	notice.emit("Disposed of %s chips. Inventory cleared." % _fmt(dumped), 0)
	return dumped


## Money in, no XP (table winnings, refunds, debug).
func add_chips(amount: float) -> void:
	if amount == 0.0:
		return
	chips += amount
	lifetime_chips = maxf(lifetime_chips, chips)
	chips_changed.emit(chips)


func spend_chips(amount: float) -> bool:
	if chips + 0.0001 < amount:
		return false
	chips -= amount
	chips_changed.emit(chips)
	return true


## Put a skill-point stake on the table. Returns false when SP is short.
func try_wager_sp(amount: int) -> bool:
	if amount <= 0 or skill_points < amount:
		notice.emit("Not enough skill points for a %s SP bet." % _fmt(amount), 2)
		return false
	skill_points -= amount
	skill_points_changed.emit(skill_points)
	return true


func payout_sp(amount: int) -> void:
	if amount <= 0:
		return
	skill_points += amount
	skill_points_changed.emit(skill_points)


## Put a stake on the table. Returns false when the wallet is short.
func try_wager(amount: int) -> bool:
	if amount <= 0 or chips + 0.0001 < float(amount):
		notice.emit("Not enough chips for a %s bet." % _fmt(amount), 2)
		return false
	chips -= amount
	chips_changed.emit(chips)
	return true


func payout(amount: float) -> void:
	if amount <= 0.0:
		return
	chips += amount
	lifetime_chips += amount
	chips_changed.emit(chips)


# --- bet -------------------------------------------------------------------

func raise_bet() -> void:
	var i := BET_STEPS.find(bet)
	if i < 0:
		i = 0
	bet = BET_STEPS[mini(i + 1, BET_STEPS.size() - 1)]
	bet_changed.emit(bet)


func lower_bet() -> void:
	var i := BET_STEPS.find(bet)
	if i < 0:
		i = 0
	bet = BET_STEPS[maxi(i - 1, 0)]
	bet_changed.emit(bet)


# --- skill points ----------------------------------------------------------

func grant_skill_points(amount: int) -> void:
	if amount <= 0:
		return
	skill_points += amount
	skill_points_changed.emit(skill_points)
	skill_point_earned.emit(amount)


func spend_skill_points(amount: int) -> bool:
	if skill_points < amount:
		return false
	skill_points -= amount
	skill_points_changed.emit(skill_points)
	return true


# --- xp / levels -----------------------------------------------------------

func xp_required() -> float:
	return xp_base * pow(xp_growth, level - 1)


func add_xp(amount: float) -> void:
	if amount <= 0.0:
		return
	xp += amount
	while xp >= xp_required():
		xp -= xp_required()
		level += 1
		level_changed.emit(level)
		grant_skill_points(skill_points_per_level)
		notice.emit("Level %d — +%d skill points" % [level, skill_points_per_level], 1)
	xp_changed.emit(xp, xp_required())


# --- input -----------------------------------------------------------------

func _setup_input_map() -> void:
	_bind_action("move_left", [KEY_A, KEY_LEFT])
	_bind_action("move_right", [KEY_D, KEY_RIGHT])
	_bind_action("move_forward", [KEY_W, KEY_UP])
	_bind_action("move_back", [KEY_S, KEY_DOWN])
	_bind_action("sprint", [KEY_SHIFT])
	_bind_action("jump", [KEY_SPACE])
	_bind_action("interact", [KEY_E])
	_bind_action("skill_tree", [KEY_TAB])
	_bind_action("magnet", [KEY_F])
	_bind_action("toggle_tool", [KEY_G])
	_bind_action("ability_1", [KEY_Q])
	_bind_action("ability_2", [KEY_R])
	_bind_action("help", [KEY_H])


func _bind_action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)


func get_node_level(node_id: String) -> int:
	return _node_levels.get(node_id, 0)


func set_node_level(node_id: String, level: int) -> void:
	_node_levels[node_id] = level
	node_level_changed.emit(node_id, level)


func set_magnet_unlocked(unlocked: bool) -> void:
	magnet_unlocked = unlocked


## Select the active pickup tool. Switching to "magnet" requires the unlock.
func set_active_tool(tool: String) -> void:
	if tool == "magnet" and not magnet_unlocked:
		return
	active_tool = tool
	tool_changed.emit(tool)


## Flip between the hand and the magnet. Returns the newly active tool.
func toggle_tool() -> String:
	if active_tool == "magnet":
		set_active_tool("hand")
	else:
		set_active_tool("magnet")
	return active_tool


# --- skill abilities -------------------------------------------------------

func unlock_ability(id: String) -> void:
	if not ABILITIES.has(id):
		return
	if _abilities.get(id, false):
		return
	_abilities[id] = true
	ability_state_changed.emit()


func has_ability(id: String) -> bool:
	return bool(_abilities.get(id, false))


func clear_abilities() -> void:
	_abilities.clear()
	_ability_cd.clear()
	ability_state_changed.emit()


func ability_cooldown_left(id: String) -> float:
	return maxf(0.0, float(_ability_cd.get(id, 0.0)))


func ability_ready(id: String) -> bool:
	return has_ability(id) and ability_cooldown_left(id) <= 0.0


## Put an ability on recharge. `Stats.ability_cooldown` (always <= 1.0) scales
## the timer down, so recharge-reduction nodes make abilities come back faster.
func start_ability_cooldown(id: String) -> void:
	var def: Dictionary = ABILITIES.get(id, {})
	if def.is_empty():
		return
	var base_cd := float(def.get("cooldown", 10.0))
	_ability_cd[id] = base_cd * maxf(0.15, Stats.get_stat("ability_cooldown"))
	ability_state_changed.emit()


## Two short lines for the HUD. Empty string when nothing is unlocked.
func ability_status_text() -> String:
	var lines: Array[String] = []
	for id in ["pulse_nova", "gold_rush"]:
		if not has_ability(id):
			continue
		var def: Dictionary = ABILITIES[id]
		var left := ability_cooldown_left(id)
		if left <= 0.01:
			lines.append("%s — %s READY" % [def["key"], def["name"]])
		else:
			lines.append("%s — %s  %.1fs" % [def["key"], def["name"], left])
	return "\n".join(PackedStringArray(lines))


# --- modal windows ---------------------------------------------------------

func push_modal() -> void:
	_modal_count += 1
	dev_panel_open = true


func pop_modal() -> void:
	_modal_count = maxi(0, _modal_count - 1)
	dev_panel_open = _modal_count > 0


func modal_open() -> bool:
	return _modal_count > 0


func clear_node_levels() -> void:
	_node_levels.clear()
	node_level_changed.emit("", 0)


# --- prestige --------------------------------------------------------------

func can_prestige() -> bool:
	return level >= PRESTIGE_LEVEL


## Reset the run, keep prestige marks and every prestige-branch node. Chips,
## level, XP, tree and abilities are wiped; a few prestige nodes soften the
## fall (starting SP, kept chips, global multipliers applied by the tree UI).
func prestige() -> bool:
	if not can_prestige():
		notice.emit("Prestige unlocks at level %d." % PRESTIGE_LEVEL, 0)
		return false

	var keep_chips := 0.0
	var inherit_lv := get_node_level("prestige_5")
	if inherit_lv > 0:
		keep_chips = chips * minf(0.5, 0.10 * float(inherit_lv))
	var legacy_lv := get_node_level("prestige_2")
	if legacy_lv > 0:
		keep_chips += 100.0 * float(legacy_lv)
	var bonus_sp := maxi(0, starting_skill_points) + 5 * get_node_level("prestige_1")

	prestige_marks += 1

	# Prestige-branch nodes are permanent meta-progression; everything else is
	# re-earned each run.
	var kept: Dictionary = {}
	for id in _node_levels.keys():
		if str(id).begins_with("prestige_"):
			kept[id] = _node_levels[id]
	_node_levels.clear()
	for id in kept.keys():
		_node_levels[id] = kept[id]

	level = 1
	xp = 0.0
	chips = keep_chips
	inventory = 0
	skill_points = bonus_sp
	bet = 1
	magnet_unlocked = false
	active_tool = "hand"
	_abilities.clear()
	_ability_cd.clear()
	dumping = false
	_dump_remaining = 0
	_dump_timer = 0.0
	_autosave_timer = 0.0

	# The tree UI re-applies modifiers (and prestige globals) on this signal,
	# before the HUD reads the new capacity below.
	prestige_changed.emit(prestige_marks)
	chips_changed.emit(chips)
	inventory_changed.emit(inventory, max_inventory())
	skill_points_changed.emit(skill_points)
	level_changed.emit(level)
	xp_changed.emit(xp, xp_required())
	bet_changed.emit(bet)
	ability_state_changed.emit()
	notice.emit("PRESTIGE %d — the house remembers you." % prestige_marks, 1)
	save_game()
	return true


# --- saves -----------------------------------------------------------------

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var data := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"chips": chips,
		"lifetime_chips": lifetime_chips,
		"inventory": inventory,
		"skill_points": skill_points,
		"level": level,
		"xp": xp,
		"bet": bet,
		"prestige_marks": prestige_marks,
		"node_levels": _node_levels.duplicate(),
		"magnet_unlocked": magnet_unlocked,
		"active_tool": active_tool,
		"abilities": _abilities.duplicate(),
	}
	# Persist the chip field so picked chips stay picked across sessions.
	var field := get_tree().get_first_node_in_group("pickup_field")
	if field != null and field.has_method("save_state"):
		data["field"] = field.call("save_state")
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Chipfall: could not write %s" % SAVE_PATH)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed
	var version := int(data.get("version", 0))
	if version > SAVE_VERSION:
		notice.emit("Save is from a newer build — starting fresh.", 2)
		return false
	if version < SAVE_VERSION:
		data = _migrate_save(data, version)

	chips = float(data.get("chips", 0.0))
	lifetime_chips = float(data.get("lifetime_chips", chips))
	skill_points = maxi(0, int(data.get("skill_points", 0)))
	level = maxi(1, int(data.get("level", 1)))
	xp = maxf(0.0, float(data.get("xp", 0.0)))
	bet = int(data.get("bet", 1))
	prestige_marks = maxi(0, int(data.get("prestige_marks", 0)))
	magnet_unlocked = bool(data.get("magnet_unlocked", false))
	active_tool = str(data.get("active_tool", "hand"))
	if active_tool != "magnet" or not magnet_unlocked:
		active_tool = "hand"

	_node_levels.clear()
	var levels: Variant = data.get("node_levels", {})
	if levels is Dictionary:
		for key in levels:
			_node_levels[str(key)] = maxi(0, int(levels[key]))

	_abilities.clear()
	var abilities: Variant = data.get("abilities", {})
	if abilities is Dictionary:
		for key in abilities:
			if bool(abilities[key]) and ABILITIES.has(str(key)):
				_abilities[str(key)] = true
	_ability_cd.clear()

	# Restore the exact chip field (picked chips never respawn) before the
	# tree/HUD refresh below.
	var field := get_tree().get_first_node_in_group("pickup_field")
	var field_data: Variant = data.get("field", {})
	if field != null and field.has_method("apply_saved_state") and field_data is Dictionary:
		field.call("apply_saved_state", field_data)

	dumping = false
	_dump_remaining = 0
	_dump_timer = 0.0
	_autosave_timer = 0.0

	# Let the tree re-apply its modifiers first, then clamp inventory to the
	# upgraded capacity and refresh every HUD readout.
	save_loaded.emit()
	inventory = clampi(int(data.get("inventory", 0)), 0, max_inventory())

	chips_changed.emit(chips)
	inventory_changed.emit(inventory, max_inventory())
	remaining_chips_changed.emit(remaining_chips)
	skill_points_changed.emit(skill_points)
	level_changed.emit(level)
	xp_changed.emit(xp, xp_required())
	bet_changed.emit(bet)
	tool_changed.emit(active_tool)
	ability_state_changed.emit()
	return true


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func _migrate_save(data: Dictionary, _from_version: int) -> Dictionary:
	var out := data.duplicate()
	out["version"] = SAVE_VERSION
	if not out.has("node_levels"):
		out["node_levels"] = {}
	if not out.has("abilities"):
		out["abilities"] = {}
	if not out.has("prestige_marks"):
		out["prestige_marks"] = 0
	if not out.has("active_tool"):
		out["active_tool"] = "hand"
	return out


func _fmt(n: int) -> String:
	var text := str(n)
	var out := ""
	var count := 0
	for i in range(text.length() - 1, -1, -1):
		out = text[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
