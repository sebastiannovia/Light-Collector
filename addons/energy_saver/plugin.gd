@tool
extends EditorPlugin


func _enable_plugin():
	if not ProjectSettings.has_setting("autoload/FpsSystem"):
		add_autoload_singleton("FpsSystem", "res://addons/energy_saver/Internal/fps_system.tscn")


func _disable_plugin():
	if ProjectSettings.has_setting("autoload/FpsSystem"):
		remove_autoload_singleton("FpsSystem")


func _enter_tree():
	add_custom_type("EnergySaver", "Node", load("res://addons/energy_saver/energy_saver.gd"), load("res://addons/energy_saver/Icon.png"))


func _exit_tree():
	remove_custom_type("EnergySaver")
