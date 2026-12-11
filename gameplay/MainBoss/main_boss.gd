@tool
extends Node2D

signal fight_won

enum Attack { NONE, EYE, SWIPE }

const PlayerController = preload("res://template_player.gd")
const BossTail = preload("res://gameplay/MainBoss/boss_tail.gd")
const LIGHT_CORE := preload("res://gameplay/Monsters/monster_light_core.gd")
const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const MAP_PAPER := preload("res://UI/map_paper.gd")
const EYE := 0
const MOUTH := 1
const ATTACK_ROTATION := [Attack.EYE, Attack.SWIPE]
const EYE_IMPACT_DURATION := 0.22
const TONGUE_EXTEND_TIME := 0.24
const TONGUE_RETRACT_TIME := 0.32
const MOUTH_CLOSE_TIME := 0.30
const TONGUE_SEGMENTS := 34
const TONGUE_COLOR := Color("10081c")
const TONGUE_SHADOW := Color("0a0512")
const TONGUE_HIGHLIGHT := Color("2a1746")
const NO_TAIL := -1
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
@export var rear_wall_y := -485.0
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
var _boss_core: Node2D
var _room_intro_shown := false
var _body_hit_message_index := 0
var _hud_time := 0.0
var _reserve: Array[int] = [0, 0]
var _pending_tail: Array[int] = [NO_TAIL, NO_TAIL]
var _replacement_time := [0.0, 0.0]
var _attack := Attack.NONE
var _attack_time := 0.0
var _delay := 0.0
var _next_attack := 0
var _next_slot := 0
var _attacking_tail := -1
var _attack_hit := false
var _eye_target := Vector2.ZERO
var _swipe_direction := 1.0
var _tongue_center := PackedVector2Array()
var _tongue_outline := PackedVector2Array()
var _tongue_striking := false
var _mouth_progress := -1.0

var _fight_camera: Camera2D
var _rear_art_top := 0.0
var _ground_effects: Node2D
var _tongue_canvas: Node2D
var _rear_wall: CollisionShape2D
var _animation_time := 0.0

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
	_tongue_canvas = Node2D.new()
	_tongue_canvas.name = "Tongue"
	# Draw behind the tail sprites (z = 3) so the teeth occlude the root.
	_tongue_canvas.z_index = _tails[0].z_index - 1
	_tongue_canvas.draw.connect(_draw_swipe)
	add_child(_tongue_canvas)
	var body_blocker := get_node_or_null("BodyBlocker") as StaticBody2D
	if body_blocker:
		body_blocker.add_to_group("boss_main_body")

	var wall := StaticBody2D.new()
	wall.collision_layer = 1 << 2
	wall.collision_mask = 0
	add_child(wall)
	_rear_wall = CollisionShape2D.new()
	_rear_wall.shape = RectangleShape2D.new()
	wall.add_child(_rear_wall)
	var rear_wall_front := clampf(rear_wall_y, arena.position.y + 48.0, arena.end.y - 180.0)
	var rear_wall_shape := _rear_wall.shape as RectangleShape2D
	rear_wall_shape.size = Vector2(arena.size.x + 64.0, 48.0)
	_rear_wall.position = Vector2(arena.get_center().x, rear_wall_front - 24.0)
	_rear_wall.set_deferred("disabled", false)
	_effects.draw.connect(_draw_attack_effects)
	_create_tail_status_guide()
	MAP_PAPER.style_panel(_panel as PanelContainer, Vector2(20.0, 14.0))
	MAP_PAPER.style_label(_title, &"title")
	MAP_PAPER.style_label(_detail, &"body")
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
	_tongue_canvas.queue_redraw()
	for side in range(_tails.size()):
		if _replacement_time[side] > 0.0:
			_replacement_time[side] = maxf(0.0, _replacement_time[side] - delta)
			if _replacement_time[side] == 0.0:
				_summon_tail(side, _pending_tail[side], true)
				_pending_tail[side] = NO_TAIL
				_update_back_tails()
	_update_tail_count()
	if _attack == Attack.NONE:
		_delay = maxf(0.0, _delay - delta)
		if _delay == 0.0:
			_begin_attack()
	else:
		_advance_attack(delta)
	for side in range(_tails.size()):
		var progress := -1.0
		if side == _attacking_tail:
			if _attack == Attack.EYE:
				var impact_time := eye_aim_time + eye_fall_time
				if _attack_time < impact_time:
					progress = _attack_time / impact_time
				else:
					progress = clampf(1.0 - (_attack_time - impact_time) / eye_recovery_time, 0.0, 1.0)
			elif _attack == Attack.SWIPE:
				progress = _mouth_progress
		_tails[side].update_animation(_animation_time, progress)


