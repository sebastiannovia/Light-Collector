@tool
extends Node2D

signal fight_won

enum Attack { NONE, EYE, SWIPE }

const PlayerController = preload("res://template_player.gd")
const BossTail = preload("res://gameplay/MainBoss/boss_tail.gd")
const LIGHT_CORE := preload("res://gameplay/Monsters/monster_light_core.gd")
const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const EYE := 0
const MOUTH := 1
const ATTACK_ROTATION := [Attack.EYE, Attack.SWIPE]
const EYE_IMPACT_DURATION := 0.22
const REAR_ALL := preload("res://Assets/Main_boss/boss_back_tails_3.png")
const REAR_EYE_AND_LIGHT := preload("res://Assets/Main_boss/boss_back_tails_eyesandlight.png")
const REAR_MOUTH_AND_LIGHT := preload("res://Assets/Main_boss/boss_back_tails_mouthandlight.png")
const REAR_LIGHT := preload("res://Assets/Main_boss/boss_back_tails_onlylight.png")

const BODY_IDLE_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Boss/boss_main_body_idle_1.png"),
	preload("res://Assets/Animations/Boss/boss_main_body_idle_2.png"),
	preload("res://Assets/Animations/Boss/boss_main_body_idle_3.png"),
	preload("res://Assets/Animations/Boss/boss_main_body_idle_4.png"),
]
const EYE_INDICATOR_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Boss/boss_eye_tail_indicator_1.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_indicator_2.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_indicator_3.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_indicator_4.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_indicator_5.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_indicator_6.png"),
	preload("res://Assets/Animations/Boss/boss_eye_tail_indicator_7.png"),
]

@export_group("Force Field")
@export var arena := Rect2(-1100, -665, 2200, 1530):
	set(value):
		arena = value.abs()
		queue_redraw()
## Wall height in boss-local pixels. The wall is active during combat.
@export var rear_wall_y := -440.0
@export var field_color := Color("bd72ff")
@export_group("Reward")
@export_range(0, 24, 1) var core_light_reward := 6
@export_group("Tails")
## The rear art has room for one reserve of each type, plus the crystal.
@export_range(1, 2, 1) var tails_per_side := 2:
	set(value):
		tails_per_side = clampi(value, 1, 2)
@export_range(1.0, 30000.0, 0.01) var boss_health := 3073.28
@export_range(0.1, 5.0, 0.05) var replacement_delay := 1.15
@export_group("Attacks")
@export_range(0.1, 6.0, 0.05) var attack_pause := 1.15
@export_range(0.1, 5.0, 0.05) var eye_aim_time := 0.62
@export_range(0.1, 5.0, 0.05) var eye_fall_time := 0.78
@export_range(0.1, 2.0, 0.05) var eye_recovery_time := 0.45
@export_range(24.0, 350.0, 1.0) var eye_radius := 120.0
@export_range(0.0, 1000.0, 1.0) var eye_damage := 150.0
@export_range(0.1, 5.0, 0.05) var swipe_windup := 0.72
@export_range(0.2, 6.0, 0.05) var swipe_duration := 1.95
@export_range(12.0, 160.0, 1.0) var swipe_width := 112.0
@export_range(0.0, 1000.0, 1.0) var swipe_damage := 150.0

var _player: PlayerController
var _fighting := false
var _field_time := 0.0
var _won := false
var _hud_time := 0.0
var _remaining: Array[int] = [0, 0]
var _replacement_time := [0.0, 0.0]
var _attack := Attack.NONE
var _attack_time := 0.0
var _delay := 0.0
var _next_attack := 0
var _attacking_tail := -1
var _attack_hit := false
var _eye_target := Vector2.ZERO
var _swipe_direction := 1.0

var _fight_camera: Camera2D
var _rear_art_top := 0.0
var _ground_effects: Node2D
var _rear_wall: CollisionShape2D
var _animation_time := 0.0
var _eye_idle_time := 0.0

