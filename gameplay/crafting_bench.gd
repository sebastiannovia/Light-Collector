@tool
extends Node2D
class_name CraftingBench

const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const MAP_PAPER := preload("res://UI/map_paper.gd")

@export_range(32.0, 512.0, 1.0) var interaction_range := 145.0

var _player: Node2D
var _nearby := false


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("e_interactables")
		_player = get_tree().get_first_node_in_group("map_player") as Node2D
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("map_player") as Node2D
	var near_now := is_player_nearby()
	if near_now != _nearby:
		_nearby = near_now
		queue_redraw()


func is_player_nearby() -> bool:
	return is_visible_in_tree() and is_instance_valid(_player) and _player.global_position.distance_to(global_position) <= interaction_range


func interact(player: Node) -> bool:
	if not is_player_nearby() or not player.has_method("craft_resin_light"):
		return false
	if not bool(player.call("craft_resin_light")):
		return false
	ACTION_FX.burst(self, to_global(Vector2(0, -32)), ACTION_FX.Kind.LIGHT, z_index + 1, Vector2.UP, Color("ff9c43"))
	return true


func _draw() -> void:
	draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.30))
	draw_circle(Vector2.ZERO, 64.0, Color("241a2550"))
	draw_set_transform(Vector2.ZERO)

	var panel := Rect2(-170, -250, 340, 92) if _nearby else Rect2(-112, -205, 224, 45)
	MAP_PAPER.draw_panel(self, panel)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(panel.position.x + 12.0, panel.position.y + 27.0), "Crafting Bench", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x - 24.0, MAP_PAPER.BODY_SIZE, MAP_PAPER.INK_COLOR)
	if _nearby:
		draw_string(font, Vector2(panel.position.x + 12.0, panel.position.y + 52.0), "[E] Craft Resin Light", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x - 24.0, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)
		draw_string(font, Vector2(panel.position.x + 12.0, panel.position.y + 75.0), "1 Light + 1 Resin  ·  [G] Place on a path", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x - 24.0, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)
