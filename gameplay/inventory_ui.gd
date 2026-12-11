extends Control
class_name InventoryUI

const TEXT_PAGES := preload("res://UI/text_pages.gd")
const MAP_PAPER := preload("res://UI/map_paper.gd")
const INVENTORY_ART := preload("res://UI/inventory.png")
const ART_REGION := Rect2(180, 302, 2118, 1682)
const ART_SCALE := 0.25
const WINDOW_SIZE := ART_REGION.size * ART_SCALE
const SLOT_SIZE := Vector2(406, 276) * ART_SCALE
const SLOT_CENTERS: Array[Vector2] = [
	Vector2(543, 620), Vector2(990, 620), Vector2(1443, 621), Vector2(1889, 619),
	Vector2(559, 962), Vector2(1007, 965), Vector2(1461, 964), Vector2(1908, 965),
	Vector2(568, 1320), Vector2(1011, 1321), Vector2(1465, 1320), Vector2(1917, 1316),
	Vector2(585, 1663), Vector2(1032, 1663), Vector2(1480, 1663), Vector2(1944, 1664),
]
const HEADER_HEIGHT := 42.0
const BORDER_COLOR := Color("d69a55")
const TEXT_COLOR := Color("f4f0df")

var inventory: PlayerInventory
var _minimap: Control
var _is_open := false
var _slide_progress := 0.0
var _slide_tween: Tween
var _dragging_slot := -1
var _hovered_slot := -1
var _mouse_position := Vector2.ZERO

func configure(source: PlayerInventory, minimap: Control) -> void:
	inventory = source
	size = WINDOW_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_place_panel)
	set_minimap(minimap)
	mouse_exited.connect(_clear_hover)
	if not inventory.inventory_changed.is_connected(queue_redraw):
		inventory.inventory_changed.connect(queue_redraw)
	_place_panel()
	queue_redraw()

func set_minimap(minimap: Control) -> void:
	if minimap == _minimap:
		return
	if is_instance_valid(_minimap):
		_minimap.item_rect_changed.disconnect(_place_panel)
	_minimap = minimap
	if is_instance_valid(_minimap):
		_minimap.item_rect_changed.connect(_place_panel)
	_place_panel()

func toggle_panel() -> void:
	_set_open(not _is_open)

func _set_open(open: bool) -> void:
	_is_open = open
	GameAudio.play_sfx(&"menu_open_close", -7.0)
	if _slide_tween:
		_slide_tween.kill()
	if open:
		show()
	else:
		_dragging_slot = -1
		_clear_hover()
		queue_redraw()
	mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	var target := 1.0 if open else 0.0
	_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)
	_slide_tween.tween_method(_set_slide_progress, _slide_progress, target, inventory.panel_slide_duration * absf(target - _slide_progress))
	if not open:
		_slide_tween.tween_callback(hide)

func _set_slide_progress(progress: float) -> void:
	_slide_progress = progress
	_place_panel()

func _place_panel() -> void:
	var viewport_size := get_viewport_rect().size
	var top := 28.0
	if is_instance_valid(_minimap):
		var map_rect := _minimap.get_global_rect()
		top = map_rect.end.y + inventory.panel_minimap_gap
		if _minimap.anchor_top == 1.0:
			top = map_rect.position.y - inventory.panel_minimap_gap - size.y
	var open_x := maxf(0.0, viewport_size.x - size.x - inventory.panel_right_margin)
	position = Vector2(lerpf(viewport_size.x, open_x, _slide_progress), clampf(top, 0.0, maxf(0.0, viewport_size.y - size.y)))

func _clear_hover() -> void:
	_hovered_slot = -1
	queue_redraw()

