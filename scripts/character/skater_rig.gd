class_name SkaterRig
extends Node3D

## Exposes joint pivots and applies a simple riding pose for Phase 2.
## The rig stays modular so later phases can replace this with animation/blend.

var _rest_pose: Dictionary = {}
var _ride_pose: Dictionary = {}
var _lean_amount := 0.0
var _accel_lean := 0.0

@onready var joints: Dictionary = {
	"hips": $Hips,
	"torso": $Hips/Torso,
	"neck": $Hips/Torso/Neck,
	"head": $Hips/Torso/Neck/Head,
	"upper_arm_l": $Hips/Torso/UpperArmL,
	"lower_arm_l": $Hips/Torso/UpperArmL/LowerArmL,
	"hand_l": $Hips/Torso/UpperArmL/LowerArmL/HandL,
	"upper_arm_r": $Hips/Torso/UpperArmR,
	"lower_arm_r": $Hips/Torso/UpperArmR/LowerArmR,
	"hand_r": $Hips/Torso/UpperArmR/LowerArmR/HandR,
	"upper_leg_l": $Hips/UpperLegL,
	"lower_leg_l": $Hips/UpperLegL/LowerLegL,
	"foot_l": $Hips/UpperLegL/LowerLegL/FootL,
	"upper_leg_r": $Hips/UpperLegR,
	"lower_leg_r": $Hips/UpperLegR/LowerLegR,
	"foot_r": $Hips/UpperLegR/LowerLegR/FootR,
}


func _ready() -> void:
	for joint_name in joints:
		var joint := joints[joint_name] as Node3D
		_rest_pose[joint_name] = joint.rotation
	_setup_ride_pose()
	apply_riding_pose(0.0, 0.0)


func _setup_ride_pose() -> void:
	# A light skateboard stance: knees bent, arms slightly out for balance.
	_ride_pose = _rest_pose.duplicate(true)
	_ride_pose["upper_leg_l"] = (
		_rest_pose["upper_leg_l"] + Vector3(deg_to_rad(-14), 0.0, deg_to_rad(4))
	)
	_ride_pose["lower_leg_l"] = _rest_pose["lower_leg_l"] + Vector3(deg_to_rad(24), 0.0, 0.0)
	_ride_pose["foot_l"] = _rest_pose["foot_l"] + Vector3(deg_to_rad(-8), deg_to_rad(-8), 0.0)
	_ride_pose["upper_leg_r"] = (
		_rest_pose["upper_leg_r"] + Vector3(deg_to_rad(-14), 0.0, deg_to_rad(-4))
	)
	_ride_pose["lower_leg_r"] = _rest_pose["lower_leg_r"] + Vector3(deg_to_rad(24), 0.0, 0.0)
	_ride_pose["foot_r"] = _rest_pose["foot_r"] + Vector3(deg_to_rad(-8), deg_to_rad(8), 0.0)
	_ride_pose["upper_arm_l"] = (
		_rest_pose["upper_arm_l"] + Vector3(deg_to_rad(18), 0.0, deg_to_rad(-24))
	)
	_ride_pose["lower_arm_l"] = _rest_pose["lower_arm_l"] + Vector3(deg_to_rad(18), 0.0, 0.0)
	_ride_pose["upper_arm_r"] = (
		_rest_pose["upper_arm_r"] + Vector3(deg_to_rad(18), 0.0, deg_to_rad(24))
	)
	_ride_pose["lower_arm_r"] = _rest_pose["lower_arm_r"] + Vector3(deg_to_rad(18), 0.0, 0.0)
	_ride_pose["torso"] = _rest_pose["torso"] + Vector3(deg_to_rad(4), 0.0, 0.0)
	_ride_pose["head"] = _rest_pose["head"] + Vector3(deg_to_rad(-2), 0.0, 0.0)


## Returns the pivot node for a joint key such as "head" or "upper_leg_l".
func get_joint(joint_name: StringName) -> Node3D:
	return joints.get(str(joint_name)) as Node3D


## Restores the neutral A-pose captured when the scene was loaded.
func reset_pose() -> void:
	for joint_name in _rest_pose:
		var joint := joints[joint_name] as Node3D
		joint.rotation = _rest_pose[joint_name]


## Applies a subtle riding stance with lean from steering and acceleration.
func apply_riding_pose(steer: float, accel: float) -> void:
	var target_lean := clampf(steer, -1.0, 1.0)
	var target_accel := clampf(accel, -1.0, 1.0)
	_lean_amount = lerpf(_lean_amount, target_lean, 0.12)
	_accel_lean = lerpf(_accel_lean, target_accel, 0.08)

	for joint_name in _ride_pose:
		var joint := joints.get(joint_name) as Node3D
		if joint:
			joint.rotation = _ride_pose[joint_name]

	var torso := get_joint("torso")
	var head := get_joint("head")
	var upper_arm_l := get_joint("upper_arm_l")
	var upper_arm_r := get_joint("upper_arm_r")
	var hips := get_joint("hips")
	if torso:
		torso.rotation.z += deg_to_rad(-10.0) * _lean_amount
		torso.rotation.x += deg_to_rad(-4.0) * _accel_lean
	if head:
		head.rotation.z += deg_to_rad(4.0) * _lean_amount
	if hips:
		hips.rotation.z = deg_to_rad(-3.0) * _lean_amount
	if upper_arm_l:
		upper_arm_l.rotation.z += deg_to_rad(-12.0) * _lean_amount
	if upper_arm_r:
		upper_arm_r.rotation.z += deg_to_rad(-12.0) * _lean_amount
