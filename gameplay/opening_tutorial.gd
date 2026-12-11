extends Node

const PLAYER := preload("res://template_player.gd")
const MONSTER := preload("res://gameplay/Monsters/basic_monster.gd")
const JUMPER := preload("res://gameplay/Monsters/Jumper.tscn")
const HUD := preload("res://gameplay/tutorial_hud.gd")

const LEAP_DISTANCE := 210.0

signal first_enemy_defeated

enum Phase { APPROACH, WINDUP, DASH, LEAP, COUNTER, ATTACK, FIGHT, TRAVEL, INTRO, GATHER, INVENTORY, DONE }

var _phase := Phase.APPROACH
var _player: PLAYER
var _base: MapArea
var _jumper: MONSTER
var _hud: HUD
var _focus_target: Node2D
var _focus_offset := Vector2.ZERO
var _route_exit: Dictionary = {}
var _landing_point := Vector2.ZERO
var _leap_started_at := Vector2.ZERO
var _has_wood := false
var _has_stone := false
var _attack_key := "Space"
var _inventory: PlayerInventory
var _controls_hint: Control
var _owns_pause := false


func setup(player: PLAYER, start: MapArea, base: MapArea) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = player
	_base = base
	_inventory = player.get_node("PlayerInventory") as PlayerInventory
	_hide_controls_hint.call_deferred()
	_player.tutorial_exit_locked = true
	_player.area_changed.connect(_on_area_changed)
	for binding in InputMap.action_get_events(&"attack"):
		if binding is InputEventKey:
			var code: Key = binding.keycode
			if code == KEY_NONE:
				code = DisplayServer.keyboard_get_keycode_from_physical(binding.physical_keycode)
			_attack_key = OS.get_keycode_string(code)
			break

	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	_hud = HUD.new()
	layer.add_child(_hud)

	_jumper = JUMPER.instantiate() as MONSTER
	_jumper.name = "TutorialJumper"
	_jumper.scripted_encounter = true
	_jumper.starting_health = 100
	_jumper.attack_damage = 0.0
	_jumper.attack_windup = 0.5
	_jumper.attack_travel_time = 0.25
	_jumper.chase_speed = 540.0
	_jumper.position = Vector2(680.0, start.to_local(player.global_position).y)
	start.add_child(_jumper)
	_jumper.attack_finished.connect(_on_leap_finished)
	_jumper.defeated.connect(_on_jumper_defeated, CONNECT_ONE_SHOT)
	_approach_jumper("Watch the Jumper")


func _hide_controls_hint() -> void:
	if is_instance_valid(_player.player_hud):
		_controls_hint = _player.player_hud.get_node_or_null("../ControlsHint") as Control
		if _controls_hint:
			_controls_hint.hide()


func _process(delta: float) -> void:
	if not is_instance_valid(_hud):
		return
	_hud.focus = _screen_focus()
	_hud.route_heading = Vector2.ZERO
	if _phase == Phase.TRAVEL and not _player.transitioning and not _route_exit.is_empty():
		_hud.route_heading = _route_exit.heading
		_hud.route_exit = _player.get_viewport().get_canvas_transform() * (_route_exit.position as Vector2)
	var show_landing := _phase == Phase.WINDUP or _phase == Phase.DASH or _phase == Phase.LEAP
	_hud.landing = _player.get_viewport().get_canvas_transform() * (_landing_point + Vector2(0, 68)) if show_landing else Vector2.INF
	if show_landing:
		_hud.landing_radius = _jumper.attack_impact_radius * _player.camera.zoom.x
	if not get_tree().paused or _owns_pause:
		_hud.refresh(delta)
	if get_tree().paused:
		return
	match _phase:
		Phase.APPROACH:
			if _player.global_position.distance_to(_jumper.global_position) <= LEAP_DISTANCE + 1.0:
				_begin_leap()
		Phase.WINDUP:
			_landing_point = _player.global_position
		Phase.COUNTER:
			if not _player.is_attacking and _player.global_position.distance_to(_jumper.global_position) <= _player.attack_reach + 1.0:
				_player.stop_moving_for_tutorial()
				_phase = Phase.ATTACK
				_cue("Strike", "Catch it before it recovers", _attack_key, _jumper)
				_pause_for_input()
		Phase.INVENTORY:
			if _inventory.is_ui_visible():
				_finish_tutorial()


