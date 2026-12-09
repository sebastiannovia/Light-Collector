@tool
extends Node2D
class_name WorldItemDrop

signal collected(item_id: StringName, quantity: int)

@export var item_id: StringName
@export var quantity := 1
@export var collection_radius := 54.0
@export var display_quantity := true
## Index in the item's Ground Icons array. Use -1 to choose from the node's path.
@export var ground_icon_variant := -1
## Lets a standalone pickup display its art in the editor without an ItemDatabase.
@export var preview_icon: Texture2D:
	set(value):
		preview_icon = value
		queue_redraw()

var _database: ItemDatabase
var _feedback := ""
var _flower_time := 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if item_id == &"flower":
		var marker_material := CanvasItemMaterial.new()
		marker_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = marker_material
		_flower_time = float(posmod(hash(get_path()), 100)) * 0.06
	add_to_group("world_item_drops")
	var databases := get_tree().get_nodes_in_group("item_database")
	if not databases.is_empty():
		_database = databases[0] as ItemDatabase
	queue_redraw()

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree():
		return
	if item_id == &"flower":
		_flower_time += delta
		queue_redraw()
	if quantity <= 0:
		queue_free()
		return
	if not is_instance_valid(_database):
		_database = get_tree().get_first_node_in_group("item_database") as ItemDatabase
		if _database:
			queue_redraw()
	var definition := _database.get_definition(item_id) if _database else null
	if not definition:
		return
	for node in get_tree().get_nodes_in_group("map_player"):
		if node is Node2D and (node as Node2D).global_position.distance_to(global_position) <= collection_radius:
			if node.has_method("can_collect_resources") and not node.call("can_collect_resources"):
				continue
			var inventories := get_tree().get_nodes_in_group("player_inventory")
			if inventories.is_empty():
				return
			var inventory := inventories[0] as PlayerInventory
			var accepted := inventory.add_item(item_id, quantity)
			if accepted > 0:
				quantity -= accepted
				_feedback = "Collected %d %s" % [accepted, definition.display_name]
				collected.emit(item_id, accepted)
				queue_redraw()
				if quantity <= 0:
					queue_free()
			elif quantity > 0:
				inventory.set_feedback("Inventory full")
				_feedback = "Full"
				queue_redraw()
			return

func _draw() -> void:
	if Engine.is_editor_hint() and not preview_icon:
		return
	var definition := _database.get_definition(item_id) if _database else null
	var color := definition.world_color if definition else Color("d69a55")
	draw_circle(Vector2(0, 8), 17, Color(0, 0, 0, 0.25))
	if item_id == &"flower":
		var pulse := 0.5 + 0.5 * sin(_flower_time * 4.0)
		draw_arc(Vector2(0, 8), 22.0 + 2.0 * pulse, 0.0, TAU, 28, Color(1.0, 0.68, 0.78, 0.5 + 0.4 * pulse), 2.0, true)
		var star := Vector2(0, -49 - 4.0 * pulse)
		draw_colored_polygon(PackedVector2Array([
			star + Vector2.UP * 8, star + Vector2.RIGHT * 5,
			star + Vector2.DOWN * 8, star + Vector2.LEFT * 5,
		]), Color("fff4d3"))
	var ground_icon := _get_ground_icon(definition)
	if not ground_icon:
		ground_icon = preview_icon
	if ground_icon:
		var icon_size := ground_icon.get_size()
		var ground_size := definition.ground_icon_size if definition else 64.0
		var display_size := icon_size * (ground_size / maxf(icon_size.x, icon_size.y))
		draw_texture_rect(ground_icon, Rect2(-display_size * 0.5, display_size), false)
	else:
		draw_circle(Vector2.ZERO, 14, color)
		draw_arc(Vector2.ZERO, 14, 0.0, TAU, 24, Color("f4f0df"), 2.0)
	if display_quantity and quantity > 1:
		draw_string(ThemeDB.fallback_font, Vector2(12, -12), str(quantity), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

func _get_ground_icon(definition: ItemDefinition) -> Texture2D:
	if not definition:
		return null
	if not definition.ground_icons.is_empty():
		var index := ground_icon_variant
		if index < 0 or index >= definition.ground_icons.size():
			index = posmod(hash(get_path()), definition.ground_icons.size())
		var variant := definition.ground_icons[index]
		if variant:
			return variant
	return definition.icon
