class_name ExampleChannelDamageAction
extends SkillAction

## Example only: applies damage on every channel tick; target must implement take_damage(amount).
@export_range(0.0, 100000.0, 0.1, "or_greater") var damage_per_tick: float = 5.0

func tick(context: SkillContext, _elapsed: float, _delta: float) -> bool:
	if context == null or context.target == null or not context.target.has_method(&"take_damage"):
		return false
	context.target.call(&"take_damage", damage_per_tick)
	return true
