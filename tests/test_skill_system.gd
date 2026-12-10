extends SceneTree

const SkillComponentScript = preload("res://addons/skill_system/runtime/skill_component.gd")

class StatefulTestAction extends SkillAction:
	var ticks_run: int = 0
	@export var fail_after_ticks: int = -1

	func execute(_context: SkillContext) -> bool:
		return true

	func tick(_context: SkillContext, _elapsed: float, _delta: float) -> bool:
		ticks_run += 1
		return fail_after_ticks < 0 or ticks_run <= fail_after_ticks

class InstantTestAction extends SkillAction:
	@export var succeeds: bool = true

	func execute(_context: SkillContext) -> bool:
		return succeeds

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var actor := ExampleCombatant.new()
	var component: SkillComponent = SkillComponent.new()
	component.skills.append(load("res://examples/resources/skills/power_strike.tres"))
	component.skills.append(load("res://examples/resources/skills/field_mend.tres"))
	component.skills.append(load("res://examples/resources/skills/arcane_channel.tres"))
	component.passives.append(load("res://examples/resources/passives/iron_will.tres"))
	actor.add_child(component)
	root.add_child(actor)

	var target := ExampleCombatant.new()
	root.add_child(target)

	if not _expect(is_equal_approx(actor.get_attribute(&"strength"), 5.0), "example passive should apply its attribute bonus"):
		return
	var power_strike: SkillDefinition = component.get_skill(&"power_strike")
	if not _expect(power_strike.cast is InstantSkillCast, "instant skill should use an instant cast resource"):
		return
	if not _expect(component.start_skill(&"power_strike", target) == null, "instant-only cast should not create a runtime execution"):
		return
	if not _expect(component.cast(&"power_strike", target), "first skill cast should succeed"):
		return
	if not _expect(is_equal_approx(target.health, 75.0), "example damage action should apply damage"):
		return
	if not _expect(not component.call("cast", &"power_strike", target), "cooldown should block a second cast"):
		return
	component.call("_process", 1.0)
	if not _expect(component.call("cast", &"power_strike", target), "skill should be usable after cooldown"):
		return
	var field_mend: SkillDefinition = component.call("get_skill", &"field_mend")
	if not _expect(field_mend.cast is InstantSkillCast, "field_mend should resolve to the default instant cast"):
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

	if not _test_channeling(component, target):
		return
	if not _test_cooldown_policies(component, target):
		return
	if not _test_partial_action_failure(component, target):
		return
	if not _test_cooldown_reduction(target):
		return
	if not _test_cooldown_controls():
		return
	if not _test_manual_update(target):
		return
	if not _test_shared_resource_isolation():
		return

	print("Skill system, examples, and channel execution tests passed.")
	quit(0)

