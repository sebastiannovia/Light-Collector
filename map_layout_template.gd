extends Node2D

const OPENING_TUTORIAL := preload("res://gameplay/opening_tutorial.gd")
const UNDERGROUND_VISIBILITY := preload("res://gameplay/underground_visibility.gd")
const COMIC_SEQUENCE := preload("res://gameplay/comic_sequence.gd")
const TOWER_ENDING_CINEMATIC := preload("res://gameplay/tower_ending_cinematic.gd")
const STORY_OVERLAY := preload("res://gameplay/story_audit_overlay.gd")

var _story_overlay: StoryAuditOverlay
var _comics
var _ending_cinematic: TowerEndingCinematic
var _story_seen: Dictionary = {}
var _end_sequence_started := false


func _ready() -> void:
	var base := $"MapAreas/Main Base" as MapArea
	base.monster_spawning_enabled = false
	_light_base_paths(base)
	var cycle := $DayNight as DayNightCycle
	var game_completed := _is_game_completed()
	if _is_world_restored():
		cycle.restore_daylight_permanently()
	else:
		cycle.hold_tutorial_night()
	var beacon := base.get_node("MainBaseBeacon") as ConstructionSite
	beacon.interacted.connect(cycle.release_first_day, CONNECT_ONE_SHOT)
	beacon.construction_completed.connect(_start_final_tower_sequence, CONNECT_ONE_SHOT)
	var visibility := UNDERGROUND_VISIBILITY.new()
	visibility.name = "UndergroundVisibility"
	visibility.player = $Player
	add_child(visibility)

	_story_overlay = STORY_OVERLAY.new()
	_story_overlay.name = "StoryAuditOverlay"
	add_child(_story_overlay)
	_story_overlay.sequence_finished.connect(_on_story_sequence_finished)
	$Player.area_changed.connect(_on_player_area_changed)

	_comics = COMIC_SEQUENCE.new()
	_comics.name = "ComicSequence"
	add_child(_comics)
	_comics.sequence_finished.connect(_on_comic_finished)

	_play_main_menu_light_reveal()

	if game_completed:
		_end_sequence_started = true
		_ending_cinematic = TOWER_ENDING_CINEMATIC.new()
		_ending_cinematic.name = "TowerEndingCinematic"
		add_child(_ending_cinematic)
		if not _ending_cinematic.show_completed($Player, beacon):
			push_error("The saved completion state could not restore the tower ending scene.")
		_show_completion_and_hide_hud()
		return

	_comics.play_opening()
	var tutorial := OPENING_TUTORIAL.new()
	tutorial.name = "OpeningTutorial"
	add_child(tutorial)
	if not _is_world_restored():
		tutorial.first_enemy_defeated.connect(cycle.hold_first_day, CONNECT_ONE_SHOT)
	tutorial.setup($Player, $"MapAreas/Start", base)


func _play_main_menu_light_reveal() -> void:
	if not get_tree().has_meta(&"main_menu_light_reveal"):
		return
	get_tree().remove_meta(&"main_menu_light_reveal")

	var reveal_layer := $StartLightReveal as CanvasLayer
	var light := $StartLightReveal/Light as ColorRect
	var light_material := light.material as ShaderMaterial
	light_material.set_shader_parameter(&"radius", 1.35)
	reveal_layer.visible = true

	var reveal_tween := create_tween()
	reveal_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	reveal_tween.set_trans(Tween.TRANS_CUBIC)
	reveal_tween.set_ease(Tween.EASE_OUT)
	reveal_tween.tween_method(
		func(radius: float) -> void:
			light_material.set_shader_parameter(&"radius", radius),
		1.35,
		-0.08,
		0.92
	)
	reveal_tween.finished.connect(func() -> void:
		reveal_layer.visible = false
	)


func _light_base_paths(base: MapArea) -> void:
	var ground := base.get_node("GroundArt") as TileMapLayer
	var container := base.get_light_container()
	for cell in ground.get_used_cells():
		if not base.is_path_tile(cell):
			continue
		var markers: Array[LightPlacementMarker] = []
		var axis := Vector2.DOWN if base.is_path_tile(cell + Vector2i.RIGHT) or base.is_path_tile(cell + Vector2i.LEFT) else Vector2.RIGHT
		for side in [-1, 1]:
			var light := LightPlacementMarker.new()
			light.use_resin = true
			light.tutorial_interactable = true
			light.position = ground.map_to_local(cell) + axis * float(side) * base.grid_step * 0.3
			container.add_child(light)
			markers.append(light)
		base.mark_path_lit(cell, markers, true)


func _start_final_tower_sequence() -> void:
	var beacon := $"MapAreas/Main Base/MainBaseBeacon" as ConstructionSite
	if _end_sequence_started or not beacon.is_complete():
		return
	_end_sequence_started = true
	_ending_cinematic = TOWER_ENDING_CINEMATIC.new()
	_ending_cinematic.name = "TowerEndingCinematic"
	add_child(_ending_cinematic)
	var cinematic_played: bool = await _ending_cinematic.play($Player, beacon)
	if not cinematic_played:
		push_error("The final tower cinematic could not start; check the tower art and active Camera2D.")
		_end_sequence_started = false
		return
	$DayNight.restore_daylight_permanently()
	_save_world_restored()
	_comics.play_ending()


