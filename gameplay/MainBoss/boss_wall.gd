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
const MAP_PAPER := preload("res://UI/map_paper.gd")
const FLASHBACK_1 := preload("res://comics/flashback_1.png")
const FLASHBACK_2 := preload("res://comics/flashback_2.png")
const FLASHBACK_3 := preload("res://comics/flashback_3.png")
const FLASHBACK_4 := preload("res://comics/flashback_4.png")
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
var _blocked_entry_notice := false
var _first_tablet_description_seen := false
var _center_tablet_description_seen := false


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
		var at_passage := absf(feet.x) < HALF_PASSAGE and feet.y >= -200.0 and feet.y < -34.0
		if at_passage:
			if not _main_base_is_complete():
				if not _blocked_entry_notice:
					_blocked_entry_notice = true
					_show_audit_sequence("Tablet 5: tower required", [
						{"text": "You still have things to do. A tower to build."},
						{"text": "You can’t enter yet."},
					])
			else:
				_player._transition_to_area(_cave, "north", global_position)
		else:
			_blocked_entry_notice = false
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
	var expected_socket := _next_required_socket()
	if socket == 2 and not _center_tablet_description_seen:
		_center_tablet_description_seen = true
		_show_interaction_tip(explorer, "tablet_wall_center_description", "The Center Carving", "A large picture of a five-tailed fox has been carved into this rock. The center of it is missing.\nIt fills you with dread.")
		return true
	if socket != 2 and not _first_tablet_description_seen:
		_first_tablet_description_seen = true
		_show_interaction_tip(explorer, "tablet_wall_first_description", "A Carved Tablet Wall", "There is a picture carved into this rock. Part of it is missing.")
		return true
	if socket != expected_socket:
		_show_interaction_tip(explorer, "tablet_wall_order_hint", "The Tablet Wall", "The pictures in this rock seem to tell a story. To keep it clear, start with the leftmost one and work your way toward the right. Place the big center piece last.")
		return true
	var inventory := explorer.get_node_or_null("PlayerInventory") as PlayerInventory
	if not inventory:
		return false
	if not inventory.has_item(TABLETS[socket]):
		for tablet in TABLETS:
			if tablet != TABLETS[socket] and inventory.has_item(tablet):
				_show_interaction_tip(explorer, "tablet_wall_wrong_tablet", "Wrong Tablet", "The carving on this tablet doesn’t fit into this picture.")
				return true
		if TABLETS[socket] == &"tablet_1":
			_show_interaction_tip(explorer, "tablet_wall_missing_river", "The River Tablet", "The River Tablet was carried below ground. Search the catacombs.")
		else:
			_show_interaction_tip(explorer, "tablet_wall_missing_%s" % SOCKET_NAMES[socket].to_snake_case(), "Missing %s Tablet" % SOCKET_NAMES[socket], "You need the %s tablet." % SOCKET_NAMES[socket])
		return false
	if not inventory.remove_item(TABLETS[socket], 1):
		return false

	_place(socket)
	return true


func _draw() -> void:
	if _nearby_socket < 0:
		return
	var prompt := "[E] Place Tablet  ·  %s  (%d/%d)" % [
		SOCKET_NAMES[_nearby_socket], _placed_count(), TABLETS.size(),
	]
	var prompt_panel := Rect2(Vector2(SOCKET_X[_nearby_socket] - 225.0, 30.0), Vector2(450.0, 48.0))
	MAP_PAPER.draw_panel(self, prompt_panel)
	var where := Vector2(SOCKET_X[_nearby_socket] - 207.0, 61.0)
	var font := ThemeDB.fallback_font
	draw_string(font, where, prompt, HORIZONTAL_ALIGNMENT_CENTER, 414, MAP_PAPER.BODY_SIZE, MAP_PAPER.INK_COLOR)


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
	GameAudio.play_sfx(&"tablet_insert", -7.0)
	if socket == 2:
		GameAudio.play_sfx(&"tablet_5", -2.0)
	else:
		GameAudio.play_sfx(&"tablet_4", -3.0)
	_material.set_shader_parameter("inserted", _placed)
	_nearby_socket = -1
	queue_redraw()
	if _placed == ALL_PLACED:
		_roll_door()
	else:
		var flashback_index := _flashback_for_socket(socket)
		if flashback_index > 0:
			_play_flashback(flashback_index)
	_refresh_debug()


func _next_required_socket() -> int:
	for socket in [0, 1, 3, 4, 2]:
		if not _is_placed(socket):
			return socket
	return -1


func _flashback_for_socket(socket: int) -> int:
	match socket:
		0: return 1
		1: return 2
		3: return 3
		4: return 4
	return 0


