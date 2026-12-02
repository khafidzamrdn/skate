class_name SkateCameraRig
extends Node3D

## Modular third-person skateboard camera built on Phantom Camera v0.12.
##
## Phantom Camera owns the base follow, collision, look-at and noise pipeline.
## This rig adds the skateboard-specific feel: travel-direction heading,
## speed-based distance, momentum look-ahead, semi-dynamic orbit, smooth jump
## follow, landing recovery and a light hard-landing shake.
##
## All tuning values are exported so the whole camera can be adjusted from the
## Inspector without touching the skateboard or character scenes.

signal landing_impact(impact_speed: float, strength: float)

const Noise3D := preload("res://addons/phantom_camera/scripts/resources/phantom_camera_noise_3d.gd")

@export_group("Follow")
## Default distance from the board when the player has not zoomed.
@export var follow_distance := 4.2
@export var min_distance := 1.8
@export var max_distance := 8.0
## How far one wheel/pinch zoom step moves the camera.
@export var zoom_step := 0.6
## Vertical offset above the board that the camera orbits around.
@export var follow_height := 0.45
## Damping time in seconds. Lower is snappier, higher is heavier.
@export var horizontal_damping := 0.10
@export var vertical_damping := 0.17
## How quickly the camera heading follows the direction of travel.
@export var heading_smooth := 4.0
## Minimum speed before velocity direction replaces the board heading.
@export var heading_velocity_min_speed := 1.0

@export_group("Look Ahead")
## Seconds of velocity used to lead the follow position.
@export var follow_lookahead_time := 0.12
## Seconds of velocity used to lead the look-at point.
@export var look_at_lookahead_time := 0.10
## Damping time for the camera aim. Lower is snappier.
@export var look_at_damping := 0.12
## Vertical point above the board that the camera keeps centred.
@export var look_height := 0.30

@export_group("Speed Distance")
## Extra metres of distance added at the top speed.
@export var speed_distance_gain := 1.1
## Speed used to normalise the distance curve (metres per second).
@export var speed_distance_max := 8.5
## How quickly the speed distance eases in and out.
@export var speed_distance_smooth := 3.0

@export_group("Orbit")
@export var default_pitch_degrees := 22.0
@export var min_pitch_degrees := -6.0
@export var max_pitch_degrees := 68.0
@export var mouse_orbit_sensitivity := 0.007
@export var touch_orbit_sensitivity := 0.01
@export var double_tap_msec := 280
@export var touch_drag_threshold := 14.0
@export var auto_recenter := true
@export var auto_recenter_delay := 1.2
@export var auto_recenter_smooth := 2.2
@export var auto_recenter_min_speed := 0.7
@export var auto_recenter_pitch := true

@export_group("Landing")
## Downward speed that starts a hard-landing shake.
@export var hard_landing_speed := 4.5
## Downward speed that produces the maximum shake strength.
@export var max_landing_speed := 10.0
@export var shake_strength := 0.8
@export var shake_decay := 1.8
@export var shake_amplitude := 0.7
@export var shake_frequency := 18.0
## Extra distance pulled back on a hard landing, then eased out.
@export var landing_recovery_strength := 0.35
@export var landing_recovery_smooth := 5.0

var _target: Node3D
var _distance := 0.0
var _effective_distance := 0.0
var _speed_distance := 0.0
var _landing_recovery := 0.0
var _pitch := 0.0
var _orbit_yaw := 0.0
var _heading := 0.0
var _has_heading := false
var _recenter_wait := 0.0
var _shake_trauma := 0.0
var _was_grounded := true
var _last_air_vertical_speed := 0.0
var _pcam_ready := false
var _needs_snap := false

var _mouse_orbit := false
var _touches: Dictionary = {}
var _touch_start_pos := Vector2.ZERO
var _touch_started_msec := 0
var _touch_dragging := false
var _pinch_start_distance := 0.0
var _pinch_start_zoom := 0.0
var _last_tap_msec := -100000
var _last_tap_pos := Vector2.ZERO

@onready var _camera: Camera3D = $Camera3D
@onready var _pcam: PhantomCamera3D = $PhantomCamera3D


func _ready() -> void:
	_distance = clampf(follow_distance, min_distance, max_distance)
	_effective_distance = _distance
	_pitch = _default_pitch()
	_configure_phantom()
	# Phantom creates its third-person ShapeCast3D after its own ready step.
	# Wait one process frame before driving the orbit so the cast exists.
	await get_tree().process_frame
	_pcam_ready = true
	_apply_orbit()
	# A map spawn can be far from the scene origin. Snap once Phantom's
	# third-person cast exists so the view does not fly in from the origin.
	_needs_snap = true


## Assigns the node the camera should follow. Called by the main scene after
## both the rig and the skateboard have entered the tree.
func set_target(target: Node3D) -> void:
	_target = target
	if not is_instance_valid(_target):
		return
	_pcam.follow_target = _target
	_pcam.look_at_target = _target
	_heading = _heading_from_target()
	_has_heading = true
	_was_grounded = _target_is_grounded()
	_last_air_vertical_speed = 0.0
	reset_view()
	_needs_snap = true


