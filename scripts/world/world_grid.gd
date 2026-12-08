class_name WorldGrid
extends Node2D

const CELL_SIZE := Vector2i(32, 32)

@export var map_size: Vector2i = Vector2i(64, 64)
@export var show_grid: bool = true
@export var draw_ground_fill: bool = true     # turned off in Weekend 02 when tiles exist

var hovered_cell: Vector2i = Vector2i(-1, -1)


# Pixel position inside this node -> integer cell (works for negative numbers too).
func local_to_cell(local_position: Vector2) -> Vector2i:
	return Vector2i(
		floori(local_position.x / CELL_SIZE.x),
		floori(local_position.y / CELL_SIZE.y)
	)


# Pixel position anywhere in the world -> cell. Handles a moved or scaled World node.
func world_to_cell(world_position: Vector2) -> Vector2i:
	return local_to_cell(to_local(world_position))


func cell_to_local_center(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL_SIZE.x, (cell.y + 0.5) * CELL_SIZE.y)


func cell_to_local_origin(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * CELL_SIZE.x, cell.y * CELL_SIZE.y)


func is_cell_inside_map(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < map_size.x and cell.y < map_size.y


func _process(_delta: float) -> void:
	var cell := world_to_cell(get_global_mouse_position())
	if cell != hovered_cell:
		hovered_cell = cell
		queue_redraw()          # ask Godot to call _draw() again


func _draw() -> void:
	var size_px := Vector2(map_size * CELL_SIZE)
	if draw_ground_fill:
		draw_rect(Rect2(Vector2.ZERO, size_px), Color(0.36, 0.52, 0.30))
	if show_grid:
		var line_color := Color(0, 0, 0, 0.22)
		for x in range(map_size.x + 1):
			draw_line(Vector2(x * CELL_SIZE.x, 0), Vector2(x * CELL_SIZE.x, size_px.y), line_color)
		for y in range(map_size.y + 1):
			draw_line(Vector2(0, y * CELL_SIZE.y), Vector2(size_px.x, y * CELL_SIZE.y), line_color)
	if is_cell_inside_map(hovered_cell):
		draw_rect(Rect2(cell_to_local_origin(hovered_cell), Vector2(CELL_SIZE)), Color(1, 1, 1, 0.3))
