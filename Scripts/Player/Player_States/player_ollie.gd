class_name Player_Ollie
extends CharacterState

## Ollie mechanic inspired by Street Sk8 and classic skateboard physics.
## - Press Jump on ground → ollie impulse upward
## - While in air and holding Jump → increase upward velocity (hold for higher ollie)
## - Release Jump → begin descent
## - Landing → transition to Player_Ground

const IMPULSE_STRENGTH : float = 4.0
const HOLD_MAX_TIME : float = 0.3  # max time to hold jump for height
const HOLD_MAX_VEL : float = 6.0   # max upward velocity from hold

func enter() -> void:
	_ollie_hold_timer = 0.0
	_ollie_held = false
	_ollie_started = false
	# Reset vertical velocity for clean ollie
	ctrl.velocity.y = 0.0

func exit() -> void:
	pass

func physics_update(_delta : float):
	# Check if we're still on ground (shouldn't be, but safety)
	if ctrl.is_on_floor():
		# Grounded during ollie → transition to ground
		_ollie_started = false
		transitioned.emit(self, "Player_Ground")
		return
	
	# Input handling for ollie height control
	var _input := ctrl.Char_Input.get_input()
	
	if _input.z == 1:  # Jump pressed
		if not _ollie_held:
			# Start holding → begin rising
			_ollie_held = true
		# Accumulate hold time (capped)
		_ollie_hold_timer += _delta
		_ollie_hold_timer = min(_ollie_hold_timer, HOLD_MAX_TIME)
		# Apply additional upward velocity based on hold time
		# Linear mapping: 0s hold = 0 extra, max hold = MAX_VEL extra
		var _hold_factor := _ollie_hold_timer / HOLD_MAX_TIME
		ctrl.velocity.y = lerp(0.0, HOLD_MAX_VEL, _hold_factor)
	else:
		# Jump released → begin controlled descent
		_ollie_held = false
		_ollie_hold_timer = 0.0
		# Ensure we have some downward velocity for landing
		if ctrl.velocity.y > 0.0:
			ctrl.velocity.y -= GlobalSettings.GRAVITY * _delta

func _ground_check() -> void:
	# Standard ground check from player_air.gd adapted for ollie
	if ctrl.shape_col_ground:
		var _coll_info = ctrl.shape_col_ground[0].get("collider")
		if _coll_info == null or _coll_info.is_in_group("wall"):
			return
		
		if fall.get_fall_landed_perpendicular(ctrl.xform, ctrl.velocity, ctrl.up_direction):
			transitioned.emit(self, "Player_Fall")
			return
		if _coll_info.is_in_group('pipe'):
			transitioned.emit(self, "Player_Pipe")
			return
		if ctrl.up_direction.dot(Vector3.UP) < 0.5:
			return
		if _coll_info.is_in_group('floor'):
			transitioned.emit(self, "Player_Ground")

func _grind_lip_check() -> bool:
	# Can't grind or lip during ollie air time
	return false