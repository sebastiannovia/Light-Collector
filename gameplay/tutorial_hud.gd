extends Control

const FOCUS_SHADER := preload("res://gameplay/tutorial_focus.gdshader")
const GOLD := Color("ffda91")
const PAPER := Color("fff5db")
const INK := Color("24202c")

var cinematic := false
var waiting_for_input := false
var focus := Vector2.INF
var landing := Vector2.INF
var landing_radius := 0.0
var route_exit := Vector2.ZERO
var route_heading := Vector2.ZERO

var _headline := ""
var _detail := ""
var _key := ""
var _age := 0.0
var _key_time := 0.0
var _letterbox := 0.0
var _strength := 0.0
var _compact_after := 0.0
var _press_left := 0.0
var _queued_cue: Callable
var _alpha := 1.0
var _focus_material := ShaderMaterial.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_focus_material.shader = FOCUS_SHADER
	shade.material = _focus_material
	shade.show_behind_parent = true
	add_child(shade)


func cue(headline: String, detail := "", key := "", compact_after := 0.0) -> void:
	if _press_left > 0.0:
		_queued_cue = _apply_cue.bind(headline, detail, key, compact_after)
		return
	_apply_cue(headline, detail, key, compact_after)


func acknowledge() -> void:
	if not _key.is_empty():
		_press_left = 0.16


func _apply_cue(headline: String, detail: String, key: String, compact_after: float) -> void:
	if headline != _headline or key != _key:
		_age = 0.0
		_key_time = 0.0
	_headline = headline
	_detail = detail
	_key = key
	_compact_after = compact_after


func refresh(delta: float) -> void:
	_press_left = maxf(0.0, _press_left - delta)
	if _press_left == 0.0 and _queued_cue.is_valid():
		_queued_cue.call()
		_queued_cue = Callable()
	_age += delta
	_key_time += delta
	var view_size := size.max(Vector2.ONE)
	var strength := 0.0
	if Rect2(Vector2.ZERO, size).grow(48.0).has_point(focus):
		strength = 0.62 if waiting_for_input or cinematic else 0.26
		_focus_material.set_shader_parameter("focus_uv", focus / view_size)
	_strength = lerpf(_strength, strength, 1.0 - exp(-10.0 * delta))
	_focus_material.set_shader_parameter("aspect", view_size.aspect())
	_focus_material.set_shader_parameter("strength", _strength)
	_letterbox = move_toward(_letterbox, 1.0 if cinematic else 0.0, delta * 4.0)
	queue_redraw()


