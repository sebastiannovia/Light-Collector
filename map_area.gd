@tool
extends Node2D
class_name MapArea

signal layout_changed

const FLOOR_SATURATION_SHADER := preload("res://floor_saturation.gdshader")
const FOREST_PATH_ATLAS := "res://Tiles/Atlases/forest_paths.png"
const CLAY_REGEN_SECONDS := 120.0
const CLAY_SHORE_TEXTURES := [
	"clay_shore_empty_animated.png",
	"clay_shore_one_animated.png",
	"clay_shore_two_animated.png",
]

@export var area_label := "NEW AREA":
	set(value):
		area_label = value
		_redraw_layout()

@export var area_size := Vector2(3840, 2160):
	set(value):
		area_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		_redraw_layout()

@export_group("Minimap")
@export var minimap_color := Color("95702cff")

@export_group("Monster Spawning")
@export var monster_spawning_enabled := true
@export_range(0, 100, 1) var maximum_alive_monsters := 10
@export var allowed_monster_scenes: Array[PackedScene] = []

@export_group("Resources")
@export var resource_collection_enabled := true

@export_group("Lighting")
@export var underground := false
## Limits what the player can see to nearby ground and passages in direct line of sight.
@export var fog_of_war_enabled := false

@export_group("Path Lights")
@export_range(1.0, 1200.0, 1.0) var normal_path_light_seconds := 180.0
@export_range(1.0, 2.0, 0.05) var resin_light_radius_multiplier := 1.35
@export_range(0, 255, 1) var path_tile_source_id := 0
@export var path_tile_atlas_coords := Vector2i(0, 3)
@export_range(0.75, 2.0, 0.05) var path_light_repel_tiles := 1.35

@export_group("Ground Appearance")
@export_range(1.0, 1.5, 0.01) var floor_saturation := 1.15

@export var grid_step := 256.0:
	set(value):
		grid_step = maxf(value, 1.0)
		path_width = maxf(grid_step, roundf(path_width / grid_step) * grid_step)
		_redraw_layout()

@export var show_grid := true:
	set(value):
		show_grid = value
		_redraw_layout()

@export_group("Side Paths")
@export var path_north := false:
	set(value):
		path_north = value
		_redraw_layout()

@export var north_path_offset_tiles := 0:
	set(value):
		north_path_offset_tiles = value
		_redraw_layout()

@export var north_path_tiles: Array[int] = []:
	set(value):
		north_path_tiles = value
		_redraw_layout()

@export var path_east := false:
	set(value):
		path_east = value
		_redraw_layout()

@export var east_path_offset_tiles := 0:
	set(value):
		east_path_offset_tiles = value
		_redraw_layout()

@export var east_path_tiles: Array[int] = []:
	set(value):
		east_path_tiles = value
		_redraw_layout()

@export var path_south := false:
	set(value):
		path_south = value
		_redraw_layout()

@export var south_path_offset_tiles := 0:
	set(value):
		south_path_offset_tiles = value
		_redraw_layout()

@export var south_path_tiles: Array[int] = []:
	set(value):
		south_path_tiles = value
		_redraw_layout()

@export var path_west := false:
	set(value):
		path_west = value
		_redraw_layout()

@export var west_path_offset_tiles := 0:
	set(value):
		west_path_offset_tiles = value
		_redraw_layout()

@export var west_path_tiles: Array[int] = []:
	set(value):
		west_path_tiles = value
		_redraw_layout()

@export var path_width := 256.0:
	set(value):
		path_width = maxf(grid_step, roundf(value / grid_step) * grid_step)
		_redraw_layout()

@export_group("Editor Placement")
@export var snap_to_neighbors := true
@export_range(1.0, 512.0, 1.0) var snap_distance := 96.0

const MAJOR_GRID_EVERY := 4
var _snapping := false
var _lit_path_cells: Dictionary[Vector2i, bool] = {}

enum WaterSurface { DRY, SHORE, DEEP }


func _register_clay_deposits() -> void:
	for child in get_children():
		var layer := child as TileMapLayer
		if layer:
			register_clay_deposits(layer)


func register_clay_deposits(layer: TileMapLayer) -> void:
	if not resource_collection_enabled or not layer.tile_set:
		return
	var one_source := clay_source_id(layer.tile_set, 1)
	var two_source := clay_source_id(layer.tile_set, 2)
	if one_source < 0 or two_source < 0:
		return
	for cell in layer.get_used_cells():
		var source_id := layer.get_cell_source_id(cell)
		if source_id == one_source:
			_create_clay_deposit(layer, cell, 1)
		elif source_id == two_source:
			_create_clay_deposit(layer, cell, 2)


