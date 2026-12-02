class_name Skateboard
extends Node3D

## Phase 1: the board is built from separate nodes so later phases can spin the
## wheels and attach physics without rebuilding the model.

@onready var wheels: Array[Node3D] = [
	$Wheels/WheelFrontLeft as Node3D,
	$Wheels/WheelFrontRight as Node3D,
	$Wheels/WheelBackLeft as Node3D,
	$Wheels/WheelBackRight as Node3D,
]


func get_wheels() -> Array[Node3D]:
	return wheels


## Sets the rotation of every wheel around its axle (radians).
func set_wheel_spin(angle_radians: float) -> void:
	for wheel in wheels:
		wheel.rotation.x = angle_radians


## Advances the wheel rotation, useful for a future rolling animation.
func add_wheel_spin(angle_radians: float) -> void:
	for wheel in wheels:
		wheel.rotation.x += angle_radians
