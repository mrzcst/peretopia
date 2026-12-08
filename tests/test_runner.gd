extends Node

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	_test_basic_rules()
	_test_capacity()
	_test_transfer()
	print("Tests finished: %d checks, %d failures." % [_checks, _failures])
	get_tree().quit()


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  ", label)
	else:
		_failures += 1
		push_error("FAIL: " + label)


func _test_basic_rules() -> void:
	var inv := Inventory.new()
	_check(inv.add(&"wheat", 5), "add 5 wheat")
	_check(not inv.add(&"wheat", 0), "adding zero is rejected")
	_check(not inv.add(&"wheat", -3), "adding a negative is rejected")
	_check(not inv.remove(&"wheat", 6), "cannot remove more than owned")
	_check(inv.get_quantity(&"wheat") == 5, "failed remove changes nothing")
	_check(inv.remove(&"wheat", 5), "remove all")
	_check(inv.get_quantity(&"wheat") == 0, "quantity is never negative")


func _test_capacity() -> void:
	var inv := Inventory.new()
	inv.capacity = 10
	_check(inv.add(&"wheat", 8), "fill to 8 of 10")
	_check(not inv.add(&"flour", 5), "over-capacity add is rejected")
	_check(inv.get_free_space() == 2, "free space is 2")


func _test_transfer() -> void:
	var source := Inventory.new()
	var target := Inventory.new()
	target.capacity = 3
	source.add(&"wheat", 5)
	var moved := TransferManager.transfer_item(source, target, &"wheat", 5)
	_check(moved == 3, "only the accepted amount moves")
	_check(source.get_quantity(&"wheat") == 2, "source keeps the rest")
	_check(source.get_quantity(&"wheat") + target.get_quantity(&"wheat") == 5,
			"no items created or destroyed")
	_check(TransferManager.transfer_item(source, target, &"wheat", 2) == 0,
			"full target accepts nothing")
	_check(source.get_quantity(&"wheat") == 2, "failed transfer changes neither side")
