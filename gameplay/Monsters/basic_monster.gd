extends CharacterBody2D

signal attack_finished
signal defeated

enum AttackPattern { SWIPE, LEAP, CHARGE }

const WORLD_GLOW := preload("res://gameplay/world_glow.gd")
const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const LIGHT_CORE := preload("res://gameplay/Monsters/monster_light_core.gd")
const LIGHT_LOOK_AHEAD := 64.0
const AREA_MARGIN := 48.0
const ATTACK_PATH_STEP := 16.0

@export_group("Monster")
@export var display_name := "Monster"
@export_range(1, 10000, 1) var starting_health := 160
@export_range(0.0, 500.0, 1.0) var chase_speed := 100.0

@export_group("Roaming")
@export var roaming_enabled := true
@export_range(0.0, 2000.0, 16.0) var roaming_radius := 640.0
@export_range(0.0, 1.0, 0.05) var roaming_speed_multiplier := 0.38
@export_range(0.0, 15.0, 0.1) var roaming_pause_min := 1.2
@export_range(0.0, 30.0, 0.1) var roaming_pause_max := 4.0
@export_range(1, 40, 1) var roaming_destination_attempts := 16

@export_group("Attack")
@export_range(32.0, 1200.0, 1.0) var sight_range := 320.0
@export_range(24.0, 1200.0, 1.0) var attack_range := 110.0
@export_range(0.0, 1000.0, 1.0) var attack_damage := 10.0
@export_range(0.1, 5.0, 0.05) var attack_cooldown := 1.0
@export_range(0.15, 2.0, 0.01) var attack_windup := 0.48
@export var attack_pattern: AttackPattern = AttackPattern.SWIPE
@export_range(0.12, 1.5, 0.01) var attack_travel_time := 0.42
@export_range(16.0, 160.0, 1.0) var attack_impact_radius := 70.0
@export_range(16.0, 180.0, 1.0) var jump_height := 82.0
@export_range(100.0, 1400.0, 1.0) var charge_distance := 300.0
@export_range(0.0, 300.0, 1.0) var charge_overshoot := 100.0
@export_range(0.0, 160.0, 1.0) var charge_tusk_offset := 100.0

@export_group("Damage Feedback")
@export var damage_flash_color := Color("ff1b35")
@export_range(0.05, 0.8, 0.01) var damage_flash_duration := 0.14

@export_group("Knockback")
@export_range(0.0, 500.0, 1.0) var knockback_force := 100.0
@export_range(0.05, 1.0, 0.05) var knockback_duration := 0.25

@export_group("Movement Animation")
@export_range(1.0, 24.0, 0.5) var movement_animation_fps := 8.0
@export var walk_frames: Array[Texture2D] = []
@export var walk_forward_frames: Array[Texture2D] = []
@export var walk_backward_frames: Array[Texture2D] = []
@export var walk_sideways_frames: Array[Texture2D] = []
@export var sideways_frames_face_left := false

@export_group("Attack Animation")
@export_range(1.0, 24.0, 0.5) var attack_animation_fps := 12.0
@export var attack_side_frames: Array[Texture2D] = []
@export var attack_from_you_frames: Array[Texture2D] = []
@export var attack_to_you_frames: Array[Texture2D] = []
@export var attack_side_frames_face_left := false
@export var attack_animation_scale := Vector2.ONE
@export_range(1, 5, 1) var spinner_min_spin_cycles := 1
@export_range(1, 5, 1) var spinner_max_spin_cycles := 3
@export var showroom_preview := false

@export_group("Charge Animation")
@export_range(0.0, 180.0, 1.0) var charge_hop_height := 76.0
@export var charge_angry_side_frames: Array[Texture2D] = []
@export var charge_angry_from_you_frames: Array[Texture2D] = []
@export var charge_angry_to_you_frames: Array[Texture2D] = []
@export var charge_start_side_frames: Array[Texture2D] = []
@export var charge_start_from_you_frames: Array[Texture2D] = []
@export var charge_start_to_you_frames: Array[Texture2D] = []
@export var collision_follows_sprite_frame := false
@export var collision_frame_padding := Vector2(12.0, 10.0)

@export_group("Light")
@export var glow_color := Color("ff9c43")
@export_range(0.0, 1.5, 0.01) var glow_intensity := 0.46
@export_range(0, 24, 1) var core_light_amount := 2
var scripted_encounter := false
var scripted_vulnerable := false

var health := 0.0
var is_alive := true
var target: Node2D
var _attack_cooldown_left := 0.0
var _attack_windup_left := 0.0
var _attack_target: Node2D
var _attack_origin := Vector2.ZERO
var _attack_destination := Vector2.ZERO
var _attack_heading := Vector2.RIGHT
var _attack_travel_left := 0.0
var _attack_recovery_left := 0.0
var _charge_hit := false
var _charge_preparation_started := false
var _leap_contact_hit := false
var _sprite_rest_position := Vector2.ZERO
var _sprite_rest_scale := Vector2.ONE
var _body_rest_position := Vector2.ZERO
var _showroom_mode := "idle"
var _showroom_origin := Vector2.ZERO
var _showroom_elapsed := 0.0
var _knockback_tween: Tween
var _damage_flash_tween: Tween
var _idle_texture: Texture2D
var _active_animation_frames: Array[Texture2D] = []
var _animation_elapsed := 0.0
var _animation_frame := 0
var _attack_animation_frames: Array[Texture2D] = []
var _attack_animation_elapsed := 0.0
var _attack_animation_frame := -1
var _attack_animation_cycles := 1
var _spinner_damage_cycles_applied := 0
var _sprite_bounds_cache: Dictionary[Texture2D, Rect2] = {}
var _cycle: DayNightCycle
var _area: MapArea
var _spawn_position: Vector2
var _spawn_clear := true
var _active := false
var _glow: PointLight2D
var _glow_time := 0.0
var _roam_origin := Vector2.ZERO
var _roam_destination := Vector2.ZERO
var _roam_pause_left := 0.0
var _roam_stuck_left := 0.0
var _rng := RandomNumberGenerator.new()
var _waiting_for_player_respawn := false
var _spawn_dust_pending := true

