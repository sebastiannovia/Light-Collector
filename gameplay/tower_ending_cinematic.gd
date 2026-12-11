extends Node2D
class_name TowerEndingCinematic

const PLAYER := preload("res://template_player.gd")
const WORLD_GLOW := preload("res://gameplay/world_glow.gd")
const TOWER_UNLIT := preload("res://Assets/Main_Base/step_5.PNG")
const BOSS_LIGHT := preload("res://Assets/Lights/Boss_light.png")
const FOX_PUP := preload("res://Assets/Main_boss/pocket_friend_asset.png")
const FOREST_TREES: Array[Texture2D] = [
	preload("res://Assets/Trees/forest_sprucetree_01.png"),
	preload("res://Assets/Trees/forest_tree_02.png"),
	preload("res://Assets/Trees/forest_talltree_01.png"),
	preload("res://Assets/Trees/forest_tree_04.png"),
]
const CLIMB_FRAMES: Array[Texture2D] = [
	preload("res://Assets/Animations/Character/walking_from_you1.png"),
	preload("res://Assets/Animations/Character/walking_from_you2.png"),
	preload("res://Assets/Animations/Character/walking_from_you3.png"),
	preload("res://Assets/Animations/Character/walking_from_you4.png"),
	preload("res://Assets/Animations/Character/walking_from_you5.png"),
	preload("res://Assets/Animations/Character/walking_from_you6.png"),
	preload("res://Assets/Animations/Character/walking_from_you7.png"),
	preload("res://Assets/Animations/Character/walking_from_you8.png"),
]
const BACKDROP_SHADER := """
shader_type canvas_item;
uniform float dawn_amount : hint_range(0.0, 1.0) = 0.0;
uniform float light_spread : hint_range(0.0, 1.5) = 0.0;
void fragment() {
	vec2 uv = UV;
	vec3 night_top = vec3(0.035, 0.045, 0.13);
	vec3 night_horizon = vec3(0.12, 0.17, 0.25);
	vec3 dawn_top = vec3(0.43, 0.45, 0.58);
	vec3 dawn_horizon = vec3(0.97, 0.68, 0.36);
	float sky_mix = smoothstep(0.02, 0.88, uv.y);
	vec3 night_sky = mix(night_top, night_horizon, sky_mix);
	vec3 morning_sky = mix(dawn_top, dawn_horizon, sky_mix);
	vec3 scene_color = mix(night_sky, morning_sky, dawn_amount);

	float ridge = 0.675 + 0.038 * sin(uv.x * 17.0) + 0.024 * sin(uv.x * 37.0 + 1.7);
	float forest = smoothstep(ridge - 0.012, ridge + 0.012, uv.y);
	scene_color = mix(scene_color, mix(vec3(0.025, 0.085, 0.105), vec3(0.13, 0.25, 0.19), dawn_amount), forest * 0.92);

	float lake_band = smoothstep(0.75, 0.79, uv.y) * (1.0 - smoothstep(0.92, 0.98, uv.y));
	float ripple = 0.5 + 0.5 * sin(uv.x * 121.0 + uv.y * 69.0);
	vec3 lake_color = mix(vec3(0.035, 0.13, 0.18), vec3(0.68, 0.52, 0.35), dawn_amount * (0.25 + ripple * 0.32));
	scene_color = mix(scene_color, lake_color, lake_band);

	float distance_to_light = distance(uv, vec2(0.5, 0.30));
	float warm_glow = (1.0 - smoothstep(0.0, max(light_spread, 0.001), distance_to_light)) * dawn_amount;
	scene_color += vec3(0.48, 0.30, 0.11) * warm_glow * 0.38;
	float sun_haze = exp(-distance_to_light * 9.0) * dawn_amount * 0.18;
	scene_color += vec3(1.0, 0.70, 0.37) * sun_haze;
	COLOR = vec4(scene_color, 1.0);
}
"""

var _player: PLAYER
var _beacon: ConstructionSite
var _tower_art: Sprite2D
var _crystal: Sprite2D
var _rings: Sprite2D
var _pup: Sprite2D
var _world_light: PointLight2D
var _cinematic_camera: Camera2D
var _old_camera: Camera2D
var _backdrop: ShaderMaterial
var _was_paused := false
var _previous_control_lock := false
var _previous_hud: Dictionary[CanvasLayer, bool] = {}
var _hidden_canvas_items: Dictionary[CanvasItem, bool] = {}
var _active := false
var _activated := false
var _elapsed := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if not _activated or not is_instance_valid(_world_light):
		return
	_elapsed += delta
	_world_light.energy = 1.55 + 0.12 * sin(_elapsed * 2.4)


