extends Node
## Central stat pipeline. Every gameplay number the player can upgrade funnels
## through here: base value, plus flat modifiers, times multiplicative ones.
##
## Skill-tree nodes register a modifier with their node id as the source, so
## re-speccing or prestiging can clear one node's effect without touching the
## rest. Nothing in the game should read base constants directly.

signal stats_changed

const BASE := {
	"move_speed": 6.5,
	"sprint_mult": 1.6,
	"pickup_capacity": 1.0,
	"collect_reach": 3.8,
	"chip_value": 1.0,
	"xp_gain": 1.0,
	"luck": 0.0,
	"crit_chance": 0.0,
	"crit_mult": 2.0,
	"slot_payout": 1.0,
	"roulette_luck": 0.0,
	"inventory_capacity": 50.0,
	"suction_accel": 56.0,
	"max_suction_speed": 38.0,
	"magnet_radius": 5.0,
	## Multiplier on ability recharge times. Below 1.0 = faster abilities.
	"ability_cooldown": 1.0,
	"magnet_pull": 10.0,
	"hand_pull": 1.0,
	"auto_pickup": 0.0,
}

var _flat := {}
var _mult := {}
var _mods: Array[Dictionary] = []
## Prestige meta-progression: multiplicative factors applied to every stat where
## a bigger number is better. Keyed by source so re-applying replaces cleanly.
var _global := {}
const GLOBAL_EXCLUDE: Array[String] = ["ability_cooldown"]


func reset() -> void:
	_flat.clear()
	_mult.clear()
	_mods.clear()
	_global.clear()
	stats_changed.emit()


func base(stat: String) -> float:
	return float(BASE.get(stat, 0.0))


func get_stat(stat: String) -> float:
	var v := base(stat) + float(_flat.get(stat, 0.0))
	v *= float(_mult.get(stat, 1.0))
	if not GLOBAL_EXCLUDE.has(stat):
		v *= global_factor()
	return v


func get_int(stat: String) -> int:
	return int(round(get_stat(stat)))


func add_global_factor(factor: float, source: String) -> void:
	_global[source] = factor
	stats_changed.emit()


func global_factor() -> float:
	var f := 1.0
	for key in _global:
		f *= float(_global[key])
	return f


## `flat` is added before `factor` multiplies. Pass source = node id so it can
## be removed or replaced later.
func add_modifier(stat: String, flat: float, factor: float, source: String) -> void:
	remove_source(source)
	_mods.append({"stat": stat, "flat": flat, "factor": factor, "source": source})
	_flat[stat] = float(_flat.get(stat, 0.0)) + flat
	_mult[stat] = float(_mult.get(stat, 1.0)) * factor
	stats_changed.emit()


func remove_source(source: String) -> void:
	var keep: Array[Dictionary] = []
	for m in _mods:
		if m.source == source:
			continue
		keep.append(m)
	if keep.size() != _mods.size():
		_mods = keep
		_rebuild()
		stats_changed.emit()


func has_source(source: String) -> bool:
	for m in _mods:
		if m.source == source:
			return true
	return false


## Drop every modifier whose source starts with `prefix`. Used by the admin
## panel to wipe the whole skill tree without touching unrelated modifiers.
func remove_prefix(prefix: String) -> void:
	var keep: Array[Dictionary] = []
	for m in _mods:
		if str(m.source).begins_with(prefix):
			continue
		keep.append(m)
	if keep.size() != _mods.size():
		_mods = keep
		_rebuild()
		stats_changed.emit()


func modifier_count() -> int:
	return _mods.size()


func snapshot() -> Dictionary:
	var out := {}
	for key in BASE:
		out[key] = get_stat(key)
	return out


func _rebuild() -> void:
	_flat.clear()
	_mult.clear()
	for m in _mods:
		_flat[m.stat] = float(_flat.get(m.stat, 0.0)) + float(m.flat)
		_mult[m.stat] = float(_mult.get(m.stat, 1.0)) * float(m.factor)