@onready var sprite: Sprite2D = $Sprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var sight_area: Area2D = $Sight
@onready var sight_shape: CollisionShape2D = $Sight/CollisionShape2D

func _ready() -> void:
	health = starting_health
	_rng.randomize()
	_idle_texture = sprite.texture
	_sprite_rest_position = sprite.position
	_sprite_rest_scale = sprite.scale
	_body_rest_position = body_shape.position
	_showroom_origin = position
	_configure_charger_animations()
	_configure_spinner_animations()
	if collision_follows_sprite_frame and body_shape.shape is RectangleShape2D:
		body_shape.shape = body_shape.shape.duplicate()
		_update_sprite_collision()
	add_to_group("monsters")
	if not sight_area.body_entered.is_connected(_on_sight_body_entered):
		sight_area.body_entered.connect(_on_sight_body_entered)
	if not sight_area.body_exited.is_connected(_on_sight_body_exited):
		sight_area.body_exited.connect(_on_sight_body_exited)
	set_collision_mask_value(1, true)
	set_collision_layer_value(2, true)
	var sight_circle := sight_shape.shape.duplicate() as CircleShape2D
	if sight_circle:
		sight_circle.radius = sight_range
		sight_shape.shape = sight_circle
	var ancestor := get_parent()
	while ancestor and not ancestor is MapArea:
		ancestor = ancestor.get_parent()
	_area = ancestor as MapArea
	_spawn_position = position
	_roam_origin = global_position
	z_as_relative = false
	_glow = WORLD_GLOW.make_light(158.0, glow_color, glow_intensity)
	sprite.add_child(_glow)
	_update_depth_order()
	if scripted_encounter:
		_apply_active(true)
		return
	if showroom_preview:
		_active = true
		is_alive = true
		sprite.visible = true
		_glow.enabled = true
		body_shape.set_deferred("disabled", true)
		sight_shape.set_deferred("disabled", true)
		sight_area.set_deferred("monitoring", false)
		set_collision_layer(0)
		set_collision_mask(0)
		set_physics_process(true)
		return
	_apply_active(false)
	_bind_cycle.call_deferred()


func _bind_cycle() -> void:
	var player := get_tree().get_first_node_in_group("map_player")
	if player and player.has_signal("died") and player.has_signal("respawned"):
		player.connect("died", _on_player_died)
		player.connect("respawned", _on_player_respawned)
	_cycle = get_tree().get_first_node_in_group("day_night_cycle") as DayNightCycle
	if not _cycle:
		return
	_cycle.night_changed.connect(_on_night_changed)
	if _area:
		_area.visibility_changed.connect(_refresh_active)
	_on_night_changed(_cycle.is_night)


func _configure_charger_animations() -> void:
	if display_name != "Charger" or attack_pattern != AttackPattern.CHARGE:
		return
	attack_animation_fps = 14.0
	attack_windup = 0.9
	attack_travel_time = 0.65
	sight_range = 780.0
	attack_range = 650.0
	charge_distance = 760.0
	attack_side_frames_face_left = true
	collision_follows_sprite_frame = true
	collision_frame_padding = Vector2(12.0, 10.0)
	charge_angry_side_frames = _load_animation_frames("charger_angry_sideways", 9)
	charge_angry_from_you_frames = _load_animation_frames("charger_angry_back", 9)
	charge_angry_to_you_frames = _load_animation_frames("charger_angry_front", 9)
	charge_start_side_frames = _load_animation_frames("charger_charging_sideways", 3)
	charge_start_from_you_frames = _load_animation_frames("charger_charging_back", 3)
	charge_start_to_you_frames = _load_animation_frames("charger_charging_front", 3)
	attack_side_frames = _load_animation_frames("charger_attacking_sideways", 6)
	attack_from_you_frames = _load_animation_frames("charger_attacking_back", 6)
	attack_to_you_frames = _load_animation_frames("charger_attacking_front", 6)


func _load_animation_frames(animation_name: String, frame_count: int) -> Array[Texture2D]:
	var frames: Array[Texture2D] = []
	for index in range(1, frame_count + 1):
		var path := "res://Assets/Animations/charger/%s_%d.png" % [animation_name, index]
		var texture := load(path) as Texture2D
		if texture:
			frames.append(texture)
	return frames


func _load_spinner_frames(animation_name: String, frame_count: int) -> Array[Texture2D]:
	var frames: Array[Texture2D] = []
	for index in range(1, frame_count + 1):
		var texture := load("res://Assets/Animations/spinner/%s_%d.png" % [animation_name, index]) as Texture2D
		if texture:
			frames.append(texture)
	return frames


func _choose_spinner_spin_cycles() -> int:
	if display_name != "Spinner":
		return 1
	var minimum := mini(spinner_min_spin_cycles, spinner_max_spin_cycles)
	var maximum := maxi(spinner_min_spin_cycles, spinner_max_spin_cycles)
	return _rng.randi_range(minimum, maximum)


func _attack_animation_duration() -> float:
	if _attack_animation_frames.is_empty():
		return 0.0
	var frame_count := _attack_animation_frames.size()
	if display_name == "Spinner" and attack_pattern == AttackPattern.SWIPE:
		var intro_frames := mini(3, frame_count)
		var loop_frames := maxi(1, frame_count - intro_frames)
		frame_count = intro_frames + loop_frames * maxi(_attack_animation_cycles, 1)
	return float(frame_count) / maxf(attack_animation_fps, 1.0)


