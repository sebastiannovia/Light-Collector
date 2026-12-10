extends CanvasLayer
class_name StoryAuditOverlay

signal sequence_finished(event_id: String)

const TEXT_COLOR := Color("f4f0df")
const GOLD := Color("ffd166")
const PANEL_COLOR := Color("101923f5")
const EDGE_COLOR := Color("d69a55")

var _panel: PanelContainer
var _event_label: Label
var _placeholder_label: Label
var _body_label: Label
var _hint_label: Label
var _event_id := ""
var _steps: Array[Dictionary] = []
var _step_index := 0
var _active := false
var _owns_pause := false
var _was_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	add_to_group("story_audit_overlay")
	_build_ui()
	visible = false


func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color("88070b13")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	_panel = PanelContainer.new()
	_panel.name = "StoryPanel"
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.anchor_left = 0.12
	_panel.anchor_right = 0.88
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = -250.0
	_panel.offset_bottom = -38.0
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = EDGE_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 20.0
	style.content_margin_bottom = 18.0
	_panel.add_theme_stylebox_override("panel", style)
	shade.add_child(_panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 9)
	_panel.add_child(stack)

	_event_label = Label.new()
	_event_label.add_theme_font_size_override("font_size", 20)
	_event_label.add_theme_color_override("font_color", GOLD)
	_event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_event_label)

	_placeholder_label = Label.new()
	_placeholder_label.add_theme_font_size_override("font_size", 17)
	_placeholder_label.add_theme_color_override("font_color", Color("ff9f80"))
	_placeholder_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placeholder_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_placeholder_label)

	_body_label = Label.new()
	_body_label.add_theme_font_size_override("font_size", 19)
	_body_label.add_theme_color_override("font_color", TEXT_COLOR)
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.custom_minimum_size.y = 76.0
	stack.add_child(_body_label)

	_hint_label = Label.new()
	_hint_label.text = "ENTER  Continue     ·     ESC  Close"
	_hint_label.add_theme_font_size_override("font_size", 15)
	_hint_label.add_theme_color_override("font_color", Color("c2b9a7"))
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_hint_label)


func show_sequence(event_id: String, steps: Array, pause_tree := true) -> bool:
	if _active or steps.is_empty():
		return false
	_event_id = event_id
	_steps.clear()
	for step in steps:
		if step is Dictionary:
			_steps.append(step.duplicate(true))
	_step_index = 0
	if _steps.is_empty():
		return false
	_active = true
	_owns_pause = pause_tree
	_was_paused = get_tree().paused
	if _owns_pause:
		get_tree().set_meta(&"story_input_pause", true)
		get_tree().paused = true
	visible = true
	_render_step()
	return true


func show_placeholder(event_id: String, missing_item: String, context := "") -> bool:
	var detail := "[PLACEHOLDER - Missing %s]" % missing_item
	var steps: Array[Dictionary] = [{"placeholder": detail, "text": context}]
	return show_sequence(event_id, steps)


func _render_step() -> void:
	if not _active or _step_index >= _steps.size():
		return
	var step: Dictionary = _steps[_step_index]
	_event_label.text = _event_id
	_placeholder_label.text = str(step.get("placeholder", ""))
	_placeholder_label.visible = not _placeholder_label.text.is_empty()
	_body_label.text = str(step.get("text", ""))
	_body_label.visible = not _body_label.text.is_empty()
	_hint_label.text = "ENTER  Continue     ·     ESC  Close" if _steps.size() > 1 else "ENTER  Close"


func _input(event: InputEvent) -> void:
	if not _active or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		_finish()
		get_viewport().set_input_as_handled()
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_step_index += 1
		if _step_index >= _steps.size():
			_finish()
		else:
			_render_step()
		get_viewport().set_input_as_handled()


func _finish() -> void:
	_active = false
	visible = false
	if _owns_pause:
		get_tree().remove_meta(&"story_input_pause")
		get_tree().paused = _was_paused
	sequence_finished.emit(_event_id)
	_event_id = ""
	_steps.clear()
	_step_index = 0
