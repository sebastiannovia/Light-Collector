extends CanvasLayer

signal sequence_finished(sequence_name: String)

const OPENING_PANELS: Array[Texture2D] = [
	preload("res://comics/start_comic_panel_1.png"),
	preload("res://comics/start_comic_panel_2.png"),
	preload("res://comics/start_comic_panel_3.png"),
	preload("res://comics/start_comic_panel_6.png"),
	preload("res://comics/start_comic_panel_7.png"),
]
const BOSS_PANELS: Array[Texture2D] = [
	preload("res://comics/boss_comic_panel_1.png"),
	preload("res://comics/boss_comic_panel_2.png"),
	preload("res://comics/boss_comic_panel_3.png"),
	preload("res://comics/boss_comic_panel_4.png"),
	preload("res://comics/boss_comic_panel_5.png"),
]

const FADE_IN_TIME := 0.65

var _screen: Control
var _panel_stack: Control
var _current_panel: TextureRect
var _advance_hint: Label
var _counter: Label
var _panels: Array[Texture2D] = []
var _panel_layers: Array[TextureRect] = []
var _sequence_name := ""
var _panel_index := 0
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

	_advance_hint = Label.new()
	_advance_hint.name = "AdvanceHint"
	_advance_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_advance_hint.offset_left = -300.0
	_advance_hint.offset_top = -76.0
	_advance_hint.offset_right = -32.0
	_advance_hint.offset_bottom = -32.0
	_advance_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_advance_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_advance_hint.add_theme_font_size_override("font_size", 22)
	_advance_hint.add_theme_color_override("font_color", Color("fff1cb"))
	_advance_hint.add_theme_color_override("font_outline_color", Color("15131a"))
	_advance_hint.add_theme_constant_override("outline_size", 6)
	_advance_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_advance_hint)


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
	_phase_time = 0.0
	_playing = true
	_was_paused = get_tree().paused
	get_tree().set_meta(&"story_input_pause", true)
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
	_advance_hint.text = "ENTER  Finish" if _panel_index + 1 == _panels.size() else "ENTER  Next Panel"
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
		_panel_index += 1
		if _panel_index >= _panels.size():
			_finish_sequence()
		else:
			_show_panel()


func _process(delta: float) -> void:
	if not _playing or _phase_time >= FADE_IN_TIME:
		return
	_phase_time = minf(_phase_time + delta, FADE_IN_TIME)
	var progress := _phase_time / FADE_IN_TIME
	_current_panel.modulate.a = progress
	_current_panel.scale = Vector2.ONE * lerpf(1.035, 1.0, _ease_out(progress))


func _ease_out(value: float) -> float:
	return 1.0 - pow(1.0 - value, 3.0)


func _finish_sequence() -> void:
	_playing = false
	visible = false
	_clear_panel_layers()
	get_tree().remove_meta(&"story_input_pause")
	get_tree().paused = _was_paused
	sequence_finished.emit(_sequence_name)
	_sequence_name = ""
