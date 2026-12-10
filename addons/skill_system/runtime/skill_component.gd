class_name SkillComponent
extends Node

enum UpdateMode { AUTOMATIC, MANUAL }

signal execution_started(skill_id: StringName, execution: SkillExecution)
signal execution_ticked(skill_id: StringName, execution: SkillExecution, tick_index: int, elapsed: float)
signal execution_completed(skill_id: StringName, execution: SkillExecution)
signal execution_cancelled(skill_id: StringName, execution: SkillExecution)
signal execution_failed(skill_id: StringName, execution: SkillExecution, reason: String)
signal execution_finished(skill_id: StringName, execution: SkillExecution)

## Definitions are shared resources; runtime cooldowns/executions belong to this component.
@export var skills: Array[SkillDefinition] = []
@export var passives: Array[PassiveDefinition] = []
## Select automatic processing or explicit updates through advance().
@export var update_mode: UpdateMode = UpdateMode.AUTOMATIC

var _cooldowns: Dictionary = {}
var _paused_cooldowns: Dictionary = {}
var _active_passives: Dictionary = {}
var _active_executions: Dictionary = {}
var _is_advancing: bool = false

func _ready() -> void:
	for passive in passives.duplicate():
		if passive != null and not _activate_passive(passive):
			push_warning("Could not activate passive '%s'. Check its strategies and owner." % passive.passive_id)

func _process(delta: float) -> void:
	if update_mode == UpdateMode.AUTOMATIC:
		_advance(delta)

## Manually advances cooldowns and active executions. Requires update_mode to be MANUAL.
func advance(delta: float) -> void:
	if update_mode != UpdateMode.MANUAL:
		push_warning("SkillComponent.advance() requires update_mode to be MANUAL.")
		return
	_advance(delta)

func _advance(delta: float) -> void:
	if not is_finite(delta) or delta < 0.0 or _is_advancing:
		return
	_is_advancing = true
	for skill_id: Variant in _cooldowns.keys():
		if _paused_cooldowns.has(skill_id):
			continue
		var remaining := maxf(float(_cooldowns[skill_id]) - delta, 0.0)
		if is_zero_approx(remaining):
			_cooldowns.erase(skill_id)
			_paused_cooldowns.erase(skill_id)
		else:
			_cooldowns[skill_id] = remaining
	for execution: SkillExecution in _active_executions.values().duplicate():
		execution.advance(delta)
	_is_advancing = false

func add_skill(definition: SkillDefinition) -> bool:
	if definition == null or definition.skill_id == &"" or get_skill(definition.skill_id) != null:
		return false
	skills.append(definition)
	return true

func remove_skill(skill_id: StringName) -> bool:
	var definition := get_skill(skill_id)
	if definition == null:
		return false
	cancel_skill(skill_id)
	skills.erase(definition)
	_cooldowns.erase(skill_id)
	_paused_cooldowns.erase(skill_id)
	return true

func get_skill(skill_id: StringName) -> SkillDefinition:
	for definition in skills:
		if definition != null and definition.skill_id == skill_id:
			return definition
	return null

func is_on_cooldown(skill_id: StringName) -> bool:
	return _cooldowns.has(skill_id)

func get_remaining_cooldown(skill_id: StringName) -> float:
	return float(_cooldowns.get(skill_id, 0.0))

## Applies the configured cooldown without executing the skill.
func apply_cooldown(skill_id: StringName) -> bool:
	var definition := get_skill(skill_id)
	if definition == null or not is_finite(definition.cooldown) or definition.cooldown <= 0.0:
		return false
	return set_cooldown(skill_id, definition.cooldown)

## Sets a skill's remaining cooldown. A non-positive duration clears it.
func set_cooldown(skill_id: StringName, seconds: float) -> bool:
	if get_skill(skill_id) == null or not is_finite(seconds):
		return false
	if seconds <= 0.0:
		_cooldowns.erase(skill_id)
		_paused_cooldowns.erase(skill_id)
	else:
		_cooldowns[skill_id] = seconds
	return true

## Pauses or resumes a skill's cooldown timer without affecting active executions.
func set_cooldown_paused(skill_id: StringName, paused: bool) -> bool:
	if get_skill(skill_id) == null or not _cooldowns.has(skill_id):
		return false
	if paused:
		_paused_cooldowns[skill_id] = true
	else:
		_paused_cooldowns.erase(skill_id)
	return true

