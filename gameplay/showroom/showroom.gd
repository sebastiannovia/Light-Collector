extends Node2D

const MAP_PAPER := preload("res://UI/map_paper.gd")

const MONSTER_SHOWCASES := [
	{"name": "Jumper", "scene": preload("res://gameplay/Monsters/Jumper.tscn")},
	{"name": "Charger", "scene": preload("res://gameplay/Monsters/Charger.tscn")},
	{"name": "Spinner", "scene": preload("res://gameplay/Monsters/Spinner.tscn")},
]
const TREE_SCENE := preload("res://gameplay/Gatherables/harvestable_tree.tscn")
const ROCK_SCENE := preload("res://gameplay/Gatherables/harvestable_rock.tscn")
const CONSTRUCTION_SCENE := preload("res://gameplay/construction/main_base_construction.tscn")
const BOSS_SCENE := preload("res://gameplay/MainBoss/MainBoss.tscn")
const MAP_TILESET := preload("res://MapTiles.tres")
const FOREST_TILESET := preload("res://Tiles/Forest Tiles/ForestMapTiles.tres")
const BRIDGE_TILESET := preload("res://Tiles/Bridges/BridgeTiles.tres")
const PATH_LIGHT := preload("res://light_placement_marker.gd")
const LIGHT_CORE := preload("res://gameplay/Monsters/monster_light_core.gd")
const CRAFTING_BENCH := preload("res://gameplay/crafting_bench.tscn")
const RESIN_TREE := preload("res://Assets/Resin/resin_tree_5.png")
const RESIN_GOOP := preload("res://Assets/Resin/side_resin_goop_05.png")
const ITEM_DROP_SCENE := preload("res://gameplay/item_drop.tscn")
const SHOWROOM_WIDTH := 4096.0
const GALLERY_TOP := 7168.0
const WATER_SOURCE := 4
const SHORE_SOURCE := 5
const FOREST_WATER_WALL_SOURCE := 31
const GALLERY_COLUMNS := 8
const GALLERY_CELL := Vector2(480.0, 260.0)
const GALLERY_IMAGE_MAX := Vector2(176.0, 150.0)

var _showroom_area: MapArea


func _ready() -> void:
	_showroom_area = get_node_or_null("MapAreas/Showroom") as MapArea
	if not _showroom_area:
		push_error("Showroom area is missing from the scene.")
		return

	var spawn_director := get_node_or_null("MonsterSpawnDirector")
	if spawn_director:
		spawn_director.process_mode = Node.PROCESS_MODE_DISABLED
	var day_night := get_node_or_null("DayNight") as CanvasModulate
	if day_night:
		day_night.process_mode = Node.PROCESS_MODE_DISABLED
		day_night.color = Color.WHITE

	_build_showroom_ground()
	_add_intro_sign()
	_add_monster_gallery()
	_add_mechanics_playground()
	_add_flowerfield_and_pond()
	_add_boss_playground()
	_build_asset_gallery()
	_add_hud_hint()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F1:
			get_viewport().set_input_as_handled()
			get_tree().paused = false
			get_tree().change_scene_to_file("res://gameplay/main_menu/main_menu.tscn")
		KEY_F6:
			var player := get_node_or_null("Player")
			if player and not get_tree().paused:
				get_viewport().set_input_as_handled()
				player.call("preview_faint_sequence")


func _build_showroom_ground() -> void:
	var background := Polygon2D.new()
	background.name = "ShowroomGround"
	background.polygon = PackedVector2Array([
		Vector2.ZERO,
		Vector2(SHOWROOM_WIDTH, 0.0),
		Vector2(SHOWROOM_WIDTH, _showroom_area.area_size.y),
		Vector2(0.0, _showroom_area.area_size.y),
	])
	background.color = Color("536f3b")
	background.z_index = -100
	_showroom_area.add_child(background)



func _add_intro_sign() -> void:
	_add_world_label(
		"LIGHT COLLECTOR  •  SHOWROOM",
		Vector2(90.0, 125.0),
		Vector2(1320.0, 74.0),
		36,
		Color("fff0bd"),
	)
	_add_world_label(
		"Safe Monsters  •  Gathering  •  Inventory  •  Construction  •  Lights",
		Vector2(90.0, 205.0),
		Vector2(1800.0, 42.0),
		20,
		Color("d8e6c6"),
	)
	_add_world_label(
		"ASSET WALKWAY",
		Vector2(90.0, GALLERY_TOP - 98.0),
		Vector2(1200.0, 50.0),
		27,
		Color("fff0bd"),
	)


