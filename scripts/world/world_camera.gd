class_name WorldCamera
extends Camera2D

@export var pan_speed: float = 700.0          # pixels per second at zoom 1
@export var min_zoom: float = 0.4
@export var max_zoom: float = 3.0
@export var zoom_factor: float = 1.1          # each wheel notch multiplies zoom by this
@export var bounds: Rect2 = Rect2(0, 0, 2048, 2048)   # the camera centre stays inside

var _dragging: bool = false


func _process(delta: float) -> void:
	var direction := Input.get_vector("pan_left", "pan_right", "pan_up", "pan_down")
	position += direction * pan_speed * delta / zoom.x
	position = position.clamp(bounds.position, bounds.end)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP and mouse_event.pressed:
			_set_zoom(zoom.x * zoom_factor)
		elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse_event.pressed:
			_set_zoom(zoom.x / zoom_factor)
		elif mouse_event.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mouse_event.pressed
	elif event is InputEventMouseMotion and _dragging:
		var motion := event as InputEventMouseMotion
		position -= motion.relative / zoom.x


func _set_zoom(value: float) -> void:
	var z := clampf(value, min_zoom, max_zoom)
	zoom = Vector2(z, z)
