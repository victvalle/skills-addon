class_name ChannelSkillExecution
extends SkillExecution

var cast_definition: ChannelSkillCast
var _next_tick_time: float = 0.0

func _init(skill_definition: SkillDefinition, skill_context: SkillContext, cast: ChannelSkillCast) -> void:
	super(skill_definition, skill_context)
	cast_definition = cast.duplicate(true) as ChannelSkillCast if cast != null else null

func begin() -> bool:
	if state != State.CREATED:
		return false
	if definition == null or cast_definition == null:
		return _fail("Channel execution requires a definition and cast configuration.")
	if definition.actions.is_empty():
		return _fail("Channel skill has no actions.")
	if cast_definition.duration <= 0.0 or cast_definition.tick_interval <= 0.0:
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
	_next_tick_time = cast_definition.tick_interval
	return true

func tick_at_start() -> void:
	if is_running and cast_definition.tick_on_start:
		_run_tick(0.0, 0.0)

func advance(delta: float) -> void:
	if not is_running or delta <= 0.0:
		return

	var target_elapsed := minf(elapsed + delta, cast_definition.duration)
	while is_running and _next_tick_time <= target_elapsed + 0.000001 and _next_tick_time <= cast_definition.duration + 0.000001:
		var tick_elapsed := minf(_next_tick_time, cast_definition.duration)
		var tick_delta := tick_elapsed - elapsed
		elapsed = tick_elapsed
		if not _run_tick(tick_elapsed, tick_delta):
			return
		_next_tick_time += cast_definition.tick_interval

	if not is_running:
		return
	elapsed = target_elapsed
	if elapsed + 0.000001 >= cast_definition.duration:
		_complete()
