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
	comics.play_opening()

	var tutorial := OPENING_TUTORIAL.new()
	tutorial.name = "OpeningTutorial"
	add_child(tutorial)
	tutorial.setup($Player, $"MapAreas/Start", base)