static func clay_source_id(tiles: TileSet, quantity: int) -> int:
	for index in tiles.get_source_count():
		var source_id := tiles.get_source_id(index)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source and source.texture and source.texture.resource_path.get_file() == CLAY_SHORE_TEXTURES[quantity]:
			return source_id
	return -1


func _create_clay_deposit(layer: TileMapLayer, cell: Vector2i, quantity_left: int, refill_quantity := 0) -> void:
	if refill_quantity == 0:
		refill_quantity = quantity_left
	var deposit := HarvestableRock.new()
	deposit.name = "ClayDeposit_%d_%d" % [cell.x, cell.y]
	var tile_center := layer.map_to_local(cell)
	deposit.position = to_local(layer.to_global(tile_center))
	var alternative := layer.get_cell_alternative_tile(cell)
	var dry_side := Vector2.UP
	# Invert the transform used by _shore_surface_at to find the dry side on the map.
	if alternative & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
		dry_side = Vector2(dry_side.y, dry_side.x)
	if alternative & TileSetAtlasSource.TRANSFORM_FLIP_H:
		dry_side.x = -dry_side.x
	if alternative & TileSetAtlasSource.TRANSFORM_FLIP_V:
		dry_side.y = -dry_side.y
	deposit.shore_landward_direction = (layer.to_global(tile_center + dry_side) - layer.to_global(tile_center)).normalized()
	# The animated tile provides all of the art for this deposit.
	deposit.rock_texture = null
	deposit.hits_required = 2
	deposit.stone_quantity = 1
	deposit.interaction_range = 176.0
	deposit.prompt_text = "[E] Dig Clay"
	deposit.yield_item_id = &"clay"
	deposit.mined.connect(_on_clay_deposit_mined.bind(layer, cell, quantity_left - 1, alternative, refill_quantity))
	add_child(deposit)


func _on_clay_deposit_mined(_item_id: StringName, _quantity: int, layer: TileMapLayer, cell: Vector2i, quantity_left: int, alternative: int, refill_quantity: int) -> void:
	if not is_instance_valid(layer) or not layer.tile_set:
		return
	var next_source := clay_source_id(layer.tile_set, quantity_left)
	if next_source < 0:
		return
	layer.set_cell(cell, next_source, Vector2i.ZERO, alternative)
	if quantity_left > 0:
		_create_clay_deposit(layer, cell, quantity_left, refill_quantity)
		return
	await get_tree().create_timer(CLAY_REGEN_SECONDS, false).timeout
	if not is_instance_valid(layer) or not layer.tile_set:
		return
	if layer.get_cell_source_id(cell) != clay_source_id(layer.tile_set, 0):
		return
	var refill_source := clay_source_id(layer.tile_set, refill_quantity)
	if refill_source >= 0:
		layer.set_cell(cell, refill_source, Vector2i.ZERO, alternative)
		_create_clay_deposit(layer, cell, refill_quantity)


func water_surface_at(world_point: Vector2) -> WaterSurface:
	var surface := WaterSurface.DRY
	for layer_path in [^"BridgeArt", ^"WorldArt", ^"GroundArt"]:
		var layer := get_node_or_null(layer_path) as TileMapLayer
		if not layer or not layer.enabled or not layer.visible or not layer.tile_set:
			continue
		var type_layer := layer.tile_set.get_custom_data_layer_by_name("tile_type")
		if type_layer < 0:
			continue
		var local_point := layer.to_local(world_point)
		var cell := layer.local_to_map(local_point)
		var tile := layer.get_cell_tile_data(cell)
		if not tile:
			continue
		var tile_type := str(tile.get_custom_data_by_layer_id(type_layer))
		if tile_type == "bridge_broken":
			return WaterSurface.DEEP
		elif tile_type.begins_with("bridge_"):
			var offset := (local_point - layer.map_to_local(cell)) / Vector2(layer.tile_set.tile_size)
			if _bridge_covers_point(tile_type, offset):
				return WaterSurface.DRY
		elif tile_type == "water":
			surface = WaterSurface.DEEP
		elif tile_type == "shore" and surface != WaterSurface.DEEP:
			var offset := (local_point - layer.map_to_local(cell)) / Vector2(layer.tile_set.tile_size)
			surface = _shore_surface_at(layer, cell, offset)
	return surface


