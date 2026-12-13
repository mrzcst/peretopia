class_name FieldState
extends RefCounted
## One rectangular field. Runtime data only; the FarmingManager runs the simulation.

enum Status { NO_CROP, GROWING, WAITING_FOR_STORAGE, NO_HQ, DISABLED }

const SOIL_FERTILE: StringName = &"fertile"
const SOIL_NORMAL: StringName = &"normal"
const SOIL_POOR: StringName = &"poor"

var id: StringName = &""
var origin: Vector2i = Vector2i.ZERO
var size: Vector2i = Vector2i(1, 1)
var crop_id: StringName = &""
var pending_crop_id: StringName = &""      # applied when the next cycle starts
var hq_id: StringName = &""
var soil: StringName = SOIL_NORMAL
var enabled: bool = true
var progress: float = 0.0                  # 0..1
var moisture: float = 1.0
var nutrients: float = 1.0
var status: Status = Status.NO_CROP
var waiting_for_storage: bool = false
var last_yield: int = 0
var total_harvested: int = 0
var active_seconds: float = 0.0
var cycles_completed: int = 0
var seconds_to_harvest: float = -1.0       # derived estimate for the UI


static func soil_multiplier_for(soil_id: StringName) -> float:
	match soil_id:
		SOIL_FERTILE:
			return 1.2
		SOIL_POOR:
			return 0.75
	return 1.0


func cell_count() -> int:
	return size.x * size.y


func get_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(size.y):
		for x in range(size.x):
			cells.append(origin + Vector2i(x, y))
	return cells


func get_center() -> Vector2:
	return Vector2(origin) + Vector2(size) * 0.5


func is_mature() -> bool:
	return crop_id != &"" and progress >= 0.9999


func average_hu_per_minute() -> float:
	if active_seconds < 1.0:
		return 0.0
	return float(total_harvested) / (active_seconds / 60.0)


func status_text() -> String:
	match status:
		Status.GROWING:
			return "Growing"
		Status.WAITING_FOR_STORAGE:
			return "Waiting for storage"
		Status.NO_HQ:
			return "No Farm HQ in range"
		Status.DISABLED:
			return "Paused by player"
	return "No crop selected"


func to_dict() -> Dictionary:
	return {
		"id": String(id),
		"origin_x": origin.x, "origin_y": origin.y,
		"size_x": size.x, "size_y": size.y,
		"crop_id": String(crop_id),
		"pending_crop_id": String(pending_crop_id),
		"hq_id": String(hq_id),
		"soil": String(soil),
		"enabled": enabled,
		"progress": progress,
		"moisture": moisture,
		"nutrients": nutrients,
		"waiting_for_storage": waiting_for_storage,
		"last_yield": last_yield,
		"total_harvested": total_harvested,
		"active_seconds": active_seconds,
		"cycles_completed": cycles_completed,
	}


static func from_dict(data: Dictionary) -> FieldState:
	var field := FieldState.new()
	field.id = StringName(data.get("id", ""))
	field.origin = Vector2i(int(data.get("origin_x", 0)), int(data.get("origin_y", 0)))
	field.size = Vector2i(int(data.get("size_x", 1)), int(data.get("size_y", 1)))
	field.crop_id = StringName(data.get("crop_id", ""))
	field.pending_crop_id = StringName(data.get("pending_crop_id", ""))
	field.hq_id = StringName(data.get("hq_id", ""))
	field.soil = StringName(data.get("soil", "normal"))
	field.enabled = bool(data.get("enabled", true))
	field.progress = float(data.get("progress", 0.0))
	field.moisture = float(data.get("moisture", 1.0))
	field.nutrients = float(data.get("nutrients", 1.0))
	field.waiting_for_storage = bool(data.get("waiting_for_storage", false))
	field.last_yield = int(data.get("last_yield", 0))
	field.total_harvested = int(data.get("total_harvested", 0))
	field.active_seconds = float(data.get("active_seconds", 0.0))
	field.cycles_completed = int(data.get("cycles_completed", 0))
	return field
