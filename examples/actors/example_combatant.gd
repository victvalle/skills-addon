class_name ExampleCombatant
extends Node

## Minimal example domain model. Replace this with your own health/stat systems.
signal health_changed(current: float, maximum: float)
signal attribute_changed(attribute: StringName, value: float)

@export_range(1.0, 100000.0, 1.0, "or_greater") var max_health: float = 100.0
@export var base_attributes: Dictionary = {&"strength": 3.0}

var health: float
var _attribute_modifiers: Dictionary = {}

func _ready() -> void:
	health = max_health

func take_damage(amount: float) -> void:
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)

func heal(amount: float) -> void:
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)

func get_attribute(attribute: StringName) -> float:
	var value := float(base_attributes.get(attribute, base_attributes.get(str(attribute), 0.0)))
	for modifiers: Dictionary in _attribute_modifiers.values():
		value += float(modifiers.get(attribute, 0.0))
	return value

func set_attribute_modifier(token: StringName, attribute: StringName, amount: float) -> void:
	var modifiers: Dictionary = _attribute_modifiers.get(token, {})
	modifiers[attribute] = amount
	_attribute_modifiers[token] = modifiers
	attribute_changed.emit(attribute, get_attribute(attribute))

func remove_attribute_modifier(token: StringName, attribute: StringName) -> void:
	if not _attribute_modifiers.has(token):
		return
	var modifiers: Dictionary = _attribute_modifiers[token]
	modifiers.erase(attribute)
	if modifiers.is_empty():
		_attribute_modifiers.erase(token)
	else:
		_attribute_modifiers[token] = modifiers
	attribute_changed.emit(attribute, get_attribute(attribute))
