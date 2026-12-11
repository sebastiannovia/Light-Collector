extends Node2D
class_name ConstructionSite

const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const MAP_PAPER := preload("res://UI/map_paper.gd")
const OCCLUSION_SHADER := preload("res://gameplay/Gatherables/tree_occlusion.gdshader")

signal interacted
signal resources_deposited(item_id: StringName, quantity: int, stage_index: int)
signal stage_completed(stage_index: int, stage_name: String)
signal construction_completed
signal progress_changed(stage_index: int)

@export var grants_player_levels := false
@export var construction_config: ConstructionConfig
@export_file("*.tres") var construction_config_path := ""
@export var deposit_offset := Vector2(176, 32)
@export_node_path("Node2D") var deposit_anchor_path: NodePath
@export_range(32.0, 512.0, 1.0) var interaction_range := 220.0
@export var site_label := "Construction"
@export var prompt_text := "[E] Deposit Resources"

var current_stage_index := 0
var presentation_suppressed := false
var _deposited: Array[Dictionary] = []
var _nearby_player := false
var _last_feedback := ""
var _visual_instance: Node2D
var _occlusion_material: ShaderMaterial
var _map_player: Node2D
var _stage_art_base_z := 0
@onready var _deposit_anchor := get_node_or_null(deposit_anchor_path) as Node2D
@onready var _stage_art: Sprite2D = get_node_or_null("StageArt") as Sprite2D

func _ready() -> void:
	add_to_group("construction_sites")
	if not construction_config and not construction_config_path.is_empty():
		construction_config = load(construction_config_path) as ConstructionConfig
	if construction_config:
		if construction_config.ground_footprint.has_area():
			add_to_group("construction_obstacles")
			process_priority = 1 # Use the player's final position and animation frame.
		_initialize_progress()
	queue_redraw()

func set_presentation_suppressed(suppressed: bool) -> void:
	presentation_suppressed = suppressed
	queue_redraw()


func _process(_delta: float) -> void:
	var was_nearby := _nearby_player
	_nearby_player = false
	var deposit_position := get_deposit_position()
	for node in get_tree().get_nodes_in_group("map_player"):
		if node is Node2D and (node as Node2D).global_position.distance_to(deposit_position) <= interaction_range:
			_nearby_player = true
			_map_player = node as Node2D
			break
	if was_nearby != _nearby_player:
		queue_redraw()
	if is_in_group("construction_obstacles"):
		_update_stage_occlusion()

func blocks_player_motion(from_feet: Vector2, to_feet: Vector2, feet_half_size: Vector2) -> bool:
	if not is_visible_in_tree() or from_feet.is_equal_approx(to_feet):
		return false
	var bounds := global_transform * construction_config.ground_footprint
	bounds = Rect2(bounds.position - feet_half_size, bounds.size + feet_half_size * 2.0)
	if bounds.has_point(from_feet):
		# Allow the player to leave if spawned inside the footprint.
		return bounds.has_point(to_feet) and _edge_distance(bounds, to_feet) >= _edge_distance(bounds, from_feet)
	if bounds.has_point(to_feet):
		return true
	var corners := [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)]
	for i in corners.size():
		if Geometry2D.segment_intersects_segment(from_feet, to_feet, corners[i], corners[(i + 1) % corners.size()]) != null:
			return true
	return false

func _edge_distance(bounds: Rect2, point: Vector2) -> float:
	var from_top_left := point - bounds.position
	var from_bottom_right := bounds.end - point
	return minf(minf(from_top_left.x, from_top_left.y), minf(from_bottom_right.x, from_bottom_right.y))

func _update_stage_occlusion() -> void:
	if not _stage_art or not _stage_art.texture:
		return
	if not is_instance_valid(_map_player):
		_map_player = get_tree().get_first_node_in_group("map_player") as Node2D
	var player_sprite := _map_player.get_node_or_null("PlayerSprite") as Sprite2D if _map_player else null
	var behind := false
	_stage_art.z_index = _stage_art_base_z
	if is_visible_in_tree() and player_sprite and player_sprite.texture:
		var art_rect := _stage_art.global_transform * _stage_art.get_rect()
		var player_rect := player_sprite.global_transform * player_sprite.get_rect()
		if art_rect.intersects(player_rect):
			var player_depth := float(_map_player.call("get_depth_sort_y")) if _map_player.has_method("get_depth_sort_y") else _map_player.global_position.y
			behind = player_depth < global_position.y
			if not _stage_art.z_as_relative:
				var player_art_z := player_sprite.z_index
				if player_sprite.z_as_relative:
					player_art_z += _map_player.z_index
				if behind:
					_stage_art.z_index = maxi(_stage_art_base_z, player_art_z + 1)
				else:
					_stage_art.z_index = mini(_stage_art_base_z, player_art_z - 1)
	if not behind:
		if _occlusion_material and _stage_art.material == _occlusion_material:
			_stage_art.material = null
		return
	if not _occlusion_material:
		_occlusion_material = ShaderMaterial.new()
		_occlusion_material.shader = OCCLUSION_SHADER
		_occlusion_material.set_shader_parameter("occluded_opacity", construction_config.occluded_opacity_percent / 100.0)
	var sprite_rect := player_sprite.get_rect()
	var to_sprite := player_sprite.global_transform.affine_inverse()
	var origin := to_sprite.origin - sprite_rect.position
	_occlusion_material.set_shader_parameter("player_uv_x", Vector3(to_sprite.x.x, to_sprite.y.x, origin.x) / sprite_rect.size.x)
	_occlusion_material.set_shader_parameter("player_uv_y", Vector3(to_sprite.x.y, to_sprite.y.y, origin.y) / sprite_rect.size.y)
	_occlusion_material.set_shader_parameter("player_texture", player_sprite.texture)
	_occlusion_material.set_shader_parameter("player_flip_h", player_sprite.flip_h)
	_occlusion_material.set_shader_parameter("player_flip_v", player_sprite.flip_v)
	_stage_art.material = _occlusion_material

