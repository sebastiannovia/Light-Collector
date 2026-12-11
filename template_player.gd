extends Node2D

signal area_changed(area: MapArea)
signal light_count_changed(count: int)
signal health_changed(current: float, maximum: float)
signal sleep_changed(current: float, maximum: float)
signal died
signal respawned

enum FishingPhase { NONE, CASTING, WAITING, REELING }

const LEVEL_ATTACK: Array[float] = [100.0, 140.0, 196.0, 274.4, 384.16]
const LEVEL_HEALTH: Array[float] = [241.0, 289.2, 347.04, 416.448, 499.7376]
const SLEEP_INTERVAL := 30.0
const SLEEP_LOSS := 10.0

const MINIMAP_SCRIPT = preload("res://minimap_control.gd")
const DEBUG_MENU_SCRIPT := preload("res://gameplay/player_debug_menu.gd")
const PLAYER_HUD_SCRIPT = preload("res://gameplay/player_hud.gd")
const DEFAULT_PLAYER_HUD_STYLE = preload("res://gameplay/player_hud_default.tres")
const LIGHT_MARKER_SCRIPT = preload("res://light_placement_marker.gd")
const PLAYER_FRONT_TEXTURE = preload("res://Assets/Player/Front.png")
const PLAYER_BACK_TEXTURE = preload("res://Assets/Player/Back.png")
const PLAYER_SIDE_TEXTURE = preload("res://Assets/Player/Side.png")
const PLAYER_EYE_GLOW_SHADER = preload("res://gameplay/player_eye_glow.gdshader")
const PLAYER_MOVEMENT_FX = preload("res://gameplay/player_movement_fx.gd")
const SPECIAL_FRAMES := preload("res://gameplay/Player/player_special_frames.gd")
const FISHING_TABLET := &"tablet_3"
const FISHING_FRAME_TIME := 1.0 / 12.0
const FISHING_WAIT_TIME := 1.5
const WORLD_PROGRESS_PATH := "user://world_progress.cfg"
const PLAYER_IDLE_BACK_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_idle_back1.png"),
	preload("res://Assets/Animations/Character/mc_idle_back2.png"),
	preload("res://Assets/Animations/Character/mc_idle_back3.png"),
	preload("res://Assets/Animations/Character/mc_idle_back4.png"),
]
const PLAYER_IDLE_FRONT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_idle_front1.png"),
	preload("res://Assets/Animations/Character/mc_idle_front2.png"),
	preload("res://Assets/Animations/Character/mc_idle_front3.png"),
	preload("res://Assets/Animations/Character/mc_idle_front4.png"),
]
const PLAYER_IDLE_LEFT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_idle_left1.png"),
	preload("res://Assets/Animations/Character/mc_idle_left2.png"),
	preload("res://Assets/Animations/Character/mc_idle_left3.png"),
	preload("res://Assets/Animations/Character/mc_idle_left4.png"),
]
const PLAYER_IDLE_RIGHT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_idle_right1.png"),
	preload("res://Assets/Animations/Character/mc_idle_right2.png"),
	preload("res://Assets/Animations/Character/mc_idle_right3.png"),
	preload("res://Assets/Animations/Character/mc_idle_right4.png"),
]
const PLAYER_LEFT_RUN_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_walkind_left.png"),
	preload("res://Assets/Animations/Character/mc_walking_left2.png"),
	preload("res://Assets/Animations/Character/mc_walking_left3.png"),
	preload("res://Assets/Animations/Character/mc_walking_left4.png"),
	preload("res://Assets/Animations/Character/mc_walking_left5.png"),
	preload("res://Assets/Animations/Character/mc_walking_left6.png"),
	preload("res://Assets/Animations/Character/mc_walking_left7.png"),
	preload("res://Assets/Animations/Character/mc_walking_left8.png"),
]
const PLAYER_RIGHT_RUN_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_walking_right1.png"),
	preload("res://Assets/Animations/Character/mc_walking_right2.png"),
	preload("res://Assets/Animations/Character/mc_walking_right3.png"),
	preload("res://Assets/Animations/Character/mc_walking_right4.png"),
	preload("res://Assets/Animations/Character/mc_walking_right5.png"),
	preload("res://Assets/Animations/Character/mc_walking_right6.png"),
	preload("res://Assets/Animations/Character/mc_walking_right7.png"),
	preload("res://Assets/Animations/Character/mc_walking_right8.png"),
]
const PLAYER_UP_RUN_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/walking_from_you1.png"),
	preload("res://Assets/Animations/Character/walking_from_you2.png"),
	preload("res://Assets/Animations/Character/walking_from_you3.png"),
	preload("res://Assets/Animations/Character/walking_from_you4.png"),
	preload("res://Assets/Animations/Character/walking_from_you5.png"),
	preload("res://Assets/Animations/Character/walking_from_you6.png"),
	preload("res://Assets/Animations/Character/walking_from_you7.png"),
	preload("res://Assets/Animations/Character/walking_from_you8.png"),
]
const PLAYER_DOWN_RUN_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_walking_to_you1.png"),
	preload("res://Assets/Animations/Character/mc_walking_to_you2.png"),
	preload("res://Assets/Animations/Character/mc_walking_to_you3.png"),
	preload("res://Assets/Animations/Character/mc_walking_to_you4.png"),
	preload("res://Assets/Animations/Character/mc_walking_to_you5.png"),
	preload("res://Assets/Animations/Character/mc_walking_to_you6.png"),
	preload("res://Assets/Animations/Character/mc_walking_to_you7.png"),
	preload("res://Assets/Animations/Character/mc_walking_to_you8.png"),
]
const PLAYER_ATTACK_BACK_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_attack_back1.png"),
	preload("res://Assets/Animations/Character/mc_attack_back2.png"),
	preload("res://Assets/Animations/Character/mc_attack_back3.png"),
	preload("res://Assets/Animations/Character/mc_attack_back4.png"),
]
const PLAYER_ATTACK_FRONT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_attack_front1.png"),
	preload("res://Assets/Animations/Character/mc_attack_front2.png"),
	preload("res://Assets/Animations/Character/mc_attack_front3.png"),
	preload("res://Assets/Animations/Character/mc_attack_front4.png"),
]
const PLAYER_ATTACK_LEFT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_attack_left1.png"),
	preload("res://Assets/Animations/Character/mc_attack_left2.png"),
	preload("res://Assets/Animations/Character/mc_attack_left3.png"),
	preload("res://Assets/Animations/Character/mc_attack_left4.png"),
]
const PLAYER_ATTACK_RIGHT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mc_attack_right1.png"),
	preload("res://Assets/Animations/Character/mc_attack_right2.png"),
	preload("res://Assets/Animations/Character/mc_attack_right3.png"),
	preload("res://Assets/Animations/Character/mc_attack_right4.png"),
]
# Align attack frames to their foot baseline so the animated body stays planted.
const PLAYER_ATTACK_GROUND_OFFSETS := {
	"mc_attack_back1.png": 3.0, "mc_attack_back2.png": -1.0, "mc_attack_back3.png": 0.0, "mc_attack_back4.png": 1.0,
	"mc_attack_front1.png": 5.0, "mc_attack_front2.png": -1.0, "mc_attack_front3.png": 24.0, "mc_attack_front4.png": 1.0,
	"mc_attack_left1.png": -9.0, "mc_attack_left2.png": -4.0, "mc_attack_left3.png": -3.0, "mc_attack_left4.png": -3.0,
	"mc_attack_right1.png": -9.0, "mc_attack_right2.png": -4.0, "mc_attack_right3.png": -3.0, "mc_attack_right4.png": -3.0,
	"run_attack_back1.png": 6.0, "run_attack_back2.png": 1.0, "run_attack_back3.png": 3.0, "run_attack_back4.png": 3.0,
	"run_attack_front1.png": 10.0, "run_attack_front2.png": 2.0, "run_attack_front3.png": -1.0, "run_attack_front4.png": -2.0,
	"run_attack_left1.png": -2.0, "run_attack_left2.png": 0.0, "run_attack_left3.png": 0.0, "run_attack_left4.png": 0.0,
	"run_attack_right1.png": -2.0, "run_attack_right2.png": 3.0, "run_attack_right3.png": -1.0, "run_attack_right4.png": -2.0,
}
const FAINT_SEQUENCE := preload("res://gameplay/Player/faint_sequence.gd")
const GATHER_WALK_SPEED := 285.0
const GATHER_IMPACT_FRAME := 2

const PLAYER_TREE_CHOP_LEFT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/cutting_tree_left1.png"),
	preload("res://Assets/Animations/Character/cutting_tree_left2.png"),
	preload("res://Assets/Animations/Character/cutting_tree_left3.png"),
	preload("res://Assets/Animations/Character/cutting_tree_left4.png"),
]
const PLAYER_TREE_CHOP_RIGHT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/cutting_tree1.png"),
	preload("res://Assets/Animations/Character/cutting_tree2.png"),
	preload("res://Assets/Animations/Character/cutting_tree3.png"),
	preload("res://Assets/Animations/Character/cutting_tree4.png"),
]
const PLAYER_MINING_LEFT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mining_left1.png"),
	preload("res://Assets/Animations/Character/mining_left2.png"),
	preload("res://Assets/Animations/Character/mining_left3.png"),
	preload("res://Assets/Animations/Character/mining_left4.png"),
]
const PLAYER_MINING_RIGHT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/mining_right1.png"),
	preload("res://Assets/Animations/Character/mining_right2.png"),
	preload("res://Assets/Animations/Character/mining_right3.png"),
	preload("res://Assets/Animations/Character/mining_right4.png"),
]
const PLAYER_RUN_ATTACK_BACK_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/run_attack_back1.png"),
	preload("res://Assets/Animations/Character/run_attack_back2.png"),
	preload("res://Assets/Animations/Character/run_attack_back3.png"),
	preload("res://Assets/Animations/Character/run_attack_back4.png"),
]
const PLAYER_RUN_ATTACK_FRONT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/run_attack_front1.png"),
	preload("res://Assets/Animations/Character/run_attack_front2.png"),
	preload("res://Assets/Animations/Character/run_attack_front3.png"),
	preload("res://Assets/Animations/Character/run_attack_front4.png"),
]
const PLAYER_RUN_ATTACK_LEFT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/run_attack_left1.png"),
	preload("res://Assets/Animations/Character/run_attack_left2.png"),
	preload("res://Assets/Animations/Character/run_attack_left3.png"),
	preload("res://Assets/Animations/Character/run_attack_left4.png"),
]
const PLAYER_RUN_ATTACK_RIGHT_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/run_attack_right1.png"),
	preload("res://Assets/Animations/Character/run_attack_right2.png"),
	preload("res://Assets/Animations/Character/run_attack_right3.png"),
	preload("res://Assets/Animations/Character/run_attack_right4.png"),
]
const PLAYER_DEATH_BREATHING_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/faint_breathing_1.png"),
	preload("res://Assets/Animations/Character/faint_breathing_2.png"),
	preload("res://Assets/Animations/Character/faint_breathing_3.png"),
	preload("res://Assets/Animations/Character/faint_breathing_4.png"),
]
const PLAYER_FAINTING_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/fainting_1.png"),
	preload("res://Assets/Animations/Character/fainting_2.png"),
	preload("res://Assets/Animations/Character/fainting_3.png"),
	preload("res://Assets/Animations/Character/fainting_4.png"),
	preload("res://Assets/Animations/Character/fainting_5.png"),
	preload("res://Assets/Animations/Character/fainting_6.png"),
	preload("res://Assets/Animations/Character/fainting_7.png"),
	preload("res://Assets/Animations/Character/fainting_8.png"),
	preload("res://Assets/Animations/Character/fainting_9.png"),
]
const PAUSE_MENU_SCENE = preload("res://gameplay/pause_menu/pause_menu.tscn")

@export var move_speed := 470.0
@export_range(500.0, 20000.0, 100.0) var move_acceleration := 6900.0
@export_range(500.0, 20000.0, 100.0) var move_braking := 12000.0
@export var movement_dust_enabled := true
@export_range(1.0, 24.0, 0.5) var left_run_fps := 12.0
@export_range(1.0, 12.0, 0.5) var idle_animation_fps := 4.0
@export var transition_duration := 0.25
@export_range(0.0, 96.0, 1.0) var tree_collision_radius := 9.0