func play(player: PLAYER, beacon: ConstructionSite) -> bool:
	if _active or not is_instance_valid(player) or not is_instance_valid(beacon):
		return false
	_tower_art = beacon.get_node_or_null("StageArt") as Sprite2D
	if not _tower_art or not _tower_art.texture:
		return false
	_old_camera = get_viewport().get_camera_2d()
	if not _old_camera:
		return false

	_active = true
	_player = player
	_beacon = beacon
	_was_paused = get_tree().paused
	_previous_control_lock = player.tutorial_controls_locked
	player.tutorial_controls_locked = true
	get_tree().set_meta(&"story_input_pause", true)
	get_tree().paused = true
	_hide_gameplay_background()
	_hide_player_hud()
	_beacon.set_presentation_suppressed(true)
	_build_cinematic_background()
	_build_tower_visuals()
	_setup_camera()
	await _frame_in()
	await _climb_tower()
	await _activate_crystal()
	await _spread_light()
	_animate_world_monsters()
	finished.emit()
	return true


func show_completed(player: PLAYER, beacon: ConstructionSite) -> bool:
	if _active or not is_instance_valid(player) or not is_instance_valid(beacon):
		return false
	_tower_art = beacon.get_node_or_null("StageArt") as Sprite2D
	if not _tower_art or not _tower_art.texture:
		return false
	_old_camera = get_viewport().get_camera_2d()
	if not _old_camera:
		return false

	_active = true
	_activated = true
	_player = player
	_beacon = beacon
	_player.tutorial_controls_locked = true
	get_tree().set_meta(&"story_input_pause", true)
	get_tree().paused = true
	_hide_gameplay_background()
	_hide_player_hud()
	_beacon.set_presentation_suppressed(true)
	_build_cinematic_background()
	_build_tower_visuals()
	_setup_camera()
	_cinematic_camera.global_position = _cinematic_camera.get_meta(&"ending_target")
	_cinematic_camera.zoom = _cinematic_camera.get_meta(&"ending_zoom")
	var top_local := _tower_art.offset.y - float(TOWER_UNLIT.get_height()) * 0.5 + float(TOWER_UNLIT.get_height()) * 0.15
	_player.global_position = _tower_art.to_global(Vector2(0.0, top_local)) + Vector2(105.0, 225.0)
	_player.z_index = 270
	_player.facing_direction = Vector2.UP
	_player.call("_set_player_sprite_texture", CLIMB_FRAMES[0])
	_pup.scale = Vector2.ONE * 0.24
	_crystal.modulate.a = 1.0
	_crystal.scale *= 1.13
	_rings.rotation = 0.2
	_world_light.enabled = true
	_world_light.energy = 1.9
	_set_dawn_amount(1.0)
	_set_light_spread(1.28)
	var idle_spin := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_loops()
	idle_spin.tween_property(_rings, "rotation", TAU + 0.2, 18.0)
	idle_spin.tween_property(_rings, "rotation", 0.2, 18.0)
	_animate_world_monsters()
	return true


signal finished


func _hide_gameplay_background() -> void:
	var main_area := _beacon.get_parent() as MapArea
	if main_area:
		main_area.show()
	for node in get_tree().get_nodes_in_group("map_areas"):
		var area := node as MapArea
		if not area:
			continue
		if area != main_area:
			_hidden_canvas_items[area] = area.visible
			area.hide()
			continue
		for child in area.get_children():
			if child == _beacon:
				continue
			if child is CanvasItem:
				var item := child as CanvasItem
				_hidden_canvas_items[item] = item.visible
				item.hide()
	var container := _beacon.get_node_or_null("Container") as CanvasItem
	if container:
		_hidden_canvas_items[container] = container.visible
		container.hide()


func _hide_player_hud() -> void:
	for control in [_player.player_hud, _player.minimap_view, _player.get_node_or_null("ProvisionalTipsLayer")]:
		if not is_instance_valid(control):
			continue
		var hud := control as CanvasLayer
		if not hud:
			hud = control.get_parent() as CanvasLayer
		if hud and not _previous_hud.has(hud):
			_previous_hud[hud] = hud.visible
			hud.hide()
	var scene := get_tree().root
	for path in ["PlayerHUDLayer", "HandDrawnMinimapLayer"]:
		var layer := get_tree().root.find_child(path, true, false) as CanvasLayer
		if layer and not _previous_hud.has(layer):
			_previous_hud[layer] = layer.visible
			layer.hide()
	var tutorial := scene.get_node_or_null("OpeningTutorial")
	if tutorial:
		for node in tutorial.find_children("*", "CanvasLayer", true, false):
			var layer := node as CanvasLayer
			if not _previous_hud.has(layer):
				_previous_hud[layer] = layer.visible
				layer.hide()


