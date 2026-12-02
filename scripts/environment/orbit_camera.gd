class_name OrbitCamera
extends Camera3D

## Lightweight third-person showcase camera. Drag with the mouse or a finger to
## orbit the target, and use the mouse wheel to zoom. This is inspection-only
## camera code, not gameplay.

@export var target_offset := Vector3(0.0, 0.9, 0.0)
@export var distance := 4.0
@export var min_distance := 2.0
@export var max_distance := 7.0
@export var yaw_degrees := 145.0
@export var pitch_degrees := 14.0
@export var min_pitch := -5.0
@export var max_pitch := 65.0
@export var orbit_sensitivity := 0.22
@export var zoom_step := 0.25

var _target: Node3D
var _yaw := 0.0
var _pitch := 0.0


func _ready() -> void:
	_yaw = deg_to_rad(yaw_degrees)
	_pitch = deg_to_rad(pitch_degrees)
	_update_camera()


func set_target(target: Node3D) -> void:
	_target = target
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	var touch_device := DisplayServer.is_touchscreen_available()

	if event is InputEventMouseMotion and not touch_device:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_orbit((event as InputEventMouseMotion).relative)
	elif event is InputEventScreenDrag:
		_orbit((event as InputEventScreenDrag).relative)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed:
			return
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(-zoom_step)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(zoom_step)


func _orbit(relative: Vector2) -> void:
	yaw_degrees -= relative.x * orbit_sensitivity
	pitch_degrees = clampf(pitch_degrees + relative.y * orbit_sensitivity, min_pitch, max_pitch)
	_yaw = deg_to_rad(yaw_degrees)
	_pitch = deg_to_rad(pitch_degrees)
	_update_camera()


func _zoom(amount: float) -> void:
	distance = clampf(distance + amount, min_distance, max_distance)
	_update_camera()


func _get_focus() -> Vector3:
	if is_instance_valid(_target):
		return _target.global_position + target_offset
	return target_offset


func _update_camera() -> void:
	var focus := _get_focus()
	var horizontal := cos(_pitch)
	var offset := Vector3(horizontal * sin(_yaw), sin(_pitch), horizontal * cos(_yaw)) * distance

	global_position = focus + offset
	look_at(focus, Vector3.UP)
