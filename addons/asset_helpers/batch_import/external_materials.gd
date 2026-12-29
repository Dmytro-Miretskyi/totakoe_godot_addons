@tool
extends EditorScenePostImportPlugin
## Replaces the materials of 3D files with external ones, by material slot.
##
## Godot stores external materials by material name (Use External in the Advanced
## Import Settings). The names are only known during an import, so this is added as
## an import plugin while files are reimported. The result is saved in the .import
## files as normal Godot settings, which work without this addon.

const OptionsObject := preload("../common/options_object.gd")

const IMPORTERS: PackedStringArray = ["scene", "ArrayMesh", "MeshLibrary"]
const PREFIX := "external_materials/"
const USE_OPTION := PREFIX + "slot_%d_use_external_material"
const PATH_OPTION := PREFIX + "slot_%d_path"
const EXTRACT_AND_OVERWRITE := 2

var _importer: String
## Slot -> path of the material, or "" to use the material of the model again.
var _slots: Dictionary


func _init(importer := "", slots := {}) -> void:
	_importer = importer
	_slots = slots


## Adds two options for each slot that the files have, with the most common
## values. Returns the names of options that differ between the files.
static func add_options(options: OptionsObject, importer: String, files: PackedStringArray) -> PackedStringArray:
	var mixed := PackedStringArray()
	if importer not in IMPORTERS:
		return mixed
	var slots: Array[Dictionary] = []  # Path of the external material or "" -> count
	for file in files:
		for mesh in _load_meshes(file):
			for slot in mesh.get_surface_count():
				if slot == slots.size():
					slots.append({})
				var path := _get_external_path(mesh.surface_get_material(slot))
				slots[slot][path] = slots[slot].get(path, 0) + 1
	for slot in slots.size():
		var counts := slots[slot]
		var internal_count: int = counts.get("", 0)
		var external_count := 0
		var common_path := ""
		for path: String in counts:
			if path == "":
				continue
			external_count += counts[path]
			if counts[path] > counts.get(common_path, 0) or common_path == "":
				common_path = path
		options.add_option(USE_OPTION % slot, external_count > internal_count, TYPE_BOOL)
		options.add_option(PATH_OPTION % slot, common_path, TYPE_STRING,
				PROPERTY_HINT_FILE, "*.tres,*.res,*.material")
		options.attach(PATH_OPTION % slot, USE_OPTION % slot)
		if counts.size() > 1:
			mixed.append(USE_OPTION % slot)
	return mixed


## Takes the options of this script out of the values. Returns slot -> path, see _slots.
static func take_slots(values: Dictionary) -> Dictionary:
	var slots := {}
	for name: String in values.keys():
		if not name.begins_with(PREFIX):
			continue
		var slot := name.trim_prefix(PREFIX + "slot_").to_int()
		if name == USE_OPTION % slot:
			var path: String = values.get(PATH_OPTION % slot, "")
			slots[slot] = ResourceUID.ensure_path(path) if values[name] else ""
	for name: String in values.keys():
		if name.begins_with(PREFIX):
			values.erase(name)
	return slots


## Returns what is wrong with the ticked options, or an empty string.
static func get_problem(values: Dictionary) -> String:
	for name: String in values:
		var slot := name.trim_prefix(PREFIX + "slot_").to_int()
		if name != USE_OPTION % slot or not values[name]:
			continue
		var path: String = values[PATH_OPTION % slot]
		if path == "":
			return "Choose a material for slot %d." % slot
		if not ResourceLoader.exists(path) or not load(path) is Material:
			return "The file for slot %d is not a material: %s" % [slot, path]
	return ""


## With Extract and Overwrite, Godot would save the material of the model over the
## external one.
static func would_overwrite(config: ConfigFile, slots: Dictionary) -> bool:
	return slots.values().any(func(path: String) -> bool: return path != "") \
			and config.get_value("params", "materials/extract", 0) == EXTRACT_AND_OVERWRITE


