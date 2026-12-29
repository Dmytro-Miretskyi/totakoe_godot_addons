@tool
extends RefCounted
## Finds models in folders and creates or updates their scenes with a preset.

const AssetFiles := preload("../common/asset_files.gd")
const ScenePreset := preload("scene_preset.gd")

const MODEL_EXTENSIONS: PackedStringArray = ["glb", "gltf", "fbx"]


## A model and the scene that belongs to it.
class Asset:
	var name: String
	var model_path: String
	var scene_path: String
	var importer: String
	var scene_exists: bool
	## Why the scene cannot be built. Empty if it can.
	var skip_reason: String
	## What the user should know before building.
	var warning: String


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


## Finds models that are in a folder of the same name: name/name.glb.
## The scene goes next to that folder: name.tscn.
static func find_assets(paths: PackedStringArray, preset: ScenePreset) -> Array[Asset]:
	var by_scene := {}
	for path in AssetFiles.collect(paths):
		var extension := path.get_extension().to_lower()
		var folder := path.get_base_dir()
		var name := path.get_file().get_basename()
		if extension not in MODEL_EXTENSIONS or folder.get_file() != name:
			continue
		var asset := Asset.new()
		asset.name = name
		asset.model_path = path
		asset.scene_path = folder.get_base_dir().path_join(name + ".tscn")
		asset.scene_exists = FileAccess.file_exists(asset.scene_path)
		var rank := MODEL_EXTENSIONS.find(extension)
		var other: Asset = by_scene.get(asset.scene_path)
		if other:
			# The same model in several formats.
			var other_rank := MODEL_EXTENSIONS.find(other.model_path.get_extension().to_lower())
			var best := asset if rank < other_rank else other
			var unused := other if rank < other_rank else asset
			best.warning = _join(best.warning, "%s is ignored" % unused.model_path.get_file())
			by_scene[asset.scene_path] = best
		else:
			by_scene[asset.scene_path] = asset

	var assets: Array[Asset] = []
	assets.assign(by_scene.values())
	var to_switch := {}
	for asset in assets:
		_check_asset(asset, preset)
		if asset.importer == "scene" and preset.get_importer() != "scene" and not asset.skip_reason:
			to_switch[asset.model_path] = asset
	if to_switch:
		_check_users(to_switch)
	return assets


static func _check_asset(asset: Asset, preset: ScenePreset) -> void:
	var config := AssetFiles.load_import_config(asset.model_path)
	if config == null or not AssetFiles.is_import_valid(asset.model_path):
		asset.skip_reason = "the model is not imported"
		return
	asset.importer = AssetFiles.get_importer(config)
	if asset.scene_exists:
		var existing := load(asset.scene_path) as PackedScene
		var existing_root := existing.instantiate() if existing else null
		if existing_root == null:
			asset.skip_reason = "the existing scene could not be loaded"
			return
		asset.skip_reason = preset.check_existing_scene(existing_root)
		existing_root.free()
		if asset.skip_reason:
			return
	if asset.importer == preset.get_importer() or asset.importer != "scene":
		return
	var scene := load(asset.model_path) as PackedScene
	if scene == null:
		asset.skip_reason = "the model could not be loaded"
		return
	var root := scene.instantiate()
	var result := preset.check_model(root)
	root.free()
	asset.skip_reason = result.get("skip", "")
	asset.warning = _join(asset.warning, result.get("warning", ""))


## Scenes that instance a model stop working when its importer changes.
static func _check_users(to_switch: Dictionary) -> void:
	var file_system := EditorInterface.get_resource_filesystem()
	for path in AssetFiles.collect(["res://"]):
		if file_system.get_file_type(path) != "PackedScene" or path.get_extension() not in ["tscn", "scn"]:
			continue
		for dependency in ResourceLoader.get_dependencies(path):
			# "uid://...::type::res://..." or just a path.
			var asset: Asset = to_switch.get(dependency.get_slice("::", dependency.get_slice_count("::") - 1))
			if asset:
				asset.warning = _join(asset.warning, "breaks %s, which uses the model as a scene" % path)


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

	_switch_importer(ready, preset.get_importer())
	for asset: Asset in ready:
		results[asset] = _build_scene(asset, preset, options)
	return results


static func _build_scene(asset: Asset, preset: ScenePreset, options: Dictionary) -> String:
	var model := _load_model(asset.model_path, preset.get_importer())
	if model == null:
		return "Error: the model could not be imported as needed"
	var root: Node = null
	if FileAccess.file_exists(asset.scene_path):
		var old_scene := load(asset.scene_path) as PackedScene
		if old_scene:
			root = old_scene.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
		if root == null:
			return "Error: the existing scene could not be loaded"
	var is_new := root == null

	var result := preset.build(root, asset.name, model, options)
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


static func _switch_importer(assets: Array, importer: String) -> void:
	var originals := {}
	for asset: Asset in assets:
		var config := AssetFiles.load_import_config(asset.model_path)
		if config == null or AssetFiles.get_importer(config) == importer:
			continue
		var import_path := asset.model_path + ".import"
		var original := FileAccess.get_file_as_bytes(import_path)
		config.set_value("remap", "importer", importer)
		if config.save(import_path) == OK:
			originals[asset.model_path] = original
	if originals.is_empty():
		return
	var file_system := EditorInterface.get_resource_filesystem()
	file_system.reimport_files(PackedStringArray(originals.keys()))

	# Undo the change where it did not work, for example in a Godot version
	# without this importer.
	var failed := PackedStringArray()
	for path: String in originals:
		if _load_model(path, importer) == null:
			var file := FileAccess.open(path + ".import", FileAccess.WRITE)
			if file:
				file.store_buffer(originals[path])
				file.close()
				failed.append(path)
	if failed:
		file_system.reimport_files(failed)


## Returns the model, or null if it is not what the importer should produce.
static func _load_model(path: String, importer: String) -> Resource:
	if not AssetFiles.is_import_valid(path):
		return null
	var model := load(path)
	if _is_model_type(model, importer):
		return model
	# If something still uses the model from before the importer was switched,
	# load() returns that one.
	model = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not _is_model_type(model, importer):
		return null
	model.take_over_path(path)
	return model


static func _is_model_type(model: Resource, importer: String) -> bool:
	match importer:
		"scene":
			return model is PackedScene
		"ArrayMesh":
			return model is Mesh
	return model != null


static func _is_open_and_unsaved(path: String) -> bool:
	return path in EditorInterface.get_open_scenes() and path in EditorInterface.get_unsaved_scenes()


static func _join(a: String, b: String) -> String:
	return a + "; " + b if a and b else a + b
