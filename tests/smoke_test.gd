extends SceneTree

## Headless smoke test for the playable prototype.
##
## Run with:
##   godot --headless --path . --script res://tests/smoke_test.gd
##
## Exits with code 1 when any check fails, so CI can block a broken build.

const REQUIRED_ACTIONS := [
	"Up", "Down", "Left", "Right", "Jump", "Flip", "Grind", "Grab", "reset", "pause"
]

var _checks := 0
var _failures: Array[String] = []
var _spawn_position := Vector3.ZERO
var _camera_ref: SkateCameraRig
var _landing_events := 0
var _last_landing_strength := 0.0


func _initialize() -> void:
	_run()


func _run() -> void:
	var loading_packed := load("res://scenes/loading.tscn") as PackedScene
	_check(loading_packed != null, "loading scene loads")
	_check(
		ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/loading.tscn",
		"game boots into the loading scene",
	)
	if loading_packed != null:
		var loading := loading_packed.instantiate()
		var loading_bar := loading.get_node_or_null("Center/Bar") as ProgressBar
		var loading_percent := loading.get_node_or_null("Center/Percent") as Label
		_check(
			loading_bar != null and loading_percent != null,
			"loading scene shows a progress bar and percentage",
		)
		loading.free()

	var packed := load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "main scene loads")
	if packed == null:
		_finish()
		return

	var main := packed.instantiate()
	root.add_child(main)
	await _wait_physics(0.9)

	var player := main.get_node_or_null("Player") as Player
	var character := main.get_node_or_null("Player/Character") as CharacterController
	var camera := main.get_node_or_null("CameraRig") as SkateCameraRig
	var skatepark := main.get_node_or_null("Skatepark") as SkateparkMap
	_check(player != null, "ported skater scene exists")
	_check(character != null, "skater CharacterBody3D exists")
	_check(camera != null, "skate camera rig exists")
	_check(skatepark != null, "skatepark map exists")
	if player == null or character == null or camera == null or skatepark == null:
		_finish()
		return

	_camera_ref = camera
	camera.landing_impact.connect(_on_landing_impact)

	# --- Board-only player ------------------------------------------------
	var skeleton := player.get_node_or_null("Character_Visual/Char_Skeleton/Skeleton3D")
	_check(skeleton != null, "board skeleton exists")
	if skeleton != null:
		var board_mesh := skeleton.get_node_or_null("char_board") as MeshInstance3D
		_check(board_mesh != null and board_mesh.visible, "skateboard mesh stays visible")
		var humanoid_removed := true
		for mesh_name in [
			"char_body",
			"char_top",
			"char_bottom",
			"char_shoes",
			"char_hair",
			"char_helmet",
			"char_headwear",
		]:
			if skeleton.get_node_or_null(mesh_name) != null:
				humanoid_removed = false
		_check(humanoid_removed, "humanoid meshes are removed from the player")
	_check(
		not FileAccess.file_exists("res://Assets/Characters/Textures/Body/T_male_mask.png"),
		"human body textures are removed",
	)
	_check(
		not FileAccess.file_exists("res://Assets/Characters/Textures/Clothes/T_hoodie_mask.png"),
		"human clothing textures are removed",
	)
	var customization_manager := root.get_node_or_null("CustomizationManager")
	_check(
		customization_manager != null and customization_manager.board_data is BoardData,
		"board customization data is available",
	)

	# --- Board collider shape ---------------------------------------------
	var body_collider := character.get_node_or_null("CollisionShape3D") as CollisionShape3D
	_check(
		body_collider != null and body_collider.shape is BoxShape3D,
		"board uses a board-shaped box collider",
	)
	if body_collider != null and body_collider.shape is BoxShape3D:
		var board_box := body_collider.shape as BoxShape3D
		_check(
			board_box.size.z > 0.7 and board_box.size.x < 0.3 and board_box.size.y < 0.2,
			"board collider matches the board footprint",
		)
	var rail_area_collider := character.get_node_or_null("Area3D/CollisionShape3D") as CollisionShape3D
	_check(
		rail_area_collider != null and rail_area_collider.shape is CapsuleShape3D,
		"rail detection has a collision shape",
	)
	if rail_area_collider != null and rail_area_collider.shape is CapsuleShape3D:
		var rail_capsule := rail_area_collider.shape as CapsuleShape3D
		_check(
			rail_capsule.radius <= 0.25 and rail_capsule.height <= 1.1,
			"rail detection stays close to the board",
		)

	# --- Input map ---------------------------------------------------------
	for action in REQUIRED_ACTIONS:
		_check(InputMap.has_action(action), "input action '%s' is registered" % action)

	# --- Camera wiring -----------------------------------------------------
	var pcam := camera.get_phantom_camera()
	_check(pcam != null, "phantom camera node exists")
	_check(camera.is_phantom_ready(), "phantom third-person cast is ready")
	_check(
		pcam.follow_mode == PhantomCamera3D.FollowMode.THIRD_PERSON,
		"phantom uses third-person follow"
	)
	_check(pcam.follow_target == character, "phantom follows the skater body")
	_check(pcam.look_at_target == character, "phantom keeps the skater in view")
	_check(pcam.collision_mask != 0, "camera collision mask is enabled")
	_check(pcam.shape != null, "camera collision shape is assigned")
	_check(pcam.follow_lookahead and pcam.look_at_lookahead, "momentum look-ahead is enabled")

	# --- Modular skatepark map --------------------------------------------
	var spawn_point := skatepark.get_node_or_null("SpawnPoint") as Marker3D
	_check(spawn_point != null, "map exposes a spawn point")
	_spawn_position = skatepark.get_spawn_transform().origin
	if spawn_point != null:
		_check(spawn_point.is_in_group("board_spawn"), "spawn point is in board_spawn group")
	_check(skatepark.has_zone("BowlparkZone"), "bowlpark zone is present")
	_check(skatepark.has_zone("StreetZone"), "street zone is present")
	_check(
		skatepark.collider_count >= 40,
		"imported zones generate trimesh colliders (%d)" % skatepark.collider_count
	)
	_check(
		skatepark.rail_count >= 15,
		"imported rail paths generate grind rails (%d)" % skatepark.rail_count
	)
	_check(skatepark.get_node_or_null("Plaza") != null, "generated plaza exists")
	_check(skatepark.get_node_or_null("Features") != null, "generated park features exist")

	# The ported controller classifies surfaces by group.
	var floor_count := get_nodes_in_group("floor").size()
	var wall_count := get_nodes_in_group("wall").size()
	var pipe_count := get_nodes_in_group("pipe").size()
	var rail_count := get_nodes_in_group("rampRail").size()
	_check(floor_count >= 20, "map tags floor colliders (%d)" % floor_count)
	_check(wall_count >= 4, "map tags wall colliders (%d)" % wall_count)
	_check(pipe_count >= 5, "map tags pipe colliders (%d)" % pipe_count)
	_check(rail_count >= 15, "map tags grind rails (%d)" % rail_count)
	_check(_first_rail_is_wired(), "grind rail exposes a path and layer-8 collision")

	# --- Spawn and grounded pose ------------------------------------------
	_check(
		character.global_position.distance_to(_spawn_position) < 0.2,
		"skater starts on the Sunset Plaza spawn"
	)
	_check(
		(
			character.Char_Statemachine.current_state != null
			and character.Char_Statemachine.current_state.name == "Player_Reset"
		),
		"skater boots into the reset state"
	)
	_check(_camera_distance(character, camera) < 8.0, "camera follows from a sane distance")
	_check(
		camera.get_camera().is_position_in_frustum(character.global_position),
		"skater is visible from the camera",
	)
	var rest_offset := camera.get_camera().global_position - character.global_position
	var forward := character.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	_check(rest_offset.dot(-forward) > 0.5, "camera sits behind the skater at rest")

	# --- Push builds forward momentum --------------------------------------
	Input.action_press("Up")
	await _wait_physics(1.0)
	Input.action_release("Up")
	await _wait_physics(0.1)
	var push_speed := _flat_speed(character)
	_check(push_speed > 0.5, "push accelerates the skater (got %.2f m/s)" % push_speed)
	forward = character.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	_check(character.velocity.dot(forward) > 0.3, "skater travels along its forward axis")
	_check(character.is_on_floor(), "skater stays grounded while pushing")
	_check(
		character.Char_Statemachine.current_state.name == "Player_Ground",
		"pushing enters the ground state"
	)

	# --- Visual follows the same interpolated clock as the camera ---------
	var visual := main.get_node_or_null("Player/Character_Visual") as Node3D
	var animation := main.get_node_or_null("Player/Systems/Char_Animation") as CharacterAnimation
	await _wait_process(0.05)
	_check(animation != null, "board animation node is available")
	if visual != null and animation != null:
		_check(
			visual.global_position.distance_to(animation.last_visual_target) < 0.001,
			"board visual applies the synchronized target",
		)
		_check(
			animation.last_visual_target.distance_to(character.global_position) > 0.002,
			"board visual uses the interpolated clock, not the raw physics position",
		)
		var interpolated_origin := character.get_global_transform_interpolated().origin
		_check(
			visual.global_position.distance_to(interpolated_origin) < 0.05,
			"board visual follows the interpolated body",
		)

	# --- Coasting keeps momentum ------------------------------------------
	var speed_before_coast := _flat_speed(character)
	await _wait_physics(0.4)
	var speed_after_coast := _flat_speed(character)
	_check(
		speed_after_coast > speed_before_coast * 0.5,
		(
			"momentum is preserved while coasting (%.2f -> %.2f m/s)"
			% [speed_before_coast, speed_after_coast]
		)
	)

	# --- Braking is progressive and keeps the board above the ground ------
	var speed_before_brake := _flat_speed(character)
	Input.action_press("Down")
	await _wait_physics(0.25)
	var speed_after_brake := _flat_speed(character)
	_check(speed_after_brake < speed_before_brake, "braking slows the board")
	_check(
		speed_after_brake > speed_before_brake * 0.1,
		"braking is progressive, not instant",
	)
	if animation != null:
		var board_bounds := animation.get_board_world_aabb()
		_check(
			board_bounds.position.y >= character.global_position.y - 0.01,
			"board stays above the ground while braking",
		)
	Input.action_release("Down")

	# --- Steering changes heading -----------------------------------------
	var heading_before := character.rotation.y
	Input.action_press("Up")
	Input.action_press("Left")
	await _wait_physics(0.8)
	Input.action_release("Left")
	Input.action_release("Up")
	await _wait_physics(0.1)
	var heading_delta := absf(wrapf(character.rotation.y - heading_before, -PI, PI))
	_check(
		heading_delta > deg_to_rad(5.0),
		"steering changes heading (%.1f deg)" % rad_to_deg(heading_delta),
	)

	# --- Jump and land -----------------------------------------------------
	var ground_y := character.global_position.y
	Input.action_press("Jump")
	await _wait_physics(0.1)
	Input.action_release("Jump")
	await _wait_physics(0.2)
	_check(
		character.Char_Statemachine.current_state.name == "Player_Air",
		"jump enters the air state",
	)
	_check(
		character.global_position.y > ground_y + 0.15,
		"ollie gains height (%.2f -> %.2f)" % [ground_y, character.global_position.y],
	)
	var landed := await _wait_until_grounded(character, 1.6)
	_check(landed, "skater lands after the ollie")
	_check(
		character.Char_Statemachine.current_state.name == "Player_Ground",
		"landing returns to the ground state",
	)

	# --- Air trick input ---------------------------------------------------
	Input.action_press("Jump")
	await _wait_physics(0.08)
	Input.action_release("Jump")
	await _wait_physics(0.05)
	Input.action_press("Flip")
	await _wait_physics(0.05)
	Input.action_release("Flip")
	await _wait_physics(0.05)
	_check(
		character.Char_Tricks.is_trick_active or character.Char_Tricks.current_trick != null,
		"flip input starts an air trick",
	)
	await _wait_until_grounded(character, 1.6)

	# --- Reset restores spawn state ---------------------------------------
	main.call("_reset_player")
	await _wait_physics(0.4)
	_check(
		character.global_position.distance_to(_spawn_position) < 0.2,
		"reset returns the skater to spawn"
	)
	_check(_flat_speed(character) < 0.1, "reset clears velocity")
	_check(
		character.Char_Statemachine.current_state.name == "Player_Reset",
		"reset returns to the reset state"
	)
	_check(_camera_distance(character, camera) < 8.0, "camera snaps back after reset")

	# --- Pause freezes the simulation and updates the UI -------------------
	Input.action_press("Up")
	await _wait_physics(0.5)
	var position_before_pause := character.global_position
	var camera_position_before_pause := camera.get_camera().global_position
	main.call("_toggle_pause")
	_check(paused, "pause action pauses the scene tree")
	_check(main.get_node("HUD/PauseLabel").visible, "pause overlay is visible")
	_check(main.get_node("HUD/Controls/PauseButton").text == "RESUME", "pause button shows RESUME")
	await _wait_process(0.4)
	_check(
		character.global_position.distance_to(position_before_pause) < 0.01,
		"paused skater stops moving",
	)
	_check(
		camera.get_camera().global_position.distance_to(camera_position_before_pause) < 0.01,
		"paused camera stops moving",
	)
	main.call("_toggle_pause")
	Input.action_release("Up")
	_check(not paused, "resume action unpauses the scene tree")
	_check(not main.get_node("HUD/PauseLabel").visible, "pause overlay hides after resume")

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
	main.call("_reset_player")
	await _wait_physics(0.4)
	camera.reset_view()
	Input.action_press("Up")
	await _wait_physics(0.6)
	Input.action_release("Up")
	camera.orbit_by(0.8, 0.2)
	_check(absf(camera.get_orbit_yaw()) > 0.5, "manual orbit offsets the camera")
	_check(
		_flat_speed(character) >= camera.auto_recenter_min_speed,
		"skater moves fast enough for auto-recenter",
	)
	await _wait_physics(camera.auto_recenter_delay + 1.4)
	_check(absf(camera.get_orbit_yaw()) < 0.12, "camera returns behind the skater while moving")
	_check(
		absf(camera.get_pitch() - deg_to_rad(camera.default_pitch_degrees)) < deg_to_rad(5.0),
		"camera pitch returns to default while moving",
	)

	# --- Speed-based distance ----------------------------------------------
	main.call("_reset_player")
	await _wait_physics(0.4)
	camera.reset_view()
	await _wait_physics(0.2)
	var idle_effective := camera.get_effective_distance()
	var idle_distance := _camera_distance(character, camera)

	Input.action_press("Up")
	await _wait_physics(1.6)
	var fast_speed := _flat_speed(character)
	var fast_speed_distance := camera.get_speed_distance()
	var fast_effective := camera.get_effective_distance()
	var fast_distance := _camera_distance(character, camera)
	Input.action_release("Up")
	_check(fast_speed > 1.5, "skater reaches cruising speed (%.2f m/s)" % fast_speed)
	_check(fast_speed_distance > 0.05, "camera adds distance at speed")
	_check(
		fast_effective > idle_effective + 0.05,
		(
			"effective camera distance grows with speed (%.2f -> %.2f)"
			% [idle_effective, fast_effective]
		),
	)
	_check(
		fast_distance > idle_distance + 0.05,
		"camera physically pulls back at speed (%.2f -> %.2f)" % [idle_distance, fast_distance],
	)

	# --- Camera follows a jump --------------------------------------------
	main.call("_reset_player")
	await _wait_physics(0.4)
	Input.action_press("Up")
	await _wait_physics(0.2)
	Input.action_release("Up")
	await _wait_physics(0.1)
	camera.reset_view()
	await _wait_physics(0.2)
	var jump_base_cam_y := camera.get_camera().global_position.y
	var jump_transform := character.global_transform
	jump_transform.origin += Vector3(0.0, 2.5, 0.0)
	character.global_transform = jump_transform
	character.velocity = Vector3.ZERO
	character.reset_physics_interpolation()
	await _wait_physics(0.35)
	_check(not character.is_on_floor(), "skater is airborne for the jump camera check")
	var jump_cam_y := camera.get_camera().global_position.y
	_check(
		jump_cam_y > jump_base_cam_y + 0.4,
		"camera follows the jump upward (%.2f -> %.2f)" % [jump_base_cam_y, jump_cam_y],
	)
	_check(
		camera.get_camera().is_position_in_frustum(character.global_position),
		"skater stays in view during the jump",
	)

	# --- Hard landing shake -------------------------------------------------
	var landing_transform := character.global_transform
	landing_transform.origin.y = 3.0
	character.global_transform = landing_transform
	character.velocity = Vector3(0.0, -6.0, 0.0)
	character.reset_physics_interpolation()
	var hard_landed := await _wait_until_grounded(character, 2.0)
	_check(hard_landed, "skater lands after the hard drop")
	await _wait_process(0.1)
	_check(_landing_events > 0, "hard landing emits an impact event")
	_check(_last_landing_strength > 0.0, "landing impact strength is positive")
	_check(camera.get_landing_recovery() > 0.0, "hard landing adds camera recovery")
	await _wait_process(1.5)
	_check(camera.get_landing_recovery() < 0.02, "landing recovery eases out")

	main.call("_reset_player")
	await _wait_physics(0.3)
	_finish()


