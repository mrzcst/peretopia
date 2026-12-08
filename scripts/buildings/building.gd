class_name Building
extends Node2D

var data: BuildingData
var origin_cell: Vector2i = Vector2i.ZERO
var instance_id: StringName = &""

var input_inventory: Inventory = Inventory.new()
var output_inventory: Inventory = Inventory.new()
var status_color: Color = Color.TRANSPARENT
var progress: float = -1.0              # 0..1 shows a progress bar; negative hides it


func setup(p_data: BuildingData, p_origin: Vector2i, p_instance_id: StringName) -> void:
	data = p_data
	origin_cell = p_origin
	instance_id = p_instance_id
	input_inventory.capacity = data.input_capacity
	output_inventory.capacity = data.output_capacity
	input_inventory.quantity_changed.connect(_on_inventory_changed)
	output_inventory.quantity_changed.connect(_on_inventory_changed)
	queue_redraw()


func accepts(item_id: StringName) -> bool:
	return data.accepted_items.has(item_id)


func set_visual_state(color: Color, new_progress: float) -> void:
	if color != status_color or not is_equal_approx(new_progress, progress):
		status_color = color
		progress = new_progress
		queue_redraw()


func get_pixel_size() -> Vector2:
	return Vector2(data.footprint * WorldGrid.CELL_SIZE)


func get_center() -> Vector2:
	return position + get_pixel_size() * 0.5


func _on_inventory_changed(_item_id: StringName, _quantity: int) -> void:
	queue_redraw()


func _inventory_text(prefix: String, inv: Inventory) -> String:
	var parts := PackedStringArray()
	for item_id in inv.quantities:
		if int(inv.quantities[item_id]) > 0:
			parts.append("%s %d" % [item_id, inv.quantities[item_id]])
	if parts.is_empty():
		return ""
	return "%s: %s" % [prefix, ", ".join(parts)]


func _draw() -> void:
	if data == null:
		return
	var size_px := get_pixel_size()
	var rect := Rect2(Vector2.ZERO, size_px)
	draw_rect(rect, data.color)
	draw_rect(rect, Color.BLACK, false, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(4, 16), data.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	draw_string(font, Vector2(4, 30), _inventory_text("in", input_inventory),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	draw_string(font, Vector2(4, 42), _inventory_text("out", output_inventory),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	if status_color.a > 0.0:
		draw_circle(Vector2(size_px.x - 10, 10), 6.0, status_color)
	if progress >= 0.0:
		var bar := Rect2(4, size_px.y - 9, size_px.x - 8, 5)
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), Color(0.4, 1.0, 0.4))