func _test_channeling(component: Node, target: Node) -> bool:
	var skill: SkillDefinition = component.call("get_skill", &"arcane_channel")
	var initial_health: float = target.health
	var completed_count := [0]
	component.execution_completed.connect(func(_id: StringName, _execution: SkillExecution) -> void: completed_count[0] += 1, CONNECT_ONE_SHOT)
	if not _expect(skill.cast is ChannelSkillCast, "channel skill should own a channel cast resource"):
		return false
	var execution: SkillExecution = component.call("start_skill", &"arcane_channel", target)
	if not _expect(execution != null and execution.is_running, "channel should start and return a running execution"):
		return false
	if not _expect(component.call("is_skill_active", &"arcane_channel"), "channel should be tracked as active"):
		return false
	if not _expect(execution.tick_count == 0, "channel should not tick immediately by default"):
		return false
	if not _expect(not component.call("cast", &"arcane_channel", target), "cast() should reject a channel-only cast"):
		return false
	if not _expect(component.call("start_skill", &"arcane_channel", target) == null, "same channel should not be started twice"):
		return false

	component.call("_process", 0.5)
	if not _expect(execution.tick_count == 1 and is_equal_approx(target.health, initial_health - 5.0), "channel should apply one damage tick at half a second"):
		return false
	component.call("_process", 1.5)
	if not _expect(execution.state == SkillExecution.State.COMPLETED, "channel should complete at its configured duration"):
		return false
	if not _expect(execution.tick_count == 4, "channel should process all due ticks without drift"):
		return false
	if not _expect(is_equal_approx(target.health, initial_health - 20.0), "channel should apply all four tick effects"):
		return false
	if not _expect(completed_count[0] == 1 and not component.call("is_skill_active", &"arcane_channel"), "completion should emit once and clear the active execution"):
		return false
	if not _expect(component.call("is_on_cooldown", &"arcane_channel"), "ON_SUCCESS cooldown should begin after completion"):
		return false
	component.call("_process", 2.0)
	if not _expect(not component.call("is_on_cooldown", &"arcane_channel"), "cooldown should expire after its duration"):
		return false

	var cancel_health: float = target.health
	var cancelled_count := [0]
	component.execution_cancelled.connect(func(_id: StringName, _execution: SkillExecution) -> void: cancelled_count[0] += 1, CONNECT_ONE_SHOT)
	var cancelled_execution: SkillExecution = component.call("start_skill", &"arcane_channel", target)
	component.call("_process", 0.5)
	if not _expect(cancelled_execution.cancel(), "active channel should be cancellable"):
		return false
	component.call("_process", 1.5)
	if not _expect(cancelled_execution.state == SkillExecution.State.CANCELLED, "cancel should prevent completion"):
		return false
	if not _expect(cancelled_execution.tick_count == 1 and is_equal_approx(target.health, cancel_health - 5.0), "cancelled channel should not receive later ticks"):
		return false
	if not _expect(cancelled_count[0] == 1 and not component.call("is_skill_active", &"arcane_channel"), "cancel should emit once and clear active execution"):
		return false
	if not _expect(not component.call("is_on_cooldown", &"arcane_channel"), "ON_SUCCESS should not start cooldown for a cancelled channel"):
		return false

	var partial := SkillDefinition.new()
	partial.skill_id = &"partial_channel"
	partial.cast = _channel_cast(1.0, 0.6)
	partial.cooldown = 1.0
	partial.cooldown_policy = SkillDefinition.CooldownPolicy.ON_FINISH
	var partial_action := ExampleChannelDamageAction.new()
	partial.actions.append(partial_action)
	component.call("add_skill", partial)
	var partial_execution: SkillExecution = component.call("start_skill", &"partial_channel", target)
	component.call("_process", 0.95)
	if not _expect(partial_execution.tick_count == 1 and partial_execution.is_running, "non-divisible interval should not add a spurious final tick"):
		return false
	component.call("_process", 0.05)
	if not _expect(partial_execution.state == SkillExecution.State.COMPLETED and partial_execution.tick_count == 1, "channel should finish at exact duration without an extra tick"):
		return false
	if not _expect(component.call("is_on_cooldown", &"partial_channel"), "ON_FINISH should apply cooldown after exact-duration completion"):
		return false

	var interruptible := SkillDefinition.new()
	interruptible.skill_id = &"interruptible_channel"
	interruptible.cast = _channel_cast(3.0, 1.0)
	interruptible.actions.append(ExampleChannelDamageAction.new())
	component.call("add_skill", interruptible)
	var interrupted: SkillExecution = component.call("start_skill", &"interruptible_channel", target)
	if not _expect(component.call("remove_skill", &"interruptible_channel") and interrupted.state == SkillExecution.State.CANCELLED, "removing a skill should cancel its active execution"):
		return false
	return true

