@tool
extends RefCounted
## Finds files in the project, reads their .import files and switches importers.

## What the importers of 3D files produce. For other importers, the type that
## Godot wrote to the .import file is used.
const IMPORTED_TYPES := {
	"scene": "PackedScene",
	"ArrayMesh": "Mesh",
	"MeshLibrary": "MeshLibrary",
	"animation_library": "AnimationLibrary",
	"wavefront_obj": "Mesh",
}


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


## Imports the files with another importer. Files where that does not work get
## their old import settings back. Returns the files that failed.
## With reset_options, the options start with the project's defaults for the
## importer. Otherwise, options that both importers have keep their values.
static func switch_importer(paths: PackedStringArray, importer: String, reset_options: bool) -> PackedStringArray:
	var failed := PackedStringArray()
	var originals := {}
	for path in paths:
		var config := load_import_config(path)
		if config == null:
			failed.append(path)
			continue
		if get_importer(config) == importer:
			continue
		var import_path := path + ".import"
		var original := FileAccess.get_file_as_bytes(import_path)
		config.set_value("remap", "importer", importer)
		if reset_options:
			if config.has_section("params"):
				config.erase_section("params")
			# Godot adds the options that are missing here.
			var defaults: Dictionary = ProjectSettings.get_setting("importer_defaults/" + importer, {})
			for name: String in defaults:
				config.set_value("params", name, defaults[name])
		if config.save(import_path) == OK:
			originals[path] = original
		else:
			failed.append(path)
	if originals.is_empty():
		return failed
	var file_system := EditorInterface.get_resource_filesystem()
	file_system.reimport_files(PackedStringArray(originals.keys()))

	# Undo the change where it did not work, for example in a Godot version
	# without this importer.
	var to_restore := PackedStringArray()
	for path: String in originals:
		if load_imported(path, importer) != null:
			continue
		failed.append(path)
		var file := FileAccess.open(path + ".import", FileAccess.WRITE)
		if file:
			file.store_buffer(originals[path])
			file.close()
			to_restore.append(path)
	if to_restore:
		file_system.reimport_files(to_restore)
	return failed


## Returns the imported resource, or null if it is not what the importer should
## produce.
static func load_imported(path: String, importer: String) -> Resource:
	var config := load_import_config(path)
	if config == null or get_importer(config) != importer or not is_import_valid(path):
		return null
	var type := _get_imported_type(config)
	var resource := load(path)
	if resource and resource.is_class(type):
		return resource
	# If something still uses the resource from before the importer was switched,
	# load() returns that one.
	resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if resource == null or not resource.is_class(type):
		return null
	resource.take_over_path(path)
	return resource


static func _get_imported_type(config: ConfigFile) -> String:
	return IMPORTED_TYPES.get(get_importer(config), config.get_value("remap", "type", "Resource"))


## Returns true if the editor still uses the resource from before the importer
## was switched. That happens when an open scene uses it.
static func is_outdated(path: String) -> bool:
	var config := load_import_config(path)
	if config == null or not ResourceLoader.has_cached(path):
		return false
	var resource := load(path)
	return resource != null and not resource.is_class(_get_imported_type(config))


## Returns path -> PackedStringArray of the files in the project that use it.
## Only files with the given extensions are searched.
static func find_users(paths: PackedStringArray, extensions: PackedStringArray) -> Dictionary:
	var users := {}
	for user in collect(["res://"]):
		if user.get_extension().to_lower() not in extensions:
			continue
		for dependency in ResourceLoader.get_dependencies(user):
			# "uid://...::type::res://..." or just a path.
			var path := dependency.get_slice("::", dependency.get_slice_count("::") - 1)
			if path not in paths:
				continue
			var list: PackedStringArray = users.get(path, PackedStringArray())
			if user not in list:
				list.append(user)
			users[path] = list
	return users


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
