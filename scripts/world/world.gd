class_name World
extends Node2D

signal building_placed(building: Building)

@onready var grid: WorldGrid = $WorldGrid
@onready var building_layer: Node2D = $BuildingLayer

var occupied_cells: Dictionary = {}     # Vector2i cell -> Building
var next_building_number: int = 1


func get_footprint_cells(origin: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(size.y):
		for x in range(size.x):
			cells.append(origin + Vector2i(x, y))
	return cells


func get_building_at(cell: Vector2i) -> Building:
	return occupied_cells.get(cell) as Building


# Returns "" when placement is allowed, otherwise a short reason for the player.
func get_placement_error(data: BuildingData, origin: Vector2i) -> String:
	for cell in get_footprint_cells(origin, data.footprint):
		if not grid.is_cell_inside_map(cell):
			return "Outside map"
		if occupied_cells.has(cell):
			return "Occupied"
	return ""


# Validate first, mutate second: nothing changes unless every check passes.
func place_building(data: BuildingData, origin: Vector2i) -> Building:
	if get_placement_error(data, origin) != "":
		return null
	if data.scene == null:
		push_error("BuildingData '%s' has no scene assigned." % data.id)
		return null
	var building := data.scene.instantiate() as Building
	if building == null:
		push_error("The scene of '%s' must have building.gd on its root." % data.id)
		return null
	var instance_id := StringName("building_%04d" % next_building_number)
	next_building_number += 1
	building.setup(data, origin, instance_id)
	building.position = grid.cell_to_local_origin(origin)
	building_layer.add_child(building)
	for cell in get_footprint_cells(origin, data.footprint):
		occupied_cells[cell] = building
	building_placed.emit(building)
	return building
