extends Node3D

## Phase 4 entry point: wires camera, debug HUD, touch controls, skater lean,
## reset, pause, and the trick button.

@onready var camera: SkateCameraRig = $CameraRig
@onready var skateboard: Skateboard = $Skateboard
@onready var skater: SkaterRig = $Skateboard/SkaterMount/Skater
@onready var debug_label: Label = $HUD/DebugLabel
@onready var pause_label: Label = $HUD/PauseLabel

@onready var push_button: Button = $HUD/Controls/PushButton
@onready var brake_button: Button = $HUD/Controls/BrakeButton
@onready var left_button: Button = $HUD/Controls/LeftButton
@onready var right_button: Button = $HUD/Controls/RightButton
@onready var trick_button: Button = $HUD/Controls/TrickButton
@onready var reset_button: Button = $HUD/Controls/ResetButton
@onready var pause_button: Button = $HUD/Controls/PauseButton


func _ready() -> void:
	camera.set_target(skateboard)
	_bind_button(push_button, "push")
	_bind_button(brake_button, "brake")
	_bind_button(left_button, "steer_left")
	_bind_button(right_button, "steer_right")
	_bind_button(trick_button, "trick")
	reset_button.pressed.connect(_reset_board)
	pause_button.pressed.connect(_toggle_pause)
	skateboard.debug_updated.connect(_on_debug_updated)
	skateboard.board_reset.connect(_on_board_reset)
	_set_paused(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset"):
		_reset_board()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		_toggle_pause()
		get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	var accel := Input.get_action_strength("push") - Input.get_action_strength("brake")
	skater.apply_riding_pose(skateboard.input_steer, accel)


func _reset_board() -> void:
	skateboard.reset_board()


func _on_board_reset() -> void:
	camera.snap_to_target()
	_on_debug_updated(skateboard.get_debug_data())


func _toggle_pause() -> void:
	_set_paused(not get_tree().paused)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if paused:
		for action in ["push", "brake", "steer_left", "steer_right", "trick"]:
			Input.action_release(action)
	pause_label.visible = paused
	pause_button.text = "RESUME" if paused else "PAUSE"


func _bind_button(button: Button, action_name: StringName) -> void:
	button.button_down.connect(func() -> void: Input.action_press(action_name))
	button.button_up.connect(func() -> void: Input.action_release(action_name))
	button.mouse_exited.connect(func() -> void: Input.action_release(action_name))


func _on_debug_updated(data: Dictionary) -> void:
	var speed_kmh: float = data.get("speed_kmh", 0.0)
	var direction: String = str(data.get("direction", "idle"))
	var grounded: bool = bool(data.get("grounded", false))
	var grounded_wheels: int = int(data.get("grounded_wheels", 0))
	var rotation_y: float = data.get("rotation_y", 0.0)
	debug_label.text = (
		"Speed: %.1f km/h\nDirection: %s\nGrounded: %s (%d/4 wheels)\nRotation: %.1f°"
		% [speed_kmh, direction, str(grounded), grounded_wheels, rotation_y]
	)
