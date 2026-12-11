extends Node2D

const WORLD_GLOW := preload("res://gameplay/world_glow.gd")
const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const MONSTER_CRYSTAL := preload("res://Assets/Lights/monster_drop.png")
const BOSS_CRYSTAL := preload("res://Assets/Lights/Boss_light.png")

var light_amount := 2
var glow_color := Color("ff9c43")
var collection_radius := 82.0
var boss_core := false
var _light: PointLight2D
var _sprite: Sprite2D
var _elapsed := 0.0


func _ready() -> void:
	add_to_group("monster_light_cores")
	_sprite = Sprite2D.new()
	_sprite.name = "Crystal"
	_sprite.texture = BOSS_CRYSTAL if boss_core else MONSTER_CRYSTAL
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var display_size := 300.0 if boss_core else 77.0
	_sprite.scale = Vector2.ONE * (display_size / _sprite.texture.get_height())
	_sprite.position.y = _float_offset()
	var core_material := CanvasItemMaterial.new()
	core_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_sprite.material = core_material
	add_child(_sprite)
	_light = WORLD_GLOW.make_light(180.0 if boss_core else 120.0, glow_color, 0.56)
	_light.position.y = _sprite.position.y
	add_child(_light)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_elapsed += delta
	_sprite.position.y = _float_offset()
	_light.position.y = _sprite.position.y
	_light.energy = 0.49 + 0.09 * sin(_elapsed * 4.0)
	var player := get_tree().get_first_node_in_group("map_player") as Node2D
	if not player or not player.has_method("add_light"):
		return
	if global_position.distance_squared_to(player.global_position) > collection_radius * collection_radius:
		return
	if boss_core:
		var inventory := player.get_node_or_null("PlayerInventory") as PlayerInventory
		if inventory:
			inventory.award_quest_item(&"friends_light")
	player.call("add_light", light_amount)
	var parent := get_parent() as Node2D
	if parent:
		ACTION_FX.burst(parent, _sprite.global_position, ACTION_FX.Kind.LIGHT, z_index + 1, Vector2.UP, glow_color)
	queue_free()


func _float_offset() -> float:
	var height := 32.0 if boss_core else 20.0
	return -height + sin(_elapsed * 3.0) * 5.0
