class_name CharacterStateGround
extends CharacterState

## How long the board may lose the ground probe before we call it airborne.
## This is the ground-state coyote window; it keeps seams and ramp edges from
## flickering between Ground and Air on a single missed cast.
const GROUND_LOST_GRACE : float = 0.1

var _ground_miss_timer : float = 0.0
var _previous_push_action : float = 0.0
var _previous_jump_action : float = 0.0

func enter() -> void:
	_ground_miss_timer = 0.0
	input.input_buffer.clear()
	
func exit() -> void:
	pass

func physics_update(_delta : float):
	_ground_movement(_delta, true)
	ctrl.handle_wall_bounce()
	if _handle_jump():
		return
	if _grind_lip_check():
		return
	
func _ground_movement(_delta, store: bool = false) -> void: 	
	ctrl.surface_check(false) 		
	ctrl.set_path()
	_ground_check(_delta)	
	if store:
		ctrl.last_ground_transform = ctrl.global_transform

	var _input := input.get_input()
	var _throttle := clampf(_input.y, -1.0, 1.0)
	var _steer := clampf(_input.x, -1.0, 1.0)
	var _forward : Vector3 = ctrl.xform.basis.z

	# Base forward speed from current velocity.
	var _forward_speed : float = LibHelpers.forward_velocity(ctrl.velocity, ctrl.up_direction).dot(_forward)

	# --- Push mechanic (Street Sk8 style): ---
	# When player presses "Push" button while grounded, give a forward impulse
	# to simulate pushing off. This is a one-time boost to get momentum started.
	var _push_action : float = Input.get_action_strength("Push")
	var _just_pressed_push := (_push_action > 0.5) and not _previous_push_action
	_previous_push_action = _push_action
	
	if _just_pressed_push and ctrl.is_on_floor() and _ground_miss_timer < 0.01:
		# Apply forward impulse to simulate pushing off
		ctrl.velocity += _forward * 5.0
		# Small upward component to lift the board slightly
		ctrl.velocity.y = 1.5
		# Set a timer so we don't register another push immediately
		_ground_miss_timer = 0.2

	if input.get_input_jump() and not _previous_jump_action and ctrl.is_on_floor() and _ground_miss_timer < 0.01:
		# Ollie: transition to Ollie state for height control
		_ground_miss_timer = 0.1
		_previous_jump_action = 1.0
		transitioned.emit(self, "Player_Ollie")

	# Carving: when steering, lose some forward speed to simulate resistance.
	# The stronger the steer input, the more speed is lost.
	var _turn_factor : float = abs(_steer)
	var _speed_loss : float = _turn_factor * 0.05 * _delta  # up to 5% of speed per frame
	var _clamped_speed_loss : float = min(_speed_loss, abs(_forward_speed) * 0.1)  # cap at 10% of current speed
	var _adjusted_forward_speed : float
	if _forward_speed < 0.0:
		_adjusted_forward_speed = _forward_speed + _clamped_speed_loss
	else:
		_adjusted_forward_speed = _forward_speed - _clamped_speed_loss

	if _throttle < -0.05:
		ctrl.global_rotate(ctrl.xform.basis.y, _steer * ctrl.stats.rot_kickturn * _delta)
		_brake_forward(_forward, _adjusted_forward_speed, absf(_throttle), _delta)
	else:
		ctrl.global_rotate(ctrl.xform.basis.y, _steer * ctrl.stats.rot * _delta)
		if _throttle > 0.05:
			_accelerate_forward(_forward, _adjusted_forward_speed, _throttle, _delta)
		else:
			_apply_rolling_friction(_forward, _adjusted_forward_speed, _delta)

	_clamp_forward_speed(_forward)
	ctrl.velocity.y -= GlobalSettings.GRAVITY * _delta
	ctrl.velocity = LibHelpers.kill_orthogonal_velocity(ctrl.xform, ctrl.velocity)
	ctrl.set_previous_values()
	ctrl.set_char_up_direction()
	ctrl.global_transform = LibHelpers.align(ctrl.global_transform, ctrl.up_direction)
	ctrl.move_and_slide()
	if input.can_jump():
		ctrl.apply_floor_snap()
	anim.animation_handler_ground_pipe(_delta, ctrl.velocity)
	tricks.set_combo_cooldown(_delta)


