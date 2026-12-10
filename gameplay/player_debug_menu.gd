extends PanelContainer

const MAP_PAPER := preload("res://UI/map_paper.gd")
const TABLETS: Array[StringName] = [&"tablet_1", &"tablet_2", &"tablet_3", &"tablet_4", &"tablet_5"]

var _player


func configure(player: Node) -> void:
	_player = player
	name = "DebugMenu"
	position = Vector2(24, 24)
	custom_minimum_size.x = 460.0
	MAP_PAPER.style_panel(self, Vector2(16.0, 14.0))
	var content := VBoxContainer.new()
	content.add_theme_constant_override(&"separation", 10)
	add_child(content)
	var heading := Label.new()
	heading.text = "Debug Menu   ·   F10"
	MAP_PAPER.style_label(heading, &"title")
	content.add_child(heading)
	var tabs := TabContainer.new()
	content.add_child(tabs)

	var player_tab := _add_tab(tabs, "Player")
	_add_toggle(player_tab, "Invincibility", _player.set_debug_invincible)
	_add_toggle(player_tab, "Freeze sleep", _player.set_debug_sleep_frozen)
	_add_button(player_tab, "Restore health", func(): _player.set_health(_player.health_max))
	_add_button(player_tab, "Restore sleep", func(): _player.set_sleep(_player.sleep_max))
	_add_button(player_tab, "Take 25 damage", func(): _player.take_damage(25.0))
	_add_button(player_tab, "Drain 10 sleep", func(): _player.set_sleep(_player.sleep_current - 10.0))

	var items := _add_tab(tabs, "Items")
	_add_button(items, "Add 10 Lights", _player.add_light.bind(10))
	_add_button(items, "Add 100 Lights", _player.add_light.bind(100))
	_add_item(items, "Add 10 Resin Lights", &"resin_light", 10)
	_add_item(items, "Add 20 Wood", &"wood", 20)
	_add_item(items, "Add 20 Stone", &"stone", 20)
	_add_item(items, "Add 20 Clay", &"clay", 20)
	_add_item(items, "Add 10 Resin", &"resin", 10)
	_add_item(items, "Add 5 Healing Flowers", &"flower", 5)
	_add_item(items, "Add 5 Mushrooms", &"forest_mushroom", 5)

	var tablets := _add_tab(tabs, "Tablets")
	_add_button(tablets, "Add all five tablets", _give_all_tablets)
	for index in TABLETS.size():
		_add_button(tablets, "Add Tablet %d" % (index + 1), _give_tablet.bind(TABLETS[index]))

	var world := _add_tab(tabs, "World")
	_add_button(world, "Open full map   ·   M", _player.open_full_map)
	_add_button(world, "Reveal entire map", _player.debug_reveal_map)
	_add_button(world, "Release the first day", _player.debug_release_first_day)
	hide()


func _add_tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var tab := VBoxContainer.new()
	tab.name = title
	tab.add_theme_constant_override(&"separation", 4)
	tabs.add_child(tab)
	return tab


func _add_button(tab: VBoxContainer, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 31.0
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	tab.add_child(button)


func _add_toggle(tab: VBoxContainer, title: String, action: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.text = title
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.toggled.connect(action)
	tab.add_child(toggle)


func _add_item(tab: VBoxContainer, caption: String, item_id: StringName, amount: int) -> void:
	_add_button(tab, caption, _give_item.bind(item_id, amount))


func _give_item(item_id: StringName, amount: int) -> void:
	var inventory := _player.get_node_or_null("PlayerInventory") as PlayerInventory
	if inventory:
		inventory.add_item(item_id, amount)


func _give_tablet(item_id: StringName) -> void:
	var inventory := _player.get_node_or_null("PlayerInventory") as PlayerInventory
	if inventory and not inventory.has_item(item_id):
		inventory.add_item(item_id, 1)


func _give_all_tablets() -> void:
	for item_id in TABLETS:
		_give_tablet(item_id)