func is_cooldown_paused(skill_id: StringName) -> bool:
	return _paused_cooldowns.has(skill_id)

## Reduces one active cooldown without advancing executions. Returns false if no cooldown was reduced.
func reduce_cooldown(skill_id: StringName, seconds: float) -> bool:
	if not is_finite(seconds) or seconds <= 0.0 or not _cooldowns.has(skill_id):
		return false
	_reduce_cooldown(skill_id, seconds)
	return true

## Reduces all active cooldowns without advancing executions. Returns the number of cooldowns reduced.
func reduce_cooldowns(seconds: float) -> int:
	if not is_finite(seconds) or seconds <= 0.0:
		return 0
	var reduced_count := 0
	for skill_id: Variant in _cooldowns.keys():
		_reduce_cooldown(skill_id, seconds)
		reduced_count += 1
	return reduced_count

func _reduce_cooldown(skill_id: StringName, seconds: float) -> void:
	var remaining := maxf(float(_cooldowns[skill_id]) - seconds, 0.0)
	if is_zero_approx(remaining):
		_cooldowns.erase(skill_id)
		_paused_cooldowns.erase(skill_id)
	else:
		_cooldowns[skill_id] = remaining

func is_skill_active(skill_id: StringName) -> bool:
	return not get_active_executions(skill_id).is_empty()

func get_active_executions(skill_id: StringName = &"") -> Array[SkillExecution]:
	var result: Array[SkillExecution] = []
	for execution: SkillExecution in _active_executions.values():
		if skill_id == &"" or execution.definition.skill_id == skill_id:
			result.append(execution)
	return result

func cast(skill_id: StringName, target: Node = null, payload: Dictionary = {}) -> bool:
	var definition := get_skill(skill_id)
	if definition == null or definition.cast == null or not definition.cast.supports_instant() or is_on_cooldown(skill_id):
		return false
	var actor := get_parent()
	if actor == null:
		return false
	var context := SkillContext.new(actor, target, payload)
	if _starts_cooldown(definition):
		_apply_cooldown(definition)
	var succeeded := definition.execute_instant(context)
	var had_successful_actions := context._has_successful_actions()
	if (succeeded or had_successful_actions) and _starts_terminal_cooldown(definition):
		_apply_cooldown(definition)
	elif not succeeded and definition.cooldown_policy in [SkillDefinition.CooldownPolicy.ON_FINISH, SkillDefinition.CooldownPolicy.ON_START_AND_FINISH]:
		_apply_cooldown(definition)
	return succeeded

## Starts a cast that provides a runtime execution and returns its handle, or null on rejection.
func start_skill(skill_id: StringName, target: Node = null, payload: Dictionary = {}) -> SkillExecution:
	var definition := get_skill(skill_id)
	if definition == null or definition.cast == null or not definition.cast.supports_execution() or is_on_cooldown(skill_id) or is_skill_active(skill_id):
		return null
	var actor := get_parent()
	if actor == null:
		return null

	var execution := definition.create_execution(SkillContext.new(actor, target, payload))
	if execution == null:
		return null
	execution.definition = definition.duplicate(true) as SkillDefinition
	if execution.definition == null:
		return null
	execution.ticked.connect(_on_execution_ticked.bind(skill_id, execution))
	execution.completed.connect(_on_execution_completed.bind(skill_id, execution))
	execution.cancelled.connect(_on_execution_cancelled.bind(skill_id, execution))
	execution.failed.connect(_on_execution_failed.bind(skill_id, execution))
	execution.finished.connect(_on_execution_finished.bind(skill_id, execution))
	if not execution.begin():
		return null

	if _starts_cooldown(definition):
		_apply_cooldown(definition)
	if execution.is_running:
		_active_executions[execution.get_instance_id()] = execution
		execution_started.emit(skill_id, execution)
		execution.tick_at_start()
	elif execution.state == SkillExecution.State.COMPLETED and _starts_terminal_cooldown(definition):
		_apply_cooldown(definition)
	elif execution.state == SkillExecution.State.FAILED and definition.cooldown_policy in [SkillDefinition.CooldownPolicy.ON_FINISH, SkillDefinition.CooldownPolicy.ON_START_AND_FINISH]:
		_apply_cooldown(definition)
	return execution

