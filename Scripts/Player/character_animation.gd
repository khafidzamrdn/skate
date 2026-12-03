class_name CharacterAnimation
extends Node

#controls the animtree of the Char_Controller
@onready var anim_tree: AnimationTree = %AnimationTree
@onready var Char: Node3D = $"../../Character_Visual"
@onready var Char_Input: CharacterInput = $"../Char_Input"
@onready var skeleton_3d: Skeleton3D = $"../../Character_Visual/Char_Skeleton/Skeleton3D"
@onready var char_controller: CharacterController = $"../../Character"

const ANIM_INTERP_SPEED: float = 5.0  #interpolation speed between anim states
## The imported GroundBreak pose pitches the board ~36 degrees and lifts its
## bone, which would push the tail through the ground. Keep the brake readable
## without letting the visual swing that far.
const BRAKE_BLEND_MIN: float = -0.35
## Small tolerance so the rest pose does not get a permanent vertical offset.
const BOARD_CONTACT_TOLERANCE: float = 0.002
## How fast the contact correction releases when the board leaves the ground.
const BOARD_CONTACT_RELEASE_SPEED: float = 1.5

var anim_blend: Vector2 = Vector2.ZERO  #blendvector for animations

var trick_anim: bool = false  #false if first trick animation is used, true if second
var trick0: AnimationNode
var trick1: AnimationNode

var _board_bone_idx: int = -1
var _board_rest_bone: Transform3D = Transform3D.IDENTITY
var _board_local_aabb: AABB = AABB()
var _board_mesh_transform: Transform3D = Transform3D.IDENTITY
var _board_contact_ready: bool = false
var _board_contact_lift: float = 0.0
var last_visual_target: Vector3 = Vector3.ZERO


func _ready() -> void:
	# Run after AnimationTree so the visual sync sees the current skeleton pose.
	process_priority = 100
	# The visual is driven from the body's interpolated transform every process
	# frame. Letting the engine interpolate the visual again adds a one-frame lag.
	Char.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	skeleton_3d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_setup_board_contact()


func init(is_playing: bool) -> void:
	reset()
	skeleton_3d.show_rest_only = false
	_setup_board_contact()
	var playback: AnimationNodeStateMachinePlayback = anim_tree.get("parameters/playback")
	playback.start("Start")
	trick0 = anim_tree.tree_root.get_node("Trick0")
	trick1 = anim_tree.tree_root.get_node("Trick1")
	if !is_playing:
		anim_tree.set("parameters/conditions/is_setup", true)


func _process(delta: float) -> void:
	var _input = Char_Input.input
	anim_blend = anim_blend.lerp(Vector2(_input.x, _input.y), delta * ANIM_INTERP_SPEED)
	anim_blend.x = clampf(anim_blend.x, -1.0, 1.0)
	anim_blend.y = clampf(anim_blend.y, BRAKE_BLEND_MIN, 1.0)
	_sync_visual(delta)


func reset():
	anim_tree.set("parameters/conditions/is_setup", false)
	anim_tree.set("parameters/conditions/is_riding", false)
	anim_tree.set("parameters/conditions/is_stopped", false)
	anim_tree.set("parameters/conditions/is_trick0", false)
	anim_tree.set("parameters/conditions/is_trick1", false)


func set_vis_balance(state: int, balance_angle: float) -> void:
	if state == 0:
		var current_rotation = skeleton_3d.rotation
		skeleton_3d.rotation = Vector3(current_rotation.x, current_rotation.y, -balance_angle * 0.5)
	elif state == 1:
		var current_rotation = skeleton_3d.rotation
		skeleton_3d.rotation = Vector3(-balance_angle * 0.5, current_rotation.y, current_rotation.z)
	else:
		skeleton_3d.rotation = Vector3(0, 0, 0)


func reset_vis_balance() -> void:
	skeleton_3d.rotation = Vector3(0, 0, 0)


func _sync_visual(delta: float) -> void:
	if char_controller == null:
		return
	# The camera follows the body's interpolated transform. Keep the board on
	# the same clock instead of overwriting it with the raw physics position.
	var target := char_controller.get_global_transform_interpolated()
	Char.global_transform = target
	_apply_board_contact(delta, target)
	# Final position applied this frame, after contact compensation. Tests use it
	# to verify the visual stays on the interpolated clock without sampling the
	# interpolated transform again a frame later.
	last_visual_target = Char.global_position


