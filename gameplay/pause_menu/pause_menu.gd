extends "res://gameplay/main_menu/illustrated_menu.gd"
const MAP_PAPER := preload("res://UI/map_paper.gd")
const TEXT_PAGES := preload("res://UI/text_pages.gd")

const TIPS_SIZE := Vector2(934.0, 500.0)
const HOVER_ART := preload("res://UI/Pause_menu_not_selected.png")

@export_range(0.1, 1.5, 0.01) var drop_duration := 0.46
@export_range(0.1, 1.5, 0.01) var retract_duration := 0.30

@onready var backdrop: ColorRect = $Backdrop
@onready var continue_button: TextureButton = $Artwork/Continue
@onready var tutorials_button: TextureButton = $Artwork/Tutorials
@onready var exit_button: TextureButton = $Artwork/Exit

var _tips_panel: PanelContainer
var _tip_heading: Label
var _tips_text: Label
var _previous_page: Button
var _next_page: Button
var _close_tips: Button
var _tip_pages: Array[Dictionary] = []
var _page := 0
var _showing_tips := false
var _transitioning := false
var _reveal := 0.0


func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_setup_pause_button(continue_button, _on_button_continue_pressed)
	_setup_pause_button(tutorials_button, _show_tip_history.bind(true))
	_setup_pause_button(exit_button, _on_button_exit_pressed)
	_build_tip_history_panel()
	_apply_reveal(0.0)


func _setup_pause_button(button: TextureButton, action: Callable) -> void:
	var hover_texture := AtlasTexture.new()
	hover_texture.atlas = HOVER_ART
	var pixels_per_unit := Vector2(HOVER_ART.get_width(), HOVER_ART.get_height()) / artwork.size
	var button_rect := button.get_rect()
	hover_texture.region = Rect2(button_rect.position * pixels_per_unit, button_rect.size * pixels_per_unit)
	hover_texture.filter_clip = true
	button.texture_hover = hover_texture
	button.texture_focused = null
	button.use_parent_material = true
	button.focus_entered.connect(_play_menu_focus_sound)
	button.pressed.connect(action)

	var focus_outline := StyleBoxFlat.new()
	focus_outline.bg_color = Color.TRANSPARENT
	focus_outline.draw_center = false
	focus_outline.border_color = Color("ffe08a")
	focus_outline.set_border_width_all(5)
	button.add_theme_stylebox_override("focus", focus_outline)


func _on_button_continue_pressed() -> void:
	if visible and not _transitioning:
		_retract_menu()


func _on_button_exit_pressed() -> void:
	get_tree().quit()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("menu_pause") and not get_tree().has_meta(HandDrawnMinimap.FULL_MAP_PAUSE) and not get_tree().has_meta(&"tutorial_input_pause") and not get_tree().has_meta(&"story_input_pause"):
		get_viewport().set_input_as_handled()
		if not _transitioning:
			if _showing_tips:
				_show_tip_history(false)
			else:
				toggle_menu()


func toggle_menu() -> void:
	if _transitioning:
		return
	if visible:
		_retract_menu()
	else:
		_drop_menu()


func _drop_menu() -> void:
	GameAudio.play_sfx(&"menu_open_close", -7.0)
	_transitioning = true
	_set_menu_buttons_enabled(false)
	_apply_reveal(0.0)
	show()
	get_tree().paused = true
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(_apply_reveal, 0.0, 1.0, drop_duration).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_finish_drop)


func _finish_drop() -> void:
	_transitioning = false
	_set_menu_buttons_enabled(true)
	continue_button.grab_focus()


func _retract_menu() -> void:
	GameAudio.play_sfx(&"menu_open_close", -7.0)
	_transitioning = true
	_set_menu_buttons_enabled(false)
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(_apply_reveal, _reveal, 0.0, retract_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_finish_retract)


func _finish_retract() -> void:
	hide()
	_transitioning = false
	get_tree().paused = false


func _set_menu_buttons_enabled(enabled: bool) -> void:
	for button in [continue_button, tutorials_button, exit_button]:
		button.disabled = not enabled


func _apply_reveal(value: float) -> void:
	_reveal = value
	_fit_artwork()
	# Keep the dimming smooth while the boards settle.
	backdrop.modulate.a = smoothstep(0.0, 0.8, _reveal)


func _fit_artwork() -> void:
	super._fit_artwork()
	var travel := artwork.size.y * artwork.scale.y
	artwork.position.y = lerpf(-travel, 0.0, _reveal)


func _build_tip_history_panel() -> void:
	_tips_panel = MAP_PAPER.new()
	_tips_panel.name = "PreviousTipsPanel"
	_tips_panel.set_anchors_preset(Control.PRESET_CENTER)
	var half_size := TIPS_SIZE * 0.5
	_tips_panel.offset_left = -half_size.x
	_tips_panel.offset_top = -half_size.y
	_tips_panel.offset_right = half_size.x
	_tips_panel.offset_bottom = half_size.y
	add_child(_tips_panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	_tips_panel.add_child(content)
	var title := Label.new()
	title.text = "Previous Tips"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", MAP_PAPER.INK_COLOR)
	content.add_child(title)
	_tip_heading = Label.new()
	_tip_heading.add_theme_font_size_override("font_size", 22)
	_tip_heading.add_theme_color_override("font_color", MAP_PAPER.INK_COLOR)
	content.add_child(_tip_heading)
	_tips_text = Label.new()
	_tips_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tips_text.add_theme_font_size_override("font_size", 18)
	_tips_text.add_theme_color_override("font_color", MAP_PAPER.INK_COLOR)
	content.add_child(_tips_text)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(actions)
	_previous_page = _add_tip_button(actions, "Previous", _turn_tip_page.bind(-1))
	_close_tips = _add_tip_button(actions, "Back", _show_tip_history.bind(false))
	_next_page = _add_tip_button(actions, "Next", _turn_tip_page.bind(1))
	_tips_panel.hide()


func _add_tip_button(actions: HBoxContainer, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.x = 100.0
	button.pressed.connect(action)
	actions.add_child(button)
	return button


func _show_tip_history(show_history: bool) -> void:
	_showing_tips = show_history
	for button in [continue_button, tutorials_button, exit_button]:
		button.visible = not show_history
	_tips_panel.visible = show_history
	if not show_history:
		tutorials_button.grab_focus()
		return
	var player := get_tree().get_first_node_in_group("map_player")
	var history: Array = player.call("get_game_tip_history") if player and player.has_method("get_game_tip_history") else []
	_tip_pages.clear()
	for tip in history:
		for body in TEXT_PAGES.paginate_message(str(tip.get("body", "")), _tips_text, 350.0, TIPS_SIZE.x - 56.0):
			_tip_pages.append({"title": tip.get("title", "Tip"), "body": body})
	if _tip_pages.is_empty():
		_tip_pages.append({"title": "", "body": "No tips discovered yet."})
	_page = 0
	_turn_tip_page(0)
	_close_tips.grab_focus()


func _turn_tip_page(direction: int) -> void:
	_page = clampi(_page + direction, 0, _tip_pages.size() - 1)
	var tip := _tip_pages[_page]
	_tip_heading.text = tip.title
	_tip_heading.visible = not _tip_heading.text.is_empty()
	_tips_text.text = tip.body
	_previous_page.visible = _tip_pages.size() > 1
	_next_page.visible = _previous_page.visible
	_previous_page.disabled = _page == 0
	_next_page.disabled = _page == _tip_pages.size() - 1