@onready var _body: Sprite2D = $Body
@onready var _tails: Array[BossTail] = [$EyeTail, $MouthTail]
@onready var _back_tails: Sprite2D = $BackTails
@onready var _effects: Node2D = $AttackEffects
@onready var _panel: Control = $HUD/BossPanel
@onready var _title: Label = $HUD/BossPanel/Content/Title
@onready var _detail: Label = $HUD/BossPanel/Content/Detail
var _tail_status_labels: Array[Label] = []
var _tail_status_bars: Array[ProgressBar] = []


func _ready() -> void:
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	for side in range(_tails.size()):
		_tails[side].defeated.connect(_on_tail_defeated.bind(side))
		_tails[side].set_active(false)
	_fight_camera = Camera2D.new()
	_fight_camera.enabled = false
	add_child(_fight_camera)
	var rear_visible_pixels := _back_tails.texture.get_image().get_used_rect()
	_rear_art_top = _back_tails.position.y + (_back_tails.get_rect().position.y + rear_visible_pixels.position.y) * _back_tails.scale.y
	_ground_effects = Node2D.new()
	_ground_effects.material = _effects.material
	_ground_effects.draw.connect(_draw_eye_ground_effect)
	add_child(_ground_effects)
	var wall := StaticBody2D.new()
	wall.collision_layer = 1 << 2
	wall.collision_mask = 0
	add_child(wall)
	_rear_wall = CollisionShape2D.new()
	_rear_wall.shape = RectangleShape2D.new()
	_rear_wall.disabled = true
	wall.add_child(_rear_wall)
	_effects.draw.connect(_draw_attack_effects)
	_create_tail_status_guide()
	_panel.hide()
	_player = get_tree().get_first_node_in_group("map_player") as PlayerController
	if not _player:
		_find_player.call_deferred()


func _find_player() -> void:
	_player = get_tree().get_first_node_in_group("map_player") as PlayerController


func _physics_process(delta: float) -> void:
	if is_visible_in_tree():
		_animation_time += delta
		_body.texture = BODY_IDLE_FRAMES[int(_animation_time * 5.0) % BODY_IDLE_FRAMES.size()]
	if not is_instance_valid(_player):
		return
	if _hud_time > 0.0:
		_hud_time = maxf(0.0, _hud_time - delta)
		if _hud_time == 0.0:
			_panel.hide()
	if _won:
		return
	if not _fighting:
		var entry_margin := minf(80.0, minf(arena.size.x, arena.size.y) * 0.15)
		if not _player.transitioning and _player.health_current > 0.0 and is_visible_in_tree() and arena.grow(-entry_margin).has_point(to_local(_player.global_position)):
			_begin_fight()
		return
	if _player.health_current <= 0.0 or _player.transitioning:
		_release_arena()
		return
	_update_fight_camera()
	_field_time += delta
	_effects.queue_redraw()
	_ground_effects.queue_redraw()
	for side in range(_tails.size()):
		if _replacement_time[side] > 0.0:
			_replacement_time[side] = maxf(0.0, _replacement_time[side] - delta)
			if _replacement_time[side] == 0.0:
				_summon_tail(side)
				_update_back_tails()
	_update_tail_count()
	if _attack == Attack.NONE:
		_delay = maxf(0.0, _delay - delta)
		if _delay == 0.0:
			_begin_attack()
	else:
		_advance_attack(delta)
	var eye_progress := -1.0
	if _attack == Attack.EYE:
		_eye_idle_time = 0.0
		var impact_time := eye_aim_time + eye_fall_time
		if _attack_time < impact_time:
			eye_progress = _attack_time / impact_time
		else:
			eye_progress = clampf(1.0 - (_attack_time - impact_time) / eye_recovery_time, 0.0, 1.0)
	_tails[EYE].update_eye_animation(_eye_idle_time, eye_progress)
	if _attack != Attack.EYE:
		_eye_idle_time += delta


