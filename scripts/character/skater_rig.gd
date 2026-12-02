class_name SkaterRig
extends Node3D

## Phase 1: exposes the joint pivots of the modular mannequin so that a future
## animation/physics phase can drive them without changing the scene layout.
## No gameplay or locomotion is implemented here.

var _rest_pose: Dictionary = {}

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


## Returns the pivot node for a joint key such as "head" or "upper_leg_l".
func get_joint(joint_name: StringName) -> Node3D:
	return joints.get(str(joint_name)) as Node3D


## Restores the neutral A-pose captured when the scene was loaded.
func reset_pose() -> void:
	for joint_name in _rest_pose:
		var joint := joints[joint_name] as Node3D
		joint.rotation = _rest_pose[joint_name]
