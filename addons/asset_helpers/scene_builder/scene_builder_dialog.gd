@tool
extends ConfirmationDialog

const AssetFiles := preload("../common/asset_files.gd")
const FileTree := preload("../common/file_tree.gd")
const OptionsObject := preload("../common/options_object.gd")
const SceneBuilder := preload("scene_builder.gd")
const ScenePreset := preload("scene_preset.gd")

var _paths: PackedStringArray
var _presets: Array[ScenePreset] = []
var _options: OptionsObject

var _preset_button: OptionButton
var _description_label: Label
var _inspector: EditorInspector
var _file_tree: FileTree
var _status_label: Label
var _refresh_timer: Timer


func _init() -> void:
	title = "Create Scenes from Preset"
	cancel_button_text = "Close"
	dialog_hide_on_ok = false
	visible = false

	var root := VBoxContainer.new()
	add_child(root)

	var preset_row := HBoxContainer.new()
	root.add_child(preset_row)
	var preset_label := Label.new()
	preset_label.text = "Preset"
	preset_row.add_child(preset_label)
	_preset_button = OptionButton.new()
	_preset_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset_button.item_selected.connect(func(_index: int) -> void: _show_preset())
	preset_row.add_child(_preset_button)

	# Without a width, wrapped text makes the window very tall at first.
	_description_label = Label.new()
	_description_label.custom_minimum_size = Vector2(600, 0)
	_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_description_label)
	_inspector = EditorInspector.new()
	_inspector.custom_minimum_size = Vector2(0, 120)
	root.add_child(_inspector)

	_file_tree = FileTree.new()
	_file_tree.columns = 2
	_file_tree.column_titles_visible = true
	_file_tree.set_column_title(0, "Scene")
	_file_tree.set_column_title(1, "Status")
	_file_tree.set_column_expand_ratio(1, 2)
	_file_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_file_tree.checked_changed.connect(_update_state)
	root.add_child(_file_tree.create_selection_buttons())
	root.add_child(_file_tree)

	_status_label = Label.new()
	_status_label.custom_minimum_size = Vector2(600, 0)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status_label)

	# Waits until the user has stopped typing.
	_refresh_timer = Timer.new()
	_refresh_timer.one_shot = true
	_refresh_timer.wait_time = 0.4
	_refresh_timer.timeout.connect(_show_assets)
	add_child(_refresh_timer)

	confirmed.connect(_on_confirmed)


func open(paths: PackedStringArray) -> void:
	if not await AssetFiles.wait_until_idle():
		return
	_paths = paths
	_presets = SceneBuilder.load_presets()
	var selected := maxi(_preset_button.selected, 0)
	_preset_button.clear()
	for preset in _presets:
		_preset_button.add_item(preset.get_title())
	if selected < _presets.size():
		_preset_button.select(selected)
	_show_preset()
	_popup()


func _popup() -> void:
	popup_centered_clamped(Vector2i(Vector2(900, 600) * EditorInterface.get_editor_scale()), 0.9)


func _get_preset() -> ScenePreset:
	return _presets[_preset_button.selected]


func _show_preset() -> void:
	_options = OptionsObject.new()
	if _presets:
		var preset := _get_preset()
		_description_label.text = preset.get_description()
		preset.add_options(_options)
	_options.value_changed.connect(_on_option_changed)
	_inspector.edit(_options)
	_show_assets()


func _show_assets() -> void:
	_refresh_timer.stop()
	_file_tree.clear_files()
	_status_label.text = ""
	if _presets:
		var preset := _get_preset()
		var assets := SceneBuilder.find_assets(_paths, preset, _options.get_values())
		for asset in assets:
			_add_asset(asset)
		if assets.is_empty():
			_status_label.text = "No folders with models (.glb, .gltf or .fbx) found." if preset.uses_folders() \
					else "No models found. A model must be in a folder of the same name: name/name.glb or name/name.fbx."
	_update_state()


func _on_option_changed(option: String) -> void:
	if _get_preset().affects_models(option):
		_refresh_timer.start()
		_update_state()


func _add_asset(asset: SceneBuilder.Asset) -> void:
	# Rows with a warning are off until the user has read it.
	var item := _file_tree.add_file(
			asset.scene_path, asset, asset.warning.is_empty(), asset.skip_reason.is_empty())
	var status := "Update" if asset.scene_exists else "Create"
	if asset.skip_reason:
		status = "Skipped: " + asset.skip_reason
	else:
		if asset.note:
			status += " from " + asset.note
		if asset.switches_importer:
			status += ", changes model import"
		if asset.warning:
			status += ". Warning: " + asset.warning
			item.set_custom_color(1, get_theme_color("warning_color", "Editor"))
	_set_status(item, status)


func _set_status(item: TreeItem, status: String) -> void:
	item.set_text(1, status)
	item.set_tooltip_text(1, status)


func _update_state() -> void:
	var count := _file_tree.get_checked().size()
	# The list does not match the options until it is refreshed.
	get_ok_button().disabled = count == 0 or not _refresh_timer.is_stopped()
	ok_button_text = "Create or Update Scenes (%d)" % count


func _on_confirmed() -> void:
	var busy := AssetFiles.get_busy_reason()
	if busy:
		_status_label.text = busy
		return
	# Godot shows its own progress window during the import. It reports an error if
	# this one was closed in the same frame.
	hide()
	await get_tree().process_frame
	await get_tree().process_frame
	var results := SceneBuilder.build(_file_tree.get_checked(), _get_preset(), _options.get_values())
	var error_count := 0
	for item in _file_tree.get_root().get_children():
		var asset: SceneBuilder.Asset = item.get_metadata(0)
		if not results.has(asset):
			continue
		var result: String = results[asset]
		var is_error := result.begins_with("Error")
		_set_status(item, result)
		item.clear_custom_color(1)
		if is_error:
			error_count += 1
			item.set_custom_color(1, get_theme_color("error_color", "Editor"))
			push_error("Asset Helpers: %s: %s" % [asset.scene_path, result])
		item.set_checked(0, is_error)
	_status_label.text = "Done: %d scenes, %d errors." % [results.size() - error_count, error_count]
	_update_state()
	_popup()