func _build_cinematic_background() -> void:
	var backdrop_layer := CanvasLayer.new()
	backdrop_layer.name = "TowerEndingBackground"
	backdrop_layer.layer = -10
	add_child(backdrop_layer)
	var background := ColorRect.new()
	background.name = "DawnAndLake"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = BACKDROP_SHADER
	_backdrop = ShaderMaterial.new()
	_backdrop.shader = shader
	background.material = _backdrop
	backdrop_layer.add_child(background)

	var forest_line := Node2D.new()
	forest_line.name = "ForestSilhouettes"
	backdrop_layer.add_child(forest_line)
	var view_size := get_viewport().get_visible_rect().size
	var placements := [Vector2(0.05, 0.88), Vector2(0.23, 0.84), Vector2(0.79, 0.86), Vector2(0.98, 0.90)]
	for index in FOREST_TREES.size():
		var tree := Sprite2D.new()
		tree.texture = FOREST_TREES[index]
		tree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tree.modulate = Color(0.10, 0.18, 0.17, 0.73)
		var texture_height := maxf(float(tree.texture.get_height()), 1.0)
		var target_height := view_size.y * (0.46 if index % 2 == 0 else 0.36)
		var tree_scale := target_height / texture_height
		tree.scale = Vector2.ONE * tree_scale
		tree.position = view_size * placements[index]
		tree.flip_h = index % 2 == 1
		forest_line.add_child(tree)


func _build_tower_visuals() -> void:
	_tower_art.texture = TOWER_UNLIT
	_tower_art.offset = Vector2(0.0, -float(TOWER_UNLIT.get_height()) * 0.5)
	_tower_art.z_as_relative = false
	var image_size := Vector2(TOWER_UNLIT.get_size())
	var crystal_local := _tower_art.offset + Vector2(0.0, -image_size.y * 0.5 + image_size.y * 0.15)

	_rings = Sprite2D.new()
	_rings.name = "ResinRingsInMotion"
	_rings.texture = TOWER_UNLIT
	_rings.region_enabled = true
	_rings.region_rect = Rect2(image_size.x * 0.12, image_size.y * 0.05, image_size.x * 0.76, image_size.y * 0.20)
	_rings.position = crystal_local
	_rings.z_index = 2
	_rings.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_tower_art.add_child(_rings)

	_crystal = Sprite2D.new()
	_crystal.name = "ActivatedBossLight"
	_crystal.texture = BOSS_LIGHT
	_crystal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_crystal.scale = Vector2.ONE * (image_size.x * 0.32 / float(BOSS_LIGHT.get_width()))
	_crystal.position = crystal_local
	_crystal.z_index = 3
	_crystal.modulate.a = 0.0
	_tower_art.add_child(_crystal)

	_pup = Sprite2D.new()
	_pup.name = "YourFriendOnShoulder"
	_pup.texture = FOX_PUP
	_pup.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_pup.scale = Vector2.ZERO
	_pup.position = Vector2(34.0, -40.0)
	_pup.z_index = 2
	_player.player_sprite.add_child(_pup)

	_world_light = WORLD_GLOW.make_light(1250.0, Color("ffe3a2"), 0.0)
	_world_light.name = "BossLightIllumination"
	_world_light.global_position = _tower_art.to_global(crystal_local)
	_world_light.z_index = 270
	add_child(_world_light)


