class_name ChannelSkillCast
extends SkillCastDefinition

@export_range(0.001, 3600.0, 0.01, "or_greater") var duration: float = 1.0
@export_range(0.001, 3600.0, 0.01, "or_greater") var tick_interval: float = 0.25
@export var tick_on_start: bool = false

func supports_execution() -> bool:
	return true

func create_execution(definition: SkillDefinition, context: SkillContext) -> SkillExecution:
	return ChannelSkillExecution.new(definition, context, self)
