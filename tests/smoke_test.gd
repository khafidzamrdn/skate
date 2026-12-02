extends SceneTree

## Headless smoke test for the playable prototype.
##
## Run with:
##   godot --headless --path . --script res://tests/smoke_test.gd
##
## Exits with code 1 when any check fails, so CI can block a broken build.

const EXPECTED_RAY_COUNT := 4
const SPAWN_POSITION := Vector3(0.0, 0.12, 0.0)

var _checks := 0
var _failures: Array[String] = []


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
	await _wait_physics(0.7)

	var board := main.get_node_or_null("Skateboard") as Skateboard
	var camera := main.get_node_or_null("TestArena/Camera3D") as FollowCamera
	var skater := main.get_node_or_null("Skateboard/SkaterMount/Skater") as SkaterRig
	_check(board != null, "skateboard node exists")
	_check(camera != null, "follow camera exists")
	_check(skater != null, "skater rig is mounted")
	if board == null or camera == null or skater == null:
		_finish()
		return

	# --- Spawn and four-wheel ground detection -----------------------------
	var rays := board.get_ground_rays()
	_check(rays.size() == EXPECTED_RAY_COUNT, "board has four ground rays")
	_check(board.is_grounded(), "board is grounded after settling")
	_check(board.get_grounded_wheels() == EXPECTED_RAY_COUNT, "all four wheel rays hit the floor")
	_check(
		board.global_position.distance_to(SPAWN_POSITION) < 0.15, "board starts on its spawn point"
	)
	_check_approx(board.get_ground_normal().y, 1.0, 0.08, "flat ground normal points up")
	_check(_camera_distance(board, camera) < 8.0, "camera follows from a sane distance")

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
		board.global_position.distance_to(SPAWN_POSITION) < 0.15, "reset returns the board to spawn"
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
	main.call("_toggle_pause")
	_check(paused, "pause action pauses the scene tree")
	_check(main.get_node("HUD/PauseLabel").visible, "pause overlay is visible")
	_check(main.get_node("HUD/Controls/PauseButton").text == "RESUME", "pause button shows RESUME")
	await _wait_process(0.4)
	_check(
		board.global_position.distance_to(position_before_pause) < 0.01, "paused board stops moving"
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
		"rider stays attached to the board mount"
	)

	# --- Camera orbit and zoom controls ------------------------------------
	var distance_before_zoom := camera.get_zoom_distance()
	camera.zoom_by(1.5)
	_check(camera.get_zoom_distance() > distance_before_zoom, "camera zoom can pull the view back")
	camera.zoom_by(-1.5)
	_check(
		camera.get_zoom_distance() < distance_before_zoom + 0.01,
		"camera zoom can push the view back in"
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
		"camera reset restores the default zoom"
	)

	# --- Camera returns to default while moving ----------------------------
	camera.reset_view()
	Input.action_press("push")
	await _wait_physics(0.8)
	camera.orbit_by(0.8, 0.2)
	_check(absf(camera.get_orbit_yaw()) > 0.5, "manual orbit offsets the camera")
	_check(
		_flat_speed(board) >= camera.auto_recenter_min_speed,
		"board moves fast enough for auto-recenter"
	)
	await _wait_physics(camera.auto_recenter_delay + 1.2)
	Input.action_release("push")
	_check(absf(camera.get_orbit_yaw()) < 0.12, "camera returns behind the board while moving")
	_check(
		absf(camera.get_pitch() - deg_to_rad(camera.default_pitch_degrees)) < deg_to_rad(5.0),
		"camera pitch returns to default while moving"
	)

	# --- Manual orbit stays while the board is idle ------------------------
	board.reset_board()
	await _wait_physics(0.3)
	camera.reset_view()
	camera.orbit_by(0.7, 0.0)
	await _wait_physics(camera.auto_recenter_delay + 1.0)
	_check(absf(camera.get_orbit_yaw()) > 0.5, "manual orbit stays while the board is idle")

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

	_finish()


func _flat_speed(board: Skateboard) -> float:
	var velocity := board.linear_velocity
	return Vector2(velocity.x, velocity.z).length()


func _camera_distance(board: Skateboard, camera: FollowCamera) -> float:
	return camera.global_position.distance_to(board.global_position)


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
