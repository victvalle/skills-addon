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
var _next_tick_time: float = 0.0

func _init(skill_definition: SkillDefinition, skill_context: SkillContext) -> void:
	definition = skill_definition.duplicate(true) as SkillDefinition if skill_definition != null else null
	context = skill_context

func begin() -> bool:
	if state != State.CREATED:
		return false
	if definition == null or definition.execution_mode != SkillDefinition.ExecutionMode.CHANNEL:
		return _fail("Execution requires a channel skill definition.")
	if definition.actions.is_empty():
		return _fail("Channel skill has no actions.")
	if definition.channel_duration <= 0.0 or definition.tick_interval <= 0.0:
		return _fail("Channel duration and tick interval must be greater than zero.")
	if context == null:
		return _fail("Execution requires a skill context.")

	for action in definition.actions:
		if action == null:
			return _fail("A skill action is missing.")
		var runtime_action := action.duplicate(true) as SkillAction
		if runtime_action == null:
			return _fail("A skill action could not be duplicated for runtime.")
		_started_actions.append(runtime_action)
		if not runtime_action.begin(context):
			return _fail("A skill action failed to begin.")

	state = State.RUNNING
	_next_tick_time = definition.tick_interval
	return true

func tick_at_start() -> void:
	if is_running and definition.tick_on_start:
		_run_tick(0.0, 0.0)

func advance(delta: float) -> void:
	if not is_running or delta <= 0.0:
		return

	var target_elapsed := minf(elapsed + delta, definition.channel_duration)
	while is_running and _next_tick_time <= target_elapsed + 0.000001 and _next_tick_time <= definition.channel_duration + 0.000001:
		var tick_elapsed := minf(_next_tick_time, definition.channel_duration)
		var tick_delta := tick_elapsed - elapsed
		elapsed = tick_elapsed
		if not _run_tick(tick_elapsed, tick_delta):
			return
		_next_tick_time += definition.tick_interval

	if not is_running:
		return
	elapsed = target_elapsed
	if elapsed + 0.000001 >= definition.channel_duration:
		_complete()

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
