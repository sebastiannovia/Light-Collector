extends StaticBody2D

signal defeated

const ACTION_FX := preload("res://gameplay/world_action_fx.gd")

@export var eye_texture: Texture2D
@export var mouth_texture: Texture2D
@export var eye_color := Color("78e9e3")
@export var mouth_color := Color("ffa496")

var health := 0.0
var maximum_health := 1.0
var _tail_name := ""
var _color := Color.WHITE
var _flash: Tween

@onready var sprite: Sprite2D = $Sprite2D
@onready var hit_shape: CollisionShape2D = $CollisionShape2D


func set_active(active: bool) -> void:
	visible = active
	hit_shape.set_deferred("disabled", not active)


func set_swipe_angle(angle: float) -> void:
	sprite.rotation = angle


func summon(new_health: float, is_eye: bool) -> void:
	maximum_health = new_health
	health = new_health
	_tail_name = "EYE TAIL" if is_eye else "MOUTH TAIL"
	_color = eye_color if is_eye else mouth_color
	sprite.texture = eye_texture if is_eye else mouth_texture
	if _flash and _flash.is_running():
		_flash.kill()
	sprite.self_modulate = _color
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
	_flash.tween_property(sprite, "self_modulate", _color, 0.17)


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
	popup.position = global_position + Vector2(-36.0, -sprite.texture.get_height() * sprite.scale.y * 0.45)
	get_tree().current_scene.add_child(popup)
	var tween := popup.create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - 52.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, 0.62).set_delay(0.28)
	tween.chain().tween_callback(popup.queue_free)


func _draw() -> void:
	draw_string(ThemeDB.fallback_font, Vector2(-118, -269), _tail_name, HORIZONTAL_ALIGNMENT_CENTER, 236, 22, _color)
	var bar := Rect2(-118, -255, 236, 15)
	draw_rect(bar.grow(3.0), Color("170f25"))
	bar.size.x *= float(health) / float(maximum_health)
	draw_rect(bar, _color)
