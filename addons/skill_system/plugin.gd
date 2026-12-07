@tool
extends EditorPlugin

const SKILL_COMPONENT_SCRIPT := preload("res://addons/skill_system/runtime/skill_component.gd")

func _enter_tree() -> void:
	add_custom_type("SkillComponent", "Node", SKILL_COMPONENT_SCRIPT, null)

func _exit_tree() -> void:
	remove_custom_type("SkillComponent")