func _draw() -> void:
	draw_texture_rect_region(INVENTORY_ART, Rect2(Vector2.ZERO, size), ART_REGION)
	if not inventory:
		return

	var slots := inventory.get_slots()
	for index in slots.size():
		var rect := _slot_rect(index)
		if index == _hovered_slot:
			draw_rect(rect, Color(1.0, 0.8, 0.44, 0.14))
			draw_rect(rect, Color("fbd491"), false, 1.5)
		if slots[index].quantity > 0 and index != _dragging_slot:
			_draw_stack(slots[index], rect.position)

	var feedback := inventory.get_feedback()
	if not feedback.is_empty():
		_draw_readable_text(Vector2(28, size.y - 24), feedback, 14, Color("ffd166"), size.x - 56.0)
	if _dragging_slot < 0:
		_draw_item_tooltip(slots)
	else:
		_draw_dragged_item(slots)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var slot := _slot_at(event.position)
		if inventory and slot >= 0:
			inventory.use_slot(slot)
			queue_redraw()
			accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var pressed_slot := _slot_at(event.position)
			if pressed_slot >= 0 and _has_item_at(pressed_slot):
				_dragging_slot = pressed_slot
				_mouse_position = event.position
				_hovered_slot = pressed_slot
				queue_redraw()
				accept_event()
		else:
			if _dragging_slot >= 0:
				var destination := _slot_at(event.position)
				if destination >= 0:
					inventory.move_item(_dragging_slot, destination)
				_dragging_slot = -1
				_hovered_slot = destination
				queue_redraw()
				accept_event()
	elif event is InputEventMouseMotion:
		_mouse_position = event.position
		var hovered := _slot_at(event.position)
		if hovered != _hovered_slot or _dragging_slot >= 0:
			_hovered_slot = hovered
			queue_redraw()

func _draw_item_tooltip(slots: Array[Dictionary]) -> void:
	if _hovered_slot < 0 or _hovered_slot >= slots.size() or slots[_hovered_slot].quantity <= 0:
		return
	var item_id: StringName = slots[_hovered_slot].item_id
	var definition := inventory.get_item_definition(item_id)
	var item_name := definition.display_name if definition and not definition.display_name.is_empty() else String(item_id)
	var description: String = definition.description if definition and not definition.description.is_empty() else "No description available."
	var font := ThemeDB.fallback_font
	var viewport_size := get_viewport_rect().size
	var tooltip_width := minf(264.0, maxf(144.0, viewport_size.x - 24.0))
	var text_width := tooltip_width - 36.0
	var title_lines := TEXT_PAGES.wrap_lines(item_name, font, 16, text_width)
	var lines := TEXT_PAGES.wrap_lines(description, font, 14, text_width)
	var tooltip_size := Vector2(tooltip_width, 32.0 + title_lines.size() * 19.0 + lines.size() * 18.0)
	var transform := get_global_transform_with_canvas()
	var scale_factor := Vector2(transform.x.length(), transform.y.length())
	var window_rect := Rect2(transform * Vector2.ZERO, size * scale_factor)
	var slot_rect := _slot_rect(_hovered_slot)
	var hovered_rect := Rect2(transform * slot_rect.position, SLOT_SIZE * scale_factor)
	var gap := 10.0
	var tooltip_screen_position := Vector2(-1.0, -1.0)
	var outside_candidates := [
		Vector2(window_rect.end.x + gap, hovered_rect.position.y),
		Vector2(window_rect.position.x - tooltip_size.x - gap, hovered_rect.position.y),
	]
	for candidate in outside_candidates:
		candidate.y = clampf(candidate.y, 0.0, maxf(0.0, viewport_size.y - tooltip_size.y))
		if candidate.x >= 0.0 and candidate.x + tooltip_size.x <= viewport_size.x:
			tooltip_screen_position = candidate
			break
	if tooltip_screen_position.x < 0.0:
		var nearby_candidates := [
			Vector2(hovered_rect.end.x + gap, hovered_rect.position.y),
			Vector2(hovered_rect.position.x - tooltip_size.x - gap, hovered_rect.position.y),
			Vector2(hovered_rect.position.x, hovered_rect.end.y + gap),
			Vector2(hovered_rect.position.x, hovered_rect.position.y - tooltip_size.y - gap),
		]
		for candidate in nearby_candidates:
			candidate.x = clampf(candidate.x, 0.0, maxf(0.0, viewport_size.x - tooltip_size.x))
			candidate.y = clampf(candidate.y, 0.0, maxf(0.0, viewport_size.y - tooltip_size.y))
			if not Rect2(candidate, tooltip_size).intersects(hovered_rect):
				tooltip_screen_position = candidate
				break
	if tooltip_screen_position.x < 0.0:
		tooltip_screen_position = Vector2(0.0, 0.0)
	var tooltip_position := transform.affine_inverse() * tooltip_screen_position
	MAP_PAPER.draw_panel(self, Rect2(tooltip_position, tooltip_size))
	var baseline := tooltip_position.y + 22.0
	for title_line in title_lines:
		draw_string(font, Vector2(tooltip_position.x + 18.0, baseline), title_line, HORIZONTAL_ALIGNMENT_LEFT, text_width, 16, MAP_PAPER.INK_COLOR)
		baseline += 19.0
	for line_index in lines.size():
		draw_string(font, Vector2(tooltip_position.x + 18.0, baseline), lines[line_index], HORIZONTAL_ALIGNMENT_LEFT, text_width, 14, MAP_PAPER.INK_COLOR)
		baseline += 18.0

