extends Node2D

const OPENING_TUTORIAL := preload("res://gameplay/opening_tutorial.gd")


func _ready() -> void:
	var tutorial := OPENING_TUTORIAL.new()
	tutorial.name = "OpeningTutorial"
	add_child(tutorial)
	tutorial.setup($Player, $"MapAreas/Start", $"MapAreas/Main Base")
