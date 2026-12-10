extends Control
class_name InventoryUI

const TEXT_PAGES := preload("res://UI/text_pages.gd")
const LIGHT := preload("res://gameplay/items/light.tres")
const WINDOW_SIZE := Vector2(520, 390)
const SLOT_SIZE := Vector2(64, 64)
const SLOT_GAP := 8.0
const GRID_ORIGIN := Vector2(18, 66)
const HEADER_HEIGHT := 48.0
const PANEL_COLOR := Color("152231ee")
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
var _light_count_label: Label

func configure(source: PlayerInventory, minimap: Control) -> void:
	inventory = source
	_minimap = minimap
	var grid_size := Vector2(inventory.columns, inventory.rows) * (SLOT_SIZE + Vector2.ONE * SLOT_GAP)
	size = WINDOW_SIZE.max(GRID_ORIGIN + grid_size - Vector2.ONE * SLOT_GAP + Vector2(18, 30))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_place_panel)
	if is_instance_valid(_minimap):
		_minimap.item_rect_changed.connect(_place_panel)
	mouse_exited.connect(_clear_hover)
	if not inventory.inventory_changed.is_connected(queue_redraw):
		inventory.inventory_changed.connect(queue_redraw)
	var actor := inventory.get_parent()
	if actor.has_signal("light_count_changed"):
		_light_count_label = Label.new()
		_light_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_light_count_label.mouse_filter = Control.MOUSE_FILTER_PASS
		_light_count_label.tooltip_text = LIGHT.description
		_light_count_label.add_theme_color_override(&"font_color", Color("ffd166"))
		add_child(_light_count_label)
		_light_count_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_light_count_label.offset_left = -212.0
		_light_count_label.offset_right = -50.0
		_light_count_label.offset_top = 12.0
		_set_light_count(int(actor.get("light_count")))
		actor.connect("light_count_changed", _set_light_count)
	_place_panel()
	queue_redraw()

func toggle_panel() -> void:
	_set_open(not _is_open)

func _set_light_count(count: int) -> void:
	_light_count_label.text = "%s  %d" % [LIGHT.display_name, count]

func _set_open(open: bool) -> void:
	_is_open = open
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
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL_COLOR
	panel.border_color = BORDER_COLOR
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(9)
	draw_style_box(panel, Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(0, 0, size.x, HEADER_HEIGHT), Color("263746"))
	draw_string(ThemeDB.fallback_font, Vector2(18, 31), "INVENTORY", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TEXT_COLOR)
	_draw_close_button()
	if not inventory:
		return

	var slots := inventory.get_slots()
	for row in inventory.rows:
		for column in inventory.columns:
			var index := row * inventory.columns + column
			var origin := _slot_origin(index)
			var filled: bool = index < slots.size() and slots[index].quantity > 0
			var slot_style := StyleBoxFlat.new()
			slot_style.bg_color = Color("38424a") if filled else Color("202b33")
			slot_style.border_color = Color("ffd166") if index == _hovered_slot else Color("9d7347") if filled else Color("59636a")
			slot_style.set_border_width_all(2 if index == _hovered_slot else 1)
			slot_style.set_corner_radius_all(5)
			draw_style_box(slot_style, Rect2(origin, SLOT_SIZE))
			if filled:
				var definition := inventory.get_item_definition(slots[index].item_id)
				if definition and definition.icon:
					_draw_slot_icon(definition.icon, origin)
				elif definition:
					draw_circle(origin + SLOT_SIZE * 0.5, 13.0, definition.world_color)
				draw_string(ThemeDB.fallback_font, origin + Vector2(4, 58), str(slots[index].quantity), HORIZONTAL_ALIGNMENT_RIGHT, 56, 14, TEXT_COLOR)

	var feedback := inventory.get_feedback()
	if not feedback.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(18, size.y - 12), feedback, HORIZONTAL_ALIGNMENT_LEFT, size.x - 36, 14, Color("ffd166"))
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
			if Rect2(size.x - 40, 6, 32, 32).has_point(event.position):
				_set_open(false)
				accept_event()
				return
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

func _draw_close_button() -> void:
	var button_rect := Rect2(size.x - 40, 6, 32, 32)
	var button_style := StyleBoxFlat.new()
	button_style.bg_color = Color("513b3e")
	button_style.border_color = Color("d69a55")
	button_style.set_border_width_all(1)
	button_style.set_corner_radius_all(5)
	draw_style_box(button_style, button_rect)
	var center := button_rect.position + button_rect.size * 0.5
	draw_line(center + Vector2(-5, -5), center + Vector2(5, 5), TEXT_COLOR, 2.0)
	draw_line(center + Vector2(5, -5), center + Vector2(-5, 5), TEXT_COLOR, 2.0)

