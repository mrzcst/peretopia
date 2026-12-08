class_name MachineState
extends RefCounted

enum Status { IDLE, RUNNING, MISSING_INPUT, OUTPUT_BLOCKED, NO_POWER, DISABLED }

var building: Building
var recipe: RecipeData
var enabled: bool = true
var cycle_running: bool = false
var progress_seconds: float = 0.0
var status: Status = Status.IDLE


func _init(p_building: Building, p_recipe: RecipeData) -> void:
	building = p_building
	recipe = p_recipe
	_update_visuals()


func step(delta: float) -> void:
	if not enabled:                     # a disabled machine pauses mid-cycle
		status = Status.DISABLED
		_update_visuals()
		return
	if not cycle_running:
		if not _has_all_inputs():
			status = Status.MISSING_INPUT
			_update_visuals()
			return
		if not _has_output_capacity():
			status = Status.OUTPUT_BLOCKED
			_update_visuals()
			return
		_consume_inputs()
		cycle_running = true
		progress_seconds = 0.0
	status = Status.RUNNING
	progress_seconds += delta
	if progress_seconds >= recipe.processing_time:
		_add_outputs()
		cycle_running = false
		progress_seconds = 0.0
		status = Status.IDLE
	_update_visuals()


func get_status_text() -> String:
	match status:
		Status.RUNNING:
			return "Running"
		Status.MISSING_INPUT:
			return "Missing input"
		Status.OUTPUT_BLOCKED:
			return "Output blocked (storage full)"
		Status.DISABLED:
			return "Disabled"
		Status.NO_POWER:
			return "No power"
	return "Idle"


func to_dict() -> Dictionary:           # for saving (Weekend 12)
	return {"enabled": enabled, "cycle_running": cycle_running, "progress_seconds": progress_seconds}


func load_dict(data: Dictionary) -> void:
	enabled = bool(data.get("enabled", true))
	cycle_running = bool(data.get("cycle_running", false))
	progress_seconds = float(data.get("progress_seconds", 0.0))
	_update_visuals()


func _has_all_inputs() -> bool:
	for item_id in recipe.inputs:
		if not building.input_inventory.can_remove(item_id, recipe.inputs[item_id]):
			return false
	return true


func _has_output_capacity() -> bool:
	var needed := 0
	for item_id in recipe.outputs:
		needed += recipe.outputs[item_id]
	return building.output_inventory.get_free_space() >= needed


func _consume_inputs() -> void:
	for item_id in recipe.inputs:
		building.input_inventory.remove(item_id, recipe.inputs[item_id])


func _add_outputs() -> void:
	for item_id in recipe.outputs:
		building.output_inventory.add(item_id, recipe.outputs[item_id])


func _update_visuals() -> void:
	var color := Color.GRAY
	match status:
		Status.RUNNING:
			color = Color(0.2, 0.9, 0.2)
		Status.MISSING_INPUT:
			color = Color(0.95, 0.85, 0.2)
		Status.OUTPUT_BLOCKED:
			color = Color(0.95, 0.25, 0.2)
		Status.DISABLED:
			color = Color(0.2, 0.2, 0.2)
	var bar := -1.0
	if cycle_running:
		bar = progress_seconds / recipe.processing_time
	building.set_visual_state(color, bar)
