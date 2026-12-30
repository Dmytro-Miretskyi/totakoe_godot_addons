@tool
extends RefCounted
## Finds models in folders and creates or updates their scenes with a preset.

const AssetFiles := preload("../common/asset_files.gd")
const ScenePreset := preload("scene_preset.gd")

const MODEL_EXTENSIONS: PackedStringArray = ["glb", "gltf", "fbx"]


## The models of a scene.
class Asset:
	var name: String
	## Model name (file name without extension) -> path
	var model_paths: Dictionary
	var scene_path: String
	## True if the import type of a model has to be changed.
	var switches_importer: bool
	var scene_exists: bool
	## Why the scene cannot be built. Empty if it can.
	var skip_reason: String
	## What the user should know before building.
	var warning: String
	## Which models are used, if that is not obvious.
	var note: String


static func load_presets() -> Array[ScenePreset]:
	var presets: Array[ScenePreset] = []
	var folder: String = (ScenePreset as Script).resource_path.get_base_dir().path_join("presets")
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() != "gd":
			continue
		var script := load(folder.path_join(file)) as GDScript
		var preset: ScenePreset = null
		if script and script.can_instantiate():
			preset = script.new() as ScenePreset
		if preset:
			presets.append(preset)
		else:
			push_error("Asset Helpers: %s is not a scene preset." % file)
	return presets


## Finds the models for a preset. A model must be in a folder of the same name,
## name/name.glb, unless the preset uses whole folders.
## The scene goes next to that folder: name.tscn.
static func find_assets(paths: PackedStringArray, preset: ScenePreset, options: Dictionary) -> Array[Asset]:
	var by_scene := {}
	var files := _collect_source_folders(paths) if preset.uses_folders() else AssetFiles.collect(paths)
	for path in files:
		var folder := path.get_base_dir()
		var name := path.get_file().get_basename()
		if not _is_model(path) or (not preset.uses_folders() and folder.get_file() != name):
			continue
		var scene_path := folder.get_base_dir().path_join(folder.get_file() + ".tscn")
		var asset: Asset = by_scene.get(scene_path)
		if asset == null:
			asset = Asset.new()
			asset.name = folder.get_file()
			asset.scene_path = scene_path
			asset.scene_exists = FileAccess.file_exists(scene_path)
			by_scene[scene_path] = asset
		var other: String = asset.model_paths.get(name, "")
		if other:
			# The same model in several formats.
			var is_better := _get_rank(path) < _get_rank(other)
			asset.warning = _join(asset.warning,
					"%s is ignored" % (other if is_better else path).get_file())
			if not is_better:
				continue
		asset.model_paths[name] = path

	var assets: Array[Asset] = []
	assets.assign(by_scene.values())
	var to_switch := {}
	for asset in assets:
		_select_models(asset, preset, options)
		if not asset.skip_reason:
			_check_asset(asset, preset, options)
		if asset.skip_reason or preset.get_importer() == "scene":
			continue
		for path: String in asset.model_paths.values():
			if AssetFiles.get_importer(AssetFiles.load_import_config(path)) == "scene":
				to_switch[path] = asset
	if to_switch:
		_check_users(to_switch)
	return assets


static func _is_model(path: String) -> bool:
	return path.get_extension().to_lower() in MODEL_EXTENSIONS


static func _get_rank(path: String) -> int:
	return MODEL_EXTENSIONS.find(path.get_extension().to_lower())


## Returns the models of the topmost folders that contain any. Folders inside of
## those are not searched.
static func _collect_source_folders(paths: PackedStringArray) -> PackedStringArray:
	var found := {}
	for path in paths:
		if path.ends_with("/"):
			var dir := EditorInterface.get_resource_filesystem().get_filesystem_path(path)
			if dir:
				_collect_source_folder(dir, found)
	return PackedStringArray(found.keys())


static func _collect_source_folder(dir: EditorFileSystemDirectory, found: Dictionary) -> void:
	var is_source := false
	# There is no place for a scene next to res://.
	if dir.get_parent():
		for i in dir.get_file_count():
			var path := dir.get_file_path(i)
			if _is_model(path):
				found[path] = true
				is_source = true
	if is_source:
		return
	for i in dir.get_subdir_count():
		_collect_source_folder(dir.get_subdir(i), found)


static func _select_models(asset: Asset, preset: ScenePreset, options: Dictionary) -> void:
	var selection := preset.select_models(PackedStringArray(asset.model_paths.keys()), options)
	asset.skip_reason = selection.get("skip", "")
	asset.warning = _join(asset.warning, selection.get("warning", ""))
	asset.note = selection.get("note", "")
	var names: PackedStringArray = selection.get("names", PackedStringArray())
	for name: String in asset.model_paths.keys():
		if name not in names:
			asset.model_paths.erase(name)


