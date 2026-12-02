extends Node3D

## Sunset Plaza entry point.
##
## The skater, state machine, tricks, animation, ragdoll, and ride physics come
## from 3deric/godot-skateboarding-game (MIT). This script keeps the local map,
## Phantom camera, mobile controls, reset, pause, and debug HUD wired together.

var _spawn_transform := Transform3D.IDENTITY

@onready var camera: SkateCameraRig = $CameraRig
@onready var player: Player = $Player
@onready var character: CharacterController = $Player/Character
@onready var customization: CharacterCustomization = $Player/Systems/Char_Customization
@onready var skatepark: SkateparkMap = $Skatepark
@onready var debug_label: Label = $HUD/DebugLabel
@onready var pause_label: Label = $HUD/PauseLabel

@onready var push_button: Button = $HUD/Controls/PushButton
@onready var brake_button: Button = $HUD/Controls/BrakeButton
@onready var left_button: Button = $HUD/Controls/LeftButton
@onready var right_button: Button = $HUD/Controls/RightButton
@onready var jump_button: Button = $HUD/Controls/JumpButton
@onready var flip_button: Button = $HUD/Controls/FlipButton
@onready var grind_button: Button = $HUD/Controls/GrindButton
@onready var grab_button: Button = $HUD/Controls/GrabButton
@onready var reset_button: Button = $HUD/Controls/ResetButton
@onready var pause_button: Button = $HUD/Controls/PauseButton


func _ready() -> void:
	_spawn_transform = skatepark.get_spawn_transform()

	# Build the state machine, then snap the skater to the Sunset Plaza spawn.
	player.init_level(_spawn_transform, true)
	player.init()
	# Board-only presentation: keep the physics, tricks, and board mesh, but
	# hide the humanoid so the camera stays focused on the skating.
	customization.set_character_hidden(true)
	character.Char_Statemachine.set_force_state("Player_Reset")

	camera.set_target(character)
	camera.snap_to_target()

	_bind_button(push_button, "Up")
	_bind_button(brake_button, "Down")
	_bind_button(left_button, "Left")
	_bind_button(right_button, "Right")
	_bind_button(jump_button, "Jump")
	_bind_button(flip_button, "Flip")
	_bind_button(grind_button, "Grind")
	_bind_button(grab_button, "Grab")
	reset_button.pressed.connect(_reset_player)
	pause_button.pressed.connect(_toggle_pause)

	_set_paused(false)
	_update_debug()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset"):
		_reset_player()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		_toggle_pause()
		get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	_update_debug()


func _reset_player() -> void:
	character.last_ground_transform = _spawn_transform
	character.Char_Statemachine.set_force_state("Player_Reset")
	camera.snap_to_target()
	_update_debug()


func _toggle_pause() -> void:
	_set_paused(not get_tree().paused)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if paused:
		for action in ["Up", "Down", "Left", "Right", "Jump", "Flip", "Grind", "Grab"]:
			Input.action_release(action)
	pause_label.visible = paused
	pause_button.text = "RESUME" if paused else "PAUSE"


func _bind_button(button: Button, action_name: StringName) -> void:
	button.button_down.connect(func() -> void: Input.action_press(action_name))
	button.button_up.connect(func() -> void: Input.action_release(action_name))
	button.mouse_exited.connect(func() -> void: Input.action_release(action_name))


func _update_debug() -> void:
	var speed_kmh := Vector2(character.velocity.x, character.velocity.z).length() * 3.6
	var state_name := "none"
	if character.Char_Statemachine.current_state != null:
		state_name = String(character.Char_Statemachine.current_state.name)
	debug_label.text = (
		"Speed: %.1f km/h\nState: %s\nGrounded: %s\nBalance: %.1f°"
		% [
			speed_kmh,
			state_name,
			str(character.is_on_floor()),
			rad_to_deg(character.balance_angle),
		]
	)
