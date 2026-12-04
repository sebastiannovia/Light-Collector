extends Resource
class_name ConstructionConfig

@export var stages: Array[ConstructionStage] = []
@export var completed_texture: Texture2D
@export_range(0.05, 2.0, 0.01) var visual_scale := 1.0
## Solid footprint in the construction node's local coordinates.
@export var ground_footprint := Rect2()
@export_range(0.0, 100.0, 1.0) var occluded_opacity_percent := 20.0
