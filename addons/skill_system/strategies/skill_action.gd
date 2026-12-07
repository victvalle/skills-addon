class_name SkillAction
extends Resource

## Strategy base class for instant and channel skill actions.
func execute(_context: SkillContext) -> bool:
	return false

## Channel lifecycle hooks. Implement only the hooks required by the consumer's strategy.
func begin(_context: SkillContext) -> bool:
	return true

func tick(_context: SkillContext, _elapsed: float, _delta: float) -> bool:
	return true

func finish(_context: SkillContext) -> void:
	pass

func cancel(_context: SkillContext) -> void:
	pass
