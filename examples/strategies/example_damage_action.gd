class_name ExampleDamageAction
extends SkillAction

## Example only: expects the target to implement take_damage(amount).
@export_range(0.0, 100000.0, 0.1, "or_greater") var amount: float = 10.0

func execute(context: SkillContext) -> bool:
	if context == null or context.target == null or not context.target.has_method(&"take_damage"):
		return false
	context.target.call(&"take_damage", amount)
	return true
