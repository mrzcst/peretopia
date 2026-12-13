extends Node

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	_test_association()
	_test_reservations()
	_test_shared_and_soft()
	_test_reconcile()
	print("Tests finished: %d checks, %d failures." % [_checks, _failures])
	get_tree().quit()


func _make_hq(id: StringName, origin: Vector2i, capacity: int, radius: int) -> Building:
	var data := BuildingData.new()
	data.id = &"farm_hq"
	data.footprint = Vector2i(3, 3)
	data.is_farm_hq = true
	data.management_radius = radius
	data.output_capacity = capacity
	var building := Building.new()
	building.setup(data, origin, id)
	return building


func _make_field(id: StringName, origin: Vector2i, size: Vector2i) -> FieldState:
	var field := FieldState.new()
	field.id = id
	field.origin = origin
	field.size = size
	field.crop_id = &"wheat"
	return field


func _test_association() -> void:
	var manager := FarmHQManager.new()
	var hq_a := _make_hq(&"hq_a", Vector2i(0, 0), 100, 12)
	var hq_b := _make_hq(&"hq_b", Vector2i(20, 0), 100, 12)
	manager.register_hq(hq_b)
	manager.register_hq(hq_a)
	_check(manager.find_hq_for(Vector2i(16, 0), Vector2i(2, 2)) == &"hq_b", "nearest HQ wins")
	_check(manager.find_hq_for(Vector2i(11, 1), Vector2i(1, 1)) == &"hq_a", "ties go to the lowest id")
	_check(manager.find_hq_for(Vector2i(60, 60), Vector2i(2, 2)) == &"", "out of range: no HQ")
	manager.free()
	hq_a.free()
	hq_b.free()


func _test_reservations() -> void:
	var manager := FarmHQManager.new()
	var hq := _make_hq(&"hq_a", Vector2i(0, 0), 100, 12)
	manager.register_hq(hq)
	var small := _make_field(&"field_0001", Vector2i(4, 0), Vector2i(4, 4))
	var large := _make_field(&"field_0002", Vector2i(4, 6), Vector2i(8, 6))
	manager.attach_field(small, &"hq_a")
	manager.attach_field(large, &"hq_a")
	manager.set_mode(&"hq_a", FarmHQManager.Mode.EQUAL)
	_check(manager.get_reservation(&"hq_a", small.id) == 50, "equal: 50 each")
	manager.set_mode(&"hq_a", FarmHQManager.Mode.PROPORTIONAL)
	_check(manager.get_reservation(&"hq_a", small.id) == 25, "proportional: 16 of 64 cells = 25")
	_check(manager.get_reservation(&"hq_a", large.id) == 75, "proportional: 48 of 64 cells = 75")
	manager.set_mode(&"hq_a", FarmHQManager.Mode.CUSTOM)
	_check(manager.set_custom_reservation(&"hq_a", small.id, 60), "custom: 60 accepted")
	_check(not manager.set_custom_reservation(&"hq_a", large.id, 50), "custom: total 110 is rejected")
	_check(manager.set_custom_reservation(&"hq_a", large.id, 40), "custom: total 100 accepted")
	manager.free()
	hq.free()


func _test_shared_and_soft() -> void:
	var manager := FarmHQManager.new()
	var hq := _make_hq(&"hq_a", Vector2i(0, 0), 100, 12)
	manager.register_hq(hq)
	var a := _make_field(&"field_0001", Vector2i(4, 0), Vector2i(4, 4))
	var b := _make_field(&"field_0002", Vector2i(4, 6), Vector2i(4, 4))
	manager.attach_field(a, &"hq_a")
	manager.attach_field(b, &"hq_a")
	_check(manager.deposit(a, &"wheat", 100), "shared: one field may use everything")
	_check(not manager.deposit(b, &"wheat", 1), "shared: full storage rejects, nothing lost")
	_check(hq.output_inventory.get_total() == 100, "shared: stock is unchanged after a rejection")
	hq.output_inventory.remove(&"wheat", 100)
	manager.reconcile(manager.get_hq(&"hq_a"))
	b.waiting_for_storage = false   # the storage was emptied, so B is no longer waiting
	# soft reservations
	manager.set_mode(&"hq_a", FarmHQManager.Mode.EQUAL)
	_check(manager.deposit(a, &"wheat", 80), "soft: A may borrow B's unused reservation")
	_check(not manager.deposit(b, &"wheat", 40), "soft: B does not fit (only 20 free)")
	_check(b.waiting_for_storage, "soft: B is marked as waiting")
	_check(manager.max_deposit(a, 10) == 0, "soft: A may not borrow while B is entitled and waiting")
	hq.output_inventory.remove(&"wheat", 60)
	_check(manager.deposit(b, &"wheat", 40), "soft: B deposits once space is free")
	_check(hq.output_inventory.get_total() == 60, "soft: stock 20 (A) + 40 (B) = 60")
	_check(manager.get_usage(&"hq_a", a.id) == 20, "soft: A's usage shrank when stock left")
	manager.free()
	hq.free()


func _test_reconcile() -> void:
	var manager := FarmHQManager.new()
	var hq := _make_hq(&"hq_a", Vector2i(0, 0), 100, 12)
	manager.register_hq(hq)
	var a := _make_field(&"field_0001", Vector2i(4, 0), Vector2i(4, 4))
	var b := _make_field(&"field_0002", Vector2i(4, 6), Vector2i(4, 4))
	manager.attach_field(a, &"hq_a")
	manager.attach_field(b, &"hq_a")
	manager.deposit(a, &"wheat", 30)
	manager.deposit(b, &"wheat", 10)
	hq.output_inventory.remove(&"wheat", 20)
	_check(manager.get_usage(&"hq_a", a.id) == 15, "reconcile: A gives up 15")
	_check(manager.get_usage(&"hq_a", b.id) == 5, "reconcile: B gives up 5")
	manager.free()
	hq.free()


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  ", label)
	else:
		_failures += 1
		push_error("FAIL: " + label)
