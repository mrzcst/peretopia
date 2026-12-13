class_name World
extends Node2D

signal building_placed(building: Building)

@onready var grid: WorldGrid = $WorldGrid
@onready var building_layer: Node2D = $BuildingLayer
@onready var ground: TileMapLayer = $GroundLayer

var occupied_cells: Dictionary = {}     # Vector2i cell -> Building
var next_building_number: int = 1


func _ready() -> void:
	_fill_empty_ground()


# Every cell without a painted tile becomes grass (atlas source 0, tile at 0,0).
func _fill_empty_ground() -> void:
	for y in range(grid.map_size.y):
		for x in range(grid.map_size.x):
			var cell := Vector2i(x, y)
			if ground.get_cell_source_id(cell) == -1:
				ground.set_cell(cell, 0, Vector2i(0, 0))


func cell_has_flag(cell: Vector2i, flag: String) -> bool:
	var tile_data := ground.get_cell_tile_data(cell)
	if tile_data == null:
		return false
	return bool (tile_data.get_custom_data(flag))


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
	var found_resource := false
	for cell in get_footprint_cells(origin, data.footprint):
		if not grid.is_cell_inside_map(cell):
			return "Outside map"
		if occupied_cells.has(cell):
			return "Occupied"
		if not cell_has_flag(cell, "buildable"):
			return "Wrong terrain"
		if data.needs_fieldable_soil and not cell_has_flag(cell, "fieldable"):
			return "Needs fertile soil"
		if data.required_resource != &"" and cell_resource(cell) == String(data.required_resource):
			found_resource = true
	if data.required_resource != &"" and not found_resource:
		return "Needs %s deposit" % data.required_resource
	return ""


# Validate first, mutate second: nothing changes unless every check passes.
func place_building(data: BuildingData, origin: Vector2i, forced_id: StringName = &"") -> Building:
	if get_placement_error(data, origin) != "":
		return null
	if data.scene == null:
		push_error("BuildingData '%s' has no scene assigned." % data.id)
		return null
	var building := data.scene.instantiate() as Building
	if building == null:
		push_error("The scene of '%s' must have building.gd on its root." % data.id)
		return null
	var instance_id := forced_id
	if instance_id == &"":
		instance_id = StringName("building_%04d" % next_building_number)
		next_building_number += 1
	building.setup(data, origin, instance_id)
	building.position = grid.cell_to_local_origin(origin)
	building_layer.add_child(building)
	for cell in get_footprint_cells(origin, data.footprint):
		occupied_cells[cell] = building
	building_placed.emit(building)
	return building


func cell_resource(cell: Vector2i) -> String:
	var tile_data := ground.get_cell_tile_data(cell)
	if tile_data == null:
		return ""
	return String(tile_data.get_custom_data("resource"))


func get_all_buildings() -> Array[Building]:
	var seen := {}
	var result: Array[Building] = []
	for occupant in occupied_cells.values():
		if occupant is Building and not seen.has(occupant):
			seen[occupant] = true
			result.append(occupant as Building)
	return result


func clear_all() -> void:
	for child in building_layer.get_children():
		child.queue_free()
		occupied_cells.clear()
		next_building_number = 1

func get_occupant(cell: Vector2i) -> Object:
	return occupied_cells.get(cell)


func occupy_cells(cells: Array[Vector2i], occupant: Object) -> void:
	for cell in cells:
		occupied_cells[cell] = occupant


func release_cells(cells: Array[Vector2i]) -> void:
	for cell in cells:
		occupied_cells.erase(cell)
