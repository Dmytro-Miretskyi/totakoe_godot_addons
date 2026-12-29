@tool
extends RefCounted
## Finds files in the project and reads their .import files.


## Returns all files in the given folders and their subfolders. Files in the
## list are returned as they are.
static func collect(paths: PackedStringArray) -> PackedStringArray:
	var found := {}
	for path in paths:
		if not path.ends_with("/"):
			found[path] = true
			continue
		var dir := EditorInterface.get_resource_filesystem().get_filesystem_path(path)
		if dir:
			_collect_dir(dir, found)
	return PackedStringArray(found.keys())


static func _collect_dir(dir: EditorFileSystemDirectory, found: Dictionary) -> void:
	for i in dir.get_file_count():
		found[dir.get_file_path(i)] = true
	for i in dir.get_subdir_count():
		_collect_dir(dir.get_subdir(i), found)


## Returns the import configuration of a file, or null if it is not an imported file.
static func load_import_config(path: String) -> ConfigFile:
	var import_path := path + ".import"
	if not FileAccess.file_exists(import_path):
		return null
	var config := ConfigFile.new()
	return config if config.load(import_path) == OK else null


static func get_importer(config: ConfigFile) -> String:
	return config.get_value("remap", "importer", "")


## Returns false if the last import of the file failed.
static func is_import_valid(path: String) -> bool:
	var config := load_import_config(path)
	return config != null and config.get_value("remap", "valid", true)


## Waits until Godot has finished scanning and importing, since the list of
## files is incomplete before that. Returns false if it takes too long.
static func wait_until_idle() -> bool:
	var tree := EditorInterface.get_base_control().get_tree()
	var deadline := Time.get_ticks_msec() + 30000
	while get_busy_reason():
		if Time.get_ticks_msec() > deadline:
			push_warning("Asset Helpers: " + get_busy_reason())
			return false
		await tree.process_frame
	return true


## Returns why the tools cannot run right now, or an empty string.
static func get_busy_reason() -> String:
	var file_system := EditorInterface.get_resource_filesystem()
	if file_system.is_scanning() or file_system.is_importing():
		return "Godot is still scanning or importing files. Try again when it is done."
	return ""
