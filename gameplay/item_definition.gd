extends Resource
class_name ItemDefinition

@export var item_id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export_range(1, 999999, 1) var max_stack_size := 99
@export_range(1, 999999, 1) var max_carry_quantity := 99
@export var icon: Texture2D
@export var icon_region := Rect2()
@export_range(0.5, 2.0, 0.05) var inventory_icon_scale := 1.0
@export var ground_icons: Array[Texture2D] = []
@export_range(16.0, 192.0, 1.0) var ground_icon_size := 48.0
@export var world_color := Color("d69a55")
@export var drop_scene: PackedScene
@export var keep_on_faint := false
@export_range(0.0, 1000.0, 1.0) var restore_health := 0.0
@export_range(0.0, 1000.0, 1.0) var restore_sleep := 0.0
