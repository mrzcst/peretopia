class_name BuildingData
extends Resource

@export var id: StringName
@export var display_name: String = ""
@export var footprint: Vector2i = Vector2i(2, 2)
@export var construction_cost: int = 0
@export var category: StringName = &"production"
@export var scene: PackedScene
@export var color: Color = Color(0.8, 0.6, 0.2)
@export var icon: Texture2D

@export_group("Gameplay")
@export var needs_fieldable_soil: bool = false
@export var is_field: bool = false
@export var recipe_id: StringName = &""
@export var accepted_items: Array[StringName] = []
@export var sells_items: bool = false
@export var input_capacity: int = 100
@export var output_capacity: int = 100
@export var irrigation_radius: int = 0 # >0 makes this building a water source
@export var extracts_item: StringName = &""
@export var extract_amount: int = 1 # per simulation step
@export var required_resource: StringName = &""
@export var is_farm_hq: bool = false
@export var management_radius: int = 0       # cells; fields must have their centre inside it
