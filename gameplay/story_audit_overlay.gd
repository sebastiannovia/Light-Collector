extends CanvasLayer
class_name StoryAuditOverlay

signal sequence_finished(event_id: String)

const MAP_PAPER := preload("res://UI/map_paper.gd")
const TEXT_PAGES := preload("res://UI/text_pages.gd")
const CREDITS_BACKGROUND := preload("res://comics/end_comic_panel_2.png")

var _credits_background: TextureRect
var _panel: PanelContainer
var _event_label: Label
var _placeholder_label: Label
var _illustration: TextureRect
var _body_label: Label
var _hint_label: Label
var _event_id := ""
var _steps: Array[Dictionary] = []
var _step_index := 0
var _active := false
var _owns_pause := false
var _was_paused := false
var _completion_locked := false
var _typing: Tween
const CHARACTERS_PER_SECOND := 58.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	add_to_group("story_audit_overlay")
	_build_ui()
	visible = false


func _build_ui() -> void:
	_credits_background = TextureRect.new()
	_credits_background.name = "CreditsBackground"
	_credits_background.texture = CREDITS_BACKGROUND
	_credits_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_credits_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_credits_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_credits_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits_background.hide()
	add_child(_credits_background)

	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color("88070b13")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	_illustration = TextureRect.new()
	_illustration.name = "FlashbackIllustration"
	_illustration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_illustration.hide()
	shade.add_child(_illustration)

	_panel = PanelContainer.new()
	_panel.name = "StoryPanel"
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.anchor_left = 0.12
	_panel.anchor_right = 0.88
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = -250.0
	_panel.offset_bottom = -38.0
	MAP_PAPER.style_panel(_panel, Vector2(26.0, 20.0))
	shade.add_child(_panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 9)
	_panel.add_child(stack)

	_event_label = Label.new()
	MAP_PAPER.style_label(_event_label, &"title")
	_event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_event_label)

	_placeholder_label = Label.new()
	MAP_PAPER.style_label(_placeholder_label, &"support", Color("6b2018"))
	_placeholder_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placeholder_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_placeholder_label)

	_body_label = Label.new()
	MAP_PAPER.style_label(_body_label, &"body")
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.custom_minimum_size.y = 76.0
	stack.add_child(_body_label)

	_hint_label = Label.new()
	_hint_label.text = "ENTER  Continue     ·     ESC  Close"
	MAP_PAPER.style_label(_hint_label, &"support", Color("3d3429"))
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_hint_label)


func show_sequence(event_id: String, steps: Array, pause_tree := true) -> bool:
	if _active or steps.is_empty():
		return false
	_event_id = event_id
	_credits_background.visible = event_id == "Credits"
	_illustration.texture = null
	_illustration.hide()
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


func show_completion_state() -> bool:
	_completion_locked = false
	var shown := show_sequence("THE END", [{"text": "Thank you for playing Event Horizon!"}], true)
	if not shown:
		return false
	_completion_locked = true
	_hint_label.text = ""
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
	_event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_placeholder_label.text = str(step.get("placeholder", ""))
	_placeholder_label.visible = not _placeholder_label.text.is_empty()
	if step.has("image"):
		_illustration.texture = step.get("image") as Texture2D
		_illustration.visible = _illustration.texture != null
	elif bool(step.get("clear_image", false)):
		_illustration.texture = null
		_illustration.hide()
	if _typing and _typing.is_running():
		_typing.kill()
	_body_label.text = str(step.get("text", ""))
	_body_label.visible = not _body_label.text.is_empty()
	_hint_label.text = "ENTER  Continue     ·     ESC  Close" if _steps.size() > 1 else "ENTER  Close"
	_fit_panel_to_text()
	_layout_illustration()
	if _body_label.visible:
		var character_count := _body_label.get_total_character_count()
		_body_label.visible_characters = 0
		GameAudio.stop_sfx(&"text_writing")
		GameAudio.play_sfx(&"text_writing", -16.0, 1.35)
		_typing = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_typing.tween_property(_body_label, "visible_characters", character_count, float(character_count) / CHARACTERS_PER_SECOND)
	else:
		_body_label.visible_characters = -1


func _fit_panel_to_text() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var width := maxf(260.0, viewport_size.x * 0.76)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_left = -width * 0.5
	_panel.offset_right = width * 0.5
	var content_width := maxf(120.0, width - 52.0)
	var font := ThemeDB.fallback_font
	var font_size := MAP_PAPER.BODY_SIZE
	var lines := TEXT_PAGES.wrap_lines(_body_label.text, font, font_size, content_width)
	var placeholder_lines := TEXT_PAGES.wrap_lines(_placeholder_label.text, font, MAP_PAPER.SUPPORT_SIZE, content_width) if _placeholder_label.visible else PackedStringArray()
	var title_lines := TEXT_PAGES.wrap_lines(_event_label.text, font, MAP_PAPER.TITLE_SIZE, content_width)
	var fixed_height := 40.0 + title_lines.size() * (font.get_height(MAP_PAPER.TITLE_SIZE) + 2.0) + placeholder_lines.size() * (font.get_height(MAP_PAPER.SUPPORT_SIZE) + 2.0) + 26.0 + 27.0
	var max_height := maxf(150.0, viewport_size.y - 76.0)
	var required_height := fixed_height + lines.size() * (font.get_height(font_size) + 4.0)
	while required_height > max_height and font_size > 14:
		font_size -= 1
		lines = TEXT_PAGES.wrap_lines(_body_label.text, font, font_size, content_width)
		required_height = fixed_height + lines.size() * (font.get_height(font_size) + 4.0)
	_body_label.add_theme_font_size_override(&"font_size", font_size)
	_body_label.custom_minimum_size.y = minf(lines.size() * (font.get_height(font_size) + 4.0), max_height - fixed_height)
	var fitted_height := minf(required_height, max_height)
	_panel.offset_top = -38.0 - fitted_height
	_panel.offset_bottom = -38.0


func _layout_illustration() -> void:
	if not _illustration.visible:
		return
	# Keep flashback art entirely above the bottom narration panel.
	_illustration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_illustration.offset_left = 64.0
	_illustration.offset_top = 36.0
	_illustration.offset_right = -64.0
	_illustration.offset_bottom = _panel.offset_top - 24.0
	_illustration.modulate.a = 1.0


func _input(event: InputEvent) -> void:
	if not _active or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if _completion_locked:
		get_viewport().set_input_as_handled()
		return
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		_finish()
		get_viewport().set_input_as_handled()
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if _typing and _typing.is_running():
			_typing.kill()
			_body_label.visible_characters = -1
			get_viewport().set_input_as_handled()
			return
		_step_index += 1
		if _step_index >= _steps.size():
			_finish()
		else:
			_render_step()
		get_viewport().set_input_as_handled()


func _finish() -> void:
	if _completion_locked:
		return
	_active = false
	if _typing and _typing.is_running():
		_typing.kill()
	_body_label.visible_characters = -1
	GameAudio.stop_sfx(&"text_writing")
	if _event_id.begins_with("Flashback "):
		var flashback_sound := StringName(_event_id.to_lower().replace(" ", "_"))
		GameAudio.stop_sfx(flashback_sound)
	GameAudio.resume_music_context()
	visible = false
	_illustration.texture = null
	_illustration.hide()
	if _owns_pause:
		get_tree().remove_meta(&"story_input_pause")
		get_tree().paused = _was_paused
	sequence_finished.emit(_event_id)
	_event_id = ""
	_steps.clear()
	_step_index = 0