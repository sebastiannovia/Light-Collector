@tool
extends PanelContainer
class_name WoodTextPanel

const MAP_PAPER := preload("res://UI/map_paper.gd")

@export var content_padding := Vector2(24.0, 18.0):
	set(value):
		content_padding = value
		if is_node_ready():
			MAP_PAPER.style_panel(self, content_padding)


func _ready() -> void:
	custom_minimum_size = custom_minimum_size.max(Vector2(934.0, 280.0))
	MAP_PAPER.style_panel(self, content_padding)
