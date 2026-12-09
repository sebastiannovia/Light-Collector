extends CanvasLayer

const OPENING_PANELS: Array[Texture2D] = [
	preload("res://comics/start_comic_panel_1.png"),
	preload("res://comics/start_comic_panel_2.png"),
	preload("res://comics/start_comic_panel_3.png"),
]
const BOSS_PANELS: Array[Texture2D] = [
	preload("res://comics/boss_comic_panel_1.png"),
	preload("res://comics/boss_comic_panel_2.png"),
	preload("res://comics/boss_comic_panel_3.png"),
	preload("res://comics/boss_comic_panel_4.png"),
	preload("res://comics/boss_comic_panel_5.png"),
]

const FADE_IN_TIME := 0.65
const PANEL_HOLD_TIME := 2.0

var _screen: Control
var _panel_stack: Control
var _current_panel: TextureRect
var _skip_hint: Label
var _counter: Label
var _panels: Array[Texture2D] = []
var _panel_layers: Array[TextureRect] = []
var _sequence_name := ""
var _panel_index := 0
var _phase := 0
var _phase_time := 0.0
var _playing := false
var _was_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	add_to_group("comic_sequence")
	_build_overlay()
	visible = false


func _build_overlay() -> void:
	_screen = Control.new()
	_screen.name = "ComicOverlay"
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_screen)

	var background := ColorRect.new()
	background.name = "Background"
	background.color = Color("090b13")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(background)

	_panel_stack = Control.new()
	_panel_stack.name = "PanelStack"
	_panel_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_panel_stack)

	_counter = Label.new()
	_counter.name = "PanelCounter"
	_counter.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_counter.offset_left = -150.0
	_counter.offset_top = 28.0
	_counter.offset_right = -30.0
	_counter.offset_bottom = 60.0
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counter.add_theme_font_size_override("font_size", 20)
	_counter.add_theme_color_override("font_color", Color("eee3cb"))
	_counter.add_theme_color_override("font_outline_color", Color("15131a"))
	_counter.add_theme_constant_override("outline_size", 5)
	_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_counter)

	_skip_hint = Label.new()
	_skip_hint.name = "SkipHint"
	_skip_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.offset_left = -300.0
	_skip_hint.offset_top = -76.0
	_skip_hint.offset_right = -32.0
	_skip_hint.offset_bottom = -32.0
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skip_hint.text = "ENTER  Skip"
	_skip_hint.add_theme_font_size_override("font_size", 22)
	_skip_hint.add_theme_color_override("font_color", Color("fff1cb"))
	_skip_hint.add_theme_color_override("font_outline_color", Color("15131a"))
	_skip_hint.add_theme_constant_override("outline_size", 6)
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_skip_hint)


func play_opening() -> void:
	_start_sequence("opening", OPENING_PANELS)


func play_boss() -> void:
	_start_sequence("boss", BOSS_PANELS)


func _start_sequence(sequence_name: String, panels: Array[Texture2D]) -> void:
	if _playing or panels.is_empty():
		return
	_clear_panel_layers()
	_sequence_name = sequence_name
	_panels = panels
	_panel_index = 0
	_phase = 0
	_phase_time = 0.0
	_playing = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	_show_panel()


func _show_panel() -> void:
	_current_panel = TextureRect.new()
	_current_panel.name = "Panel_%02d" % (_panel_index + 1)
	_current_panel.texture = _panels[_panel_index]
	_current_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_current_panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_current_panel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_current_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_current_panel.modulate.a = 0.0
	_current_panel.scale = Vector2.ONE * 1.035
	_current_panel.pivot_offset = get_viewport().get_visible_rect().size * 0.5
	_panel_stack.add_child(_current_panel)
	_panel_layers.append(_current_panel)
	_counter.text = "%02d / %02d" % [_panel_index + 1, _panels.size()]
	_phase = 0
	_phase_time = 0.0


func _clear_panel_layers() -> void:
	for panel in _panel_layers:
		if is_instance_valid(panel):
			_panel_stack.remove_child(panel)
			panel.queue_free()
	_panel_layers.clear()
	_current_panel = null


func _input(event: InputEvent) -> void:
	if not _playing or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if key_event.pressed and not key_event.echo and key_event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_finish_sequence(true)


func _process(delta: float) -> void:
	if not _playing:
		return
	_phase_time += delta
	match _phase:
		0:
			var progress := clampf(_phase_time / FADE_IN_TIME, 0.0, 1.0)
			_current_panel.modulate.a = progress
			_current_panel.scale = Vector2.ONE * lerpf(1.035, 1.0, _ease_out(progress))
			if progress >= 1.0:
				_phase = 1
				_phase_time = 0.0
		1:
			if _phase_time >= PANEL_HOLD_TIME:
				_panel_index += 1
				if _panel_index >= _panels.size():
					_finish_sequence(false)
				else:
					_show_panel()


func _ease_out(value: float) -> float:
	return 1.0 - pow(1.0 - value, 3.0)


func _finish_sequence(skipped: bool) -> void:
	if not _playing:
		return
	_playing = false
	visible = false
	get_tree().paused = _was_paused
	if skipped:
		print("%s comic skipped" % _sequence_name)
	else:
		print("%s comic finished" % _sequence_name)
	_sequence_name = ""
