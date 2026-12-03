extends Node2D
class_name LightPlacementMarker

const WORLD_GLOW := preload("res://gameplay/world_glow.gd")
const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const PATH_CRYSTAL := preload("res://Assets/Lights/light_path.png")
const RESIN_CRYSTAL := preload("res://Assets/Lights/light_path_resin.png")
const CRYSTAL_HEIGHT := 94.0

@export var glow_color := Color("ffd166")
@export_range(64.0, 640.0, 1.0) var glow_radius := 310.0
@export var use_resin := false

var play_placement_fx := false
var _light: PointLight2D
var _cycle: DayNightCycle
var _crystal: Sprite2D
var _is_burning_out := false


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
	_light = WORLD_GLOW.make_light(glow_radius, tint, 0.85)
	_light.position.y = -CRYSTAL_HEIGHT * 0.34
	add_child(_light)
	_cycle = get_tree().get_first_node_in_group("day_night_cycle") as DayNightCycle
	if _cycle:
		_cycle.clock_changed.connect(_update_light)
		_update_light(_cycle.hour, _cycle.is_night, _cycle.day_number, _cycle.permanent_night)
	if play_placement_fx:
		ACTION_FX.burst(self, sprite.global_position, ACTION_FX.Kind.LIGHT, z_index + 1, Vector2.UP, tint)


func _update_light(_hour: float, _is_night: bool, _day_number: int, _permanent_night: bool) -> void:
	if not _is_burning_out:
		_light.energy = lerpf(0.85, 0.16, smoothstep(0.4, 0.9, _cycle.color.get_luminance()))


func burn_out() -> void:
	_is_burning_out = true
	var fade := create_tween().set_parallel(true)
	fade.tween_property(_light, "energy", 0.0, 0.45)
	fade.tween_property(_crystal, "modulate:a", 0.0, 0.45)
	fade.chain().tween_callback(queue_free)