func _test_cooldown_policies(component: Node, target: Node) -> bool:
	var definition := SkillDefinition.new()
	definition.skill_id = &"test_channel"
	definition.cast = _channel_cast(1.0, 1.0)
	definition.cooldown = 2.0
	var action := ExampleChannelDamageAction.new()
	action.damage_per_tick = 1.0
	definition.actions.append(action)
	component.call("add_skill", definition)

	definition.cooldown_policy = SkillDefinition.CooldownPolicy.ON_START
	var on_start: SkillExecution = component.call("start_skill", &"test_channel", target)
	if not _expect(on_start != null and on_start.is_running and component.call("is_on_cooldown", &"test_channel"), "ON_START cooldown should begin immediately"):
		return false
	on_start.cancel()
	component.call("_process", 2.0)

	definition.cooldown_policy = SkillDefinition.CooldownPolicy.ON_FINISH
	var on_finish: SkillExecution = component.call("start_skill", &"test_channel", target)
	if not _expect(on_finish != null and on_finish.is_running and not component.call("is_on_cooldown", &"test_channel"), "ON_FINISH should not start cooldown while channel is active"):
		return false
	component.call("_process", 1.0)
	if not _expect(on_finish.state == SkillExecution.State.COMPLETED and component.call("is_on_cooldown", &"test_channel"), "ON_FINISH should start cooldown after successful completion"):
		return false
	component.call("_process", 2.0)
	definition.cooldown_policy = SkillDefinition.CooldownPolicy.ON_START_AND_FINISH
	var both: SkillExecution = component.call("start_skill", &"test_channel", target)
	if not _expect(both != null and both.is_running and component.call("is_on_cooldown", &"test_channel"), "ON_START_AND_FINISH should start cooldown immediately"):
		return false
	component.call("_process", 1.0)
	if not _expect(both.state == SkillExecution.State.COMPLETED and component.call("is_on_cooldown", &"test_channel"), "ON_START_AND_FINISH should refresh cooldown after completion"):
		return false

	var instant := SkillDefinition.new()
	instant.skill_id = &"instant_policy_test"
	instant.cooldown = 2.0
	var instant_action := InstantTestAction.new()
	instant.actions.append(instant_action)
	component.call("add_skill", instant)
	instant.cooldown_policy = SkillDefinition.CooldownPolicy.ON_SUCCESS
	instant_action.succeeds = false
	if not _expect(not component.call("cast", &"instant_policy_test") and not component.call("is_on_cooldown", &"instant_policy_test"), "instant ON_SUCCESS should not apply cooldown after failure"):
		return false
	instant.cooldown_policy = SkillDefinition.CooldownPolicy.ON_FINISH
	if not _expect(not component.call("cast", &"instant_policy_test") and component.call("is_on_cooldown", &"instant_policy_test"), "instant ON_FINISH should apply cooldown after failure"):
		return false
	component.call("_process", 2.0)
	instant.cooldown_policy = SkillDefinition.CooldownPolicy.ON_START
	instant_action.succeeds = true
	if not _expect(component.call("cast", &"instant_policy_test") and component.call("is_on_cooldown", &"instant_policy_test"), "instant ON_START should apply cooldown before execution"):
		return false
	return true

func _test_partial_action_failure(component: SkillComponent, target: Node) -> bool:
	var definition := SkillDefinition.new()
	definition.skill_id = &"partial_instant_action_test"
	definition.cooldown = 3.0
	var damage := ExampleDamageAction.new()
	damage.amount = 7.0
	var failure := InstantTestAction.new()
	failure.succeeds = false
	definition.actions.append(damage)
	definition.actions.append(failure)
	if not _expect(component.add_skill(definition), "partial action test skill should be added"):
		return false

	var health_before: float = target.health
	if not _expect(not component.cast(definition.skill_id, target), "cast should report failure when a later action fails"):
		return false
	if not _expect(is_equal_approx(target.health, health_before - damage.amount), "earlier successful action effect should remain applied"):
		return false
	if not _expect(component.is_on_cooldown(definition.skill_id), "partial action success should still start the ON_SUCCESS cooldown"):
		return false
	component._process(definition.cooldown)

	var first_failure := SkillDefinition.new()
	first_failure.skill_id = &"first_action_failure_test"
	first_failure.cooldown = 3.0
	var immediate_failure := InstantTestAction.new()
	immediate_failure.succeeds = false
	first_failure.actions.append(immediate_failure)
	first_failure.actions.append(damage)
	if not _expect(component.add_skill(first_failure), "first action failure test skill should be added"):
		return false
	health_before = target.health
	if not _expect(not component.cast(first_failure.skill_id, target), "cast should fail when its first action fails"):
		return false
	if not _expect(is_equal_approx(target.health, health_before) and not component.is_on_cooldown(first_failure.skill_id), "failure before any successful action should not apply ON_SUCCESS cooldown"):
		return false
	return true