func is_walkable_bridge_at(world_point: Vector2) -> bool:
	var layer := get_node_or_null("BridgeArt") as TileMapLayer
	if not layer or not layer.enabled or not layer.visible or not layer.tile_set:
		return false
	var cell := layer.local_to_map(layer.to_local(world_point))
	var tile := layer.get_cell_tile_data(cell)
	if not tile:
		return false
	var type_layer := layer.tile_set.get_custom_data_layer_by_name("tile_type")
	if type_layer < 0:
		return false
	var tile_type := str(tile.get_custom_data_by_layer_id(type_layer))
	if not tile_type.begins_with("bridge_"):
		return false
	var local_point := layer.to_local(world_point)
	var offset := (local_point - layer.map_to_local(cell)) / Vector2(layer.tile_set.tile_size)
	return _bridge_covers_point(tile_type, offset)


func _shore_surface_at(layer: TileMapLayer, cell: Vector2i, offset: Vector2) -> WaterSurface:
	var source := layer.tile_set.get_source(layer.get_cell_source_id(cell)) as TileSetAtlasSource
	if not source or not source.texture:
		return WaterSurface.SHORE
	var atlas_row := layer.get_cell_atlas_coords(cell).y
	var alternative := layer.get_cell_alternative_tile(cell)
	if alternative & TileSetAtlasSource.TRANSFORM_FLIP_H:
		offset.x = -offset.x
	if alternative & TileSetAtlasSource.TRANSFORM_FLIP_V:
		offset.y = -offset.y
	if alternative & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
		offset = Vector2(offset.y, offset.x)
	# River shores paint grass on the outer quarter of the tile. Leave a small wading strip.
	var left := offset.x <= -0.20
	var right := offset.x >= 0.20
	var top := offset.y <= -0.20
	var bottom := offset.y >= 0.20
	var walkable := true
	match source.texture.resource_path.get_file():
		"river_edges_animated_atlas.png":
			walkable = [top, bottom, left, right][atlas_row]
		"river_corners_animated_atlas.png":
			walkable = [left or bottom, right or bottom, left and bottom, right and bottom][atlas_row]
		"river_upper_corners_animated_atlas.png":
			walkable = (left if atlas_row == 0 else right) and top
		"water_animated_atlas.png":
			walkable = offset.y <= -0.12 or (atlas_row == 3 and left)
		"clay_shore_empty_animated.png", "clay_shore_one_animated.png", "clay_shore_two_animated.png":
			walkable = offset.y <= -0.12
	return WaterSurface.SHORE if walkable else WaterSurface.DEEP


func can_spawn_monster_at(world_point: Vector2, clearance: float = 0.0) -> bool:
	if not _is_dry_spawn_ground(world_point):
		return false
	if clearance > 0.0:
		for i in range(8):
			var sample := world_point + Vector2.RIGHT.rotated(TAU * float(i) / 8.0) * clearance
			if not _is_dry_spawn_ground(sample):
				return false
	return true


func _is_dry_spawn_ground(world_point: Vector2) -> bool:
	if water_surface_at(world_point) != WaterSurface.DRY:
		return false
	for layer_path in [^"BridgeArt", ^"WorldArt", ^"GroundArt"]:
		var layer := get_node_or_null(layer_path) as TileMapLayer
		if not layer or not layer.enabled or not layer.visible or not layer.tile_set:
			continue
		var tile := layer.get_cell_tile_data(layer.local_to_map(layer.to_local(world_point)))
		if not tile:
			continue
		if layer_path == ^"BridgeArt":
			return false
		var type_layer := layer.tile_set.get_custom_data_layer_by_name("tile_type")
		if type_layer >= 0 and str(tile.get_custom_data_by_layer_id(type_layer)).begins_with("bridge_"):
			return false
	return true


func _bridge_covers_point(tile_type: String, offset: Vector2) -> bool:
	# The deck is narrower than its tile. Stairs cover only the painted end.
	match tile_type:
		"bridge_vertical":
			return absf(offset.x) <= 0.24
		"bridge_top":
			return absf(offset.x) <= 0.24 and offset.y <= -0.08
		"bridge_bottom":
			return absf(offset.x) <= 0.24 and offset.y >= 0.13
		"bridge_horizontal":
			return absf(offset.y) <= 0.24
		"bridge_left":
			return absf(offset.y) <= 0.24 and offset.x <= -0.09
		"bridge_right":
			return absf(offset.y) <= 0.24 and offset.x >= 0.09
	return false