func _accelerate_forward(_forward: Vector3, _forward_speed: float, _throttle: float, _delta: float) -> void:
	if _forward_speed >= ctrl.stats.max_vel:
		return
	# `acc` is the old per-tick value. Convert it to m/s^2 so acceleration is
	# independent of the physics tick rate.
	var _accel := ctrl.stats.acc * 60.0
	# Speed-dependent drag: acceleration reduces near max velocity,
# mimicking Street Sk8's feel where push feels weaker at higher speeds.
	var _speed_ratio := _forward_speed / ctrl.stats.max_vel
	var _drag_modifier : float = 1.0 - (_speed_ratio * _speed_ratio)
	if _drag_modifier < 0.3:
		_drag_modifier = 0.3
	if _drag_modifier > 1.0:
		_drag_modifier = 1.0
	ctrl.velocity += _forward * _accel * _throttle * _delta * _drag_modifier


func _brake_forward(_forward: Vector3, _forward_speed: float, _strength: float, _delta: float) -> void:
	var _forward_vel := _forward * _forward_speed
	var _lateral_vel := ctrl.velocity - _forward_vel
	# Brake strength scales with current speed: easier to stop when slow,
	# harder to stop when fast (more realistic, feels like Street Sk8).
	var _current_speed : float
	if _forward_speed < 0.0:
		_current_speed = -_forward_speed
	else:
		_current_speed = _forward_speed
	var _brake_scale : float = 1.0 - (_current_speed / ctrl.stats.max_vel)
	if _brake_scale < 0.3:
		_brake_scale = 0.3
	if _brake_scale > 1.0:
		_brake_scale = 1.0
	var _brake := ctrl.stats.brake_decel * _strength * _delta * _brake_scale
	ctrl.velocity = _lateral_vel + _forward_vel.move_toward(Vector3.ZERO, _brake)


func _apply_rolling_friction(_forward: Vector3, _forward_speed: float, _delta: float) -> void:
	if absf(_forward_speed) < 0.01:
		return
	# Rolling friction scales with current speed: more friction when fast,
	# less when slow. Mimics air resistance + bearing drag feel from Street Sk8.
	var _speed_factor : float
	if _forward_speed < 0.0:
		_speed_factor = -_forward_speed / ctrl.stats.max_vel
	else:
		_speed_factor = _forward_speed / ctrl.stats.max_vel
	var _friction_force : float = ctrl.stats.rolling_friction * _delta * (1.0 + _speed_factor)
	var _forward_vel := _forward * _forward_speed
	var _lateral_vel := ctrl.velocity - _forward_vel
	ctrl.velocity = _lateral_vel + _forward_vel.move_toward(Vector3.ZERO, _friction_force)


func _clamp_forward_speed(_forward: Vector3) -> void:
	var _forward_speed := ctrl.velocity.dot(_forward)
	if absf(_forward_speed) <= ctrl.stats.max_vel:
		return
	var _excess := _forward_speed - signf(_forward_speed) * ctrl.stats.max_vel
	ctrl.velocity -= _forward * _excess


func _ground_check(_delta: float) -> void:
	if ctrl.shape_col_ground:
		_ground_miss_timer = 0.0
		var _coll_info = ctrl.shape_col_ground[0].get("collider")
		var _coll_normal : Vector3 = ctrl.shape_col_ground[0].get("normal", ctrl.up_direction)
		if _coll_info != null and _coll_info.is_in_group('pipe'):
			if ctrl.up_direction.dot(_coll_normal) > 0.995:
				transitioned.emit(self, "Player_Pipe")
				return
	else:
		_ground_miss_timer += _delta
		if _ground_miss_timer >= GROUND_LOST_GRACE:
			ctrl.velocity += ctrl.up_direction * GlobalSettings.GRIND_END_UP_VEL
			transitioned.emit(self, "Player_Air")

func _handle_jump() -> bool:
	if input.get_input_jump():
		ctrl.velocity += Vector3.UP * ctrl.stats.jump_vel
		input.set_jump_cooldown()
		transitioned.emit(self, "Player_Air")
		return true
	return false

func _grind_lip_check() -> bool:
	if !input.get_input_grind():
		return false
	if ctrl.get_can_grind():
		transitioned.emit(self, "Player_Grind")
		return true
	elif ctrl.get_can_lip():
		transitioned.emit(self, "Player_Lip")
		return true
	return false