func _add_monster_gallery() -> void:
	var state_names := ["IDLE", "WALKING", "ATTACKING"]
	var row_y := [520.0, 1260.0, 1990.0]
	var column_x := [650.0, 2048.0, 3446.0]
	for column in MONSTER_SHOWCASES.size():
		var entry: Dictionary = MONSTER_SHOWCASES[column]
		_add_world_label(
			str(entry["name"]).to_upper(),
			Vector2(column_x[column] - 290.0, 300.0),
			Vector2(580.0, 44.0),
			23,
			Color("ffd166"),
		)
		for row in state_names.size():
			var monster := (entry["scene"] as PackedScene).instantiate() as Node2D
			monster.name = "%s_%s" % [entry["name"], state_names[row].to_lower()]
			monster.position = Vector2(column_x[column], row_y[row])
			monster.call("set_showroom_preview", ["idle", "walk", "attack"][row])
			_showroom_area.add_child(monster)
			_add_world_label(
				"ATTACKING • RANDOM 1-3 SPINS" if entry["name"] == "Spinner" and row == 2 else state_names[row],
				Vector2(column_x[column] - 210.0, row_y[row] + 190.0),
				Vector2(420.0, 34.0),
				16,
				Color("d8e6c6"),
			)


func _add_mechanics_playground() -> void:
	_add_world_label(
		"TRY THE GAMEPLAY SYSTEMS  •  Walk along the display and press E at each station",
		Vector2(100.0, 2320.0),
		Vector2(3400.0, 44.0),
		20,
		Color("fff0bd"),
	)

	var player := get_node_or_null("Player")
	if player:
		player.set("respawn_area_override", _showroom_area)
		var inventory := player.get_node_or_null("PlayerInventory")
		if inventory:
			inventory.call("add_item", &"wood", 45)
			inventory.call("add_item", &"stone", 45)
			inventory.call("add_item", &"clay", 90)
			inventory.call("add_item", &"resin", 22)

	var rock := ROCK_SCENE.instantiate() as Node2D
	rock.name = "ShowroomRock"
	rock.position = Vector2(780.0, 2600.0)
	_showroom_area.add_child(rock)
	_add_world_label("ROCK  •  Press E to mine stone", Vector2(525.0, 2660.0), Vector2(510.0, 36.0), 16, Color("fff0bd"))

	var tree := TREE_SCENE.instantiate() as Node2D
	tree.name = "ShowroomTree"
	tree.position = Vector2(1570.0, 2600.0)
	_showroom_area.add_child(tree)
	_add_world_label("TREE  •  Press E to chop and collect wood", Vector2(1240.0, 2765.0), Vector2(660.0, 36.0), 16, Color("fff0bd"))

	var construction := CONSTRUCTION_SCENE.instantiate() as Node2D
	construction.name = "ShowroomConstruction"
	construction.position = Vector2(2730.0, 2600.0)
	_showroom_area.add_child(construction)
	_add_world_label("CONSTRUCTION  •  Press E to deposit resources", Vector2(2320.0, 2765.0), Vector2(850.0, 36.0), 16, Color("fff0bd"))

	var spawn := Marker2D.new()
	spawn.name = "PlayerSpawn"
	spawn.position = Vector2(2730, 2840)
	_showroom_area.add_child(spawn)

	_spawn_drop(&"wood", 4, Vector2(2110.0, 2600.0))
	_spawn_drop(&"stone", 3, Vector2(2200.0, 2600.0))
	_add_light_playground()
	_add_material_playground()


func _add_material_playground() -> void:
	var bench := CRAFTING_BENCH.instantiate() as Node2D
	bench.position = Vector2(3210, 2770)
	_showroom_area.add_child(bench)

	var resin_tree := TREE_SCENE.instantiate() as HarvestableTree
	resin_tree.name = "ShowroomResinTree"
	resin_tree.position = Vector2(2110, 3000)
	resin_tree.tree_textures = [RESIN_TREE]
	resin_tree.resin_overlay = RESIN_GOOP
	resin_tree.tree_scale = 0.62
	resin_tree.prompt_text = "[E] Tap Resin"
	resin_tree.hits_required = 2
	_showroom_area.add_child(resin_tree)
	_add_world_label("RESIN TREE  •  Press E to tap", Vector2(1840, 3040), Vector2(540, 36), 16, Color("fff0bd"))

	_spawn_drop(&"forest_mushroom", 3, Vector2(610, 2880))
	_spawn_drop(&"flower", 3, Vector2(900, 2880))
	_add_world_label("CONSUMABLES  •  Right-click to use", Vector2(515, 2930), Vector2(480, 36), 16, Color("fff0bd"))


