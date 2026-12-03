extends Control


func _on_button_start_pressed() -> void:
	get_tree().change_scene_to_file("res://MapLayoutTemplate.tscn")


func _on_button_showroom_pressed() -> void:
	get_tree().change_scene_to_file("res://gameplay/showroom/showroom.tscn")


func _on_button_exit_pressed() -> void:
	get_tree().quit()
