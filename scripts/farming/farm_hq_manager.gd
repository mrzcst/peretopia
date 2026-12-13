class_name FarmHQManager
extends Node
## Registry of Farm HQs, field association and the shared raw-storage policy.
## The ONE authoritative inventory of an HQ is its Building.output_inventory.

enum Mode { SHARED, EQUAL, CUSTOM, PROPORTIONAL }

const MODE_NAMES: Array[String] = ["Shared", "Equal reservation", "Custom reservation", "Proportional to size"]


class HQState extends RefCounted:
	var id: StringName = &""
	var building: Building
	var mode: int = 0
	var custom: Dictionary = {}     # field id -> reserved HU
	var usage: Dictionary = {}      # field id -> HU currently attributed to that field
	var fields: Array[FieldState] = []

	func get_storage() -> Inventory:
		return building.output_inventory


var hqs: Dictionary = {}            # StringName -> HQState
var _order: Array[StringName] = []


func register_hq(building: Building) -> void:
	if building == null or not building.data.is_farm_hq:
		return
	var state := HQState.new()
	state.id = building.instance_id
	state.building = building
	hqs[state.id] = state
	_order.append(state.id)
	_order.sort()


func clear() -> void:
	hqs.clear()
	_order.clear()


func get_hq(hq_id: StringName) -> HQState:
	return hqs.get(hq_id) as HQState


func get_hq_ids() -> Array[StringName]:
	return _order.duplicate()


# Nearest HQ whose management radius contains the field centre. Ties: lowest id.
func find_hq_for(origin: Vector2i, size: Vector2i) -> StringName:
	var centre := Vector2(origin) + Vector2(size) * 0.5
	var best_id: StringName = &""
	var best_dist := INF
	for hq_id in _order:
		var hq: HQState = hqs[hq_id]
		var hq_centre := Vector2(hq.building.origin_cell) + Vector2(hq.building.data.footprint) * 0.5
		var dist := centre.distance_to(hq_centre)
		if dist > float(hq.building.data.management_radius):
			continue
		if dist < best_dist - 0.0001:
			best_dist = dist
			best_id = hq_id
	return best_id


func attach_field(field: FieldState, hq_id: StringName) -> bool:
	var hq := get_hq(hq_id)
	if hq == null:
		return false
	if not hq.fields.has(field):
		hq.fields.append(field)
		hq.fields.sort_custom(_field_before)
	field.hq_id = hq_id
	return true


static func _field_before(a: FieldState, b: FieldState) -> bool:
	return String(a.id) < String(b.id)


func detach_field(field: FieldState) -> void:
	var hq := get_hq(field.hq_id)
	if hq == null:
		return
	hq.fields.erase(field)
	hq.usage.erase(field.id)
	hq.custom.erase(field.id)


# ---------- reservations ----------

func get_capacity(hq_id: StringName) -> int:
	var hq := get_hq(hq_id)
	return 0 if hq == null else hq.get_storage().capacity


func get_reservation(hq_id: StringName, field_id: StringName) -> int:
	var hq := get_hq(hq_id)
	if hq == null or hq.fields.is_empty():
		return 0
	var capacity := hq.get_storage().capacity
	match hq.mode:
		Mode.EQUAL:
			return floori(float(capacity) / float(hq.fields.size()))
		Mode.CUSTOM:
			return int(hq.custom.get(field_id, 0))
		Mode.PROPORTIONAL:
			var total_cells := 0
			var own_cells := 0
			for field in hq.fields:
				total_cells += field.cell_count()
				if field.id == field_id:
					own_cells = field.cell_count()
			if total_cells <= 0:
				return 0
			return floori(float(capacity) * float(own_cells) / float(total_cells))
	return 0


func get_usage(hq_id: StringName, field_id: StringName) -> int:
	var hq := get_hq(hq_id)
	if hq == null:
		return 0
	reconcile(hq)
	return int(hq.usage.get(field_id, 0))