func _test_cooldown_reduction(target: Node) -> bool:
	var actor := ExampleCombatant.new()
	var component = SkillComponentScript.new()
	root.add_child(actor)
	actor.add_child(component)

	var first := SkillDefinition.new()
	first.skill_id = &"cooldown_reduce_first"
	first.cooldown = 5.0
	first.cooldown_policy = SkillDefinition.CooldownPolicy.ON_START
	first.actions.append(InstantTestAction.new())
	component.skills.append(first)

	var second := SkillDefinition.new()
	second.skill_id = &"cooldown_reduce_second"
	second.cooldown = 3.0
	second.cooldown_policy = SkillDefinition.CooldownPolicy.ON_START
	second.actions.append(InstantTestAction.new())
	component.skills.append(second)

	var channel := SkillDefinition.new()
	channel.skill_id = &"cooldown_reduce_channel"
	channel.cast = _channel_cast(4.0, 1.0)
	channel.cooldown = 10.0
	channel.cooldown_policy = SkillDefinition.CooldownPolicy.ON_START
	channel.actions.append(ExampleChannelDamageAction.new())
	component.skills.append(channel)

	if not _expect(component.call("cast", first.skill_id) and component.call("cast", second.skill_id), "instant skills should start cooldowns for reduction tests"):
		return false
	var execution: SkillExecution = component.call("start_skill", channel.skill_id, target)
	if not _expect(execution != null and execution.is_running, "channel should start for cooldown reduction test"):
		return false
	if not _expect(component.call("reduce_cooldown", first.skill_id, 2.0), "single cooldown should be reducible"):
		return false
	if not _expect(is_equal_approx(component.call("get_remaining_cooldown", first.skill_id), 3.0) and is_equal_approx(component.call("get_remaining_cooldown", second.skill_id), 3.0), "single cooldown reduction should leave other cooldowns unchanged"):
		return false
	if not _expect(is_equal_approx(execution.elapsed, 0.0), "reducing cooldowns should not advance active executions"):
		return false
	if not _expect(component.call("reduce_cooldowns", 2.0) == 3, "global cooldown reduction should report the number of cooldowns reduced"):
		return false
	if not _expect(is_equal_approx(component.call("get_remaining_cooldown", first.skill_id), 1.0) and is_equal_approx(component.call("get_remaining_cooldown", second.skill_id), 1.0) and is_equal_approx(component.call("get_remaining_cooldown", channel.skill_id), 8.0), "global cooldown reduction should reduce every addon-managed cooldown"):
		return false
	if not _expect(component.call("reduce_cooldown", &"missing_cooldown", 1.0) == false, "reducing a missing cooldown should return false"):
		return false
	if not _expect(component.call("reduce_cooldowns", 0.0) == 0 and component.call("reduce_cooldowns", -1.0) == 0, "non-positive cooldown reduction should be ignored"):
		return false
	if not _expect(component.call("reduce_cooldowns", 10.0) == 3, "large reduction should clear all active cooldowns"):
		return false
	if not _expect(not component.call("is_on_cooldown", first.skill_id) and not component.call("is_on_cooldown", second.skill_id) and not component.call("is_on_cooldown", channel.skill_id), "fully reduced cooldowns should be removed"):
		return false
	execution.cancel()
	return true

