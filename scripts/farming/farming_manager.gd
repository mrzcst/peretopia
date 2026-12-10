class_name FarmingManager
extends Node2D

signal notification(text: String)

const INSET: float = 2.0
const MOISTURE_DECAY: float = 0.01
const MAX_NUTRIENTS: float = 1.5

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
	state.nutrients = maxf(0.2, state.nutrients - 0.15 * crop.nutrient_requirement)
	state.reset_crop()
	queue_redraw()
	notification.emit("Harvested %d %s (soil nutrients now %d%%)" % [
		amount, crop.harvest_item_id, roundi(state.nutrients * 100.0)])
	return amount


func fertilize(cell: Vector2i, supply: Inventory) -> bool:
	if not fields.has(cell):
		return false
	var state: CropState = fields[cell]
	if state.nutrients >= MAX_NUTRIENTS:
		notification.emit("This soil is already rich.")
		return false
	if not supply.remove(&"fertilizer_basic", 1):
		notification.emit("No fertilizer in this farm's storage.")
		return false
	state.nutrients = minf(MAX_NUTRIENTS, state.nutrients + 0.5)
	queue_redraw()
	return true


func clear() -> void:
	fields.clear()
	irrigators.clear()
	queue_redraw()


func get_field_save_data() -> Array:
	var result: Array = []
	for cell: Vector2i in fields:
		var state: CropState = fields[cell]
		result.append({
			"cell_x": cell.x, "cell_y": cell.y,
			"crop_id": String(state.crop_id),
			"growth_progress": state.growth_progress,
			"soil_quality": state.soil_quality,
			"moisture": state.moisture,
			"nutrients": state.nutrients,
		})
	return result


func load_field_save_data(entries: Array) -> void:
	for raw in entries:
		var entry: Dictionary = raw
		var cell := Vector2i(int(entry["cell_x"]), int(entry["cell_y"]))
		var state := CropState.new()
		state.crop_id = StringName(entry.get("crop_id", ""))
		state.growth_progress = float(entry.get("growth_progress", 0.0))
		state.soil_quality = float(entry.get("soil_quality", 1.0))
		state.moisture = float(entry.get("moisture", 1.0))
		state.nutrients = float(entry.get("nutrients", 1.0))
		fields[cell] = state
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