func _on_comic_finished(sequence_name: String) -> void:
	if sequence_name == "boss":
		var inventory := $Player/PlayerInventory as PlayerInventory
		inventory.award_quest_item(&"your_friend")
		return
	if sequence_name == "ending":
		_show_credits()
		return
	if sequence_name == "opening":
		$Player.show_game_tip_once(
			"opening_world",
			"Your Home Is Gone",
			"The world is full of monsters that feed on any light source weak enough for them to consume. Your home is gone.\nYou will have to learn how to survive on your own.\n\nTIP\nUse the WASD or arrow keys to move\nPress SPACEBAR to attack\nPress SHIFT to dash\nPress E to interact with objects\nPress ESC for menu and to see previous Tips"
		)


func _on_player_area_changed(area: MapArea) -> void:
	if not is_instance_valid(area):
		return
	if area.area_label == "Settlement" and not _story_seen.get("settlement", false):
		_story_seen["settlement"] = true
		_story_overlay.show_sequence("First entry: Settlement", [
			{"text": "Broken and abandoned buildings fill the clearing before you. No one has been here in decades."},
			{"text": "An uneasy feeling settles in your gut. This place seems strangely familiar."},
		])
	elif area.name == "Boss Cave Entrance" and not _story_seen.get("boss_cave_entrance", false):
		_story_seen["boss_cave_entrance"] = true
		_story_overlay.show_sequence("Boss cave entrance", [
			{"text": "A tension in the air makes the hair on your neck stand up. Your heartbeat is so very loud in the silence."},
		])
	elif area.name == "Boss_Cave":
		var boss := area.get_node_or_null("MainBoss")
		if boss and boss.has_method("show_room_intro"):
			boss.call("show_room_intro")
	elif area.area_label == "Main Base":
		var inventory := $Player/PlayerInventory as PlayerInventory
		if inventory.has_item(&"friends_light") and not _story_seen.get("friend_light_base", false):
			_story_seen["friend_light_base"] = true
			_story_overlay.show_sequence("A light reaches Main Base", [
				{"text": "A large light source should fit at the top of your tower."},
				{"text": "Its brightness only seems to increase the further away you get from the cavern. It can light up the whole forest, you are sure of this."},
				{"placeholder": "[PLACEHOLDER - Missing interaction: install a large light source at the top of the tower]", "text": "Put the light at the top of your tower."},
			])


func _on_story_sequence_finished(event_id: String) -> void:
	if event_id == "Credits":
		_save_game_completed()
		get_tree().set_meta(&"story_input_pause", true)
		get_tree().paused = true
		_show_completion_and_hide_hud()


func _show_credits() -> void:
	_story_overlay.show_sequence("Credits", [
		{"text": "A game made by 1st year students of the Game Arts programme at Novia University of Applied Sciences\n\nThis game was made in 4 weeks at the end of 2026 as our first ever group game project.\n\nProgramming done by:\nSebastián Martín Concepción\nSofiia Onyshchuk\n\nAssets and UI elements drawn by:\nIsac Häggman\nSofiia Onyshchuk\n\nCharacters, animations and comics drawn by:\nBegüm Işık\nIo Nylund\n\nMusic made by:\nSander Blomqvist\n\nThank you to everyone who participated for a great 4 weeks!\n\nThank you for playing Event Horizon!"},
	])


func _show_completion_and_hide_hud() -> void:
	_story_overlay.show_completion_state()
	call_deferred("_hide_ending_hud")


func _hide_ending_hud() -> void:
	for path in ["PlayerHUDLayer", "HandDrawnMinimapLayer", "Player/ProvisionalTipsLayer"]:
		var layer := get_node_or_null(path) as CanvasLayer
		if layer:
			layer.hide()


func _is_world_restored() -> bool:
	var progress := ConfigFile.new()
	if progress.load("user://world_progress.cfg") != OK:
		return false
	return bool(progress.get_value("world", "restored", false)) or bool(progress.get_value("ending", "completed", false))


func _is_game_completed() -> bool:
	var progress := ConfigFile.new()
	if progress.load("user://world_progress.cfg") != OK:
		return false
	return bool(progress.get_value("ending", "completed", false))


func _save_world_restored() -> void:
	var progress := ConfigFile.new()
	progress.load("user://world_progress.cfg")
	progress.set_value("world", "restored", true)
	var error := progress.save("user://world_progress.cfg")
	if error != OK:
		push_error("Could not save restored daylight: %s" % error)


func _save_game_completed() -> void:
	var progress := ConfigFile.new()
	progress.load("user://world_progress.cfg")
	progress.set_value("ending", "completed", true)
	progress.set_value("world", "restored", true)
	var error := progress.save("user://world_progress.cfg")
	if error != OK:
		push_error("Could not save the completed game state: %s" % error)