func _begin_fight() -> void:
	GameAudio.play_boss_music()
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
		_reserve[side] = tails_per_side - 1
		_pending_tail[side] = NO_TAIL
		_replacement_time[side] = 0.0
		_summon_tail(side, side)
	_update_back_tails()
	_next_attack = 0
	_next_slot = 0
	_delay = 1.35
	_title.text = "The Hollow Fox"
	_update_tail_count()
	_panel.hide()
	show_room_intro()


func show_room_intro() -> void:
	if _room_intro_shown:
		return
	_room_intro_shown = true
	_show_story_lines("Your Friend: first sight", [
		"In the far corner of the cavern backed up against the wall is…",
		"Your friend.",
		"Light bends around its body and warps the cave around you. Its eyes are wide and scared, devoid of any recognition.",
		"You feel a sense of impending doom.",
	])


func _show_story_lines(event_id: String, lines: Array[String]) -> void:
	var overlay := get_tree().get_first_node_in_group("story_audit_overlay")
	if not overlay or not overlay.has_method("show_sequence"):
		return
	var steps: Array[Dictionary] = []
	for line in lines:
		steps.append({"text": line})
	overlay.call("show_sequence", event_id, steps)


func notify_main_body_hit_attempt() -> void:
	if not is_instance_valid(_player):
		_find_player()
	if not is_instance_valid(_player):
		return
	var messages := [
		"You can’t bring yourself to hurt your friend!",
		"Go for the tails instead!",
	]
	_player._notify_message(messages[_body_hit_message_index], Color("ffd166"))
	_body_hit_message_index = (_body_hit_message_index + 1) % messages.size()


func _summon_tail(side: int, kind: int, from_reserve := false) -> void:
	var tail := _tails[side]
	if from_reserve:
		GameAudio.play_sfx(&"boss_tail_returns", -2.0)
	tail.is_eye_tail = kind == EYE
	var share := boss_health / (2.0 * (tails_per_side + 1))
	var tail_health_multiplier := 3.0
	var tail_health := share if from_reserve else share * 2.0
	tail.summon(tail_health * tail_health_multiplier, from_reserve)


func _on_tail_defeated(side: int) -> void:
	if _attacking_tail == side:
		_end_attack()

	GameAudio.play_sfx(&"boss_tail_dies", -1.0)
	var replacement := _take_reserve()
	if replacement != NO_TAIL:
		_pending_tail[side] = replacement
		_replacement_time[side] = replacement_delay
	elif not _tails[0].visible and not _tails[1].visible and _pending_tail.count(NO_TAIL) == _tails.size():
		_finish_fight()
		return
	_update_back_tails()
	_update_tail_count()


func _take_reserve() -> int:
	var available: Array[int] = []
	for kind in range(_reserve.size()):
		if _reserve[kind] > 0:
			available.append(kind)
	if available.is_empty():
		return NO_TAIL
	var kind := available[randi_range(0, available.size() - 1)]
	_reserve[kind] -= 1
	return kind