@export_group("Night Eye Glow")
@export var eye_glow_color := Color("ffca57")
@export_range(0.0, 3.0, 0.05) var eye_glow_intensity := 1.35
@export_range(0.1, 5.0, 0.1) var eye_glow_transition_speed := 1.6

@export_group("Player Visibility Glow")
@export_range(0.0, 0.15, 0.005) var player_color_pulse_strength := 0.045

@export_group("Combat")
@export_range(1.0, 1000.0, 0.01) var attack_damage := LEVEL_ATTACK[0]
@export_range(24.0, 180.0, 1.0) var attack_reach := 104.0
@export_range(30.0, 180.0, 1.0) var attack_arc_degrees := 110.0
@export_range(0.05, 1.0, 0.01) var attack_duration := 0.30
@export_range(0.0, 3.0, 0.05) var attack_recovery_time := 0.65
@export var sword_glow_color := Color("fff0b0")
@export_range(0.0, 3.0, 0.05) var sword_glow_intensity := 1.35
@export_range(1.0, 8.0, 0.5) var sword_glow_radius := 4.0

@export_group("Dash")
@export_range(1.0, 1200.0, 1.0) var dash_speed := 900.0
@export_range(0.05, 0.5, 0.01) var dash_duration := 0.25
@export_range(0.0, 3.0, 0.05) var dash_cooldown := 0.55
@export_range(0.01, 0.12, 0.005) var dash_afterimage_interval := 0.035
@export_range(0.05, 0.5, 0.01) var dash_afterimage_duration := 0.2
@export_range(0.05, 0.8, 0.01) var dash_afterimage_opacity := 0.5
@export_range(0.15, 0.9, 0.05) var dash_sprite_opacity := 0.48

const PLAYER_SIZE := Vector2(110.0, 185.0)
const PLAYER_FEET_OFFSET := Vector2(0.0, PLAYER_SIZE.y * 0.5)
const FURNITURE_COLLISION_MASK := 1 << 2
const DIAGONAL_TURN_DELAY := 0.06
const BLADE_WIDTH := 10.0
const BLADE_PIVOT_DISTANCE := 22.0

@export_group("Minimap")
@export var minimap_enabled := true
@export_enum("Top Left", "Top Right", "Bottom Left", "Bottom Right") var minimap_corner := 1
@export var minimap_offset := Vector2(28.0, 28.0)
@export var minimap_panel_size := Vector2(248.0, 176.0)
@export_range(0.4, 3.0, 0.01) var minimap_map_scale := 1.0
@export_range(4.0, 36.0, 1.0) var minimap_padding := 16.0
@export_range(0.0, 24.0, 1.0) var minimap_room_gap := 7.0
@export_range(0.5, 6.0, 0.1) var minimap_line_width := 2.0
@export_range(0.0, 5.0, 0.1) var minimap_line_wobble := 1.4
@export_range(0.1, 3.0, 0.1) var minimap_reveal_duration := 0.8
@export var minimap_show_area_names := true
@export var minimap_show_unknown_paths := true
@export var minimap_handwritten_font: Font

@export_group("Player Status")
@export_range(1.0, 1000.0, 1.0) var health_max := LEVEL_HEALTH[0]
@export_range(0.0, 1000.0, 1.0) var health_current := LEVEL_HEALTH[0]
@export_range(1.0, 1000.0, 1.0) var sleep_max := 100.0
@export_range(0.0, 1000.0, 1.0) var sleep_current := 100.0
@export_range(0.1, 1.0, 0.05) var exhausted_speed_multiplier := 0.80
@export_range(0.0, 3.0, 0.05) var damage_invulnerability_duration := 0.65
@export_group("Damage Feedback")
@export_range(0.0, 1800.0, 10.0) var hurt_knockback_force := 1050.0
@export_range(0.05, 0.6, 0.01) var hurt_knockback_duration := 0.3
@export var hurt_flash_color := Color("ff1b35")
@export_range(0.05, 0.8, 0.01) var hurt_flash_duration := 0.14
@export_range(0.0, 60.0, 1.0) var hurt_camera_shake_strength := 28.0
@export_range(0.05, 0.8, 0.01) var hurt_camera_shake_duration := 0.32
@export_group("Gathering")
@export_range(1.0, 24.0, 0.5) var tree_chop_animation_fps := 12.0
@export_range(1.0, 24.0, 0.5) var mining_animation_fps := 12.0
@export_group("Respawn")
@export_range(0.1, 10.0, 0.1) var respawn_delay := 1.5
@export_range(0, 999999, 1) var starting_light_count := 0

@export_group("Player HUD")
@export var player_hud_visible := true
@export var player_hud_style: PlayerHUDStyle = DEFAULT_PLAYER_HUD_STYLE

@onready var camera: Camera2D = $Camera2D
@onready var feet_collision: CollisionShape2D = $CollisionShape2D
@onready var fade: ColorRect = get_node("../TransitionOverlay/Fade")
@onready var legacy_hitbox: Area2D = get_node_or_null("hitbox")
@onready var player_sprite: Sprite2D = $PlayerSprite

var current_area: MapArea
var _blocked_resin_notice_side := ""
var _blocked_resin_notice_position := Vector2.ZERO
var tutorial_controls_locked := false
var tutorial_exit_locked := false
var _tutorial_move_target: Node2D
var _tutorial_stop_distance := 0.0
var respawn_area_override: MapArea
var _camera_area: MapArea
var transitioning := false
var movement_bounds := Rect2()
var minimap_view: HandDrawnMinimap
var light_count := 0
var player_level := 1
var _sleep_elapsed := 0.0
var player_hud: Control
var is_attacking := false
var _gather_target: Node2D
var _gather_waypoints: Array[Vector2] = []
var _gather_facing := Vector2.RIGHT
var _gather_frames: Array[Texture2D] = []
var _gather_fps := 12.0
var _gather_elapsed := 0.0
var _gather_hit := false
var _hit_targets: Dictionary = {}
var facing_direction := Vector2.DOWN
var _walk_velocity := Vector2.ZERO
var _shore_step_distance := 0.0
var _movement_animation_direction := Vector2.DOWN
var _move_press_order: Array[Vector2] = []
var _pending_diagonal_facing := Vector2.ZERO
var _diagonal_turn_time_left := 0.0
var _run_animation_active := false
var _run_animation_elapsed := 0.0
var _run_animation_frame := 0
var _swing_frames: Array[Texture2D] = []
var _idle_animation_active := false
var _idle_animation_elapsed := 0.0
var _idle_animation_frame := 0
var _idle_animation_frames: Array[Texture2D] = []
var _swing_direction := Vector2.DOWN
var _swing_progress := -1.0
var _dash_direction := Vector2.DOWN
var _dash_time_left := 0.0
var _attack_recovery_left := 0.0
var _dash_cooldown_left := 0.0
var _dash_afterimage_elapsed := 0.0
var _damage_invulnerability_left := 0.0
var _hurt_knockback_left := 0.0
var _hurt_knockback_velocity := Vector2.ZERO
var _hurt_flash_tween: Tween
var _hurt_camera_shake_left := 0.0
var _sword_hit_shape := CapsuleShape2D.new()
var _eye_glow_material: ShaderMaterial
var _eye_glow_level := 0.0
var _eye_glow_time := 0.0
var _day_night_cycle: DayNightCycle
var _respawn_pending := false
var _fishing_phase := FishingPhase.NONE
var _fishing_elapsed := 0.0
var _fishing_tablet_caught := false
var _fishing_result_tablet := false
var has_fishing_rod := false
var _debug_menu: PanelContainer
var _debug_invincible := false
var _debug_sleep_frozen := false
const GAME_TIP_WINDOW := preload("res://gameplay/game_tip_window.gd")
var _game_tip_window: GAME_TIP_WINDOW

func _ready() -> void:
	_load_fishing_rod_progress()
	var pause_layer := CanvasLayer.new()
	pause_layer.name = "PauseMenuLayer"
	pause_layer.layer = 20
	add_child(pause_layer)
	pause_layer.add_child(PAUSE_MENU_SCENE.instantiate())
	z_as_relative = false
	if legacy_hitbox:
		legacy_hitbox.monitoring = false
		legacy_hitbox.monitorable = false
	_sword_hit_shape.radius = BLADE_WIDTH * 0.5
	_update_player_sprite()
	_day_night_cycle = get_tree().get_first_node_in_group("day_night_cycle") as DayNightCycle
	if is_instance_valid(_day_night_cycle):
		GameAudio.bind_day_night(_day_night_cycle)
	else:
		GameAudio.start_world_music()
	_eye_glow_material = ShaderMaterial.new()
	_eye_glow_material.shader = PLAYER_EYE_GLOW_SHADER
	_eye_glow_material.set_shader_parameter("glow_color", eye_glow_color)
	player_sprite.material = _eye_glow_material
	_set_player_sprite_texture(player_sprite.texture)
	_update_eye_glow(0.0)
	add_to_group("map_player")
	_build_game_tip_window()
	if OS.is_debug_build():
		_build_debug_menu()
	light_count = starting_light_count
	health_current = clampf(health_current, 0.0, health_max)
	sleep_current = clampf(sleep_current, 0.0, sleep_max)
	current_area = _area_at(global_position)
	if current_area:
		_set_active_area(current_area)
		_set_camera_bounds(current_area)
	_update_depth_order()
	if minimap_enabled:
		call_deferred("_create_minimap")
	if player_hud_visible:
		call_deferred("_create_player_hud")
	_bind_base_progress.call_deferred()

