class_name SaveManager
extends Node

const SAVE_PATH := "user://savegame.json"
const TEMP_PATH := "user://savegame.tmp"
const BACKUP_PATH := "user://savegame.bak"
const SAVE_VERSION: int = 1

var _clock: SimulationClock
var _world: World
var _farming: FarmingManager
var _production: ProductionManager
var _transfers: TransferManager
var _economy: EconomyManager


func setup(clock: SimulationClock, world: World, farming: FarmingManager,
		production: ProductionManager, transfers: TransferManager,
		economy: EconomyManager) -> void:
	_clock = clock
	_world = world
	_farming = farming
	_production = production
	_transfers = transfers
	_economy = economy


func save_game() -> bool:
	var text := JSON.stringify(_collect(), "\t")
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write save file: " + error_string(FileAccess.get_open_error()))
		return false
	file.store_string(text)
	file.close()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(SAVE_PATH, BACKUP_PATH)
		DirAccess.remove_absolute(SAVE_PATH)
	return DirAccess.rename_absolute(TEMP_PATH, SAVE_PATH) == OK


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		push_warning("No save file found.")
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(SAVE_PATH)) != OK:
		push_error("Save file is damaged (line %d)." % json.get_error_line())
		return false
	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("Save file has an unexpected format.")
		return false
	var data: Dictionary = json.data
	var version := int(data.get("save_version", 0))
	if version < 1 or version > SAVE_VERSION:
		push_error("Unsupported save version: %d" % version)
		return false
	data = _migrate(data, version)
	_restore(data)
	return true


func _migrate(data: Dictionary, _from_version: int) -> Dictionary:
	return data                 # future save versions get their conversion steps here


func _collect() -> Dictionary:
	var buildings: Array = []
	for building in _world.get_all_buildings():
		var entry := {
			"building_id": String(building.data.id),
			"instance_id": String(building.instance_id),
			"cell_x": building.origin_cell.x,
			"cell_y": building.origin_cell.y,
			"rotation": 0,
			"input_inventory": building.input_inventory.to_dict(),
			"output_inventory": building.output_inventory.to_dict(),
		}
		var machine := _production.get_machine(building)
		if machine != null:
			entry["machine"] = machine.to_dict()
		buildings.append(entry)
	var links: Array = []
	for link in _transfers.links:
		links.append({
			"source": String(link.source.instance_id),
			"destination": String(link.destination.instance_id),
		})
	return {
		"save_version": SAVE_VERSION,
		"simulation_time": _clock.simulation_time,
		"next_building_number": _world.next_building_number,
		"player": {"money": _economy.money},
		"buildings": buildings,
		"fields": _farming.get_field_save_data(),
		"links": links,
	}


# Restore order: clear everything, place buildings (their definitions), then pour state back in.
func _restore(data: Dictionary) -> void:
	_world.clear_all()
	_production.clear()
	_transfers.clear()
	_economy.clear_sellers()
	_farming.clear()
	var by_id := {}
	for raw in data.get("buildings", []):
		var entry: Dictionary = raw
		var definition: BuildingData = Content.buildings.get(StringName(entry["building_id"]))
		if definition == null:
			push_error("Save refers to unknown building '%s'." % entry["building_id"])
			continue
		var origin := Vector2i(int(entry["cell_x"]), int(entry["cell_y"]))
		var building := _world.place_building(definition, origin)
		if building == null:
			push_error("Could not place '%s' at %s." % [definition.id, origin])
			continue
		building.instance_id = StringName(entry["instance_id"])
		building.input_inventory.load_dict(entry.get("input_inventory", {}))
		building.output_inventory.load_dict(entry.get("output_inventory", {}))
		var machine := _production.get_machine(building)
		if machine != null and entry.has("machine"):
			machine.load_dict(entry["machine"])
		by_id[building.instance_id] = building
	_world.next_building_number = int(data.get("next_building_number", by_id.size() + 1))
	_farming.load_field_save_data(data.get("fields", []))
	for raw in data.get("links", []):
		var link_entry: Dictionary = raw
		var source: Building = by_id.get(StringName(link_entry["source"]))
		var target: Building = by_id.get(StringName(link_entry["destination"]))
		_transfers.add_link(source, target)
	var player: Dictionary = data.get("player", {})
	_economy.set_money(int(player.get("money", 0)))
	_clock.simulation_time = float(data.get("simulation_time", 0.0))
