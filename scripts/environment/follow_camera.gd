class_name FollowCamera
extends Camera3D

## Smooth third-person follow camera for Phase 2. The camera trails behind the
## skateboard's movement direction while keeping a stable, readable view.

@export var follow_distance := 4.6
@export var follow_height := 2.1
@export var look_ahead := 1.8
@export var look_height := 0.75
@export var position_smooth := 5.0
@export var rotation_smooth := 8.0

var _target: Node3D


func set_target(target: Node3D) -> void:
	_target = target


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_target):
		return

	var target_basis := _target.global_transform.basis
	var back_dir := target_basis.z
	back_dir.y = 0.0
	if back_dir.length_squared() < 0.0001:
		back_dir = Vector3.BACK
	back_dir = back_dir.normalized()

	var target_pos := _target.global_position
	var desired_pos := target_pos + back_dir * follow_distance + Vector3.UP * follow_height
	var pos_t := 1.0 - exp(-position_smooth * delta)
	global_position = global_position.lerp(desired_pos, pos_t)

	var look_target := target_pos - back_dir * look_ahead + Vector3.UP * look_height
	var desired_transform := global_transform.looking_at(look_target, Vector3.UP)
	var rot_t := 1.0 - exp(-rotation_smooth * delta)
	global_transform = global_transform.interpolate_with(desired_transform, rot_t)
