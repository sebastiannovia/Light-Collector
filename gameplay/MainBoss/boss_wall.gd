@tool
extends Node2D

const PLAYER := preload("res://template_player.gd")
const WALL := preload("res://Assets/BossWall/BossWall.png")
const CLOSED_CENTER := preload("res://Assets/BossWall/BossWAll_center_no_tablets.png")
const LIT_CENTER := preload("res://Assets/BossWall/BossWAll_center_no_tablets_shinning.png")
const OPEN_CENTER := preload("res://Assets/BossWall/BossWAll_center_with_tablet_no_door.png")
const DOOR := preload("res://Assets/BossWall/Boss_center_stone_door.png")
const WALL_SHADER := preload("res://gameplay/MainBoss/boss_wall.gdshader")
const GATE_CINEMATIC := preload("res://gameplay/MainBoss/boss_gate_cinematic.gd")
const ACTION_FX := preload("res://gameplay/world_action_fx.gd")
const ROLL_DURATION := 1.85

const TABLETS: Array[StringName] = [&"tablet_1", &"tablet_2", &"tablet_5", &"tablet_3", &"tablet_4"]
const SOCKET_NAMES := ["River", "Skull", "Eye", "Flower", "Fishing"]
const SOCKET_X := [-1050.0, -656.0, 0.0, 684.0, 1082.0]
const ALL_PLACED := (1 << 5) - 1
const ART_SCALE := 0.442
const CENTER_BOTTOM := Vector2(3000, 2000)
const DOOR_PIVOT := Vector2(3000, 1290)
const HALF_PASSAGE := 350.0
const REACH := 168.0
const GOLD := Color("ffdb91")

@export var cave_path := ^"../../Boss_Cave"

var _material := ShaderMaterial.new()
var _cave: MapArea
var _door: Sprite2D
var _door_material: ShaderMaterial
var _cinematic: GATE_CINEMATIC
var _blocker: CollisionShape2D
var _roll: Tween
var _placed := 0
var _opened := false
var _nearby_socket := -1
var _player: PLAYER
var _debug_panel: PanelContainer
var _debug_text: Label


func _ready() -> void:
	_build_art()
	if Engine.is_editor_hint():
		return

	var area := get_parent() as MapArea
	_cave = get_node_or_null(cave_path) as MapArea
	var wall_body := StaticBody2D.new()
	wall_body.name = "WallCollision"
	wall_body.collision_layer = PLAYER.FURNITURE_COLLISION_MASK
	wall_body.collision_mask = 0
	add_child(wall_body)
	var left_edge := -position.x - 16.0
	var right_edge := area.area_size.x - position.x + 16.0
	_add_blocker(wall_body, left_edge, -HALF_PASSAGE)
	_add_blocker(wall_body, HALF_PASSAGE, right_edge)
	_blocker = _add_blocker(wall_body, -HALF_PASSAGE, HALF_PASSAGE)
	add_to_group("e_interactables")
	_cinematic = GATE_CINEMATIC.new()
	_cinematic.name = "GateCinematic"
	add_child(_cinematic)

	if OS.is_debug_build():
		_build_debug_panel()


func _build_art() -> void:
	var background := Sprite2D.new()
	background.name = "StoneFlanks"
	background.texture = WALL
	background.position.y = -WALL.get_height() * 0.5
	background.material = _make_wall_material("wall_flanks")
	add_child(background)

	_add_center_layer("TunnelRecess", OPEN_CENTER, _make_wall_material("recess_only"))

	_door = Sprite2D.new()
	_door.name = "RollingDoor"
	_door.texture = DOOR
	_door.scale = Vector2.ONE * ART_SCALE
	_door.offset = DOOR.get_size() * 0.5 - DOOR_PIVOT
	_door.position = _door_rest_position()
	_door_material = _make_wall_material("rolling_door")
	_door.material = _door_material
	add_child(_door)
	_door.hide()

	_material = _make_wall_material()
	_material.set_shader_parameter("lit_wall", LIT_CENTER)
	_material.set_shader_parameter("door", DOOR)
	_add_center_layer("GateMural", CLOSED_CENTER, _material)


func _make_wall_material(mode := "") -> ShaderMaterial:
	var wall_material := ShaderMaterial.new()
	wall_material.shader = WALL_SHADER
	wall_material.set_shader_parameter("open_wall", OPEN_CENTER)
	if not mode.is_empty():
		wall_material.set_shader_parameter(mode, true)
	return wall_material


