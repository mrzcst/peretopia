class_name CropData
extends Resource

@export var id: StringName
@export var display_name: String = ""
@export var growth_time_seconds: float = 30.0
@export var base_yield: int = 6
@export_range(0.0, 10.0) var water_requirement: float = 1.0
@export_range(0.0, 10.0) var nutrient_requirement: float = 1.0
@export var harvest_item_id: StringName
