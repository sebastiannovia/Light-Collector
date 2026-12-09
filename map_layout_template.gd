extends Node2D

const OPENING_TUTORIAL := preload("res://gameplay/opening_tutorial.gd")
const UNDERGROUND_VISIBILITY := preload("res://gameplay/underground_visibility.gd")
const COMIC_SEQUENCE := preload("res://gameplay/comic_sequence.gd")


func _ready() -> void:
	var base := $"MapAreas/Main Base" as MapArea
	var cycle := $DayNight as DayNightCycle
	cycle.hold_first_day()
	var beacon := base.get_node("MainBaseBeacon") as ConstructionSite
	beacon.interacted.connect(cycle.release_first_day, CONNECT_ONE_SHOT)
	var visibility := UNDERGROUND_VISIBILITY.new()
	visibility.name = "UndergroundVisibility"
	visibility.player = $Player
	add_child(visibility)

	var comics := COMIC_SEQUENCE.new()
	comics.name = "ComicSequence"
	add_child(comics)
	comics.sequence_finished.connect(_on_comic_finished)
	comics.play_opening()

	var tutorial := OPENING_TUTORIAL.new()
	tutorial.name = "OpeningTutorial"
	add_child(tutorial)
	tutorial.setup($Player, $"MapAreas/Start", base)


func _on_comic_finished(sequence_name: String) -> void:
	if sequence_name == "boss":
		var inventory := $Player/PlayerInventory as PlayerInventory
		inventory.award_quest_item(&"your_friend")
		return
	if sequence_name == "opening":
		$Player.show_game_tip_once(
			"opening_world",
			"Your Home Is Gone",
			"The world is full of monsters that feed on any light source weak enough for them to consume. Your home is gone.\nYou will have to learn how to survive on your own.\n\nTIP\nWASD or Arrow Keys — Move\nSPACEBAR — Attack\nSHIFT — Dash\nE — Interact with objects\nESC — Open the menu and review previous tips"
		)
