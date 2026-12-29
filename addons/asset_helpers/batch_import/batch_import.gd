@tool
extends RefCounted
## Reads and changes the import settings of many files at once.

const AssetFiles := preload("../common/asset_files.gd")
const OptionsObject := preload("../common/options_object.gd")
const ImportOptionHints := preload("import_option_hints.gd")
const ExternalMaterials := preload("external_materials.gd")

const IMPORTER_TITLES := {
	"scene": "3D Scene",
	"ArrayMesh": "Single Mesh",
	"MeshLibrary": "Mesh Library",
	"animation_library": "Animation Library",
	"wavefront_obj": "OBJ as Mesh",
	"texture": "Texture2D",
	"streamed_texture_2d": "Texture2D Streamed",
	"2d_array_texture": "Texture2DArray",
	"3d_texture": "Texture3D",
	"cubemap_texture": "Cubemap",
	"cubemap_array_texture": "CubemapArray",
	"texture_atlas": "TextureAtlas",
	"bitmap": "BitMap",
	"image": "Image",
	"svg": "DPITexture",
	"font_data_dynamic": "Font",
	"font_data_image": "Image Font",
	"font_data_bmfont": "BMFont",
	"wav": "Audio (WAV)",
	"mp3": "Audio (MP3)",
	"oggvorbisstr": "Audio (Ogg Vorbis)",
	"csv_translation": "CSV Translation",
}

## Importers that can be used for the same files, from Import As in the Import
## dock of Godot 4.8. Texture Atlas is left out: it needs an atlas file per group.
const INTERCHANGEABLE := [
	["scene", "ArrayMesh", "MeshLibrary", "animation_library", "wavefront_obj"],
	["texture", "streamed_texture_2d", "2d_array_texture", "3d_texture", "cubemap_texture",
		"cubemap_array_texture", "bitmap", "image", "svg", "font_data_image"],
]
## Importers that only work for one file type.
const REQUIRED_EXTENSIONS := {
	"wavefront_obj": "obj",
	"svg": "svg",
}


## Returns importer name -> PackedStringArray of files, for everything in the
## given folders that has import settings.
static func group_by_importer(paths: PackedStringArray) -> Dictionary:
	var groups := {}
	for path in AssetFiles.collect(paths):
		var config := AssetFiles.load_import_config(path)
		if config == null:
			continue
		var importer := AssetFiles.get_importer(config)
		# Files set to "Keep File" or "Skip File" are not imported.
		if importer in ["", "keep", "skip"]:
			continue
		var files: PackedStringArray = groups.get(importer, PackedStringArray())
		files.append(path)
		groups[importer] = files
	return groups


static func get_group_title(importer: String, files: PackedStringArray) -> String:
	var extensions := {}
	for path in files:
		extensions[path.get_extension().to_lower()] = true
	return "%s - %s (%d)" % [
		IMPORTER_TITLES.get(importer, importer), ", ".join(extensions.keys()), files.size()]


## Returns the importers that all files can use, including the current one.
static func get_available_importers(importer: String, files: PackedStringArray) -> PackedStringArray:
	for family: Array in INTERCHANGEABLE:
		if importer not in family:
			continue
		return PackedStringArray(family.filter(func(name: String) -> bool:
			var extension: String = REQUIRED_EXTENSIONS.get(name, "")
			return not extension or Array(files).all(func(path: String) -> bool:
				return path.get_extension().to_lower() == extension)))
	return PackedStringArray([importer])


## Returns {"options": OptionsObject, "mixed": names of options that differ
## between the files}. Each option starts with its most common value.
static func read_options(importer: String, files: PackedStringArray) -> Dictionary:
	var counts := {}  # Option -> {value as text -> [count, value]}
	for path in files:
		var config := AssetFiles.load_import_config(path)
		if config == null or not config.has_section("params"):
			continue
		for name in config.get_section_keys("params"):
			# Internal data, such as the per-mesh settings of a scene.
			if name.begins_with("_") or not ImportOptionHints.is_used(importer, name):
				continue
			var value: Variant = config.get_value("params", name)
			var values: Dictionary = counts.get_or_add(name, {})
			var entry: Array = values.get_or_add(var_to_str(value), [0, value])
			entry[0] += 1

	var options := OptionsObject.new()
	var mixed := PackedStringArray()
	for name: String in counts:
		var best := [0, null]
		for entry: Array in counts[name].values():
			if entry[0] > best[0]:
				best = entry
		if counts[name].size() > 1:
			mixed.append(name)
		var hint := ImportOptionHints.find(importer, name)
		if hint.is_empty():
			if best[1] != null:
				options.add_option(name, best[1], typeof(best[1]))
		else:
			options.add_option(name, best[1], hint[0], hint[1], hint[2])
	mixed.append_array(ExternalMaterials.add_options(options, importer, files))
	return {"options": options, "mixed": mixed}


## Writes the values to the import settings of all files and reimports them.
## Other settings of the files stay as they are. Returns the files that failed.
## The editor plugin is needed to replace materials.
static func apply(files: PackedStringArray, importer: String, values: Dictionary, plugin: EditorPlugin) -> PackedStringArray:
	values = values.duplicate()
	var slots := ExternalMaterials.take_slots(values)
	var failed := PackedStringArray()
	var to_reimport := PackedStringArray()
	for path in files:
		var config := AssetFiles.load_import_config(path)
		if config == null:
			failed.append(path)
			continue
		for name: String in values:
			config.set_value("params", name, values[name])
		if ExternalMaterials.would_overwrite(config, slots):
			push_error("Asset Helpers: %s was skipped. Godot would overwrite the external material, because Materials > Extract is set to Extract and Overwrite." % path)
			failed.append(path)
			continue
		if not values.is_empty() and config.save(path + ".import") != OK:
			failed.append(path)
			continue
		to_reimport.append(path)
	if not to_reimport.is_empty():
		var materials_plugin: ExternalMaterials
		if slots:
			materials_plugin = ExternalMaterials.new(importer, slots)
			plugin.add_scene_post_import_plugin(materials_plugin)
		EditorInterface.get_resource_filesystem().reimport_files(to_reimport)
		if materials_plugin:
			plugin.remove_scene_post_import_plugin(materials_plugin)
	for path in to_reimport:
		if not AssetFiles.is_import_valid(path):
			failed.append(path)
	return failed
