@tool
extends StaticBody2D

signal defeated

const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const EYE_HIT_POINTS := [Vector2(153, -74), Vector2(185, -22), Vector2(189, 26), Vector2(168, 92), Vector2(116, 144), Vector2(29, 148), Vector2(2, 119), Vector2(22, 72), Vector2(86, 1)]
const MOUTH_HIT_POINTS := [Vector2(-175, -58), Vector2(-190, 17), Vector2(-174, 76), Vector2(-139, 122), Vector2(-75, 156), Vector2(-38, 158), Vector2(-39, 130), Vector2(-20, 96), Vector2(-80, 46), Vector2(-92, -6)]

@export var eye_texture: Texture2D
@export var mouth_texture: Texture2D
@export var is_eye_tail := true:
	set(value):
		is_eye_tail = value
		if is_node_ready():
			_apply_art()
@export var eye_color := Color("78e9e3")
@export var mouth_color := Color("ffa496")

var health := 0.0
var maximum_health := 1.0
var _tail_name := ""
var _color := Color.WHITE
var _flash: Tween

@onready var sprite: Sprite2D = $Sprite2D
@onready var hit_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	_apply_art()


func _apply_art() -> void:
	sprite.texture = eye_texture if is_eye_tail else mouth_texture
	# Both PNGs are drawn with their broad ends facing the opposite side.
	sprite.flip_h = true
	var silhouette := ConvexPolygonShape2D.new()
	silhouette.set_point_cloud(PackedVector2Array(EYE_HIT_POINTS if is_eye_tail else MOUTH_HIT_POINTS))
	hit_shape.shape = silhouette


func set_active(active: bool) -> void:
	visible = active
	hit_shape.set_deferred("disabled", not active)


func set_swipe_angle(angle: float) -> void:
	sprite.rotation = angle
	hit_shape.rotation = angle


func summon(new_health: float) -> void:
	maximum_health = new_health
	health = new_health
	_tail_name = "EYE TAIL" if is_eye_tail else "MOUTH TAIL"
	_color = eye_color if is_eye_tail else mouth_color
	if _flash and _flash.is_running():
		_flash.kill()
	sprite.self_modulate = Color.WHITE
	set_active(true)
	queue_redraw()


func take_damage(amount: float, attacker_position: Vector2) -> void:
	if not is_visible_in_tree() or health <= 0 or amount <= 0:
		return
	health = maxf(0.0, health - amount)
	_show_damage_feedback(amount)
	var impact_side := (attacker_position - global_position).normalized()
	var impact := sprite.global_position + impact_side * 50.0
	var fx_parent := get_parent() as Node2D
	if fx_parent:
		ACTION_FX.burst(fx_parent, impact, ACTION_FX.Kind.HIT, 350, impact_side + Vector2.UP * 0.5)
	queue_redraw()
	if is_zero_approx(health):
		set_active(false)
		defeated.emit()
		return
	if _flash and _flash.is_running():
		_flash.kill()
	sprite.self_modulate = Color(1.7, 1.7, 1.7)
	_flash = create_tween()
	_flash.tween_property(sprite, "self_modulate", Color.WHITE, 0.17)


func _show_damage_feedback(amount: float) -> void:
	var popup := Label.new()
	popup.name = "DamageNumber"
	popup.text = String.num(amount, 2)
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.add_theme_font_size_override("font_size", 30)
	popup.add_theme_color_override("font_color", Color("fff0bd"))
	popup.add_theme_color_override("font_outline_color", Color("26182c"))
	popup.add_theme_constant_override("outline_size", 6)
	popup.z_as_relative = false
	popup.z_index = 350
	popup.position = global_position + Vector2(-36.0, -180.0)
	get_tree().current_scene.add_child(popup)
	var tween := popup.create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - 52.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, 0.62).set_delay(0.28)
	tween.chain().tween_callback(popup.queue_free)


func _draw() -> void:
	if Engine.is_editor_hint():
		return
	draw_string(ThemeDB.fallback_font, Vector2(-118, -195), _tail_name, HORIZONTAL_ALIGNMENT_CENTER, 236, 22, _color)
	var bar := Rect2(-118, -181, 236, 15)
	draw_rect(bar.grow(3.0), Color("170f25"))
	bar.size.x *= float(health) / float(maximum_health)
	draw_rect(bar, _color)
