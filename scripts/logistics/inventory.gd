class_name Inventory
extends RefCounted

signal quantity_changed(item_id: StringName, quantity: int)

var capacity: int = 100                 # total items this inventory can hold
var quantities: Dictionary = {}         # item id -> int


func get_quantity(item_id: StringName) -> int:
	return int(quantities.get(item_id, 0))


func get_total() -> int:
	var total := 0
	for item_id in quantities:
		total += int(quantities[item_id])
	return total


func get_free_space() -> int:
	return maxi(0, capacity - get_total())


func can_add(item_id: StringName, amount: int) -> bool:
	return item_id != &"" and amount > 0 and amount <= get_free_space()


func can_remove(item_id: StringName, amount: int) -> bool:
	return amount > 0 and get_quantity(item_id) >= amount


func add(item_id: StringName, amount: int) -> bool:
	if not can_add(item_id, amount):
		return false
	var new_amount := get_quantity(item_id) + amount
	quantities[item_id] = new_amount
	quantity_changed.emit(item_id, new_amount)
	return true


func remove(item_id: StringName, amount: int) -> bool:
	if not can_remove(item_id, amount):
		return false
	var new_amount := get_quantity(item_id) - amount
	quantities[item_id] = new_amount
	quantity_changed.emit(item_id, new_amount)
	return true


func to_dict() -> Dictionary:           # for saving (Weekend 12)
	var result := {}
	for item_id in quantities:
		if int(quantities[item_id]) > 0:
			result[String(item_id)] = int(quantities[item_id])
	return result


func load_dict(data: Dictionary) -> void:
	for old_id in quantities.keys():
		quantities[old_id] = 0
		quantity_changed.emit(old_id, 0)
	for key in data:
		quantities[StringName(key)] = int(data[key])
		quantity_changed.emit(StringName(key), int(data[key]))