func set_mode(hq_id: StringName, mode: int) -> void:
	var hq := get_hq(hq_id)
	if hq != null and mode >= 0 and mode < MODE_NAMES.size():
		hq.mode = mode


# Custom reservations must never add up to more than the HQ capacity.
func set_custom_reservation(hq_id: StringName, field_id: StringName, amount: int) -> bool:
	var hq := get_hq(hq_id)
	if hq == null or amount < 0:
		return false
	var total := amount
	for field in hq.fields:
		if field.id != field_id:
			total += int(hq.custom.get(field.id, 0))
	if total > hq.get_storage().capacity:
		return false
	hq.custom[field_id] = amount
	return true


# ---------- deposits ----------

# When stock leaves the HQ (vehicles, sales) every field gives up a proportional
# share of its attributed usage. Deterministic: shares in id order, remainder in id order.
func reconcile(hq: HQState) -> void:
	var stored := hq.get_storage().get_total()
	var attributed := 0
	for fid in hq.usage:
		attributed += int(hq.usage[fid])
	if attributed <= stored:
		return
	var excess := attributed - stored
	var ids: Array = hq.usage.keys()
	ids.sort()
	var removed := 0
	for fid in ids:
		var own := int(hq.usage[fid])
		var share := mini(floori(float(excess) * float(own) / float(attributed)), own)
		hq.usage[fid] = own - share
		removed += share
	var left := excess - removed
	for fid in ids:
		if left <= 0:
			break
		var take := mini(left, int(hq.usage[fid]))
		hq.usage[fid] = int(hq.usage[fid]) - take
		left -= take


# Soft reservations: space may be borrowed unless an entitled field is waiting.
func max_deposit(field: FieldState, requested: int) -> int:
	var hq := get_hq(field.hq_id)
	if hq == null or requested <= 0:
		return 0
	reconcile(hq)
	var allowed := mini(requested, hq.get_storage().get_free_space())
	var own_usage := int(hq.usage.get(field.id, 0))
	var within_own := own_usage + requested <= get_reservation(field.hq_id, field.id)
	if not within_own:
		for other in hq.fields:
			if other == field or not other.waiting_for_storage:
				continue
			if int(hq.usage.get(other.id, 0)) < get_reservation(field.hq_id, other.id):
				return 0        # an entitled field is waiting: do not borrow now
	return allowed


# All-or-nothing: either the whole harvest is stored or nothing changes.
func deposit(field: FieldState, item_id: StringName, amount: int) -> bool:
	var hq := get_hq(field.hq_id)
	if hq == null or amount <= 0:
		return false
	if max_deposit(field, amount) < amount or not hq.get_storage().add(item_id, amount):
		field.waiting_for_storage = true
		return false
	hq.usage[field.id] = int(hq.usage.get(field.id, 0)) + amount
	field.waiting_for_storage = false
	return true


# ---------- saving ----------

func to_dict() -> Dictionary:
	var result := {}
	for hq_id in _order:
		var hq: HQState = hqs[hq_id]
		var custom := {}
		for fid in hq.custom:
			custom[String(fid)] = int(hq.custom[fid])
		var usage := {}
		for fid in hq.usage:
			usage[String(fid)] = int(hq.usage[fid])
		result[String(hq_id)] = {"mode": hq.mode, "custom": custom, "usage": usage}
	return result


func load_dict(data: Dictionary) -> void:
	for key in data:
		var hq := get_hq(StringName(key))
		if hq == null:
			continue
		var entry: Dictionary = data[key]
		hq.mode = int(entry.get("mode", 0))
		hq.custom.clear()
		for fid in entry.get("custom", {}):
			hq.custom[StringName(fid)] = int(entry["custom"][fid])
		hq.usage.clear()
		for fid in entry.get("usage", {}):
			hq.usage[StringName(fid)] = int(entry["usage"][fid])