func _configure_spinner_animations() -> void:
	if display_name != "Spinner":
		return
	attack_pattern = AttackPattern.SWIPE
	attack_animation_fps = 12.0
	attack_windup = 0.58
	attack_animation_scale = _sprite_rest_scale
	movement_animation_fps = 9.0
	walk_sideways_frames = _load_spinner_frames("spinner_walking_sideways", 6)
	walk_backward_frames = _load_spinner_frames("spinner_walking_from_you", 10)
	walk_forward_frames = _load_spinner_frames("spinner_walking_to_you", 10)
	sideways_frames_face_left = true
	var frames: Array[Texture2D] = []
	for index in range(1, 8):
		var texture := load("res://Assets/Animations/spinner/spinner_attacking_%d.png" % index) as Texture2D
		if texture:
			frames.append(texture)
	attack_side_frames = frames
	attack_from_you_frames = frames
	attack_to_you_frames = frames


func _on_night_changed(night: bool) -> void:
	if night:
		is_alive = true
		_reset_at_spawn()
	_refresh_active()


func _on_player_died() -> void:
	_waiting_for_player_respawn = true
	_refresh_active()
	if is_alive:
		_reset_at_spawn()


func _on_player_respawned() -> void:
	_waiting_for_player_respawn = false
	_refresh_active()


func _reset_at_spawn() -> void:
	health = starting_health
	position = _spawn_position
	_target_safe_spawn()
	_roam_origin = global_position
	_attack_cooldown_left = 0.0
	_spawn_dust_pending = true
	if _damage_flash_tween and _damage_flash_tween.is_running():
		_damage_flash_tween.kill()
	sprite.self_modulate = Color.WHITE
	_update_depth_order()


func _target_safe_spawn() -> void:
	_spawn_clear = true
	if not _area or _is_valid_spawn_ground(global_position):
		return
	var origin := global_position
	for radius in PackedFloat32Array([128.0, 256.0, 384.0, 512.0]):
		for index in range(12):
			var candidate := origin + Vector2.RIGHT.rotated(float(index) * TAU / 12.0) * radius
			if _is_valid_spawn_ground(candidate):
				global_position = candidate
				return
	_spawn_clear = false


func _is_valid_spawn_ground(point: Vector2) -> bool:
	return _inside_area(point) and _area.can_spawn_monster_at(point) and _area.get_path_light_exposure(point) <= 0.0


func _refresh_active() -> void:
	var can_activate := not _waiting_for_player_respawn and is_alive and _spawn_clear and _cycle and _cycle.is_night and (not _area or _area.is_visible_in_tree())
	if can_activate != _active:
		_apply_active(can_activate)


func _apply_active(enabled: bool) -> void:
	_active = enabled
	if not enabled:
		_roam_destination = Vector2.ZERO
		_roam_pause_left = _random_roam_pause()
		_roam_stuck_left = 0.0
	sprite.visible = enabled
	_glow.enabled = enabled
	body_shape.set_deferred("disabled", not enabled)
	sight_shape.set_deferred("disabled", not enabled)
	sight_area.set_deferred("monitoring", enabled)
	set_physics_process(enabled)
	target = null
	velocity = Vector2.ZERO
	_clear_attack()
	if _knockback_tween and _knockback_tween.is_running():
		_knockback_tween.kill()
	_stop_movement_animation()
	if enabled and _spawn_dust_pending:
		_spawn_dust_pending = false
		_emit_magic_dust.call_deferred()


func _emit_magic_dust() -> void:
	var effect_parent := _area if _area else get_parent() as Node2D
	if effect_parent:
		ACTION_FX.magic_cloud(effect_parent, global_position, z_index + 4, glow_color)


func _physics_process(delta: float) -> void:
	if showroom_preview:
		_update_showroom_preview(delta)
		return
	if not _active:
		return
	if scripted_encounter:
		if _attack_windup_left > 0.0:
			_advance_windup(delta)
		elif _attack_travel_left > 0.0:
			_advance_attack_travel(delta)
		elif _attack_recovery_left > 0.0:
			_advance_attack_recovery(delta)

		return
	_attack_cooldown_left = maxf(0.0, _attack_cooldown_left - delta)
	_glow_time += delta
	_glow.energy = glow_intensity * (0.92 + 0.08 * sin(_glow_time * 3.0))
	_update_room_target()
	if _area and _area.get_path_light_exposure(global_position) > 0.0:
		_clear_attack()
		if _knockback_tween and _knockback_tween.is_running():
			_knockback_tween.kill()
		_move_in_direction(_direction_away_from_light(), delta)
		return
	if _knockback_tween and _knockback_tween.is_running():
		_move_in_direction(Vector2.ZERO, delta)
		return
	if _attack_windup_left > 0.0:
		_advance_windup(delta)
		return
	if _attack_recovery_left > 0.0:
		_advance_attack_recovery(delta)
		return
	if _attack_travel_left > 0.0:
		_advance_attack_travel(delta)
		return
	if not is_instance_valid(target):
		target = null
		_update_roaming(delta)
		return
	if _attack_cooldown_left > 0.0:
		_move_in_direction(Vector2.ZERO, delta)
		return

	var offset := target.global_position - global_position
	var distance := offset.length()
	if distance > attack_range or not _begin_attack(offset):
		_move_in_direction(_chase_direction(offset.normalized(), distance), delta)


func set_showroom_preview(mode: String) -> void:
	showroom_preview = true
	_showroom_mode = mode.to_lower()


func _update_showroom_preview(delta: float) -> void:
	_showroom_elapsed += delta
	_glow_time += delta
	_glow.energy = glow_intensity * (0.92 + 0.08 * sin(_glow_time * 3.0))
	match _showroom_mode:
		"walk":
			position = _showroom_origin + Vector2(sin(_showroom_elapsed * 1.15) * 55.0, 0.0)
			sprite.scale = _sprite_rest_scale
			_update_movement_animation(delta, Vector2.RIGHT)
		"attack":
			position = _showroom_origin
			var preview_duration := _attack_animation_duration()
			if _attack_animation_frames.is_empty() or _showroom_elapsed >= preview_duration:
				_attack_animation_cycles = _choose_spinner_spin_cycles()
				_start_attack_animation(Vector2.RIGHT)
				_showroom_elapsed = 0.0
			else:
				_advance_attack_animation(delta)
		_:
			position = _showroom_origin
			sprite.scale = _sprite_rest_scale
			_stop_movement_animation()
	_update_depth_order()


