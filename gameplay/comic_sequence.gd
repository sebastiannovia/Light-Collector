extends CanvasLayer

signal sequence_finished(sequence_name: String)

const MAP_PAPER := preload("res://UI/map_paper.gd")
const TEXT_PAGES := preload("res://UI/text_pages.gd")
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
	null,
	null,
]
const OPENING_COPY := [
	["There is nothing left for you there anymore."],
	["You must rid this world of monsters for good."],
	[], [], [],
]
const BOSS_COPY := [
	[
		"With the light-eating eyes and mouths gone, your friend’s light illuminates more of the cave.",
		"The black hole in its body pulses and dims, no longer absorbing any light without the organs to do so.",
		"Its original eyes are dim and unfocused.",
	],
	["A horrific tearing noise echoes throughout the cavern as it tears the crystal from its body…"],
	["… and looks at you. Regretfully."],
	["Its body slumps to the ground, crystal still clenched in its jaws."],
	["A moment later, all that remains of your friend is a pile of black dust."],
	["As you reach for the crystal you hear a tiny chatter from within the dust pile."],
	[
		"A fox pup no bigger than the size of your hand jumps up and onto your shoulder.",
		"The tip of its tail glows faintly, weaker than the light of a firefly but undoubtedly there.",
		"It squeaks happily as you carefully pet the top of its head.",
		"You pick it up gently and put it in your jacket’s inner pocket. It seems content to rest there, curled up next to your warm body.",
	],
]

const FADE_IN_TIME := 0.65

var _screen: Control
var _panel_stack: Control
var _current_panel: TextureRect
var _advance_hint: Label
var _counter: Label
var _caption_card: PanelContainer
var _caption: Label
var _missing_panel: PanelContainer
var _missing_panel_label: Label
var _placeholder_badge: PanelContainer
var _placeholder_badge_label: Label
var _caption_rows := PackedStringArray()
var _caption_index := -1
var _panels: Array[Texture2D] = []
var _panel_layers: Array[Control] = []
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

	_caption_card = PanelContainer.new()
	_caption_card.name = "ComicCaption"
	_caption_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_caption_card.offset_left = 90.0
	_caption_card.offset_top = -184.0
	_caption_card.offset_right = -90.0
	_caption_card.offset_bottom = -96.0
	MAP_PAPER.style_panel(_caption_card, Vector2(18.0, 12.0))
	_caption = Label.new()
	_caption.name = "Narration"
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MAP_PAPER.style_label(_caption, &"body")
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_card.add_child(_caption)
	_caption_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_caption_card)

	_missing_panel = PanelContainer.new()
	_missing_panel.name = "MissingComicIllustration"
	_missing_panel.set_anchors_preset(Control.PRESET_CENTER)
	_missing_panel.anchor_left = 0.2
	_missing_panel.anchor_right = 0.8
	_missing_panel.anchor_top = 0.28
	_missing_panel.anchor_bottom = 0.72
	MAP_PAPER.style_panel(_missing_panel, Vector2(24.0, 18.0))
	_missing_panel_label = Label.new()
	_missing_panel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_missing_panel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_missing_panel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MAP_PAPER.style_label(_missing_panel_label, &"title", Color("6b2018"))
	_missing_panel.add_child(_missing_panel_label)
	_missing_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_stack.add_child(_missing_panel)
	_missing_panel.hide()

	_placeholder_badge = PanelContainer.new()
	_placeholder_badge.name = "MissingComicEffect"
	_placeholder_badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_placeholder_badge.offset_left = 28.0
	_placeholder_badge.offset_top = 72.0
	_placeholder_badge.offset_right = 720.0
	_placeholder_badge.offset_bottom = 116.0
	MAP_PAPER.style_panel(_placeholder_badge, Vector2(14.0, 10.0))
	_placeholder_badge_label = Label.new()
	_placeholder_badge_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MAP_PAPER.style_label(_placeholder_badge_label, &"support", Color("6b2018"))
	_placeholder_badge.add_child(_placeholder_badge_label)
	_placeholder_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_placeholder_badge)
	_placeholder_badge.hide()


func play_opening() -> void:
	_start_sequence("opening", OPENING_PANELS)


func play_boss() -> void:
	_start_sequence("boss", BOSS_PANELS)


func _start_sequence(sequence_name: String, panels: Array[Texture2D]) -> void:
	if _playing or panels.is_empty():
		return
	_clear_panel_layers()
	_sequence_name = sequence_name
	if sequence_name == "boss":
		GameAudio.play_music_cue(&"end_comic_music", -22.0, 1.2)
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
	if _sequence_name == "boss" and _panel_index == 1:
		GameAudio.play_sfx(&"boss_crystal_tearing", -3.0)
	_current_panel = null
	_missing_panel.hide()
	_placeholder_badge.hide()
	if _sequence_name == "boss":
		var missing_effect := _missing_effect_for_panel(_panel_index)
		if not missing_effect.is_empty():
			_placeholder_badge_label.text = missing_effect
			_fit_placeholder_badge()
			_placeholder_badge.show()
	if _panels[_panel_index]:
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
	else:
		_missing_panel_label.text = "[PLACEHOLDER - Missing illustration: Boss death comic panel %d]" % (_panel_index + 1)
		_missing_panel.show()
	_caption_rows = _rows_for_panel()
	_caption_index = -1
	_caption.text = ""
	_fit_caption_card()
	_caption_card.visible = not _caption_rows.is_empty()
	_counter.text = "%02d / %02d" % [_panel_index + 1, _panels.size()]
	_advance_hint.text = "ENTER  Finish" if _panel_index + 1 == _panels.size() else "ENTER  Next"
	_phase_time = 0.0