func is_path_tile(cell: Vector2i) -> bool:
	var ground := get_node_or_null("GroundArt") as TileMapLayer
	if not ground:
		return false
	if _is_path_on_layer(ground, cell):
		return true
	var center := ground.to_global(ground.map_to_local(cell))
	for layer_path in [^"WorldArt", ^"BridgeArt"]:
		var overlay := get_node_or_null(layer_path) as TileMapLayer
		if overlay and _is_path_on_layer(overlay, overlay.local_to_map(overlay.to_local(center))):
			return true
	return false


func _is_path_on_layer(layer: TileMapLayer, cell: Vector2i) -> bool:
	var source_id := layer.get_cell_source_id(cell)
	if source_id < 0 or not layer.tile_set:
		return false
	var tile_data := layer.get_cell_tile_data(cell)
	var type_layer := layer.tile_set.get_custom_data_layer_by_name("tile_type")
	if tile_data and type_layer >= 0:
		var tile_type := str(tile_data.get_custom_data_by_layer_id(type_layer)).to_lower()
		if not tile_type.is_empty():
			return tile_type == "path"
	var source := layer.tile_set.get_source(source_id) as TileSetAtlasSource
	if source and source.texture and source.texture.resource_path == FOREST_PATH_ATLAS:
		return true
	return source_id == path_tile_source_id and layer.get_cell_atlas_coords(cell) == path_tile_atlas_coords


func get_light_container() -> Node2D:
	var ground := get_node_or_null("GroundArt") as TileMapLayer
	if not ground:
		return null
	var container := ground.get_node_or_null("PlacedLights") as Node2D
	if not container:
		container = Node2D.new()
		container.name = "PlacedLights"
		container.y_sort_enabled = true
		ground.add_child(container)
	return container

func has_light_pair_for_path(cell: Vector2i) -> bool:
	return _lit_path_cells.has(cell)


func mark_path_lit(cell: Vector2i, markers: Array[LightPlacementMarker], permanent: bool) -> void:
	_lit_path_cells[cell] = permanent
	if permanent:
		return
	await get_tree().create_timer(normal_path_light_seconds, false).timeout
	_lit_path_cells.erase(cell)
	for marker in markers:
		if is_instance_valid(marker):
			marker.burn_out()


func get_path_light_exposure(world_point: Vector2) -> float:
	if _lit_path_cells.is_empty():
		return 0.0
	var ground := get_node_or_null("GroundArt") as TileMapLayer
	if not ground or not ground.tile_set:
		return 0.0
	var point := ground.to_local(world_point)
	var cell := ground.local_to_map(point)
	var tile_size := Vector2(ground.tile_set.tile_size)
	var radius := maxf(tile_size.x, tile_size.y) * path_light_repel_tiles
	var search := Vector2i((Vector2.ONE * radius / tile_size).ceil())
	var exposure := 0.0
	for y in range(cell.y - search.y, cell.y + search.y + 1):
		for x in range(cell.x - search.x, cell.x + search.x + 1):
			var nearby := Vector2i(x, y)
			if _lit_path_cells.has(nearby):
				var is_resin_light := bool(_lit_path_cells[nearby])
				var light_radius := radius * (resin_light_radius_multiplier if is_resin_light else 1.0)
				exposure = maxf(exposure, maxf(0.0, 1.0 - point.distance_to(ground.map_to_local(nearby)) / light_radius))
	return exposure


func get_pathway_centers(side: String) -> Array[float]:
	var centers: Array[float] = []
	var tile_indices: Array[int] = []
	var side_length := 0.0
	var global_origin := 0.0
	var path_offset_tiles := 0
	match side:
		"north":
			side_length = area_size.x
			global_origin = global_position.x
			path_offset_tiles = north_path_offset_tiles
			if path_north:
				centers.append(global_origin + _path_center_from_tile_offset(side_length, path_offset_tiles))
			tile_indices.append_array(north_path_tiles)
		"east":
			side_length = area_size.y
			global_origin = global_position.y
			path_offset_tiles = east_path_offset_tiles
			if path_east:
				centers.append(global_origin + _path_center_from_tile_offset(side_length, path_offset_tiles))
			tile_indices.append_array(east_path_tiles)
		"south":
			side_length = area_size.x
			global_origin = global_position.x
			path_offset_tiles = south_path_offset_tiles
			if path_south:
				centers.append(global_origin + _path_center_from_tile_offset(side_length, path_offset_tiles))
			tile_indices.append_array(south_path_tiles)
		"west":
			side_length = area_size.y
			global_origin = global_position.y
			path_offset_tiles = west_path_offset_tiles
			if path_west:
				centers.append(global_origin + _path_center_from_tile_offset(side_length, path_offset_tiles))
			tile_indices.append_array(west_path_tiles)
		_:
			return centers

	for tile_index in tile_indices:
		if tile_index < 0:
			continue
		var local_center := (float(tile_index) + 0.5) * grid_step
		if local_center >= side_length:
			continue
		var world_center := global_origin + local_center
		if not centers.has(world_center):
			centers.append(world_center)
	return centers