func _update_room_target() -> void:
	var player := get_tree().get_first_node_in_group("map_player") as Node2D
	if not player:
		target = null
		return
	if _area:
		var player_area := player.get("current_area") as MapArea
		if player_area != _area or not _inside_area(player.global_position):
			target = null
			return
	target = player


func _update_roaming(delta: float) -> void:
	if not roaming_enabled or roaming_radius <= 0.0:
		_move_in_direction(Vector2.ZERO, delta)
		return
	if _roam_destination == Vector2.ZERO:
		_roam_pause_left = maxf(0.0, _roam_pause_left - delta)
		if _roam_pause_left <= 0.0:
			_choose_roam_destination()
		if _roam_destination == Vector2.ZERO:
			_move_in_direction(Vector2.ZERO, delta)
			return
	var offset := _roam_destination - global_position
	if offset.length() <= 20.0:
		_roam_destination = Vector2.ZERO
		_roam_pause_left = _random_roam_pause()
		_roam_stuck_left = 0.0
		_move_in_direction(Vector2.ZERO, delta)
		return
	var direction := offset.normalized()
	var next_position := global_position + direction * chase_speed * roaming_speed_multiplier * delta
	if _area and (not _can_walk_at(next_position) or _area.get_path_light_exposure(next_position) > 0.0):
		_roam_destination = Vector2.ZERO
		_roam_pause_left = _random_roam_pause()
		_move_in_direction(Vector2.ZERO, delta)
		return
	var previous_position := global_position
	_move_in_direction(direction, delta, roaming_speed_multiplier)
	if global_position.distance_squared_to(previous_position) < 1.0:
		_roam_stuck_left += delta
		if _roam_stuck_left >= 0.45:
			_roam_destination = Vector2.ZERO
			_roam_pause_left = _random_roam_pause()
			_roam_stuck_left = 0.0
	else:
		_roam_stuck_left = 0.0


func _choose_roam_destination() -> void:
	if not _area:
		return
	for _attempt in range(roaming_destination_attempts):
		var angle := _rng.randf_range(0.0, TAU)
		var distance := _rng.randf_range(roaming_radius * 0.25, roaming_radius)
		var candidate := _roam_origin + Vector2.RIGHT.rotated(angle) * distance
		if _can_walk_at(candidate) and _area.get_path_light_exposure(candidate) <= 0.0:
			_roam_destination = candidate
			return
	_roam_pause_left = _random_roam_pause()


func _random_roam_pause() -> float:
	return _rng.randf_range(roaming_pause_min, maxf(roaming_pause_min, roaming_pause_max))


func start_scripted_attack(player: Node2D) -> bool:
	if not scripted_encounter or not _active or not is_alive:
		return false
	target = player
	return _begin_attack(player.global_position - global_position)


func lock_scripted_leap(point: Vector2) -> Vector2:
	if scripted_encounter and attack_pattern == AttackPattern.LEAP and _attack_windup_left > 0.0:
		_attack_destination = _clear_attack_path(_attack_origin, point)
	return _attack_destination


func _begin_attack(offset: Vector2) -> bool:
	_attack_origin = global_position
	_attack_destination = global_position
	_attack_heading = offset.normalized() if not offset.is_zero_approx() else Vector2.RIGHT
	match attack_pattern:
		AttackPattern.LEAP:
			_attack_destination = _clear_attack_path(_attack_origin, _attack_origin + offset)
			if _attack_destination.distance_to(target.global_position) > attack_impact_radius:
				return false
		AttackPattern.CHARGE:
			pass
	_attack_target = target
	if display_name == "Charger":
		GameAudio.play_sfx(&"charger_attack", -2.0)
	elif display_name == "Jumper":
		GameAudio.play_sfx(&"jumper_attack", -3.0)
	elif display_name == "Spinner":
		GameAudio.play_sfx(&"spinner_attack", -4.0)
	_attack_windup_left = attack_windup
	_attack_recovery_left = 0.0
	_charge_hit = false
	_charge_preparation_started = false
	_leap_contact_hit = false
	_attack_animation_cycles = 1
	_spinner_damage_cycles_applied = 0
	if attack_pattern == AttackPattern.LEAP:
		_start_attack_animation(_attack_heading)
	elif attack_pattern == AttackPattern.CHARGE:
		_start_charge_animation(_attack_heading, false)
	elif attack_pattern == AttackPattern.SWIPE and display_name == "Spinner":
		_attack_animation_cycles = _choose_spinner_spin_cycles()
		_start_attack_animation(_attack_heading)
		if not _attack_animation_frames.is_empty():
			_attack_windup_left = _attack_animation_duration()
	_hold_attack_pose()
	return true


func _start_attack_animation(direction: Vector2) -> void:
	_attack_animation_frames = []
	_attack_animation_elapsed = 0.0
	_attack_animation_frame = -1
	sprite.flip_h = false
	if absf(direction.x) > absf(direction.y):
		_attack_animation_frames = attack_side_frames
		if not _attack_animation_frames.is_empty():
			sprite.flip_h = direction.x > 0.0 if attack_side_frames_face_left else direction.x < 0.0
	elif direction.y < 0.0:
		_attack_animation_frames = attack_from_you_frames
	else:
		_attack_animation_frames = attack_to_you_frames
	if _attack_animation_frames.is_empty():
		sprite.scale = _sprite_rest_scale
		return
	sprite.scale = attack_animation_scale
	_attack_animation_frame = 0
	_set_sprite_texture(_attack_animation_frames[0])


