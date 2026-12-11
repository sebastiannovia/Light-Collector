@tool
extends Node2D
class_name WorldItemDrop

signal collected(item_id: StringName, quantity: int)

const FLOWER_DEFINITION := preload("res://gameplay/items/flower.tres")
const MUSHROOM_DEFINITION := preload("res://gameplay/items/forest_mushroom.tres")
const WORLD_GLOW := preload("res://gameplay/world_glow.gd")
const TABLET_IDS: Array[StringName] = [&"tablet_1", &"tablet_2", &"tablet_3", &"tablet_4", &"tablet_5"]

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

## Candidate ground positions local to the parent area, checked again when regrowing.
@export var regrowth_sites := PackedVector2Array()
@export var renewable := false
var _initial_quantity := 1
var _natural_pickup := false
var _tablet_glow: PointLight2D
var _tablet_glow_elapsed := 0.0
var _database: ItemDatabase
var _feedback := ""

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_initial_quantity = quantity
	_natural_pickup = renewable or (get_parent() is MapArea and item_id in [&"flower", &"forest_mushroom"])
	if item_id in TABLET_IDS:
		_tablet_glow = WORLD_GLOW.make_light(128.0, Color("ffe7a2"), 0.58)
		_tablet_glow.name = "TabletGlow"
		_tablet_glow.position = Vector2(0.0, -6.0)
		add_child(_tablet_glow)
	add_to_group("world_item_drops")
	var databases := get_tree().get_nodes_in_group("item_database")
	if not databases.is_empty():
		_database = databases[0] as ItemDatabase
	_update_depth_order()
	queue_redraw()

func _update_depth_order() -> void:
	var area_node: Node = get_parent()
	while area_node and not area_node is MapArea:
		area_node = area_node.get_parent()
	if not area_node:
		for candidate in get_tree().get_nodes_in_group("map_areas"):
			var area := candidate as MapArea
			if not area:
				continue
			var local := area.to_local(global_position)
			if Rect2(Vector2.ZERO, area.area_size).has_point(local):
				area_node = area
				break
	var sort_y := global_position.y
	if area_node is MapArea:
		sort_y -= (area_node as MapArea).global_position.y
	z_index = clampi(roundi(sort_y / 8.0), 1, 256)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree():
		return
	if _tablet_glow:
		_tablet_glow_elapsed += delta
		_tablet_glow.energy = 0.52 + 0.08 * sin(_tablet_glow_elapsed * 2.2)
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
		if node is Node2D and _within_reach(node):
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
					if _natural_pickup:
						_regrow()
					else:
						queue_free()
			elif quantity > 0:
				inventory.set_feedback("Inventory full")
				_feedback = "Full"
				queue_redraw()
			return

func _within_reach(actor: Node2D) -> bool:
	if not _natural_pickup:
		return actor.global_position.distance_to(global_position) <= collection_radius
	var feet: Vector2 = actor.call("get_gathering_feet_position") if actor.has_method("get_gathering_feet_position") else actor.global_position
	var distance := feet.distance_to(global_position)
	if distance > collection_radius:
		return false
	if distance < 0.1:
		return true
	var ray := PhysicsRayQueryParameters2D.create(feet, global_position, 2 | 4)
	if actor is CollisionObject2D:
		ray.exclude = [actor.get_rid()]
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		return false
	for tree: HarvestableTree in get_tree().get_nodes_in_group("solid_tree_obstacles"):
		if tree.blocks_player_motion(feet, global_position, 0.0):
			return false
	return true

func _regrow() -> void:
	hide()
	await get_tree().create_timer(120.0, false).timeout
	if item_id == &"forest_mushroom" and not regrowth_sites.is_empty():
		var sites := Array(regrowth_sites)
		sites.shuffle()
		while true:
			var found := false
			for candidate: Vector2 in sites:
				if candidate.distance_to(position) < 128.0 or not _site_is_free(candidate):
					continue
				position = candidate
				found = true
				break
			if found:
				break
			await get_tree().create_timer(5.0, false).timeout
		_update_depth_order()
	quantity = _initial_quantity
	_feedback = ""
	show()
	queue_redraw()

func _site_is_free(candidate: Vector2) -> bool:
	var parent := get_parent() as Node2D
	var point := parent.to_global(candidate)
	var area: Node = parent
	while area and not area is MapArea:
		area = area.get_parent()
	if not area or not (area as MapArea).can_spawn_monster_at(point, 45.0):
		return false
	for sibling in parent.get_children():
		if sibling != self and sibling is WorldItemDrop and sibling.position.distance_to(candidate) < 130.0:
			return false
	for tree: HarvestableTree in get_tree().get_nodes_in_group("solid_tree_obstacles"):
		if tree.global_position.distance_to(point) < tree.trunk_collision_radius + 75.0:
			return false
	return true

func _draw() -> void:
	if Engine.is_editor_hint() and not preview_icon:
		return
	var definition := _database.get_definition(item_id) if _database else _natural_definition()
	var color := definition.world_color if definition else Color("d69a55")
	if item_id not in [&"flower", &"forest_mushroom"]:
		draw_circle(Vector2(0, 8), 17, Color(0, 0, 0, 0.25))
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
			index = _natural_variant_index(definition)
		var variant := definition.ground_icons[index]
		if variant:
			return variant
	return definition.icon


func _natural_definition() -> ItemDefinition:
	if item_id == &"flower":
		return FLOWER_DEFINITION
	if item_id == &"forest_mushroom":
		return MUSHROOM_DEFINITION
	return null


func _natural_variant_index(definition: ItemDefinition) -> int:
	var variant_count := definition.ground_icons.size()
	if variant_count <= 1:
		return 0
	var weights: Array[int] = []
	if item_id == &"flower" and variant_count == 8:
		weights = [2, 2, 2, 3, 1, 2, 2, 1]
	else:
		for variant_index in variant_count:
			weights.append(1)
	var variant_pool: Array[int] = []
	for variant_index in variant_count:
		for _weight in weights[variant_index]:
			variant_pool.append(variant_index)
	var rng := RandomNumberGenerator.new()
	var zone_name := get_parent().name if get_parent() else name
	rng.seed = str(zone_name, ":", item_id).hash()
	for index in range(variant_pool.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var swap_value := variant_pool[index]
		variant_pool[index] = variant_pool[swap_index]
		variant_pool[swap_index] = swap_value
	var parts := String(name).split("_")
	var suffix: String = parts[parts.size() - 1] if not parts.is_empty() else ""
	var sequence_index := suffix.to_int() if suffix.is_valid_int() else posmod(hash(get_path()), variant_pool.size())
	return variant_pool[posmod(sequence_index, variant_pool.size())]
