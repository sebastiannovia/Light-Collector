extends CanvasLayer

const MAP_PLAYER := preload("res://template_player.gd")
const WORLD_GLOW := preload("res://gameplay/world_glow.gd")
const FOG_SHADER := preload("res://gameplay/underground_fog.gdshader")
const SIGHT_RADIUS := 790.0
const ANGLE_SAMPLES := 768
const ANGLE_STEP := TAU / ANGLE_SAMPLES
const STONE_WALL_ATLASES := [
	"res://Tiles/Atlases/rock_wall_atlas.png",
	"res://Tiles/Atlases/catacomb_wall_grassy_atlas.png",
]

var player: MAP_PLAYER

var _area: MapArea
var _screen: ColorRect
var _material := ShaderMaterial.new()
var _light: PointLight2D
var _segments := PackedVector2Array()
var _directions := PackedVector2Array()
var _depth := PackedFloat32Array()
var _depth_texture: ImageTexture
var _origin := Vector2.INF
var _refresh_in := 0.0


func _ready() -> void:
	layer = 3
	_depth.resize(ANGLE_SAMPLES)
	_depth.fill(1.0)
	for index in ANGLE_SAMPLES:
		_directions.append(Vector2.from_angle((float(index) + 0.5) * ANGLE_STEP) * SIGHT_RADIUS)
	_depth_texture = ImageTexture.create_from_image(_depth_image())
	_material.shader = FOG_SHADER
	_material.set_shader_parameter("wall_depth", _depth_texture)
	_material.set_shader_parameter("sight_radius", SIGHT_RADIUS)

	_screen = ColorRect.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.material = _material
	add_child(_screen)
	_screen.hide()

	_light = WORLD_GLOW.make_light(SIGHT_RADIUS, Color("ffe5b6"), 0.78)
	_light.position = Vector2(0.0, 42.0)
	_light.hide()
	player.add_child(_light)


func _process(delta: float) -> void:
	var current := player.current_area
	_light.visible = current != null and current.underground
	if current == null or not current.fog_of_war_enabled:
		_screen.hide()
		_area = null
		return

	if current != _area:
		_area = current
		_build_walls()
		_origin = Vector2.INF
		_refresh_in = 0.0
	_screen.show()

	var world_origin := player.feet_collision.global_position
	_refresh_in -= delta
	if _refresh_in <= 0.0 and _origin.distance_squared_to(world_origin) > 4.0:
		_origin = world_origin
		_update_wall_depth()
		_refresh_in = 1.0 / 45.0

	var camera_transform := get_viewport().get_canvas_transform()
	var view_size := _screen.size.max(Vector2.ONE)
	_material.set_shader_parameter("origin_uv", (camera_transform * _origin) / view_size)
	_material.set_shader_parameter("world_span", view_size / camera_transform.get_scale().abs())


func _build_walls() -> void:
	_segments.clear()
	for child in _area.get_children():
		var tiles := child as TileMapLayer
		if not tiles or not tiles.enabled or not tiles.visible or not tiles.tile_set:
			continue
		for cell in tiles.get_used_cells():
			var data := tiles.get_cell_tile_data(cell)
			if not data:
				continue
			var has_shape := false
			if tiles.collision_enabled:
				for layer_index in tiles.tile_set.get_physics_layers_count():
					for polygon_index in data.get_collision_polygons_count(layer_index):
						var polygon := data.get_collision_polygon_points(layer_index, polygon_index)
						_add_wall_polygon(tiles, cell, polygon)
						has_shape = true
			if not has_shape and _uses_stone_wall_art(tiles, cell):
				var half_tile := Vector2(tiles.tile_set.tile_size) * 0.5
				_add_wall_polygon(tiles, cell, PackedVector2Array([
					-half_tile, Vector2(half_tile.x, -half_tile.y),
					half_tile, Vector2(-half_tile.x, half_tile.y),
				]))


func _uses_stone_wall_art(tiles: TileMapLayer, cell: Vector2i) -> bool:
	var atlas := tiles.tile_set.get_source(tiles.get_cell_source_id(cell)) as TileSetAtlasSource
	return atlas != null and atlas.texture != null and atlas.texture.resource_path in STONE_WALL_ATLASES


func _add_wall_polygon(tiles: TileMapLayer, cell: Vector2i, polygon: PackedVector2Array) -> void:
	var flags := tiles.get_cell_alternative_tile(cell)
	var center := tiles.map_to_local(cell)
	for index in polygon.size():
		var point := polygon[index]
		if flags & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
			point = Vector2(point.y, point.x)
		if flags & TileSetAtlasSource.TRANSFORM_FLIP_H:
			point.x = -point.x
		if flags & TileSetAtlasSource.TRANSFORM_FLIP_V:
			point.y = -point.y
		polygon[index] = tiles.to_global(center + point)
	# Let upward sight rays reach the back edge of a wall. Its front face
	# belongs to the visible room, while its sides and back still cast fog.
	var south_y := polygon[0].y
	for vertex in polygon:
		south_y = maxf(south_y, vertex.y)
	for index in polygon.size():
		var next := polygon[(index + 1) % polygon.size()]
		if _area.underground and is_equal_approx(polygon[index].y, south_y) and is_equal_approx(next.y, south_y):
			continue
		_segments.append(polygon[index])
		_segments.append(polygon[(index + 1) % polygon.size()])


func _update_wall_depth() -> void:
	_depth.fill(1.0)
	for index in range(0, _segments.size(), 2):
		var start := _segments[index] - _origin
		var end := _segments[index + 1] - _origin
		if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, start, end).length_squared() >= SIGHT_RADIUS * SIGHT_RADIUS:
			continue
		# Only sample the angles subtended by this edge, including edges that cross the angle wrap.
		var first_angle := start.angle()
		var second_angle := first_angle + wrapf(end.angle() - first_angle, -PI, PI)
		var first := ceili(minf(first_angle, second_angle) / ANGLE_STEP - 0.5)
		var last := floori(maxf(first_angle, second_angle) / ANGLE_STEP - 0.5)
		for sample in range(first, last + 1):
			var slot := posmod(sample, ANGLE_SAMPLES)
			var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, _directions[slot], start, end)
			if hit != null:
				_depth[slot] = minf(_depth[slot], (hit as Vector2).length() / SIGHT_RADIUS)
	_depth_texture.update(_depth_image())


func _depth_image() -> Image:
	return Image.create_from_data(ANGLE_SAMPLES, 1, false, Image.FORMAT_RF, _depth.to_byte_array())
