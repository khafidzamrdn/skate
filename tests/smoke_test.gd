extends SceneTree

## Headless smoke test for the playable prototype.
##
## Run with:
##   godot --headless --path . --script res://tests/smoke_test.gd
##
## Exits with code 1 when any check fails, so CI can block a broken build.

const EXPECTED_RAY_COUNT := 4

var _spawn_position := Vector3(0.0, 0.12, 0.0)
var _checks := 0
var _failures: Array[String] = []
var _landing_events := 0
var _last_landing_strength := 0.0
var _last_landing_impact := 0.0
var _last_landing_trauma := 0.0
var _camera_ref: SkateCameraRig


func _initialize() -> void:
	_run()


func _run() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "main scene loads")
	if packed == null:
		_finish()
		return

	var main := packed.instantiate()
	root.add_child(main)
	await _wait_physics(0.9)

	var board := main.get_node_or_null("Skateboard") as Skateboard
	var camera := main.get_node_or_null("CameraRig") as SkateCameraRig
	var skater := main.get_node_or_null("Skateboard/SkaterMount/Skater") as SkaterRig
	_check(board != null, "skateboard node exists")
	_check(camera != null, "skate camera rig exists")
	_check(skater != null, "skater rig is mounted")
	if board == null or camera == null or skater == null:
		_finish()
		return

	_camera_ref = camera
	camera.landing_impact.connect(_on_landing_impact)
	var pcam := camera.get_phantom_camera()
	_check(pcam != null, "phantom camera node exists")
	_check(camera.is_phantom_ready(), "phantom third-person cast is ready")
	_check(
		pcam.follow_mode == PhantomCamera3D.FollowMode.THIRD_PERSON,
		"phantom uses third-person follow"
	)
	_check(pcam.follow_target == board, "phantom follows the skateboard")
	_check(pcam.look_at_target == board, "phantom keeps the skateboard in view")
	_check(pcam.collision_mask != 0, "camera collision mask is enabled")
	_check(pcam.shape != null, "camera collision shape is assigned")
	_check(pcam.follow_lookahead and pcam.look_at_lookahead, "momentum look-ahead is enabled")

	# --- Modular skatepark map --------------------------------------------
	var skatepark := main.get_node_or_null("Skatepark") as SkateparkMap
	_check(skatepark != null, "skatepark map exists")
	if skatepark != null:
		var spawn_point := skatepark.get_node_or_null("SpawnPoint") as Marker3D
		_check(spawn_point != null, "map exposes a spawn point")
		if spawn_point != null:
			_check(spawn_point.is_in_group("board_spawn"), "spawn point is in board_spawn group")
		_spawn_position = skatepark.get_spawn_transform().origin
		_check(skatepark.has_zone("BowlparkZone"), "bowlpark zone is present")
		_check(skatepark.has_zone("StreetZone"), "street zone is present")
		_check(
			skatepark.collider_count >= 40,
			"imported zones generate trimesh colliders (%d)" % skatepark.collider_count
		)
		_check(
			skatepark.rail_count >= 15,
			"imported rail paths generate decorative rails (%d)" % skatepark.rail_count
		)
		_check(skatepark.get_node_or_null("Plaza") != null, "generated plaza exists")
		_check(skatepark.get_node_or_null("Features") != null, "generated park features exist")

	# --- Spawn and four-wheel ground detection -----------------------------
	var rays := board.get_ground_rays()
	_check(rays.size() == EXPECTED_RAY_COUNT, "board has four ground rays")
	_check(board.is_grounded(), "board is grounded after settling")
	_check(board.get_grounded_wheels() == EXPECTED_RAY_COUNT, "all four wheel rays hit the floor")
	_check(
		board.global_position.distance_to(_spawn_position) < 0.15, "board starts on its spawn point"
	)
	_check_approx(board.get_ground_normal().y, 1.0, 0.08, "flat ground normal points up")
	_check(_camera_distance(board, camera) < 8.0, "camera follows from a sane distance")
	_check(
		camera.get_camera().is_position_in_frustum(board.global_position),
		"board is visible from the camera",
	)
	_check(
		camera.get_camera().is_position_in_frustum(skater.global_position),
		"rider is visible from the camera",
	)
	var rest_offset := camera.get_camera().global_position - board.global_position
	var spawn_forward := -board.global_transform.basis.z
	spawn_forward.y = 0.0
	spawn_forward = spawn_forward.normalized()
	_check(rest_offset.dot(-spawn_forward) > 0.5, "camera sits behind the board at rest")

	# --- Push builds forward momentum --------------------------------------
	Input.action_press("push")
	await _wait_physics(1.0)
	Input.action_release("push")
	var push_speed := _flat_speed(board)
	var forward := -board.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	_check(push_speed > 2.0, "push accelerates the board (got %.2f m/s)" % push_speed)
	_check(board.linear_velocity.dot(forward) > 1.0, "board travels along its forward axis")
	_check(board.linear_velocity.dot(forward) <= board.max_speed + 0.1, "speed limit is respected")

	# --- Coasting loses speed but keeps momentum ---------------------------
	var speed_before_coast := _flat_speed(board)
	await _wait_physics(0.6)
	var speed_after_coast := _flat_speed(board)
	_check(
		speed_after_coast < speed_before_coast,
		"coasting slows the board (%.2f -> %.2f m/s)" % [speed_before_coast, speed_after_coast]
	)
	_check(speed_after_coast > 0.5, "momentum is preserved while coasting")

	# --- Steering changes heading ------------------------------------------
	var heading_before := rad_to_deg(board.rotation.y)
	Input.action_press("push")
	Input.action_press("steer_left")
	await _wait_physics(0.8)
	Input.action_release("steer_left")
	Input.action_release("push")
	await _wait_physics(0.1)
	var heading_delta := absf(wrapf(rad_to_deg(board.rotation.y) - heading_before, -180.0, 180.0))
	_check(heading_delta > 10.0, "steering changes heading (%.1f deg)" % heading_delta)

	# --- Reset restores spawn state ----------------------------------------
	board.reset_board()
	await _wait_physics(0.3)
	_check(
		board.global_position.distance_to(_spawn_position) < 0.15,
		"reset returns the board to spawn"
	)
	_check(_flat_speed(board) < 0.2, "reset clears linear velocity")
	_check(board.angular_velocity.length() < 0.2, "reset clears angular velocity")
	_check(board.is_grounded(), "board is grounded again after reset")
	_check(absf(board.get_wheels()[0].rotation.x) < 0.05, "reset clears visual wheel spin")
	_check(_camera_distance(board, camera) < 8.0, "camera snaps back after reset")

	# --- Pause freezes the simulation and updates the UI -------------------
	Input.action_press("push")
	await _wait_physics(0.3)
	var position_before_pause := board.global_position
	var camera_position_before_pause := camera.get_camera().global_position
	main.call("_toggle_pause")
	_check(paused, "pause action pauses the scene tree")
	_check(main.get_node("HUD/PauseLabel").visible, "pause overlay is visible")
	_check(main.get_node("HUD/Controls/PauseButton").text == "RESUME", "pause button shows RESUME")
	await _wait_process(0.4)
	_check(
		board.global_position.distance_to(position_before_pause) < 0.01, "paused board stops moving"
	)
	_check(
		camera.get_camera().global_position.distance_to(camera_position_before_pause) < 0.01,
		"paused camera stops moving",
	)
	main.call("_toggle_pause")
	Input.action_release("push")
	_check(not paused, "resume action unpauses the scene tree")
	_check(not main.get_node("HUD/PauseLabel").visible, "pause overlay hides after resume")

	# --- Rider stays attached to the deck ----------------------------------
	await _wait_physics(0.2)
	var mount := board.get_node("SkaterMount") as Node3D
	_check(
		skater.global_position.distance_to(mount.global_position) < 0.05,
		"rider stays attached to the board mount",
	)

	# --- Camera orbit and zoom controls ------------------------------------
	var distance_before_zoom := camera.get_zoom_distance()
	camera.zoom_by(1.5)
	_check(camera.get_zoom_distance() > distance_before_zoom, "camera zoom can pull the view back")
	camera.zoom_by(-1.5)
	_check(
		camera.get_zoom_distance() < distance_before_zoom + 0.01,
		"camera zoom can push the view back in",
	)
	camera.set_zoom_distance(100.0)
	_check(camera.get_zoom_distance() <= camera.max_distance, "camera zoom is clamped at max")
	camera.set_zoom_distance(0.0)
	_check(camera.get_zoom_distance() >= camera.min_distance, "camera zoom is clamped at min")

	var yaw_before_orbit := camera.get_orbit_yaw()
	var pitch_before_orbit := camera.get_pitch()
	camera.orbit_by(0.6, 0.12)
	_check(
		not is_equal_approx(camera.get_orbit_yaw(), yaw_before_orbit), "camera orbit changes yaw"
	)
	_check(camera.get_pitch() > pitch_before_orbit, "camera orbit changes pitch")
	camera.reset_view()
	_check(is_zero_approx(camera.get_orbit_yaw()), "camera reset recenters the orbit")
	_check(
		absf(camera.get_zoom_distance() - camera.follow_distance) < 0.01,
		"camera reset restores the default zoom",
	)

	# --- Camera returns to default while moving ----------------------------
	camera.reset_view()
	Input.action_press("push")
	await _wait_physics(0.8)
	camera.orbit_by(0.8, 0.2)
	_check(absf(camera.get_orbit_yaw()) > 0.5, "manual orbit offsets the camera")
	_check(
		_flat_speed(board) >= camera.auto_recenter_min_speed,
		"board moves fast enough for auto-recenter",
	)
	await _wait_physics(camera.auto_recenter_delay + 1.2)
	Input.action_release("push")
	_check(absf(camera.get_orbit_yaw()) < 0.12, "camera returns behind the board while moving")
	_check(
		absf(camera.get_pitch() - deg_to_rad(camera.default_pitch_degrees)) < deg_to_rad(5.0),
		"camera pitch returns to default while moving",
	)

	# --- Manual orbit stays while the board is idle ------------------------
	board.reset_board()
	await _wait_physics(0.3)
	camera.reset_view()
	camera.orbit_by(0.7, 0.0)
	await _wait_physics(camera.auto_recenter_delay + 1.0)
	_check(absf(camera.get_orbit_yaw()) > 0.5, "manual orbit stays while the board is idle")

	# --- Speed-based distance and heading follow ---------------------------
	board.reset_board()
	await _wait_physics(0.5)
	camera.reset_view()
	await _wait_physics(0.2)
	var idle_effective := camera.get_effective_distance()
	var idle_distance := _camera_distance(board, camera)
	var straight_heading := board.rotation.y

	Input.action_press("push")
	await _wait_physics(1.4)
	var fast_speed := _flat_speed(board)
	var fast_speed_distance := camera.get_speed_distance()
	var fast_effective := camera.get_effective_distance()
	var fast_distance := _camera_distance(board, camera)
	_check(fast_speed > 4.0, "board reaches cruising speed (%.2f m/s)" % fast_speed)
	_check(fast_speed_distance > 0.25, "camera adds distance at speed")
	_check(
		fast_effective > idle_effective + 0.2,
		(
			"effective camera distance grows with speed (%.2f -> %.2f)"
			% [idle_effective, fast_effective]
		),
	)
	_check(
		fast_distance > idle_distance + 0.1,
		"camera physically pulls back at speed (%.2f -> %.2f)" % [idle_distance, fast_distance],
	)
	_check(
		absf(_angle_delta(camera.get_heading(), straight_heading)) < deg_to_rad(25.0),
		"camera heading follows straight travel",
	)

	# --- Camera follows left and right turns ------------------------------
	Input.action_press("steer_left")
	await _wait_physics(0.8)
	Input.action_release("steer_left")
	var left_heading := board.rotation.y
	_check(
		absf(_angle_delta(left_heading, straight_heading)) > deg_to_rad(15.0),
		"board turns left",
	)
	_check(
		absf(_angle_delta(camera.get_heading(), left_heading)) < deg_to_rad(35.0),
		"camera heading follows a left turn",
	)

	Input.action_press("steer_right")
	await _wait_physics(1.2)
	Input.action_release("steer_right")
	Input.action_release("push")
	var right_heading := board.rotation.y
	_check(
		absf(_angle_delta(right_heading, left_heading)) > deg_to_rad(15.0),
		"board turns right",
	)
	_check(
		absf(_angle_delta(camera.get_heading(), right_heading)) < deg_to_rad(35.0),
		"camera heading follows a right turn",
	)

	# --- Jump follow -------------------------------------------------------
	board.reset_board()
	await _wait_physics(0.5)
	camera.reset_view()
	await _wait_physics(0.2)
	var jump_base_cam_y := camera.get_camera().global_position.y
	var jump_transform := board.global_transform
	jump_transform.origin += Vector3(0.0, 2.5, 0.0)
	board.global_transform = jump_transform
	board.linear_velocity = Vector3.ZERO
	board.angular_velocity = Vector3.ZERO
	board.reset_physics_interpolation()
	await _wait_physics(0.35)
	_check(not board.is_grounded(), "board is airborne for the jump camera check")
	var jump_cam_y := camera.get_camera().global_position.y
	_check(
		jump_cam_y > jump_base_cam_y + 0.5,
		"camera follows the jump upward (%.2f -> %.2f)" % [jump_base_cam_y, jump_cam_y],
	)
	_check(
		camera.get_camera().is_position_in_frustum(board.global_position),
		"board stays in view during the jump",
	)

	# --- Hard landing shake and recovery ----------------------------------
	var landing_transform := board.global_transform
	landing_transform.origin = Vector3(0.0, 0.7, 0.0)
	landing_transform.basis = Basis.IDENTITY
	board.global_transform = landing_transform
	board.linear_velocity = Vector3(0.0, -8.0, 0.0)
	board.angular_velocity = Vector3.ZERO
	board.reset_physics_interpolation()
	var landed := await _wait_until_grounded(board, 1.5)
	_check(landed, "board lands after the hard drop")
	await _wait_process(0.1)
	_check(_landing_events > 0, "hard landing emits an impact event")
	_check(_last_landing_strength > 0.0, "landing impact strength is positive")
	_check(
		_last_landing_trauma > 0.05,
		(
			"hard landing starts camera shake (impact %.2f, strength %.2f, trauma %.2f)"
			% [_last_landing_impact, _last_landing_strength, _last_landing_trauma]
		),
	)
	_check(camera.get_landing_recovery() > 0.0, "hard landing adds camera recovery")
	await _wait_process(1.5)
	_check(camera.get_shake_trauma() < 0.05, "camera shake decays after landing")
	_check(camera.get_landing_recovery() < 0.02, "landing recovery eases out")

	# --- Sudden stop -------------------------------------------------------
	board.reset_board()
	await _wait_physics(0.5)
	camera.reset_view()
	Input.action_press("push")
	await _wait_physics(1.4)
	Input.action_release("push")
	var stop_fast_speed := _flat_speed(board)
	var stop_fast_distance := camera.get_effective_distance()
	Input.action_press("brake")
	await _wait_physics(0.9)
	Input.action_release("brake")
	await _wait_physics(0.6)
	var stop_speed := _flat_speed(board)
	var stop_distance := camera.get_effective_distance()
	_check(stop_fast_speed > 4.0, "board is fast before the sudden stop")
	_check(stop_speed < 1.5, "braking brings the board to a near stop (%.2f m/s)" % stop_speed)
	_check(
		stop_distance < stop_fast_distance - 0.2,
		(
			"camera eases back in after a sudden stop (%.2f -> %.2f)"
			% [stop_fast_distance, stop_distance]
		),
	)
	_check(stop_distance >= camera.min_distance - 0.01, "camera distance stays above the minimum")

	# --- Camera collision --------------------------------------------------
	board.reset_board()
	await _wait_physics(0.5)
	camera.reset_view()
	await _wait_physics(0.3)
	var collision_base_distance := _camera_distance(board, camera)
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(4.0, 4.0, 0.4)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	main.add_child(wall)
	var camera_side := camera.get_camera().global_position - board.global_position
	camera_side.y = 0.0
	if camera_side.length_squared() < 0.001:
		camera_side = Vector3.BACK
	wall.global_position = board.global_position + camera_side.normalized() * 2.4 + Vector3.UP * 1.5
	await _wait_physics(0.6)
	var blocked_distance := _camera_distance(board, camera)
	_check(
		blocked_distance < collision_base_distance - 0.5,
		(
			"camera collision pulls in near a wall (%.2f -> %.2f)"
			% [collision_base_distance, blocked_distance]
		),
	)
	wall.queue_free()
	await _wait_physics(0.8)
	var recovered_distance := _camera_distance(board, camera)
	_check(
		recovered_distance > collision_base_distance - 0.4,
		"camera distance recovers after the wall is removed",
	)

	# --- Airborne tumble keeps its heading ---------------------------------
	board.reset_board()
	await _wait_physics(0.25)
	_check(not board.axis_lock_angular_z, "airborne roll is not axis-locked")

	var fall_transform := board.global_transform
	fall_transform.origin += Vector3(0.0, 3.0, 0.0)
	var roll_axis := -fall_transform.basis.z.normalized()
	fall_transform.basis = Basis(roll_axis, deg_to_rad(30.0)) * fall_transform.basis
	board.global_transform = fall_transform
	board.linear_velocity = Vector3.ZERO
	board.angular_velocity = Vector3.ZERO
	board.reset_physics_interpolation()
	var fall_heading := board.rotation.y
	await _wait_physics(0.5)
	_check(not board.is_grounded(), "board is airborne during the fall check")
	var fall_turn := absf(wrapf(rad_to_deg(board.rotation.y - fall_heading), -180.0, 180.0))
	_check(fall_turn < 2.0, "falling does not auto-turn the board (%.2f deg)" % fall_turn)

	var up_before_roll := board.global_transform.basis.y
	board.angular_velocity = -board.global_transform.basis.z.normalized() * 3.0
	await _wait_physics(0.2)
	var up_after_roll := board.global_transform.basis.y
	_check(up_before_roll.angle_to(up_after_roll) > 0.15, "airborne board can roll freely")

	# --- Ollie and kickflip -------------------------------------------------
	board.reset_board()
	await _wait_physics(0.6)
	camera.reset_view()
	await _wait_physics(0.2)
	var ollie_ground_y := board.global_position.y
	Input.action_press("trick")
	await _wait_physics(0.1)
	Input.action_release("trick")
	await _wait_physics(0.05)
	var ollie_y := board.global_position.y
	_check(not board.is_grounded(), "ollie leaves the ground")
	_check(
		ollie_y > ollie_ground_y + 0.2,
		"ollie gains height (%.2f -> %.2f)" % [ollie_ground_y, ollie_y],
	)

	var long_axis := board.global_transform.basis.z.normalized()
	var up_before_flip := board.global_transform.basis.y
	Input.action_press("trick")
	await _wait_physics(0.08)
	Input.action_release("trick")
	await _wait_physics(0.16)
	var up_after_flip := board.global_transform.basis.y
	_check(
		absf(board.angular_velocity.dot(long_axis)) > 1.0,
		"airborne trick starts a flip spin (%.2f rad/s)" % board.angular_velocity.dot(long_axis),
	)
	_check(up_before_flip.angle_to(up_after_flip) > 0.2, "airborne trick rolls the deck")
	board.reset_board()
	await _wait_physics(0.3)

	_finish()