func is_player_nearby() -> bool:
	return is_visible_in_tree() and _nearby_player

func get_deposit_position() -> Vector2:
	if is_instance_valid(_deposit_anchor):
		return _deposit_anchor.global_position
	return to_global(deposit_offset)

func interact(player: Node) -> bool:
	if not is_player_nearby():
		return false
	interacted.emit()
	if is_complete():
		return true
	var inventory := _find_inventory(player)
	if not inventory:
		_last_feedback = "No inventory available"
		queue_redraw()
		return false
	var stage := _current_stage()
	if not stage:
		return false
	var any_deposited := false
	for requirement_index in stage.requirements.size():
		var requirement := stage.requirements[requirement_index]
		if not requirement or requirement.quantity <= 0:
			continue
		var remaining := requirement.quantity - int(_deposited[requirement_index].quantity)
		var moved := mini(remaining, inventory.get_item_quantity(requirement.item_id))
		if moved <= 0:
			continue
		if inventory.remove_item(requirement.item_id, moved):
			_deposited[requirement_index].quantity += moved
			resources_deposited.emit(requirement.item_id, moved, current_stage_index)
			any_deposited = true
	if any_deposited:
		_last_feedback = "Resources deposited"
		queue_redraw()
		if _stage_is_fulfilled(stage):
			var finished_index := current_stage_index
			stage_completed.emit(finished_index, stage.stage_name)
			GameAudio.play_sfx(&"building", -5.0)
			current_stage_index += 1
			_initialize_progress()
			progress_changed.emit(current_stage_index)
			ACTION_FX.burst(self, global_position + Vector2.UP * 14.0, ACTION_FX.Kind.BUILD, z_index + 1)
			if is_complete():
				construction_completed.emit()
		else:
			ACTION_FX.burst(self, get_deposit_position(), ACTION_FX.Kind.BUILD, z_index + 1)
	else:
		_last_feedback = "No required resources in inventory"
	queue_redraw()
	return any_deposited

func is_complete() -> bool:
	return construction_config != null and current_stage_index >= construction_config.stages.size()

func get_stage_index() -> int:
	return current_stage_index

func get_stage_count() -> int:
	return construction_config.stages.size() if construction_config else 0

func get_deposited(item_id: StringName) -> int:
	var stage := _current_stage()
	if not stage:
		return 0
	for index in stage.requirements.size():
		if stage.requirements[index] and stage.requirements[index].item_id == item_id:
			return int(_deposited[index].quantity)
	return 0

func _initialize_progress() -> void:
	_deposited.clear()
	var stage := _current_stage()
	if stage:
		for _requirement in stage.requirements:
			_deposited.append({"quantity": 0})
	_refresh_stage_visual()
	queue_redraw()

func _current_stage() -> ConstructionStage:
	if not construction_config or is_complete():
		return null
	return construction_config.stages[current_stage_index]

func _stage_is_fulfilled(stage: ConstructionStage) -> bool:
	for index in stage.requirements.size():
		var requirement := stage.requirements[index]
		if requirement and int(_deposited[index].quantity) < requirement.quantity:
			return false
	return true

func _find_inventory(player: Node) -> PlayerInventory:
	if player is PlayerInventory:
		return player as PlayerInventory
	var child := player.get_node_or_null("PlayerInventory") as PlayerInventory
	if child:
		return child
	var inventories := get_tree().get_nodes_in_group("player_inventory")
	return inventories[0] as PlayerInventory if not inventories.is_empty() else null

