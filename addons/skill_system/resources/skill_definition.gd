class_name SkillDefinition
extends Resource

@export var skill_id: StringName = &""
@export var display_name: String = "New Skill"
@export_range(0.0, 3600.0, 0.1, "or_greater") var cooldown: float = 0.0
@export var actions: Array[SkillAction] = []

## Actions run in order. A failed action stops the sequence and the skill is not cooled down.
func execute(context: SkillContext) -> bool:
	if actions.is_empty():
		return false
	for action in actions:
		if action == null or not action.execute(context):
			return false
	return true