func _process(delta: float) -> void:
	_update_path_light_hint()
	_update_resin_notice_latch()
	if not transitioning and not _respawn_pending and _game_tip_window.open_next():
		GameAudio.stop_footsteps()
		return
	if _respawn_pending:
		GameAudio.stop_footsteps()
		return
	_update_eye_glow(delta)
	_update_sleep_clock(delta)
	_dash_cooldown_left = maxf(0.0, _dash_cooldown_left - delta)
	_dash_time_left = maxf(0.0, _dash_time_left - delta)
	_update_dash_visual()
	_damage_invulnerability_left = maxf(0.0, _damage_invulnerability_left - delta)
	_update_hurt_camera_shake(delta)
	if transitioning or tutorial_controls_locked or not current_area:
		GameAudio.stop_footsteps()
		_walk_velocity = Vector2.ZERO
		_pending_diagonal_facing = Vector2.ZERO
		return
	if _fishing_phase != FishingPhase.NONE:
		GameAudio.stop_footsteps()
		_advance_fishing(delta)
		return
	if _gather_target or not _gather_frames.is_empty():
		_advance_gather_action(delta)
		return
	var tutorial_moving := is_instance_valid(_tutorial_move_target)
	if not tutorial_moving and Input.is_action_just_pressed("attack"):
		attack()
	var direction := _read_move_direction()
	var target_speed := get_walk_speed()
	var remaining := INF
	if tutorial_moving:
		var offset := _tutorial_move_target.global_position - global_position
		remaining = maxf(0.0, offset.length() - _tutorial_stop_distance)
		direction = offset.normalized() if remaining > 0.0 else Vector2.ZERO
		target_speed = minf(target_speed * 0.8, sqrt(2.0 * move_braking * remaining))
	var brake_speed := get_walk_speed() * 0.6
	var was_running_fast := _walk_velocity.length_squared() > brake_speed * brake_speed
	if not direction.is_zero_approx():
		facing_direction = direction
	var braking := direction.is_zero_approx() or _walk_velocity.dot(direction) < 0.0
	if tutorial_moving and _walk_velocity.length_squared() > target_speed * target_speed:
		braking = true
	var acceleration := move_braking if braking else move_acceleration
	_walk_velocity = _walk_velocity.move_toward(direction * target_speed, acceleration * delta)
	var dashing := _dash_time_left > 0.0
	var movement := _dash_direction * dash_speed if dashing else _walk_velocity
	_update_movement_facing(_dash_direction if dashing else direction, delta, dashing)
	var knockback_step := Vector2.ZERO
	if _hurt_knockback_left > 0.0:
		var knockback_strength := hurt_knockback_force * (_hurt_knockback_left / hurt_knockback_duration)
		knockback_step = _hurt_knockback_velocity * knockback_strength * delta
		_hurt_knockback_left = maxf(0.0, _hurt_knockback_left - delta)
	var step := movement * delta
	if tutorial_moving:
		step = step.limit_length(remaining)
	var destination := global_position + step + knockback_step
	if movement_bounds.has_area():
		destination = destination.clamp(movement_bounds.position, movement_bounds.end)

	if destination.x < current_area.global_position.x:
		var neighbor := _neighbor_for_exit(current_area, "west", destination)
		if neighbor:
			await _transition_to_area(neighbor, "west", destination)
			return
		destination.x = current_area.global_position.x + 0.1
	elif destination.x > current_area.global_position.x + current_area.area_size.x:
		var neighbor := _neighbor_for_exit(current_area, "east", destination)
		if neighbor:
			await _transition_to_area(neighbor, "east", destination)
			return
		destination.x = current_area.global_position.x + current_area.area_size.x - 0.1

	if destination.y < current_area.global_position.y:
		var neighbor := _neighbor_for_exit(current_area, "north", destination)
		if neighbor:
			await _transition_to_area(neighbor, "north", destination)
			return
		destination.y = current_area.global_position.y + 0.1
	elif destination.y > current_area.global_position.y + current_area.area_size.y:
		var neighbor := _neighbor_for_exit(current_area, "south", destination)
		if neighbor:
			await _transition_to_area(neighbor, "south", destination)
			return
		destination.y = current_area.global_position.y + current_area.area_size.y - 0.1

	var previous_position := global_position
	global_position = _resolve_ground_collisions(destination)
	var motion := global_position - previous_position
	_update_depth_order()
	_update_shore_splash(motion)
	_update_footstep_audio(motion, dashing, delta)
	_update_movement_animation(delta, movement, motion, dashing)
	if dashing and motion.length_squared() > 0.01:
		_dash_afterimage_elapsed += delta
		if _dash_afterimage_elapsed >= dash_afterimage_interval:
			_dash_afterimage_elapsed = fmod(_dash_afterimage_elapsed, dash_afterimage_interval)
			_spawn_dash_afterimage()
			_spawn_movement_dust(motion.normalized(), PLAYER_MOVEMENT_FX.Dust.DASH_TRAIL)
	elif direction.is_zero_approx() and was_running_fast and _walk_velocity.length_squared() <= brake_speed * brake_speed and motion.dot(movement) > 0.0:
		_spawn_movement_dust(motion.normalized(), PLAYER_MOVEMENT_FX.Dust.BRAKE)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F10:
		if _debug_menu:
			_debug_menu.visible = not _debug_menu.visible
		get_viewport().set_input_as_handled()
		return
	if not event.is_pressed() or event.is_echo():
		return
	var key := event as InputEventKey
	var keycode := key.keycode if key else KEY_NONE
	var direction := Vector2.ZERO
	if keycode == KEY_D or event.is_action_pressed("ui_right"):
		direction = Vector2.RIGHT
	elif keycode == KEY_A or event.is_action_pressed("ui_left"):
		direction = Vector2.LEFT
	elif keycode == KEY_S or event.is_action_pressed("ui_down"):
		direction = Vector2.DOWN
	elif keycode == KEY_W or event.is_action_pressed("ui_up"):
		direction = Vector2.UP
	if direction != Vector2.ZERO:
		_move_press_order.erase(direction)
		_move_press_order.append(direction)

func _read_move_direction() -> Vector2:
	var horizontal := int(Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D)) - int(Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A))
	var vertical := int(Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S)) - int(Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W))
	return Vector2(horizontal, vertical).normalized()

func _update_movement_animation(delta: float, movement: Vector2, motion: Vector2, dashing: bool) -> void:
	if is_attacking:
		return
	if motion.length_squared() < 0.01 or motion.dot(movement) <= 0.0:
		_stop_run_animation()
		_advance_idle_animation(delta)
		return
	_stop_idle_animation()
	var frames := PLAYER_DOWN_RUN_FRAMES
	if _movement_animation_direction.x < 0.0:
		frames = PLAYER_LEFT_RUN_FRAMES
	elif _movement_animation_direction.x > 0.0:
		frames = PLAYER_RIGHT_RUN_FRAMES
	elif _movement_animation_direction.y < 0.0:
		frames = PLAYER_UP_RUN_FRAMES
	var pace := minf(motion.length() / (maxf(get_walk_speed(), 1.0) * delta), 1.0)
	if _advance_run_animation(delta * pace, frames) and not dashing:
		_spawn_movement_dust(motion.normalized(), PLAYER_MOVEMENT_FX.Dust.STEP)

func _update_movement_facing(direction: Vector2, delta: float, dashing: bool) -> void:
	var axes := direction.sign()
	if axes.x == 0.0 or axes.y == 0.0:
		_pending_diagonal_facing = Vector2.ZERO
		if axes != Vector2.ZERO:
			_movement_animation_direction = axes
		return

	var horizontal := Vector2(axes.x, 0.0)
	var vertical := Vector2(0.0, axes.y)
	if dashing:
		_pending_diagonal_facing = Vector2.ZERO
		_movement_animation_direction = horizontal if _movement_animation_direction.x != 0.0 else vertical
		return

	var horizontal_press := _move_press_order.find(horizontal)
	var vertical_press := _move_press_order.find(vertical)
	var preferred := horizontal if horizontal_press > vertical_press else vertical
	if horizontal_press == vertical_press and _movement_animation_direction == horizontal:
		preferred = horizontal
	if preferred == _movement_animation_direction:
		_pending_diagonal_facing = Vector2.ZERO
		return
	if preferred != _pending_diagonal_facing:
		_pending_diagonal_facing = preferred
		_diagonal_turn_time_left = DIAGONAL_TURN_DELAY
		return
	_diagonal_turn_time_left -= delta
	if _diagonal_turn_time_left <= 0.0:
		_movement_animation_direction = preferred
		_pending_diagonal_facing = Vector2.ZERO

func _spawn_movement_dust(heading: Vector2, kind: PLAYER_MOVEMENT_FX.Dust) -> void:
	if not movement_dust_enabled or not current_area:
		return
	var feet := global_position + PLAYER_FEET_OFFSET - Vector2(0.0, 7.0)
	if current_area.water_surface_at(global_position + PLAYER_FEET_OFFSET) == MapArea.WaterSurface.SHORE:
		return
	var dust_position := feet - heading * 12.0
	var tint := Color("d8c295ee")
	var ground := current_area.get_node_or_null("GroundArt") as TileMapLayer
	if ground and current_area.is_path_tile(ground.local_to_map(ground.to_local(feet))):
		tint = Color("ffdda5f7")
	PLAYER_MOVEMENT_FX.dust(current_area, dust_position, heading, z_index - 2, tint, kind)

func _update_shore_splash(motion: Vector2) -> void:
	var feet := global_position + PLAYER_FEET_OFFSET
	if current_area.water_surface_at(feet) != MapArea.WaterSurface.SHORE:
		_shore_step_distance = 0.0
		return
	if motion.length_squared() <= 0.01:
		return
	if _shore_step_distance == 0.0 or _shore_step_distance + motion.length() >= 58.0:
		PLAYER_MOVEMENT_FX.splash(current_area, feet, motion.normalized(), z_index + 1)
		_shore_step_distance = 0.01
	else:
		_shore_step_distance += motion.length()


func _update_footstep_audio(motion: Vector2, dashing: bool, delta: float) -> void:
	if not current_area or dashing or motion.length_squared() <= 0.01 or delta <= 0.0:
		GameAudio.stop_footsteps()
		return
	var speed_ratio := motion.length() / maxf(get_walk_speed() * delta, 1.0)
	var feet := global_position + PLAYER_FEET_OFFSET
	var surface: StringName = &"grass"
	if current_area.is_walkable_bridge_at(feet):
		surface = &"wood"
	else:
		var ground := current_area.get_node_or_null("GroundArt") as TileMapLayer
		var on_path := false
		if ground:
			var cell := ground.local_to_map(ground.to_local(feet))
			on_path = current_area.is_path_tile(cell)
		if on_path:
			surface = &"path"
		elif current_area.underground:
			surface = &"mud"
	GameAudio.update_footsteps(surface, true, speed_ratio)

func _physics_process(delta: float) -> void:
	_attack_recovery_left = maxf(0.0, _attack_recovery_left - delta)
	if is_attacking:
		_advance_swing(delta)
	_update_attack_cooldown_hud()


func _update_attack_cooldown_hud() -> void:
	if not is_instance_valid(player_hud):
		return
	player_hud.call("set_player_screen_position", get_global_transform_with_canvas().origin)
	var cooldown_length := maxf(attack_duration + attack_recovery_time, 0.001)
	var progress := 1.0 - _attack_recovery_left / cooldown_length
	if is_attacking:
		progress = attack_duration * clampf(_swing_progress, 0.0, 1.0) / cooldown_length
	player_hud.call("set_attack_cooldown_progress", progress)


func get_depth_sort_y() -> float:
	return global_position.y + PLAYER_SIZE.y * 0.5

func get_visual_size() -> Vector2:
	return PLAYER_SIZE

func _update_depth_order() -> void:
	var sort_y := get_depth_sort_y()
	var area := current_area if current_area else _area_at(global_position)
	if area:
		sort_y -= area.global_position.y
	z_index = clampi(roundi(sort_y / 8.0), 1, 256)

func _resolve_ground_collisions(destination: Vector2) -> Vector2:
	var motion := destination - global_position
	var feet := global_position + PLAYER_FEET_OFFSET
	var first_hit := 1.0
	var obstacle: HarvestableTree
	for tree: HarvestableTree in get_tree().get_nodes_in_group("solid_tree_obstacles"):
		if not current_area.is_ancestor_of(tree):
			continue
		var hit := tree.trunk_contact(feet, motion, tree_collision_radius)
		if hit < first_hit:
			first_hit = hit
			obstacle = tree
	if obstacle:
		var normal := (feet + motion * first_hit - obstacle.trunk_center()).normalized()
		var contact := global_position + motion * maxf(0.0, first_hit - 0.1 / motion.length())
		if not _ground_blocks_motion(global_position, contact):
			var slide_end := contact + (motion * (1.0 - first_hit)).slide(normal)
			if not _ground_blocks_motion(contact, slide_end):
				return slide_end
			return contact
	if not obstacle and not _ground_blocks_motion(global_position, destination, false):
		return destination
	var horizontal_step := Vector2(destination.x, global_position.y)
	var vertical_step := Vector2(global_position.x, destination.y)
	var horizontal_blocked := _ground_blocks_motion(global_position, horizontal_step)
	var vertical_blocked := _ground_blocks_motion(global_position, vertical_step)
	if not horizontal_blocked and not vertical_blocked:
		return horizontal_step if absf(destination.x - global_position.x) >= absf(destination.y - global_position.y) else vertical_step
	if not horizontal_blocked:
		return horizontal_step
	if not vertical_blocked:
		return vertical_step
	return global_position

func _ground_blocks_motion(from_position: Vector2, to_position: Vector2, check_trees := true) -> bool:
	var feet_from := from_position + PLAYER_FEET_OFFSET
	var feet_to := to_position + PLAYER_FEET_OFFSET
	var samples := ceili(feet_from.distance_to(feet_to) / 8.0)
	for step in range(1, samples + 1):
		var point := feet_from.lerp(feet_to, float(step) / samples)
		if current_area.water_surface_at(point) == MapArea.WaterSurface.DEEP:
			return true
	for tree in get_tree().get_nodes_in_group("solid_tree_obstacles"):
		if current_area.is_ancestor_of(tree) and tree.call("blocks_player_motion", feet_from, feet_to, tree_collision_radius):
			return true
	for node in get_tree().get_nodes_in_group("construction_obstacles"):
		var site := node as ConstructionSite
		var shape := feet_collision.shape as RectangleShape2D
		if not site or not shape:
			continue
		var feet_rect := feet_collision.global_transform * Rect2(-shape.size * 0.5, shape.size)
		var feet_offset := feet_rect.get_center() - global_position
		if site.blocks_player_motion(from_position + feet_offset, to_position + feet_offset, feet_rect.size * 0.5):
			return true
	return _tilemap_blocks_motion(from_position, to_position) or _furniture_blocks_motion(from_position, to_position)

