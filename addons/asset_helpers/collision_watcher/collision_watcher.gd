@tool
extends Node
## Looks for outdated collision shapes when the project is opened and after files
## were imported, and asks the user to update them.

const AssetFiles := preload("../common/asset_files.gd")
const CollisionIndex := preload("collision_index.gd")
const CollisionWatcherDialog := preload("collision_watcher_dialog.gd")

## How long a check may block the editor per frame.
const FRAME_BUDGET_MSEC := 10

var _index := CollisionIndex.new()
var _dialog: CollisionWatcherDialog
## File -> state of its meshes that the user did not want to update to. Not saved,
## so the user is asked again when the project is opened the next time.
var _skipped := {}
var _is_running := false
var _is_requested := false
var _is_manual := false


func _ready() -> void:
	_dialog = CollisionWatcherDialog.new()
	_dialog.index = _index
	_dialog.skipped.connect(_on_skipped)
	add_child(_dialog)
	# Command line imports and exports have no one to ask.
	if DisplayServer.get_name() == "headless":
		return
	EditorInterface.get_resource_filesystem().resources_reimported.connect(_on_reimported)
	_request_check()


## Checks everything and always shows the result.
func check_now() -> void:
	_index.forget_all_meshes()
	_is_manual = true
	_request_check()


func _on_reimported(paths: PackedStringArray) -> void:
	_index.forget_meshes(paths)
	_request_check()


func _on_skipped(files: Array) -> void:
	for outdated: CollisionIndex.Outdated in files:
		_skipped[outdated.path] = outdated.state


func _request_check() -> void:
	_is_requested = true
	if _is_running:
		return
	_is_running = true
	while _is_requested:
		# Also lets several imports in a row end in one question.
		await get_tree().create_timer(0.5).timeout
		if not _is_editor_free():
			continue
		_is_requested = false
		var files := await _find_outdated()
		# The files may have changed in the meantime.
		if _is_requested or not _is_editor_free():
			_is_requested = true
			continue
		if _is_manual or files.any(_is_new):
			_dialog.open(files, {} if _is_manual else _skipped)
			_is_manual = false
	_is_running = false


## Only one dialog can be open at a time. The other tools may also be about to
## update the shapes themselves.
func _is_editor_free() -> bool:
	return AssetFiles.get_busy_reason().is_empty() and get_last_exclusive_window() == get_window()


func _find_outdated() -> Array[CollisionIndex.Outdated]:
	var files: Array[CollisionIndex.Outdated] = []
	var start := Time.get_ticks_msec()
	for path in _index.get_candidates():
		if Time.get_ticks_msec() - start > FRAME_BUDGET_MSEC:
			await get_tree().process_frame
			start = Time.get_ticks_msec()
		if _is_requested:
			break
		if not FileAccess.file_exists(path):
			continue
		var outdated := _index.check(path)
		if outdated:
			files.append(outdated)
	return files


func _is_new(outdated: CollisionIndex.Outdated) -> bool:
	return not outdated.sources.is_empty() and _skipped.get(outdated.path, "") != outdated.state