func _test_cooldown_controls() -> bool:
	var actor := ExampleCombatant.new()
	var component = SkillComponentScript.new()
	root.add_child(actor)
	actor.add_child(component)

	var definition := SkillDefinition.new()
	definition.skill_id = &"cooldown_controls_test"
	definition.cooldown = 5.0
	definition.cooldown_policy = SkillDefinition.CooldownPolicy.ON_START
	definition.actions.append(InstantTestAction.new())
	component.skills.append(definition)

	if not _expect(component.call("apply_cooldown", definition.skill_id), "configured cooldown should be applicable without casting"):
		return false
	if not _expect(is_equal_approx(component.call("get_remaining_cooldown", definition.skill_id), 5.0), "apply_cooldown should use the skill's configured duration"):
		return false
	if not _expect(not component.call("cast", definition.skill_id), "applying cooldown should not cast the skill and should block use"):
		return false
	if not _expect(component.call("set_cooldown_paused", definition.skill_id, true) and component.call("is_cooldown_paused", definition.skill_id), "skill cooldown should be pausable"):
		return false
	component.call("_process", 2.0)
	if not _expect(is_equal_approx(component.call("get_remaining_cooldown", definition.skill_id), 5.0), "paused cooldown should not decrease automatically"):
		return false
	if not _expect(component.call("reduce_cooldown", definition.skill_id, 1.0), "explicit reductions should work while the cooldown is paused"):
		return false
	if not _expect(is_equal_approx(component.call("get_remaining_cooldown", definition.skill_id), 4.0), "paused cooldown should accept explicit reduction"):
		return false
	if not _expect(component.call("set_cooldown", definition.skill_id, 7.0), "cooldown should be directly configurable"):
		return false
	component.call("_process", 1.0)
	if not _expect(is_equal_approx(component.call("get_remaining_cooldown", definition.skill_id), 7.0), "setting cooldown should preserve the paused state"):
		return false
	if not _expect(component.call("set_cooldown_paused", definition.skill_id, false) and not component.call("is_cooldown_paused", definition.skill_id), "skill cooldown should be resumable"):
		return false
	component.call("_process", 2.0)
	if not _expect(is_equal_approx(component.call("get_remaining_cooldown", definition.skill_id), 5.0), "resumed cooldown should decrease automatically"):
		return false
	if not _expect(component.call("set_cooldown", definition.skill_id, 0.0) and not component.call("is_on_cooldown", definition.skill_id), "setting a non-positive cooldown should clear it"):
		return false
	if not _expect(not component.call("apply_cooldown", &"missing_cooldown") and not component.call("set_cooldown", &"missing_cooldown", 2.0) and not component.call("set_cooldown_paused", &"missing_cooldown", true), "cooldown controls should reject unknown skills"):
		return false
	if not _expect(component.call("set_cooldown", definition.skill_id, 2.0) and component.call("set_cooldown_paused", definition.skill_id, true), "cooldown should pause before removal test"):
		return false
	if not _expect(component.call("remove_skill", definition.skill_id) and not component.call("is_cooldown_paused", definition.skill_id), "removing a skill should clear its paused cooldown state"):
		return false
	return true

func _test_manual_update(target: Node) -> bool:
	var definition := SkillDefinition.new()
	definition.skill_id = &"manual_update_test"
	definition.cast = _channel_cast(1.0, 0.5)
	definition.cooldown = 2.0
	definition.cooldown_policy = SkillDefinition.CooldownPolicy.ON_START
	var action := ExampleChannelDamageAction.new()
	action.damage_per_tick = 1.0
	definition.actions.append(action)

	var actor := ExampleCombatant.new()
	var component = SkillComponentScript.new()
	if not _expect(component.update_mode == SkillComponentScript.UpdateMode.AUTOMATIC, "automatic update mode should be the default"):
		return false
	component.update_mode = SkillComponentScript.UpdateMode.MANUAL
	component.skills.append(definition)
	actor.add_child(component)
	root.add_child(actor)

	var execution: SkillExecution = component.call("start_skill", &"manual_update_test", target)
	if not _expect(execution != null and execution.is_running, "manual update channel should start"):
		return false
	component.call("advance", 0.25)
	if not _expect(is_equal_approx(execution.elapsed, 0.25) and is_equal_approx(component.call("get_remaining_cooldown", &"manual_update_test"), 1.75), "manual advance should advance executions and cooldowns together"):
		return false
	component.call("_process", 0.5)
	if not _expect(is_equal_approx(execution.elapsed, 0.25) and is_equal_approx(component.call("get_remaining_cooldown", &"manual_update_test"), 1.75), "automatic processing should not double-advance while manual update is enabled"):
		return false
	component.call("advance", 0.75)
	if not _expect(execution.state == SkillExecution.State.COMPLETED and execution.tick_count == 2, "manual advance should process due ticks and complete the execution"):
		return false
	if not _expect(is_equal_approx(component.call("get_remaining_cooldown", &"manual_update_test"), 1.0), "manual advance should reduce cooldown by the same elapsed time"):
		return false
	component.call("advance", 1.0)
	if not _expect(not component.call("is_on_cooldown", &"manual_update_test"), "manual advance should expire cooldowns"):
		return false
	return true

