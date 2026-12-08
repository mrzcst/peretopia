class_name ProductionManager
extends Node

var machines: Array[MachineState] = []


func on_building_placed(building: Building) -> void:
	if building.data.recipe_id == &"":
		return
	var recipe: RecipeData = Content.recipes.get(building.data.recipe_id)
	if recipe == null:
		push_error("No recipe '%s' for building '%s'." % [building.data.recipe_id, building.data.id])
		return
	machines.append(MachineState.new(building, recipe))


func simulation_step(delta: float) -> void:
	for machine in machines:
		machine.step(delta)


func get_machine(building: Building) -> MachineState:
	for machine in machines:
		if machine.building == building:
			return machine
	return null


func clear() -> void:
	machines.clear()