func _apply_board_contact(delta: float, target: Transform3D) -> void:
	if not _board_contact_ready:
		_board_contact_lift = 0.0
		return

	var state_name := ""
	if char_controller.Char_Statemachine.current_state != null:
		state_name = String(char_controller.Char_Statemachine.current_state.name)
	var on_ground := (
		char_controller.is_on_floor()
		and state_name in ["Player_Ground", "Player_Reset", "Player_Setup"]
	)
	if not on_ground:
		_board_contact_lift = move_toward(
			_board_contact_lift, 0.0, BOARD_CONTACT_RELEASE_SPEED * delta
		)
		return

	var up := char_controller.up_direction
	if up.length_squared() < 0.5:
		up = Vector3.UP
	else:
		up = up.normalized()

	var corners := get_board_world_corners()
	if corners.is_empty():
		return

	var min_dot := INF
	for corner in corners:
		min_dot = minf(min_dot, (corner - target.origin).dot(up))

	var target_lift := maxf(0.0, -min_dot - BOARD_CONTACT_TOLERANCE)
	if target_lift > _board_contact_lift:
		_board_contact_lift = target_lift
	else:
		_board_contact_lift = move_toward(
			_board_contact_lift, target_lift, BOARD_CONTACT_RELEASE_SPEED * delta
		)

	if _board_contact_lift > 0.0001:
		Char.global_position += up * _board_contact_lift


func get_board_world_corners() -> Array[Vector3]:
	var corners: Array[Vector3] = []
	if not _board_contact_ready:
		return corners
	var current_bone := skeleton_3d.get_bone_global_pose(_board_bone_idx)
	var bone_delta := current_bone * _board_rest_bone.affine_inverse()
	for i in 8:
		var local_point := _board_mesh_transform * _board_local_aabb.get_endpoint(i)
		corners.append(skeleton_3d.global_transform * (bone_delta * local_point))
	return corners


func get_board_world_aabb() -> AABB:
	var corners := get_board_world_corners()
	if corners.is_empty():
		return AABB()
	var lo := corners[0]
	var hi := corners[0]
	for corner in corners:
		lo = Vector3(minf(lo.x, corner.x), minf(lo.y, corner.y), minf(lo.z, corner.z))
		hi = Vector3(maxf(hi.x, corner.x), maxf(hi.y, corner.y), maxf(hi.z, corner.z))
	return AABB(lo, hi - lo)


func _setup_board_contact() -> void:
	if board_mesh() == null:
		return
	_board_bone_idx = skeleton_3d.find_bone("DEF-board")
	if _board_bone_idx < 0:
		return
	_board_rest_bone = skeleton_3d.get_bone_global_rest(_board_bone_idx)
	_board_local_aabb = board_mesh().get_aabb()
	_board_mesh_transform = board_mesh().transform
	_board_contact_ready = true


func board_mesh() -> MeshInstance3D:
	return skeleton_3d.get_node_or_null("char_board") as MeshInstance3D


func reset_vis_transform(_transform: Transform3D) -> void:
	Char.global_transform = _transform
	Char.reset_physics_interpolation()
	_board_contact_lift = 0.0


func animation_handler_ground_pipe(_delta: float, _velocity: Vector3):
	if _velocity.length() > 0.05:
		anim_tree.set("parameters/conditions/is_riding", true)
		anim_tree.set("parameters/conditions/is_stopped", false)
	else:
		anim_tree.set("parameters/conditions/is_riding", false)
		anim_tree.set("parameters/conditions/is_stopped", true)
	anim_tree.set("parameters/Ground/blend_position", anim_blend)
	anim_tree.set("parameters/conditions/is_trick0", false)
	anim_tree.set("parameters/conditions/is_trick1", false)


func set_trick_animation(animation: String) -> void:
	anim_tree.set("parameters/conditions/is_riding", false)
	anim_tree.set("parameters/conditions/is_stopped", false)
	if !trick_anim:
		trick_anim = true
		trick0.animation = animation
		anim_tree.set("parameters/conditions/is_trick0", true)
		anim_tree.set("parameters/conditions/is_trick1", false)
	else:
		trick_anim = false
		trick1.animation = animation
		anim_tree.set("parameters/conditions/is_trick0", false)
		anim_tree.set("parameters/conditions/is_trick1", true)
	print(animation)