func _tilemap_blocks_motion(from_position: Vector2, to_position: Vector2) -> bool:
	if not feet_collision.shape or from_position.is_equal_approx(to_position):
		return false
	var displacement := to_position - from_position
	var sample_count := maxi(1, ceili(displacement.length() / 8.0))
	var shape_origin := feet_collision.global_position + from_position - global_position
	for step in range(1, sample_count + 1):
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = feet_collision.shape
		query.transform = Transform2D(feet_collision.global_rotation, shape_origin + displacement * (float(step) / sample_count))
		query.collision_mask = 2
		query.collide_with_bodies = true
		query.collide_with_areas = false
		for hit in get_world_2d().direct_space_state.intersect_shape(query, 16):
			var collider := hit.get("collider") as TileMapLayer
			if collider and current_area and current_area.is_ancestor_of(collider):
				return true
	return false

func _furniture_blocks_motion(from_position: Vector2, to_position: Vector2) -> bool:
	if not feet_collision.shape or from_position.is_equal_approx(to_position):
		return false
	# Player movement sets position directly, so sweep the feet shape along the intended step.
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = feet_collision.shape
	query.transform = feet_collision.global_transform
	query.transform.origin += from_position - global_position
	query.motion = to_position - from_position
	query.collision_mask = FURNITURE_COLLISION_MASK
	var sweep := get_world_2d().direct_space_state.cast_motion(query)
	return not sweep.is_empty() and sweep[0] < 1.0

func _unhandled_input(event: InputEvent) -> void:
	if _respawn_pending or tutorial_controls_locked or is_instance_valid(_tutorial_move_target):
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_R:
		_handle_fishing_input()
		get_viewport().set_input_as_handled()
	elif _fishing_phase != FishingPhase.NONE:
		return
	elif event.keycode == KEY_SHIFT:
		_start_dash()
	elif event.keycode == KEY_M and minimap_view:
		open_full_map()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_I:
		var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
		if inventory:
			inventory.toggle_ui(minimap_view)
	elif event.keycode == KEY_E:
		_try_interact_with_nearby_object()
	elif event.keycode == KEY_F:
		_try_place_path_lights()
	elif event.keycode == KEY_G:
		_try_place_path_lights(true)

func _load_fishing_rod_progress() -> void:
	var progress := ConfigFile.new()
	if progress.load(WORLD_PROGRESS_PATH) == OK:
		has_fishing_rod = bool(progress.get_value("world", "fishing_rod_obtained", false))


func obtain_fishing_rod() -> bool:
	if has_fishing_rod:
		return false
	has_fishing_rod = true
	var progress := ConfigFile.new()
	progress.load(WORLD_PROGRESS_PATH)
	progress.set_value("world", "fishing_rod_obtained", true)
	var save_error := progress.save(WORLD_PROGRESS_PATH)
	if save_error != OK:
		push_error("Could not save fishing rod progress: %s" % save_error)
	show_game_tip_sequence_once(&"fishing_basics", "Fishing Basics", PackedStringArray([
		"You found a fishing rod. Stand near the lake and press R to cast your line.",
		"Wait for a bite, then press R again to reel in your catch. Moving while you wait will cancel the cast."
	]))
	return true


func _handle_fishing_input() -> void:
	if transitioning or not current_area or is_attacking or is_dashing() or _gather_target or not _gather_frames.is_empty():
		return
	if not has_fishing_rod:
		_notify_message("You need a fishing rod before you can fish.")
		return
	if _fishing_phase == FishingPhase.WAITING:
		if _fishing_elapsed >= FISHING_WAIT_TIME:
			var fishing_inventory := get_node_or_null("PlayerInventory") as PlayerInventory
			_fishing_result_tablet = fishing_inventory != null and not _fishing_tablet_caught and not fishing_inventory.has_item(FISHING_TABLET) and randf() < 0.5
			_fishing_phase = FishingPhase.REELING
			GameAudio.play_sfx(&"fishing_reel", -3.0)
			_fishing_elapsed = 0.0
			var reel_frames: Array[Texture2D] = SPECIAL_FRAMES.REEL if _fishing_result_tablet else SPECIAL_FRAMES.STICK_REEL
			_set_player_sprite_texture(reel_frames[0])
		return
	if _fishing_phase != FishingPhase.NONE:
		return
	var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
	if not inventory:
		return
	if not _is_near_fishing_water():
		_notify_message("Stand near the water to fish.")
		return
	_walk_velocity = Vector2.ZERO
	_pending_diagonal_facing = Vector2.ZERO
	_stop_run_animation()
	_stop_idle_animation()
	facing_direction = Vector2.DOWN
	_movement_animation_direction = Vector2.DOWN
	player_sprite.flip_h = false
	_fishing_phase = FishingPhase.CASTING
	GameAudio.play_sfx(&"fishing_cast", -2.0)
	_fishing_elapsed = 0.0
	_set_player_sprite_texture(SPECIAL_FRAMES.CAST[0])

func _is_near_fishing_water() -> bool:
	var feet := global_position + PLAYER_FEET_OFFSET
	for direction: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		for distance in range(32, 225, 32):
			var point := feet + direction * distance
			if current_area.water_surface_at(point) != MapArea.WaterSurface.DRY:
				return true
	return false

func _advance_fishing(delta: float) -> void:
	var previous_time := _fishing_elapsed
	_fishing_elapsed += delta
	var frame := floori(_fishing_elapsed / FISHING_FRAME_TIME)
	match _fishing_phase:
		FishingPhase.CASTING:
			if frame < SPECIAL_FRAMES.CAST.size():
				_set_player_sprite_texture(SPECIAL_FRAMES.CAST[frame])
			else:
				_fishing_phase = FishingPhase.WAITING
				GameAudio.play_sfx(&"fishing_water", -5.0)
				_fishing_elapsed = 0.0
				_set_player_sprite_texture(SPECIAL_FRAMES.WAIT[0])
		FishingPhase.WAITING:
			if not _read_move_direction().is_zero_approx():
				_cancel_fishing()
				return
			_set_player_sprite_texture(SPECIAL_FRAMES.WAIT[frame % SPECIAL_FRAMES.WAIT.size()])
			if previous_time < FISHING_WAIT_TIME and _fishing_elapsed >= FISHING_WAIT_TIME:
				_notify_message("A bite! Press R to reel in.")
		FishingPhase.REELING:
			var reel_frames: Array[Texture2D] = SPECIAL_FRAMES.REEL if _fishing_result_tablet else SPECIAL_FRAMES.STICK_REEL
			if frame < reel_frames.size():
				_set_player_sprite_texture(reel_frames[frame])
			else:
				var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
				if inventory:
					if _fishing_result_tablet:
						_fishing_tablet_caught = inventory.add_item(FISHING_TABLET, 1) > 0 or inventory.has_item(FISHING_TABLET)
					else:
						inventory.add_item(&"wood", 1)
				_cancel_fishing()

func _cancel_fishing() -> void:
	if _fishing_phase == FishingPhase.NONE:
		return
	_fishing_phase = FishingPhase.NONE
	_fishing_elapsed = 0.0
	_update_player_sprite()

func _try_interact_with_nearby_object() -> bool:
	if transitioning or not current_area or _respawn_pending or is_attacking or is_dashing() or _gather_target or not _gather_frames.is_empty():
		return false
	var nearest_station: Node2D
	var station_distance := INF
	for node in get_tree().get_nodes_in_group("construction_sites"):
		var site := node as ConstructionSite
		if site and site.is_player_nearby():
			var distance := global_position.distance_squared_to(site.get_deposit_position())
			if distance < station_distance:
				nearest_station = site
				station_distance = distance
	if nearest_station:
		for node in get_tree().get_nodes_in_group("e_interactables"):
			var bench := node as CraftingBench
			if bench and bench.is_player_nearby():
				var distance := global_position.distance_squared_to(bench.global_position)
				if distance < station_distance:
					nearest_station = bench
					station_distance = distance
		nearest_station.call("interact", self)
		return true

	var nearest_resource: Node2D
	var nearest_distance := INF
	var feet := global_position + PLAYER_FEET_OFFSET
	for node in get_tree().get_nodes_in_group("e_interactables"):
		if not (node is HarvestableTree or node is HarvestableRock):
			continue
		var resource := node as Node2D
		if not resource.is_visible_in_tree() or resource.is_queued_for_deletion():
			continue
		var tree := node as HarvestableTree
		if tree and not tree.can_approach_from(feet):
			continue
		var rock := node as HarvestableRock
		var distance := rock.interaction_distance(self) if rock else feet.distance_to(resource.global_position)
		if distance <= float(resource.get("interaction_range")) and distance < nearest_distance:
			nearest_resource = resource
			nearest_distance = distance
	if nearest_resource and can_collect_resources():
		return _start_gather_action(nearest_resource)

	for node in get_tree().get_nodes_in_group("e_interactables"):
		if node is HarvestableTree or node is HarvestableRock or node.has_method("is_in_front_of_player"):
			continue
		if node.has_method("is_player_nearby") and node.has_method("interact") and bool(node.call("is_player_nearby")):
			node.call("interact", self)
			return true
	return false

func add_light(amount: int = 1) -> void:
	if amount <= 0:
		return
	light_count += amount
	light_count_changed.emit(light_count)
	if player_hud:
		player_hud.call("set_lights", light_count)

func set_light_count(count: int) -> void:
	light_count = maxi(0, count)
	light_count_changed.emit(light_count)
	if player_hud:
		player_hud.call("set_lights", light_count)

func _build_debug_menu() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DebugMenuLayer"
	layer.layer = 22
	add_child(layer)
	var menu := DEBUG_MENU_SCRIPT.new()
	_debug_menu = menu
	layer.add_child(menu)
	menu.configure(self)


func set_debug_invincible(enabled: bool) -> void:
	_debug_invincible = enabled


func set_debug_sleep_frozen(enabled: bool) -> void:
	_debug_sleep_frozen = enabled
	_sleep_elapsed = 0.0


func debug_reveal_map() -> void:
	if is_instance_valid(minimap_view):
		var count := minimap_view.reveal_all_rooms()
		_notify_message("Map revealed: %d areas." % count, Color("b9fbc0"))


func debug_release_first_day() -> void:
	if is_instance_valid(_day_night_cycle):
		_day_night_cycle.release_first_day()
		_notify_message("Day / night cycle released.", Color("b9fbc0"))


func open_full_map() -> void:
	if not is_instance_valid(minimap_view) or transitioning:
		return
	if is_instance_valid(_debug_menu):
		_debug_menu.hide()
	var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
	if inventory and inventory.is_ui_visible():
		inventory.toggle_ui(minimap_view)
	minimap_view.open_full_map()


func _bind_base_progress() -> void:
	for node in get_tree().get_nodes_in_group("construction_sites"):
		var site := node as ConstructionSite
		if site and site.grants_player_levels:
			site.progress_changed.connect(_on_base_progress_changed)
			_on_base_progress_changed(site.get_stage_index())


func _on_base_progress_changed(stage_index: int) -> void:
	var new_level := mini(stage_index + 1, LEVEL_ATTACK.size())
	if new_level <= player_level:
		return
	var extra_health := LEVEL_HEALTH[new_level - 1] - health_max
	player_level = new_level
	attack_damage = LEVEL_ATTACK[player_level - 1]
	health_max = LEVEL_HEALTH[player_level - 1]
	set_health(health_current + extra_health)
	if player_hud:
		player_hud.call("set_level", player_level)
	_notify_message("Level %d reached" % player_level, Color("ffe0a2"))