func _begin_fight() -> void:
	_fighting = true
	_field_time = 0.0
	_effects.queue_redraw()
	_hud_time = 0.0
	_player.movement_bounds = Rect2(to_global(arena.position), arena.size)
	# Keep the player on the arena side even when entering from the north in the showroom.
	var wall_front := clampf(rear_wall_y, arena.position.y + 48.0, arena.end.y - 180.0)
	var wall_shape := _rear_wall.shape as RectangleShape2D
	wall_shape.size = Vector2(arena.size.x + 64.0, 48.0)
	_rear_wall.position = Vector2(arena.get_center().x, wall_front - 24.0)
	_rear_wall.set_deferred("disabled", false)
	var feet_shape := _player.feet_collision
	var feet_half_height := (feet_shape.shape as RectangleShape2D).size.y * 0.5
	var front_limit := to_global(Vector2(0, wall_front - feet_shape.position.y + feet_half_height + 2.0)).y
	_player.global_position.y = maxf(_player.global_position.y, front_limit)
	_player.movement_bounds.position.y = front_limit
	_player.movement_bounds.size.y = to_global(arena.end).y - front_limit
	_update_fight_camera()
	_fight_camera.enabled = true
	_fight_camera.make_current()
	for side in range(_tails.size()):
		_remaining[side] = tails_per_side
		_replacement_time[side] = 0.0
		_summon_tail(side)
	_update_back_tails()
	_next_attack = 0
	_delay = 1.35
	_title.text = "The Hollow Fox"
	_update_tail_count()
	_panel.show()


func _summon_tail(side: int) -> void:
	# The first tail per side has twice the base share of the boss health pool.
	var share := boss_health / (2.0 * (tails_per_side + 1))
	var multiplier := 2.0 if _remaining[side] == tails_per_side else 1.0
	_tails[side].summon(share * multiplier)


func _on_tail_defeated(side: int) -> void:
	_remaining[side] -= 1
	if _attacking_tail == side:
		_end_attack()
	if _remaining[EYE] + _remaining[MOUTH] == 0:
		_finish_fight()
		return
	if _remaining[side] > 0:
		_replacement_time[side] = replacement_delay
	_update_tail_count()

func _update_back_tails() -> void:
	# The rear sprite shows only the reserves that have yet to enter the fight.
	var eye_in_reserve := _remaining[EYE] > int(_tails[EYE].visible)
	var mouth_in_reserve := _remaining[MOUTH] > int(_tails[MOUTH].visible)
	if eye_in_reserve and mouth_in_reserve:
		_back_tails.texture = REAR_ALL
	elif eye_in_reserve:
		_back_tails.texture = REAR_EYE_AND_LIGHT
	elif mouth_in_reserve:
		_back_tails.texture = REAR_MOUTH_AND_LIGHT
	else:
		_back_tails.texture = REAR_LIGHT


func _update_tail_count() -> void:
	_detail.text = "Destroy all tails. A replacement appears when a tail is regenerating."
	for side in range(2):
		var side_name := "Eye" if side == EYE else "Mouth"
		var state := ""
		if _replacement_time[side] > 0.0:
			state = "  •  REGENERATING %.1fs" % _replacement_time[side]
		_tail_status_labels[side].text = "%s tails: %d / %d%s" % [side_name, _remaining[side], tails_per_side, state]
		_tail_status_bars[side].max_value = maxf(1.0, tails_per_side)
		_tail_status_bars[side].value = _remaining[side]


func _create_tail_status_guide() -> void:
	_panel.custom_minimum_size.x = 640.0
	for side in range(2):
		var row := HBoxContainer.new()
		row.name = "EyeTailStatus" if side == EYE else "MouthTailStatus"
		row.add_theme_constant_override("separation", 10)
		var label := Label.new()
		label.custom_minimum_size.x = 330.0
		label.add_theme_font_size_override("font_size", 16)
		row.add_child(label)
		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size.y = 14.0
		bar.show_percentage = false
		row.add_child(bar)
		$HUD/BossPanel/Content.add_child(row)
		_tail_status_labels.append(label)
		_tail_status_bars.append(bar)


