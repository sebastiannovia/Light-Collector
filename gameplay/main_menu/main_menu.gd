extends "res://gameplay/main_menu/illustrated_menu.gd"
const MAP_PAPER := preload("res://UI/map_paper.gd")

const HIGHLIGHT_ART := preload("res://UI/MenuHD/start_menu_selected_start.png")
const TUTORIAL_SIZE := Vector2(934.0, 500.0)

@onready var start_button: TextureButton = $Artwork/Start
@onready var tutorials_button: TextureButton = $Artwork/Tutorials
@onready var exit_button: TextureButton = $Artwork/Exit

var _tutorials: PanelContainer
var _back_button: Button


func _ready() -> void:
	super._ready()
	_setup_button(start_button, HIGHLIGHT_ART, _on_button_start_pressed)
	_setup_button(tutorials_button, HIGHLIGHT_ART, _show_tutorials)
	_setup_button(exit_button, HIGHLIGHT_ART, _on_button_exit_pressed)
	_build_tutorials()
	GameAudio.start_world_music()
	start_button.grab_focus()


func _build_tutorials() -> void:
	_tutorials = MAP_PAPER.new()
	_tutorials.name = "TutorialGuide"
	artwork.add_child(_tutorials)
	_tutorials.size = TUTORIAL_SIZE
	_tutorials.position = (ART_SIZE - _tutorials.size) * 0.5

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 20)
	_tutorials.add_child(content)
	var title := Label.new()
	title.text = "Tutorials"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", MAP_PAPER.INK_COLOR)
	content.add_child(title)

	var guide := Label.new()
	guide.text = "WASD / Arrow keys   Move\nSpace   Attack     ·     Shift   Dash\nE   Interact     ·     R   Fish / Reel\nF   Place Light     ·     G   Place Resin Light\nI   Inventory     ·     M   Full Map     ·     Esc   Pause / Tips"
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	guide.add_theme_font_size_override("font_size", 29)
	guide.add_theme_color_override("font_color", MAP_PAPER.INK_COLOR)
	guide.add_theme_constant_override("line_spacing", 14)
	content.add_child(guide)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 24)
	content.add_child(actions)
	_back_button = _add_guide_button(actions, "Back", _close_tutorials)
	_add_guide_button(actions, "Showroom", _on_button_showroom_pressed)
	_tutorials.hide()


func _add_guide_button(parent: HBoxContainer, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(220, 60)
	button.add_theme_font_size_override("font_size", 25)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _show_tutorials() -> void:
	for button in [start_button, tutorials_button, exit_button]:
		button.hide()
	_tutorials.show()
	_back_button.grab_focus()


func _close_tutorials() -> void:
	_tutorials.hide()
	for button in [start_button, tutorials_button, exit_button]:
		button.show()
	tutorials_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _tutorials.visible and event.is_action_pressed(&"ui_cancel"):
		_close_tutorials()
		get_viewport().set_input_as_handled()


func _on_button_start_pressed() -> void:
	GameAudio.start_world_music()
	get_tree().change_scene_to_file("res://MapLayoutTemplate.tscn")


func _on_button_showroom_pressed() -> void:
	get_tree().change_scene_to_file("res://gameplay/showroom/showroom.tscn")


func _on_button_exit_pressed() -> void:
	get_tree().quit()
