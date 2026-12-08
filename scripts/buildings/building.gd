class_name Building
extends Node2D

var data: BuildingData
var origin_cell: Vector2i = Vector2i.ZERO
var instance_id: StringName = &""


func setup(p_data: BuildingData, p_origin: Vector2i, p_instance_id: StringName) -> void:
	data = p_data
	origin_cell = p_origin
	instance_id = p_instance_id
	queue_redraw()


func get_pixel_size() -> Vector2:
	return Vector2(data.footprint * WorldGrid.CELL_SIZE)


func get_center() -> Vector2:
	return position + get_pixel_size() * 0.5


func _draw() -> void:
	if data == null:
		return
	var rect := Rect2(Vector2.ZERO, get_pixel_size())
	draw_rect(rect, data.color)
	draw_rect(rect, Color.BLACK, false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(4, 16), data.display_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
