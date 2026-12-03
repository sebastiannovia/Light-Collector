extends Resource
class_name ConstructionStage

@export var stage_name := "Stage"
@export var requirements: Array[ItemRequirement] = []
@export var visual_scene: PackedScene
@export var visual_texture: Texture2D
@export var visual_color := Color("9d7347")
