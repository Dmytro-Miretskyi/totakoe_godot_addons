@tool
extends ConfirmationDialog

const AssetFiles := preload("../common/asset_files.gd")
const OptionRows := preload("../common/option_rows.gd")
const FileTree := preload("../common/file_tree.gd")
const OptionsObject := preload("../common/options_object.gd")
const BatchImport := preload("batch_import.gd")
const ExternalMaterials := preload("external_materials.gd")

## Files that can use an imported file.
const USER_EXTENSIONS: PackedStringArray = ["tscn", "scn", "tres", "res", "material"]

## The plugin that owns this dialog.
var plugin: EditorPlugin

var _paths: PackedStringArray
var _groups := {}
var _options: OptionsObject
## File -> PackedStringArray of files that use it. Filled when Import As is changed.
var _users := {}

var _type_button: OptionButton
var _import_as_button: OptionButton
var _file_tree: FileTree
var _option_rows: OptionRows
var _mixed_label: Label
var _warning_label: Label
var _status_label: Label


func _init() -> void:
	title = "Batch Import Settings"
	ok_button_text = "Reimport"
	cancel_button_text = "Close"
	dialog_hide_on_ok = false
	visible = false

	var root := VBoxContainer.new()
	add_child(root)

	var grid := GridContainer.new()
	grid.columns = 2
	root.add_child(grid)
	_type_button = _add_choice(grid, "Asset Type", _on_type_selected)
	_import_as_button = _add_choice(grid, "Import As", _on_import_as_selected)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(split)
	var files := VBoxContainer.new()
	files.custom_minimum_size = Vector2(320, 0)
	files.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(files)
	_file_tree = FileTree.new()
	_file_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_file_tree.checked_changed.connect(_update_state)
	files.add_child(_file_tree.create_selection_buttons())
	files.add_child(_file_tree)
	_option_rows = OptionRows.new()
	_option_rows.custom_minimum_size = Vector2(480, 0)
	_option_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_option_rows.changed.connect(_update_state)
	split.add_child(_option_rows)

	_mixed_label = _add_note(root)
	_warning_label = _add_note(root)
	_warning_label.theme_type_variation = "HeaderSmall"
	_status_label = Label.new()
	_status_label.custom_minimum_size = Vector2(600, 0)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status_label)

	confirmed.connect(_on_confirmed)


func _add_choice(parent: Control, text: String, on_selected: Callable) -> OptionButton:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	var button := OptionButton.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.item_selected.connect(on_selected)
	parent.add_child(button)
	return button


func _add_note(parent: Control) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Without a width, wrapped text makes the window very tall at first.
	label.custom_minimum_size = Vector2(600, 0)
	label.max_lines_visible = 3
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(label)
	return label


func _set_note(label: Label, text: String) -> void:
	label.text = text
	label.tooltip_text = text
	label.visible = text != ""


func open(paths: PackedStringArray) -> void:
	if not await AssetFiles.wait_until_idle():
		return
	_paths = paths
	_reload("")
	_popup()


func _popup() -> void:
	popup_centered_clamped(Vector2i(Vector2(900, 700) * EditorInterface.get_editor_scale()), 0.9)


func _reload(importer: String) -> void:
	_groups = BatchImport.group_by_importer(_paths)
	_type_button.clear()
	var selected := 0
	for name: String in _groups:
		_type_button.add_item(BatchImport.get_group_title(name, _groups[name]))
		_type_button.set_item_metadata(-1, name)
		if name == importer:
			selected = _type_button.item_count - 1
	_type_button.disabled = _groups.is_empty()
	_status_label.text = "" if _groups else "No imported assets found. Select a folder in the FileSystem dock."
	if _groups:
		_type_button.select(selected)
	_show_type()


func _on_type_selected(_index: int) -> void:
	_status_label.text = ""
	_show_type()


func _on_import_as_selected(_index: int) -> void:
	_status_label.text = ""
	_users = {}
	if _is_switching():
		_users = AssetFiles.find_users(_groups[_type_button.get_selected_metadata()], USER_EXTENSIONS)
	_show_options()


func _is_switching() -> bool:
	return _groups and _import_as_button.get_selected_metadata() != _type_button.get_selected_metadata()


func _show_type() -> void:
	_file_tree.clear_files()
	_import_as_button.clear()
	_users = {}
	if _groups:
		var importer: String = _type_button.get_selected_metadata()
		var files: PackedStringArray = _groups[importer]
		for path in files:
			_file_tree.add_file(path, path)
		for name in BatchImport.get_available_importers(importer, files):
			_import_as_button.add_item(BatchImport.IMPORTER_TITLES.get(name, name))
			_import_as_button.set_item_metadata(-1, name)
			if name == importer:
				_import_as_button.select(_import_as_button.item_count - 1)
	_import_as_button.disabled = _import_as_button.item_count < 2
	_show_options()


func _show_options() -> void:
	_options = null
	var note := ""
	if _is_switching():
		# Godot does not tell scripts which options an importer has.
		note = "The files will start with the default settings of %s. You can change them here after the reimport." % _import_as_button.text
	elif _groups:
		var importer: String = _type_button.get_selected_metadata()
		var files: PackedStringArray = _groups[importer]
		var result := BatchImport.read_options(importer, files)
		_options = result.options
		if result.mixed:
			note = "Files have different values for: " + ", ".join(result.mixed)
	_set_note(_mixed_label, note)
	_option_rows.edit(_options)
	_update_state()


func _update_state() -> void:
	var file_count := _file_tree.get_checked().size()
	var change_count := _options.get_checked_count() if _options else 0
	var problem := ExternalMaterials.get_problem(_options.get_checked_values()) if _options else ""
	get_ok_button().disabled = file_count == 0 or problem != ""
	_set_note(_warning_label, problem if problem else _get_users_warning())
	if _is_switching():
		ok_button_text = "Reimport Files (%d) as %s" % [file_count, _import_as_button.text]
	elif change_count:
		ok_button_text = "Apply Changes (%d) and Reimport Files (%d)" % [change_count, file_count]
	else:
		ok_button_text = "Reimport Files (%d)" % file_count


func _get_users_warning() -> String:
	var users := {}
	for path: String in _file_tree.get_checked():
		for user: String in _users.get(path, PackedStringArray()):
			users[user] = true
	if users.is_empty():
		return ""
	return "Used by %d files, which may break: %s" % [users.size(), ", ".join(users.keys())]


func _on_confirmed() -> void:
	var busy := AssetFiles.get_busy_reason()
	if busy:
		_status_label.text = busy
		return
	var importer: String = _import_as_button.get_selected_metadata()
	var switching := _is_switching()
	var files := PackedStringArray(_file_tree.get_checked())
	# Godot shows its own progress window during the import. It reports an error if
	# this one was closed in the same frame.
	hide()
	await get_tree().process_frame
	await get_tree().process_frame
	var failed: PackedStringArray
	if switching:
		failed = AssetFiles.switch_importer(files, importer, true)
	else:
		failed = BatchImport.apply(files, importer, _options.get_checked_values(), plugin)
	_reload(importer)
	_popup()
	_status_label.text = "Reimported %d files." % (files.size() - failed.size())
	if switching and Array(files).any(AssetFiles.is_outdated):
		_status_label.text += " Restart the editor: open scenes still use the old version of some files."
	if failed:
		_status_label.text += " Failed: %d, see the Output panel." % failed.size()
		for path in failed:
			push_error("Asset Helpers: could not reimport " + path)
