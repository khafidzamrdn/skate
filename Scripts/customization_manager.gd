extends Node

# `CustomizationManager` is an autoload singleton (see project.godot). It now
# stores board-only data: the rider was removed from the game entirely.

signal color_updated(sub: String, color: Color)
signal decal_updated(index: int)
signal board_reset

var instance: Node

var board_data: BoardData

var board_decals = [
	preload("res://Assets/Characters/Textures/Decals/T_decal_empty.png"),
	preload("res://Assets/Characters/Textures/Decals/T_skateboard_deck.jpg"),
	preload("res://Assets/Characters/Textures/Decals/T_skateboard_deck_cat.jpg"),
]


func _ready() -> void:
	instance = self
	board_data = BoardData.new()


func reset_board() -> void:
	board_data = BoardData.new()
	board_reset.emit()


func update_color(sub: String, color: Color) -> void:
	match sub:
		"wheels":
			board_data.board_wheels_color = color
		"accent":
			board_data.board_accent_color = color
		"metal":
			board_data.board_metal_color = color
	color_updated.emit(sub, color)


func update_decal(index: int) -> void:
	board_data.board_decal = index
	decal_updated.emit(index)
