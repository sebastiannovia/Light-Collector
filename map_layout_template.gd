extends Node2D

const OPENING_TUTORIAL := preload("res://gameplay/opening_tutorial.gd")
const UNDERGROUND_VISIBILITY := preload("res://gameplay/underground_visibility.gd")
const COMIC_SEQUENCE := preload("res://gameplay/comic_sequence.gd")
const BEACON_CINEMATIC := preload("res://gameplay/MainBoss/boss_gate_cinematic.gd")
const STORY_OVERLAY := preload("res://gameplay/story_audit_overlay.gd")

var _story_overlay: StoryAuditOverlay
var _story_seen: Dictionary = {}
var _end_sequence_started := false


func _ready() -> void:
	var base := $"MapAreas/Main Base" as MapArea
	base.monster_spawning_enabled = false
	_light_base_paths(base)
	var cycle := $DayNight as DayNightCycle
	cycle.hold_first_day()
	var beacon := base.get_node("MainBaseBeacon") as ConstructionSite
	beacon.interacted.connect(cycle.release_first_day, CONNECT_ONE_SHOT)
	beacon.interacted.connect(_on_main_base_interacted.bind(beacon))
	beacon.construction_completed.connect(_play_beacon_completion.bind(beacon), CONNECT_ONE_SHOT)
	var visibility := UNDERGROUND_VISIBILITY.new()
	visibility.name = "UndergroundVisibility"
	visibility.player = $Player
	add_child(visibility)

	_story_overlay = STORY_OVERLAY.new()
	_story_overlay.name = "StoryAuditOverlay"
	add_child(_story_overlay)
	_story_overlay.sequence_finished.connect(_on_story_sequence_finished)
	$Player.area_changed.connect(_on_player_area_changed)

	var comics := COMIC_SEQUENCE.new()
	comics.name = "ComicSequence"
	add_child(comics)
	comics.sequence_finished.connect(_on_comic_finished)
	comics.play_opening()

	var tutorial := OPENING_TUTORIAL.new()
	tutorial.name = "OpeningTutorial"
	add_child(tutorial)
	tutorial.setup($Player, $"MapAreas/Start", base)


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
			light.position = ground.map_to_local(cell) + axis * float(side) * base.grid_step * 0.3
			container.add_child(light)
			markers.append(light)
		base.mark_path_lit(cell, markers, true)


func _play_beacon_completion(beacon: ConstructionSite) -> void:
	var cinematic := BEACON_CINEMATIC.new()
	add_child(cinematic)
	cinematic.begin($Player, beacon.global_position + Vector2.UP * 160.0)
	var shot := cinematic.create_tween()
	shot.tween_method(cinematic.frame_in, 0.0, 1.0, 0.64)
	shot.tween_method(cinematic.shake, 0.0, 1.0, 1.85)
	shot.tween_method(cinematic.frame_out, 0.0, 1.0, 0.64)
	await shot.finished
	cinematic.finish()
	cinematic.queue_free()


func _on_comic_finished(sequence_name: String) -> void:
	if sequence_name == "boss":
		var inventory := $Player/PlayerInventory as PlayerInventory
		inventory.award_quest_item(&"your_friend")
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
	elif area.area_label == "Main Base":
		var inventory := $Player/PlayerInventory as PlayerInventory
		if inventory.has_item(&"friends_light") and not _story_seen.get("friend_light_base", false):
			_story_seen["friend_light_base"] = true
			_story_overlay.show_sequence("Your friend’s light reaches Main Base", [
				{"text": "The light crystal from your friend’s tail seems to be the perfect size and brightness to fit at the top of your tower."},
				{"text": "Its brightness only seems to increase the further away you get from the cavern. It can light up the whole forest, you are sure of this."},
				{"placeholder": "[PLACEHOLDER - Missing interaction: install Your Friend’s Light at the top of the tower]", "text": "Put the light at the top of your tower."},
			])


func _on_main_base_interacted(beacon: ConstructionSite) -> void:
	if _end_sequence_started or not beacon.is_complete():
		return
	var inventory := $Player/PlayerInventory as PlayerInventory
	if not inventory.has_item(&"friends_light"):
		return
	_end_sequence_started = true
	_story_overlay.show_sequence("End comic", [
		{"text": "The tower isn’t your prettiest work but it’s sturdy enough to hold your weight as you climb to the top."},
		{"placeholder": "[PLACEHOLDER - Missing End Comic panel 1 illustration]", "text": "As you take out the large crystal from your pack the fox pup in your pocket squirms its way out and back onto your shoulder to watch."},
		{"placeholder": "[PLACEHOLDER - Missing animation: crystal placement and resin rings spinning]", "text": "The light slots into place between the rings of resin. It brightens even more then, almost blinding you. It might as well be the sun.\nYour friend paws at one of the rings of resin and they start to spin, slowly at first but accelerating quickly. Shielding the precious light at the center."},
		{"placeholder": "[PLACEHOLDER - Missing End Comic panel 2 illustration and world-lighting effects]", "text": "The light illuminates the treetops as far as you can see. It shines all the way back into the entrance of the big cave. It reflects on the surface of the lake. It glints in the broken structures of your childhood home.\nPillars of dust clouds rise from the ground all around you as hordes of monsters are evaporated by the light."},
		{"placeholder": "[PLACEHOLDER - Missing End Comic panel 3 illustration]", "text": "You haven’t seen sunlight in a while. Now it’s finally back, not just in the world but in your heart."},
			{"placeholder": "[PLACEHOLDER - Missing effect: End comic narration clears while panel 3 remains]"},
			{"placeholder": "[PLACEHOLDER - Missing effect: End comic final panel fades away]"},
		{"text": "THE END"},
	])


func _on_story_sequence_finished(event_id: String) -> void:
	if event_id == "End comic":
		_show_credits()


func _show_credits() -> void:
	_story_overlay.show_sequence("Credits", [
		{"text": "A game made by 1st year students of the Game Arts programme at Novia University of Applied Sciences\n\nThis game was made in 4 weeks at the end of 2026 as our first ever group game project.\n\nProgramming done by:\nSebastián Martín Concepción\nSofiia Onyshchuk\n\nAssets and UI elements drawn by:\nIsac Häggman\nSofiia Onyshchuk\n\nCharacters, animations and comics drawn by:\nBegüm Işık\nIo Nylund\n\nMusic made by:\nSander Blomqvist\n\nThank you to everyone who participated for a great 4 weeks!\n\nThank you for playing Event Horizon!"},
	])