func _screen_focus() -> Vector2:
	if not is_instance_valid(_focus_target) or not _focus_target.is_visible_in_tree():
		return Vector2.INF
	return _player.get_viewport().get_canvas_transform() * (_focus_target.global_position + _focus_offset)


func _input(event: InputEvent) -> void:
	if not _owns_pause or event.is_echo():
		return
	if _phase == Phase.DASH and event is InputEventKey and event.pressed and event.keycode == KEY_SHIFT:
		get_viewport().set_input_as_handled()
		_phase = Phase.LEAP
		_leap_started_at = _player.global_position
		_player.tutorial_controls_locked = false
		_resume()
		_player.dash_for_tutorial(_dash_fallback_direction())
		_hud.acknowledge()
		_cue("", "", "", _jumper)
	elif _phase == Phase.ATTACK and event.is_action_pressed(&"attack"):
		get_viewport().set_input_as_handled()
		_phase = Phase.FIGHT
		_jumper.scripted_vulnerable = true
		_resume()
		_hud.acknowledge()
		_cue("Strike the Jumper", "", _attack_key, _jumper)
		_player.attack(_player.global_position.direction_to(_jumper.global_position))


func _dash_fallback_direction() -> Vector2:
	var position := _player.global_position
	var away := _jumper.global_position.direction_to(position)
	if away.is_zero_approx():
		away = Vector2.LEFT
	var area := _player.current_area
	var arena := Rect2(area.global_position, area.area_size).grow(-112.0)
	var distance := _player.dash_speed * _player.dash_duration
	var side := away.orthogonal()
	for direction in [away, side, -side]:
		if arena.has_point(position + direction * distance):
			return direction
	return position.direction_to(arena.get_center())


func _approach_jumper(instruction: String) -> void:
	_phase = Phase.APPROACH
	_player.move_toward_for_tutorial(_jumper, LEAP_DISTANCE)
	_cue(instruction, "The ring marks its landing", "", _jumper)


func _begin_leap() -> void:
	if not _jumper.start_scripted_attack(_player):
		return
	_player.stop_moving_for_tutorial()
	_player.tutorial_controls_locked = true
	_phase = Phase.WINDUP
	_landing_point = _player.global_position
	await get_tree().create_timer(0.44, false).timeout
	_landing_point = _jumper.lock_scripted_leap(_player.global_position)
	_phase = Phase.DASH
	_cue("Dash", "Invulnerable while dashing. Aim out of the ring.", "Shift", _player)
	_pause_for_input()


func _on_leap_finished() -> void:
	if _phase != Phase.LEAP:
		return
	if _player.global_position.distance_to(_landing_point) <= _jumper.attack_impact_radius or _player.global_position.distance_to(_leap_started_at) < 48.0:
		_approach_jumper("Dash beyond the ring")
		return
	_phase = Phase.COUNTER
	_player.move_toward_for_tutorial(_jumper, _player.attack_reach)
	_cue("Opening!", "", "", _jumper)


func _on_jumper_defeated() -> void:
	first_enemy_defeated.emit()
	_player.tutorial_exit_locked = false
	_phase = Phase.TRAVEL
	_route_exit = _find_route_exit(_player.current_area)
	_cue("Reach Main Base", "Follow the arrow to the next exit", "", null, Vector2.ZERO, 5.0)


func _on_area_changed(area: MapArea) -> void:
	if _phase != Phase.TRAVEL:
		return
	if area == _base:
		_phase = Phase.INTRO
		_play_base_intro.call_deferred()
	else:
		_route_exit = _find_route_exit(area)


