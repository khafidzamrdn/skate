class_name Skateboard
extends RigidBody3D

## Phase 3: simple arcade-realistic skateboard physics.
## Uses RigidBody3D for gravity/collision while applying controlled forces for
## push, brake, steering, and ground friction. Four wheel rays detect contact.

signal debug_updated(data: Dictionary)
signal board_reset

const WHEEL_RADIUS := 0.035
const DEBUG_EMIT_INTERVAL := 0.1
const MIN_GROUNDED_WHEELS := 2

@export var push_force := 34.0
@export var brake_force := 42.0
@export var max_speed := 8.5
@export var steer_torque := 3.2
@export var steer_speed_factor := 0.7
@export var max_yaw_rate := 1.5
@export var ground_friction := 1.8
@export var rolling_friction := 0.35
@export var reverse_max_speed := 2.5
@export var air_angular_damp := 0.2

var input_push := 0.0
var input_brake := 0.0
var input_steer := 0.0

var _grounded := false
var _grounded_wheels := 0
var _ground_normal := Vector3.UP
var _wheel_spin := 0.0
var _current_speed := 0.0
var _debug_accum := 0.0
var _spawn_transform := Transform3D.IDENTITY

@onready var wheels: Array[Node3D] = [
	$Wheels/WheelFrontLeft as Node3D,
	$Wheels/WheelFrontRight as Node3D,
	$Wheels/WheelBackLeft as Node3D,
	$Wheels/WheelBackRight as Node3D,
]
@onready var ground_rays: Array[RayCast3D] = [
	$GroundRays/FrontLeft as RayCast3D,
	$GroundRays/FrontRight as RayCast3D,
	$GroundRays/BackLeft as RayCast3D,
	$GroundRays/BackRight as RayCast3D,
]
@onready var skater_mount: Marker3D = $SkaterMount


func _ready() -> void:
	axis_lock_angular_z = true
	angular_damp = 5.0
	_spawn_transform = global_transform


func get_wheels() -> Array[Node3D]:
	return wheels


func get_ground_rays() -> Array[RayCast3D]:
	return ground_rays


func get_grounded_wheels() -> int:
	return _grounded_wheels


func is_grounded() -> bool:
	return _grounded


func get_ground_normal() -> Vector3:
	return _ground_normal


## Teleports the board back to its spawn point and clears all movement.
func reset_board() -> void:
	global_transform = _spawn_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	_current_speed = 0.0
	_grounded = false
	_grounded_wheels = 0
	_ground_normal = Vector3.UP
	_debug_accum = 0.0
	set_wheel_spin(0.0)
	reset_physics_interpolation()
	board_reset.emit()


func set_wheel_spin(angle_radians: float) -> void:
	_wheel_spin = angle_radians
	for wheel in wheels:
		wheel.rotation.x = _wheel_spin


func add_wheel_spin(angle_radians: float) -> void:
	set_wheel_spin(_wheel_spin + angle_radians)


func get_debug_data() -> Dictionary:
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() > 0.0001:
		forward = forward.normalized()
	var vel := linear_velocity
	var flat_vel := Vector3(vel.x, 0.0, vel.z)
	var dir := Vector3.ZERO
	if flat_vel.length_squared() > 0.01:
		dir = flat_vel.normalized()
	var heading_dot := forward.dot(dir) if dir != Vector3.ZERO else 0.0
	var move_label := "idle"
	if flat_vel.length() > 0.15:
		move_label = "forward" if heading_dot >= 0.0 else "reverse"
	return {
		"speed": flat_vel.length(),
		"speed_kmh": flat_vel.length() * 3.6,
		"direction": move_label,
		"grounded": _grounded,
		"grounded_wheels": _grounded_wheels,
		"rotation_y": wrapf(rad_to_deg(rotation.y), -180.0, 180.0),
		"velocity": flat_vel,
	}


func _physics_process(delta: float) -> void:
	_read_input()
	_update_ground_contact()

	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var right := global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	var flat_vel := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var forward_speed := flat_vel.dot(forward)
	_current_speed = flat_vel.length()

	if _grounded:
		_apply_drive(forward, forward_speed)
		_apply_brake(forward, flat_vel)
		_apply_steering(forward_speed)
		_apply_ground_friction(delta, forward, right, forward_speed)
		angular_damp = 5.0
	else:
		angular_damp = air_angular_damp

	_limit_speed()
	_limit_yaw()
	_update_wheels(delta, forward_speed)
	_stabilize_upright()

	_debug_accum += delta
	if _debug_accum >= DEBUG_EMIT_INTERVAL:
		_debug_accum = 0.0
		debug_updated.emit(get_debug_data())


