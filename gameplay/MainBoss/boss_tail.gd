@tool
extends StaticBody2D

signal defeated

const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const EYE_HITBOX_OFFSET := Vector2(-138.0, 40.0)
const MOUTH_HITBOX_OFFSET := Vector2(-136.0, 17.0)
const OPEN_MOUTH_HITBOX := Vector2(-123.0, -89.0)
# Positions in the fully open mouth frame, relative to the center of the sprite.
const TONGUE_ROOT := Vector2(-69.0, -72.5)
const TONGUE_EXIT := Vector2(-7.0, 7.5)
const MOUTH_INTERIOR := [
	Vector2(-94.0, -132.5), Vector2(-62.0, -126.5), Vector2(-33.0, -88.5),
	Vector2(14.0, -43.5), Vector2(70.0, -18.5), Vector2(83.0, 12.5),
	Vector2(26.0, 22.5), Vector2(-27.0, 58.5), Vector2(-87.0, 80.5),
	Vector2(-99.0, 42.5), Vector2(-73.0, -18.5), Vector2(-60.0, -62.5),
]
const EMERGENCE_TIME := 0.18
const EYE_APPEARS := preload("res://Assets/Animations/Boss/boss_eye_tail_appears.png")
const MOUTH_APPEARS := preload("res://Assets/Animations/Boss/boss_mouth_tail_appears.png")

const EYE_IDLE_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Boss/boss_eye_tail_idle_1.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_idle_2.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_idle_3.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_idle_4.png"),
]
const EYE_ATTACK_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Boss/boss_eye_tail_attacking_1.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_attacking_2.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_attacking_3.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_attacking_4.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_attacking_5.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_attacking_6.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_attacking_7.png"),
]

const MOUTH_IDLE_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Boss/boss_mouth_tail_idle_1.png"),
	preload("res://Assets/Animations/Boss/boss_mouth_tail_idle_2.png"),
	preload("res://Assets/Animations/Boss/boss_mouth_tail_idle_3.png"),
	preload("res://Assets/Animations/Boss/boss_mouth_tail_idle_4.png"),
]
const MOUTH_ATTACK_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Boss/boss_mouth_tail_attacking_1.png"),
	preload("res://Assets/Animations/Boss/boss_mouth_tail_attacking_2.png"),
	preload("res://Assets/Animations/Boss/boss_mouth_tail_attacking_3.png"),
	preload("res://Assets/Animations/Boss/boss_mouth_tail_attacking_4.png"),
	preload("res://Assets/Animations/Boss/boss_mouth_tail_attacking_5.png"),
	preload("res://Assets/Animations/Boss/boss_mouth_tail_attacking_6.png"),
	preload("res://Assets/Animations/Boss/boss_mouth_tail_attacking_7.png"),
]

@export var eye_texture: Texture2D
@export var mouth_texture: Texture2D
@export var is_eye_tail := true:
	set(value):
		is_eye_tail = value
		if is_node_ready():
			_apply_art()
@export var mirror_art := false:
	set(value):
		mirror_art = value
		if is_node_ready():
			_apply_art()
@export var eye_color := Color("78e9e3")
@export var mouth_color := Color("ffa496")

var health := 0.0
var maximum_health := 1.0
var _tail_name := ""
var _color := Color.WHITE
var _flash: Tween
var _emergence_left := 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var hit_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	_apply_art()


func _apply_art() -> void:
	sprite.texture = eye_texture if is_eye_tail else mouth_texture
	# The original mouth still already faces right. The animation tracks are all drawn on the left.
	sprite.flip_h = mirror_art if is_eye_tail else not mirror_art
	_update_hit_shape(-1.0)


func update_animation(idle_time: float, attack_progress: float = -1.0) -> void:
	if _emergence_left > 0.0:
		return
	var frames := EYE_IDLE_FRAMES if is_eye_tail else MOUTH_IDLE_FRAMES
	var frame := int(idle_time * 5.0) % frames.size()
	if attack_progress >= 0.0:
		frames = EYE_ATTACK_FRAMES if is_eye_tail else MOUTH_ATTACK_FRAMES
		frame = mini(int(attack_progress * frames.size()), frames.size() - 1)
	sprite.texture = frames[frame]
	sprite.flip_h = mirror_art
	_update_hit_shape(attack_progress)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _emergence_left <= 0.0:
		return
	_emergence_left = maxf(0.0, _emergence_left - delta)
	if _emergence_left == 0.0 and visible:
		hit_shape.set_deferred("disabled", false)


func can_attack() -> bool:
	return visible and _emergence_left == 0.0


func set_active(active: bool) -> void:
	visible = active
	if not active:
		_emergence_left = 0.0
	hit_shape.set_deferred("disabled", not active or _emergence_left > 0.0)


func get_tongue_origin() -> Vector2:
	return sprite.to_global(_on_tail_side(TONGUE_ROOT))


func get_tongue_exit() -> Vector2:
	return sprite.to_global(_on_tail_side(TONGUE_EXIT))


func get_mouth_interior() -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for point: Vector2 in MOUTH_INTERIOR:
		polygon.append(sprite.to_global(_on_tail_side(point)))
	return polygon


func _on_tail_side(offset: Vector2) -> Vector2:
	return Vector2(-offset.x, offset.y) if mirror_art else offset


func _update_hit_shape(attack_progress: float) -> void:
	var offset := EYE_HITBOX_OFFSET if is_eye_tail else MOUTH_HITBOX_OFFSET
	if not is_eye_tail and attack_progress >= 0.0:
		offset = offset.lerp(OPEN_MOUTH_HITBOX, smoothstep(0.28, 0.82, attack_progress))
	hit_shape.position = _on_tail_side(offset)


func summon(new_health: float, from_reserve := false) -> void:
	maximum_health = new_health
	health = new_health
	_tail_name = "EYE TAIL" if is_eye_tail else "MOUTH TAIL"
	_color = eye_color if is_eye_tail else mouth_color
	if _flash and _flash.is_running():
		_flash.kill()
	sprite.self_modulate = Color.WHITE
	if from_reserve:
		_emergence_left = EMERGENCE_TIME
		sprite.texture = EYE_APPEARS if is_eye_tail else MOUTH_APPEARS
		sprite.flip_h = mirror_art
	else:
		update_animation(0.0)
	set_active(true)
	queue_redraw()


func take_damage(amount: float, attacker_position: Vector2) -> void:
	if not is_visible_in_tree() or health <= 0 or amount <= 0:
		return
	GameAudio.play_sfx(&"boss_takes_damage", -3.0)
	health = maxf(0.0, health - amount)
	_show_damage_feedback(amount)
	var impact_side := (attacker_position - hit_shape.global_position).normalized()
	var impact := hit_shape.global_position + impact_side * 50.0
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
	popup.position = hit_shape.global_position + Vector2(-36.0, -205.0)
	get_tree().current_scene.add_child(popup)
	var tween := popup.create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - 52.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, 0.62).set_delay(0.28)
	tween.chain().tween_callback(popup.queue_free)


func _draw() -> void:
	if Engine.is_editor_hint():
		return
	var offset := _on_tail_side(EYE_HITBOX_OFFSET if is_eye_tail else MOUTH_HITBOX_OFFSET)
	draw_string(ThemeDB.fallback_font, offset + Vector2(-118, -195), _tail_name, HORIZONTAL_ALIGNMENT_CENTER, 236, 22, _color)
	var bar := Rect2(offset + Vector2(-118, -181), Vector2(236, 15))
	draw_rect(bar.grow(3.0), Color("170f25"))
	bar.size.x *= float(health) / float(maximum_health)
	draw_rect(bar, _color)