func _update_back_tails() -> void:
	var eye_in_reserve := _reserve[EYE] > 0 or _pending_tail.has(EYE)
	var mouth_in_reserve := _reserve[MOUTH] > 0 or _pending_tail.has(MOUTH)
	if eye_in_reserve and mouth_in_reserve:
		_back_tails.texture = REAR_ALL
	elif eye_in_reserve:
		_back_tails.texture = REAR_EYE_AND_LIGHT
	elif mouth_in_reserve:
		_back_tails.texture = REAR_MOUTH_AND_LIGHT
	else:
		_back_tails.texture = REAR_LIGHT


func _update_tail_count() -> void:
	_detail.text = "Destroy all tails. Fallen tails can be replaced by a reserve."
	for kind in range(2):
		var side_name := "Eye" if kind == EYE else "Mouth"
		var count := _reserve[kind] + _pending_tail.count(kind)
		var next_arrival := INF
		for side in range(_tails.size()):
			var tail := _tails[side]
			if tail.visible and tail.is_eye_tail == (kind == EYE):
				count += 1
			if _pending_tail[side] == kind:
				next_arrival = minf(next_arrival, _replacement_time[side])
		var state := "  •  REGENERATING %.1fs" % next_arrival if is_finite(next_arrival) else ""
		_tail_status_labels[kind].text = "%s tails: %d / %d%s" % [side_name, count, tails_per_side, state]
		_tail_status_bars[kind].max_value = tails_per_side
		_tail_status_bars[kind].value = count


func _create_tail_status_guide() -> void:
	_panel.custom_minimum_size.x = 640.0
	for side in range(2):
		var row := HBoxContainer.new()
		row.name = "EyeTailStatus" if side == EYE else "MouthTailStatus"
		row.add_theme_constant_override("separation", 10)
		var label := Label.new()
		label.custom_minimum_size.x = 330.0
		MAP_PAPER.style_label(label, &"support")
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
	# Keep alternating attack types and use either slot when the reserve changes sides.
	for _step in range(ATTACK_ROTATION.size()):
		var candidate: Attack = ATTACK_ROTATION[_next_attack]
		_next_attack = (_next_attack + 1) % ATTACK_ROTATION.size()
		for offset in range(_tails.size()):
			var side := (_next_slot + offset) % _tails.size()
			var tail := _tails[side]
			if not tail.can_attack() or tail.is_eye_tail != (candidate == Attack.EYE):
				continue
			_attack = candidate
			GameAudio.play_sfx(&"boss_eye_target" if candidate == Attack.EYE else &"boss_mouth_attack", -4.0)
			_attacking_tail = side
			_next_slot = (side + 1) % _tails.size()
			_swipe_direction = -1.0 if tail.mirror_art else 1.0
			_attack_time = 0.0
			_attack_hit = false
			_eye_target = to_local(_player.feet_collision.global_position)
			_effects.queue_redraw()
			return


func _advance_attack(delta: float) -> void:
	_attack_time += delta
	match _attack:
		Attack.EYE:
			var impact_time := eye_aim_time + eye_fall_time
			if not _attack_hit:
				# The marker and projectile follow the player through the final frame of the fall.
				_eye_target = to_local(_player.global_position + PlayerController.PLAYER_FEET_OFFSET)
				if _attack_time >= impact_time:
					_attack_hit = true
					GameAudio.play_sfx(&"boss_eye_disappear", -5.0)
					_player.take_damage(eye_damage, global_position)
			if _attack_time >= impact_time + maxf(eye_recovery_time, EYE_IMPACT_DURATION):
				_end_attack()
		Attack.SWIPE:
			_advance_swipe()
	_effects.queue_redraw()


