class_name HQPanel
extends InfoPanel

signal message(text: String)

var _manager: FarmHQManager
var _hq_id: StringName = &""
var _mode_picker: OptionButton
var _rows_box: VBoxContainer
var _rows: Dictionary = {}              # field id -> {"label": Label, "spin": SpinBox}
var _signature: String = ""
var _updating: bool = false


func setup(manager: FarmHQManager) -> void:
	_manager = manager
	_mode_picker = OptionButton.new()
	for mode_name in FarmHQManager.MODE_NAMES:
		_mode_picker.add_item(mode_name)
	_mode_picker.item_selected.connect(_on_mode_selected)
	_extra.add_child(_mode_picker)
	_rows_box = VBoxContainer.new()
	_extra.add_child(_rows_box)


func show_hq(hq_id: StringName) -> void:
	_hq_id = hq_id
	_signature = ""
	show()
	refresh()


func refresh() -> void:
	if not visible:
		return
	var hq := _manager.get_hq(_hq_id)
	if hq == null:
		hide()
		return
	var storage := hq.get_storage()
	var lines := PackedStringArray()
	lines.append("Storage: %d / %d HU" % [storage.get_total(), storage.capacity])
	for item_id in storage.quantities:
		if int(storage.quantities[item_id]) > 0:
			lines.append("   %s: %d" % [String(item_id).capitalize(), storage.quantities[item_id]])
	lines.append("Linked fields: %d" % hq.fields.size())
	lines.append("Radius: %d cells" % hq.building.data.management_radius)
	_title.text = "Farm HQ " + String(hq.id)
	_body.text = "\n".join(lines)
	var signature := str(hq.mode) + "|"
	for field in hq.fields:
		signature += String(field.id) + ","
	if signature != _signature:
		_signature = signature
		_rebuild_rows(hq)
	_updating = true
	_mode_picker.select(hq.mode)
	for field in hq.fields:
		var row: Dictionary = _rows[field.id]
		var label: Label = row["label"]
		label.text = "%s (%d cells)  reserved %d, using %d" % [
			String(field.id), field.cell_count(),
			_manager.get_reservation(_hq_id, field.id), _manager.get_usage(_hq_id, field.id)]
		var spin: SpinBox = row["spin"]
		spin.max_value = storage.capacity
		if not spin.get_line_edit().has_focus():
			spin.set_value_no_signal(int(hq.custom.get(field.id, 0)))
	_updating = false


func _rebuild_rows(hq: FarmHQManager.HQState) -> void:
	for child in _rows_box.get_children():
		child.queue_free()
	_rows.clear()
	for field in hq.fields:
		var label := Label.new()
		_rows_box.add_child(label)
		var spin := SpinBox.new()
		spin.step = 1
		spin.prefix = "Reserve: "
		spin.suffix = "HU"
		spin.visible = hq.mode == FarmHQManager.Mode.CUSTOM
		var field_id := field.id
		spin.value_changed.connect(func(value: float) -> void: _on_custom_changed(field_id, int(value)))
		_rows_box.add_child(spin)
		_rows[field.id] = {"label": label, "spin": spin}


func _on_mode_selected(index: int) -> void:
	if _updating:
		return
	_manager.set_mode(_hq_id, index)
	_signature = ""
	refresh()


func _on_custom_changed(field_id: StringName, amount: int) -> void:
	if _updating:
		return
	if not _manager.set_custom_reservation(_hq_id, field_id, amount):
		message.emit("Reservations cannot add up to more than the HQ capacity.")
	_signature = ""
	refresh()