func _setup_camera() -> void:
	_cinematic_camera = Camera2D.new()
	_cinematic_camera.name = "TowerEndingCamera"
	_cinematic_camera.enabled = false
	_cinematic_camera.position_smoothing_enabled = false
	add_child(_cinematic_camera)
	var view_height := get_viewport().get_visible_rect().size.y
	var zoom_value := 0.58
	var art_size := Vector2(TOWER_UNLIT.get_size()) * _tower_art.global_scale
	var crystal_local := _tower_art.offset + Vector2(0.0, -float(TOWER_UNLIT.get_height()) * 0.5 + float(TOWER_UNLIT.get_height()) * 0.15)
	var crystal_world := _tower_art.to_global(crystal_local)
	var focus := crystal_world + Vector2(0.0, view_height * 0.12 / zoom_value)
	# Keep the crystal and the upper stonework in frame, while the purpose-built backdrop fills the rest.
	if art_size.y * zoom_value < view_height * 0.64:
		zoom_value = minf(zoom_value, view_height / maxf(art_size.y * 0.9, 1.0))
	_cinematic_camera.zoom = Vector2.ONE * 0.8
	_cinematic_camera.global_position = _old_camera.get_screen_center_position()
	_cinematic_camera.enabled = true
	_cinematic_camera.make_current()
	_cinematic_camera.set_meta(&"ending_target", focus)
	_cinematic_camera.set_meta(&"ending_zoom", Vector2.ONE * zoom_value)


func _frame_in() -> void:
	var target: Vector2 = _cinematic_camera.get_meta(&"ending_target")
	var target_zoom: Vector2 = _cinematic_camera.get_meta(&"ending_zoom")
	var transition := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	transition.set_parallel(true)
	transition.tween_property(_cinematic_camera, "global_position", target, 1.45)
	transition.tween_property(_cinematic_camera, "zoom", target_zoom, 1.45)
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_method(_set_dawn_amount, 0.0, 0.15, 1.45)
	await transition.finished


func _climb_tower() -> void:
	var top_local := _tower_art.offset.y - float(TOWER_UNLIT.get_height()) * 0.5 + float(TOWER_UNLIT.get_height()) * 0.15
	var crystal_world := _tower_art.to_global(Vector2(0.0, top_local))
	var start := _beacon.global_position + Vector2(145.0, 0.0)
	var finish_position := crystal_world + Vector2(105.0, 225.0)
	_player.global_position = start
	_player.z_index = 270
	var climb := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	climb.tween_property(_player, "global_position", finish_position, 2.4)
	var frame_elapsed := 0.0
	var frame_index := 0
	while climb.is_running():
		if frame_elapsed <= 0.0:
			_player.call("_set_player_sprite_texture", CLIMB_FRAMES[frame_index % CLIMB_FRAMES.size()])
			frame_index += 1
			frame_elapsed = 0.12
		frame_elapsed -= get_process_delta_time()
		await get_tree().process_frame
	
	_player.facing_direction = Vector2.UP
	_player.call("_set_player_sprite_texture", CLIMB_FRAMES[0])
	var pup_reveal := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pup_reveal.tween_property(_pup, "scale", Vector2.ONE * 0.24, 0.55)


func _activate_crystal() -> void:
	var activate := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	activate.set_parallel(true)
	activate.tween_property(_crystal, "modulate:a", 1.0, 0.72)
	activate.tween_property(_crystal, "scale", _crystal.scale * 1.13, 0.72)
	activate.tween_property(_world_light, "energy", 1.55, 1.15)
	activate.tween_method(_set_light_spread, 0.0, 0.42, 1.35)
	var ring_spin := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	ring_spin.tween_property(_rings, "rotation", TAU * 2.0, 2.6)
	var dawn := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	dawn.tween_method(_set_dawn_amount, 0.15, 0.38, 2.2)
	await ring_spin.finished
	_rings.rotation = 0.0


func _spread_light() -> void:
	var sweep := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sweep.set_parallel(true)
	sweep.tween_method(_set_dawn_amount, 0.38, 1.0, 2.2)
	sweep.tween_method(_set_light_spread, 0.42, 1.28, 2.2)
	sweep.tween_property(_world_light, "energy", 1.9, 2.2)
	await sweep.finished
	_activated = true
	# Keep the living resin rings turning slowly around the light after the cinematic.
	var idle_spin := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_loops()
	idle_spin.tween_property(_rings, "rotation", TAU, 18.0)
	idle_spin.tween_property(_rings, "rotation", 0.0, 18.0)


func _set_dawn_amount(value: float) -> void:
	if _backdrop:
		_backdrop.set_shader_parameter("dawn_amount", value)


func _set_light_spread(value: float) -> void:
	if _backdrop:
		_backdrop.set_shader_parameter("light_spread", value)


func _animate_world_monsters() -> void:
	for node in get_tree().get_nodes_in_group("monsters"):
		if is_instance_valid(node) and node.has_method("evaporate_from_world_light"):
			node.call_deferred("evaporate_from_world_light")