func _refresh_stage_visual() -> void:
	if is_instance_valid(_visual_instance):
		_visual_instance.queue_free()
		_visual_instance = null
	var stage := _current_stage()
	var texture: Texture2D
	if stage and not stage.visual_scene:
		texture = stage.visual_texture
	elif is_complete():
		texture = construction_config.completed_texture
	if texture and not _stage_art:
		_stage_art = Sprite2D.new()
		_stage_art.name = "StageArt"
		add_child(_stage_art)
	if _stage_art:
		_stage_art.texture = texture
		_stage_art.visible = texture != null
		if texture:
			_stage_art.scale = Vector2.ONE * construction_config.visual_scale
			_stage_art.offset = Vector2(0, -texture.get_height() * 0.5)
			var area := get_parent() as MapArea
			if area:
				_stage_art.z_as_relative = false
				_stage_art.z_index = clampi(roundi(area.to_local(global_position).y / 8.0), 1, 256)
			_stage_art_base_z = _stage_art.z_index
	if stage and stage.visual_scene:
		_visual_instance = stage.visual_scene.instantiate() as Node2D
		if _visual_instance:
			add_child(_visual_instance)
			_visual_instance.position = Vector2.ZERO

func _draw() -> void:
	if presentation_suppressed:
		return
	var stage := _current_stage()
	var color := stage.visual_color if stage else Color("5b715e")
	if not is_instance_valid(_visual_instance) and (not _stage_art or not _stage_art.texture):
		draw_rect(Rect2(-54, -22, 108, 130), Color("18232c"), true)
		draw_rect(Rect2(-48, -16, 96, 118), color, false, 7.0)
		draw_line(Vector2(-44, 94), Vector2(44, -10), color.lightened(0.2), 6.0)
		draw_line(Vector2(44, 94), Vector2(-44, -10), color.darkened(0.2), 6.0)
		draw_rect(Rect2(-12, 72, 24, 30), Color("152231"), true)
	var has_anchor := is_instance_valid(_deposit_anchor)
	var deposit_position := to_local(get_deposit_position())
	if not has_anchor:
		draw_circle(deposit_position, 28, Color("152231dd"))
		draw_arc(deposit_position, 28, 0, TAU, 32, Color("d69a55"), 3.0)
	var requirement_count := stage.requirements.size() if stage else 0
	var footer_lines := 2 if _nearby_player and not is_complete() else 1 if not _last_feedback.is_empty() else 0
	if _nearby_player and is_complete() and site_label == "Main Base":
		var player_inventory := _find_inventory(_map_player)
		if player_inventory and player_inventory.has_item(&"friends_light"):
			footer_lines = 2
	var bubble_height := 42.0 + requirement_count * 21.0 + footer_lines * 19.0
	var label_gap := 110.0 / maxf(absf(global_scale.y), 0.01) if has_anchor else 40.0
	var bubble := Rect2(deposit_position + Vector2(-166, -bubble_height - label_gap), Vector2(332, bubble_height))
	MAP_PAPER.draw_panel(self, bubble)
	var title := "Construction complete" if is_complete() else "%s  •  %s" % [site_label, stage.stage_name if stage else "No stages"]
	draw_string(ThemeDB.fallback_font, bubble.position + Vector2(18, 27), title, HORIZONTAL_ALIGNMENT_LEFT, 296, MAP_PAPER.BODY_SIZE, MAP_PAPER.INK_COLOR)
	if stage:
		for index in stage.requirements.size():
			var requirement := stage.requirements[index]
			if not requirement:
				continue
			var database_nodes := get_tree().get_nodes_in_group("item_database")
			var definition := (database_nodes[0] as ItemDatabase).get_definition(requirement.item_id) if not database_nodes.is_empty() else null
			var item_display_name := "Large light source" if site_label == "Main Base" and requirement.item_id == &"friends_light" else definition.display_name if definition else String(requirement.item_id)
			var deposited := int(_deposited[index].quantity)
			var line := "%s  %d / %d" % [item_display_name, deposited, requirement.quantity]
			draw_string(ThemeDB.fallback_font, bubble.position + Vector2(18, 51 + index * 21), line, HORIZONTAL_ALIGNMENT_LEFT, 296, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)
	if not _last_feedback.is_empty():
		draw_string(ThemeDB.fallback_font, bubble.position + Vector2(18, bubble.size.y - (27.0 if _nearby_player and not is_complete() else 10.0)), _last_feedback, HORIZONTAL_ALIGNMENT_LEFT, 296, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)
	if _nearby_player and not is_complete():
		draw_string(ThemeDB.fallback_font, bubble.position + Vector2(18, bubble.size.y - 8.0), prompt_text, HORIZONTAL_ALIGNMENT_LEFT, 296, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)
	elif _nearby_player and is_complete() and site_label == "Main Base":
		var player_inventory := _find_inventory(_map_player)
		if player_inventory and player_inventory.has_item(&"friends_light"):
			draw_string(ThemeDB.fallback_font, bubble.position + Vector2(18, bubble.size.y - 8.0), "Put the light at the top of your tower.", HORIZONTAL_ALIGNMENT_LEFT, 296, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)