func _process(delta: float) -> void:
	if not is_instance_valid(_target):
		return

	if _needs_snap and _snap_follow_state():
		_needs_snap = false

	_update_speed_distance(delta)
	_update_landing(delta)
	_update_heading(delta)
	_update_recenter(delta)
	_update_shake(delta)

	if _pcam_ready:
		_apply_orbit()


## Places the camera at the target without smoothing. Used after a board reset
## so the view does not fly across the arena.
func snap_to_target() -> void:
	if not is_instance_valid(_target):
		return
	_heading = _heading_from_target()
	_has_heading = true
	_was_grounded = _target_is_grounded()
	_last_air_vertical_speed = 0.0
	_speed_distance = 0.0
	_landing_recovery = 0.0
	_effective_distance = _distance
	_pcam.set_spring_length(_effective_distance)
	_needs_snap = not _snap_follow_state()


## Places Phantom's third-person cast (and therefore the camera) directly at the
## target. `teleport_position()` in this addon version relies on an internal
## value that is only filled after a follow update, so drive the cast instead.
func _snap_follow_state() -> bool:
	if not _pcam_ready or not is_instance_valid(_target):
		return false
	if not bool(_pcam.get("_has_third_person_raycaster")):
		return false
	_apply_orbit()
	var follow_position := _target.global_position + Vector3(0.0, follow_height, 0.0)
	_pcam.set("_follow_velocity_ref", Vector3.ZERO)
	_pcam.call("_reset_follow_lookahead")
	_pcam.call("_reset_look_at_lookahead")
	_pcam.call("_set_third_person_camera", follow_position)
	_camera.global_transform = _pcam.get_transform_output()
	_camera.reset_physics_interpolation()
	return true


## Positive values zoom out, negative values zoom in.
func zoom_by(amount: float) -> void:
	_distance = clampf(_distance + amount, min_distance, max_distance)


func set_zoom_distance(value: float) -> void:
	_distance = clampf(value, min_distance, max_distance)


## The PhantomCamera3D node. It is reparented by the addon at runtime, so use
## this accessor instead of a scene-tree path.
func get_phantom_camera() -> PhantomCamera3D:
	return _pcam


## The real Camera3D driven by Phantom Camera.
func get_camera() -> Camera3D:
	return _camera


## True once Phantom's third-person ShapeCast3D is ready to be driven.
func is_phantom_ready() -> bool:
	return _pcam_ready and bool(_pcam.get("_has_third_person_raycaster"))


## The player-selected zoom distance, without the speed-based extension.
func get_zoom_distance() -> float:
	return _distance


## The actual spring length currently used by Phantom Camera.
func get_effective_distance() -> float:
	return _effective_distance


func get_speed_distance() -> float:
	return _speed_distance


func get_landing_recovery() -> float:
	return _landing_recovery


func get_shake_trauma() -> float:
	return _shake_trauma


func get_heading() -> float:
	return _heading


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
		_heading = _heading_from_target()
		_has_heading = true


func _configure_phantom() -> void:
	_pcam.follow_mode = PhantomCamera3D.FollowMode.THIRD_PERSON
	_pcam.follow_offset = Vector3(0.0, follow_height, 0.0)
	_pcam.follow_damping = true
	_pcam.follow_damping_value = Vector3(horizontal_damping, vertical_damping, horizontal_damping)
	_pcam.follow_lookahead = true
	_pcam.follow_lookahead_time = Vector3(
		follow_lookahead_time, follow_lookahead_time * 0.5, follow_lookahead_time
	)
	_pcam.follow_lookahead_acceleration = 0.18
	_pcam.follow_lookahead_deceleration = 0.22
	_pcam.follow_lookahead_max = true
	_pcam.follow_lookahead_max_value = Vector3(9.0, 4.0, 9.0)

	_pcam.look_at_mode = PhantomCamera3D.LookAtMode.SIMPLE
	_pcam.look_at_offset = Vector3(0.0, look_height, 0.0)
	_pcam.look_at_damping = true
	_pcam.look_at_damping_value = look_at_damping
	_pcam.look_at_lookahead = true
	_pcam.look_at_lookahead_time = look_at_lookahead_time
	_pcam.look_at_lookahead_acceleration = 0.15
	_pcam.look_at_lookahead_deceleration = 0.20
	_pcam.look_at_lookahead_max = true
	_pcam.look_at_lookahead_max_value = 9.0

	_pcam.spring_length = _distance
	_pcam.collision_mask = 1
	_pcam.margin = 0.02

	var shake := Noise3D.new()
	shake.amplitude = shake_amplitude
	shake.frequency = shake_frequency
	shake.rotational_noise = true
	shake.positional_noise = true
	shake.positional_multiplier_x = 0.12
	shake.positional_multiplier_y = 0.18
	shake.positional_multiplier_z = 0.12
	_pcam.noise = shake
	shake.set_trauma(0.0)