func _missing_effect_for_panel(index: int) -> String:
	match index:
		0: return "[PLACEHOLDER - Missing effect: fade to black before the first boss comic panel]"
		1: return "[PLACEHOLDER - Missing animation: Your Friend pulls the crystal from its body]"
		3: return "[PLACEHOLDER - Missing animation: Your Friend’s body slumps to the ground]"
		4: return "[PLACEHOLDER - Missing animation: Your Friend’s body dissolves into black dust]"
		6: return "[PLACEHOLDER - Missing animation: the fox pup emerges and jumps onto the player’s shoulder]"
	return ""


func _rows_for_panel() -> PackedStringArray:
	if _sequence_name == "opening" and _panel_index < OPENING_COPY.size():
		return PackedStringArray(OPENING_COPY[_panel_index])
	if _sequence_name == "boss" and _panel_index < BOSS_COPY.size():
		return PackedStringArray(BOSS_COPY[_panel_index])
	return PackedStringArray()


func _clear_panel_layers() -> void:
	for panel in _panel_layers:
		if is_instance_valid(panel):
			_panel_stack.remove_child(panel)
			panel.queue_free()
	_panel_layers.clear()
	_current_panel = null
	_caption_rows = PackedStringArray()
	_caption_index = -1
	if is_instance_valid(_missing_panel):
		_missing_panel.hide()
	if is_instance_valid(_placeholder_badge):
		_placeholder_badge.hide()
	_caption_card.hide()


func _input(event: InputEvent) -> void:
	if not _playing or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if key_event.pressed and not key_event.echo and key_event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		if not _caption_rows.is_empty() and _caption_index < _caption_rows.size() - 1:
			_caption_index += 1
			_caption.text = _caption_rows[_caption_index]
			_fit_caption_card()
			return
		_panel_index += 1
		if _panel_index >= _panels.size():
			_finish_sequence()
		else:
			_show_panel()


func _fit_caption_card() -> void:
	var view_size := get_viewport().get_visible_rect().size
	var margin := clampf(view_size.x * 0.05, 20.0, 90.0)
	var width := maxf(200.0, view_size.x - margin * 2.0)
	var font := ThemeDB.fallback_font
	var font_size := MAP_PAPER.BODY_SIZE
	var text_lines := TEXT_PAGES.wrap_lines(_caption.text, font, font_size, width - 52.0)
	var height := clampf(24.0 + text_lines.size() * (font.get_height(font_size) + 4.0), 68.0, view_size.y * 0.36)
	_caption_card.offset_left = margin
	_caption_card.offset_right = -margin
	# Keep the lower strip clear for the Enter hint, which sits below the caption card.
	_caption_card.offset_top = -height - 96.0
	_caption_card.offset_bottom = -96.0


func _fit_placeholder_badge() -> void:
	var view_size := get_viewport().get_visible_rect().size
	var width := maxf(180.0, view_size.x * 0.68)
	var font := ThemeDB.fallback_font
	var lines := TEXT_PAGES.wrap_lines(_placeholder_badge_label.text, font, MAP_PAPER.SUPPORT_SIZE, width - 36.0)
	_placeholder_badge.anchor_left = 0.5
	_placeholder_badge.anchor_right = 0.5
	_placeholder_badge.offset_left = -width * 0.5
	_placeholder_badge.offset_right = width * 0.5
	_placeholder_badge.offset_top = 72.0
	_placeholder_badge.offset_bottom = 92.0 + lines.size() * (font.get_height(MAP_PAPER.SUPPORT_SIZE) + 4.0)


func _process(delta: float) -> void:
	if not _playing or _phase_time >= FADE_IN_TIME or not is_instance_valid(_current_panel):
		return
	_phase_time = minf(_phase_time + delta, FADE_IN_TIME)
	var progress := _phase_time / FADE_IN_TIME
	_current_panel.modulate.a = progress
	_current_panel.scale = Vector2.ONE * lerpf(1.035, 1.0, _ease_out(progress))


func _ease_out(value: float) -> float:
	return 1.0 - pow(1.0 - value, 3.0)


func _finish_sequence() -> void:
	_playing = false
	GameAudio.resume_music_context()
	visible = false
	_clear_panel_layers()
	get_tree().remove_meta(&"story_input_pause")
	get_tree().paused = _was_paused
	sequence_finished.emit(_sequence_name)
	_sequence_name = ""