func _draw_item_tooltip(slots: Array[Dictionary]) -> void:
	if _hovered_slot < 0 or _hovered_slot >= slots.size() or slots[_hovered_slot].quantity <= 0:
		return
	var item_id: StringName = slots[_hovered_slot].item_id
	var definition := inventory.get_item_definition(item_id)
	var item_name := definition.display_name if definition and not definition.display_name.is_empty() else String(item_id)
	var description: String = definition.description if definition and not definition.description.is_empty() else "No description available."
	if definition and (definition.restore_health > 0.0 or definition.restore_sleep > 0.0):
		var effects := PackedStringArray()
		if definition.restore_health > 0.0:
			effects.append("up to %s health" % definition.restore_health)
		if definition.restore_sleep > 0.0:
			effects.append("up to %s sleep" % definition.restore_sleep)
		description = description.trim_suffix("Right click to use").strip_edges()
		description += "\n\nRight click to restore %s." % " and ".join(effects)
	var lines := TEXT_PAGES.wrap_lines(description, ThemeDB.fallback_font, 12, 206.0)
	var tooltip_size := Vector2(224, 43 + lines.size() * 15)
	var origin := _slot_origin(_hovered_slot)
	var tooltip_position := origin + Vector2(SLOT_SIZE.x + 10, 0)
	if tooltip_position.x + tooltip_size.x > size.x - 6:
		tooltip_position.x = origin.x - tooltip_size.x - 10
	if tooltip_position.y + tooltip_size.y > size.y - 6:
		tooltip_position.y = size.y - tooltip_size.y - 6
	tooltip_position.y = maxf(HEADER_HEIGHT + 2, tooltip_position.y)
	var tooltip_style := StyleBoxFlat.new()
	tooltip_style.bg_color = Color("101923f5")
	tooltip_style.border_color = BORDER_COLOR
	tooltip_style.set_border_width_all(1)
	tooltip_style.set_corner_radius_all(6)
	draw_style_box(tooltip_style, Rect2(tooltip_position, tooltip_size))
	draw_string(ThemeDB.fallback_font, tooltip_position + Vector2(9, 18), item_name, HORIZONTAL_ALIGNMENT_LEFT, tooltip_size.x - 18, 14, Color("ffd166"))
	for line_index in lines.size():
		draw_string(ThemeDB.fallback_font, tooltip_position + Vector2(9, 36 + line_index * 15), lines[line_index], HORIZONTAL_ALIGNMENT_LEFT, tooltip_size.x - 18, 12, TEXT_COLOR)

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
	var definition := inventory.get_item_definition(stack.item_id)
	if definition and definition.icon:
		_draw_slot_icon(definition.icon, origin)
	elif definition:
		draw_circle(origin + SLOT_SIZE * 0.5, 13.0, definition.world_color)
	draw_string(ThemeDB.fallback_font, origin + Vector2(4, 58), str(stack.quantity), HORIZONTAL_ALIGNMENT_RIGHT, 56, 14, TEXT_COLOR)

func _draw_slot_icon(icon: Texture2D, slot_origin: Vector2) -> void:
	var icon_size := icon.get_size()
	var fitted_size := icon_size * (40.0 / maxf(icon_size.x, icon_size.y))
	var center := slot_origin + Vector2(SLOT_SIZE.x * 0.5, 28.0)
	draw_texture_rect(icon, Rect2(center - fitted_size * 0.5, fitted_size), false)

func _slot_origin(index: int) -> Vector2:
	var row := floori(float(index) / float(inventory.columns))
	var column := index % inventory.columns
	return GRID_ORIGIN + Vector2(column * (SLOT_SIZE.x + SLOT_GAP), row * (SLOT_SIZE.y + SLOT_GAP))

func _slot_at(local_position: Vector2) -> int:
	if not inventory:
		return -1
	var relative := local_position - GRID_ORIGIN
	if relative.x < 0.0 or relative.y < 0.0:
		return -1
	var stride := SLOT_SIZE + Vector2(SLOT_GAP, SLOT_GAP)
	var column := floori(relative.x / stride.x)
	var row := floori(relative.y / stride.y)
	if column < 0 or column >= inventory.columns or row < 0 or row >= inventory.rows:
		return -1
	var within_slot := Vector2(fmod(relative.x, stride.x), fmod(relative.y, stride.y))
	if within_slot.x >= SLOT_SIZE.x or within_slot.y >= SLOT_SIZE.y:
		return -1
	return row * inventory.columns + column

func _has_item_at(index: int) -> bool:
	var slots := inventory.get_slots()
	return index >= 0 and index < slots.size() and slots[index].quantity > 0
