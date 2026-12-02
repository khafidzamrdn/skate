class_name FollowCamera
extends Camera3D

## Smooth third-person orbit camera. Follows the board heading while grounded,
## freezes its heading while airborne, and lets the player orbit and zoom.
## Runs in `_process` and samples the board's interpolated transform so the view
## stays smooth on 60 Hz physics.

@export var follow_distance := 4.6
@export var min_distance := 2.2
@export var max_distance := 9.0
@export var zoom_step := 0.6
@export var default_pitch_degrees := 26.0
@export var min_pitch_degrees := -8.0
@export var max_pitch_degrees := 70.0
@export var look_ahead := 1.8
@export var look_height := 0.75
@export var min_camera_height := 0.35
@export var position_smooth := 5.0
@export var rotation_smooth := 8.0
@export var heading_smooth := 4.0
@export var mouse_orbit_sensitivity := 0.007
@export var touch_orbit_sensitivity := 0.01
@export var double_tap_msec := 280
@export var touch_drag_threshold := 14.0
@export var auto_recenter := true
@export var auto_recenter_delay := 1.2
@export var auto_recenter_smooth := 2.2
@export var auto_recenter_min_speed := 0.7
@export var auto_recenter_pitch := true

var _target: Node3D
var _distance := 0.0
var _pitch := 0.0
var _orbit_yaw := 0.0
var _heading := 0.0
var _has_heading := false
var _recenter_wait := 0.0

var _mouse_orbit := false
var _touches: Dictionary = {}
var _touch_start_pos := Vector2.ZERO
var _touch_started_msec := 0
var _touch_dragging := false
var _pinch_start_distance := 0.0
var _pinch_start_zoom := 0.0
var _last_tap_msec := -100000
var _last_tap_pos := Vector2.ZERO


func _ready() -> void:
	_distance = clampf(follow_distance, min_distance, max_distance)
	_pitch = _default_pitch()


func _physics_process(delta: float) -> void:
	# Semi-dynamic camera: while the board is moving, ease the manual orbit back
	# to the default behind-the-board view after a short grace period. While the
	# board is idle the player can keep looking around freely.
	if not auto_recenter or _is_user_orbiting() or not _can_auto_recenter():
		_recenter_wait = 0.0
		return

	_recenter_wait += delta
	if _recenter_wait < auto_recenter_delay:
		return

	var t := 1.0 - exp(-auto_recenter_smooth * delta)
	_orbit_yaw = lerp_angle(_orbit_yaw, 0.0, t)
	if auto_recenter_pitch:
		_pitch = lerpf(_pitch, _default_pitch(), t)

	if absf(_orbit_yaw) < 0.001:
		_orbit_yaw = 0.0
	if auto_recenter_pitch and absf(_pitch - _default_pitch()) < 0.001:
		_pitch = _default_pitch()


func set_target(target: Node3D) -> void:
	_target = target
	if not is_instance_valid(_target):
		return
	_heading = _heading_from_transform(_target.get_global_transform_interpolated())
	_has_heading = true
	reset_view()


func _process(delta: float) -> void:
	if not is_instance_valid(_target):
		return

	var target_transform := _target.get_global_transform_interpolated()
	_update_heading(target_transform, delta)
	var desired := _desired_transform(target_transform)
	var pos_t := 1.0 - exp(-position_smooth * delta)
	var rot_t := 1.0 - exp(-rotation_smooth * delta)
	var next_basis := global_transform.basis.slerp(desired.basis, rot_t)
	var next_origin := global_position.lerp(desired.origin, pos_t)
	global_transform = Transform3D(next_basis.orthonormalized(), next_origin)


## Places the camera at the current orbit position without smoothing. Used after
## the board is reset so the camera does not fly across the arena.
func snap_to_target() -> void:
	if not is_instance_valid(_target):
		return
	var target_transform := _target.get_global_transform_interpolated()
	if _target_is_grounded():
		_heading = _heading_from_transform(target_transform)
		_has_heading = true
	global_transform = _desired_transform(target_transform)


## Positive values zoom out, negative values zoom in.
func zoom_by(amount: float) -> void:
	_distance = clampf(_distance + amount, min_distance, max_distance)


func set_zoom_distance(value: float) -> void:
	_distance = clampf(value, min_distance, max_distance)


func get_zoom_distance() -> float:
	return _distance


## Positive yaw rotates the camera counter-clockwise around the target.
func orbit_by(yaw_delta: float, pitch_delta: float) -> void:
	_recenter_wait = 0.0
	_orbit_yaw = wrapf(_orbit_yaw + yaw_delta, -PI, PI)
	_pitch = _clamped_pitch(_pitch + pitch_delta)


func get_orbit_yaw() -> float:
	return _orbit_yaw


func get_pitch() -> float:
	return _pitch


