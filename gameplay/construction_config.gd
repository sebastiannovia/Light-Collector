extends Resource
class_name ConstructionConfig

@export var stages: Array[ConstructionStage] = []
@export var completed_texture: Texture2D
@export_range(0.05, 2.0, 0.01) var visual_scale := 1.0