func _read_input() -> void:
	# Input abstraction: gameplay reads actions, touch buttons write the same actions.
	input_push = Input.get_action_strength("push")
	input_brake = Input.get_action_strength("brake")
	input_steer = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")


func _update_ground_contact() -> void:
	# One ray per wheel keeps contact detection stable on ramps and arena edges.
	var hits := 0
	var normal_sum := Vector3.ZERO
	for ray in ground_rays:
		ray.force_raycast_update()
		if ray.is_colliding():
			hits += 1
			normal_sum += ray.get_collision_normal()
	_grounded_wheels = hits
	_grounded = hits >= MIN_GROUNDED_WHEELS
	if hits > 0 and normal_sum.length_squared() > 0.0001:
		_ground_normal = normal_sum.normalized()
	else:
		_ground_normal = Vector3.UP


func _apply_drive(forward: Vector3, forward_speed: float) -> void:
	if input_push <= 0.0:
		return
	if forward_speed < max_speed:
		var speed_ratio: float = clampf(forward_speed / max_speed, 0.0, 1.0)
		var available := 1.0 - speed_ratio
		apply_central_force(forward * push_force * input_push * available)


func _apply_brake(forward: Vector3, flat_vel: Vector3) -> void:
	if input_brake <= 0.0:
		return
	var speed := flat_vel.length()
	var reverse_speed := flat_vel.dot(-forward)
	if speed < 0.25 or reverse_speed > 0.25:
		# Hold the brake while stopped to roll backwards, capped at a safe speed.
		if reverse_speed < reverse_max_speed:
			var ratio: float = clampf(reverse_speed / reverse_max_speed, 0.0, 1.0)
			apply_central_force(-forward * push_force * 0.45 * input_brake * (1.0 - ratio))
		return

	var brake_dir := -flat_vel.normalized()
	apply_central_force(brake_dir * brake_force * input_brake)


func _apply_steering(forward_speed: float) -> void:
	if absf(input_steer) < 0.01:
		return
	var speed_factor: float = clampf(absf(forward_speed) / max_speed, 0.0, 1.0)
	var turn_strength := steer_torque * (0.15 + speed_factor * steer_speed_factor)
	# Steer direction follows travel direction so reversing doesn't feel inverted.
	var direction_sign := 1.0 if forward_speed >= -0.2 else -1.0
	apply_torque(Vector3.UP * input_steer * turn_strength * direction_sign)


func _apply_ground_friction(
	delta: float, forward: Vector3, right: Vector3, forward_speed: float
) -> void:
	var vel := linear_velocity
	var lateral_speed := vel.dot(right)
	var lateral_damp: float = clampf(6.0 * delta, 0.0, 1.0)
	vel -= right * lateral_speed * lateral_damp

	# Rolling resistance / natural slowdown when no push or brake input.
	if input_push <= 0.0 and input_brake <= 0.0:
		var drag := rolling_friction
		if absf(forward_speed) < 0.35:
			drag = ground_friction
		var new_forward_speed := move_toward(forward_speed, 0.0, drag * delta)
		var delta_speed := new_forward_speed - forward_speed
		vel += forward * delta_speed

	vel.y = linear_velocity.y
	linear_velocity = vel


func _limit_speed() -> void:
	var flat_vel := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	if flat_vel.length() <= max_speed:
		return
	var clamped := flat_vel.normalized() * max_speed
	linear_velocity.x = clamped.x
	linear_velocity.z = clamped.z


func _limit_yaw() -> void:
	angular_velocity.y = clampf(angular_velocity.y, -max_yaw_rate, max_yaw_rate)


func _update_wheels(delta: float, forward_speed: float) -> void:
	# Visual wheel spin based on board travel along its forward axis.
	var spin_delta := (forward_speed / WHEEL_RADIUS) * delta
	add_wheel_spin(spin_delta)


func _stabilize_upright() -> void:
	# Keep the board from tipping over while still allowing slopes and gravity.
	var up := global_transform.basis.y
	var correction_axis := up.cross(Vector3.UP)
	var tilt := correction_axis.length()
	if tilt < 0.0001:
		return
	var strength := 10.0 if _grounded else 2.0
	var desired := correction_axis.normalized() * tilt * strength
	desired -= angular_velocity * 0.35
	apply_torque(desired)
