class_name FarmingManager
extends Node2D

signal notification(text: String)

const INSET: float = 2.0
const MOISTURE_DECAY: float = 0.01

var irrigators: Array[Building] = []
var fields: Dictionary = {}          # Vector2i cell -> CropState


func register_field_cells(cells: Array[Vector2i]) -> void:
	for cell in cells:
		if not fields.has(cell):
			fields[cell] = CropState.new()
	queue_redraw()


func plant(cell: Vector2i, crop: CropData) -> bool:
	if crop == null or not fields.has(cell):
		notification.emit("You can only plant inside a farm.")
		return false
	var state: CropState = fields[cell]
	if not state.is_empty():
		return false
	state.crop_id = crop.id
	state.growth_progress = 0.0
	queue_redraw()
	return true


# Called once per simulation tick (not per frame).
func simulation_step(delta: float) -> void:
	var changed := false
	for cell: Vector2i in fields:
		var state: CropState = fields[cell]
		if state.is_empty() or state.is_mature():
			continue
		advance_crop(state, Content.crops[state.crop_id], delta)
		changed = true
	for well in irrigators:
		irrigate_around(well.origin_cell, well.data.irrigation_radius, 0.2)
		changed = true
	if changed:
		queue_redraw()


func register_irrigator(building: Building) -> void:
	irrigators.append(building)


func irrigate_around(center: Vector2i, radius: int, amount: float) -> void:
	for cell: Vector2i in fields:
		if absi(cell.x - center.x) <= radius and absi(cell.y - center.y) <= radius:
			var state: CropState = fields[cell]
			state.moisture = minf(1.0, state.moisture + amount)


func advance_crop(state: CropState, crop: CropData, delta_seconds: float) -> void:
	if state.is_mature():
		return
	state.moisture = maxf(0.0, state.moisture - MOISTURE_DECAY * crop.water_requirement * delta_seconds)
	var water_factor := 1.0 if state.moisture > 0.0 else 0.5
	var soil_factor := maxf(0.25, state.soil_quality)
	var growth_rate := water_factor * soil_factor
	state.growth_progress += (delta_seconds / crop.growth_time_seconds) * growth_rate
	state.growth_progress = minf(state.growth_progress, 1.0)


func calculate_yield(crop: CropData, soil_factor: float, fertilizer_factor: float) -> int:
	var raw_yield := crop.base_yield * soil_factor * fertilizer_factor
	return maxi(0, roundi(raw_yield))
	

# Returns the amount harvested. Does nothing if the output inventory cannot take it.
func harvest(cell: Vector2i, output: Inventory) -> int:
	if not fields.has(cell):
		return 0
	var state: CropState = fields[cell]
	if not state.is_mature():
		return 0
	var crop: CropData = Content.crops[state.crop_id]
	var amount := calculate_yield(crop, state.soil_quality, state.nutrients)
	if amount > 0 and not output.add(crop.harvest_item_id, amount):
		notification.emit("Farm storage is full.")
		return 0
	state.reset_crop()
	queue_redraw()
	return amount


func clear() -> void:
	fields.clear()
	irrigators.clear()
	queue_redraw()


func _draw() -> void:
	var cell_px := Vector2(WorldGrid.CELL_SIZE)
	for cell: Vector2i in fields:
		var state: CropState = fields[cell]
		var top_left := Vector2(cell * WorldGrid.CELL_SIZE) + Vector2(INSET, INSET)
		var rect := Rect2(top_left, cell_px - Vector2(INSET, INSET) * 2.0)
		draw_rect(rect, _color_for(state))


func _color_for(state: CropState) -> Color:
	var soil := Color(0.45, 0.30, 0.15)
	if state.is_empty():
		return soil
	if state.is_mature():
		return Color(0.95, 0.80, 0.20)
	var color := soil.lerp(Color(0.25, 0.65, 0.20), state.growth_progress)
	return color if state.moisture > 0.0 else color.darkened(0.35)
