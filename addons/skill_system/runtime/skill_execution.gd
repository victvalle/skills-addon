class_name SkillExecution
extends RefCounted

signal ticked(tick_index: int, elapsed: float)
signal completed
signal cancelled
signal failed(reason: String)
signal finished

enum State { CREATED, RUNNING, COMPLETED, CANCELLED, FAILED }

var definition: SkillDefinition
var context: SkillContext
var state: State = State.CREATED
var elapsed: float = 0.0
var tick_count: int = 0

var is_running: bool:
	get:
		return state == State.RUNNING

var _started_actions: Array[SkillAction] = []

func _init(skill_definition: SkillDefinition, skill_context: SkillContext) -> void:
	definition = skill_definition.duplicate(true) as SkillDefinition if skill_definition != null else null
	context = skill_context

func begin() -> bool:
	return _fail("This skill execution requires a cast-specific execution type.")

func tick_at_start() -> void:
	pass

func advance(_delta: float) -> void:
	pass

func cancel() -> bool:
	if not is_running:
		return false
	state = State.CANCELLED
	for index in range(_started_actions.size() - 1, -1, -1):
		_started_actions[index].cancel(context)
	cancelled.emit()
	finished.emit()
	return true

func _run_tick(tick_elapsed: float, tick_delta: float) -> bool:
	for action in _started_actions:
		if not action.tick(context, tick_elapsed, tick_delta):
			_fail("A skill action failed during a tick.")
			return false
	tick_count += 1
	ticked.emit(tick_count, tick_elapsed)
	return true

func _complete() -> void:
	state = State.COMPLETED
	for index in range(_started_actions.size() - 1, -1, -1):
		_started_actions[index].finish(context)
	completed.emit()
	finished.emit()

func _fail(reason: String) -> bool:
	state = State.FAILED
	for index in range(_started_actions.size() - 1, -1, -1):
		_started_actions[index].cancel(context)
	failed.emit(reason)
	finished.emit()
	return false