func set_health(value: float) -> void:
	var was_above_half := health_current > health_max * 0.5
	health_current = clampf(value, 0.0, health_max)
	health_changed.emit(health_current, health_max)
	if player_hud:
		player_hud.call("set_health", health_current, health_max)
	if was_above_half and health_current <= health_max * 0.5:
		show_game_tip_once("health_half", "You Are Hurt", "Use healing herbs to stay alive.\n\nTIP\nEat flowers to fill up your health. If it runs out you’ll pass out and lose resources.")

func take_damage(amount: float, attacker_position: Vector2 = Vector2.INF) -> void:
	if _debug_invincible or transitioning or _respawn_pending or amount <= 0.0 or health_current <= 0.0 or _damage_invulnerability_left > 0.0:
		return
	if _dash_time_left > 0.0:
		return
	GameAudio.play_sfx(&"player_damage", -1.0)
	set_health(health_current - amount)
	_damage_invulnerability_left = damage_invulnerability_duration
	var push_direction := -facing_direction
	if attacker_position != Vector2.INF:
		var away_from_attacker := global_position - attacker_position
		if not away_from_attacker.is_zero_approx():
			push_direction = away_from_attacker.normalized()
	_hurt_knockback_velocity = push_direction.normalized()
	_hurt_knockback_left = hurt_knockback_duration
	_cancel_gather_action()
	_cancel_fishing()
	_play_hurt_flash()
	if health_current <= 0.0 and not _respawn_pending:
		_respawn_pending = true
		died.emit()
		_respawn_at_main_base.call_deferred(attacker_position != Vector2.INF)

func is_dashing() -> bool:
	return _dash_time_left > 0.0

func _update_dash_visual() -> void:
	if not player_sprite:
		return
	player_sprite.modulate.a = dash_sprite_opacity if is_dashing() else 1.0

func _play_hurt_flash() -> void:
	if not player_sprite:
		return
	if _hurt_flash_tween and _hurt_flash_tween.is_running():
		_hurt_flash_tween.kill()
	player_sprite.self_modulate = Color.WHITE
	_hurt_flash_tween = create_tween()
	_hurt_flash_tween.set_loops(3)
	_hurt_flash_tween.tween_property(player_sprite, "self_modulate", hurt_flash_color, hurt_flash_duration * 0.32)
	_hurt_flash_tween.tween_property(player_sprite, "self_modulate", Color.WHITE, hurt_flash_duration * 0.68)
	_hurt_camera_shake_left = hurt_camera_shake_duration

func _update_hurt_camera_shake(delta: float) -> void:
	if _hurt_camera_shake_left <= 0.0:
		return
	_hurt_camera_shake_left = maxf(0.0, _hurt_camera_shake_left - delta)
	var strength := hurt_camera_shake_strength * (_hurt_camera_shake_left / maxf(hurt_camera_shake_duration, 0.01))
	camera.offset = Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
	if _hurt_camera_shake_left <= 0.0:
		camera.offset = Vector2.ZERO

func preview_faint_sequence() -> void:
	if _respawn_pending or transitioning:
		return
	_respawn_pending = true
	_cancel_gather_action()
	await _respawn_at_main_base(false, true)


func _respawn_at_main_base(hit_by_attacker: bool, preview: bool = false) -> void:
	transitioning = true
	var lost_supplies := 0
	if not preview:
		var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
		if inventory:
			var loss := inventory.lose_third_on_faint(light_count)
			set_light_count(light_count - int(loss.lights))
			lost_supplies = int(loss.items) + int(loss.lights)
	_cancel_fishing()
	_walk_velocity = Vector2.ZERO
	is_attacking = false
	_swing_progress = -1.0
	_swing_frames = []
	_dash_time_left = 0.0
	_hurt_knockback_left = 0.0
	_hurt_camera_shake_left = 0.0
	camera.offset = Vector2.ZERO
	if _hurt_flash_tween and _hurt_flash_tween.is_running():
		_hurt_flash_tween.kill()
	player_sprite.self_modulate = Color.WHITE
	player_sprite.modulate.a = 1.0
	player_sprite.hide()
	var pause_menu := $PauseMenuLayer.get_child(0)
	pause_menu.set_process_input(false)

	var base := respawn_area_override if is_instance_valid(respawn_area_override) else null
	if not preview and not base:
		for node in get_tree().get_nodes_in_group("map_areas"):
			var area := node as MapArea
			if area and area.area_label.to_lower() == "main base":
				base = area
				break
	var location := current_area.area_label if current_area else "the wilds"
	var context := "A final blow brought you down in %s." % location if hit_by_attacker else "Your strength gave out in %s." % location
	if preview:
		context = "Your breath failed and you collapsed."
	elif base and base != current_area:
		context += " You wake up at %s." % base.area_label
	if not preview:
		if lost_supplies > 0:
			context += "\nLost %d supplies." % lost_supplies
		context += "\n\nDon’t give up yet. You can’t let your family’s deaths be for nothing.\nTablets are safe.\n\nTip:\nEat flowers to restore your health.\nEat mushrooms to restore your sleep."
	var overlay := FAINT_SEQUENCE.new()
	overlay.name = "FaintSequence"
	add_child(overlay)
	await overlay.play(PLAYER_DEATH_BREATHING_FRAMES, PLAYER_FAINTING_FRAMES, context, respawn_delay)

	fade.modulate.a = 1.0
	fade.get_parent().visible = true
	if base:
		movement_bounds = Rect2()
		current_area = base
		_set_active_area(base)
		var spawn := base.get_node_or_null("PlayerSpawn") as Node2D
		global_position = spawn.global_position if spawn else base.global_position + base.area_size * 0.5
		_set_camera_bounds(base)
		area_changed.emit(base)
	camera.reset_smoothing()
	_stop_run_animation()
	_stop_idle_animation()
	var sprite_offset := player_sprite.offset
	if base:
		facing_direction = Vector2.DOWN
		_movement_animation_direction = Vector2.DOWN
		player_sprite.flip_h = false
		player_sprite.offset = sprite_offset - Vector2(16, 0)
		_set_player_sprite_texture(SPECIAL_FRAMES.WAKE[0])
	else:
		_update_player_sprite()
	player_sprite.show()
	if not preview:
		set_health(health_max)
		set_sleep(sleep_max)
		_sleep_elapsed = 0.0
		_damage_invulnerability_left = damage_invulnerability_duration
	_update_depth_order()
	overlay.queue_free()
	await get_tree().process_frame
	var fade_out := create_tween()
	fade_out.tween_property(fade, "modulate:a", 0.0, transition_duration)
	await fade_out.finished
	fade.get_parent().visible = false
	if base:
		for frame in SPECIAL_FRAMES.WAKE:
			_set_player_sprite_texture(frame)
			await get_tree().create_timer(1.0 / 12.0, false).timeout
		player_sprite.offset = sprite_offset
		_update_player_sprite()
	pause_menu.set_process_input(true)
	transitioning = false
	_respawn_pending = false
	if not preview:
		respawned.emit()

func craft_resin_light() -> bool:
	if transitioning or _respawn_pending or health_current <= 0.0:
		return false
	var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
	if light_count < 1 or not inventory or not inventory.has_item(&"resin"):
		_notify_message("Crafting requires 1 Light and 1 Resin.")
		return false
	var product := inventory.get_item_definition(&"resin_light")
	var frees_slot := inventory.get_item_quantity(&"resin") == 1
	var fits_after_spending := product != null and frees_slot and inventory.get_item_quantity(&"resin_light") < product.max_carry_quantity
	if not inventory.can_add_item(&"resin_light", 1) and not fits_after_spending:
		_notify_message("Make room for a Resin Light.")
		return false
	if not inventory.remove_item(&"resin", 1):
		return false
	if inventory.add_item(&"resin_light", 1) != 1:
		inventory.add_item(&"resin", 1)
		return false
	set_light_count(light_count - 1)
	_notify_message("Resin Light crafted. Press G on a path.", Color("ffd092"))
	show_game_tip_once("resin_light_crafted", "A Stronger Light", "This resin-coated crystal lasts indefinitely and keeps monsters farther from the path.\n\nTIP\nUse Resin Lights at cave entrances and junctions you want to keep safe. They repel monsters over a wider area than normal lights and never burn out.")
	return true


func consume_inventory_item(item_id: StringName) -> bool:
	if transitioning or _respawn_pending or health_current <= 0.0:
		return false
	var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
	var item := inventory.get_item_definition(item_id) if inventory else null
	if not item or (item.restore_health <= 0.0 and item.restore_sleep <= 0.0):
		return false
	var health_gain := minf(item.restore_health, health_max - health_current)
	var sleep_gain := minf(item.restore_sleep, sleep_max - sleep_current)
	if is_zero_approx(health_gain) and is_zero_approx(sleep_gain):
		_notify_message("That stat is already full.")
		return false
	if not inventory.remove_item(item_id, 1):
		return false
	if item_id in [&"flower", &"forest_mushroom"]:
		GameAudio.play_sfx(&"plant_use", -12.0)
	if health_gain > 0.0:
		set_health(health_current + health_gain)
	if sleep_gain > 0.0:
		set_sleep(sleep_current + sleep_gain)
	var restored := "+%s Health" % String.num(health_gain, 2) if health_gain > 0.0 else "+%s Sleep" % String.num(sleep_gain, 2)
	_notify_message(restored, Color("b9fbc0"))
	return true


func _update_sleep_clock(delta: float) -> void:
	if _debug_sleep_frozen:
		return
	_sleep_elapsed += delta
	if _sleep_elapsed < SLEEP_INTERVAL:
		return
	var ticks := floori(_sleep_elapsed / SLEEP_INTERVAL)
	_sleep_elapsed -= ticks * SLEEP_INTERVAL
	set_sleep(sleep_current - ticks * SLEEP_LOSS)


func set_sleep(value: float) -> void:
	if _debug_sleep_frozen and value < sleep_current:
		return
	var was_above_half := sleep_current > sleep_max * 0.5
	sleep_current = clampf(value, 0.0, sleep_max)
	if sleep_current <= 0.0:
		_dash_time_left = 0.0
		_update_dash_visual()
		_walk_velocity = _walk_velocity.limit_length(get_walk_speed())
	sleep_changed.emit(sleep_current, sleep_max)
	if player_hud:
		player_hud.call("set_sleep", sleep_current, sleep_max)
	if was_above_half and sleep_current <= sleep_max * 0.5:
		show_game_tip_once("sleep_half", "You Are Getting Tired", "You are getting tired. Maybe a substance could keep you awake.\n\nTIP\nEat mushrooms to fill up your sleep. If it runs out you’ll become weak and slow.")


func get_walk_speed() -> float:
	return move_speed * exhausted_speed_multiplier if sleep_current <= 0.0 else move_speed

func _build_game_tip_window() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ProvisionalTipsLayer"
	layer.layer = 23
	add_child(layer)
	_game_tip_window = GAME_TIP_WINDOW.new()
	layer.add_child(_game_tip_window)

func show_game_tip_once(tip_id: String, title: String, body: String) -> void:
	_game_tip_window.enqueue(tip_id, title, body)

func show_game_tip_sequence_once(tip_id: String, title: String, steps: PackedStringArray) -> void:
	_game_tip_window.enqueue_steps(tip_id, title, steps)

func has_seen_game_tip(tip_id: String) -> bool:
	return _game_tip_window != null and _game_tip_window.has_seen_tip(tip_id)


func get_game_tip_history() -> Array[Dictionary]:
	return _game_tip_window.get_history()

func _try_place_path_lights(use_resin := false) -> void:
	if not current_area or transitioning or _respawn_pending:
		return
	var ground := current_area.get_node_or_null("GroundArt") as TileMapLayer
	if not ground:
		return
	var path_cell := ground.local_to_map(ground.to_local(global_position))
	var standing_on_cave_floor := current_area.underground and ground.get_cell_source_id(path_cell) >= 0 and current_area.water_surface_at(global_position) != MapArea.WaterSurface.DEEP
	if not current_area.is_path_tile(path_cell) and not standing_on_cave_floor:
		_notify_message("Stand on a Path tile to place lights.", Color("ffd166"))
		return
	if current_area.has_light_pair_for_path(path_cell):
		_notify_message("This path has already been lit.", Color("ffd166"))
		return
	var light_offsets := _path_light_offsets(path_cell)
	_place_path_lights(ground, path_cell, light_offsets, use_resin)