func _add_center_layer(layer_name: String, texture: Texture2D, wall_material: ShaderMaterial) -> void:
	var center := Sprite2D.new()
	center.name = layer_name
	center.texture = texture
	center.position.y = -texture.get_height() * ART_SCALE * 0.5
	center.scale = Vector2.ONE * ART_SCALE
	center.material = wall_material
	add_child(center)


func _add_blocker(body: StaticBody2D, left: float, right: float) -> CollisionShape2D:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(right - left, 36.0)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = Vector2((left + right) * 0.5, -18.0)
	body.add_child(collision)
	return collision


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("map_player") as PLAYER
	if _opened and _cave and is_instance_valid(_player) and _player.current_area == get_parent() and not _player.transitioning:
		var feet := to_local(_player.feet_collision.global_position)
		if absf(feet.x) < HALF_PASSAGE and feet.y >= -200.0 and feet.y < -34.0:
			_player._transition_to_area(_cave, "north", global_position)
	var socket := _socket_for_player(_player)
	if socket != _nearby_socket:
		_nearby_socket = socket
		queue_redraw()
	if _debug_panel and (not _player or _player.current_area != get_parent()):
		_debug_panel.hide()


func _socket_for_player(player: PLAYER) -> int:
	if not is_instance_valid(player) or not is_visible_in_tree() or player.current_area != get_parent():
		return -1
	if _placed == ALL_PLACED:
		return -1
	var feet := to_local(player.feet_collision.global_position)
	if feet.y < -2.0 or feet.y > REACH:
		return -1
	var nearest := -1
	var nearest_distance := REACH
	for slot in TABLETS.size():
		if _is_placed(slot):
			continue
		var distance := absf(feet.x - SOCKET_X[slot])
		if distance < nearest_distance:
			nearest = slot
			nearest_distance = distance
	return nearest


func is_player_nearby() -> bool:
	return _socket_for_player(_player) != -1


func interact(player: Node) -> bool:
	var explorer := player as PLAYER
	var socket := _socket_for_player(explorer)
	if socket == -1:
		return false
	var inventory := explorer.get_node_or_null("PlayerInventory") as PlayerInventory
	if not inventory or not inventory.remove_item(TABLETS[socket], 1):
		if TABLETS[socket] == &"tablet_1":
			explorer._notify_message("The River Tablet was carried below ground. Search the catacombs.")
		else:
			explorer._notify_message("You need the %s tablet." % SOCKET_NAMES[socket])
		return false

	_place(socket)
	return true


func _draw() -> void:
	if _nearby_socket < 0:
		return
	var prompt := "[E] Place Tablet  ·  %s  (%d/%d)" % [
		SOCKET_NAMES[_nearby_socket], _placed_count(), TABLETS.size(),
	]
	var where := Vector2(SOCKET_X[_nearby_socket] - 225.0, 64.0)
	var font := ThemeDB.fallback_font
	draw_string_outline(font, where, prompt, HORIZONTAL_ALIGNMENT_CENTER, 450, 25, 7, Color("20192a"))
	draw_string(font, where, prompt, HORIZONTAL_ALIGNMENT_CENTER, 450, 25, GOLD)


func _is_placed(socket: int) -> bool:
	return (_placed & (1 << socket)) != 0


func _placed_count() -> int:
	var count := 0
	for slot in TABLETS.size():
		count += int(_is_placed(slot))
	return count


func _place(socket: int) -> void:
	if _is_placed(socket):
		return
	_placed |= 1 << socket
	_material.set_shader_parameter("inserted", _placed)
	_nearby_socket = -1
	queue_redraw()
	if _placed == ALL_PLACED:
		_roll_door()
	_refresh_debug()


func _door_rest_position() -> Vector2:
	return (DOOR_PIVOT - CENTER_BOTTOM) * ART_SCALE


