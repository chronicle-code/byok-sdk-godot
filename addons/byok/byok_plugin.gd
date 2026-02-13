@tool
extends EditorPlugin


func _enter_tree() -> void:
	add_autoload_singleton("Byok", "res://addons/byok/byok_client.gd")


func _exit_tree() -> void:
	remove_autoload_singleton("Byok")
