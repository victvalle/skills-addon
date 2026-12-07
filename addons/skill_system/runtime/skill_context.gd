class_name SkillContext
extends RefCounted

var source: Node
var target: Node
var payload: Dictionary

func _init(source_actor: Node, target_node: Node = null, extra_payload: Dictionary = {}) -> void:
	source = source_actor
	target = target_node
	payload = extra_payload
