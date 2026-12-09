extends Node2D

const PLAYER := preload("res://template_player.gd")
const TRANSITION_DURATION := 0.64

var _player: PLAYER
var _camera: Camera2D
var _previous_camera: Camera2D
var _origin := Vector2.ZERO
var _original_zoom := Vector2.ONE
var _focus := Vector2.ZERO
var _focused_zoom := Vector2.ONE
var _previous_lock := false
var _hud_visibility: Dictionary[CanvasLayer, bool] = {}
var _bars: Array[ColorRect] = []


func _ready() -> void:
	_camera = Camera2D.new()
	_camera.enabled = false
	add_child(_camera)

	var letterbox := CanvasLayer.new()
	letterbox.layer = 9
	add_child(letterbox)
	for is_top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color("101016")
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		if not is_top:
			bar.anchor_top = 1.0
			bar.anchor_bottom = 1.0
		letterbox.add_child(bar)
		_bars.append(bar)
	_set_bars(0.0)


func begin(player: PLAYER, focus: Vector2) -> void:
	if not is_instance_valid(player) or player.transitioning:
		return
	var current := get_viewport().get_camera_2d()
	if current == null:
		return

	_player = player
	_previous_camera = current
	_origin = current.get_screen_center_position()
	_original_zoom = current.zoom
	_focus = focus
	_focused_zoom = _original_zoom * 1.10
	_previous_lock = player.tutorial_controls_locked
	player.tutorial_controls_locked = true
	for control in [player.player_hud, player.minimap_view]:
		if is_instance_valid(control):
			var hud := control.get_parent() as CanvasLayer
			if hud and not _hud_visibility.has(hud):
				_hud_visibility[hud] = hud.visible
				hud.hide()
	_camera.global_position = _origin
	_camera.zoom = _original_zoom
	_camera.enabled = true
	_camera.make_current()


func frame_in(progress: float) -> void:
	_set_frame(smoothstep(0.0, 1.0, progress))
	_rumble(progress * 0.64, sin(progress * PI * 0.5) * 2.5)


func shake(progress: float) -> void:
	if not is_instance_valid(_previous_camera):
		return
	var strength := lerpf(14.0, 2.0, progress)
	strength *= 0.8 + 0.2 * sin(progress * TAU * 2.0)
	_rumble(0.64 + progress * 1.85, strength)


func frame_out(progress: float) -> void:
	_set_frame(1.0 - smoothstep(0.0, 1.0, progress))
	_rumble(2.49 + progress * TRANSITION_DURATION, (1.0 - progress) * 2.0)


func _set_frame(amount: float) -> void:
	if not is_instance_valid(_previous_camera):
		return
	_camera.global_position = _origin.lerp(_focus, amount)
	_camera.zoom = _original_zoom.lerp(_focused_zoom, amount)
	_set_bars(amount)


func _rumble(time: float, intensity: float) -> void:
	if is_instance_valid(_previous_camera):
		_camera.offset = Vector2(
			sin(time * 73.0) * 0.52 + sin(time * 37.0) * 0.24,
			sin(time * 89.0) * 0.58 - cos(time * 31.0) * 0.32
		) * intensity


func _set_bars(amount: float) -> void:
	var height := get_viewport_rect().size.y * 0.085 * amount
	_bars[0].offset_bottom = height
	_bars[1].offset_top = -height


func finish() -> void:
	if is_instance_valid(_player):
		_player.tutorial_controls_locked = _previous_lock
	for hud in _hud_visibility:
		if is_instance_valid(hud):
			hud.visible = _hud_visibility[hud]
	_hud_visibility.clear()
	if is_instance_valid(_previous_camera) and is_instance_valid(_camera) and _camera.is_current():
		_previous_camera.make_current()
	if is_instance_valid(_camera):
		_camera.enabled = false
		_camera.offset = Vector2.ZERO
	if _bars.size() == 2 and is_instance_valid(_bars[0]) and is_inside_tree():
		_set_bars(0.0)
	_previous_camera = null
	_player = null