func _advance_swipe() -> void:
	if _attack_time < swipe_windup:
		_mouth_progress = _attack_time / swipe_windup
		return

	var elapsed := _attack_time - swipe_windup
	var moving_time := elapsed - TONGUE_EXTEND_TIME
	var retract_time := moving_time - swipe_duration
	_mouth_progress = 1.0
	if retract_time >= TONGUE_RETRACT_TIME:
		_tongue_striking = false
		_tongue_center.clear()
		_tongue_outline.clear()
		var close_progress := (retract_time - TONGUE_RETRACT_TIME) / MOUTH_CLOSE_TIME
		if close_progress >= 1.0:
			_end_attack()
		else:
			_mouth_progress = 1.0 - close_progress
		return

	var reach := smoothstep(0.0, TONGUE_EXTEND_TIME, elapsed)
	if retract_time > 0.0:
		reach = 1.0 - smoothstep(0.0, TONGUE_RETRACT_TIME, retract_time)
	var progress := clampf(moving_time / swipe_duration, 0.0, 1.0)
	var tail := _tails[_attacking_tail]
	var root := to_local(tail.get_tongue_origin())
	var previous := _tongue_outline
	_update_tongue(root, to_local(tail.get_tongue_exit()), progress, reach)
	var was_striking := _tongue_striking
	_tongue_striking = moving_time >= 0.0 and retract_time <= 0.0 and not _tongue_outline.is_empty()
	if _tongue_striking and not _attack_hit:
		var feet := to_local(_player.feet_collision.global_position)
		if _tongue_hits(feet, previous if was_striking else PackedVector2Array()):
			_attack_hit = true
			_player.take_damage(swipe_damage, tail.get_tongue_origin())


func _update_tongue(root: Vector2, mouth_exit: Vector2, progress: float, reach: float) -> void:
	var angle := lerpf(1.32, -1.32, progress) * _swipe_direction
	var heading := Vector2.DOWN.rotated(angle)
	var limits := arena.grow(swipe_width * 0.5)
	var reach_x := INF
	if absf(heading.x) > 0.001:
		reach_x = ((limits.end.x if heading.x > 0.0 else limits.position.x) - root.x) / heading.x
	var reach_y := (limits.end.y - root.y) / heading.y
	var tip := root + heading * minf(reach_x, reach_y)
	var outer_length := mouth_exit.distance_to(tip)
	var throat_length := root.distance_to(mouth_exit)
	var whole_length := throat_length + outer_length
	_tongue_center = PackedVector2Array()
	if whole_length * reach < 2.0 or outer_length < 2.0:
		_tongue_outline = PackedVector2Array()
		return

	var throat_fraction := throat_length / whole_length
	var bend := minf(165.0, outer_length * 0.26)
	var first_control := mouth_exit + root.direction_to(mouth_exit) * bend
	var last_control := tip - heading * bend * 0.85
	for index in range(TONGUE_SEGMENTS + 1):
		var along := float(index) / TONGUE_SEGMENTS * reach
		if along <= throat_fraction:
			_tongue_center.append(root.lerp(mouth_exit, along / throat_fraction))
		else:
			var outer_progress := inverse_lerp(throat_fraction, 1.0, along)
			_tongue_center.append(mouth_exit.bezier_interpolate(first_control, last_control, tip, outer_progress))
	_tongue_outline = _tongue_ribbon(swipe_width * minf(reach * 2.0, 1.0) * 0.5)


func _tongue_ribbon(half_width: float) -> PackedVector2Array:
	var near_edge := PackedVector2Array()
	var far_edge := PackedVector2Array()
	for index in range(TONGUE_SEGMENTS + 1):
		var along := float(index) / TONGUE_SEGMENTS
		var before := _tongue_center[maxi(0, index - 1)]
		var after := _tongue_center[mini(TONGUE_SEGMENTS, index + 1)]
		var normal := before.direction_to(after).orthogonal()
		var profile := lerpf(0.38, 1.0, smoothstep(0.0, 0.30, along))
		profile *= 1.0 - smoothstep(0.30, 1.01, along)
		var offset := normal * (maxf(profile, 0.008) * half_width)
		near_edge.append(_tongue_center[index] + offset)
		far_edge.append(_tongue_center[index] - offset)
	far_edge.reverse()
	return near_edge + far_edge


func _tongue_hits(point: Vector2, previous: PackedVector2Array) -> bool:
	if Geometry2D.is_point_in_polygon(point, _tongue_outline):
		return true
	if previous.size() != _tongue_outline.size():
		return false
	# Sample the in-between shape so a fast-moving tip cannot slip between physics frames.
	for index in previous.size():
		previous[index] = previous[index].lerp(_tongue_outline[index], 0.5)
	return Geometry2D.is_point_in_polygon(point, previous)