func _path_light_offsets(path_cell: Vector2i) -> Array[Vector2]:
	var has_up := current_area.is_path_tile(path_cell + Vector2i.UP)
	var has_right := current_area.is_path_tile(path_cell + Vector2i.RIGHT)
	var has_down := current_area.is_path_tile(path_cell + Vector2i.DOWN)
	var has_left := current_area.is_path_tile(path_cell + Vector2i.LEFT)
	var neighbor_count := int(has_up) + int(has_right) + int(has_down) + int(has_left)
	var light_offsets: Array[Vector2]
	if neighbor_count == 4:
		light_offsets = [Vector2(-1.25, -1.25), Vector2(1.25, -1.25), Vector2(1.25, 1.25), Vector2(-1.25, 1.25)]
	elif neighbor_count == 3:
		if not has_up:
			light_offsets = [Vector2.UP]
		elif not has_right:
			light_offsets = [Vector2.RIGHT]
		elif not has_down:
			light_offsets = [Vector2.DOWN]
		else:
			light_offsets = [Vector2.LEFT]
	else:
		var horizontal_neighbors := int(has_left) + int(has_right)
		var vertical_neighbors := int(has_up) + int(has_down)
		if horizontal_neighbors > vertical_neighbors:
			light_offsets = [Vector2.UP, Vector2.DOWN]
		else:
			light_offsets = [Vector2.LEFT, Vector2.RIGHT]
	return light_offsets


func _update_path_light_hint() -> void:
	if not player_hud:
		return
	var cost := 0
	if current_area and not transitioning and not _respawn_pending and not tutorial_controls_locked:
		var ground := current_area.get_node_or_null("GroundArt") as TileMapLayer
		if ground:
			var cell := ground.local_to_map(ground.to_local(global_position))
			if current_area.is_path_tile(cell) and not current_area.has_light_pair_for_path(cell):
				cost = _path_light_offsets(cell).size()
	player_hud.call("set_path_light_cost", cost)


func _place_path_lights(ground: TileMapLayer, path_cell: Vector2i, light_offsets: Array[Vector2], use_resin: bool) -> void:
	var cost := light_offsets.size()
	var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
	if use_resin:
		if not inventory or not inventory.has_item(&"resin_light", cost):
			_notify_message("This path requires %d Resin Light%s to light." % [cost, "s" if cost != 1 else ""], Color("ffadad"))
			return
	elif light_count < cost:
		_notify_message("This path requires %d light crystals to light." % cost, Color("ffadad"))
		return
	var container := current_area.get_light_container()
	if not container:
		return
	if use_resin:
		if not inventory.remove_item(&"resin_light", cost):
			return
	else:
		set_light_count(light_count - cost)
	var markers: Array[LightPlacementMarker] = []
	var tile_size := Vector2(ground.tile_set.tile_size)
	var path_center := ground.map_to_local(path_cell)
	for offset in light_offsets:
		var marker := LIGHT_MARKER_SCRIPT.new()
		marker.name = "PathLight"
		marker.position = path_center + offset * tile_size * 0.30
		marker.use_resin = use_resin
		marker.play_placement_fx = true
		marker.z_as_relative = false
		marker.z_index = clampi(roundi(current_area.to_local(container.to_global(marker.position)).y / 8.0), 1, 256)
		container.add_child(marker, true)
		markers.append(marker)
	current_area.mark_path_lit(path_cell, markers, use_resin)
	GameAudio.play_sfx(&"lights_placing", -3.0)
	if use_resin:
		show_game_tip_once("resin_light_crafted", "A Stronger Light", "This resin-coated crystal lasts indefinitely and keeps monsters farther from the path.\n\nTIP\nUse Resin Lights at cave entrances and junctions you want to keep safe. They repel monsters over a wider area than normal lights and never burn out.")
	else:
		show_game_tip_once("normal_path_light", "Light Keeps Monsters Away", "A light crystal has been stuck into the ground here. Its light will keep away monsters.\n\nTIP\nCollect light crystals by slaying monsters. You can light up paths by pressing F if you have enough light crystals.")
	# The placement effect and HUD update make the successful placement clear.

func _notify_message(message: String, tint: Color = Color("ffd166")) -> void:
	if player_hud and player_hud.has_method("notify_message"):
		player_hud.call("notify_message", message, tint)
	var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
	if inventory:
		inventory.set_feedback(message)

func _area_at(point: Vector2) -> MapArea:
	for node in get_tree().get_nodes_in_group("map_areas"):
		var area := node as MapArea
		if area and Rect2(area.global_position, area.area_size).has_point(point):
			return area
	return null

func get_path_exits(area: MapArea) -> Array[Dictionary]:
	var exits: Array[Dictionary] = []
	var bounds := Rect2(area.global_position, area.area_size)
	for side: String in ["east", "south", "west", "north"]:
		for center in area.get_pathway_centers(side):
			var crossing := Vector2.ZERO
			var heading := Vector2.ZERO
			match side:
				"east":
					crossing = Vector2(bounds.end.x, center)
					heading = Vector2.RIGHT
				"south":
					crossing = Vector2(center, bounds.end.y)
					heading = Vector2.DOWN
				"west":
					crossing = Vector2(bounds.position.x, center)
					heading = Vector2.LEFT
				"north":
					crossing = Vector2(center, bounds.position.y)
					heading = Vector2.UP
			var neighbor := _connected_exit_area(area, side, crossing)
			if neighbor:
				exits.append({"area": neighbor, "position": crossing, "heading": heading})
	return exits


func _neighbor_for_exit(area: MapArea, direction: String, crossing_point: Vector2) -> MapArea:
	if tutorial_exit_locked:
		if area.name == "Start" and direction != "east":
			show_game_tip_once("stay_on_east_path", "Something Compels You East", "Something compels you to keep going east. You can explore more later.")
		return null
	var neighbor := _connected_exit_area(area, direction, crossing_point)
	if neighbor:
		var resin_side := _resin_passage_side(area, direction, neighbor)
		if not resin_side.is_empty():
			var log_gate := _resin_passage_gate(resin_side, area, neighbor)
			if log_gate and not log_gate.passage_is_open():
				_show_blocked_resin_entry(resin_side, crossing_point)
				return null
		if not _ground_blocks_motion(global_position, crossing_point):
			return neighbor
	return null


func _resin_passage_side(area: MapArea, direction: String, neighbor: MapArea) -> String:
	if area.name == &"Resin":
		return direction
	if neighbor.name != &"Resin":
		return ""
	match direction:
		"north":
			return "south"
		"east":
			return "west"
		"south":
			return "north"
		"west":
			return "east"
	return ""


func _resin_passage_gate(side: String, area: MapArea, neighbor: MapArea) -> HarvestableTree:
	var resin := area if area.name == &"Resin" else neighbor
	if side == "east":
		var east_point := resin.global_position + Vector2(resin.area_size.x + 1.0, resin.area_size.y * 0.5)
		var east_area := _area_at(east_point)
		return east_area.get_node_or_null(^"ResinPassageLog") as HarvestableTree if east_area else null
	var gate_name := ""
	match side:
		"north":
			gate_name = "ResinPassageNorthLog"
		"south":
			gate_name = "ResinPassageSouthLog"
		"west":
			gate_name = "ResinPassageWestLog"
	return resin.get_node_or_null(NodePath(gate_name)) as HarvestableTree if not gate_name.is_empty() else null


func _show_blocked_resin_entry(side: String, crossing_point: Vector2) -> void:
	if _blocked_resin_notice_side == side:
		return
	_blocked_resin_notice_side = side
	_blocked_resin_notice_position = crossing_point
	_notify_message("Something is blocking the way, I should try from the other side...")


func _update_resin_notice_latch() -> void:
	if not _blocked_resin_notice_side.is_empty() and global_position.distance_to(_blocked_resin_notice_position) > 512.0:
		_blocked_resin_notice_side = ""


func _connected_exit_area(area: MapArea, direction: String, crossing_point: Vector2) -> MapArea:
	var own_centers := area.get_pathway_centers(direction)
	if own_centers.is_empty():
		return null

	var probe := crossing_point
	match direction:
		"north":
			probe.y = area.global_position.y - 1.0
		"east":
			probe.x = area.global_position.x + area.area_size.x + 1.0
		"south":
			probe.y = area.global_position.y + area.area_size.y + 1.0
		"west":
			probe.x = area.global_position.x - 1.0
	var neighbor := _area_at(probe)
	if not neighbor:
		return null

	var opposite_side := ""
	match direction:
		"north":
			opposite_side = "south"
		"east":
			opposite_side = "west"
		"south":
			opposite_side = "north"
		"west":
			opposite_side = "east"
	var neighbor_centers := neighbor.get_pathway_centers(opposite_side)
	var crossing_coordinate := crossing_point.x if direction == "north" or direction == "south" else crossing_point.y
	for own_center in own_centers:
		if absf(crossing_coordinate - own_center) > area.path_width * 0.5:
			continue
		for neighbor_center in neighbor_centers:
			if not is_equal_approx(own_center, neighbor_center):
				continue
			if absf(crossing_coordinate - neighbor_center) > neighbor.path_width * 0.5:
				continue
			var entry_feet := _entry_position(neighbor, direction, crossing_point) + PLAYER_FEET_OFFSET
			if neighbor.water_surface_at(entry_feet) != MapArea.WaterSurface.DEEP:
				return neighbor
	return null

func _transition_to_area(next_area: MapArea, exit_direction: String, crossing_point: Vector2) -> void:
	if current_area and current_area.name == &"Boss_Cave" and next_area.name != &"Boss_Cave":
		var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
		if not inventory or not inventory.has_item(&"friends_light"):
			_notify_message("You should bring the Boss Light with you.")
	GameAudio.stop_footsteps()
	transitioning = true
	var close_tween := create_tween()
	close_tween.tween_property(fade, "modulate:a", 1.0, transition_duration)
	await close_tween.finished

	_set_active_area(next_area)
	current_area = next_area
	global_position = _entry_position(next_area, exit_direction, crossing_point)
	_set_camera_bounds(next_area)
	await get_tree().process_frame

	var open_tween := create_tween()
	open_tween.tween_property(fade, "modulate:a", 0.0, transition_duration)
	await open_tween.finished
	area_changed.emit(next_area)
	transitioning = false

func _create_minimap() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HandDrawnMinimapLayer"
	canvas.layer = 5
	get_parent().add_child(canvas)
	minimap_view = MINIMAP_SCRIPT.new()
	minimap_view.name = "HandDrawnMinimap"
	canvas.add_child(minimap_view)
	minimap_view.call("configure", self, {
		"corner": minimap_corner,
		"offset": minimap_offset,
		"panel_size": minimap_panel_size,
		"map_scale": minimap_map_scale,
		"padding": minimap_padding,
		"room_gap": minimap_room_gap,
		"line_width": minimap_line_width,
		"line_wobble": minimap_line_wobble,
		"reveal_duration": minimap_reveal_duration,
		"show_area_names": minimap_show_area_names,
		"show_unknown_paths": minimap_show_unknown_paths,
		"handwritten_font": minimap_handwritten_font,
	})

