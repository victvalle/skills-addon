class_name SkillDefinition
extends Resource

enum ExecutionMode { INSTANT, CHANNEL }
enum CooldownPolicy { ON_START, ON_SUCCESS, ON_FINISH, ON_START_AND_FINISH }

@export var skill_id: StringName = &""
@export var display_name: String = "New Skill"
@export_range(0.0, 3600.0, 0.1, "or_greater") var cooldown: float = 0.0
@export var execution_mode: ExecutionMode = ExecutionMode.INSTANT
@export var cooldown_policy: CooldownPolicy = CooldownPolicy.ON_SUCCESS
@export_range(0.0, 3600.0, 0.01, "or_greater") var channel_duration: float = 1.0
@export_range(0.001, 3600.0, 0.01, "or_greater") var tick_interval: float = 0.25
@export var tick_on_start: bool = false
@export var actions: Array[SkillAction] = []

## Instant actions run in order. Failure does not roll back prior action side effects.
func execute(context: SkillContext) -> bool:
	if execution_mode != ExecutionMode.INSTANT or actions.is_empty():
		return false
	for action in actions:
		if action == null:
			return false
		var runtime_action := action.duplicate(true) as SkillAction
		if runtime_action == null or not runtime_action.execute(context):
			return false
	return true
