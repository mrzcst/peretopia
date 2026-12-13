class_name FarmingManager
extends Node2D
## REPLACES the old per-cell FarmingManager. Owns field records and their automatic cycle:
## grow -> harvest -> deposit into the Farm HQ -> repeat.

signal notification(text: String)
signal field_created(field: FieldState)
signal field_removed(field_id: StringName)
signal field_harvested(field: FieldState, amount: int)

const MOISTURE_DECAY: float = 0.01
const WATER_STRESS_FACTOR: float = 0.5
const MAX_NUTRIENTS: float = 1.5
const INSET: float = 2.0

var max_field_dimension: int = 4                # research raises this in Stage 2
var fields: Dictionary = {}                     # StringName id -> FieldState
var field_order: Array[StringName] = []         # deterministic update order
var irrigators: Array[Building] = []            # wells (prototype water source)
var hq_manager: FarmHQManager

var _world: World
var _next_field_number: int = 1


func setup(world: World, hqs: FarmHQManager) -> void:
	_world = world
	hq_manager = hqs


# ---------- creating and removing ----------

func create_field(origin: Vector2i, size: Vector2i, crop_id: StringName) -> FieldState:
	if not Content.crops.has(crop_id):
		push_error("Unknown crop '%s'." % crop_id)
		return null
	if size.x <= 0 or size.y <= 0:
		return null
	var hq_id := hq_manager.find_hq_for(origin, size)
	if hq_id == &"":
		return null
	var field := FieldState.new()
	field.id = StringName("field_%04d" % _next_field_number)
	_next_field_number += 1
	field.origin = origin
	field.size = size
	field.crop_id = crop_id
	field.status = FieldState.Status.GROWING
	_register(field, hq_id)
	field_created.emit(field)
	return field


func remove_field(field_id: StringName) -> void:
	var field: FieldState = fields.get(field_id)
	if field == null:
		return
	if _world != null:
		_world.release_cells(field.get_cells())
	hq_manager.detach_field(field)
	fields.erase(field_id)
	field_order.erase(field_id)
	field_removed.emit(field_id)
	queue_redraw()


func get_field_at(cell: Vector2i) -> FieldState:
	if _world == null:
		return null
	return _world.get_occupant(cell) as FieldState


func _register(field: FieldState, hq_id: StringName) -> void:
	fields[field.id] = field
	field_order.append(field.id)
	field_order.sort()
	if hq_id != &"":
		hq_manager.attach_field(field, hq_id)
	if _world != null:
		_world.occupy_cells(field.get_cells(), field)
	queue_redraw()


# ---------- player settings ----------

func request_crop_change(field: FieldState, crop_id: StringName) -> void:
	if not Content.crops.has(crop_id) or crop_id == field.crop_id:
		field.pending_crop_id = &""
		return
	if field.progress <= 0.0:
		field.crop_id = crop_id         # nothing planted yet: change at once
		field.pending_crop_id = &""
	else:
		field.pending_crop_id = crop_id # applied after the current harvest
	queue_redraw()


func set_field_enabled(field: FieldState, value: bool) -> void:
	field.enabled = value
	queue_redraw()


func register_irrigator(building: Building) -> void:
	irrigators.append(building)


# ---------- simulation (one call per clock tick) ----------

func simulation_step(delta: float) -> void:
	for field_id in field_order:
		_step_field(fields[field_id], delta)
	for well in irrigators:
		for field_id in field_order:
			var field: FieldState = fields[field_id]
			if _field_in_range(field, well.origin_cell, well.data.irrigation_radius):
				field.moisture = minf(1.0, field.moisture + 0.2)
	queue_redraw()


func _step_field(field: FieldState, delta: float) -> void:
	if field.hq_id == &"":
		field.status = FieldState.Status.NO_HQ
		field.waiting_for_storage = false
		return
	if not field.enabled:
		field.status = FieldState.Status.DISABLED
		field.waiting_for_storage = false     # a paused field must not block others from borrowing
		return
	if field.crop_id == &"":
		field.status = FieldState.Status.NO_CROP
		return
	var crop: CropData = Content.crops[field.crop_id]
	field.active_seconds += delta
	var water_factor := 1.0 if field.moisture > 0.0 else WATER_STRESS_FACTOR
	if not field.is_mature():
		field.moisture = maxf(0.0, field.moisture - MOISTURE_DECAY * crop.water_requirement * delta)
		field.progress = minf(1.0, field.progress + delta / crop.growth_time_seconds * water_factor)
	field.seconds_to_harvest = (1.0 - field.progress) * crop.growth_time_seconds / water_factor
	if field.is_mature():
		_try_harvest(field, crop)
	else:
		field.status = FieldState.Status.GROWING


