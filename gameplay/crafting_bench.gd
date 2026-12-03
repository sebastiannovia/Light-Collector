@tool
extends Node2D
class_name CraftingBench

const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const RESIN_ICON := preload("res://Assets/Resin/resin_goop_03.png")
const LIGHT_ICON := preload("res://Assets/Lights/light_path_resin.png")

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
	draw_set_transform(Vector2.ZERO)
	draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.30))
	draw_circle(Vector2.ZERO, 64.0, Color("241a2550"))
	draw_set_transform(Vector2.ZERO)
	for x: float in [-47.0, 38.0]:
		draw_rect(Rect2(x - 2, -22, 14, 33), Color("33232b"))
		draw_rect(Rect2(x, -22, 7, 29), Color("9b6039"))
	draw_rect(Rect2(-60, -53, 120, 35), Color("33232b"))
	draw_rect(Rect2(-56, -49, 112, 19), Color("a96d40"))
	draw_rect(Rect2(-56, -30, 112, 8), Color("74482f"))
	draw_line(Vector2(-46, -44), Vector2(47, -44), Color("c18651"), 2.0)
	draw_line(Vector2(-47, -35), Vector2(47, -35), Color("75472f"), 2.0)
	draw_texture_rect(RESIN_ICON, Rect2(-37, -67, 38, 38), false)
	draw_texture_rect(LIGHT_ICON, Rect2(11, -84, 49, 49), false)

	var panel := Rect2(-163, -167, 326, 77) if _nearby else Rect2(-88, -125, 176, 31)
	draw_rect(panel, Color("152231ef"))
	draw_rect(panel, Color("d69a55"), false, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(panel.position.x, panel.position.y + 21.0), "Crafting Bench", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 16, Color("fff0bd"))
	if _nearby:
		draw_string(font, Vector2(panel.position.x, panel.position.y + 44.0), "[E] Craft Resin Light", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 16, Color("ffd166"))
		draw_string(font, Vector2(panel.position.x, panel.position.y + 64.0), "1 Light + 1 Resin  ·  [G] Place on a path", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 14, Color("e4dcc8"))
