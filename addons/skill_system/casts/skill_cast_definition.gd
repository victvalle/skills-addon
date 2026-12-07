class_name SkillCastDefinition
extends Resource

## Extensible cast configuration. Consumers may implement instant or runtime casts.
func supports_instant() -> bool:
	return false

func execute_instant(_definition: SkillDefinition, _context: SkillContext) -> bool:
	return false

func supports_execution() -> bool:
	return false

func creates_instant_execution() -> bool:
	return false

func create_execution(_definition: SkillDefinition, _context: SkillContext) -> SkillExecution:
	return null
