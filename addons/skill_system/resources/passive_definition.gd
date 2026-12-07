class_name PassiveDefinition
extends Resource

@export var passive_id: StringName = &""
@export var display_name: String = "New Passive"
@export var strategies: Array[PassiveStrategy] = []

## Applies strategies in order and rolls back already-applied strategies on failure.
func activate(context: SkillContext, token: StringName) -> bool:
	if strategies.is_empty():
		return false
	var activated: Array[PassiveStrategy] = []
	for strategy in strategies:
		if strategy == null or not strategy.activate(context, token):
			for index in range(activated.size() - 1, -1, -1):
				activated[index].deactivate(context, token)
			return false
		activated.append(strategy)
	return true

func deactivate(context: SkillContext, token: StringName) -> void:
	for index in range(strategies.size() - 1, -1, -1):
		var strategy := strategies[index]
		if strategy != null:
			strategy.deactivate(context, token)
