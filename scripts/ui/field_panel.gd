class_name FieldPanel
extends InfoPanel

var _farming: FarmingManager
var _field: FieldState = null
var _crop_picker: OptionButton
var _crop_ids: Array[StringName] = []
var _active_check: CheckButton
var _updating: bool = false


func setup(farming: FarmingManager) -> void:
	_farming = farming
	_crop_picker = OptionButton.new()
	for crop_id in Content.crops.keys():
		var crop: CropData = Content.crops[crop_id]
		_crop_picker.add_item(crop.display_name)
		_crop_ids.append(crop_id)
	_crop_picker.item_selected.connect(_on_crop_selected)
	_extra.add_child(_crop_picker)
	_active_check = CheckButton.new()
	_active_check.text = "Field active"
	_active_check.toggled.connect(_on_active_toggled)
	_extra.add_child(_active_check)


func show_field(field: FieldState) -> void:
	_field = field
	_updating = true
	var wanted := field.pending_crop_id if field.pending_crop_id != &"" else field.crop_id
	_crop_picker.select(maxi(0, _crop_ids.find(wanted)))
	_active_check.set_pressed_no_signal(field.enabled)
	_updating = false
	show()
	refresh()


func refresh() -> void:
	if _field == null or not visible:
		return
	if not _farming.fields.has(_field.id):
		hide()
		return
	var f := _field
	var hq := _farming.hq_manager.get_hq(f.hq_id)
	var crop_name := String(f.crop_id).capitalize()
	if f.pending_crop_id != &"":
		crop_name += "  (next: %s)" % String(f.pending_crop_id).capitalize()
	var lines := PackedStringArray()
	lines.append("Crop: " + crop_name)
	lines.append("Size: %d x %d  (%d cells)" % [f.size.x, f.size.y, f.cell_count()])
	lines.append("Farm HQ: " + (String(f.hq_id) if hq != null else "none"))
	lines.append("Progress: %d%%" % roundi(f.progress * 100.0))
	if f.status == FieldState.Status.GROWING and f.seconds_to_harvest >= 0.0:
		lines.append("Next harvest in: %d s" % ceili(f.seconds_to_harvest))
	lines.append("Yield per harvest: %d HU" % _farming.estimate_yield(f))
	lines.append("Last harvest: %d HU    Total: %d HU" % [f.last_yield, f.total_harvested])
	lines.append("Average: %.1f HU/min" % f.average_hu_per_minute())
	lines.append("Soil: %s   Water: %d%%   Nutrients: %d%%" % [
		String(f.soil).capitalize(), roundi(f.moisture * 100.0), roundi(f.nutrients * 100.0)])
	if hq != null:
		var storage := hq.get_storage()
		lines.append("HQ storage: %d / %d HU" % [storage.get_total(), storage.capacity])
	lines.append("Status: " + f.status_text())
	_title.text = "Field " + String(f.id)
	_body.text = "\n".join(lines)


func _on_crop_selected(index: int) -> void:
	if _updating or _field == null:
		return
	_farming.request_crop_change(_field, _crop_ids[index])
	refresh()


func _on_active_toggled(pressed: bool) -> void:
	if _field != null:
		_farming.set_field_enabled(_field, pressed)
		refresh()
