extends Node2D

const OPENING_TUTORIAL := preload("res://gameplay/opening_tutorial.gd")


func _ready() -> void:
	var base := $"MapAreas/Main Base" as MapArea
	var cycle := $DayNight as DayNightCycle
	cycle.hold_first_day()
	var beacon := base.get_node("MainBaseBeacon") as ConstructionSite
	beacon.interacted.connect(cycle.release_first_day, CONNECT_ONE_SHOT)
	var tutorial := OPENING_TUTORIAL.new()
	tutorial.name = "OpeningTutorial"
	add_child(tutorial)
	tutorial.setup($Player, $"MapAreas/Start", base)
