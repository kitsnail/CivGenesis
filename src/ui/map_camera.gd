class_name MapCamera
extends Camera2D
## Pan: right/middle mouse drag, WASD or arrow keys. Zoom: mouse wheel or trackpad pinch.

const ZOOM_MIN := 0.4
const ZOOM_MAX := 2.5
const KEY_PAN_SPEED := 600.0

var _dragging := false


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1
	position += dir * KEY_PAN_SPEED * delta / zoom.x


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(zoom.x * 1.1)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(zoom.x / 1.1)
	elif event is InputEventMouseMotion and _dragging:
		position -= event.relative / zoom.x
	elif event is InputEventMagnifyGesture:
		_set_zoom(zoom.x * event.factor)
	elif event is InputEventPanGesture:
		position += event.delta * 20.0 / zoom.x


func _set_zoom(z: float) -> void:
	z = clampf(z, ZOOM_MIN, ZOOM_MAX)
	zoom = Vector2(z, z)
