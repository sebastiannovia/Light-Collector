extends Control
class_name LightHUD

const MAP_PAPER := preload("res://UI/map_paper.gd")

var count := 0
var hud_position := Vector2(28.0, 28.0)
var panel_size := Vector2(220.0, 64.0)
var light_color := Color("ffd166")

func configure(initial_count: int, position_on_screen: Vector2) -> void:
	count = maxi(0, initial_count)
	hud_position = position_on_screen
	position = hud_position
	size = panel_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func set_count(new_count: int) -> void:
	count = maxi(0, new_count)
	queue_redraw()

func _draw() -> void:
	MAP_PAPER.draw_frame(self, panel_size, MAP_PAPER.PAPER_COLOR, MAP_PAPER.INK_COLOR)
	var center := Vector2(34.0, panel_size.y * 0.5)
	draw_circle(center, 13.0, light_color)
	draw_circle(center, 7.0, Color("fff5bf"))
	draw_string(ThemeDB.fallback_font, Vector2(58.0, 28.0), "Light", HORIZONTAL_ALIGNMENT_LEFT, -1, MAP_PAPER.BODY_SIZE, MAP_PAPER.INK_COLOR)
	draw_string(ThemeDB.fallback_font, Vector2(58.0, 51.0), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)