func _first_rail_is_wired() -> bool:
	var rails := get_nodes_in_group("rampRail")
	if rails.is_empty():
		return false
	var rail := rails[0] as CSGPolygon3D
	if rail == null:
		return false
	if not rail.use_collision or rail.collision_layer != 8:
		return false
	var path := rail.get_node_or_null(rail.path_node) as Path3D
	if path == null or path.curve == null:
		return false
	var tangent: Vector3 = LibHelpers.get_path_tangent(path, 0.0)
	var grind := LibHelpers.start_grind(tangent * 5.0, path, 0.0)
	return bool(grind.get("valid", false))


func _on_landing_impact(_impact_speed: float, strength: float) -> void:
	_landing_events += 1
	_last_landing_strength = strength


func _flat_speed(character: CharacterController) -> float:
	var velocity := character.velocity
	return Vector2(velocity.x, velocity.z).length()


func _camera_distance(character: CharacterController, camera: SkateCameraRig) -> float:
	return camera.get_camera().global_position.distance_to(character.global_position)


func _wait_until_grounded(character: CharacterController, seconds: float) -> bool:
	var frames := maxi(1, int(ceil(seconds * Engine.physics_ticks_per_second)))
	for _frame in frames:
		await physics_frame
		if character.is_on_floor():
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
