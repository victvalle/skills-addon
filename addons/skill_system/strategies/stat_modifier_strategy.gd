class_name StatModifierStrategy
extends PassiveStrategy

@export var stat: StringName = &"strength"
@export var amount: float = 1.0
@export var stats_path: NodePath = ^"SkillStats"

func activate(context: SkillContext, token: StringName) -> bool:
	var stats := _find_stats(context)
	if stats == null or not stats.has_method(&"set_modifier"):
		return false
	stats.call(&"set_modifier", _modifier_token(token), stat, amount)
	return true

func deactivate(context: SkillContext, token: StringName) -> void:
	var stats := _find_stats(context)
	if stats != null and stats.has_method(&"remove_modifier"):
		stats.call(&"remove_modifier", _modifier_token(token), stat)

func _find_stats(context: SkillContext) -> Node:
	if context == null or context.source == null:
		return null
	return context.source.get_node_or_null(stats_path)

func _modifier_token(token: StringName) -> StringName:
	return StringName("%s:%d" % [str(token), get_instance_id()])