func _add_light_playground() -> void:
	var ground := TileMapLayer.new()
	ground.name = "GroundArt"
	ground.tile_set = MAP_TILESET
	_showroom_area.add_child(ground)
	for column in range(12, 15):
		ground.set_cell(Vector2i(column, 12), 2, Vector2i.ZERO)
	_add_world_label("PATH LIGHTS  •  F Normal  •  G Resin", Vector2(2970, 3370), Vector2(1000, 35), 16, Color("fff0bd"))

	_add_world_label("Path Light", Vector2(440, 3220), Vector2(230, 32), 16, Color("fff0bd"))
	_add_world_label("Resin Path Light", Vector2(790, 3220), Vector2(230, 32), 16, Color("ffd092"))
	_add_world_label("Monster Core", Vector2(1140, 3220), Vector2(230, 32), 16, Color("fff0bd"))
	_add_world_label("Boss Core", Vector2(1490, 3220), Vector2(230, 32), 16, Color("fff0bd"))
	for index in range(2):
		var marker := PATH_LIGHT.new()
		marker.name = "ResinLightExample" if index == 1 else "PathLightExample"
		marker.position = Vector2(555.0 + index * 350.0, 3150.0)
		marker.use_resin = index == 1
		marker.z_index = 180
		_showroom_area.add_child(marker)
	for index in range(2):
		var core := LIGHT_CORE.new()
		core.name = "BossCoreExample" if index == 1 else "MonsterCoreExample"
		core.position = Vector2(1255.0 + index * 350.0, 3150.0)
		core.boss_core = index == 1
		core.light_amount = 6 if core.boss_core else 2
		core.glow_color = Color("ffe28c") if core.boss_core else Color("ff9c43")
		core.z_index = 180
		_showroom_area.add_child(core)


func _add_flowerfield_and_pond() -> void:
	var ground := _showroom_area.get_node("GroundArt") as TileMapLayer
	var flowerfield := MAP_TILESET.get_pattern(0)
	ground.set_pattern(Vector2i(2, 14), flowerfield)
	ground.set_pattern(Vector2i(5, 14), flowerfield)
	_add_world_label("FLOWERFIELD  •  Walk over the flowers to collect them", Vector2(512, 3500), Vector2(1536, 48), 20, Color("fff0bd"))
	for i in range(8):
		var point := Vector2(690 + (i % 4) * 370, 3810 + floori(i / 4.0) * 300)
		_spawn_drop(&"flower", 1, point).ground_icon_variant = i

	for row in range(15, 18):
		for column in range(11, 14):
			ground.set_cell(Vector2i(column, row), WATER_SOURCE, Vector2i.ZERO)
		ground.set_cell(Vector2i(10, row), FOREST_WATER_WALL_SOURCE, Vector2i(0, 4))
		var right_edge_row := [0, 2, 6][row - 15] as int
		ground.set_cell(Vector2i(14, row), FOREST_WATER_WALL_SOURCE, Vector2i(0, right_edge_row))
	for column in range(11, 14):
		ground.set_cell(Vector2i(column, 18), SHORE_SOURCE, Vector2i(0, 1))
	_add_pond_clay(ground)

	var bridge := TileMapLayer.new()
	bridge.name = "BridgeArt"
	bridge.tile_set = BRIDGE_TILESET
	bridge.z_index = 1
	_showroom_area.add_child(bridge)
	bridge.set_cell(Vector2i(12, 13), 2, Vector2i.ZERO)
	for row in range(14, 19):
		bridge.set_cell(Vector2i(12, row), 0, Vector2i.ZERO)
	bridge.set_cell(Vector2i(12, 19), 3, Vector2i.ZERO)
	_add_world_label("POND  •  R to cast, R again when you get a bite", Vector2(2510, 3500), Vector2(1380, 48), 20, Color("fff0bd"))


func _add_pond_clay(ground: TileMapLayer) -> void:
	var shore := TileMapLayer.new()
	shore.name = "WorldArt"
	shore.tile_set = FOREST_TILESET
	_showroom_area.add_child(shore)
	var deposits := [1, 0, 2]
	for index in deposits.size():
		var cell := Vector2i(11 + index, 14)
		var quantity: int = deposits[index]
		var source_id := MapArea.clay_source_id(FOREST_TILESET, quantity)
		if source_id >= 0:
			shore.set_cell(cell, source_id, Vector2i.ZERO)
		else:
			ground.set_cell(cell, SHORE_SOURCE, Vector2i.ZERO)
	_showroom_area.register_clay_deposits(shore)


func _add_boss_playground() -> void:
	var boss := BOSS_SCENE.instantiate() as Node2D
	boss.name = "ShowroomBoss"
	boss.position = Vector2(SHOWROOM_WIDTH * 0.5, 5800.0)
	var story_boss := get_node_or_null("MapAreas/Boss_Cave/MainBoss")
	if story_boss:
		boss.set("eye_damage", story_boss.get("eye_damage"))
		boss.set("swipe_damage", story_boss.get("swipe_damage"))
	_showroom_area.add_child(boss)
	_add_world_label("THE HOLLOW FOX  •  Enter the field to fight", Vector2(1000, 4800), Vector2(2096, 48), 24, Color("fff0bd"))
	_add_world_label("Walk along either side to skip the fight and reach the asset gallery.", Vector2(1000, 4860), Vector2(2096, 44), 18, Color("d8e6c6"))


