extends Node

## Add this component under an actor. Skill/passive definitions are shared resources;
## cooldowns and activated passive tokens belong to this component instance.
@export var skills: Array[SkillDefinition] = []
@export var passives: Array[PassiveDefinition] = []

var _cooldowns: Dictionary = {}
var _active_passives: Dictionary = {}

func _ready() -> void:
	for passive in passives.duplicate():
		if passive != null and not _activate_passive(passive):
			push_warning("Could not activate passive '%s'. Check its strategies and owner." % passive.passive_id)

func _process(delta: float) -> void:
	for skill_id: Variant in _cooldowns.keys():
		var remaining := maxf(float(_cooldowns[skill_id]) - delta, 0.0)
		if is_zero_approx(remaining):
			_cooldowns.erase(skill_id)
		else:
			_cooldowns[skill_id] = remaining

func add_skill(definition: SkillDefinition) -> bool:
	if definition == null or definition.skill_id == &"" or get_skill(definition.skill_id) != null:
		return false
	skills.append(definition)
	return true

func remove_skill(skill_id: StringName) -> bool:
	var definition := get_skill(skill_id)
	if definition == null:
		return false
	skills.erase(definition)
	_cooldowns.erase(skill_id)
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

func cast(skill_id: StringName, target: Node = null, payload: Dictionary = {}) -> bool:
	var definition := get_skill(skill_id)
	if definition == null or is_on_cooldown(skill_id):
		return false
	var actor := get_parent()
	if actor == null:
		return false
	var context := SkillContext.new(actor, target, payload)
	if not definition.execute(context):
		return false
	if definition.cooldown > 0.0:
		_cooldowns[skill_id] = definition.cooldown
	return true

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
	var token := StringName("skill-component:%d:passive:%d" % [get_instance_id(), definition.get_instance_id()])
	var context := SkillContext.new(actor, actor)
	if not definition.activate(context, token):
		return false
	_active_passives[definition.passive_id] = {"definition": definition, "token": token}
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
	for passive_id: Variant in _active_passives.keys():
		_deactivate_passive(passive_id)