func _begin_attack() -> void:
	if not _tails[EYE].visible and not _tails[MOUTH].visible:
		return
	# Preserve the rotation while skipping attacks whose tail is absent.
	for _step in range(ATTACK_ROTATION.size()):
		var candidate: Attack = ATTACK_ROTATION[_next_attack]
		_next_attack = (_next_attack + 1) % ATTACK_ROTATION.size()
		match candidate:
			Attack.EYE:
				if not _tails[EYE].visible:
					continue
				_attacking_tail = EYE
			Attack.SWIPE:
				if not _tails[MOUTH].visible:
					continue
				_attacking_tail = MOUTH
				_swipe_direction = 1.0 if _tails[MOUTH].position.x < arena.get_center().x else -1.0
		_attack = candidate
		break
	_attack_time = 0.0
	_attack_hit = false
	_eye_target = to_local(_player.global_position + PlayerController.PLAYER_FEET_OFFSET)
	_effects.queue_redraw()


func _advance_attack(delta: float) -> void:
	_attack_time += delta
	var player_point := to_local(_player.global_position)
	match _attack:
		Attack.EYE:
			var impact_time := eye_aim_time + eye_fall_time
			if not _attack_hit:
				# The marker and projectile follow the player through the final frame of the fall.
				_eye_target = to_local(_player.global_position + PlayerController.PLAYER_FEET_OFFSET)
				if _attack_time >= impact_time:
					_attack_hit = true
					_player.take_damage(eye_damage, global_position)
			if _attack_time >= impact_time + maxf(eye_recovery_time, EYE_IMPACT_DURATION):
				_end_attack()
		Attack.SWIPE:
			_advance_swipe(delta, player_point)
	_effects.queue_redraw()


func _advance_swipe(delta: float, player_point: Vector2) -> void:
	var tail := _tails[_attacking_tail]
	if _attack_time < swipe_windup:
		tail.set_swipe_angle(-_swipe_direction * 0.35 * (_attack_time / swipe_windup))
		return
	var progress := _swipe_progress(_attack_time)
	tail.set_swipe_angle(_swipe_direction * lerpf(-0.35, 0.45, progress))
	if not _attack_hit:
		var y_fraction := clampf(inverse_lerp(arena.position.y, arena.end.y, player_point.y), 0.0, 1.0)
		var previous_x := _swipe_x(_swipe_progress(_attack_time - delta), y_fraction)
		var current_x := _swipe_x(progress, y_fraction)
		var half_width := _swipe_half_width(y_fraction)
		if player_point.x >= minf(previous_x, current_x) - half_width and player_point.x <= maxf(previous_x, current_x) + half_width:
			_attack_hit = true
			_player.take_damage(swipe_damage, tail.global_position)
	if progress >= 1.0:
		_end_attack()


func _swipe_progress(time: float) -> float:
	return clampf((time - swipe_windup) / swipe_duration, 0.0, 1.0)


func _swipe_x(progress: float, y_fraction: float) -> float:
	var travel := lerpf(-1.0, 1.0, progress) * (arena.size.x * 0.5 + swipe_width)
	var bend := sin(progress * PI) * sin(y_fraction * PI) * minf(145.0, arena.size.x * 0.1)
	return arena.get_center().x + _swipe_direction * (travel + bend)


func _swipe_half_width(y_fraction: float) -> float:
	return swipe_width * 0.5 * lerpf(1.0, 0.38, y_fraction)


func _end_attack() -> void:
	if _attack == Attack.SWIPE:
		_tails[_attacking_tail].set_swipe_angle(0.0)
	_attacking_tail = -1
	_attack = Attack.NONE
	_delay = attack_pause
	_effects.queue_redraw()
	_ground_effects.queue_redraw()


