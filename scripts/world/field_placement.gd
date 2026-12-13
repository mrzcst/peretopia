class_name FieldPlacement
extends Node2D
## Click-drag rectangular field placement. Child of World, at position (0, 0).

signal mode_changed(active: bool)
signal field_placed(field: FieldState)
signal message(text: String)

@export var cost_per_cell: int = 5

var economy: EconomyManager = null
var farming: FarmingManager = null
var crop_id: StringName = &"wheat"

var _active: bool = false
var _dragging: bool = false
var _start_cell: Vector2i = Vector2i.ZERO
var _origin: Vector2i = Vector2i.ZERO
var _size: Vector2i = Vector2i.ONE
var _error: String = ""

@onready var _world: World = get_parent() as World


func is_active() -> bool:
	return _active


func start(selected_crop: StringName) -> void:
	crop_id = selected_crop
	_active = true
	_dragging = false
	_update_rect(_cell_under_mouse())
	mode_changed.emit(true)
	queue_redraw()


func cancel() -> void:
	if not _active:
		return
	_active = false
	_dragging = false
	queue_redraw()
	mode_changed.emit(false)


func get_cost(size: Vector2i) -> int:
	return cost_per_cell * size.x * size.y


# "" means the rectangle is valid. Checks in the Blueprint order; nothing is changed here.
func get_error(origin: Vector2i, size: Vector2i) -> String:
	if size.x > farming.max_field_dimension or size.y > farming.max_field_dimension:
		return "Too large (max %d x %d)" % [farming.max_field_dimension, farming.max_field_dimension]
	for cell in _world.get_footprint_cells(origin, size):
		if not _world.grid.is_cell_inside_map(cell):
			return "Outside map"
		if _world.occupied_cells.has(cell):
			return "Occupied"
		if not _world.cell_has_flag(cell, "fieldable"):
			return "Needs fertile soil"
	if farming.hq_manager.find_hq_for(origin, size) == &"":
		return "Outside every Farm HQ's range"
	if economy != null and not economy.can_afford(get_cost(size)):
		return "Insufficient funds (need %d)" % get_cost(size)
	return ""


func _process(_delta: float) -> void:
	if _active:
		_update_rect(_cell_under_mouse())


func _cell_under_mouse() -> Vector2i:
	return _world.grid.world_to_cell(get_global_mouse_position())


# Rectangle anchored at the drag start, growing toward the mouse, clamped to the max size.
func _update_rect(current: Vector2i) -> void:
	var origin := current
	var size := Vector2i.ONE
	if _dragging:
		var limit := farming.max_field_dimension
		var dx := current.x - _start_cell.x
		var dy := current.y - _start_cell.y
		size = Vector2i(mini(absi(dx) + 1, limit), mini(absi(dy) + 1, limit))
		origin = Vector2i(
			_start_cell.x if dx >= 0 else _start_cell.x - (size.x - 1),
			_start_cell.y if dy >= 0 else _start_cell.y - (size.y - 1))
	var err := get_error(origin, size)
	if origin != _origin or size != _size or err != _error:
		_origin = origin
		_size = size
		_error = err
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("place_building"):
		_dragging = true
		_start_cell = _cell_under_mouse()
		_update_rect(_start_cell)
		get_viewport().set_input_as_handled()
	elif event.is_action_released("place_building") and _dragging:
		_dragging = false
		_commit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cancel_placement"):
		if _dragging:
			_dragging = false
			_update_rect(_cell_under_mouse())
		else:
			cancel()
		get_viewport().set_input_as_handled()


# Validate first, mutate second: money is spent only after the field exists.
func _commit() -> void:
	if _error != "":
		message.emit(_error)
		return
	var cost := get_cost(_size)
	var field := farming.create_field(_origin, _size, crop_id)
	if field == null:
		message.emit("The field could not be created.")
		return
	if economy != null:
		economy.spend(cost)
	message.emit("Field created for %d." % cost)
	field_placed.emit(field)
	_update_rect(_cell_under_mouse())


func _draw() -> void:
	if not _active:
		return
	for hq_id in farming.hq_manager.get_hq_ids():
		var hq := farming.hq_manager.get_hq(hq_id)
		var centre := (Vector2(hq.building.origin_cell) + Vector2(hq.building.data.footprint) * 0.5) * float(WorldGrid.CELL_SIZE.x)
		draw_arc(centre, hq.building.data.management_radius * float(WorldGrid.CELL_SIZE.x), 0.0, TAU, 96, Color(1, 1, 1, 0.45), 2.0)
	var ok := _error == ""
	var color := Color(0.2, 1.0, 0.2, 0.4) if ok else Color(1.0, 0.2, 0.2, 0.4)
	var top_left := Vector2(_origin * WorldGrid.CELL_SIZE)
	draw_rect(Rect2(top_left, Vector2(_size * WorldGrid.CELL_SIZE)), color)
	var text := "%d x %d   cost %d" % [_size.x, _size.y, get_cost(_size)]
	if not ok:
		text += "   " + _error
	draw_string(ThemeDB.fallback_font, top_left + Vector2(4, -6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