func _spawn_drop(item_id: StringName, amount: int, at: Vector2) -> WorldItemDrop:
	var drop := ITEM_DROP_SCENE.instantiate() as WorldItemDrop
	drop.name = "%s_Drop" % String(item_id).capitalize()
	drop.item_id = item_id
	drop.quantity = amount
	drop.position = at
	_showroom_area.add_child(drop)
	return drop


func _build_asset_gallery() -> void:
	var paths: Array[String] = []
	_collect_images("res://Assets", paths)
	_collect_images("res://Tiles", paths)
	paths.sort()

	var column := 0
	var row := 0
	var previous_group := ""
	for path in paths:
		var group_name := path.get_base_dir().trim_prefix("res://")
		if group_name != previous_group:
			if column > 0:
				row += 1
				column = 0
			_add_world_label(
				group_name.to_upper(),
				Vector2(100.0, GALLERY_TOP + row * GALLERY_CELL.y),
				Vector2(3600.0, 42.0),
				20,
				Color("ffd166"),
			)
			row += 1
			previous_group = group_name
		if column >= GALLERY_COLUMNS:
			row += 1
			column = 0

		var texture := load(path) as Texture2D
		if texture:
			_add_gallery_image(texture, path, column, row)
			column += 1

	if column > 0:
		row += 1
	_showroom_area.area_size = Vector2(SHOWROOM_WIDTH, maxf(25000.0, GALLERY_TOP + row * GALLERY_CELL.y + 220.0))
	var background := _showroom_area.get_node_or_null("ShowroomGround") as Polygon2D
	if background:
		background.polygon = PackedVector2Array([
			Vector2.ZERO,
			Vector2(SHOWROOM_WIDTH, 0.0),
			Vector2(SHOWROOM_WIDTH, _showroom_area.area_size.y),
			Vector2(0.0, _showroom_area.area_size.y),
		])


func _collect_images(directory_path: String, result: Array[String]) -> void:
	for entry in ResourceLoader.list_directory(directory_path):
		if entry.ends_with("/"):
			_collect_images(directory_path.path_join(entry.trim_suffix("/")), result)
		elif entry.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp", "svg"]:
			result.append(directory_path.path_join(entry))


func _add_gallery_image(texture: Texture2D, path: String, column: int, row: int) -> void:
	var sprite := Sprite2D.new()
	sprite.name = path.get_file().get_basename().to_pascal_case()
	sprite.texture = texture
	sprite.centered = true
	var image := texture.get_image()
	var used := Rect2i(Vector2i.ZERO, Vector2i(texture.get_size()))
	if image:
		if image.is_compressed():
			image.decompress()
		var used_rect := image.get_used_rect()
		if used_rect.has_area():
			used = used_rect
	sprite.region_enabled = true
	sprite.region_rect = Rect2(Vector2(used.position), Vector2(used.size))
	var visible_size := Vector2(used.size)
	sprite.scale = Vector2.ONE * minf(GALLERY_IMAGE_MAX.x / visible_size.x, GALLERY_IMAGE_MAX.y / visible_size.y)
	sprite.position = Vector2(320.0 + column * GALLERY_CELL.x, GALLERY_TOP + row * GALLERY_CELL.y + 108.0)
	sprite.z_index = 2
	_showroom_area.add_child(sprite)

	var caption := path.get_file().get_basename().replace("_", " ")
	_add_world_label(
		caption,
		Vector2(90.0 + column * GALLERY_CELL.x, GALLERY_TOP + row * GALLERY_CELL.y + 190.0),
		Vector2(460.0, 46.0),
		13,
		Color("e4eadc"),
	)


func _add_world_label(
	text: String,
	at: Vector2,
	label_size: Vector2,
	font_size: int,
	tint: Color
) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = label_size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_outline_color", Color("1b271d"))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 12
	_showroom_area.add_child(label)
	return label


func _add_hud_hint() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ShowroomHintLayer"
	layer.layer = 15
	add_child(layer)

	var panel := PanelContainer.new()
	layer.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -199.0
	panel.offset_top = 12.0
	panel.offset_right = 199.0
	panel.offset_bottom = 54.0
	MAP_PAPER.style_panel(panel, Vector2(12.0, 9.0))

	var label := Label.new()
	label.text = "SHOWROOM  •  F6 Respawn Preview  •  F1 Main Menu"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	MAP_PAPER.style_label(label, &"support")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