func _test_shared_resource_isolation() -> bool:
	var shared_action := StatefulTestAction.new()
	var definition := SkillDefinition.new()
	definition.skill_id = &"shared_runtime_test"
	definition.cast = _channel_cast(2.0, 1.0)
	definition.actions.append(shared_action)

	var first_actor := ExampleCombatant.new()
	var first_component = SkillComponentScript.new()
	first_component.skills.append(definition)
	first_actor.add_child(first_component)
	root.add_child(first_actor)
	var second_actor := ExampleCombatant.new()
	var second_component = SkillComponentScript.new()
	second_component.skills.append(definition)
	second_actor.add_child(second_component)
	root.add_child(second_actor)

	var first_execution: SkillExecution = first_component.call("start_skill", &"shared_runtime_test")
	var second_execution: SkillExecution = second_component.call("start_skill", &"shared_runtime_test")
	if not _expect(first_execution != null and second_execution != null, "same shared definition should start on separate actors"):
		return false
	if not _expect(first_execution._started_actions[0] != second_execution._started_actions[0], "each execution should own a strategy instance"):
		return false
	first_component.call("_process", 1.0)
	if not _expect(first_execution._started_actions[0].ticks_run == 1 and second_execution._started_actions[0].ticks_run == 0, "strategy runtime state should be isolated per actor"):
		return false
	if not _expect(shared_action.ticks_run == 0, "shared resource strategy should remain unmodified"):
		return false
	first_execution.cancel()
	second_execution.cancel()

	var start_tick_definition := SkillDefinition.new()
	start_tick_definition.skill_id = &"start_tick_test"
	start_tick_definition.cast = _channel_cast(1.0, 0.5, true)
	var start_tick_action := StatefulTestAction.new()
	start_tick_definition.actions.append(start_tick_action)
	first_component.skills.append(start_tick_definition)
	var start_tick_execution: SkillExecution = first_component.call("start_skill", &"start_tick_test")
	if not _expect(start_tick_execution.tick_count == 1 and start_tick_execution._started_actions[0].ticks_run == 1, "tick_on_start should run the first tick immediately"):
		return false
	start_tick_execution.cancel()

	var failure_definition := SkillDefinition.new()
	failure_definition.skill_id = &"failure_channel_test"
	failure_definition.cast = _channel_cast(2.0, 0.5)
	failure_definition.cooldown = 1.0
	failure_definition.cooldown_policy = SkillDefinition.CooldownPolicy.ON_FINISH
	var failure_action := StatefulTestAction.new()
	failure_action.fail_after_ticks = 0
	failure_definition.actions.append(failure_action)
	first_component.skills.append(failure_definition)
	var failure_execution: SkillExecution = first_component.call("start_skill", &"failure_channel_test")
	if not _expect(failure_execution != null, "failure test channel should start"):
		return false
	first_component.call("_process", 0.5)
	if not _expect(failure_execution.state == SkillExecution.State.FAILED and not first_component.call("is_skill_active", &"failure_channel_test"), "failed tick should terminate and clear active channel"):
		return false
	if not _expect(first_component.call("is_on_cooldown", &"failure_channel_test"), "ON_FINISH should apply cooldown after failed execution"):
		return false
	return true

func _channel_cast(duration: float, interval: float, tick_on_start: bool = false) -> ChannelSkillCast:
	var cast := ChannelSkillCast.new()
	cast.duration = duration
	cast.tick_interval = interval
	cast.tick_on_start = tick_on_start
	return cast

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
