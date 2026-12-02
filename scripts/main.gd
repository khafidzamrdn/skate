extends Node3D

## Phase 2 entry point: wires camera, debug HUD, touch controls, and skater lean.

@onready var camera: FollowCamera = $TestArena/Camera3D
@onready var skateboard: Skateboard = $Skateboard
@onready var skater: SkaterRig = $Skateboard/SkaterMount/Skater
@onready var debug_label: Label = $HUD/DebugLabel

@onready var push_button: Button = $HUD/Controls/PushButton
@onready var brake_button: Button = $HUD/Controls/BrakeButton
@onready var left_button: Button = $HUD/Controls/LeftButton
@onready var right_button: Button = $HUD/Controls/RightButton


func _ready() -> void:
	camera.set_target(skateboard)
	_bind_button(push_button, "push")
	_bind_button(brake_button, "brake")
	_bind_button(left_button, "steer_left")
	_bind_button(right_button, "steer_right")
	skateboard.debug_updated.connect(_on_debug_updated)


func _physics_process(_delta: float) -> void:
	var accel := Input.get_action_strength("push") - Input.get_action_strength("brake")
	skater.apply_riding_pose(skateboard.input_steer, accel)


func _bind_button(button: Button, action_name: StringName) -> void:
	button.button_down.connect(func() -> void: Input.action_press(action_name))
	button.button_up.connect(func() -> void: Input.action_release(action_name))
	button.mouse_exited.connect(func() -> void: Input.action_release(action_name))


func _on_debug_updated(data: Dictionary) -> void:
	var speed_kmh: float = data.get("speed_kmh", 0.0)
	var direction: String = str(data.get("direction", "idle"))
	var grounded: bool = bool(data.get("grounded", false))
	var rotation_y: float = data.get("rotation_y", 0.0)
	debug_label.text = (
		"Speed: %.1f km/h\nDirection: %s\nGrounded: %s\nRotation: %.1f°"
		% [speed_kmh, direction, str(grounded), rotation_y]
	)
