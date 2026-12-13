extends Node

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	_test_no_hq()
	_test_cycle()
	_test_full_storage()
	_test_disabled_and_pending()
	print("Tests finished: %d checks, %d failures." % [_checks, _failures])
	get_tree().quit()


func _make_setup(capacity: int) -> Dictionary:
	var data := BuildingData.new()
	data.id = &"farm_hq"
	data.footprint = Vector2i(3, 3)
	data.is_farm_hq = true
	data.management_radius = 12
	data.output_capacity = capacity
	var hq := Building.new()
	hq.setup(data, Vector2i(6, 0), &"hq_a")
	var hqs := FarmHQManager.new()
	hqs.register_hq(hq)
	var farming := FarmingManager.new()
	farming.setup(null, hqs)
	return {"hq": hq, "hqs": hqs, "farming": farming}


func _free_setup(s: Dictionary) -> void:
	s["farming"].free()
	s["hqs"].free()
	s["hq"].free()


func _test_no_hq() -> void:
	var hqs := FarmHQManager.new()
	var farming := FarmingManager.new()
	farming.setup(null, hqs)
	_check(farming.create_field(Vector2i(0, 0), Vector2i(4, 4), &"wheat") == null, "no HQ: field refused")
	farming.free()
	hqs.free()


func _test_cycle() -> void:
	var s := _make_setup(1000)
	var farming: FarmingManager = s["farming"]
	var hq: Building = s["hq"]
	var field := farming.create_field(Vector2i(0, 0), Vector2i(4, 4), &"wheat")
	_check(field != null, "field created inside HQ range")
	var crop: CropData = Content.crops[&"wheat"]
	var expected := crop.base_yield * 16
	for i in range(29):
		farming.simulation_step(1.0)
	_check(hq.output_inventory.get_total() == 0, "nothing delivered before the crop is ripe")
	farming.simulation_step(1.0)
	_check(hq.output_inventory.get_total() == expected, "harvest delivered to the HQ: %d HU" % expected)
	_check(field.cycles_completed == 1 and field.progress == 0.0, "next cycle started automatically")
	_check(farming.estimate_yield(field) == roundi(expected * field.nutrients), "yield follows nutrients")
	_free_setup(s)


func _test_full_storage() -> void:
	var s := _make_setup(100)
	var farming: FarmingManager = s["farming"]
	var hq: Building = s["hq"]
	var field := farming.create_field(Vector2i(0, 0), Vector2i(4, 4), &"wheat")
	for i in range(30):
		farming.simulation_step(1.0)
	var after_first := hq.output_inventory.get_total()
	for i in range(35):
		farming.simulation_step(1.0)
	_check(field.status == FieldState.Status.WAITING_FOR_STORAGE, "full HQ: field waits for storage")
	_check(hq.output_inventory.get_total() == after_first, "full HQ: nothing lost or duplicated")
	_check(field.is_mature(), "full HQ: the crop stays ripe")
	hq.output_inventory.remove(&"wheat", after_first)
	farming.simulation_step(1.0)
	_check(hq.output_inventory.get_total() > 0 and not field.waiting_for_storage, "delivery resumes when space frees")
	_free_setup(s)


func _test_disabled_and_pending() -> void:
	var s := _make_setup(1000)
	var farming: FarmingManager = s["farming"]
	var field := farming.create_field(Vector2i(0, 0), Vector2i(2, 2), &"wheat")
	farming.set_field_enabled(field, false)
	for i in range(40):
		farming.simulation_step(1.0)
	_check(field.progress == 0.0 and field.status == FieldState.Status.DISABLED, "disabled field does not grow")
	farming.set_field_enabled(field, true)
	for i in range(10):
		farming.simulation_step(1.0)
	if Content.crops.has(&"corn"):
		farming.request_crop_change(field, &"corn")
		_check(field.crop_id == &"wheat" and field.pending_crop_id == &"corn", "crop change waits for the harvest")
		for i in range(25):
			farming.simulation_step(1.0)
		_check(field.crop_id == &"corn", "crop change applied after the harvest")
	_free_setup(s)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  ", label)
	else:
		_failures += 1
		push_error("FAIL: " + label)
