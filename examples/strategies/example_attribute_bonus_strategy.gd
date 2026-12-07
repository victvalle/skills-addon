class_name ExampleAttributeBonusStrategy
extends PassiveStrategy

## Example only: expects the source to implement set/remove_attribute_modifier.
@export var attribute: StringName = &"strength"
@export var amount: float = 1.0

func activate(context: SkillContext, token: StringName) -> bool:
	if context == null or context.source == null or not context.source.has_method(&"set_attribute_modifier"):
		return false
	context.source.call(&"set_attribute_modifier", _modifier_token(token), attribute, amount)
	return true

func deactivate(context: SkillContext, token: StringName) -> void:
	if context != null and context.source != null and context.source.has_method(&"remove_attribute_modifier"):
		context.source.call(&"remove_attribute_modifier", _modifier_token(token), attribute)

func _modifier_token(token: StringName) -> StringName:
	return StringName("%s:%d" % [str(token), get_instance_id()])