func _advance_attack_animation(delta: float) -> void:
	if _attack_animation_frames.is_empty():
		return
	_attack_animation_elapsed += delta
	var elapsed_frame := floori(_attack_animation_elapsed * attack_animation_fps)
	var frame_index: int
	if display_name == "Spinner" and attack_pattern == AttackPattern.SWIPE:
		var intro_frames := mini(3, _attack_animation_frames.size())
		var loop_frames := maxi(1, _attack_animation_frames.size() - intro_frames)
		var completed_cycles := 0
		if elapsed_frame < intro_frames:
			frame_index = elapsed_frame
		else:
			var loop_elapsed := elapsed_frame - intro_frames
			var strike_frame := mini(1, loop_frames - 1)
			if loop_elapsed >= strike_frame:
				completed_cycles = mini(1 + floori(float(loop_elapsed - strike_frame) / float(loop_frames)), maxi(_attack_animation_cycles, 1))
			frame_index = intro_frames + (loop_elapsed % loop_frames)
			frame_index = mini(frame_index, _attack_animation_frames.size() - 1)
		while _spinner_damage_cycles_applied < completed_cycles:
			_spinner_damage_cycles_applied += 1
			_hit_attack_circle(global_position, attack_range)
			# A lethal hit can synchronously cancel the attack via the death signal.
			if _attack_animation_frames.is_empty():
				return
	elif display_name == "Charger" and attack_pattern == AttackPattern.CHARGE and _attack_travel_left > 0.0:
		frame_index = elapsed_frame % _attack_animation_frames.size()
	else:
		frame_index = mini(elapsed_frame, _attack_animation_frames.size() - 1)
	if frame_index != _attack_animation_frame:
		_attack_animation_frame = frame_index
		_set_sprite_texture(_attack_animation_frames[_attack_animation_frame])


func _start_charge_animation(direction: Vector2, preparing: bool) -> void:
	_attack_animation_frames = []
	_attack_animation_elapsed = 0.0
	_attack_animation_frame = -1
	sprite.flip_h = false
	var side_frames: Array[Texture2D]
	var back_frames: Array[Texture2D]
	var front_frames: Array[Texture2D]
	if preparing:
		side_frames = charge_start_side_frames
		back_frames = charge_start_from_you_frames
		front_frames = charge_start_to_you_frames
	else:
		side_frames = charge_angry_side_frames
		back_frames = charge_angry_from_you_frames
		front_frames = charge_angry_to_you_frames
	if absf(direction.x) > absf(direction.y):
		_attack_animation_frames = side_frames
		if not side_frames.is_empty():
			sprite.flip_h = direction.x > 0.0 if attack_side_frames_face_left else direction.x < 0.0
	elif direction.y < 0.0:
		_attack_animation_frames = back_frames
	else:
		_attack_animation_frames = front_frames
	if not _attack_animation_frames.is_empty():
		_attack_animation_frame = 0
		_set_sprite_texture(_attack_animation_frames[0])


func _clear_attack_path(from: Vector2, to: Vector2) -> Vector2:
	return _clip_walk_path(from, to, true)


func _clip_walk_path(from: Vector2, to: Vector2, avoid_light: bool = false) -> Vector2:
	if not _area:
		return to
	var steps := maxi(1, ceili(from.distance_to(to) / ATTACK_PATH_STEP))
	var last_clear := from
	for index in range(1, steps + 1):
		var sample := from.lerp(to, float(index) / float(steps))
		if not _can_walk_at(sample) or (avoid_light and _area.get_path_light_exposure(sample) > 0.0):
			break
		last_clear = sample
	return last_clear


func _follow_attack_target() -> void:
	if not is_instance_valid(_attack_target):
		velocity = Vector2.ZERO
		_update_depth_order()
		return
	var offset := _attack_target.global_position - global_position
	var direction := _chase_direction(offset.normalized(), offset.length())
	velocity = direction * chase_speed
	if not direction.is_zero_approx():
		_slide_on_walkable_ground()
	_update_depth_order()


func _lock_charge_destination() -> void:
	_attack_origin = global_position
	var offset := _attack_target.global_position - global_position if is_instance_valid(_attack_target) else _attack_heading * charge_distance
	if not offset.is_zero_approx():
		_attack_heading = offset.normalized()
	var run_distance := minf(charge_distance, maxf(offset.length() + charge_overshoot, 180.0))
	_attack_destination = _clear_attack_path(_attack_origin, _attack_origin + _attack_heading * run_distance)


func _hold_attack_pose() -> void:
	velocity = Vector2.ZERO
	if _attack_animation_frames.is_empty():
		_stop_movement_animation()
	_update_depth_order()


func _advance_windup(delta: float) -> void:
	if attack_pattern == AttackPattern.CHARGE and not _charge_preparation_started:
		_follow_attack_target()
	else:
		_hold_attack_pose()
	if attack_pattern == AttackPattern.LEAP:
		_check_leap_player_contact()
	_attack_windup_left = maxf(0.0, _attack_windup_left - delta)
	_advance_attack_animation(delta)
	if attack_pattern == AttackPattern.CHARGE and not _charge_preparation_started and _attack_windup_left > 0.0:
		var angry_duration := float(_attack_animation_frames.size()) / maxf(attack_animation_fps, 1.0)
		if _attack_animation_elapsed >= angry_duration:
			_lock_charge_destination()
			_charge_preparation_started = true
			_start_charge_animation(_attack_heading, true)
	if _attack_windup_left == 0.0:
		if attack_pattern == AttackPattern.SWIPE:
			if display_name != "Spinner":
				_hit_attack_circle(global_position, attack_range)
			_finish_attack()
			return
		_attack_travel_left = attack_travel_time
		if attack_pattern == AttackPattern.CHARGE:
			_start_charge_animation(_attack_heading, true)