static func _load_meshes(file: String) -> Array[Mesh]:
	var meshes: Array[Mesh] = []
	# The cache may still have the version from before a reimport.
	var resource := ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE)
	if resource is Mesh:
		meshes.append(resource)
	elif resource is MeshLibrary:
		for id: int in resource.get_item_list():
			if resource.get_item_mesh(id):
				meshes.append(resource.get_item_mesh(id))
	elif resource is PackedScene:
		var state: SceneState = resource.get_state()
		for node in state.get_node_count():
			for i in state.get_node_property_count(node):
				if state.get_node_property_name(node, i) == &"mesh":
					var mesh := state.get_node_property_value(node, i) as Mesh
					if mesh and mesh not in meshes:
						meshes.append(mesh)
	return meshes


static func _get_external_path(material: Material) -> String:
	# Materials inside the imported file have a path like "file.scn::id", or none.
	if material == null or "::" in material.resource_path:
		return ""
	return material.resource_path


func _pre_process(scene: Node) -> void:
	var overrides := {}  # Material name -> path
	var slots := _get_slot_materials(scene)
	for slot in slots.size():
		if not _slots.has(slot):
			continue
		for material: Material in slots[slot]:
			var id: String = material.get_meta("import_id", material.resource_name) if material else ""
			if id == "":
				push_warning("Asset Helpers: slot %d of %s has no named material, so it cannot be replaced." % [slot, scene.name])
			elif not overrides.has(id):
				overrides[id] = _slots[slot]
			elif overrides[id] != _slots[slot]:
				push_warning("Asset Helpers: %s uses material \"%s\" in several slots. The setting of the lowest slot is used." % [scene.name, id])
	if overrides.is_empty():
		return

	# Godot reads this dictionary after _pre_process() and saves it to the .import file.
	var subresources: Dictionary = get_option_value("_subresources")
	var materials: Dictionary = subresources.get_or_add("materials", {})
	for id: String in overrides:
		var settings: Dictionary = materials.get_or_add(id, {})
		if overrides[id]:
			settings["use_external/enabled"] = true
			settings["use_external/path"] = overrides[id]
			settings["use_external/fallback_path"] = overrides[id]
		else:
			for key in ["enabled", "path", "fallback_path"]:
				settings.erase("use_external/" + key)
			if settings.is_empty():
				materials.erase(id)
	if materials.is_empty():
		subresources.erase("materials")


## Returns an array of materials for each slot.
func _get_slot_materials(scene: Node) -> Array[Array]:
	var meshes: Array[ImporterMesh] = []
	var nodes := scene.find_children("*", "ImporterMeshInstance3D", true, false)
	if scene is ImporterMeshInstance3D:
		nodes.push_front(scene)
	for node: ImporterMeshInstance3D in nodes:
		if node.mesh:
			meshes.append(node.mesh)

	var slots: Array[Array] = []
	if _importer == "ArrayMesh" and meshes.size() > 1:
		return _get_merged_slot_materials(meshes)
	for mesh in meshes:
		for slot in mesh.get_surface_count():
			if slot == slots.size():
				slots.append([])
			var material := mesh.get_surface_material(slot)
			if material not in slots[slot]:
				slots[slot].append(material)
	return slots


## Single Mesh import merges all meshes into one. This finds the slots of the
## result, in the same way as ImporterMesh.merge_importer_meshes().
func _get_merged_slot_materials(meshes: Array[ImporterMesh]) -> Array[Array]:
	var slots: Array[Array] = []
	var deduplicate: bool = get_option_value("array_mesh/deduplicate_surfaces")
	var surfaces := {}  # Name -> [slot, primitive type, format]
	for mesh in meshes:
		for i in mesh.get_surface_count():
			var material := mesh.get_surface_material(i)
			var type := mesh.get_surface_primitive_type(i)
			var format := mesh.get_surface_format(i)
			var original_name := mesh.get_surface_name(i)
			if original_name == "":
				original_name = "surface_%d" % i
			var name := original_name
			if surfaces.has(name):
				var existing: Array = surfaces[name]
				var arrays := mesh.get_surface_arrays(i)
				var skinned := arrays[Mesh.ARRAY_BONES] != null or arrays[Mesh.ARRAY_WEIGHTS] != null
				if deduplicate and not skinned and existing[1] == type and existing[2] == format:
					if material not in slots[existing[0]]:
						slots[existing[0]].append(material)
					continue
				var number := 2
				while surfaces.has(name):
					name = "%s_%d" % [original_name, number]
					number += 1
			surfaces[name] = [slots.size(), type, format]
			slots.append([material])
	return slots
