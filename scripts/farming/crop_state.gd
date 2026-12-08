class_name CropState
extends RefCounted

var crop_id: StringName = &""
var growth_progress: float = 0.0     # 0.0 = just planted, 1.0 = ready
var soil_quality: float = 1.0
var moisture: float = 1.0
var nutrients: float = 1.0


func is_empty() -> bool:
	return crop_id == &""


func is_mature() -> bool:
	return crop_id != &"" and growth_progress >= 1.0


func reset_crop() -> void:           # keeps the soil values, clears the plant
	crop_id = &""
	growth_progress = 0.0
