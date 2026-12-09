extends Node2D
class_name LightPlacementMarker

const WORLD_GLOW := preload("res://gameplay/world_glow.gd")
const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const PATH_CRYSTAL := preload("res://Assets/Lights/light_path.png")
const RESIN_CRYSTAL := preload("res://Assets/Lights/light_path_resin.png")
const CRYSTAL_HEIGHT := 94.0

@export var glow_color := Color("ffd166")
@export_range(64.0, 640.0, 1.0) var glow_radius := 310.0
@export_range(0.0, 1.0, 0.01) var glow_strength := 0.34
@export var use_resin := false

var play_placement_fx := false
var _crystal: Sprite2D
var _halo: Sprite2D
var _is_burning_out := false
static var _halo_material: CanvasItemMaterial


func _ready() -> void:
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
	if not _halo_material:
		_halo_material = CanvasItemMaterial.new()
		_halo_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_halo_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo = Sprite2D.new()
	_halo.name = "GroundGlow"
	_halo.texture = WORLD_GLOW.get_radial_texture()
	_halo.scale = Vector2.ONE * (glow_radius * 2.0 / _halo.texture.get_width())
	_halo.material = _halo_material
	_halo.modulate = Color(tint, glow_strength)
	_halo.z_as_relative = false
	_halo.z_index = 1
	add_child(_halo)
	if play_placement_fx:
		ACTION_FX.burst(self, sprite.global_position, ACTION_FX.Kind.LIGHT, z_index + 1, Vector2.UP, tint)


func burn_out() -> void:
	if _is_burning_out:
		return
	_is_burning_out = true
	var fade := create_tween().set_parallel(true)
	fade.tween_property(_crystal, "modulate:a", 0.0, 0.45)
	fade.tween_property(_halo, "modulate:a", 0.0, 0.45)
	fade.chain().tween_callback(queue_free)