func _draw_dragged_item(slots: Array[Dictionary]) -> void:
	if _dragging_slot < 0 or _dragging_slot >= slots.size():
		return
	var stack: Dictionary = slots[_dragging_slot]
	var origin := _mouse_position - SLOT_SIZE * 0.5
	var ghost_style := StyleBoxFlat.new()
	ghost_style.bg_color = Color("38424aee")
	ghost_style.border_color = Color("ffd166")
	ghost_style.set_border_width_all(2)
	ghost_style.set_corner_radius_all(5)
	draw_style_box(ghost_style, Rect2(origin, SLOT_SIZE))
	_draw_stack(stack, origin)


func _draw_stack(stack: Dictionary, origin: Vector2) -> void:
	var definition := inventory.get_item_definition(stack.item_id)
	if definition and definition.icon:
		_draw_slot_icon(definition, origin)
	elif definition:
		draw_circle(origin + SLOT_SIZE * 0.5, 13.0, definition.world_color)
	var font := ThemeDB.fallback_font
	var quantity := str(stack.quantity)
	var width := font.get_string_size(quantity, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_draw_readable_text(origin + Vector2(SLOT_SIZE.x - 5.0 - width, SLOT_SIZE.y - 6.0), quantity, 14, TEXT_COLOR)


func _draw_readable_text(point: Vector2, value: String, font_size: int, tint: Color, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, 3, Color("3c2824"))
	draw_string(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, tint)


func _draw_slot_icon(definition: ItemDefinition, slot_origin: Vector2) -> void:
	var icon := definition.icon
	var region := definition.icon_region
	if region.size.x <= 0.0 or region.size.y <= 0.0:
		region = Rect2(Vector2.ZERO, icon.get_size())
	var max_extent := 47.0 * definition.inventory_icon_scale
	var fitted_size := region.size * (max_extent / maxf(region.size.x, region.size.y))
	var center := slot_origin + Vector2(SLOT_SIZE.x * 0.5, SLOT_SIZE.y * 0.46)
	draw_texture_rect_region(icon, Rect2(center - fitted_size * 0.5, fitted_size), region)


func _slot_rect(slot: int) -> Rect2:
	var center := (SLOT_CENTERS[slot] - ART_REGION.position) * ART_SCALE
	return Rect2(center - SLOT_SIZE * 0.5, SLOT_SIZE)


func _slot_at(local_position: Vector2) -> int:
	if not inventory:
		return -1
	for index in SLOT_CENTERS.size():
		if _slot_rect(index).has_point(local_position):
			return index
	return -1


func _has_item_at(index: int) -> bool:
	var slots := inventory.get_slots()
	return index >= 0 and index < slots.size() and slots[index].quantity > 0