func _on_landing_impact(impact_speed: float, strength: float) -> void:
	_landing_events += 1
	_last_landing_impact = impact_speed
	_last_landing_strength = strength
	_last_landing_trauma = _camera_ref.get_shake_trauma()


func _flat_speed(board: Skateboard) -> float:
	var velocity := board.linear_velocity
	return Vector2(velocity.x, velocity.z).length()


func _camera_distance(board: Skateboard, camera: SkateCameraRig) -> float:
	return camera.get_camera().global_position.distance_to(board.global_position)


func _angle_delta(first: float, second: float) -> float:
	return wrapf(first - second, -PI, PI)


func _wait_until_grounded(board: Skateboard, seconds: float) -> bool:
	var frames := maxi(1, int(ceil(seconds * Engine.physics_ticks_per_second)))
	for _frame in frames:
		await physics_frame
		if board.is_grounded():
			return true
	return false


func _wait_physics(seconds: float) -> void:
	var frames := maxi(1, int(ceil(seconds * Engine.physics_ticks_per_second)))
	for _frame in frames:
		await physics_frame


func _wait_process(seconds: float) -> void:
	var frames := maxi(1, int(ceil(seconds * Engine.max_fps if Engine.max_fps > 0 else 60.0)))
	for _frame in frames:
		await process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  ", message)
	else:
		_failures.append(message)
		printerr("  FAIL  ", message)


func _check_approx(value: float, expected: float, tolerance: float, message: String) -> void:
	_check(absf(value - expected) <= tolerance, message + " (got %.3f)" % value)


func _finish() -> void:
	print("")
	if _failures.is_empty():
		print("SMOKE TEST PASSED: %d checks" % _checks)
		quit(0)
	else:
		printerr("SMOKE TEST FAILED: %d/%d checks failed" % [_failures.size(), _checks])
		for failure in _failures:
			printerr("  - ", failure)
		quit(1)