static func _check_asset(asset: Asset, preset: ScenePreset, options: Dictionary) -> void:
	if asset.scene_exists:
		# Not from the cache, which can be older than the file.
		var existing := ResourceLoader.load(
				asset.scene_path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		var existing_root := existing.instantiate() if existing else null
		if existing_root == null:
			asset.skip_reason = "the existing scene could not be loaded"
			return
		var check := preset.check_existing_scene(existing_root, asset.model_paths, options)
		existing_root.free()
		asset.skip_reason = check.get("skip", "")
		asset.warning = _join(asset.warning, check.get("warning", ""))
		if asset.skip_reason:
			return
	for name: String in asset.model_paths:
		var path: String = asset.model_paths[name]
		var result := _check_model(asset, path, preset, options)
		# With several models, say which one is meant.
		var prefix := path.get_file() + ": " if asset.model_paths.size() > 1 else ""
		if result.get("skip", ""):
			asset.skip_reason = prefix + result.skip
			return
		if result.get("warning", ""):
			asset.warning = _join(asset.warning, prefix + result.warning)


## Returns the same as ScenePreset.check_model().
static func _check_model(asset: Asset, path: String, preset: ScenePreset, options: Dictionary) -> Dictionary:
	var config := AssetFiles.load_import_config(path)
	if config == null or not AssetFiles.is_import_valid(path):
		return {"skip": "the model is not imported"}
	var importer := AssetFiles.get_importer(config)
	if importer == preset.get_importer():
		return {}
	asset.switches_importer = true
	if importer != "scene":
		return {}
	var scene := load(path) as PackedScene
	if scene == null:
		return {"skip": "the model could not be loaded"}
	var root := scene.instantiate()
	var result := preset.check_model(root, path.get_file().get_basename(), options)
	root.free()
	return result


## Scenes that instance a model stop working when its importer changes.
static func _check_users(to_switch: Dictionary) -> void:
	var users := AssetFiles.find_users(PackedStringArray(to_switch.keys()), ["tscn", "scn"])
	for path: String in users:
		var asset: Asset = to_switch[path]
		for user: String in users[path]:
			asset.warning = _join(asset.warning, "breaks %s, which uses the model as a scene" % user)


## Creates or updates the scenes. Returns Asset -> result text; failed results
## start with "Error".
static func build(assets: Array, preset: ScenePreset, options: Dictionary) -> Dictionary:
	var results := {}
	var ready := []
	for asset: Asset in assets:
		if _is_open_and_unsaved(asset.scene_path):
			results[asset] = "Error: the scene has unsaved changes, save it first"
		else:
			ready.append(asset)

	var models := PackedStringArray()
	for asset: Asset in ready:
		models.append_array(PackedStringArray(asset.model_paths.values()))
	AssetFiles.switch_importer(models, preset.get_importer(), false)
	for asset: Asset in ready:
		results[asset] = _build_scene(asset, preset, options)
	return results


static func _build_scene(asset: Asset, preset: ScenePreset, options: Dictionary) -> String:
	var models := {}
	for name: String in asset.model_paths:
		var path: String = asset.model_paths[name]
		models[name] = AssetFiles.load_imported(path, preset.get_importer())
		if models[name] == null:
			return "Error: %s could not be imported as needed" % path.get_file()
	var root: Node = null
	if FileAccess.file_exists(asset.scene_path):
		# The cache can be older than the file, for example if another open scene
		# uses this one. Saving that version would undo later changes.
		var old_scene := ResourceLoader.load(
				asset.scene_path, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
		if old_scene:
			root = old_scene.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
		if root == null:
			return "Error: the existing scene could not be loaded"
	var is_new := root == null

	var result := preset.build(root, asset.name, models, options)
	if result.has("error"):
		if root:
			root.free()
		return "Error: " + result.error
	root = result.root
	if not result.changed:
		root.free()
		return "Up to date"
	var scene := PackedScene.new()
	var error := scene.pack(root)
	root.free()
	if error == OK:
		error = ResourceSaver.save(scene, asset.scene_path)
	if error != OK:
		return "Error: could not save the scene (%s)" % error_string(error)
	EditorInterface.get_resource_filesystem().update_file(asset.scene_path)
	if asset.scene_path in EditorInterface.get_open_scenes():
		EditorInterface.reload_scene_from_path(asset.scene_path)
	return "Created" if is_new else "Updated"


static func _is_open_and_unsaved(path: String) -> bool:
	return path in EditorInterface.get_open_scenes() and path in EditorInterface.get_unsaved_scenes()


static func _join(a: String, b: String) -> String:
	return a + "; " + b if a and b else a + b
