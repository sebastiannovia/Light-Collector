extends Node2D
class_name FishingRodPickup

const MAP_PAPER := preload("res://UI/map_paper.gd")
const ROD_TEXTURE := preload("res://Assets/fishing_rod/fishing_rod_pickup.png")
const WORLD_PROGRESS_PATH := "user://world_progress.cfg"
const PICKUP_RANGE := 150.0

var _nearby_player := false
var _rod_sprite: Sprite2D


func _ready() -> void:
	if not Engine.is_editor_hint():
		var progress := ConfigFile.new()
		if progress.load(WORLD_PROGRESS_PATH) == OK and bool(progress.get_value("world", "fishing_rod_obtained", false)):
			queue_free()
			return
		add_to_group("e_interactables")
	
	_rod_sprite = get_node_or_null("FishingRodArt") as Sprite2D
	if not _rod_sprite:
		_rod_sprite = Sprite2D.new()
		_rod_sprite.name = "FishingRodArt"
		_rod_sprite.texture = ROD_TEXTURE
		_rod_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_rod_sprite.scale = Vector2(0.30, 0.30)
		_rod_sprite.position = Vector2(0.0, -18.0)
		add_child(_rod_sprite)
	_update_depth_order()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	_update_depth_order()
	var was_nearby := _nearby_player
	_nearby_player = false
	for player in get_tree().get_nodes_in_group("map_player"):
		if not player is Node2D or not player.is_visible_in_tree():
			continue
		var feet: Vector2 = player.call("get_gathering_feet_position") if player.has_method("get_gathering_feet_position") else player.global_position
		if feet.distance_to(global_position) <= PICKUP_RANGE:
			_nearby_player = true
			break
	if was_nearby != _nearby_player:
		queue_redraw()


func _update_depth_order() -> void:
	var sort_y := global_position.y
	var area_node: Node = get_parent()
	while area_node and not area_node is MapArea:
		area_node = area_node.get_parent()
	if area_node is MapArea:
		sort_y -= (area_node as MapArea).global_position.y
	z_index = clampi(roundi(sort_y / 8.0), 1, 256)


func is_player_nearby() -> bool:
	return _nearby_player and is_visible_in_tree()


func interact(player: Node) -> bool:
	if not is_player_nearby() or not player.has_method("obtain_fishing_rod"):
		return false
	if not bool(player.call("obtain_fishing_rod")):
		return false
	queue_free()
	return true


func _draw() -> void:
	if not is_player_nearby():
		return
	var label := "[E] Pick Up Fishing Rod"
	var font := ThemeDB.fallback_font
	var text_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, MAP_PAPER.SUPPORT_SIZE).x
	var bubble := Rect2(Vector2(-text_width * 0.5 - 8.0, -112.0), Vector2(text_width + 16.0, 25.0))
	MAP_PAPER.draw_panel(self, bubble)
	draw_string(font, Vector2(bubble.position.x + 8.0, bubble.position.y + 17.0), label, HORIZONTAL_ALIGNMENT_LEFT, text_width, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)
