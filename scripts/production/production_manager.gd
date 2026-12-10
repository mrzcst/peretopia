class_name ProductionManager
extends Node

var machines: Array[MachineState] = []
var extractors: Array[Building] = []


func on_building_placed(building: Building) -> void:
	if building.data.extracts_item != &"":
		extractors.append(building)
		return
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
	for extractor in extractors:
		var ok := extractor.output_inventory.add(extractor.data.extracts_item,
		extractor.data.extract_amount)
		extractor.set_visual_state(Color(0.2, 0.9, 0.2) if ok else Color(0.95, 0.25, 0.2), -1.0)

func get_machine(building: Building) -> MachineState:
	for machine in machines:
		if machine.building == building:
			return machine
	return null


func clear() -> void:
	machines.clear()
	extractors.clear()
