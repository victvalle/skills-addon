class_name SkillDefinition
extends Resource

enum CooldownPolicy { ON_START, ON_SUCCESS, ON_FINISH, ON_START_AND_FINISH }

@export var skill_id: StringName = &""
@export var display_name: String = "New Skill"
@export_range(0.0, 3600.0, 0.1, "or_greater") var cooldown: float = 0.0
@export var cooldown_policy: CooldownPolicy = CooldownPolicy.ON_SUCCESS
@export var cast: SkillCastDefinition = InstantSkillCast.new()
@export var actions: Array[SkillAction] = []

func execute_instant(context: SkillContext) -> bool:
	if cast == null or not cast.supports_instant():
		return false
	return cast.execute_instant(self, context)

func create_execution(context: SkillContext) -> SkillExecution:
	if cast == null:
		return null
	return cast.create_execution(self, context)