func _try_harvest(field: FieldState, crop: CropData) -> void:
	var amount := estimate_yield(field)
	if amount > 0 and not hq_manager.deposit(field, crop.harvest_item_id, amount):
		field.status = FieldState.Status.WAITING_FOR_STORAGE
		return                          # crop stays ripe; nothing is lost
	field.last_yield = amount
	field.total_harvested += amount
	field.cycles_completed += 1
	field.waiting_for_storage = false
	field.progress = 0.0
	field.nutrients = maxf(0.2, field.nutrients - 0.15 * crop.nutrient_requirement)
	_auto_fertilize(field)
	if field.pending_crop_id != &"":
		field.crop_id = field.pending_crop_id
		field.pending_crop_id = &""
	field.status = FieldState.Status.GROWING
	field_harvested.emit(field, amount)


# Uses fertilizer stored in the HQ's input inventory, no clicking required.
func _auto_fertilize(field: FieldState) -> void:
	if field.nutrients >= 1.0:
		return
	var hq := hq_manager.get_hq(field.hq_id)
	if hq != null and hq.building.input_inventory.remove(&"fertilizer_basic", 1):
		field.nutrients = minf(MAX_NUTRIENTS, field.nutrients + 0.5)


# Same formula the harvest uses, so panels can show the real number.
func estimate_yield(field: FieldState) -> int:
	if not Content.crops.has(field.crop_id):
		return 0
	var crop: CropData = Content.crops[field.crop_id]
	var raw := crop.base_yield * field.cell_count() * FieldState.soil_multiplier_for(field.soil) * field.nutrients
	return maxi(0, roundi(raw))


func _field_in_range(field: FieldState, centre: Vector2i, radius: int) -> bool:
	return (field.origin.x <= centre.x + radius and field.origin.x + field.size.x - 1 >= centre.x - radius
			and field.origin.y <= centre.y + radius and field.origin.y + field.size.y - 1 >= centre.y - radius)


# ---------- saving ----------

func get_save_data() -> Dictionary:
	var list: Array = []
	for field_id in field_order:
		list.append((fields[field_id] as FieldState).to_dict())
	return {"next_field_number": _next_field_number, "fields": list}


func load_save_data(data: Dictionary) -> void:
	_next_field_number = int(data.get("next_field_number", 1))
	for raw in data.get("fields", []):
		var field := FieldState.from_dict(raw)
		var hq_id := field.hq_id
		field.hq_id = &""
		if hq_id != &"" and hq_manager.get_hq(hq_id) == null:
			hq_id = &""                 # its HQ is gone: shown as "No Farm HQ in range"
		_register(field, hq_id)


func clear() -> void:
	fields.clear()
	field_order.clear()
	irrigators.clear()
	_next_field_number = 1
	queue_redraw()


# ---------- drawing ----------

func _draw() -> void:
	var font := ThemeDB.fallback_font
	for field_id in field_order:
		var field: FieldState = fields[field_id]
		var top_left := Vector2(field.origin * WorldGrid.CELL_SIZE)
		var px := Vector2(field.size * WorldGrid.CELL_SIZE)
		var rect := Rect2(top_left + Vector2(INSET, INSET), px - Vector2(INSET, INSET) * 2.0)
		draw_rect(rect, _color_for(field))
		for x in range(1, field.size.x):
			var gx := top_left.x + x * WorldGrid.CELL_SIZE.x
			draw_line(Vector2(gx, rect.position.y), Vector2(gx, rect.end.y), Color(0, 0, 0, 0.12))
		for y in range(1, field.size.y):
			var gy := top_left.y + y * WorldGrid.CELL_SIZE.y
			draw_line(Vector2(rect.position.x, gy), Vector2(rect.end.x, gy), Color(0, 0, 0, 0.12))
		var border := Color(0.85, 0.15, 0.1) if field.status == FieldState.Status.WAITING_FOR_STORAGE else Color(0, 0, 0, 0.6)
		draw_rect(rect, border, false, 2.0)
		var label := "%s %d%%" % [String(field.crop_id).capitalize(), roundi(field.progress * 100.0)]
		draw_string(font, top_left + Vector2(5, 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)


func _color_for(field: FieldState) -> Color:
	var soil := Color(0.45, 0.30, 0.15)
	var color := soil
	if field.is_mature():
		color = Color(0.95, 0.80, 0.20)
	elif field.crop_id != &"":
		color = soil.lerp(Color(0.25, 0.65, 0.20), field.progress)
		if field.moisture <= 0.0:
			color = color.darkened(0.35)
	if not field.enabled:
		color = color.darkened(0.5)
	return color
