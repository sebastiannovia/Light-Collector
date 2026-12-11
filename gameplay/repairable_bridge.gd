@tool
extends Node2D
class_name RepairableBridge

signal repaired

const PROGRESS_PATH := "user://world_progress.cfg"
const MAP_PAPER := preload("res://UI/map_paper.gd")
const BROKEN_SOURCE_ID := 14
const REPAIRED_SOURCE_ID := 13
const BRIDGE_CELL := Vector2i(7, 4)
const WOOD_COST := 20

@export_range(32.0, 512.0, 1.0) var interaction_range := 240.0
@export var prompt_text := "[E] Repair Bridge — 20 Wood"

var _repaired := false
var _player: Node2D
var _nearby := false
var _unfinished_bridge_text_shown := false
var _awaiting_tip_dismissal := false
var _tip_was_visible := false
var _repair_prompt_ready := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_as_relative = false
	z_index = 256
	if Engine.is_editor_hint():
		_repaired = false
		_apply_tile_state()
		queue_redraw()
		return
	_repaired = _load_repaired_state()
	_apply_tile_state()
	if _repaired:
		remove_from_group("e_interactables")
	else:
		add_to_group("e_interactables")
		_player = get_tree().get_first_node_in_group("map_player") as Node2D


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _repaired:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("map_player") as Node2D
	var near_now := is_player_nearby()
	if near_now != _nearby:
		_nearby = near_now
		queue_redraw()
	if _awaiting_tip_dismissal and is_instance_valid(_player):
		var tip_window := _player.get_node_or_null("ProvisionalTipsLayer/GameTipWindow")
		if tip_window and tip_window.visible:
			_tip_was_visible = true
		elif _tip_was_visible:
			_awaiting_tip_dismissal = false
			_repair_prompt_ready = true
			queue_redraw()


func is_player_nearby() -> bool:
	return not _repaired and is_visible_in_tree() and is_instance_valid(_player) and _player.global_position.distance_to(global_position) <= interaction_range


func interact(player: Node) -> bool:
	if _repaired or not is_player_nearby():
		return false
	if not _unfinished_bridge_text_shown:
		_unfinished_bridge_text_shown = true
		if player.has_method("show_game_tip_once"):
			_awaiting_tip_dismissal = true
			player.call("show_game_tip_once", "unfinished_bridge", "An Unfinished Bridge", "There is an unfinished bridge here. You should finish it to reach the other side of the lake.")
			return true
		_repair_prompt_ready = true
		_notify(player, "There is an unfinished bridge here. You should finish it to reach the other side of the lake.")
		return true
	if not _repair_prompt_ready:
		return true
	var inventory := _find_inventory(player)
	if not inventory:
		_notify(player, "I need 20 Wood to repair this bridge.")
		return false
	if not inventory.has_item(&"wood", WOOD_COST):
		_notify(player, "I need 20 Wood to repair this bridge.")
		return false
	if not inventory.remove_item(&"wood", WOOD_COST):
		return false
	_repaired = true
	_save_repaired_state()
	_apply_tile_state()
	remove_from_group("e_interactables")
	_nearby = false
	queue_redraw()
	repaired.emit()
	_notify(player, "Bridge repaired.")
	return true


func _find_inventory(player: Node) -> PlayerInventory:
	if player:
		var inventory := player.get_node_or_null("Inventory") as PlayerInventory
		if inventory:
			return inventory
	for node in get_tree().get_nodes_in_group("player_inventory"):
		if node is PlayerInventory:
			return node as PlayerInventory
	return null


func _notify(player: Node, message: String) -> void:
	if player and player.has_method("_notify_message"):
		player.call("_notify_message", message)


func _apply_tile_state() -> void:
	var area := get_parent() as MapArea
	var layer := area.get_node_or_null("WorldArt") as TileMapLayer if area else null
	if not layer:
		return
	layer.set_cell(BRIDGE_CELL, REPAIRED_SOURCE_ID if _repaired else BROKEN_SOURCE_ID, Vector2i.ZERO)


func _load_repaired_state() -> bool:
	var progress := ConfigFile.new()
	if progress.load(PROGRESS_PATH) != OK:
		return false
	return bool(progress.get_value("world_repairs", "main_bridge", false))


func _save_repaired_state() -> void:
	var progress := ConfigFile.new()
	if FileAccess.file_exists(PROGRESS_PATH):
		progress.load(PROGRESS_PATH)
	progress.set_value("world_repairs", "main_bridge", true)
	var error := progress.save(PROGRESS_PATH)
	if error != OK:
		push_warning("Could not save bridge state (error %d)." % error)


func _draw() -> void:
	if Engine.is_editor_hint():
		var editor_panel := Rect2(-148.0, -180.0, 296.0, 44.0)
		MAP_PAPER.draw_panel(self, editor_panel)
		draw_string(ThemeDB.fallback_font, Vector2(-130.0, -151.0), "BROKEN BRIDGE — 20 WOOD", HORIZONTAL_ALIGNMENT_CENTER, 260.0, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)
		return
	if not _nearby or _repaired:
		return
	var panel := Rect2(-170.0, -190.0, 340.0, 56.0)
	MAP_PAPER.draw_panel(self, panel)
	draw_string(ThemeDB.fallback_font, Vector2(-152.0, -165.0), "Broken Bridge", HORIZONTAL_ALIGNMENT_CENTER, 304.0, MAP_PAPER.BODY_SIZE, MAP_PAPER.INK_COLOR)
	var current_prompt := prompt_text if _repair_prompt_ready else "[E] Inspect Bridge"
	draw_string(ThemeDB.fallback_font, Vector2(-152.0, -142.0), current_prompt, HORIZONTAL_ALIGNMENT_CENTER, 304.0, MAP_PAPER.SUPPORT_SIZE, MAP_PAPER.INK_COLOR)