func _update_fight_camera() -> void:
	var top := minf(arena.position.y, _rear_art_top) - 8.0
	var frame := arena.grow_individual(80.0, arena.position.y - top, 80.0, 20.0)
	var viewport_size := get_viewport_rect().size
	var zoom := minf(viewport_size.x / frame.size.x, viewport_size.y / frame.size.y)
	_fight_camera.position = Vector2(frame.get_center().x, top + viewport_size.y / (2.0 * zoom))
	_fight_camera.zoom = Vector2.ONE * zoom
	_fight_camera.offset = _player.camera.offset
	_fight_camera.offset.y = minf(_fight_camera.offset.y, 8.0)


func _release_arena() -> void:
	_fighting = false
	_end_attack()
	_player.movement_bounds = Rect2()
	_rear_wall.set_deferred("disabled", true)
	_fight_camera.enabled = false
	_player.camera.make_current()
	_player.camera.reset_smoothing()
	for tail in _tails:
		tail.set_active(false)
	if not _won:
		_back_tails.texture = REAR_ALL


func _retry() -> void:
	_release_arena()
	# Stay in the cave and restart when the player steps back into the arena.
	_player.global_position = to_global(Vector2(arena.get_center().x, arena.end.y + 180.0))
	_player.camera.reset_smoothing()
	_player.set_health(_player.health_max)
	_title.text = "Defeated"
	_detail.text = "Enter the arena to try again."
	_hud_time = 4.0


func _finish_fight() -> void:
	_won = true
	_release_arena()
	_title.text = "The Hollow Fox defeated"
	_detail.text = "All tails destroyed."
	_hud_time = 5.0
	if core_light_reward > 0:
		var core := LIGHT_CORE.new()
		core.name = "BossLightCore"
		core.boss_core = true
		core.light_amount = core_light_reward
		core.glow_color = Color("ffe28c")
		core.position = arena.get_center() + Vector2.UP * 90.0
		core.z_as_relative = false
		core.z_index = 256
		add_child(core)
		ACTION_FX.burst(self, core.global_position + Vector2.UP * 30.0, ACTION_FX.Kind.LIGHT, 257, Vector2.UP, core.glow_color)
		_detail.text = "Collect the light left in the arena."
	fight_won.emit()


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(arena, Color(field_color, 0.65), false, 3.0)


func _draw_attack_effects() -> void:
	if _fighting:
		_draw_force_field()
	match _attack:
		Attack.EYE:
			_draw_eye_strike()
		Attack.SWIPE:
			if _attack_time >= swipe_windup:
				_draw_swipe(_swipe_progress(_attack_time))

func _draw_force_field() -> void:
	var corners := PackedVector2Array([
		arena.position, Vector2(arena.end.x, arena.position.y), arena.end,
		Vector2(arena.position.x, arena.end.y), arena.position,
	])
	var strength := lerpf(0.35, 1.0, smoothstep(0.0, 0.3, _field_time))
	var pulse := 0.82 + sin(_field_time * 4.5) * 0.18
	_effects.draw_polyline(corners, Color(field_color, 0.08 * strength), 60.0, true)
	_effects.draw_polyline(corners, Color(field_color, 0.21 * pulse * strength), 28.0, true)
	_effects.draw_polyline(corners, Color(field_color, 0.58 * pulse * strength), 10.0, true)
	_effects.draw_polyline(corners, Color(field_color.lightened(0.55), 0.88 * strength), 2.5, true)
	for side in range(4):
		var start := corners[side]
		var edge := corners[side + 1] - start
		var count := maxi(1, ceili(edge.length() / 120.0))
		var tangent := edge.normalized()
		for i in range(count):
			var phase := fposmod(_field_time * 0.75 + i * 0.37 + side * 0.19, 1.0)
			var base := start + edge * ((float(i) + 0.5) / count)
			var tip := base + Vector2.UP * (10.0 + phase * 54.0) + tangent * sin(phase * TAU) * 16.0
			var opacity := sin(phase * PI) * strength
			_effects.draw_line(base, tip, Color(field_color, 0.42 * opacity), 3.0, true)
			_effects.draw_circle(tip, 2.5, Color(field_color.lightened(0.65), opacity), true)