func reset_view() -> void:
	_orbit_yaw = 0.0
	_pitch = _default_pitch()
	_distance = clampf(follow_distance, min_distance, max_distance)
	_recenter_wait = 0.0
	if is_instance_valid(_target) and _target_is_grounded():
		_heading = _heading_from_transform(_target.get_global_transform_interpolated())
		_has_heading = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)
	elif event is InputEventScreenTouch:
		_handle_screen_touch(event)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		if event.pressed:
			zoom_by(-zoom_step)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if event.pressed:
			zoom_by(zoom_step)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		_mouse_orbit = event.pressed
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.double_click:
			reset_view()


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if not _mouse_orbit:
		return
	orbit_by(
		-event.relative.x * mouse_orbit_sensitivity, -event.relative.y * mouse_orbit_sensitivity
	)


func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_touch_start_pos = event.position
			_touch_started_msec = Time.get_ticks_msec()
			_touch_dragging = false
		elif _touches.size() == 2:
			_pinch_start_distance = _two_touch_distance()
			_pinch_start_zoom = _distance
			_touch_dragging = false
		return

	_touches.erase(event.index)
	if _touches.is_empty():
		var tap_duration := Time.get_ticks_msec() - _touch_started_msec
		if not _touch_dragging and tap_duration <= double_tap_msec:
			_register_tap(event.position)
		_touch_dragging = false
	elif _touches.size() == 1:
		_touch_start_pos = _first_touch_position()
		_touch_started_msec = Time.get_ticks_msec()
		_touch_dragging = false
	elif _touches.size() == 2:
		_pinch_start_distance = _two_touch_distance()
		_pinch_start_zoom = _distance


func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	_touches[event.index] = event.position
	if _touches.size() == 1:
		if not _touch_dragging:
			if event.position.distance_to(_touch_start_pos) <= touch_drag_threshold:
				return
			_touch_dragging = true
		orbit_by(
			-event.relative.x * touch_orbit_sensitivity, -event.relative.y * touch_orbit_sensitivity
		)
	elif _touches.size() >= 2:
		var current_distance := _two_touch_distance()
		if _pinch_start_distance > 0.001 and current_distance > 0.001:
			var ratio := _pinch_start_distance / current_distance
			set_zoom_distance(_pinch_start_zoom * ratio)


func _register_tap(position: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var is_double_tap := (
		now - _last_tap_msec <= double_tap_msec and position.distance_to(_last_tap_pos) <= 80.0
	)
	if is_double_tap:
		reset_view()
		_last_tap_msec = -100000
	else:
		_last_tap_msec = now
		_last_tap_pos = position


func _update_heading(target_transform: Transform3D, delta: float) -> void:
	# Freeze camera heading in the air so a tumble does not spin the view.
	if not _target_is_grounded():
		return
	var target_heading := _heading_from_transform(target_transform)
	if not _has_heading:
		_heading = target_heading
		_has_heading = true
		return
	var t := 1.0 - exp(-heading_smooth * delta)
	_heading = lerp_angle(_heading, target_heading, t)


func _target_is_grounded() -> bool:
	if is_instance_valid(_target) and _target.has_method("is_grounded"):
		return bool(_target.call("is_grounded"))
	return true


func _is_user_orbiting() -> bool:
	return _mouse_orbit or _touch_dragging


func _can_auto_recenter() -> bool:
	if not is_instance_valid(_target) or not _target_is_grounded():
		return false
	var body := _target as RigidBody3D
	if body == null:
		return false
	var velocity := body.linear_velocity
	return Vector2(velocity.x, velocity.z).length() >= auto_recenter_min_speed


func _default_pitch() -> float:
	return _clamped_pitch(deg_to_rad(default_pitch_degrees))


func _heading_from_transform(target_transform: Transform3D) -> float:
	var back := target_transform.basis.z
	back.y = 0.0
	if back.length_squared() < 0.0001:
		return _heading
	return atan2(back.x, back.z)


func _desired_transform(target_transform: Transform3D) -> Transform3D:
	var target_pos := target_transform.origin
	var orbit_angle := _heading + _orbit_yaw
	var behind := Vector3(sin(orbit_angle), 0.0, cos(orbit_angle))
	var flat_distance := cos(_pitch) * _distance
	var height := sin(_pitch) * _distance
	var desired_pos := target_pos + behind * flat_distance + Vector3.UP * height
	desired_pos.y = maxf(desired_pos.y, min_camera_height)

	var board_forward := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var look_target := target_pos + board_forward * look_ahead + Vector3.UP * look_height
	return Transform3D(Basis.IDENTITY, desired_pos).looking_at(look_target, Vector3.UP)


func _clamped_pitch(value: float) -> float:
	return clampf(value, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))


func _first_touch_position() -> Vector2:
	var points: Array = _touches.values()
	if points.is_empty():
		return Vector2.ZERO
	return points[0] as Vector2


func _two_touch_distance() -> float:
	var points: Array = _touches.values()
	if points.size() < 2:
		return 0.0
	return (points[0] as Vector2).distance_to(points[1] as Vector2)