func _advance_attack_travel(delta: float) -> void:
	_attack_travel_left = maxf(0.0, _attack_travel_left - delta)
	_advance_attack_animation(delta)
	var progress := 1.0 - _attack_travel_left / attack_travel_time
	var previous := global_position
	var intended := _attack_origin.lerp(_attack_destination, progress)
	var safe_point := _clear_attack_path(previous, intended)
	if attack_pattern == AttackPattern.LEAP:
		var jump_offset := -sin(PI * progress) * jump_height
		sprite.position = _sprite_rest_position + Vector2(0.0, jump_offset)
		body_shape.position = _body_rest_position + Vector2(0.0, jump_offset)
		_check_leap_player_contact()
	var collision := move_and_collide(safe_point - previous)
	var blocked := collision != null or not safe_point.is_equal_approx(intended)
	if attack_pattern == AttackPattern.LEAP:
		if collision:
			_handle_leap_contact(collision.get_collider())
		_check_leap_player_contact()
	else:
		if attack_pattern != AttackPattern.CHARGE or _attack_animation_frames.is_empty():
			_update_movement_animation(delta, _attack_heading)
		if collision and attack_pattern == AttackPattern.CHARGE:
			_handle_charge_contact(collision.get_collider())
		_hit_charge_path(previous, global_position)
	_update_depth_order()
	if attack_pattern == AttackPattern.CHARGE:
		sprite.position = _charger_frame_position(sprite.texture)
		sprite.position.y -= sin(PI * progress) * charge_hop_height
	if blocked or _attack_travel_left <= 0.0:
		if attack_pattern == AttackPattern.LEAP:
			_attack_destination = global_position
			_hit_attack_circle(global_position, attack_impact_radius)
		if attack_pattern == AttackPattern.CHARGE:
			_begin_attack_recovery()
			return
		_finish_attack()
		return


func _begin_attack_recovery() -> void:
	_attack_travel_left = 0.0
	_start_attack_animation(_attack_heading)
	if _attack_animation_frames.is_empty():
		_finish_attack()
		return
	_attack_recovery_left = float(_attack_animation_frames.size()) / maxf(attack_animation_fps, 1.0)
	velocity = Vector2.ZERO
	_update_depth_order()


func _advance_attack_recovery(delta: float) -> void:
	_attack_recovery_left = maxf(0.0, _attack_recovery_left - delta)
	_advance_attack_animation(delta)
	if _attack_recovery_left <= 0.0:
		_finish_attack()


func _hit_attack_circle(center: Vector2, radius: float) -> void:
	if attack_pattern == AttackPattern.LEAP and _leap_contact_hit:
		return
	if _can_hit_attack_target() and _attack_target.global_position.distance_squared_to(center) <= radius * radius:
		if attack_pattern == AttackPattern.LEAP:
			_leap_contact_hit = true
		_attack_target.call("take_damage", attack_damage, global_position)


func _check_leap_player_contact() -> void:
	if _leap_contact_hit or not is_instance_valid(_attack_target):
		return
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body_shape.shape
	query.transform = body_shape.global_transform
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	for result in get_world_2d().direct_space_state.intersect_shape(query, 8):
		var collider := result.get("collider") as Node2D
		if collider == _attack_target:
			_handle_leap_contact(collider)
			return


func _handle_leap_contact(collider: Object) -> void:
	if _leap_contact_hit or not collider is Node2D:
		return
	var player := collider as Node2D
	if not player.is_in_group("map_player"):
		return
	if player.has_method("is_dashing") and bool(player.call("is_dashing")):
		return
	_leap_contact_hit = true
	if player.has_method("take_damage"):
		player.call("take_damage", attack_damage, global_position)


func _hit_charge_path(previous: Vector2, current: Vector2) -> void:
	if _charge_hit or not _can_hit_attack_target():
		return
	var closest := previous
	if not previous.is_equal_approx(current):
		closest = Geometry2D.get_closest_point_to_segment(_attack_target.global_position, previous, current)
	if closest.distance_squared_to(_attack_target.global_position) <= attack_impact_radius * attack_impact_radius:
		_apply_charge_damage()


func _handle_charge_contact(collider: Object) -> void:
	if collider == _attack_target:
		_apply_charge_damage()


func _apply_charge_damage() -> void:
	if _charge_hit or not _can_hit_attack_target():
		return
	if _attack_target.has_method("is_dashing") and bool(_attack_target.call("is_dashing")):
		_charge_hit = true
		return
	_charge_hit = true
	_attack_target.call("take_damage", attack_damage, global_position)


func _can_hit_attack_target() -> bool:
	if not is_instance_valid(_attack_target) or not _attack_target.has_method("take_damage"):
		return false
	if _area and (not Rect2(Vector2.ZERO, _area.area_size).has_point(_area.to_local(_attack_target.global_position)) or
		_area.get_path_light_exposure(_attack_target.global_position) > 0.0):
		return false
	return true


func _finish_attack() -> void:
	_clear_attack()
	_stop_movement_animation()
	_attack_cooldown_left = attack_cooldown
	_update_depth_order()
	attack_finished.emit()


func _clear_attack() -> void:
	sprite.position = _sprite_rest_position
	sprite.scale = _sprite_rest_scale
	body_shape.position = _body_rest_position
	_attack_target = null
	_attack_windup_left = 0.0
	_attack_travel_left = 0.0
	_attack_recovery_left = 0.0
	_charge_hit = false
	_charge_preparation_started = false
	_leap_contact_hit = false
	_spinner_damage_cycles_applied = 0
	if not _attack_animation_frames.is_empty():
		_set_sprite_texture(_idle_texture)
	_attack_animation_frames = []
	_attack_animation_elapsed = 0.0
	_attack_animation_frame = -1
	sprite.position = _sprite_rest_position
	_update_sprite_collision()


func _move_in_direction(direction: Vector2, delta: float, speed_multiplier: float = 1.0) -> void:
	velocity = direction * chase_speed * speed_multiplier
	if not direction.is_zero_approx():
		_slide_on_walkable_ground()
	_update_movement_animation(delta, velocity)
	_update_depth_order()


func _slide_on_walkable_ground() -> void:
	var from := global_position
	move_and_slide()
	global_position = _clip_walk_path(from, global_position)


