extends Node
# Autoload named "Content". Do NOT give this script a class_name.

var items: Dictionary = {}
var crops: Dictionary = {}
var buildings: Dictionary = {}


func _ready() -> void:
	_load_folder("res://data/items/", items)
	_load_folder("res://data/crops/", crops)
	_load_folder("res://data/buildings/", buildings)
	validate()


func _load_folder(path: String, target: Dictionary) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_error("Content: cannot open folder " + path)
		return
	for file_name in dir.get_files():
		# Exported games list files as "name.tres.remap"; this keeps both cases working.
		var clean_name := file_name.trim_suffix(".remap")
		if not clean_name.ends_with(".tres"):
			continue
		var res: Resource = load(path + clean_name)
		if res == null:
			push_error("Content: cannot load " + path + clean_name)
			continue
		var id = res.get(&"id")
		if id == null or id == &"":
			push_error("Content: empty id in " + clean_name)
			continue
		if target.has(id):
			push_error("Content: duplicate id '%s' in %s" % [id, clean_name])
			continue
		target[id] = res


func validate() -> bool:
	var errors: Array[String] = []
	for crop: CropData in crops.values():
		if not items.has(crop.harvest_item_id):
			errors.append("Crop '%s' points to unknown item '%s'." % [crop.id, crop.harvest_item_id])
		if crop.growth_time_seconds <= 0.0:
			errors.append("Crop '%s' needs a growth time above zero." % crop.id)
	for building: BuildingData in buildings.values():
		if building.footprint.x <= 0 or building.footprint.y <= 0:
			errors.append("Building '%s' has an invalid footprint." % building.id)
	for message in errors:
		push_error("Content: " + message)
	return errors.is_empty()