func _create_player_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "PlayerHUDLayer"
	canvas.layer = 6
	get_parent().add_child(canvas)
	player_hud = Control.new()
	player_hud.name = "PlayerHUD"
	player_hud.set_script(PLAYER_HUD_SCRIPT)
	canvas.add_child(player_hud)
	player_hud.call("configure", player_hud_style, health_current, health_max, sleep_current, sleep_max, light_count)
	player_hud.call("set_level", player_level)
	player_hud.call("set_player_screen_position", get_global_transform_with_canvas().origin)
	_update_attack_cooldown_hud()
	var cycle := get_tree().get_first_node_in_group("day_night_cycle") as DayNightCycle
	if cycle:
		cycle.clock_changed.connect(Callable(player_hud, "set_world_time"))
		player_hud.call("set_world_time", cycle.hour, cycle.is_night, cycle.day_number, cycle.permanent_night)
	var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
	if inventory and not inventory.item_added.is_connected(_on_inventory_item_added):
		inventory.item_added.connect(_on_inventory_item_added)
	if inventory and not inventory.item_add_failed.is_connected(_on_inventory_item_add_failed):
		inventory.item_add_failed.connect(_on_inventory_item_add_failed)
	if inventory:
		inventory.inventory_changed.connect(_refresh_hud_resin_lights.bind(inventory))
		_refresh_hud_resin_lights(inventory)
	var controls_hint := Label.new()
	controls_hint.name = "ControlsHint"
	controls_hint.text = "WASD / Arrows: Move   •   Space: Attack   •   Shift: Dash   •   E: Interact   •   R: Fish / Reel   •   F: Normal Lights   •   G: Resin Lights   •   I: Inventory   •   M: Full Map"
	controls_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls_hint.offset_left = 20.0
	controls_hint.offset_top = -46.0
	controls_hint.offset_right = -20.0
	controls_hint.offset_bottom = -14.0
	controls_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls_hint.add_theme_font_size_override("font_size", 16)
	controls_hint.add_theme_color_override("font_color", Color("f4f0df"))
	controls_hint.add_theme_color_override("font_outline_color", Color("101923"))
	controls_hint.add_theme_constant_override("outline_size", 4)
	controls_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(controls_hint)

func _refresh_hud_resin_lights(inventory: PlayerInventory) -> void:
	if is_instance_valid(player_hud):
		player_hud.call("set_resin_lights", inventory.get_item_quantity(&"resin_light"))

func _on_inventory_item_added(item_id: StringName, quantity: int) -> void:
	GameAudio.play_item_pickup(item_id)
	if not player_hud:
		return
	var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
	var definition := inventory.get_item_definition(item_id) if inventory else null
	var display_name := definition.display_name if definition and not definition.display_name.is_empty() else String(item_id)
	var icon: Texture2D = definition.icon if definition else null
	var fallback_color := definition.world_color if definition else Color("d69a55")
	player_hud.call("notify_item", display_name, quantity, icon, fallback_color)

func _on_inventory_item_add_failed(item_id: StringName, _quantity: int) -> void:
	var inventory := get_node_or_null("PlayerInventory") as PlayerInventory
	var definition: ItemDefinition = inventory.get_item_definition(item_id) if inventory else null
	var item_name := definition.display_name if definition else String(item_id)
	_notify_message("Can't carry more %s. Inventory full or item limit reached." % item_name, Color("ffadad"))

func _entry_position(area: MapArea, exit_direction: String, crossing_point: Vector2) -> Vector2:
	if exit_direction == "south":
		var north_arrival := area.get_node_or_null(^"NorthArrival") as Marker2D
		if north_arrival:
			return north_arrival.global_position
	match exit_direction:
		"north":
			return Vector2(_closest_pathway_center(area, "south", crossing_point.x), area.global_position.y + area.area_size.y - 96.0)
		"east":
			return Vector2(area.global_position.x + 96.0, _closest_pathway_center(area, "west", crossing_point.y))
		"south":
			return Vector2(_closest_pathway_center(area, "north", crossing_point.x), area.global_position.y + 96.0)
		"west":
			return Vector2(area.global_position.x + area.area_size.x - 96.0, _closest_pathway_center(area, "east", crossing_point.y))
	return area.global_position + area.area_size * 0.5

func _closest_pathway_center(area: MapArea, side: String, coordinate: float) -> float:
	var centers := area.get_pathway_centers(side)
	var closest_center := coordinate
	var closest_distance := INF
	for center in centers:
		var distance := absf(center - coordinate)
		if distance < closest_distance:
			closest_distance = distance
			closest_center = center
	return closest_center

func _set_active_area(active_area: MapArea) -> void:
	if is_instance_valid(_day_night_cycle):
		_day_night_cycle.set_underground(active_area.underground)
	for node in get_tree().get_nodes_in_group("map_areas"):
		var area := node as MapArea
		if area:
			area.visible = area == active_area

func _set_camera_bounds(area: MapArea) -> void:
	if _camera_area != area:
		if is_instance_valid(_camera_area):
			_camera_area.layout_changed.disconnect(_refresh_camera_bounds)
		_camera_area = area
		_camera_area.layout_changed.connect(_refresh_camera_bounds)
	_refresh_camera_bounds()

func _refresh_camera_bounds() -> void:
	var bounds := Rect2(_camera_area.global_position, _camera_area.area_size)
	camera.limit_left = floori(bounds.position.x)
	camera.limit_top = floori(bounds.position.y)
	camera.limit_right = ceili(bounds.end.x)
	camera.limit_bottom = ceili(bounds.end.y)

func _update_eye_glow(delta: float) -> void:
	if not _eye_glow_material:
		return
	_eye_glow_time += delta
	var target_level := _night_glow_amount()
	_eye_glow_level = move_toward(_eye_glow_level, target_level, eye_glow_transition_speed * delta)
	var pulse := 0.96 + 0.04 * sin(_eye_glow_time * 2.2)
	_eye_glow_material.set_shader_parameter("glow_color", eye_glow_color)
	_eye_glow_material.set_shader_parameter("night_strength", _eye_glow_level * eye_glow_intensity * pulse)
	_eye_glow_material.set_shader_parameter("sword_color", sword_glow_color)
	_eye_glow_material.set_shader_parameter("sword_radius", sword_glow_radius)
	var swing_pulse := 0.55 + 0.45 * sin(clampf(_swing_progress, 0.0, 1.0) * PI) if is_attacking else 0.0
	_eye_glow_material.set_shader_parameter("sword_strength", sword_glow_intensity * swing_pulse)
	var body_pulse := player_color_pulse_strength * (0.5 + 0.5 * sin(_eye_glow_time * 4.2))
	_eye_glow_material.set_shader_parameter("body_pulse", body_pulse)

func _set_player_sprite_texture(texture: Texture2D) -> void:
	if not player_sprite:
		return
	player_sprite.texture = texture
	player_sprite.offset.y = _attack_frame_offset(texture)
	if _eye_glow_material and texture:
		_eye_glow_material.set_shader_parameter("sprite_texture", texture)
		_eye_glow_material.set_shader_parameter("sprite_pixel_size", Vector2.ONE / Vector2(texture.get_size()))


func _attack_frame_offset(texture: Texture2D) -> float:
	if not texture:
		return 0.0
	return float(PLAYER_ATTACK_GROUND_OFFSETS.get(texture.resource_path.get_file(), 0.0))

func _night_glow_amount() -> float:
	if current_area and current_area.underground:
		return 1.0
	if not is_instance_valid(_day_night_cycle):
		return 0.0
	if _day_night_cycle.permanent_night:
		return 1.0
	var hour := _day_night_cycle.hour
	if hour >= 20.0 or hour < 5.0:
		return 1.0
	if hour >= 18.5:
		return smoothstep(18.5, 20.0, hour)
	if hour < 6.25:
		return 1.0 - smoothstep(5.0, 6.25, hour)
	return 0.0

func _update_player_sprite() -> void:
	if not player_sprite:
		return
	var frames := _idle_frames_for_facing()
	player_sprite.flip_h = false
	if not frames.is_empty():
		_set_player_sprite_texture(frames[0])
	elif absf(facing_direction.x) > absf(facing_direction.y):
		_set_player_sprite_texture(PLAYER_SIDE_TEXTURE)
		player_sprite.flip_h = facing_direction.x < 0.0
	else:
		_set_player_sprite_texture(PLAYER_BACK_TEXTURE if facing_direction.y < 0.0 else PLAYER_FRONT_TEXTURE)

func _idle_frames_for_facing() -> Array[Texture2D]:
	if _movement_animation_direction.x != 0.0:
		return PLAYER_IDLE_LEFT_FRAMES if _movement_animation_direction.x < 0.0 else PLAYER_IDLE_RIGHT_FRAMES
	return PLAYER_IDLE_BACK_FRAMES if _movement_animation_direction.y < 0.0 else PLAYER_IDLE_FRONT_FRAMES

func _advance_idle_animation(delta: float) -> void:
	if not player_sprite:
		return
	var frames := _idle_frames_for_facing()
	if frames.is_empty():
		_update_player_sprite()
		return
	if not _idle_animation_active or _idle_animation_frames != frames:
		_idle_animation_active = true
		_idle_animation_frames = frames
		_idle_animation_elapsed = 0.0
		_idle_animation_frame = 0
	else:
		_idle_animation_elapsed += delta
		var frame_duration := 1.0 / maxf(idle_animation_fps, 1.0)
		if _idle_animation_elapsed >= frame_duration:
			var frames_to_advance := int(_idle_animation_elapsed / frame_duration)
			_idle_animation_elapsed = fmod(_idle_animation_elapsed, frame_duration)
			_idle_animation_frame = (_idle_animation_frame + frames_to_advance) % frames.size()
	_set_player_sprite_texture(frames[_idle_animation_frame])
	player_sprite.flip_h = false

func _stop_idle_animation() -> void:
	_idle_animation_active = false
	_idle_animation_frames = []
	_idle_animation_elapsed = 0.0
	_idle_animation_frame = 0

func _advance_run_animation(delta: float, frames: Array[Texture2D]) -> bool:
	_run_animation_elapsed += delta
	var frame_duration := 1.0 / maxf(left_run_fps, 1.0)
	var frames_to_advance := floori(_run_animation_elapsed / frame_duration)
	var frames_per_step := maxi(1, floori(frames.size() * 0.5))
	var stepped := not _run_animation_active or frames_to_advance >= frames_per_step - (_run_animation_frame % frames_per_step)
	_run_animation_active = true
	if frames_to_advance > 0:
		_run_animation_elapsed = fmod(_run_animation_elapsed, frame_duration)
		_run_animation_frame = (_run_animation_frame + frames_to_advance) % frames.size()
	_set_player_sprite_texture(frames[_run_animation_frame % frames.size()])
	player_sprite.flip_h = false
	return stepped

func _stop_run_animation() -> void:
	_run_animation_active = false
	_run_animation_elapsed = 0.0
	_run_animation_frame = 0

func attack(aim_override := Vector2.ZERO) -> void:
	if is_attacking or _attack_recovery_left > 0.0 or transitioning or tutorial_controls_locked or _respawn_pending or _fishing_phase != FishingPhase.NONE or _gather_target or not _gather_frames.is_empty():
		return
	var movement_input := _read_move_direction()
	var running := not movement_input.is_zero_approx() or is_dashing()
	is_attacking = true
	if is_instance_valid(player_hud):
		player_hud.call("set_attack_cooldown_progress", 0.0)
	GameAudio.play_sfx(&"sword_attack", -3.0)
	_swing_direction = facing_direction.normalized()
	if is_dashing():
		_swing_direction = _dash_direction
	elif not movement_input.is_zero_approx():
		_swing_direction = movement_input
	if not aim_override.is_zero_approx():
		_swing_direction = aim_override.normalized()
	_swing_progress = 0.0
	_swing_frames = _attack_frames_for_direction(_swing_direction, running)
	player_sprite.flip_h = false
	_set_player_sprite_texture(_swing_frames[0])
	_hit_targets.clear()
	queue_redraw()


func _attack_frames_for_direction(direction: Vector2, running: bool) -> Array[Texture2D]:
	var horizontal := absf(direction.x) > absf(direction.y)
	if is_equal_approx(absf(direction.x), absf(direction.y)):
		horizontal = direction.x * _movement_animation_direction.x > 0.0
	if horizontal:
		if direction.x < 0.0:
			return PLAYER_RUN_ATTACK_LEFT_FRAMES if running else PLAYER_ATTACK_LEFT_FRAMES
		return PLAYER_RUN_ATTACK_RIGHT_FRAMES if running else PLAYER_ATTACK_RIGHT_FRAMES
	if direction.y < 0.0:
		return PLAYER_RUN_ATTACK_BACK_FRAMES if running else PLAYER_ATTACK_BACK_FRAMES
	return PLAYER_RUN_ATTACK_FRONT_FRAMES if running else PLAYER_ATTACK_FRONT_FRAMES


