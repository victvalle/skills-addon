class_name InstantSkillCast
extends SkillCastDefinition

func supports_instant() -> bool:
	return true

func supports_execution() -> bool:
	return true

func creates_instant_execution() -> bool:
	return true

func execute_instant(definition: SkillDefinition, context: SkillContext) -> bool:
	if definition == null or definition.actions.is_empty():
		return false
	for action in definition.actions:
		if action == null:
			return false
		var runtime_action := action.duplicate(true) as SkillAction
		if runtime_action == null or not runtime_action.execute(context):
			return false
	return true

