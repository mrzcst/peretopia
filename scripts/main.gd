extends Node
## REFERENCE: how main.gd looks at the end of Volume 1 (Farming 2.0).
## Compare with your own file; do not blindly overwrite it if you added things of your own.

enum ToolMode { NONE, LINK }

@onready var clock: SimulationClock = $SimulationClock
@onready var world: World = $World
@onready var placement: BuildingPlacement = $World/BuildingPlacement
@onready var field_placement: FieldPlacement = $World/FieldPlacement
@onready var farming: FarmingManager = $World/FarmingManager
@onready var transfers: TransferManager = $World/TransferManager
@onready var hq_manager: FarmHQManager = $FarmHQManager
@onready var production: ProductionManager = $ProductionManager
@onready var economy: EconomyManager = $EconomyManager
@onready var save_manager: SaveManager = $SaveManager
@onready var hud: Hud = $UI/HUD
@onready var debug_label: Label = $UI/DebugLabel

var field_panel: FieldPanel
var hq_panel: HQPanel
var current_tool: ToolMode = ToolMode.NONE
var selected_crop_id: StringName = &"wheat"
var _link_source: Building = null


func _ready() -> void:
	farming.setup(world, hq_manager)
	clock.tick.connect(farming.simulation_step)
	clock.tick.connect(production.simulation_step)
	clock.tick.connect(transfers.simulation_step)
	clock.tick.connect(economy.simulation_step)
	clock.tick.connect(_on_tick)
	world.building_placed.connect(_on_building_placed)
	farming.notification.connect(notify)
	economy.notification.connect(notify)
	economy.sale_completed.connect(_on_sale_completed)
	economy.balance_changed.connect(hud.set_money)
	placement.economy = economy
	field_placement.economy = economy
	field_placement.farming = farming
	field_placement.message.connect(notify)
	field_placement.mode_changed.connect(_on_field_mode_changed)
	hud.building_selected.connect(_on_building_selected)
	hud.speed_requested.connect(_on_speed_requested)
	hud.build_menu(_menu_buildings())
	_add_field_button()
	hud.set_money(economy.money)
	hud.set_tool_name("None")
	field_panel = FieldPanel.new()
	$UI.add_child(field_panel)
	field_panel.setup(farming)
	hq_panel = HQPanel.new()
	$UI.add_child(hq_panel)
	hq_panel.setup(hq_manager)
	hq_panel.message.connect(notify)
	save_manager.setup(clock, world, farming, production, transfers, economy, hq_manager)


func notify(text: String) -> void:
	hud.show_message(text)


func _process(_delta: float) -> void:
	debug_label.text = "Cell: %s   Crop: %s" % [world.grid.hovered_cell, selected_crop_id]


func _on_tick(_step: float) -> void:
	hud.set_clock_text(clock.get_clock_text())
	field_panel.refresh()
	hq_panel.refresh()


func _on_sale_completed(item_id: StringName, quantity: int, revenue: int) -> void:
	notify("Sold %d %s for %d" % [quantity, item_id, revenue])


func _on_building_placed(building: Building) -> void:
	hq_manager.register_hq(building)
	if building.data.irrigation_radius > 0:
		farming.register_irrigator(building)
	production.on_building_placed(building)
	economy.on_building_placed(building)


func _on_building_selected(data: BuildingData) -> void:
	_set_tool(ToolMode.NONE)
	placement.start_placement(data)


func _on_field_mode_changed(active: bool) -> void:
	hud.set_tool_name("New field" if active else "None")


func _on_speed_requested(speed: float) -> void:
	if speed <= 0.0:
		clock.paused = not clock.paused
	else:
		clock.paused = false
		clock.speed = speed


# Legacy buildings (the old per-cell Farm) stay in the data folder but not in the menu.
func _menu_buildings() -> Array:
	var result: Array = []
	for data: BuildingData in Content.buildings.values():
		if data.category != &"legacy":
			result.append(data)
	return result


func _add_field_button() -> void:
	var button := Button.new()
	button.text = "New Field (N)"
	button.pressed.connect(_start_field_tool)
	hud.build_buttons.add_child(button)


func _start_field_tool() -> void:
	placement.cancel_placement()
	_set_tool(ToolMode.NONE)
	field_placement.start(selected_crop_id)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("tool_field"):
		_start_field_tool()
	elif event.is_action_pressed("tool_link"):
		placement.cancel_placement()
		_set_tool(ToolMode.LINK)
	elif event.is_action_pressed("cycle_crop"):
		_cycle_crop()
	elif event.is_action_pressed("debug_step"):
		clock.step_once()
	elif event.is_action_pressed("debug_give_wheat"):
		var target := world.get_building_at(_cell_under_mouse())
		if target != null:
			target.input_inventory.add(&"wheat", 6)
	elif event.is_action_pressed("save_game"):
		notify("Game saved." if save_manager.save_game() else "Save failed.")
	elif event.is_action_pressed("load_game"):
		_load()
	elif event.is_action_pressed("cancel_placement"):
		_set_tool(ToolMode.NONE)
		field_panel.hide()
		hq_panel.hide()
	elif event.is_action_pressed("place_building"):
		if current_tool == ToolMode.LINK:
			_link_click(_cell_under_mouse())
		else:
			_select_at(_cell_under_mouse())


# Clicking a field or an HQ opens its panel.
func _select_at(cell: Vector2i) -> void:
	var occupant := world.get_occupant(cell)
	field_panel.hide()
	hq_panel.hide()
	if occupant is FieldState:
		field_panel.show_field(occupant as FieldState)
	elif occupant is Building and (occupant as Building).data.is_farm_hq:
		hq_panel.show_hq((occupant as Building).instance_id)


func _load() -> void:
	placement.cancel_placement()
	_set_tool(ToolMode.NONE)
	field_panel.hide()
	hq_panel.hide()
	if save_manager.load_game():
		hud.set_money(economy.money)
		hud.set_clock_text(clock.get_clock_text())
		notify("Game loaded.")
	else:
		notify("Load failed.")


func _cell_under_mouse() -> Vector2i:
	return world.grid.world_to_cell(world.get_global_mouse_position())


func _set_tool(mode: ToolMode) -> void:
	current_tool = mode
	_link_source = null
	field_placement.cancel()
	hud.set_tool_name(ToolMode.keys()[mode].capitalize())


func _cycle_crop() -> void:
	var ids: Array = Content.crops.keys()
	var index := ids.find(selected_crop_id)
	selected_crop_id = ids[(index + 1) % ids.size()]
	field_placement.crop_id = selected_crop_id
	notify("Selected crop for new fields: " + String(selected_crop_id))


func _link_click(cell: Vector2i) -> void:
	var clicked := world.get_building_at(cell)
	if clicked == null:
		return
	if _link_source == null:
		_link_source = clicked
		notify("Link: now click the destination building.")
	else:
		if transfers.add_link(_link_source, clicked):
			notify("Link created.")
		else:
			notify("Cannot link those buildings.")
		_link_source = null