func can_collect_resources() -> bool:
	return not current_area or current_area.resource_collection_enabled


func get_gathering_feet_position() -> Vector2:
	return global_position + PLAYER_FEET_OFFSET


func _start_gather_action(target: Node2D) -> bool:
	if not can_collect_resources():
		return false
	var tree := target as HarvestableTree
	var rock := target as HarvestableRock
	if rock and not rock.shore_landward_direction.is_zero_approx():
		# Dig from the bank instead of walking to a mining pose in the water.
		var feet := get_gathering_feet_position()
		if rock.interaction_distance(self) > rock.interaction_range or current_area.water_surface_at(feet) == MapArea.WaterSurface.DEEP:
			return false
		var toward_clay := signf(rock.global_position.x - feet.x)
		_gather_facing = Vector2.LEFT if toward_clay < 0.0 or (toward_clay == 0.0 and facing_direction.x < 0.0) else Vector2.RIGHT
		_gather_target = rock
		_walk_velocity = Vector2.ZERO
		_pending_diagonal_facing = Vector2.ZERO
		_begin_gather_swing()
		return true
	if tree and not tree.passage_cut_side.is_zero_approx():
		_gather_facing = -tree.passage_cut_side
		var previous_facing := facing_direction
		facing_direction = _gather_facing
		if not tree.is_in_front_of_player(self):
			facing_direction = previous_facing
			return false
		_gather_target = tree
		_walk_velocity = Vector2.ZERO
		_begin_gather_swing()
		return true
	var resource_position := target.global_position
	var side_distance := 86.0
	var ground_offset := 0.0
	if tree:
		side_distance = maxf(side_distance, tree.trunk_radius() + tree_collision_radius + absf(tree.trunk_collision_offset.x) + 10.0)
	elif rock:
		ground_offset = clampf(rock.art_height * 0.35, 18.0, 54.0)
	var stand_height := resource_position.y + ground_offset - PLAYER_FEET_OFFSET.y
	var preferred_side := -1.0 if global_position.x <= resource_position.x else 1.0
	for side: float in [preferred_side, -preferred_side]:
		var stand := Vector2(resource_position.x + side * side_distance, stand_height)
		var interaction_point := stand + PLAYER_FEET_OFFSET if tree else stand
		if interaction_point.distance_to(resource_position) > float(target.get("interaction_range")):
			continue
		if not Rect2(current_area.global_position, current_area.area_size).has_point(stand):
			continue
		var route := _route_to_gather_position(stand)
		if route.is_empty():
			continue
		_gather_target = target
		_gather_waypoints = route
		_gather_facing = Vector2(-side, 0.0)
		_walk_velocity = Vector2.ZERO
		_pending_diagonal_facing = Vector2.ZERO
		return true
	_notify_message("There is no room to reach the side.")
	return false


func _route_to_gather_position(stand: Vector2) -> Array[Vector2]:
	if _is_gather_leg_clear(global_position, stand):
		return [stand]
	for corner: Vector2 in [Vector2(stand.x, global_position.y), Vector2(global_position.x, stand.y)]:
		if _is_gather_leg_clear(global_position, corner) and _is_gather_leg_clear(corner, stand):
			return [corner, stand]
	return []


func _is_gather_leg_clear(from: Vector2, to: Vector2) -> bool:
	var samples := maxi(1, ceili(from.distance_to(to) / 12.0))
	var previous := from
	for index in range(1, samples + 1):
		var next := from.lerp(to, float(index) / float(samples))
		if _ground_blocks_motion(previous, next):
			return false
		previous = next
	return true


func _advance_gather_action(delta: float) -> void:
	if not _gather_hit and (not is_instance_valid(_gather_target) or not _gather_target.is_visible_in_tree() or _gather_target.is_queued_for_deletion()):
		GameAudio.stop_footsteps()
		_cancel_gather_action()
		return
	if not _gather_waypoints.is_empty():
		var previous := global_position
		var waypoint := _gather_waypoints[0]
		var step := previous.move_toward(waypoint, GATHER_WALK_SPEED * delta)
		global_position = _resolve_ground_collisions(step)
		var motion := global_position - previous
		_update_depth_order()
		_update_shore_splash(motion)
		_update_footstep_audio(motion, false, delta)
		if global_position.distance_squared_to(waypoint) <= 0.04:
			_gather_waypoints.pop_front()
			if _gather_waypoints.is_empty():
				GameAudio.stop_footsteps()
				_begin_gather_swing()
			return
		if motion.length_squared() <= 0.0001:
			GameAudio.stop_footsteps()
			_cancel_gather_action()
			return
		facing_direction = motion.normalized()
		_update_movement_facing(facing_direction, delta, false)
		_update_movement_animation(delta, facing_direction, motion, false)
		return

	GameAudio.stop_footsteps()
	_gather_elapsed += delta
	var frame := floori(_gather_elapsed * _gather_fps)
	if not _gather_hit and frame >= GATHER_IMPACT_FRAME:
		_gather_hit = true
		if _gather_target is HarvestableRock:
			var sound_id: StringName = &"clay_collect" if _gather_target.yield_item_id == &"clay" else &"mining"
			GameAudio.play_sfx(sound_id, -7.0)
		else:
			GameAudio.play_sfx(&"wood_chopping", -6.0)
		_gather_target.call("interact", self)
	if frame >= _gather_frames.size():
		_cancel_gather_action()
		return
	_set_player_sprite_texture(_gather_frames[frame])


func _begin_gather_swing() -> void:
	facing_direction = _gather_facing
	_movement_animation_direction = _gather_facing
	var left := _gather_facing.x < 0.0
	if _gather_target is HarvestableRock:
		_gather_frames = PLAYER_MINING_LEFT_FRAMES if left else PLAYER_MINING_RIGHT_FRAMES
		_gather_fps = mining_animation_fps
	else:
		_gather_frames = PLAYER_TREE_CHOP_LEFT_FRAMES if left else PLAYER_TREE_CHOP_RIGHT_FRAMES
		_gather_fps = tree_chop_animation_fps
	_stop_run_animation()
	_stop_idle_animation()
	# Keep the chopping/mining pose in front of the resource being worked.
	if is_instance_valid(_gather_target):
		z_index = maxi(z_index, _gather_target.z_index + 2)
	player_sprite.flip_h = false
	_set_player_sprite_texture(_gather_frames[0])


func _cancel_gather_action() -> void:
	_gather_target = null
	_gather_waypoints.clear()
	_gather_frames = []
	_gather_elapsed = 0.0
	_gather_hit = false
	_update_depth_order()


func _advance_swing(delta: float) -> void:
	if transitioning or _swing_progress >= 1.0:
		is_attacking = false
		_attack_recovery_left = attack_recovery_time
		_swing_progress = -1.0
		_update_player_sprite()
		queue_redraw()
		return
	var next_progress := minf(1.0, _swing_progress + delta / attack_duration)
	# Sample the swept blade so a target cannot slip between physics ticks.
	var swing_distance := deg_to_rad(attack_arc_degrees) * (attack_reach * 0.82 + 22.0)
	var samples := maxi(1, ceili((next_progress - _swing_progress) * swing_distance / (BLADE_WIDTH * 0.5)))
	for index in range(samples + 1):
		var progress := lerpf(_swing_progress, next_progress, float(index) / float(samples))
		_apply_sword_hit(progress)
	_swing_progress = next_progress
	var frame_index := mini(floori(_swing_progress * _swing_frames.size()), _swing_frames.size() - 1)
	_set_player_sprite_texture(_swing_frames[frame_index])
	player_sprite.flip_h = false
	queue_redraw()


func _blade_angle(progress: float) -> float:
	return _swing_direction.angle() + deg_to_rad(attack_arc_degrees) * (progress - 0.5)


func _blade_radius(progress: float) -> float:
	return attack_reach * (0.74 + 0.08 * sin(progress * PI))


func _blade_segment(progress: float) -> PackedVector2Array:
	var pivot := _swing_direction * BLADE_PIVOT_DISTANCE
	var heading := Vector2.from_angle(_blade_angle(progress))
	var radius := _blade_radius(progress)
	return PackedVector2Array([pivot + heading * (radius - 18.0), pivot + heading * (radius + 22.0)])


func _apply_sword_hit(progress: float) -> void:
	var blade := _blade_segment(progress)
	var start := to_global(blade[0])
	var end := to_global(blade[1])
	_sword_hit_shape.height = start.distance_to(end) + BLADE_WIDTH
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _sword_hit_shape
	query.transform = Transform2D((end - start).angle() - PI * 0.5, (start + end) * 0.5)
	query.collision_mask = 2 | 4
	query.collide_with_bodies = true
	query.collide_with_areas = false
	for result in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var body := result.get("collider") as Node2D
		if not body:
			continue
		var target_id := body.get_instance_id()
		if _hit_targets.has(target_id):
			continue
		if body.is_in_group("boss_main_body"):
			_hit_targets[target_id] = true
			var boss := body.get_parent()
			if boss and boss.has_method("notify_main_body_hit_attempt"):
				boss.call("notify_main_body_hit_attempt")
			continue
		if not body.is_in_group("monsters") or not body.has_method("take_damage"):
			continue
		_hit_targets[target_id] = true
		body.call("take_damage", attack_damage, global_position)

func move_toward_for_tutorial(target: Node2D, stop_distance: float) -> void:
	_tutorial_move_target = target
	_tutorial_stop_distance = stop_distance


func stop_moving_for_tutorial() -> void:
	if not is_instance_valid(_tutorial_move_target):
		return
	_tutorial_move_target = null
	_walk_velocity = Vector2.ZERO
	_stop_run_animation()
	_update_player_sprite()


func dash_for_tutorial(fallback_direction: Vector2) -> void:
	_dash_cooldown_left = 0.0
	_dash_time_left = 0.0
	_start_dash(fallback_direction)


func _start_dash(fallback_direction := Vector2.ZERO) -> void:
	if _dash_cooldown_left > 0.0 or _dash_time_left > 0.0 or transitioning or tutorial_controls_locked or _respawn_pending or _gather_target or not _gather_frames.is_empty():
		return
	if sleep_current <= 0.0:
		_notify_message("You are too tired to dash!")
		return
	var input_direction := _read_move_direction()
	if input_direction.is_zero_approx():
		input_direction = fallback_direction
	_dash_direction = input_direction if not input_direction.is_zero_approx() else facing_direction
	_dash_time_left = dash_duration
	GameAudio.play_sfx(&"dash", -4.0)
	_update_dash_visual()
	_dash_cooldown_left = dash_cooldown
	_dash_afterimage_elapsed = dash_afterimage_interval
	queue_redraw()
	_spawn_movement_dust(_dash_direction, PLAYER_MOVEMENT_FX.Dust.DASH_START)


func _spawn_dash_afterimage() -> void:
	if not player_sprite.texture:
		return
	var afterimage := Sprite2D.new()
	afterimage.texture = player_sprite.texture
	afterimage.flip_h = player_sprite.flip_h
	afterimage.centered = player_sprite.centered
	afterimage.offset = player_sprite.offset
	afterimage.scale = player_sprite.scale
	afterimage.rotation = player_sprite.global_rotation
	afterimage.global_position = player_sprite.global_position
	afterimage.z_as_relative = false
	afterimage.z_index = z_index - 1
	afterimage.self_modulate = Color(0.55, 0.82, 1.0, dash_afterimage_opacity)
	afterimage.texture_filter = player_sprite.texture_filter
	afterimage.material = null
	get_tree().current_scene.add_child(afterimage)
	var fade_tween := afterimage.create_tween()
	fade_tween.tween_property(afterimage, "self_modulate:a", 0.0, dash_afterimage_duration)
	fade_tween.tween_callback(afterimage.queue_free)

func _on_hitbox_body_entered(_body: Node2D) -> void:
	# The old rectangular Area2D is kept disabled for existing player scenes.
	pass