func _draw_eye_ground_effect() -> void:
	if _attack != Attack.EYE:
		return
	var impact_time := eye_aim_time + eye_fall_time
	var indicator_frame := mini(int(_attack_time / impact_time * 4.0), 3)
	if _attack_hit:
		if _attack_time >= impact_time + EYE_IMPACT_DURATION:
			return
		indicator_frame = 4 + mini(int((_attack_time - impact_time) / EYE_IMPACT_DURATION * 3.0), 2)
	var indicator := EYE_INDICATOR_FRAMES[indicator_frame]
	var indicator_size := indicator.get_size() * (eye_radius * 2.0 / 332.0)
	var indicator_offset := Vector2(296.0, 204.0) * (eye_radius * 2.0 / 332.0)
	_ground_effects.draw_texture_rect(indicator, Rect2(_eye_target - indicator_offset, indicator_size), false)
	if _attack_hit:
		var color := Color("fff1ba")
		var impact := clampf((_attack_time - impact_time) / EYE_IMPACT_DURATION, 0.0, 1.0)
		_ground_effects.draw_set_transform(_eye_target, 0.0, Vector2(1.0, 264.0 / 332.0))
		_ground_effects.draw_circle(Vector2.ZERO, eye_radius, Color(color, 0.42 * (1.0 - impact)), true)
		_ground_effects.draw_arc(Vector2.ZERO, eye_radius * lerpf(0.35, 1.0, impact), 0, TAU, 48, Color(color, 1.0 - impact), 5.0, true)
		_ground_effects.draw_set_transform(Vector2.ZERO)


func _draw_eye_strike() -> void:
	if _attack_time < eye_aim_time or _attack_hit:
		return
	var color := Color("fff1ba")
	var progress := clampf((_attack_time - eye_aim_time) / eye_fall_time, 0.0, 1.0)
	var projectile := _eye_target + Vector2.UP * lerpf(420.0, 0.0, progress * progress)
	_effects.draw_line(projectile + Vector2.UP * 84.0, projectile, Color(color, 0.4), 12.0, true)
	_effects.draw_circle(projectile, 27.0, Color(color, 0.22), true)
	_effects.draw_colored_polygon(PackedVector2Array([
		projectile + Vector2.UP * 23.0, projectile + Vector2.RIGHT * 13.0,
		projectile + Vector2.DOWN * 21.0, projectile + Vector2.LEFT * 13.0,
	]), color)


func _draw_swipe(progress: float) -> void:
	var tail := _tails[_attacking_tail]
	var color := tail.mouth_color
	var fill := color.darkened(0.50)
	var left_edge := PackedVector2Array()
	var right_edge := PackedVector2Array()
	var center := PackedVector2Array()
	const SEGMENTS := 24
	for index in range(SEGMENTS + 1):
		var fraction := float(index) / float(SEGMENTS)
		var point := Vector2(_swipe_x(progress, fraction), lerpf(arena.position.y, arena.end.y, fraction))
		var half_width := _swipe_half_width(fraction)
		left_edge.append(point - Vector2(half_width, 0))
		right_edge.append(point + Vector2(half_width, 0))
		center.append(point)
	var origin := tail.position + Vector2(0, -115)
	var root := center[0]
	var attachment := PackedVector2Array([origin, Vector2(origin.x, root.y - 110), root])
	_effects.draw_polyline(attachment, Color(fill, 0.68), swipe_width * 0.55, true)
	var reversed_edge := right_edge.duplicate()
	reversed_edge.reverse()
	_effects.draw_colored_polygon(left_edge + reversed_edge, fill)
	var leading_edge := right_edge if _swipe_direction > 0.0 else left_edge
	_effects.draw_polyline(leading_edge, color, 8.0, true)
	_effects.draw_polyline(center, Color(color, 0.65), 5.0, true)
