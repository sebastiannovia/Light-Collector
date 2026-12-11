extends "res://gameplay/main_menu/illustrated_menu.gd"
const MAP_PAPER := preload("res://UI/map_paper.gd")
const STORY_AUDIT_OVERLAY := preload("res://gameplay/story_audit_overlay.gd")

const TUTORIAL_SIZE := Vector2(934.0, 500.0)

@onready var menu_buttons: TextureRect = $Artwork/MenuButtons
@onready var start_light: ColorRect = $StartLight
@onready var start_button: TextureButton = $Artwork/MenuButtons/Start
@onready var credits_button: TextureButton = $Artwork/MenuButtons/Credits
@onready var exit_button: TextureButton = $Artwork/MenuButtons/Exit
@onready var start_button_highlight: TextureRect = $Artwork/MenuButtons/StartButtonHighlight
@onready var credits_button_highlight: TextureRect = $Artwork/MenuButtons/CreditsButtonHighlight
@onready var exit_button_highlight: TextureRect = $Artwork/MenuButtons/ExitButtonHighlight

var _tutorials: PanelContainer
var _back_button: Button
var _credits_overlay: StoryAuditOverlay
var _hovered_button: TextureButton
var _playing_hover_sound := false
var _start_transitioning := false


func _ready() -> void:
	super._ready()
	_setup_menu_button(start_button, _on_button_start_pressed)
	_setup_menu_button(credits_button, _show_credits)
	_setup_menu_button(exit_button, _on_button_exit_pressed)
	start_button.focus_entered.connect(_update_selected_button_art)
	credits_button.focus_entered.connect(_update_selected_button_art)
	exit_button.focus_entered.connect(_update_selected_button_art)
	_build_tutorials()
	_credits_overlay = STORY_AUDIT_OVERLAY.new() as StoryAuditOverlay
	_credits_overlay.name = "CreditsOverlay"
	add_child(_credits_overlay)
	GameAudio.start_world_music()
	start_button.grab_focus()
	_update_selected_button_art()


func _setup_menu_button(button: TextureButton, action: Callable) -> void:
	button.mouse_entered.connect(_on_menu_button_mouse_entered.bind(button))
	button.mouse_exited.connect(_on_menu_button_mouse_exited.bind(button))
	button.focus_entered.connect(_play_menu_focus_sound)
	button.pressed.connect(action)


func _play_menu_focus_sound() -> void:
	if _playing_hover_sound:
		return
	GameAudio.play_sfx(&"ui_menu", -12.0, randf_range(0.96, 1.04))


func _on_menu_button_mouse_entered(button: TextureButton) -> void:
	if _hovered_button != button:
		_hovered_button = button
		GameAudio.play_sfx(&"ui_menu", -12.0, randf_range(0.96, 1.04))
		_playing_hover_sound = true
		button.grab_focus()
		_playing_hover_sound = false
	else:
		button.grab_focus()
	_update_selected_button_art()


func _on_menu_button_mouse_exited(button: TextureButton) -> void:
	if _hovered_button == button:
		_hovered_button = null
	_update_selected_button_art()


func _update_selected_button_art() -> void:
	start_button_highlight.visible = _hovered_button == start_button
	credits_button_highlight.visible = _hovered_button == credits_button
	exit_button_highlight.visible = _hovered_button == exit_button


func _show_credits() -> void:
	_hovered_button = null
	_update_selected_button_art()
	_credits_overlay.show_sequence("Credits", [{
		"text": "A game made by 1st year students of the Game Arts programme at Novia University of Applied Sciences\n\nThis game was made in 4 weeks at the end of 2026 as our first ever group game project.\n\nProgramming done by:\nSebastián Martín Concepción\nSofiia Onyshchuk\n\nAssets and UI elements drawn by:\nIsac Häggman\nSofiia Onyshchuk\n\nCharacters, animations and comics drawn by:\nBegüm Işık\nIo Nylund\n\nMusic made by:\nSander Blomqvist\n\nThank you to everyone who participated for a great 4 weeks!\n\nThank you for playing Event Horizon!"
	}])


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
	_hovered_button = null
	_update_selected_button_art()
	for button in [start_button, credits_button, exit_button]:
		button.hide()
	_tutorials.show()
	_back_button.grab_focus()


func _close_tutorials() -> void:
	_tutorials.hide()
	for button in [start_button, credits_button, exit_button]:
		button.show()
	credits_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _tutorials.visible and event.is_action_pressed(&"ui_cancel"):
		_close_tutorials()
		get_viewport().set_input_as_handled()
	elif not _tutorials.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		_show_tutorials()
		get_viewport().set_input_as_handled()


func _on_button_start_pressed() -> void:
	if _start_transitioning:
		return
	_start_transitioning = true
	_hovered_button = null
	_update_selected_button_art()
	for button in [start_button, credits_button, exit_button]:
		button.disabled = true

	start_light.visible = true
	var light_material := start_light.material as ShaderMaterial
	light_material.set_shader_parameter(&"radius", -0.08)

	# The board is a child of Artwork and the logo is its later sibling,
	# so it naturally slides behind the logo as it retracts.
	var retract_tween := create_tween()
	retract_tween.set_trans(Tween.TRANS_CUBIC)
	retract_tween.set_ease(Tween.EASE_IN)
	retract_tween.tween_property(menu_buttons, "position:y", -1120.0, 0.62)
	await retract_tween.finished

	var flood_tween := create_tween()
	flood_tween.set_trans(Tween.TRANS_CUBIC)
	flood_tween.set_ease(Tween.EASE_IN)
	flood_tween.tween_method(
		func(radius: float) -> void:
			light_material.set_shader_parameter(&"radius", radius),
		-0.08,
		1.35,
		0.9
	)
	await flood_tween.finished
	await get_tree().create_timer(0.08).timeout

	get_tree().set_meta(&"main_menu_light_reveal", true)
	GameAudio.start_world_music()
	var change_error := get_tree().change_scene_to_file("res://MapLayoutTemplate.tscn")
	if change_error != OK:
		get_tree().remove_meta(&"main_menu_light_reveal")
		push_error("The game scene could not be opened after the main menu transition.")


func _on_button_showroom_pressed() -> void:
	get_tree().change_scene_to_file("res://gameplay/showroom/showroom.tscn")


func _on_button_exit_pressed() -> void:
	get_tree().quit()
