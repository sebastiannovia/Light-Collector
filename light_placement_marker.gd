extends Node2D
class_name LightPlacementMarker

const WORLD_GLOW := preload("res://gameplay/world_glow.gd")
const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const MAP_PAPER := preload("res://UI/map_paper.gd")
const PATH_CRYSTAL := preload("res://Assets/Lights/light_path.png")
const RESIN_CRYSTAL := preload("res://Assets/Lights/light_path_resin.png")
const CRYSTAL_HEIGHT := 94.0

@export var glow_color := Color("ffd166")
@export_range(64.0, 640.0, 1.0) var glow_radius := 220.0
@export_range(0.0, 1.0, 0.01) var glow_strength := 0.16
@export var use_resin := false
@export var tutorial_interactable := false
@export_range(48.0, 256.0, 1.0) var interaction_range := 160.0

var play_placement_fx := false
var _crystal: Sprite2D
var _halo: Sprite2D
var _is_burning_out := false
var _nearby_player := false
static var _halo_material: CanvasItemMaterial


func _ready() -> void:
	if tutorial_interactable and not Engine.is_editor_hint():
		add_to_group("e_interactables")
	_update_depth_order()
	var tint := Color("ff9c43") if use_resin else glow_color
	var sprite := Sprite2D.new()
	sprite.name = "Crystal"
	sprite.texture = RESIN_CRYSTAL if use_resin else PATH_CRYSTAL
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * (CRYSTAL_HEIGHT / sprite.texture.get_height())
	sprite.position.y = -CRYSTAL_HEIGHT * 0.42
	add_child(sprite)
	_crystal = sprite

	var crystal_material := CanvasItemMaterial.new()
	crystal_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	sprite.material = crystal_material
	# A constant glow sprite avoids reassigning the engine's light slots as the player moves.
	if true:
		_halo_material = CanvasItemMaterial.new()
		_halo_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_halo_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo = Sprite2D.new()
	_halo.name = "GroundGlow"
	_halo.texture = WORLD_GLOW.get_radial_texture()
	_halo.scale = Vector2.ONE * (glow_radius * 2.0 / _halo.texture.get_width())
	_halo.material = _halo_material
	_halo.modulate = Color(tint, glow_strength)
	_halo.z_as_relative = true
	_halo.z_index = -1
	add_child(_halo)
	if play_placement_fx:
		ACTION_FX.burst(self, sprite.global_position, ACTION_FX.Kind.LIGHT, z_index + 1, Vector2.UP, tint)


func _update_depth_order() -> void:
	var area_node: Node = get_parent()
	while area_node and not area_node is MapArea:
		area_node = area_node.get_parent()
	var sort_y := global_position.y
	if area_node is MapArea:
		sort_y -= (area_node as MapArea).global_position.y
	z_index = clampi(roundi(sort_y / 8.0), 1, 256)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_update_depth_order()
	if not tutorial_interactable:
		return
	var was_nearby := _nearby_player
	_nearby_player = false
	for player in get_tree().get_nodes_in_group("map_player"):
		if not player is Node2D or not player.is_visible_in_tree():
			continue
		if player.has_method("has_seen_game_tip") and player.call("has_seen_game_tip", "normal_path_light"):
			continue
		var feet: Vector2 = player.call("get_gathering_feet_position") if player.has_method("get_gathering_feet_position") else player.global_position
		if feet.distance_to(global_position) <= interaction_range:
			_nearby_player = true
			break
	if was_nearby != _nearby_player:
		queue_redraw()


func is_player_nearby() -> bool:
	return tutorial_interactable and _nearby_player and is_visible_in_tree()


func interact(player: Node) -> bool:
	if not is_player_nearby() or not player.has_method("show_game_tip_once"):
		return false
	player.call(
		"show_game_tip_once",
		"normal_path_light",
		"Light Keeps Monsters Away",
		"A light crystal has been stuck into the ground here. Its light will keep away monsters.\n\nTIP\nCollect light crystals by slaying monsters. You can light up paths by pressing F if you have enough light crystals."
	)
	return true


func _draw() -> void:
	if not is_player_nearby():
		return
	var label := "[E] Learn About Light"
	var font := ThemeDB.fallback_font
	var text_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, MAP_PAPER.SUPPORT_SIZE).x
	var bubble := Rect2(Vector2(-text_width * 0.5 - 8.0, -CRYSTAL_HEIGHT - 34.0), Vector2(text_width + 16.0, 25.0))
	MAP_PAPER.draw_panel(self, bubble)
	draw_string(font, Vector2(bubble.position.x + 8.0, bubble.position.y + 17.0), label, HORIZONTAL_ALIGNMENT_LEFT, text_width, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)


func burn_out() -> void:
	if _is_burning_out:
		return
	_is_burning_out = true
	var fade := create_tween().set_parallel(true)
	fade.tween_property(_crystal, "modulate:a", 0.0, 0.45)
	fade.tween_property(_halo, "modulate:a", 0.0, 0.45)
	fade.chain().tween_callback(queue_free)
