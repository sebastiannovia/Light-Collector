extends Control
class_name PlayerHUD

const MAP_PAPER := preload("res://UI/map_paper.gd")
const TEXT_PAGES := preload("res://UI/text_pages.gd")

var style: PlayerHUDStyle
var health := 100.0
var health_max := 100.0
var sleep := 100.0
var sleep_max := 100.0
var lights := 0
var resin_lights := 0
var player_level := 1
var _clock_angle := -PI
var _has_clock_time := false
var _clock_caption := ""
var _permanent_night := false
var _path_light_cost := 0
var attack_cooldown_progress := 1.0
var _player_screen_position := Vector2(-1.0, -1.0)
var _notifications: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(queue_redraw)

func configure(hud_style: PlayerHUDStyle, initial_health: float, maximum_health: float, initial_sleep: float, maximum_sleep: float, initial_lights: int) -> void:
	style = hud_style
	set_health(initial_health, maximum_health)
	set_sleep(initial_sleep, maximum_sleep)
	set_lights(initial_lights)
	queue_redraw()

func set_health(value: float, maximum: float) -> void:
	health_max = maxf(maximum, 0.0)
	health = clampf(value, 0.0, health_max)
	queue_redraw()

func set_sleep(value: float, maximum: float) -> void:
	sleep_max = maxf(maximum, 0.0)
	sleep = clampf(value, 0.0, sleep_max)
	queue_redraw()

func set_level(value: int) -> void:
	player_level = value
	queue_redraw()

func set_lights(value: int) -> void:
	lights = maxi(0, value)
	queue_redraw()

func set_resin_lights(value: int) -> void:
	resin_lights = maxi(0, value)
	queue_redraw()

func notify_item(item_name: String, quantity: int, icon: Texture2D = null, fallback_color: Color = Color("d69a55")) -> void:
	if not style or not style.notifications_enabled or quantity <= 0:
		return
	_notifications.append({
		"text": "+%d %s" % [quantity, item_name],
		"icon": icon,
		"color": fallback_color,
		"remaining": style.notification_duration,
	})
	while _notifications.size() > style.notification_limit:
		_notifications.pop_front()
	queue_redraw()

func notify_message(message: String, tint: Color = Color("ffd166")) -> void:
	if not style or not style.notifications_enabled or message.is_empty():
		return
	_notifications.append({
		"text": message,
		"icon": null,
		"color": tint,
		"remaining": style.notification_duration,
	})
	while _notifications.size() > style.notification_limit:
		_notifications.pop_front()
	queue_redraw()

func _process(delta: float) -> void:
	if _notifications.is_empty():
		return
	for index in range(_notifications.size() - 1, -1, -1):
		_notifications[index].remaining = float(_notifications[index].remaining) - delta
		if _notifications[index].remaining <= 0.0:
			_notifications.remove_at(index)
	queue_redraw()

func _draw() -> void:
	if not style:
		return
	if style.status_empty_texture and style.status_filled_texture:
		_draw_illustrated_status()
	else:
		_draw_status_hud()
		_draw_world_clock()
	if _has_clock_time:
		var baseline := style.status_position + Vector2(56.0, style.status_panel_size.y + 36.0)
		if style.status_empty_texture and style.status_filled_texture:
			baseline = Vector2(style.status_position.x, _place_art_region(Rect2(Vector2.ZERO, style.status_empty_texture.get_size())).end.y + 18.0)
		_draw_hint(_clock_caption, baseline)
	_draw_attack_cooldown()
	if _path_light_cost > 0:
		var hint := "[F] %d Light   •   [G] %d Resin Light" % [_path_light_cost, _path_light_cost]
		if _path_light_cost > 1:
			hint = "[F] %d Lights   •   [G] %d Resin Lights" % [_path_light_cost, _path_light_cost]
		_draw_hint(hint, Vector2(0, size.y - 62.0), size.x)
	_draw_notifications()


