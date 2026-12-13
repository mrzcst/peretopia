class_name BuildingPlacement
extends Node2D

signal placement_mode_changed(active: bool)

@onready var world: World = get_parent() as World

var current_data: BuildingData = null
var economy: EconomyManager = null
var hovered_cell: Vector2i = Vector2i.ZERO
var error_text: String = ""


func is_active() -> bool:
	return current_data != null


func start_placement(data: BuildingData) -> void:
	current_data = data
	_refresh()
	queue_redraw()
	placement_mode_changed.emit(true)


func cancel_placement() -> void:
	if current_data == null:
		return
	current_data = null
	queue_redraw()
	placement_mode_changed.emit(false)


func _process(_delta: float) -> void:
	if current_data != null:
		_refresh()


func _compute_error(cell: Vector2i) -> String:
	var err := world.get_placement_error(current_data, cell)
	if err == "" and economy != null and not economy.can_afford(current_data.construction_cost):
		return "Insufficient funds"
	return err


func _refresh() -> void:
	var cell := world.grid.world_to_cell(get_global_mouse_position())
	var err := _compute_error(cell)
	if cell != hovered_cell or err != error_text:
		hovered_cell = cell
		error_text = err
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if current_data == null:
		return
	if event.is_action_pressed("place_building"):
		if error_text == "":
			var placed := world.place_building(current_data, hovered_cell)
			if placed != null and economy != null:
				economy.spend(current_data.construction_cost)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cancel_placement"):
		cancel_placement()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if current_data == null:
		return
	var ok := error_text == ""
	var color := Color(0.2, 1.0, 0.2, 0.45) if ok else Color(1.0, 0.2, 0.2, 0.45)
	var origin_px := world.grid.cell_to_local_origin(hovered_cell)
	var size_px := Vector2(current_data.footprint * WorldGrid.CELL_SIZE)
	draw_rect(Rect2(origin_px, size_px), color)
	if current_data.is_farm_hq and current_data.management_radius > 0:
		var centre := origin_px + size_px * 0.5
		var radius_px := current_data.management_radius * float(WorldGrid.CELL_SIZE.x)
		draw_arc(centre, radius_px, 0.0, TAU, 96, Color(1, 1, 1, 0.5), 2.0)
	if not ok:
		draw_string(ThemeDB.fallback_font, origin_px + Vector2(4, -6), error_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
