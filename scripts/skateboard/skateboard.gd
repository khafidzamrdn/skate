class_name Skateboard
extends RigidBody3D

## Phase 4: simple arcade-realistic skateboard physics.
## Uses RigidBody3D for gravity/collision while applying controlled forces for
## push, brake, steering, and ground friction. Four wheel rays detect contact.

signal debug_updated(data: Dictionary)
signal board_reset

const WHEEL_RADIUS := 0.035
const DEBUG_EMIT_INTERVAL := 0.1
const MIN_GROUNDED_WHEELS := 2
const UPRIGHT_STRENGTH := 10.0
const UPRIGHT_DAMPING := 0.35

@export var push_force := 34.0
@export var brake_force := 42.0
@export var max_speed := 8.5
@export var steer_torque := 3.2
@export var steer_speed_factor := 0.7
@export var max_yaw_rate := 1.5
@export var ground_friction := 1.8
@export var rolling_friction := 0.35
@export var reverse_max_speed := 2.5
@export var air_angular_damp := 0.08
@export var landing_spin_absorb := 0.45
## Upward impulse for a grounded ollie. Mass is 4 kg, so 15 N·s ≈ 3.7 m/s.
@export var ollie_impulse := 15.0
## Angular impulse used for one airborne kickflip around the deck's long axis.
@export var flip_torque_impulse := 0.22

var input_push := 0.0
var input_brake := 0.0
var input_steer := 0.0

var _grounded := false
var _was_grounded := false
var _grounded_wheels := 0
var _ground_normal := Vector3.UP
var _wheel_spin := 0.0
var _current_speed := 0.0
var _debug_accum := 0.0
var _spawn_transform := Transform3D.IDENTITY
var _trick_pressed := false
var _trick_held := false
var _flip_available := true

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
	# Roll must stay free so the board can tumble naturally while airborne.
	axis_lock_angular_z = false
	angular_damp = 5.0
	# Maps expose a spawn marker in the "board_spawn" group. Falling back to the
	# transform placed in the scene keeps standalone test scenes working.
	var spawn := get_tree().get_first_node_in_group("board_spawn") as Node3D
	if spawn != null:
		global_transform = spawn.global_transform
		reset_physics_interpolation()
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
	_was_grounded = false
	_grounded_wheels = 0
	_ground_normal = Vector3.UP
	_debug_accum = 0.0
	_trick_pressed = false
	_trick_held = false
	_flip_available = true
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
	if _grounded:
		_flip_available = true
	_apply_trick()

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

	var was_grounded := _was_grounded

	if _grounded:
		_apply_drive(forward, forward_speed)
		_apply_brake(forward, flat_vel)
		_apply_steering(forward_speed)
		_apply_ground_friction(delta, forward, right, forward_speed)
		if not was_grounded:
			_absorb_landing_spin()
		_stabilize_upright()
		_limit_speed()
		_limit_yaw()
		angular_damp = 5.0
	else:
		# Airborne: keep momentum, let the board roll and tumble freely.
		angular_damp = air_angular_damp

	_update_wheels(delta, forward_speed)
	_was_grounded = _grounded

	_debug_accum += delta
	if _debug_accum >= DEBUG_EMIT_INTERVAL:
		_debug_accum = 0.0
		debug_updated.emit(get_debug_data())


func _read_input() -> void:
	# Input abstraction: gameplay reads actions, touch buttons write the same actions.
	input_push = Input.get_action_strength("push")
	input_brake = Input.get_action_strength("brake")
	input_steer = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	var trick_down := Input.is_action_pressed("trick")
	if trick_down and not _trick_held:
		_trick_pressed = true
	_trick_held = trick_down


## Minimal trick system: Space/HUD button pops an ollie while grounded and
## starts a single kickflip while airborne. Grinds and scoring come later.
func _apply_trick() -> void:
	if not _trick_pressed:
		return
	_trick_pressed = false

	if _grounded:
		var jump_normal := _ground_normal
		if jump_normal.length_squared() < 0.0001:
			jump_normal = Vector3.UP
		jump_normal = jump_normal.normalized()
		sleeping = false
		apply_central_impulse(jump_normal * ollie_impulse)
		# Let the airborne branch take over this same frame so ground friction
		# and steering do not cancel the pop.
		_grounded = false
		_grounded_wheels = 0
		_was_grounded = false
	elif _flip_available:
		_flip_available = false
		var long_axis := global_transform.basis.z.normalized()
		apply_torque_impulse(long_axis * flip_torque_impulse)


func _update_ground_contact() -> void:
	# One ray per wheel keeps contact detection stable on ramps and arena edges.
	# A ray only counts as a wheel contact while it points into the ground; once
	# the board tips onto its side the rays no longer report it as grounded.
	var hits := 0
	var normal_sum := Vector3.ZERO
	for ray in ground_rays:
		ray.force_raycast_update()
		if not ray.is_colliding():
			continue
		var normal := ray.get_collision_normal()
		var ray_dir := -ray.global_transform.basis.y.normalized()
		if ray_dir.dot(normal) > -0.45:
			continue
		hits += 1
		normal_sum += normal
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


func _absorb_landing_spin() -> void:
	# Landing kills most of the tumble but keeps enough to feel physical.
	angular_velocity *= 1.0 - clampf(landing_spin_absorb, 0.0, 1.0)


func _stabilize_upright() -> void:
	# Grounded stabilizer that corrects roll and pitch without changing heading.
	# The target basis keeps the current travel direction and aligns its up axis
	# with the ground normal, so slopes stay rideable and no yaw torque is added.
	if not _grounded:
		return

	var up_target := _ground_normal
	if up_target.length_squared() < 0.0001:
		up_target = Vector3.UP
	up_target = up_target.normalized()

	var body_basis := global_transform.basis.orthonormalized()
	var forward := -body_basis.z
	var flat_forward := forward - up_target * forward.dot(up_target)
	if flat_forward.length_squared() < 0.0001:
		return
	flat_forward = flat_forward.normalized()
	var right_target := flat_forward.cross(up_target).normalized()
	var target_basis := Basis(right_target, up_target, -flat_forward)

	var current_q := body_basis.get_rotation_quaternion()
	var target_q := target_basis.get_rotation_quaternion()
	var delta_q := target_q * current_q.inverse()
	if delta_q.w < 0.0:
		delta_q = Quaternion(-delta_q.x, -delta_q.y, -delta_q.z, -delta_q.w)

	var axis := Vector3(delta_q.x, delta_q.y, delta_q.z)
	var sin_half := axis.length()
	if sin_half < 0.0001:
		return
	axis /= sin_half
	var angle := 2.0 * atan2(sin_half, delta_q.w)

	var torque := axis * angle * UPRIGHT_STRENGTH
	torque -= angular_velocity * UPRIGHT_DAMPING
	apply_torque(torque)
