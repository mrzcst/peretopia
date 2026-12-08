extends Node

@export var farm_data: BuildingData
@export var mill_data: BuildingData

@onready var world: World = $World
@onready var placement: BuildingPlacement = $World/BuildingPlacement
@onready var debug_label: Label = $UI/DebugLabel


func _process(_delta: float) -> void:
	debug_label.text = "Cell: %s" % world.grid.hovered_cell


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_select_1"):
		_start_building(farm_data)
	elif event.is_action_pressed("debug_select_2"):
		_start_building(mill_data)


func _start_building(data: BuildingData) -> void:
	if data == null:
		push_warning("Building data is not assigned on the Main node.")
		return
	placement.start_placement(data)
