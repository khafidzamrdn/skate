class_name FollowCamera
extends Camera3D

## Smooth third-person follow camera. Runs in `_process` and samples the
## board's interpolated transform so the view stays smooth on 60 Hz physics.

@export var follow_distance := 4.6
@export var follow_height := 2.1
@export var look_ahead := 1.8
@export var look_height := 0.75
@export var position_smooth := 5.0
@export var rotation_smooth := 8.0

var _target: Node3D


func set_target(target: Node3D) -> void:
	_target = target


func _process(delta: float) -> void:
	if not is_instance_valid(_target):
		return

	var target_transform := _target.get_global_transform_interpolated()
	var desired := _desired_transform(target_transform)
	var pos_t := 1.0 - exp(-position_smooth * delta)
	global_position = global_position.lerp(desired.origin, pos_t)

	var rot_t := 1.0 - exp(-rotation_smooth * delta)
	global_transform = global_transform.interpolate_with(desired, rot_t)


## Places the camera directly behind the target without smoothing. Used after
## the board is reset so the camera does not fly across the arena.
func snap_to_target() -> void:
	if not is_instance_valid(_target):
		return
	global_transform = _desired_transform(_target.get_global_transform_interpolated())


func _desired_transform(target_transform: Transform3D) -> Transform3D:
	var target_basis := target_transform.basis
	var back_dir := target_basis.z
	back_dir.y = 0.0
	if back_dir.length_squared() < 0.0001:
		back_dir = Vector3.BACK
	back_dir = back_dir.normalized()

	var target_pos := target_transform.origin
	var desired_pos := target_pos + back_dir * follow_distance + Vector3.UP * follow_height
	var look_target := target_pos - back_dir * look_ahead + Vector3.UP * look_height
	return Transform3D(Basis.IDENTITY, desired_pos).looking_at(look_target, Vector3.UP)