func get_default_pathway_center(side: String) -> float:
	var side_length := area_size.x if side == "north" or side == "south" else area_size.y
	var global_origin := global_position.x if side == "north" or side == "south" else global_position.y
	return global_origin + _path_center_from_tile_offset(side_length, 0)

func _path_center_from_tile_offset(side_length: float, offset_tiles: int) -> float:
	var half_width := minf(path_width * 0.5, side_length * 0.5)
	var max_tile_offset := maxi(0, floori(maxf(0.0, side_length * 0.5 - half_width) / grid_step))
	var safe_offset := clampi(offset_tiles, -max_tile_offset, max_tile_offset)
	return side_length * 0.5 + float(safe_offset) * grid_step

func _ready() -> void:
	set_notify_transform(true)
	if not Engine.is_editor_hint():
		if has_node(^"WallJoins"):
			for child in get_children():
				if child is TileMapLayer and not child.visible:
					child.collision_enabled = false
		_apply_floor_saturation()
		if resource_collection_enabled:
			_register_clay_deposits()

func _apply_floor_saturation() -> void:
	var ground := get_node_or_null("GroundArt") as TileMapLayer
	if not ground:
		return
	var floor_material := ShaderMaterial.new()
	floor_material.shader = FLOOR_SATURATION_SHADER
	floor_material.set_shader_parameter("saturation", floor_saturation)
	ground.material = floor_material

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint() and snap_to_neighbors and not _snapping:
		call_deferred("_snap_to_neighbor")

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var area_rect := Rect2(Vector2.ZERO, area_size)
	draw_rect(area_rect, Color("152231"))

	if show_grid:
		var index := 0
		var x := grid_step
		while x < area_size.x:
			var major := index % MAJOR_GRID_EVERY == MAJOR_GRID_EVERY - 1
			draw_line(Vector2(x, 0), Vector2(x, area_size.y), Color(0.35, 0.48, 0.60, 0.34 if major else 0.16), 2.0 if major else 1.0)
			x += grid_step
			index += 1
		index = 0
		var y := grid_step
		while y < area_size.y:
			var major := index % MAJOR_GRID_EVERY == MAJOR_GRID_EVERY - 1
			draw_line(Vector2(0, y), Vector2(area_size.x, y), Color(0.35, 0.48, 0.60, 0.34 if major else 0.16), 2.0 if major else 1.0)
			y += grid_step
			index += 1

	draw_rect(area_rect, Color("568699"), false, 5.0)
	var font := ThemeDB.fallback_font
	if font:
		draw_string(font, Vector2(36, 58), area_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color("d8e6ef"))
		draw_string(font, Vector2(36, area_size.y - 30), "AREA  %d × %d    •    GRID  %d" % [int(area_size.x), int(area_size.y), int(grid_step)], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("9bb0c7"))

func _redraw_layout() -> void:
	queue_redraw()
	var path_guides := get_node_or_null("PathGuides")
	if path_guides:
		path_guides.queue_redraw()
	layout_changed.emit()

func _snap_to_neighbor() -> void:
	if _snapping or not is_inside_tree() or not snap_to_neighbors:
		return
	var nearest_position := global_position
	var nearest_distance := snap_distance
	for node in get_parent().get_children():
		var neighbor := node as MapArea
		if not neighbor or neighbor == self:
			continue
		var neighbor_position := neighbor.global_position
		var centered_x := neighbor_position.x + (neighbor.area_size.x - area_size.x) * 0.5
		var centered_y := neighbor_position.y + (neighbor.area_size.y - area_size.y) * 0.5
		var candidates := [
			Vector2(neighbor_position.x + neighbor.area_size.x, centered_y),
			Vector2(neighbor_position.x - area_size.x, centered_y),
			Vector2(centered_x, neighbor_position.y + neighbor.area_size.y),
			Vector2(centered_x, neighbor_position.y - area_size.y),
		]
		for candidate in candidates:
			var distance := global_position.distance_to(candidate)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_position = candidate
	if nearest_position != global_position:
		_snapping = true
		global_position = nearest_position
		_snapping = false
