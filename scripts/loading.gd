extends Control

## Bootstraps the game: loads the main scene on worker threads and reports
## progress with a long progress bar and a percentage label.

const MAIN_SCENE := "res://scenes/main.tscn"
const MIN_DISPLAY_SECONDS := 0.9

var _progress: Array = []
var _elapsed := 0.0
var _loaded := false
var _switched := false
var _failed := false

@onready var bar: ProgressBar = $Center/Bar
@onready var percent_label: Label = $Center/Percent
@onready var hint_label: Label = $Center/Hint


func _ready() -> void:
	var err := ResourceLoader.load_threaded_request(MAIN_SCENE, "PackedScene", true)
	if err != OK:
		_show_error("Gagal memulai pemuatan (kode %d)." % err)
		return
	_set_progress(0.0)
	hint_label.text = "Menyiapkan Sunset Plaza..."


func _process(delta: float) -> void:
	if _switched or _failed:
		return

	_elapsed += delta

	if _loaded:
		_try_switch()
		return

	var status := ResourceLoader.load_threaded_get_status(MAIN_SCENE, _progress)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var ratio := 0.0
			if not _progress.is_empty():
				ratio = clampf(float(_progress[0]), 0.0, 1.0)
			_set_progress(ratio)
			if ratio < 0.01:
				hint_label.text = "Menyiapkan Sunset Plaza..."
			elif ratio < 0.85:
				hint_label.text = "Memuat papan, skater, dan taman..."
			else:
				hint_label.text = "Menyelesaikan tekstur dan animasi..."
		ResourceLoader.THREAD_LOAD_LOADED:
			_set_progress(1.0)
			hint_label.text = "Siap! Masuk ke Sunset Plaza..."
			_loaded = true
			_try_switch()
		_:
			_show_error("Gagal memuat scene utama (kode %d)." % status)


func _try_switch() -> void:
	if _elapsed < MIN_DISPLAY_SECONDS:
		return

	var packed := ResourceLoader.load_threaded_get(MAIN_SCENE) as PackedScene
	if packed == null:
		_show_error("Scene utama tidak valid.")
		return

	_switched = true
	get_tree().change_scene_to_packed(packed)


func _set_progress(ratio: float) -> void:
	bar.value = ratio * 100.0
	percent_label.text = "%d%%" % roundi(ratio * 100.0)


func _show_error(message: String) -> void:
	_failed = true
	hint_label.text = message
	percent_label.text = "--"
	bar.value = 0.0
