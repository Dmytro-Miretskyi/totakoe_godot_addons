@tool
extends ConfirmationDialog

## Emitted with the files that the user saw but did not update.
signal skipped(files: Array)

const AssetFiles := preload("../common/asset_files.gd")
const FileTree := preload("../common/file_tree.gd")
const CollisionIndex := preload("collision_index.gd")

var index: CollisionIndex

## Files in the list that still can be updated.
var _pending: Array[CollisionIndex.Outdated] = []
var _message_label: Label
var _file_tree: FileTree
var _selection_buttons: HBoxContainer


func _init() -> void:
	title = "Outdated Collisions"
	dialog_hide_on_ok = false
	visible = false

	var root := VBoxContainer.new()
	add_child(root)
	# Without a width, wrapped text makes the window very tall at first.
	_message_label = Label.new()
	_message_label.custom_minimum_size = Vector2(500, 0)
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_message_label)

	_file_tree = FileTree.new()
	_file_tree.columns = 2
	_file_tree.column_titles_visible = true
	_file_tree.set_column_title(0, "Collision In")
	_file_tree.set_column_title(1, "Changed Mesh")
	_file_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_file_tree.checked_changed.connect(_update_state)
	_selection_buttons = _file_tree.create_selection_buttons()
	root.add_child(_selection_buttons)
	root.add_child(_file_tree)

	confirmed.connect(_on_confirmed)
	canceled.connect(func() -> void: skipped.emit(_pending))


## already_skipped: file -> state that the user has skipped before.
func open(files: Array[CollisionIndex.Outdated], already_skipped: Dictionary) -> void:
	_pending.clear()
	_file_tree.clear_files()
	for outdated in files:
		var can_update := not outdated.sources.is_empty()
		var item := _file_tree.add_file(outdated.path, outdated,
				already_skipped.get(outdated.path, "") != outdated.state, can_update)
		if can_update:
			_pending.append(outdated)
			_set_status(item, ", ".join(outdated.sources).replace("res://", ""))
		else:
			_set_status(item, "Cannot be checked: " + outdated.problem, "warning_color")
	if _pending:
		_message_label.text = "The meshes of these collision shapes have changed. Update the shapes? If you skip this, you will be asked again when you open the project the next time."
	elif files:
		_message_label.text = "No outdated collision shapes found, but some could not be checked."
	else:
		_message_label.text = "All collision shapes made from meshes are up to date."
	_update_state()
	popup_centered_clamped(Vector2i(Vector2(800, 450) * EditorInterface.get_editor_scale()), 0.9)


func _set_status(item: TreeItem, status: String, color := "") -> void:
	item.set_text(1, status)
	item.set_tooltip_text(1, status)
	if color:
		item.set_custom_color(1, get_theme_color(color, "Editor"))


func _update_state() -> void:
	var count := _file_tree.get_checked().size()
	get_ok_button().disabled = count == 0
	ok_button_text = "Update Collisions (%d)" % count
	cancel_button_text = "Skip" if _pending else "Close"


func _on_confirmed() -> void:
	var busy := AssetFiles.get_busy_reason()
	if busy:
		_message_label.text = busy
		return
	var error_count := 0
	for item in _file_tree.get_root().get_children():
		if not item.is_checked(0):
			continue
		var outdated: CollisionIndex.Outdated = item.get_metadata(0)
		var error := index.update(outdated.path)
		if error:
			error_count += 1
			_set_status(item, "Error: " + error, "error_color")
			push_error("Asset Helpers: %s: %s" % [outdated.path, error])
			continue
		_pending.erase(outdated)
		item.set_checked(0, false)
		item.set_editable(0, false)
		_set_status(item, "Updated")
	_update_state()
	if error_count:
		_message_label.text = "%d files could not be updated." % error_count
		return
	hide()
	skipped.emit(_pending)