func _chase_direction(heading: Vector2, distance: float) -> Vector2:
	if not _area:
		return heading
	var look_ahead := minf(LIGHT_LOOK_AHEAD, distance)
	for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
		var direction := heading.rotated(angle)
		var probe := global_position + direction * look_ahead
		if _can_walk_at(probe) and _area.get_path_light_exposure(probe) <= 0.0:
			return direction
	return Vector2.ZERO


func _direction_away_from_light() -> Vector2:
	var preferred := velocity.normalized() if not velocity.is_zero_approx() else Vector2.UP
	var best_direction := Vector2.ZERO
	var best_exposure := INF
	for index in range(8):
		var direction := preferred.rotated(float(index) * TAU / 8.0)
		var probe := global_position + direction * LIGHT_LOOK_AHEAD
		if not _can_walk_at(probe):
			continue
		var exposure := _area.get_path_light_exposure(probe)
		if exposure < best_exposure - 0.001:
			best_exposure = exposure
			best_direction = direction
	return best_direction


func _inside_area(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, _area.area_size).grow(-AREA_MARGIN).has_point(_area.to_local(point))


func _can_walk_at(point: Vector2) -> bool:
	if not _area or not _inside_area(point):
		return false
	if _area.water_surface_at(point) == MapArea.WaterSurface.DEEP:
		return false
	# The bridge deck is intentionally narrower than some monster bodies. Keep
	# the monster's center on the deck there; elsewhere keep the collision footprint
	# on walkable ground so large sprites cannot visually enter deep water from shore.
	if _area.is_walkable_bridge_at(point):
		return true
	var rectangle := body_shape.shape as RectangleShape2D
	if not rectangle:
		return true
	var half_size := rectangle.size * 0.46
	var local_samples := [
		Vector2(-half_size.x, -half_size.y), Vector2(0.0, -half_size.y), Vector2(half_size.x, -half_size.y),
		Vector2(-half_size.x, 0.0), Vector2(half_size.x, 0.0),
		Vector2(-half_size.x, half_size.y), Vector2(0.0, half_size.y), Vector2(half_size.x, half_size.y),
	]
	var body_origin := point + (body_shape.global_position - global_position)
	for local_sample: Vector2 in local_samples:
		var sample := body_origin + body_shape.global_transform.basis_xform(local_sample)
		if _area.water_surface_at(sample) == MapArea.WaterSurface.DEEP:
			return false
	return true


func _update_movement_animation(delta: float, move_direction: Vector2) -> void:
	sprite.scale = _sprite_rest_scale
	if move_direction.is_zero_approx():
		_stop_movement_animation()
		return

	var selected_frames: Array[Texture2D] = walk_frames
	var uses_directional_frames := not walk_forward_frames.is_empty() or not walk_backward_frames.is_empty() or not walk_sideways_frames.is_empty()
	var moving_sideways := absf(move_direction.x) > absf(move_direction.y)
	if uses_directional_frames:
		if moving_sideways:
			selected_frames = walk_sideways_frames
			if selected_frames.is_empty():
				# Spinner currently has front/back cycles only; keep those frames
				# animating during horizontal movement until side frames are supplied.
				selected_frames = walk_forward_frames if not walk_forward_frames.is_empty() else walk_backward_frames
		elif move_direction.y < 0.0:
			selected_frames = walk_backward_frames
		else:
			selected_frames = walk_forward_frames
		if selected_frames.is_empty():
			selected_frames = walk_frames

	if selected_frames.is_empty():
		_stop_movement_animation()
		return

	if selected_frames != _active_animation_frames:
		_active_animation_frames = selected_frames
		_animation_elapsed = 0.0
		_animation_frame = 0
	else:
		_animation_elapsed += delta
		var frame_duration := 1.0 / maxf(movement_animation_fps, 1.0)
		if _animation_elapsed >= frame_duration:
			var frames_to_advance := floori(_animation_elapsed / frame_duration)
			_animation_elapsed = fmod(_animation_elapsed, frame_duration)
			_animation_frame = (_animation_frame + frames_to_advance) % selected_frames.size()

	_set_sprite_texture(selected_frames[_animation_frame])
	if uses_directional_frames:
		sprite.flip_h = moving_sideways and (move_direction.x > 0.0 if sideways_frames_face_left else move_direction.x < 0.0)
	else:
		sprite.flip_h = move_direction.x < 0.0
	_update_sprite_collision()

func _stop_movement_animation() -> void:
	sprite.scale = _sprite_rest_scale
	_active_animation_frames = []
	_animation_elapsed = 0.0
	_animation_frame = 0
	_set_sprite_texture(_idle_texture)
	_update_sprite_collision()


func _set_sprite_texture(texture: Texture2D) -> void:
	sprite.texture = texture
	if display_name == "Charger" and attack_pattern == AttackPattern.CHARGE:
		sprite.position = _charger_frame_position(texture)
	_update_sprite_collision()


func _charger_frame_position(texture: Texture2D) -> Vector2:
	if not texture or not _idle_texture:
		return _sprite_rest_position
	var rest_bottom := (_get_sprite_bounds(_idle_texture).end.y - _idle_texture.get_height() * 0.5) * _sprite_rest_scale.y
	var frame_bottom := (_get_sprite_bounds(texture).end.y - texture.get_height() * 0.5) * sprite.scale.y
	return _sprite_rest_position + Vector2(0, rest_bottom - frame_bottom)


func _get_sprite_bounds(texture: Texture2D) -> Rect2:
	if _sprite_bounds_cache.has(texture):
		return _sprite_bounds_cache[texture]
	var bounds := Rect2(Vector2.ZERO, texture.get_size())
	var image := texture.get_image()
	if image and image.detect_alpha():
		var used := image.get_used_rect()
		if used.has_area():
			bounds = Rect2(used)
	_sprite_bounds_cache[texture] = bounds
	return bounds


