extends SceneTree

const SkillComponentScript = preload("res://addons/skill_system/runtime/skill_component.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var actor := ExampleCombatant.new()
	var component = SkillComponentScript.new()
	component.skills.append(load("res://examples/resources/skills/power_strike.tres"))
	component.skills.append(load("res://examples/resources/skills/field_mend.tres"))
	component.passives.append(load("res://examples/resources/passives/iron_will.tres"))
	actor.add_child(component)
	root.add_child(actor)

	var target := ExampleCombatant.new()
	root.add_child(target)

	if not _expect(is_equal_approx(actor.get_attribute(&"strength"), 5.0), "example passive should apply its attribute bonus"):
		return
	if not _expect(component.call("cast", &"power_strike", target), "first skill cast should succeed"):
		return
	if not _expect(is_equal_approx(target.health, 75.0), "example damage action should apply damage"):
		return
	if not _expect(not component.call("cast", &"power_strike", target), "cooldown should block a second cast"):
		return
	component.call("_process", 1.0)
	if not _expect(component.call("cast", &"power_strike", target), "skill should be usable after cooldown"):
		return
	if not _expect(component.call("cast", &"field_mend", target), "healing skill should succeed"):
		return
	if not _expect(is_equal_approx(target.health, 70.0), "example heal action should restore health"):
		return
	if not _expect(component.call("remove_passive", &"iron_will"), "example passive should be removable"):
		return
	if not _expect(is_equal_approx(actor.get_attribute(&"strength"), 3.0), "removing passive should undo its attribute modifier"):
		return

	var veteran: PassiveDefinition = load("res://examples/resources/passives/veteran.tres")
	if not _expect(component.call("add_passive", veteran), "composed veteran passive should activate"):
		return
	if not _expect(is_equal_approx(actor.get_attribute(&"strength"), 4.0), "composed passive should apply its strength strategy"):
		return
	if not _expect(is_equal_approx(actor.get_attribute(&"agility"), 1.0), "composed passive should apply its agility strategy"):
		return
	if not _expect(component.call("remove_passive", &"veteran"), "composed passive should be removable"):
		return
	if not _expect(is_equal_approx(actor.get_attribute(&"agility"), 0.0), "removing composed passive should undo all its strategies"):
		return

	print("Skill system and example resource tests passed.")
	quit(0)

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