func cancel_execution(execution: SkillExecution) -> bool:
	if execution == null or not _active_executions.has(execution.get_instance_id()):
		return false
	return execution.cancel()

func cancel_skill(skill_id: StringName) -> int:
	var cancelled_count := 0
	for execution: SkillExecution in get_active_executions(skill_id):
		if execution.cancel():
			cancelled_count += 1
	return cancelled_count

func _starts_cooldown(definition: SkillDefinition) -> bool:
	return definition.cooldown_policy in [SkillDefinition.CooldownPolicy.ON_START, SkillDefinition.CooldownPolicy.ON_START_AND_FINISH]

func _starts_terminal_cooldown(definition: SkillDefinition) -> bool:
	return definition.cooldown_policy in [SkillDefinition.CooldownPolicy.ON_SUCCESS, SkillDefinition.CooldownPolicy.ON_FINISH, SkillDefinition.CooldownPolicy.ON_START_AND_FINISH]

func _apply_cooldown(definition: SkillDefinition) -> void:
	if definition.cooldown > 0.0:
		_cooldowns[definition.skill_id] = definition.cooldown

func _on_execution_ticked(tick_index: int, elapsed: float, skill_id: StringName, execution: SkillExecution) -> void:
	execution_ticked.emit(skill_id, execution, tick_index, elapsed)

func _on_execution_completed(skill_id: StringName, execution: SkillExecution) -> void:
	_active_executions.erase(execution.get_instance_id())
	if _starts_terminal_cooldown(execution.definition):
		_apply_cooldown(execution.definition)
	execution_completed.emit(skill_id, execution)

func _on_execution_cancelled(skill_id: StringName, execution: SkillExecution) -> void:
	_active_executions.erase(execution.get_instance_id())
	if execution.definition.cooldown_policy in [SkillDefinition.CooldownPolicy.ON_FINISH, SkillDefinition.CooldownPolicy.ON_START_AND_FINISH]:
		_apply_cooldown(execution.definition)
	execution_cancelled.emit(skill_id, execution)

func _on_execution_failed(reason: String, skill_id: StringName, execution: SkillExecution) -> void:
	_active_executions.erase(execution.get_instance_id())
	if execution.definition.cooldown_policy in [SkillDefinition.CooldownPolicy.ON_FINISH, SkillDefinition.CooldownPolicy.ON_START_AND_FINISH]:
		_apply_cooldown(execution.definition)
	execution_failed.emit(skill_id, execution, reason)

func _on_execution_finished(skill_id: StringName, execution: SkillExecution) -> void:
	_active_executions.erase(execution.get_instance_id())
	execution_finished.emit(skill_id, execution)

func add_passive(definition: PassiveDefinition) -> bool:
	if definition == null or definition.passive_id == &"" or _active_passives.has(definition.passive_id):
		return false
	if not _activate_passive(definition):
		return false
	if not passives.has(definition):
		passives.append(definition)
	return true

func remove_passive(passive_id: StringName) -> bool:
	if not _deactivate_passive(passive_id):
		return false
	for definition in passives.duplicate():
		if definition != null and definition.passive_id == passive_id:
			passives.erase(definition)
	return true

func _activate_passive(definition: PassiveDefinition) -> bool:
	if definition.passive_id == &"" or _active_passives.has(definition.passive_id):
		return false
	var actor := get_parent()
	if actor == null:
		return false
	var runtime_definition := definition.duplicate(true) as PassiveDefinition
	if runtime_definition == null:
		return false
	var token := StringName("skill-component:%d:passive:%d" % [get_instance_id(), definition.get_instance_id()])
	var context := SkillContext.new(actor, actor)
	if not runtime_definition.activate(context, token):
		return false
	_active_passives[definition.passive_id] = {"definition": runtime_definition, "token": token}
	return true

func _deactivate_passive(passive_id: StringName) -> bool:
	if not _active_passives.has(passive_id):
		return false
	var activation: Dictionary = _active_passives[passive_id]
	var definition: PassiveDefinition = activation["definition"]
	var token: StringName = activation["token"]
	var actor := get_parent()
	if actor != null:
		definition.deactivate(SkillContext.new(actor, actor), token)
	_active_passives.erase(passive_id)
	return true

func _exit_tree() -> void:
	for execution: SkillExecution in _active_executions.values().duplicate():
		execution.cancel()
	for passive_id: Variant in _active_passives.keys():
		_deactivate_passive(passive_id)