func _update_sprite_collision() -> void:
	if not collision_follows_sprite_frame or not is_instance_valid(body_shape) or not body_shape.shape is RectangleShape2D:
		return
	var texture := sprite.texture
	if not texture:
		return
	var bounds := _get_sprite_bounds(texture)
	var rectangle := body_shape.shape as RectangleShape2D
	var sprite_scale := sprite.scale.abs()
	rectangle.size = bounds.size * sprite_scale + collision_frame_padding
	var center_offset := bounds.get_center() - texture.get_size() * 0.5
	if sprite.flip_h:
		center_offset.x = -center_offset.x
	body_shape.position = _body_rest_position + sprite.position + center_offset * sprite_scale

func take_damage(damage: float, attacker_position: Vector2) -> void:
	if showroom_preview or not _active or not is_alive or damage <= 0:
		return
	if scripted_encounter and not scripted_vulnerable:
		return
	if display_name == "Spinner":
		GameAudio.stop_sfx(&"spinner_attack")
	GameAudio.play_sfx(&"monster_damage", -3.0, randf_range(0.96, 1.04))
	_clear_attack()
	health = maxf(0.0, health - damage)
	_show_damage_feedback(damage)
	_play_damage_flash()
	var fx_parent := _area if _area else get_parent() as Node2D
	if fx_parent:
		var impact_side := (attacker_position - global_position).normalized()
		var impact := sprite.global_position + impact_side * 32.0
		ACTION_FX.burst(fx_parent, impact, ACTION_FX.Kind.HIT, z_index + 2, impact_side + Vector2.UP * 0.5)
	if health == 0:
		_die()
		return
	var direction := global_position - attacker_position
	if direction.is_zero_approx():
		direction = Vector2.UP
	else:
		direction = direction.normalized()
	if _knockback_tween and _knockback_tween.is_running():
		_knockback_tween.kill()
	_knockback_tween = create_tween()
	_knockback_tween.set_ease(Tween.EASE_OUT)
	_knockback_tween.set_trans(Tween.TRANS_CUBIC)
	var end := _clip_walk_path(global_position, global_position + direction * knockback_force)
	_knockback_tween.tween_property(self, "global_position", end, knockback_duration)


func _show_damage_feedback(damage: float) -> void:
	var popup := Label.new()
	popup.name = "DamageNumber"
	popup.text = String.num(damage, 2)
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.add_theme_font_size_override("font_size", 30)
	popup.add_theme_color_override("font_color", Color("fff0bd"))
	popup.add_theme_color_override("font_outline_color", Color("26182c"))
	popup.add_theme_constant_override("outline_size", 6)
	popup.z_as_relative = false
	popup.z_index = 350
	var popup_offset := sprite.texture.get_height() * sprite.scale.y * 0.45
	if collision_follows_sprite_frame and sprite.texture:
		var visible_rect: Rect2 = _sprite_bounds_cache.get(sprite.texture, Rect2(Vector2.ZERO, sprite.texture.get_size()))
		popup_offset = (sprite.texture.get_height() * 0.5 - visible_rect.position.y) * sprite.scale.y + 24.0
	popup.position = global_position + Vector2(-36.0, -popup_offset)
	get_tree().current_scene.add_child(popup)
	var tween := popup.create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - 52.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, 0.62).set_delay(0.28)
	tween.chain().tween_callback(popup.queue_free)


func _play_damage_flash() -> void:
	if _damage_flash_tween and _damage_flash_tween.is_running():
		_damage_flash_tween.kill()
	sprite.self_modulate = Color.WHITE
	_damage_flash_tween = create_tween()
	_damage_flash_tween.set_loops(3)
	_damage_flash_tween.tween_property(sprite, "self_modulate", damage_flash_color, damage_flash_duration * 0.32)
	_damage_flash_tween.tween_property(sprite, "self_modulate", Color.WHITE, damage_flash_duration * 0.68)


func _die() -> void:
	_emit_magic_dust()
	is_alive = false
	_apply_active(false)
	defeated.emit()
	if core_light_amount <= 0:
		return
	var core := LIGHT_CORE.new()
	var core_parent := _area if _area else get_parent() as Node2D
	if not core_parent:
		core.free()
		return
	core.name = "LightCore"
	core.light_amount = core_light_amount
	core.glow_color = glow_color
	core.z_as_relative = false
	core.z_index = z_index + 1
	core.position = core_parent.to_local(global_position)
	core_parent.add_child(core, true)


func evaporate_from_world_light() -> void:
	if not is_alive:
		return
	_emit_magic_dust()
	is_alive = false
	_apply_active(false)
	sprite.visible = true
	sprite.modulate = Color.WHITE
	sprite.self_modulate = Color.WHITE
	_glow.enabled = true
	_glow.energy = maxf(glow_intensity, 0.6)
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.set_parallel(true)
	fade.tween_property(sprite, "modulate:a", 0.0, 0.72)
	fade.tween_property(sprite, "scale", sprite.scale * 1.24, 0.72)
	fade.tween_property(_glow, "energy", 0.0, 0.72)
	await fade.finished
	queue_free()


func _on_sight_body_entered(body: Node2D) -> void:
	if _active and is_alive and body.is_in_group("map_player"):
		target = body
		_stop_movement_animation()

func _on_sight_body_exited(body: Node2D) -> void:
	if body == target:
		target = null
		velocity = Vector2.ZERO
		_stop_movement_animation()

func _update_depth_order() -> void:
	var sprite_bottom := _sprite_rest_position.y
	if sprite.texture:
		var visible_rect := _get_sprite_bounds(sprite.texture)
		var sprite_y := sprite.position.y
		if attack_pattern == AttackPattern.CHARGE and _attack_travel_left > 0.0:
			sprite_y = _charger_frame_position(sprite.texture).y
		sprite_bottom = sprite_y + (visible_rect.end.y - sprite.texture.get_height() * 0.5) * sprite.scale.y
	var sort_y := global_position.y + sprite_bottom
	if _area:
		sort_y -= _area.global_position.y
	z_index = clampi(roundi(sort_y / 8.0), 1, 256)