func _draw_hint(caption: String, baseline: Vector2, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	var alignment := HORIZONTAL_ALIGNMENT_CENTER if width > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string_outline(font, baseline, caption, alignment, width, 18, 5, Color("1b1323"))
	draw_string(font, baseline, caption, alignment, width, 18, Color("fff1cc"))


func set_attack_cooldown_progress(value: float) -> void:
	var updated := clampf(value, 0.0, 1.0)
	if not is_equal_approx(attack_cooldown_progress, updated):
		attack_cooldown_progress = updated
		queue_redraw()


func set_player_screen_position(value: Vector2) -> void:
	if _player_screen_position.distance_squared_to(value) > 0.25:
		_player_screen_position = value
		queue_redraw()


func _draw_attack_cooldown() -> void:
	if attack_cooldown_progress >= 0.999:
		return
	var viewport_rect := Rect2(Vector2.ZERO, size)
	if not viewport_rect.grow(60.0).has_point(_player_screen_position):
		return
	var bar_size := Vector2(58.0, 7.0)
	var bar_position := _player_screen_position + Vector2(34.0, -78.0)
	bar_position.x = clampf(bar_position.x, 2.0, maxf(2.0, size.x - bar_size.x - 2.0))
	bar_position.y = clampf(bar_position.y, 2.0, maxf(2.0, size.y - bar_size.y - 2.0))
	var bar_rect := Rect2(bar_position, bar_size)
	draw_rect(bar_rect, Color("211a29", 0.92))
	draw_rect(bar_rect, Color("f5e1b8", 0.95), false, 1.0)
	var fill_rect := Rect2(bar_position + Vector2.ONE, Vector2((bar_size.x - 2.0) * attack_cooldown_progress, bar_size.y - 2.0))
	if fill_rect.size.x > 0.0:
		draw_rect(fill_rect, Color("f2ce76"))


func set_path_light_cost(cost: int) -> void:
	if cost != _path_light_cost:
		_path_light_cost = cost
		queue_redraw()


func set_world_time(hour: float, is_night: bool, day_number: int, permanent_night: bool) -> void:
	_has_clock_time = true
	_permanent_night = permanent_night
	_clock_caption = "Day %d" % day_number
	if permanent_night:
		_clock_caption += "  •  Permanent night"
	elif day_number == DayNightCycle.DAY_SECONDS.size():
		_clock_caption += "  •  Final dusk" if is_night else "  •  Final dusk ahead"
	var dawn := DayNightCycle.NIGHT_END
	var dusk := DayNightCycle.NIGHT_START
	if permanent_night:
		_clock_angle = PI * 0.5
	elif is_night:
		var night_hour := dusk + fposmod(hour - dusk, DayNightCycle.HOURS_PER_CYCLE)
		_clock_angle = PI * clampf(inverse_lerp(dusk, dawn + DayNightCycle.HOURS_PER_CYCLE, night_hour), 0.0, 1.0)
	else:
		_clock_angle = lerpf(-PI, 0.0, clampf(inverse_lerp(dawn, dusk, hour), 0.0, 1.0))
	queue_redraw()


func _draw_illustrated_status() -> void:
	var art_rect := Rect2(Vector2.ZERO, style.status_empty_texture.get_size())
	draw_texture_rect(style.status_empty_texture, _place_art_region(art_rect), false)
	_draw_art_fill(style.health_art_region, health, health_max)
	_draw_art_fill(style.sleep_art_region, sleep, sleep_max)
	if lights > 0:
		_draw_art_fill(style.lights_art_region, 1.0, 1.0)
	if resin_lights > 0:
		_draw_art_fill(style.resin_lights_art_region, 1.0, 1.0)
	_draw_art_text(style.lights_count_region, str(lights), style.status_value_font_size, style.status_value_color)
	_draw_art_text(style.resin_lights_count_region, str(resin_lights), style.status_value_font_size, style.status_value_color)
	var caption_size := Vector2(250.0, 34.0)
	var level_region := Rect2(style.level_art_center - caption_size * 0.5, caption_size)
	if _has_clock_time and not _permanent_night:
		var clock_pivot := _place_art_region(Rect2(style.clock_art_center, Vector2.ZERO)).position
		_draw_clock_hand(clock_pivot, style.clock_hand_length * style.status_art_scale)
	_draw_art_text(level_region, "Lv. %d" % player_level, style.status_font_size, style.status_text_color)


func _place_art_region(region: Rect2) -> Rect2:
	return Rect2(style.status_position + region.position * style.status_art_scale, region.size * style.status_art_scale)


func _draw_art_fill(region: Rect2, value: float, maximum: float) -> void:
	if value <= 0.0 or maximum <= 0.0:
		return
	region.size.x *= clampf(value / maximum, 0.0, 1.0)
	draw_texture_rect_region(style.status_filled_texture, _place_art_region(region), region)


func _draw_art_text(region: Rect2, caption: String, font_size: int, color: Color) -> void:
	if caption.is_empty():
		return
	var font: Font = style.status_font if style.status_font else ThemeDB.fallback_font
	var rect := _place_art_region(region)
	var scaled_font_size := maxi(1, roundi(font_size * style.status_art_scale / 0.6))
	var text_width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, scaled_font_size).x
	if text_width > rect.size.x:
		scaled_font_size = maxi(1, floori(scaled_font_size * rect.size.x / text_width))
	var center_baseline := (font.get_ascent(scaled_font_size) - font.get_descent(scaled_font_size)) * 0.5
	var baseline := rect.position + Vector2(0, rect.size.y * 0.5 + center_baseline)
	draw_string_outline(font, baseline, caption, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, scaled_font_size, 5, Color("1b1323"))
	draw_string(font, baseline, caption, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, scaled_font_size, color)