func _update_speed_distance(delta: float) -> void:
	var speed := _flat_speed()
	var speed_factor := clampf(speed / maxf(0.01, speed_distance_max), 0.0, 1.0)
	var target_extra := speed_distance_gain * smoothstep(0.0, 1.0, speed_factor)
	var t := 1.0 - exp(-speed_distance_smooth * delta)
	_speed_distance = lerpf(_speed_distance, target_extra, t)
	_effective_distance = clampf(
		_distance + _speed_distance + _landing_recovery, min_distance, max_distance
	)
	_pcam.set_spring_length(_effective_distance)


func _update_landing(delta: float) -> void:
	var grounded := _target_is_grounded()
	var vertical_speed := _target_velocity().y

	if not grounded:
		_last_air_vertical_speed = minf(_last_air_vertical_speed, vertical_speed)
	elif not _was_grounded:
		var impact := maxf(0.0, -_last_air_vertical_speed)
		if impact >= hard_landing_speed:
			var span := maxf(0.1, max_landing_speed - hard_landing_speed)
			var strength := clampf((impact - hard_landing_speed) / span, 0.0, 1.0)
			_shake_trauma = maxf(_shake_trauma, shake_strength * strength)
			_landing_recovery = maxf(_landing_recovery, landing_recovery_strength * strength)
			landing_impact.emit(impact, strength)
		_last_air_vertical_speed = 0.0

	_was_grounded = grounded
	# Keep the recovery term alive even while still grounded after the impact.
	_landing_recovery = lerpf(_landing_recovery, 0.0, 1.0 - exp(-landing_recovery_smooth * delta))
	if _landing_recovery < 0.0001:
		_landing_recovery = 0.0


func _update_heading(delta: float) -> void:
	if not _target_is_grounded():
		return

	var target_heading := _travel_heading()
	if not _has_heading:
		_heading = target_heading
		_has_heading = true
		return

	var t := 1.0 - exp(-heading_smooth * delta)
	_heading = lerp_angle(_heading, target_heading, t)


func _update_recenter(delta: float) -> void:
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


func _update_shake(delta: float) -> void:
	_shake_trauma = maxf(0.0, _shake_trauma - shake_decay * delta)
	if is_instance_valid(_pcam.noise):
		_pcam.noise.set_trauma(_shake_trauma)


func _apply_orbit() -> void:
	if not _pcam_ready:
		return
	if not bool(_pcam.get("_has_third_person_raycaster")):
		return
	var pitch_degrees := -rad_to_deg(_pitch)
	var yaw_degrees := rad_to_deg(_heading + _orbit_yaw)
	_pcam.set_third_person_rotation_degrees(Vector3(pitch_degrees, yaw_degrees, 0.0))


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


func _travel_heading() -> float:
	var velocity := _target_velocity()
	var flat_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var speed := flat_velocity.length()
	if speed >= heading_velocity_min_speed:
		var forward := -_target.global_transform.basis.z
		if _target is CharacterBody3D:
			forward = -forward
		forward.y = 0.0
		if flat_velocity.dot(forward) > 0.15 * speed:
			var direction := flat_velocity / speed
			return atan2(-direction.x, -direction.z)
	return _heading_from_target()


func _heading_from_target() -> float:
	# The ported skater travels along +basis.z, while the old board travelled
	# along -basis.z. Convert both to the "behind the rider" heading.
	var back := _target.get_global_transform_interpolated().basis.z
	if _target is CharacterBody3D:
		back = -back
	back.y = 0.0
	if back.length_squared() < 0.0001:
		return _heading
	return atan2(back.x, back.z)


func _target_is_grounded() -> bool:
	if is_instance_valid(_target) and _target.has_method("is_grounded"):
		return bool(_target.call("is_grounded"))
	return true


func _is_user_orbiting() -> bool:
	return _mouse_orbit or _touch_dragging


func _can_auto_recenter() -> bool:
	if not is_instance_valid(_target) or not _target_is_grounded():
		return false
	return _flat_speed() >= auto_recenter_min_speed


func _flat_speed() -> float:
	var velocity := _target_velocity()
	return Vector2(velocity.x, velocity.z).length()


## Works with the old RigidBody3D board, the ported CharacterBody3D skater, or
## any target that exposes `get_linear_velocity()`.
func _target_velocity() -> Vector3:
	if not is_instance_valid(_target):
		return Vector3.ZERO
	if _target is CharacterBody3D:
		return (_target as CharacterBody3D).velocity
	if _target is RigidBody3D:
		return (_target as RigidBody3D).linear_velocity
	if _target.has_method("get_linear_velocity"):
		return _target.call("get_linear_velocity") as Vector3
	return Vector3.ZERO


func _default_pitch() -> float:
	return _clamped_pitch(deg_to_rad(default_pitch_degrees))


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