func _end_attack() -> void:
	_tongue_center.clear()
	_tongue_outline.clear()
	_tongue_striking = false
	_mouth_progress = -1.0
	_attacking_tail = NO_TAIL
	_attack = Attack.NONE
	_delay = attack_pause
	_effects.queue_redraw()
	_ground_effects.queue_redraw()
	_tongue_canvas.queue_redraw()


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
	if not _won:
		GameAudio.leave_boss_music()
	_end_attack()
	_player.movement_bounds = Rect2()

	
	_fight_camera.enabled = false
	_player.camera.make_current()
	_player.camera.reset_smoothing()
	for tail in _tails:
		tail.set_active(false)
	if not _won:
		_back_tails.texture = REAR_ALL if tails_per_side > 1 else REAR_LIGHT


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
	GameAudio.play_sad_theme()
	_release_arena()
	_title.text = "The Hollow Fox defeated"
	_detail.text = "All tails destroyed."
	_hud_time = 5.0
	if core_light_reward > 0:
		_boss_core = LIGHT_CORE.new()
		_boss_core.name = "BossLightCore"
		_boss_core.boss_core = true
		_boss_core.light_amount = core_light_reward
		_boss_core.glow_color = Color("ffe28c")
		_boss_core.position = arena.get_center() + Vector2.UP * 90.0
		_boss_core.z_as_relative = false
		_boss_core.z_index = 256
		add_child(_boss_core)
		ACTION_FX.burst(self, _boss_core.global_position + Vector2.UP * 30.0, ACTION_FX.Kind.LIGHT, 257, Vector2.UP, _boss_core.glow_color)
		_detail.text = "Collect the light left in the arena."
	var comic_sequence := get_tree().get_first_node_in_group("comic_sequence")
	if comic_sequence and comic_sequence.has_method("play_boss"):
		comic_sequence.sequence_finished.connect(_on_comic_sequence_finished, CONNECT_ONE_SHOT)
		comic_sequence.call("play_boss")
	else:
		_despawn_after_comic()
	fight_won.emit()


func _on_comic_sequence_finished(sequence_name: String) -> void:
	if sequence_name == "boss":
		_despawn_after_comic()


func _despawn_after_comic() -> void:
	if is_instance_valid(_boss_core) and is_instance_valid(get_parent()):
		_boss_core.reparent(get_parent(), true)
	queue_free()


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(arena, Color(field_color, 0.65), false, 3.0)


func _draw_attack_effects() -> void:
	if _fighting:
		_draw_force_field()
	match _attack:
		Attack.EYE:
			_draw_eye_strike()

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


func _draw_swipe() -> void:
	if _attack != Attack.SWIPE or _mouth_progress < 1.0:
		return
	var interior := _tails[_attacking_tail].get_mouth_interior()
	for index in interior.size():
		interior[index] = to_local(interior[index])
	_tongue_canvas.draw_colored_polygon(interior, TONGUE_SHADOW)
	if _tongue_outline.is_empty():
		return

	var colors := PackedColorArray()
	for index in _tongue_outline.size():
		var on_top := index <= TONGUE_SEGMENTS
		var along := index if on_top else _tongue_outline.size() - index - 1
		var exposed := smoothstep(1.0, 9.0, float(along))
		var edge := TONGUE_COLOR.lerp(TONGUE_HIGHLIGHT, exposed * 0.45) if on_top else TONGUE_COLOR
		colors.append(TONGUE_SHADOW.lerp(edge, exposed))
	_tongue_canvas.draw_polygon(_tongue_outline, colors)
	var perimeter := _tongue_outline.duplicate()
	perimeter.append(perimeter[0])
	_tongue_canvas.draw_polyline(perimeter, TONGUE_SHADOW, 3.0, true)