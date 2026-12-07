extends Node

signal stat_changed(stat: StringName, value: float)

## Base stat values; passive modifiers are tracked separately and can be removed safely.
@export var base_values: Dictionary = {}

var _modifiers: Dictionary = {}

func get_stat(stat: StringName) -> float:
	var value := float(base_values.get(stat, base_values.get(str(stat), 0.0)))
	for modifier_values: Dictionary in _modifiers.values():
		value += float(modifier_values.get(stat, 0.0))
	return value

func set_base_stat(stat: StringName, value: float) -> void:
	base_values[stat] = value
	stat_changed.emit(stat, get_stat(stat))

func set_modifier(token: StringName, stat: StringName, amount: float) -> void:
	var modifier_values: Dictionary = _modifiers.get(token, {})
	modifier_values[stat] = amount
	_modifiers[token] = modifier_values
	stat_changed.emit(stat, get_stat(stat))

func remove_modifier(token: StringName, stat: StringName) -> void:
	if not _modifiers.has(token):
		return
	var modifier_values: Dictionary = _modifiers[token]
	modifier_values.erase(stat)
	if modifier_values.is_empty():
		_modifiers.erase(token)
	else:
		_modifiers[token] = modifier_values
	stat_changed.emit(stat, get_stat(stat))

func clear_modifiers() -> void:
	var affected_stats: Dictionary = {}
	for modifier_values: Dictionary in _modifiers.values():
		for stat: Variant in modifier_values.keys():
			affected_stats[stat] = true
	_modifiers.clear()
	for stat: Variant in affected_stats.keys():
		stat_changed.emit(stat, get_stat(stat))
