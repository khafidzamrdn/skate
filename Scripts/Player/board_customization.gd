class_name BoardCustomization
extends Node

## Applies board-only colors and deck decals. There are no humanoid meshes or
## clothing materials in this project anymore.

@onready
var board_mesh: MeshInstance3D = $"../../Character_Visual/Char_Skeleton/Skeleton3D/char_board"


func _ready() -> void:
	_connect_signals()
	_update_from_data()


func _connect_signals() -> void:
	if not CustomizationManager.instance.color_updated.is_connected(_on_color_updated):
		CustomizationManager.instance.color_updated.connect(_on_color_updated)
	if not CustomizationManager.instance.decal_updated.is_connected(_on_decal_updated):
		CustomizationManager.instance.decal_updated.connect(_on_decal_updated)
	if not CustomizationManager.instance.board_reset.is_connected(_on_board_reset):
		CustomizationManager.instance.board_reset.connect(_on_board_reset)


func _on_color_updated(sub: String, color: Color) -> void:
	match sub:
		"wheels":
			_update_color(board_mesh, "wheels_color", color)
		"accent":
			_update_color(board_mesh, "accent_color", color)
		"metal":
			_update_color(board_mesh, "metal_color", color)


func _on_decal_updated(index: int) -> void:
	_update_board_decal(index)


func _on_board_reset() -> void:
	_update_from_data()


func _update_from_data() -> void:
	var data: BoardData = CustomizationManager.instance.board_data
	_update_color(board_mesh, "wheels_color", data.board_wheels_color)
	_update_color(board_mesh, "accent_color", data.board_accent_color)
	_update_color(board_mesh, "metal_color", data.board_metal_color)
	_update_board_decal(data.board_decal)


func _update_board_decal(index: int) -> void:
	_update_decal(
		board_mesh,
		"decal",
		CustomizationManager.instance.board_decals[index],
	)


func _update_color(mesh: MeshInstance3D, param: String, color: Color) -> void:
	if not mesh:
		push_error(str(mesh) + " is not assigned")
		return
	var material := mesh.get_active_material(0)
	if not material:
		push_error("No material found on " + str(mesh))
		return
	if material is ShaderMaterial:
		material.set_shader_parameter(param, color)
	else:
		push_error("Unsupported material type: " + str(material.get_class()))


func _update_decal(
	mesh: MeshInstance3D,
	param: String,
	decal: CompressedTexture2D,
) -> void:
	if not mesh:
		push_error(str(mesh) + " is not assigned")
		return
	var material := mesh.get_active_material(0)
	if not material:
		push_error("No material found on " + str(mesh))
		return
	if material is ShaderMaterial:
		material.set_shader_parameter(param, decal)
	else:
		push_error("Unsupported material type: " + str(material.get_class()))
