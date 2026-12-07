extends SceneTree

const SkillComponentScript = preload("res://addons/skill_system/runtime/skill_component.gd")
const SkillStatsScript = preload("res://addons/skill_system/runtime/skill_stats.gd")

class DummyActor extends Node:
	var health: float = 100.0

	func take_damage(amount: float) -> void:
		health -= amount

	func heal(amount: float) -> void:
		health += amount

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var actor := DummyActor.new()
	var stats = SkillStatsScript.new()
	stats.name = "SkillStats"
	stats.base_values = {&"strength": 3.0}
	actor.add_child(stats)

	var component = SkillComponentScript.new()
	var strike := SkillDefinition.new()
	strike.skill_id = &"strike"
	strike.cooldown = 1.0
	var damage := DamageAction.new()
	damage.amount = 25.0
	strike.actions.append(damage)
	var mend := SkillDefinition.new()
	mend.skill_id = &"mend"
	var healing := HealAction.new()
	healing.amount = 7.0
	mend.actions.append(healing)
	component.skills.append(strike)
	component.skills.append(mend)

	var passive := PassiveDefinition.new()
	passive.passive_id = &"might"
	var modifier := StatModifierStrategy.new()
	modifier.stat = &"strength"
	modifier.amount = 2.0
	passive.strategies.append(modifier)
	component.passives.append(passive)
	actor.add_child(component)

	var target := DummyActor.new()
	root.add_child(actor)
	root.add_child(target)

	if not _expect(is_equal_approx(stats.call("get_stat", &"strength"), 5.0), "passive modifier should be applied"):
		return
	if not _expect(component.call("cast", &"strike", target), "first skill cast should succeed"):
		return
	if not _expect(is_equal_approx(target.health, 75.0), "damage strategy should apply damage"):
		return
	if not _expect(not component.call("cast", &"strike", target), "cooldown should block a second cast"):
		return
	component.call("_process", 1.0)
	if not _expect(component.call("cast", &"strike", target), "skill should be usable after cooldown"):
		return
	if not _expect(component.call("cast", &"mend", target), "healing skill should succeed"):
		return
	if not _expect(is_equal_approx(target.health, 57.0), "healing strategy should restore health"):
		return
	if not _expect(component.call("remove_passive", &"might"), "passive should be removable"):
		return
	if not _expect(is_equal_approx(stats.call("get_stat", &"strength"), 3.0), "removing passive should undo its modifier"):
		return

	print("Skill system tests passed.")
	quit(0)

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