func _find_route_exit(from_area: MapArea) -> Dictionary:
	# Breadth-first search through the actual connections, tracking the first exit for each route.
	var frontier: Array[MapArea] = [from_area]
	var first_exits: Dictionary[MapArea, Dictionary] = {from_area: {}}
	while not frontier.is_empty():
		var area: MapArea = frontier.pop_front()
		for exit in _player.get_path_exits(area):
			var next_area: MapArea = exit.area
			if first_exits.has(next_area):
				continue
			var first_exit := exit if area == from_area else first_exits[area]
			if next_area == _base:
				return first_exit
			first_exits[next_area] = first_exit
			frontier.append(next_area)
	return {}


func _play_base_intro() -> void:
	var beacon := _base.get_node("MainBaseBeacon") as ConstructionSite
	beacon.interacted.connect(_on_beacon_interacted, CONNECT_ONE_SHOT)
	_cue("Visit the beacon", "Press E at the supply container to resume the day", "E", beacon, beacon.get_deposit_position() - beacon.global_position)


func _on_beacon_interacted() -> void:
	_player.show_game_tip_sequence_once(
		"main_base_first_visit",
		"A Purpose for the Old Structure",
		PackedStringArray([
			"The base of an unfinished structure stands alone in the middle of the woods. It hasn’t been touched in a long time.",
			"Maybe you could make something out of this. Give it a purpose again.",
			"Together, you and this building will banish the monsters from this land.",
			"… But you will have to finish building it first.",
			"TIP\nCollect resources and deposit them in the box to the right of the building.",
			"You’ll need Wood, Stone, Clay and sometimes Resin.",
			"Wood can be collected from trees by pressing E",
			"Stone can be collected from rocks by pressing E",
			"Clay can be collected from beaches by pressing E",
			"Resin can be collected from Resin Trees by pressing E",
			"Empty deposits refill after two minutes.",
		])
	)
	_has_wood = _inventory.has_item(&"wood")
	_has_stone = _inventory.has_item(&"stone")
	_inventory.item_added.connect(_on_supply_collected)
	_phase = Phase.GATHER
	_hud.acknowledge()
	_guide_gathering()


func _on_supply_collected(item: StringName, quantity: int) -> void:
	if _phase != Phase.GATHER or quantity <= 0 or not _player.can_collect_resources():
		return
	if item == &"wood" and not _has_wood:
		_has_wood = true
	elif item == &"stone" and not _has_stone:
		_has_stone = true
	else:
		return
	_hud.acknowledge()
	_guide_gathering()


func _guide_gathering() -> void:
	if _has_wood and _has_stone:
		_phase = Phase.INVENTORY
		_cue("Open your pack", "Wood and stone collected", "I")
		return
	var supplies := "wood and stone"
	if _has_wood:
		supplies = "stone"
	elif _has_stone:
		supplies = "wood"
	_cue("Gather %s" % supplies, "Find trees and rocks outside Main Base")


func _finish_tutorial() -> void:
	_phase = Phase.DONE
	_inventory.item_added.disconnect(_on_supply_collected)
	_hud.acknowledge()
	_cue("Supplies ready", "You're ready to build")
	await get_tree().create_timer(2.0, false).timeout
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	fade.tween_property(_hud, "modulate:a", 0.0, 0.35)
	await fade.finished
	queue_free()


func _cue(title: String, detail := "", key := "", target: Node2D = null, offset := Vector2.ZERO, compact_after := 0.0) -> void:
	_hud.cue(title, detail, key, compact_after)
	_focus_target = target
	_focus_offset = offset


func _pause_for_input() -> void:
	_owns_pause = true
	_hud.waiting_for_input = true
	get_tree().set_meta(&"tutorial_input_pause", true)
	get_tree().paused = true


func _resume() -> void:
	_owns_pause = false
	_hud.waiting_for_input = false
	get_tree().remove_meta(&"tutorial_input_pause")
	get_tree().paused = false


func _exit_tree() -> void:
	if is_instance_valid(_player) and _player.is_inside_tree() and not _player.is_queued_for_deletion():
		_player.stop_moving_for_tutorial()
		_player.tutorial_controls_locked = false
		_player.tutorial_exit_locked = false
	if is_instance_valid(_controls_hint):
		_controls_hint.show()
	if _owns_pause:
		get_tree().remove_meta(&"tutorial_input_pause")
		get_tree().paused = false