func _play_flashback(index: int) -> void:
	# Flashback audio is a one-shot cue; keep the game quiet until the sequence ends.
	GameAudio.stop_music(0.0)
	GameAudio.play_sfx(StringName("flashback_%d" % index), -16.0)
	var event_id := "Flashback %d" % index
	var steps: Array[Dictionary] = []
	match index:
		1:
			steps = [
				{"text": "Your vision blurs and dizziness overtakes you."},
				{"text": "As you close your eyes to recover, a vision plays out before you."},
				{"image": FLASHBACK_1},
				{"text": "A small child plays with a fox in a field."},
				{"text": "The sun is warm. You have not a care in the world."},
				{"clear_image": true},
				{"text": "The vision fades as quickly as it appeared."},
				{"text": "…"},
				{"text": "Was that a memory?"},
			]
		2:
			steps = [
				{"text": "Everything blurs together. You see another vision."},
				{"image": FLASHBACK_2},
				{"text": "A home is cast in shadows and ravaged by monsters."},
				{"text": "The fox friend is agile enough to escape the attack, bringing with it its favourite playmate."},
				{"text": "Others are not so lucky. Familiar voices scream in agony as they are torn apart by gnashing teeth and their figures become engulfed in darkness."},
				{"clear_image": true},
				{"text": "…"},
				{"text": "You feel uneasy. The vision stirred something within you."},
				{"text": "Déjà-vu."},
				{"text": "Only this time there was no one there to save you."},
			]
		3:
			steps = [
				{"text": "You’re prepared for the vision this time."},
				{"image": FLASHBACK_3},
				{"text": "It’s your village, the way it was before the recent attack."},
				{"text": "A figure lays unconscious in the grass. On the hill at the edge of the trees is your fox friend."},
				{"text": "It hesitates."},
				{"text": "It can’t stay here with you. The people of this village wouldn’t allow it."},
				{"text": "If only you were conscious so you could tell it to stay. Or to say thank you. Or goodbye."},
				{"text": "The cold morning dew soothes your head wound as your friend disappears back into the woods."},
				{"clear_image": true},
			]
		4:
			steps = [
				{"text": "The image that appears before you is less vivid than the rest, but you can still make out a few details."},
				{"image": FLASHBACK_4},
				{"text": "The moon is high in the sky. Your friend sleeps in a burrow, illuminated by the soft glow of its own tail."},
				{"text": "That light always felt important. You’ve never seen another creature with one like it."},
				{"text": "In the shadows of the trees lurk monsters with gaping maws hungry for small, soft lights. Their eyes are too large and sensitive to face daylight, but perfect for consuming every last bit of a flickering candlelight."},
				{"text": "Your friend could only outrun them for so long. With your old home gone, there was nowhere left to go."},
				{"clear_image": true},
			]
	_show_audit_sequence(event_id, steps)


func _main_base_is_complete() -> bool:
	var beacon := get_node_or_null(^"../../Main Base/MainBaseBeacon") as ConstructionSite
	# The last stage installs the light recovered from the boss.
	return beacon != null and beacon.get_stage_count() > 1 and beacon.get_stage_index() >= beacon.get_stage_count() - 1


func _show_interaction_tip(player: PLAYER, tip_id: String, title: String, body: String) -> void:
	if not is_instance_valid(player):
		return
	if player.has_method("show_game_tip_once"):
		player.call("show_game_tip_once", tip_id, title, body)
	else:
		player._notify_message(body)


func _show_audit_sequence(event_id: String, steps: Array) -> void:
	var overlay := get_tree().get_first_node_in_group("story_audit_overlay")
	if overlay and overlay.has_method("show_sequence"):
		overlay.call("show_sequence", event_id, steps)


func _door_rest_position() -> Vector2:
	return (DOOR_PIVOT - CENTER_BOTTOM) * ART_SCALE


func _roll_door() -> void:
	GameAudio.play_sfx(&"boss_cave_opens", -2.0)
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
	_show_audit_sequence("Tablet 5: the passage opens", [
		{"text": "You’re prepared for it, but no vision comes."},
		{"text": "The cracks in the wall before you are all lit up and a rumble shakes the ground as the center stone that holds the largest carving rolls away."},
		{"text": "A passage has opened into the cave beyond. The air is stale and deathly quiet."},
		{"text": "You are standing on the edge of a black hole, looking into complete darkness. A gut feeling tells you that there’s no turning back once you enter."},
	])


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
	MAP_PAPER.style_panel(_debug_panel, Vector2(14.0, 12.0))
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
