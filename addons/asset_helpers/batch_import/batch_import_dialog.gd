@tool
extends ConfirmationDialog

const AssetFiles := preload("../common/asset_files.gd")
const OptionRows := preload("../common/option_rows.gd")
const FileTree := preload("../common/file_tree.gd")
const OptionsObject := preload("../common/options_object.gd")
const BatchImport := preload("batch_import.gd")

var _paths: PackedStringArray
var _groups := {}
var _options: OptionsObject

var _type_button: OptionButton
var _file_tree: FileTree
var _option_rows: OptionRows
var _mixed_label: Label
var _status_label: Label


func _init() -> void:
	title = "Batch Import Settings"
	ok_button_text = "Reimport"
	cancel_button_text = "Close"
	dialog_hide_on_ok = false
	visible = false

	var root := VBoxContainer.new()
	add_child(root)

	var type_row := HBoxContainer.new()
	root.add_child(type_row)
	var type_label := Label.new()
	type_label.text = "Asset Type"
	type_row.add_child(type_label)
	_type_button = OptionButton.new()
	_type_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_type_button.item_selected.connect(_on_type_selected)
	type_row.add_child(_type_button)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(split)
	_file_tree = FileTree.new()
	_file_tree.custom_minimum_size = Vector2(320, 0)
	_file_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_tree.checked_changed.connect(_update_state)
	split.add_child(_file_tree)
	_option_rows = OptionRows.new()
	_option_rows.custom_minimum_size = Vector2(480, 0)
	_option_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_option_rows.changed.connect(_update_state)
	split.add_child(_option_rows)

	_mixed_label = Label.new()
	_mixed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Without a width, wrapped text makes the window very tall at first.
	_mixed_label.custom_minimum_size = Vector2(600, 0)
	_mixed_label.max_lines_visible = 3
	_mixed_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mixed_label.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(_mixed_label)
	_status_label = Label.new()
	_status_label.custom_minimum_size = Vector2(600, 0)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status_label)

	confirmed.connect(_on_confirmed)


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


func _show_type() -> void:
	_file_tree.clear_files()
	_options = null
	_mixed_label.text = ""
	if _groups:
		var importer: String = _type_button.get_selected_metadata()
		var files: PackedStringArray = _groups[importer]
		for path in files:
			_file_tree.add_file(path, path)
		var result := BatchImport.read_options(importer, files)
		_options = result.options
		if result.mixed:
			_mixed_label.text = "Files have different values for: " + ", ".join(result.mixed)
	_mixed_label.tooltip_text = _mixed_label.text
	_mixed_label.visible = _mixed_label.text != ""
	_option_rows.edit(_options)
	_update_state()


func _update_state() -> void:
	var file_count := _file_tree.get_checked().size()
	var change_count := _options.get_checked_values().size() if _options else 0
	get_ok_button().disabled = file_count == 0
	if change_count:
		ok_button_text = "Apply Changes (%d) and Reimport Files (%d)" % [change_count, file_count]
	else:
		ok_button_text = "Reimport Files (%d)" % file_count


func _on_confirmed() -> void:
	var busy := AssetFiles.get_busy_reason()
	if busy:
		_status_label.text = busy
		return
	var importer: String = _type_button.get_selected_metadata()
	var files := PackedStringArray(_file_tree.get_checked())
	# Godot shows its own progress window during the import. It reports an error if
	# this one was closed in the same frame.
	hide()
	await get_tree().process_frame
	await get_tree().process_frame
	var failed := BatchImport.apply(files, _options.get_checked_values())
	_reload(importer)
	_popup()
	_status_label.text = "Reimported %d files." % (files.size() - failed.size())
	if failed:
		_status_label.text += " Failed: %d, see the Output panel." % failed.size()
		for path in failed:
			push_error("Asset Helpers: could not reimport " + path)
