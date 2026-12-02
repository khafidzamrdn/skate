extends SceneTree

## Temporary check: the loading scene must hand off to the main scene.


func _initialize() -> void:
	_run()


func _run() -> void:
	var packed := load("res://scenes/loading.tscn") as PackedScene
	if packed == null:
		printerr("loading scene missing")
		quit(1)
		return
	change_scene_to_packed(packed)
	await process_frame

	for frame in 3600:
		await process_frame
		if current_scene != null and current_scene.name == "Main":
			print("loading switched to Main after ", frame, " frames")
			quit(0)
			return
	printerr("loading did not switch; current=", current_scene.name if current_scene else "<null>")
	quit(1)
