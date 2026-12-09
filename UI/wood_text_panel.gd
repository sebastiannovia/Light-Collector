@tool
extends PanelContainer
class_name WoodTextPanel

const WOOD_TEXTURE := preload("res://UI/wood_window_base.png")
const BOARD_REGION := Rect2(Vector2(104, 83), Vector2(934, 280))
const BOARD_STEP := Vector2(902, 220)
const TWO_BOARD_SIZE := BOARD_REGION.size + Vector2(0, BOARD_STEP.y)
const SIDE_PADDING := 48.0

@export var board_tint := Color(0.59, 0.53, 0.48):
	set(value):
		board_tint = value
		queue_redraw()


func _ready() -> void:
	custom_minimum_size = custom_minimum_size.max(BOARD_REGION.size)
	if not has_theme_stylebox_override(&"panel"):
		var padding := StyleBoxEmpty.new()
		padding.content_margin_left = SIDE_PADDING
		padding.content_margin_top = 40.0
		padding.content_margin_right = SIDE_PADDING
		padding.content_margin_bottom = 42.0
		add_theme_stylebox_override(&"panel", padding)
	resized.connect(queue_redraw)


func _draw() -> void:
	var extra_space := (size.round() - BOARD_REGION.size).max(Vector2.ZERO)
	var extra_boards := Vector2i((extra_space / BOARD_STEP).ceil())
	var grid_size := BOARD_REGION.size + Vector2(extra_boards) * BOARD_STEP
	var top_left := ((size - grid_size) * 0.5).floor()
	# Draw the upper boards last so their lower edges sit over the next row.
	for row in range(extra_boards.y, -1, -1):
		for column in range(extra_boards.x, -1, -1):
			var origin := top_left + Vector2(column, row) * BOARD_STEP
			draw_texture_rect_region(WOOD_TEXTURE, Rect2(origin, BOARD_REGION.size), BOARD_REGION, board_tint)
