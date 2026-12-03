class_name CharacterStateGround
extends CharacterState

## How long the board may lose the ground probe before we call it airborne.
## This is the ground-state coyote window; it keeps seams and ramp edges from
## flickering between Ground and Air on a single missed cast.
const GROUND_LOST_GRACE : float = 0.1

var _ground_miss_timer : float = 0.0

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
	var _forward_speed : float = LibHelpers.forward_velocity(ctrl.velocity, ctrl.up_direction).dot(_forward)

	if _throttle < -0.05:
		ctrl.global_rotate(ctrl.xform.basis.y, _steer * ctrl.stats.rot_kickturn * _delta)
		_brake_forward(_forward, _forward_speed, absf(_throttle), _delta)
	else:
		ctrl.global_rotate(ctrl.xform.basis.y, _steer * ctrl.stats.rot * _delta)
		if _throttle > 0.05:
			_accelerate_forward(_forward, _forward_speed, _throttle, _delta)
		else:
			_apply_rolling_friction(_forward, _forward_speed, _delta)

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
	ctrl.velocity += _forward * _accel * _throttle * _delta


func _brake_forward(_forward: Vector3, _forward_speed: float, _strength: float, _delta: float) -> void:
	var _forward_vel := _forward * _forward_speed
	var _lateral_vel := ctrl.velocity - _forward_vel
	var _brake := ctrl.stats.brake_decel * _strength * _delta
	ctrl.velocity = _lateral_vel + _forward_vel.move_toward(Vector3.ZERO, _brake)


func _apply_rolling_friction(_forward: Vector3, _forward_speed: float, _delta: float) -> void:
	if absf(_forward_speed) < 0.01:
		return
	var _forward_vel := _forward * _forward_speed
	var _lateral_vel := ctrl.velocity - _forward_vel
	ctrl.velocity = _lateral_vel + _forward_vel.move_toward(
		Vector3.ZERO, ctrl.stats.rolling_friction * _delta
	)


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
