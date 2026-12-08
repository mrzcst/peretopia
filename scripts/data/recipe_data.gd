class_name RecipeData
extends Resource

@export var id: StringName
@export var inputs: Dictionary[StringName, int] = {}      # item id -> quantity
@export var outputs: Dictionary[StringName, int] = {}
@export var processing_time: float = 5.0
@export var energy_cost: float = 1.0                      # unused until later
