extends CanvasLayer

signal continue_pressed

const VIGNETTE := preload("res://gameplay/Player/faint_vignette.gdshader")
const MAP_PAPER := preload("res://UI/map_paper.gd")
const BREATH_FRAME_TIMES := [0.20, 0.16, 0.24, 0.42]

var _portrait: Sprite2D
var _screen: Control
var _vignette: ShaderMaterial
var _caption: VBoxContainer
var _caption_panel: PanelContainer
var _blackout: ColorRect
var _continue_hint: Label
var _awaiting_continue := false
var _pressure := 0.0
var _accent_scale := 1.0
var _drop_offset := 0.0


func play(breathing: Array[Texture2D], fainting: Array[Texture2D], context: String, hold: float) -> void:
	layer = 30
	_build_screen(context)
	_portrait.texture = breathing[0]
	var fade_in := create_tween().set_parallel(true)
	fade_in.tween_property(_screen, "modulate:a", 1.0, 0.25)
	fade_in.tween_property(self, "_accent_scale", 1.10, 0.45).set_trans(Tween.TRANS_SINE)
	for cycle in range(2):
		var breath := create_tween().set_trans(Tween.TRANS_SINE)
		breath.tween_property(self, "_pressure", 0.68 + cycle * 0.22, 0.36)
		breath.tween_property(self, "_pressure", 0.30 + cycle * 0.22, 0.66)
		for index in range(breathing.size()):
			_portrait.texture = breathing[index]
			await get_tree().create_timer(BREATH_FRAME_TIMES[index], false).timeout
	for index in range(fainting.size()):
		_portrait.texture = fainting[index]
		await get_tree().create_timer(0.13 if index < 3 else 0.08, false).timeout

	var impact := create_tween().set_trans(Tween.TRANS_SINE)
	impact.tween_property(self, "_drop_offset", 12.0, 0.07)
	impact.tween_property(self, "_drop_offset", 0.0, 0.22)
	var reveal := create_tween().set_parallel(true)
	reveal.tween_property(self, "_pressure", 1.0, 0.35)
	reveal.tween_property(_caption_panel, "modulate:a", 1.0, 0.45)
	await get_tree().create_timer(0.45 + hold, false).timeout
	_continue_hint.show()
	_awaiting_continue = true
	await continue_pressed

	var close := create_tween()
	close.tween_property(_blackout, "color:a", 1.0, 0.60)
	await close.finished


func _input(event: InputEvent) -> void:
	if not _awaiting_continue or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_awaiting_continue = false
		continue_pressed.emit()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not _portrait:
		return
	var screen_size := _screen.size
	var portrait_scale := screen_size.y / 530.0 * _accent_scale
	_portrait.scale = Vector2.ONE * portrait_scale
	_portrait.position = screen_size * Vector2(0.5, 0.39) + Vector2(0.0, _drop_offset)
	_vignette.set_shader_parameter("strength", _screen.modulate.a)
	_vignette.set_shader_parameter("pressure", _pressure)


func _build_screen(context: String) -> void:
	_screen = Control.new()
	_screen.name = "Screen"
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var backdrop := ColorRect.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette = ShaderMaterial.new()
	_vignette.shader = VIGNETTE
	backdrop.material = _vignette
	_screen.modulate.a = 0.0

	_portrait = Sprite2D.new()
	_portrait.name = "FaintPortrait"
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.add_child(_portrait)

	_caption_panel = MAP_PAPER.new()
	_caption_panel.name = "FaintCaptionPanel"
	_caption_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_caption_panel.anchor_left = 0.06
	_caption_panel.anchor_right = 0.94
	_caption_panel.anchor_top = 0.56
	_caption_panel.anchor_bottom = 0.97
	_caption_panel.offset_left = 0.0
	_caption_panel.offset_right = 0.0
	_caption_panel.offset_top = 0.0
	_caption_panel.offset_bottom = 0.0
	_caption_panel.modulate.a = 0.0
	_screen.add_child(_caption_panel)
	_caption = VBoxContainer.new()
	_caption.name = "FaintCaption"
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_theme_constant_override("separation", 12)
	_caption_panel.add_child(_caption)
	_caption.add_child(_label("You passed out!", MAP_PAPER.TITLE_SIZE, MAP_PAPER.INK_COLOR))
	var context_scroll := ScrollContainer.new()
	context_scroll.name = "FaintContextScroll"
	context_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	context_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	context_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_caption.add_child(context_scroll)
	var context_label := _label(context, MAP_PAPER.BODY_SIZE, MAP_PAPER.INK_COLOR)
	context_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	context_scroll.add_child(context_label)
	_continue_hint = _label("Press ENTER to wake up", MAP_PAPER.BODY_SIZE, MAP_PAPER.INK_COLOR)
	_continue_hint.hide()
	_caption.add_child(_continue_hint)

	_blackout = ColorRect.new()
	_blackout.color = Color(0.0, 0.0, 0.0, 0.0)
	_screen.add_child(_blackout)
	_blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _label(message: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MAP_PAPER.style_label(label, &"body", tint)
	if size != MAP_PAPER.BODY_SIZE:
		label.add_theme_font_size_override("font_size", size)
	return label