func _draw() -> void:
	if landing.is_finite() and landing_radius > 0.0:
		var oval := PackedVector2Array()
		for index in range(48):
			var point := Vector2.from_angle(TAU * index / 48.0)
			oval.append(landing + point * Vector2(landing_radius, landing_radius * 0.62))
		draw_colored_polygon(oval, Color("f5825d26"))
		oval.append(oval[0])
		draw_polyline(oval, Color("ffac79d9"), 3.0, true)
	if _letterbox > 0.0:
		var height := size.y * 0.055 * _letterbox
		draw_rect(Rect2(0, 0, size.x, height), INK)
		draw_rect(Rect2(0, size.y - height, size.x, height), INK)
	if not route_heading.is_zero_approx():
		_draw_route_arrow()
	if _headline.is_empty():
		return

	var compact := smoothstep(_compact_after, _compact_after + 0.4, _age) if _compact_after > 0.0 else 0.0
	var entry := 1.0 - pow(1.0 - clampf(_age / 0.22, 0.0, 1.0), 3.0)
	_alpha = lerpf(0.35, 1.0, entry)
	var font := ThemeDB.fallback_font
	var type_size := roundi(lerpf(40.0, 27.0, compact))
	var text_width := font.get_string_size(_headline, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size).x
	var key_width := _key_width()
	var row_width := key_width + (18.0 if key_width > 0.0 else 0.0) + text_width
	var cue_width := maxf(row_width, font.get_string_size(_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 1.0)
	var group_scale := minf(1.0, (size.x - 32.0) / cue_width)
	var origin := Vector2(size.x * 0.5, size.y * lerpf(0.80, 0.90, compact) + (1.0 - entry) * 14.0)
	if not _key.is_empty() and Rect2(Vector2.ZERO, size).has_point(focus):
		var margin := cue_width * group_scale * 0.5 + 16.0
		origin.x = clampf(focus.x, margin, size.x - margin)
		origin.y = focus.y + 148.0 if focus.y < size.y * 0.68 else focus.y - 145.0
		origin.y = clampf(origin.y + (1.0 - entry) * 10.0, size.y * 0.3, size.y * 0.88)
	draw_set_transform(origin.round(), 0.0, Vector2.ONE * group_scale)
	var left := -row_width * 0.5
	if not _key.is_empty():
		_draw_key(left, key_width, _key, _key_time, 26)
	_caption(Vector2(row_width * 0.5 - text_width, 2.0), _headline, type_size, PAPER, _alpha)
	if not _detail.is_empty() and compact < 1.0:
		var width := font.get_string_size(_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		_caption(Vector2(-width * 0.5, 40.0), _detail, 23, GOLD, _alpha * (1.0 - compact))


func _draw_route_arrow() -> void:
	var position_on_edge := route_exit
	var pulse := sin(_age * 5.0) * 5.0
	if route_heading.x != 0.0:
		position_on_edge.x = size.x - 56.0 if route_heading.x > 0.0 else 56.0
		position_on_edge.y = clampf(route_exit.y, size.y * 0.30, size.y * 0.74)
	else:
		position_on_edge.x = clampf(route_exit.x, size.x * 0.23, size.x * 0.77)
		position_on_edge.y = size.y - 54.0 if route_heading.y > 0.0 else 54.0

	var arrow := PackedVector2Array([
		Vector2(22, 0), Vector2(0, -16), Vector2(0, -7), Vector2(-16, -7),
		Vector2(-16, 7), Vector2(0, 7), Vector2(0, 16),
	])
	draw_set_transform(position_on_edge + route_heading * pulse, route_heading.angle())
	draw_colored_polygon(arrow, GOLD)
	arrow.append(arrow[0])
	draw_polyline(arrow, INK, 3.0, true)
	draw_set_transform(Vector2.ZERO)


func _key_width() -> float:
	if _key.is_empty():
		return 0.0
	return maxf(54.0, ThemeDB.fallback_font.get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 28.0)


func _draw_key(x: float, width: float, legend: String, clock: float, font_size: int) -> void:
	# Leave a beat between taps so the depression reads even while the world is frozen.
	var beat := fmod(clock, 1.32)
	var press := smoothstep(0.40, 0.52, beat) * (1.0 - smoothstep(0.69, 0.87, beat))
	if _press_left > 0.0 or Input.is_key_pressed(OS.find_keycode_from_string(legend)):
		press = 1.0
	var top := -40.0 + roundf(7.0 * press)
	var face := PAPER.lerp(GOLD, press)
	draw_rect(Rect2(x - 2, -42, width + 4, 55), Color(INK, _alpha))
	draw_rect(Rect2(x, -38, width, 49), Color(Color("8f6549"), _alpha))
	draw_rect(Rect2(x, top, width, 42), Color(face, _alpha))
	draw_rect(Rect2(x + 3, top + 2, width - 6, 2), Color(Color.WHITE, 0.8 * _alpha))
	var font := ThemeDB.fallback_font
	var baseline := top + (42.0 - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	draw_string(font, Vector2(x, baseline), legend, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, Color(INK, _alpha))


func _caption(at: Vector2, value: String, font_size: int, color: Color, opacity: float) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, at + Vector2(0, 2), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, Color(INK, opacity))
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, opacity))
