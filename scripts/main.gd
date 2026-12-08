extends Node

enum ToolMode { NONE, PLANT, HARVEST, LINK }

@export var farm_data: BuildingData
@export var mill_data: BuildingData
@export var warehouse_data: BuildingData

@onready var clock: SimulationClock = $SimulationClock
@onready var world: World = $World
@onready var placement: BuildingPlacement = $World/BuildingPlacement
@onready var farming: FarmingManager = $World/FarmingManager
@onready var debug_label: Label = $UI/DebugLabel
@onready var production: ProductionManager = $ProductionManager
@onready var transfers: TransferManager = $World/TransferManager


var current_tool: ToolMode = ToolMode.NONE
var _last_tool_cell: Vector2i = Vector2i(-9999, -9999)
var _link_source: Building = null

func _ready() -> void:
	clock.tick.connect(farming.simulation_step)
	clock.tick.connect(production.simulation_step)
	world.building_placed.connect(_on_building_placed)
	farming.notification.connect(notify)
	clock.tick.connect(transfers.simulation_step)


func notify(text: String) -> void:
	print(text)             # Weekend 08 sends this to the HUD instead


func _process(_delta: float) -> void:
	debug_label.text = "Cell: %s   Tool: %s   Time: %d s" % [
		world.grid.hovered_cell, ToolMode.keys()[current_tool], int(clock.simulation_time)]


func _on_building_placed(building: Building) -> void:
	if building.data.is_field:
		var cells := world.get_footprint_cells(building.origin_cell, building.data.footprint)
		farming.register_field_cells(cells)
	production.on_building_placed(building) 

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_handle_tool_drag()
	elif event.is_action_pressed("debug_select_1"):
		_set_tool(ToolMode.NONE)
		_start_building(farm_data)
	elif event.is_action_pressed("debug_select_2"):
		_set_tool(ToolMode.NONE)
		_start_building(mill_data)
	elif event.is_action_pressed("debug_select_3"):
		_set_tool(ToolMode.NONE)
		_start_building(warehouse_data)
	elif event.is_action_pressed("tool_plant"):
		placement.cancel_placement()
		_set_tool(ToolMode.PLANT)
	elif event.is_action_pressed("tool_harvest"):
		placement.cancel_placement()
		_set_tool(ToolMode.HARVEST)
	elif event.is_action_pressed("tool_link"):
		placement.cancel_placement()
		_link_source = null
		_set_tool(ToolMode.LINK)
	elif event.is_action_pressed("debug_step"):
		clock.step_once()
	elif event.is_action_pressed("debug_give_wheat"): 
		var target := world.get_building_at(_cell_under_mouse())
		if target != null:
			target.input_inventory.add(&"wheat", 6)
	elif event.is_action_pressed("cancel_placement"):
		_set_tool(ToolMode.NONE)
	elif event.is_action_pressed("place_building") and current_tool != ToolMode.NONE:
		_last_tool_cell = _cell_under_mouse()
		_use_tool(_last_tool_cell)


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
			farming.plant(cell, Content.crops[&"wheat"])
		ToolMode.HARVEST:
			var farm := world.get_building_at(cell)
			if farm != null:
				farming.harvest(cell, farm.output_inventory)
		ToolMode.LINK:
			_link_click(cell)
