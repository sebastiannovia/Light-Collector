extends "res://UI/map_paper.gd"
const TEXT_PAGES := preload("res://UI/text_pages.gd")

const DIALOG_SIZE := Vector2(934.0, 280.0)

@export_range(0.0, 120.0, 1.0) var characters_per_second := 58.0

var _seen: Dictionary = {}
var _pending: Array[Dictionary] = []
var _history: Array[Dictionary] = []
var _title: Label
var _body: Label
var _advance_button: Button
var _page_number: Label
var _pages := PackedStringArray()
var _page := 0
var _typing: Tween


func _ready() -> void:
	super._ready()
	name = "GameTipWindow"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -DIALOG_SIZE.x * 0.5
	offset_right = DIALOG_SIZE.x * 0.5
	offset_top = -44.0 - DIALOG_SIZE.y
	offset_bottom = -44.0

	var content := VBoxContainer.new()
	content.add_theme_constant_override(&"separation", 6)
	add_child(content)
	_title = Label.new()
	_title.add_theme_font_size_override(&"font_size", 25)
	_title.add_theme_color_override(&"font_color", INK_COLOR)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_title)

	_body = Label.new()
	_body.add_theme_font_size_override(&"font_size", 19)
	_body.add_theme_color_override(&"font_color", INK_COLOR)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_body)

	var footer := HBoxContainer.new()
	content.add_child(footer)
	_page_number = Label.new()
	_page_number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_number.add_theme_color_override(&"font_color", INK_COLOR)
	_page_number.add_theme_font_size_override(&"font_size", 14)
	footer.add_child(_page_number)
	_advance_button = Button.new()
	_advance_button.flat = true
	_advance_button.focus_mode = Control.FOCUS_NONE
	_advance_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_advance_button.add_theme_font_size_override(&"font_size", 16)
	_advance_button.add_theme_color_override(&"font_color", INK_COLOR)
	_advance_button.add_theme_color_override(&"font_hover_color", Color("fff1cf"))
	_advance_button.add_theme_color_override(&"font_pressed_color", INK_COLOR)
	_advance_button.pressed.connect(_advance)
	footer.add_child(_advance_button)

	hide()


func enqueue(tip_id: String, title: String, body: String) -> void:
	if _seen.has(tip_id):
		return
	_seen[tip_id] = true
	_pending.append({"title": title, "body": body})


func open_next() -> bool:
	if _pending.is_empty():
		return false
	var entry: Dictionary = _pending.pop_front()
	_history.append(entry)
	_title.text = entry.title
	var text_width := DIALOG_SIZE.x - 2.0 * content_padding.x - 8.0
	_pages = TEXT_PAGES.paginate_message(entry.body, _body, 164.0, text_width)
	_page = 0
	_show_page()
	get_tree().set_meta(&"story_input_pause", true)
	get_tree().paused = true
	show()
	return true


func get_history() -> Array[Dictionary]:
	return _history.duplicate(true)


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		if not event.echo:
			_advance()


func _advance() -> void:
	if _typing and _typing.is_running():
		_typing.kill()
		_body.visible_characters = -1
		return
	if _page + 1 < _pages.size():
		_page += 1
		_show_page()
		return
	if open_next():
		return
	hide()
	get_tree().remove_meta(&"story_input_pause")
	get_tree().paused = false


func _show_page() -> void:
	_body.text = _pages[_page]
	_page_number.text = "%d / %d" % [_page + 1, _pages.size()] if _pages.size() > 1 else ""
	_advance_button.text = "Enter   ▸" if _page + 1 < _pages.size() else "Enter   ✓"
	_advance_button.accessibility_name = "Next page" if _page + 1 < _pages.size() else "Continue"
	var letters := _body.get_total_character_count()
	if letters > 0 and characters_per_second > 0.0:
		_body.visible_characters = 0
		_typing = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_typing.tween_property(_body, "visible_characters", letters, float(letters) / characters_per_second)
	else:
		_body.visible_characters = -1
