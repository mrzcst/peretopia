class_name EconomyManager
extends Node

signal balance_changed(new_balance: int)
signal sale_completed(item_id: StringName, quantity: int, revenue: int)
signal notification(text: String)

@export var starting_money: int = 500

var money: int = 0
var sellers: Array[Building] = []


func _ready() -> void:
	money = starting_money


func can_afford(cost: int) -> bool:
	return cost <= money


func spend(cost: int) -> bool:
	if cost < 0 or cost > money:
		return false
	money -= cost
	balance_changed.emit(money)
	return true


func earn(amount: int) -> void:
	if amount <= 0:
		return
	money += amount
	balance_changed.emit(money)


func set_money(amount: int) -> void:        # used by loading (Weekend 12)
	money = amount
	balance_changed.emit(money)


func on_building_placed(building: Building) -> void:
	if building.data.sells_items:
		sellers.append(building)


func clear_sellers() -> void:
	sellers.clear()


func simulation_step(_delta: float) -> void:
	for seller in sellers:
		_sell_everything(seller)


# Stage 1 of the economy: a fixed price for every unit, sold instantly.
func _sell_everything(seller: Building) -> void:
	var inv := seller.input_inventory
	for item_id in inv.quantities.keys():
		var quantity := inv.get_quantity(item_id)
		if quantity <= 0:
			continue
		var item: ItemData = Content.items[item_id]
		var revenue := quantity * item.base_value
		if inv.remove(item_id, quantity):
			earn(revenue)
			sale_completed.emit(item_id, quantity, revenue)