func _draw_world_clock() -> void:
	if not _has_clock_time:
		return
	var center := style.status_position + Vector2(24.0, style.status_panel_size.y + 30.0)
	draw_circle(center, 22.0, MAP_PAPER.INK_COLOR, true, -1.0, true)
	draw_circle(center, 20.0, MAP_PAPER.PAPER_COLOR, true, -1.0, true)
	draw_circle(center + Vector2(0, -14), 2.5, Color("ffd166"), true, -1.0, true)
	draw_circle(center + Vector2(0, 14), 2.5, Color("ced3ff"), true, -1.0, true)
	if not _permanent_night:
		_draw_clock_hand(center, 15.0)


func _draw_clock_hand(center: Vector2, length: float) -> void:
	var tip := center + Vector2.from_angle(_clock_angle) * length
	var width := maxf(1.5, length * 0.11)
	var outline := Color("24182e")
	var fill := Color("fff1cc")
	draw_line(center, tip, outline, width + 2.0, true)
	draw_line(center, tip, fill, width, true)
	draw_circle(center, width + 1.0, outline, true, -1.0, true)
	draw_circle(center, width - 0.5, fill, true, -1.0, true)


func _draw_status_hud() -> void:
	var panel_rect := Rect2(style.status_position, style.status_panel_size)
	MAP_PAPER.draw_panel(self, panel_rect)
	var font: Font = style.status_font if style.status_font else ThemeDB.fallback_font
	var inner_width := maxf(1.0, style.status_panel_size.x - style.status_padding * 2.0)
	var bar_width := minf(style.status_bar_size.x, inner_width)
	var bar_size := Vector2(bar_width, style.status_bar_size.y)
	var row_pitch := bar_size.y + style.status_row_spacing + style.status_font_size + 2.0
	var first_row_y := style.status_position.y + style.status_padding
	_draw_status_bar(font, "%s  ·  Lv. %d" % [style.health_label, player_level], health, health_max, style.health_bar_color, first_row_y, bar_size, inner_width)
	_draw_status_bar(font, style.sleep_label, sleep, sleep_max, style.sleep_bar_color, first_row_y + row_pitch, bar_size, inner_width)
	var light_y := first_row_y + row_pitch * 2.0 + style.status_font_size
	var left := style.status_position.x + style.status_padding
	var right := style.status_position.x + style.status_panel_size.x - style.status_padding
	draw_string(font, Vector2(left, light_y), style.lights_label, HORIZONTAL_ALIGNMENT_LEFT, inner_width * 0.55, style.status_font_size, MAP_PAPER.INK_COLOR)
	var icon_center := Vector2(right - 48.0, light_y - style.status_font_size * 0.38)
	draw_circle(icon_center, style.lights_icon_radius, style.lights_icon_color)
	draw_circle(icon_center, style.lights_icon_center_radius, Color("fff5bf"))
	draw_string(font, Vector2(right - 32.0, light_y), str(lights), HORIZONTAL_ALIGNMENT_RIGHT, 32.0, style.status_value_font_size, MAP_PAPER.INK_COLOR)

