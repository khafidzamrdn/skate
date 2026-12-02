extends Node3D

## Entry point for the Phase 1 prototype. It only wires the showcase camera to
## the skater; gameplay logic will be added in a later phase.

@onready var camera = $TestArena/Camera3D
@onready var skater = $Skater


func _ready() -> void:
	if camera.has_method("set_target"):
		camera.set_target(skater)
