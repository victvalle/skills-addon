class_name PassiveStrategy
extends Resource

## Strategy base class for a passive effect with reversible lifecycle hooks.
func activate(_context: SkillContext, _token: StringName) -> bool:
	return false

func deactivate(_context: SkillContext, _token: StringName) -> void:
	pass
