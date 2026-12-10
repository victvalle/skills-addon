class_name SkillContext
extends RefCounted

var source: Node
var target: Node
var payload: Dictionary
var _successful_action_count: int = 0

func _init(source_actor: Node, target_node: Node = null, extra_payload: Dictionary = {}) -> void:
	source = source_actor
	target = target_node
	payload = extra_payload

func _record_action_success() -> void:
	_successful_action_count += 1

func _has_successful_actions() -> bool:
	return _successful_action_count > 0
