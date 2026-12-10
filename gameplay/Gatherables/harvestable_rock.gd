@tool
extends Node2D
class_name HarvestableRock

const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const DEFAULT_ROCK_TEXTURE := preload("res://Assets/Rocks/rock_01.png")

signal hit(hit_count: int, hits_required: int)
signal mined(item_id: StringName, quantity: int)

@export_range(1, 20, 1) var hits_required := 4
@export_range(1, 999, 1) var stone_quantity := 3
@export_range(32.0, 256.0, 1.0) var interaction_range := 176.0
@export var prompt_text := "[E] Mine Rock"
@export var yield_item_id: StringName = &"stone"
@export_group("Rock Appearance")
@export var rock_texture: Texture2D = DEFAULT_ROCK_TEXTURE:
	set(value):
		rock_texture = value
		if is_node_ready():
			_update_rock_art()
@export var deposit_tint := Color.WHITE:
	set(value):
		deposit_tint = value
		if is_node_ready():
			_apply_deposit_tint()

var hit_count := 0
var art_height := 0.0
var shore_landward_direction := Vector2.ZERO
var _nearby_player := false
var prompt_visible := true:
	set(value):
		prompt_visible = value
		queue_redraw()

var _depleted := false
var _remaining_yield := 0
var _rock_art: Sprite2D

func _ready() -> void:
	_update_rock_art()
	_apply_deposit_tint()
	if Engine.is_editor_hint():
		queue_redraw()
		return
	add_to_group("e_interactables")
	hits_required = maxi(1, hits_required)
	stone_quantity = maxi(1, stone_quantity)
	_remaining_yield = stone_quantity
	queue_redraw()

func _update_rock_art() -> void:
	# Keep existing deposits compatible with their scene art.
	if not rock_texture and not _rock_art:
		return
	if not _rock_art:
		_rock_art = Sprite2D.new()
		add_child(_rock_art)
	for child in get_children():
		if child is Polygon2D or child is Line2D:
			child.visible = not rock_texture
	_rock_art.texture = rock_texture
	_rock_art.modulate = deposit_tint
	var opaque := HarvestableTree.get_used_texture_rect(rock_texture) if rock_texture else Rect2()
	_rock_art.offset = rock_texture.get_size() * 0.5 - opaque.get_center() if rock_texture else Vector2.ZERO
	art_height = opaque.size.y
	queue_redraw()

func _apply_deposit_tint() -> void:
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).modulate = deposit_tint


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree():
		return
	var was_nearby := _nearby_player
	_nearby_player = false
	if not _depleted:
		for node in get_tree().get_nodes_in_group("map_player"):
			if node is Node2D and interaction_distance(node) <= interaction_range and (not node.has_method("can_collect_resources") or node.call("can_collect_resources")):
				_nearby_player = true
				break
	if was_nearby != _nearby_player:
		queue_redraw()

func is_player_nearby() -> bool:
	return _nearby_player and not _depleted and is_visible_in_tree()

func interaction_distance(player: Node2D) -> float:
	var origin := player.global_position
	if not shore_landward_direction.is_zero_approx() and player.has_method("get_gathering_feet_position"):
		origin = player.call("get_gathering_feet_position")
		if (origin - global_position).dot(shore_landward_direction) <= 0.0:
			return INF
	return origin.distance_to(global_position)

func interact(player: Node) -> bool:
	var actor := player as Node2D
	if _depleted or not is_visible_in_tree() or not actor or interaction_distance(actor) > interaction_range:
		return false
	if player.has_method("can_collect_resources") and not player.call("can_collect_resources"):
		return false
	hit_count += 1
	hit.emit(hit_count, hits_required)
	var fx_parent := get_parent() as Node2D
	if fx_parent:
		var impact_side := signf(actor.global_position.x - global_position.x)
		var impact := global_position + Vector2(impact_side * 22.0, -minf(24.0, art_height * 0.12))
		var depth := actor.z_index + 2
		ACTION_FX.burst(fx_parent, impact, ACTION_FX.Kind.STONE, depth, Vector2(impact_side * 0.7, -1.0), Color("bd774d") if yield_item_id == &"clay" else Color.TRANSPARENT)
	var inventory := _player_inventory(player)
	if hit_count < hits_required:
		if inventory:
			var action := "Clay dug" if yield_item_id == &"clay" else "Rock hit"
			inventory.set_feedback("%s %d / %d" % [action, hit_count, hits_required])
		queue_redraw()
		return true

	if not inventory:
		hit_count = hits_required - 1
		queue_redraw()
		return false
	var definition := inventory.get_item_definition(yield_item_id)
	var material_name := definition.display_name if definition else String(yield_item_id)
	var collected := inventory.add_item(yield_item_id, _remaining_yield)
	if collected <= 0:
		hit_count = hits_required - 1
		inventory.set_feedback("Make room to collect %s." % material_name)
		queue_redraw()
		return false
	_remaining_yield -= collected
	mined.emit(yield_item_id, collected)
	if _remaining_yield > 0:
		hit_count = 0
		inventory.set_feedback("Collected %d %s. %d remain." % [collected, material_name, _remaining_yield])
		queue_redraw()
		return true

	_depleted = true
	inventory.set_feedback("Collected %d %s" % [collected, material_name])
	queue_redraw()
	if not shore_landward_direction.is_zero_approx():
		# The shore tile owns its successive clay states and refill.
		queue_free()
	else:
		_regrow_rock()
	return true

func _regrow_rock() -> void:
	hide()
	remove_from_group("e_interactables")
	await get_tree().create_timer(120.0, false).timeout
	_remaining_yield = stone_quantity
	hit_count = 0
	_nearby_player = false
	_depleted = false
	add_to_group("e_interactables")
	show()
	queue_redraw()

func _player_inventory(player: Node) -> PlayerInventory:
	if player is PlayerInventory:
		return player as PlayerInventory
	return player.get_node_or_null("PlayerInventory") as PlayerInventory

func _draw() -> void:
	if not prompt_visible or (not Engine.is_editor_hint() and not is_player_nearby()):
		return
	var prompt_y := -art_height * 0.5 - 12.0 if art_height > 0.0 else -49.0