func _draw_status_bar(font: Font, label: String, value: float, maximum: float, fill_color: Color, row_y: float, bar_size: Vector2, inner_width: float) -> void:
	var left := style.status_position.x + style.status_padding
	var label_y := row_y + style.status_font_size
	draw_string(font, Vector2(left, label_y), label, HORIZONTAL_ALIGNMENT_LEFT, inner_width, style.status_font_size, MAP_PAPER.INK_COLOR)
	var bar_position := Vector2(left, label_y + style.status_label_bar_gap)
	var bar_rect := Rect2(bar_position, bar_size)
	draw_style_box(_make_panel_style(style.status_bar_background, style.status_border_color.darkened(0.45), 1, style.status_corner_radius), bar_rect)
	var ratio := clampf(value / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0
	if ratio > 0.0:
		var fill_rect := Rect2(bar_position, Vector2(bar_size.x * ratio, bar_size.y))
		draw_style_box(_make_panel_style(fill_color, fill_color, 0, style.status_corner_radius), fill_rect)

func _draw_notifications() -> void:
	if not style.notifications_enabled or _notifications.is_empty():
		return
	var layouts: Array[Dictionary] = []
	var block_height := 0.0
	var font: Font = style.notification_font if style.notification_font else ThemeDB.fallback_font
	var configured_icon_size := minf(style.notification_icon_size, style.notification_size.y - 16.0)
	var text_width := maxf(32.0, style.notification_size.x - style.notification_horizontal_padding * 2.0 - configured_icon_size - style.notification_text_gap)
	for notice in _notifications:
		var lines := TEXT_PAGES.wrap_lines(str(notice.text), font, style.notification_font_size, text_width)
		var notice_height := maxf(style.notification_size.y, 22.0 + lines.size() * (style.notification_font_size + 4.0))
		layouts.append({"lines": lines, "height": notice_height})
		block_height += notice_height
	block_height += maxi(0, _notifications.size() - 1) * style.notification_spacing
	var first_y := size.y * 0.5 + style.notification_vertical_offset - block_height * 0.5
	for index in _notifications.size():
		var notice_data: Dictionary = _notifications[index]
		var layout: Dictionary = layouts[index]
		var notification_height: float = layout.height
		var remaining: float = notice_data.remaining
		var fade_alpha := 1.0
		if style.notification_fade_time > 0.0:
			fade_alpha = clampf(remaining / style.notification_fade_time, 0.0, 1.0)
		var origin := Vector2(style.notification_left_margin, first_y)
		var notification_rect := Rect2(origin, Vector2(style.notification_size.x, notification_height))
		var paper := MAP_PAPER.PAPER_COLOR
		paper.a *= fade_alpha
		MAP_PAPER.draw_panel(self, notification_rect, paper, Color(MAP_PAPER.INK_COLOR, fade_alpha), 8182 + index * 97)
		var item_icon: Texture2D = notice_data.icon
		var notice_icon_size := minf(style.notification_icon_size, notification_height - 16.0)
		var icon_rect := Rect2(origin + Vector2(style.notification_horizontal_padding, (notification_height - notice_icon_size) * 0.5), Vector2(notice_icon_size, notice_icon_size))
		if item_icon:
			draw_texture_rect(item_icon, icon_rect, false, Color(1.0, 1.0, 1.0, fade_alpha))
		else:
			draw_circle(icon_rect.get_center(), notice_icon_size * style.notification_fallback_icon_radius_ratio, notice_data.color)
		var text_left := origin.x + style.notification_horizontal_padding + notice_icon_size + style.notification_text_gap
		var lines: PackedStringArray = layout.lines
		var text_height := lines.size() * (style.notification_font_size + 4.0)
		var baseline := origin.y + (notification_height - text_height) * 0.5 + style.notification_font_size
		var text_color := Color(MAP_PAPER.INK_COLOR, fade_alpha)
		for line_index in lines.size():
			draw_string(font, Vector2(text_left, baseline + line_index * (style.notification_font_size + 4.0)), lines[line_index], HORIZONTAL_ALIGNMENT_LEFT, text_width, style.notification_font_size, text_color)
		first_y += notification_height + style.notification_spacing

func _make_panel_style(background: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = background
	panel.border_color = border
	panel.set_border_width_all(border_width)
	panel.set_corner_radius_all(radius)
	return panel