func _roll_door() -> void:
	if _debug_panel:
		_debug_panel.hide()
	if is_instance_valid(_player) and _player.current_area == get_parent():
		_cinematic.begin(_player, to_global(Vector2(0, -315)))
	_roll = create_tween()
	_roll.tween_method(_cinematic.frame_in, 0.0, 1.0, GATE_CINEMATIC.TRANSITION_DURATION)
	_roll.tween_callback(_reveal_passage)
	_roll.tween_method(_set_door_progress, 0.0, 1.0, ROLL_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_roll.parallel().tween_method(_cinematic.shake, 0.0, 1.0, ROLL_DURATION)
	_roll.parallel().tween_callback(_shed_stone_dust.bind(Vector2(240, -340))).set_delay(0.27)
	_roll.parallel().tween_callback(_shed_stone_dust.bind(Vector2(-170, -375))).set_delay(0.63)
	_roll.parallel().tween_callback(_shed_stone_dust.bind(Vector2(280, -170))).set_delay(1.05)
	_roll.tween_callback(_door.hide)
	_roll.tween_interval(0.16)
	_roll.tween_method(_cinematic.frame_out, 0.0, 1.0, GATE_CINEMATIC.TRANSITION_DURATION)
	_roll.tween_callback(_open_passage)


func _reveal_passage() -> void:
	_door_material.set_shader_parameter("wall_top_left", to_global(-CENTER_BOTTOM * ART_SCALE))
	_door_material.set_shader_parameter("wall_size", CENTER_BOTTOM * Vector2(2.0, 1.0) * ART_SCALE * global_scale.abs())
	_material.set_shader_parameter("unsealed", true)
	_door.show()


func _shed_stone_dust(at: Vector2) -> void:
	ACTION_FX.burst(self, to_global(at), ACTION_FX.Kind.STONE, z_index + 4, Vector2.DOWN, Color("7a7164"))


func _set_door_progress(progress: float) -> void:
	var anchor := _door_rest_position()
	var angle := TAU * progress
	_door.position = anchor + Vector2(-anchor.y * angle, -absf(sin(angle * 2.0)) * 13.0)
	_door.rotation = angle


func _open_passage() -> void:
	_opened = true
	_cinematic.finish()
	_blocker.set_deferred("disabled", true)
	_refresh_debug()


func _input(event: InputEvent) -> void:
	if not _debug_panel or not is_visible_in_tree():
		return
	if event is InputEventKey and event.keycode == KEY_F10 and event.pressed and not event.echo:
		_debug_panel.visible = not _debug_panel.visible
		get_viewport().set_input_as_handled()


func _build_debug_panel() -> void:
	var layer := CanvasLayer.new()
	layer.name = "BossGateDebugLayer"
	layer.layer = 21
	add_child(layer)
	_debug_panel = PanelContainer.new()
	_debug_panel.name = "BossGateDebug"
	_debug_panel.position = Vector2(28, 252)
	_debug_panel.custom_minimum_size.x = 330
	layer.add_child(_debug_panel)
	_debug_panel.hide()

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	_debug_panel.add_child(content)
	_debug_text = Label.new()
	content.add_child(_debug_text)
	for socket in TABLETS.size():
		var row := HBoxContainer.new()
		content.add_child(row)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = SOCKET_NAMES[socket]
		row.add_child(label)
		_debug_button(row, "Give", _give_tablet.bind(socket))
		_debug_button(row, "Insert", _place.bind(socket))
	_debug_button(content, "Give all tablets", _give_all)
	_debug_button(content, "Reset wall", _reset_wall)
	_refresh_debug()


func _debug_button(parent: Control, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)


func _give_tablet(socket: int) -> void:
	var inventory := _player.get_node_or_null("PlayerInventory") as PlayerInventory if is_instance_valid(_player) else null
	if inventory and not inventory.has_item(TABLETS[socket]):
		inventory.add_item(TABLETS[socket], 1)


func _give_all() -> void:
	for socket in TABLETS.size():
		_give_tablet(socket)


func _refresh_debug() -> void:
	if _debug_text:
		var state := "Open" if _opened else ("Opening" if _placed == ALL_PLACED else "Sealed")
		_debug_text.text = "Boss Gate  ·  %d/%d  ·  %s" % [_placed_count(), TABLETS.size(), state]


func _reset_wall() -> void:
	if _roll and _roll.is_running():
		_roll.kill()
	_cinematic.finish()
	_placed = 0
	_opened = false
	_door.hide()
	_set_door_progress(0.0)
	_material.set_shader_parameter("inserted", 0)
	_material.set_shader_parameter("unsealed", false)
	if is_instance_valid(_player):
		var feet := to_local(_player.feet_collision.global_position)
		if absf(feet.x) < HALF_PASSAGE + 40.0 and absf(feet.y) < 60.0:
			_player.global_position += Vector2.DOWN * (70.0 - feet.y)
	_blocker.set_deferred("disabled", false)
	_refresh_debug()

func _exit_tree() -> void:
	if is_instance_valid(_cinematic):
		_cinematic.finish()
