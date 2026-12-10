extends Node

enum ToolMode { NONE, PLANT, HARVEST, LINK, FERTILIZE }

@onready var clock: SimulationClock = $SimulationClock
@onready var world: World = $World
@onready var placement: BuildingPlacement = $World/BuildingPlacement
@onready var farming: FarmingManager = $World/FarmingManager
@onready var debug_label: Label = $UI/DebugLabel
@onready var production: ProductionManager = $ProductionManager
@onready var transfers: TransferManager = $World/TransferManager
@onready var economy: EconomyManager = $EconomyManager
@onready var hud: Hud = $UI/HUD
@onready var save_manager: SaveManager = $SaveManager


var current_tool: ToolMode = ToolMode.NONE
var _last_tool_cell: Vector2i = Vector2i(-9999, -9999)
var _link_source: Building = null
var selected_crop_id: StringName = &"wheat"


func _ready() -> void:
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
	hud.building_selected.connect(_on_building_selected)
	hud.speed_requested.connect(_on_speed_requested)
	hud.build_menu(Content.buildings.values())
	hud.set_money(economy.money)
	hud.set_tool_name("None")
	save_manager.setup(clock, world, farming, production, transfers, economy)


func notify(text: String) -> void:
	hud.show_message(text)


func _process(_delta: float) -> void:
	debug_label.text = "Cell: %s Crop: %s" % [world.grid.hovered_cell, selected_crop_id]


func _on_building_placed(building: Building) -> void:
	if building.data.is_field:
		var cells := world.get_footprint_cells(building.origin_cell, building.data.footprint)
		farming.register_field_cells(cells)
	if building.data.irrigation_radius > 0:
		farming.register_irrigator(building)
	production.on_building_placed(building)
	economy.on_building_placed(building)


func _on_building_selected(data: BuildingData) -> void:
	_set_tool(ToolMode.NONE)
	placement.start_placement(data)


func _on_speed_requested(speed: float) -> void:
	if speed <= 0.0:
		clock.paused = not clock.paused
	else:
		clock.paused = false
		clock.speed = speed


func _on_tick(_step: float) -> void:
	hud.set_time(clock.simulation_time)


func _on_sale_completed(item_id: StringName, quantity: int, revenue: int) -> void:
	notify("Sold %d %s for %d" % [quantity, item_id, revenue])


func _cycle_crop() -> void:
	var ids: Array = Content.crops.keys()
	var index := ids.find(selected_crop_id)
	selected_crop_id = ids[(index + 1) % ids.size()]
	notify("Selected crop: " + String(selected_crop_id))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_handle_tool_drag()
	elif event.is_action_pressed("tool_plant"):
		placement.cancel_placement()
		_set_tool(ToolMode.PLANT)
	elif event.is_action_pressed("tool_harvest"):
		placement.cancel_placement()
		_set_tool(ToolMode.HARVEST)
	elif event.is_action_pressed("tool_fertilize"):
		placement.cancel_placement()
		_set_tool(ToolMode.FERTILIZE)
	elif event.is_action_pressed("tool_link"):
		placement.cancel_placement()
		_link_source = null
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
	elif event.is_action_pressed("place_building") and current_tool != ToolMode.NONE:
		_last_tool_cell = _cell_under_mouse()
		_use_tool(_last_tool_cell)


func _load() -> void:
	placement.cancel_placement()
	_set_tool(ToolMode.NONE)
	if save_manager.load_game():
		hud.set_money(economy.money)
		hud.set_time(clock.simulation_time)
		notify("Game loaded.")
	else:
		notify("Load failed.")


func _handle_tool_drag() -> void:
	if current_tool == ToolMode.NONE or not Input.is_action_pressed("place_building"):
		return
	var cell := _cell_under_mouse()
	if cell != _last_tool_cell:
		_last_tool_cell = cell
		_use_tool(cell)


func _cell_under_mouse() -> Vector2i:
	return world.grid.world_to_cell(world.get_global_mouse_position())


func _set_tool(mode: ToolMode) -> void:
	current_tool = mode
	hud.set_tool_name(ToolMode.keys()[mode].capitalize())


func _start_building(data: BuildingData) -> void:
	if data == null:
		push_warning("Building data is not assigned on the Main node.")
		return
	placement.start_placement(data)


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


func _use_tool(cell: Vector2i) -> void:
	match current_tool:
		ToolMode.PLANT:
			farming.plant(cell, Content.crops[selected_crop_id])
		ToolMode.HARVEST:
			var farm := world.get_building_at(cell)
			if farm != null:
				farming.harvest(cell, farm.output_inventory)
		ToolMode.FERTILIZE:
			var farm := world.get_building_at(cell)
			if farm != null:
				farming.fertilize(cell, farm.input_invertory)
		ToolMode.LINK:
			_link_click(cell)
