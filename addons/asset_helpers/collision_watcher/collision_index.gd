@tool
extends RefCounted
## Finds collision shapes that were made from a mesh, and updates them when the
## mesh has changed.

const AssetFiles := preload("../common/asset_files.gd")
const CollisionSource := preload("../common/collision_source.gd")

const SHAPE_TYPES: PackedStringArray = ["ConcavePolygonShape3D", "ConvexPolygonShape3D"]


## A file with collision shapes that do not match their meshes.
class Outdated:
	## The scene or shape resource.
	var path: String
	## Meshes that have changed.
	var sources: PackedStringArray
	## Hashes of those meshes, to notice when they change again.
	var state: String
	## Why some shapes cannot be checked. Empty if all can.
	var problem: String


## File -> {"time": modified time, "shapes": [{"source": path, "hash": text}]}
var _files := {}
## Mesh path -> its current hash, empty if there is no usable mesh.
var _hashes := {}


## Call this when files were imported.
func forget_meshes(paths: PackedStringArray) -> void:
	for path in paths:
		_hashes.erase(path)


func forget_all_meshes() -> void:
	_hashes.clear()


## Returns the files that can contain tracked shapes.
func get_candidates() -> PackedStringArray:
	var file_system := EditorInterface.get_resource_filesystem()
	var candidates := PackedStringArray()
	for path in AssetFiles.collect(["res://"]):
		if path.get_extension() == "tscn" or file_system.get_file_type(path) in SHAPE_TYPES:
			candidates.append(path)
	return candidates


## Returns null if all shapes in the file match their meshes.
func check(path: String) -> Outdated:
	var time := FileAccess.get_modified_time(path)
	if not _files.has(path) or _files[path].time != time:
		_files[path] = {"time": time, "shapes": _read_shapes(path)}
	var is_suspect := false
	for entry: Dictionary in _files[path].shapes:
		is_suspect = is_suspect or _get_hash(entry.source) != entry.hash
	if not is_suspect:
		return null

	var outdated := Outdated.new()
	outdated.path = path
	for shape in _get_shapes(_load(path, ResourceLoader.CACHE_MODE_IGNORE)):
		var source := CollisionSource.get_source_path(shape)
		var mesh_hash := _get_hash(source)
		if mesh_hash.is_empty():
			outdated.problem = "%s is missing or not a mesh" % source
		elif _is_outdated(shape, source, mesh_hash) and source not in outdated.sources:
			outdated.sources.append(source)
			outdated.state += mesh_hash
	return outdated if outdated.sources or outdated.problem else null


## Makes the outdated shapes in the file again. Returns an error or an empty string.
func update(path: String) -> String:
	if path in EditorInterface.get_open_scenes() and path in EditorInterface.get_unsaved_scenes():
		return "the scene has unsaved changes, save it first"
	# Reads the file again, but keeps the resources that open scenes use. They get
	# the new shape this way.
	var resource := _load(path, ResourceLoader.CACHE_MODE_REPLACE)
	if resource == null:
		return "the file could not be loaded"
	var changed := false
	for shape in _get_shapes(resource):
		var source := CollisionSource.get_source_path(shape)
		if not _is_outdated(shape, source, _get_hash(source)):
			continue
		var mesh := CollisionSource.load_mesh(source)
		if mesh == null or not CollisionSource.update_shape(shape, mesh, source):
			return "could not create a collision shape from %s" % source
		changed = true
	if not changed:
		return ""
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		return "could not save the file (%s)" % error_string(error)
	_files.erase(path)
	EditorInterface.get_resource_filesystem().update_file(path)
	if path in EditorInterface.get_open_scenes():
		EditorInterface.reload_scene_from_path(path)
	return ""


func _get_hash(source: String) -> String:
	if not _hashes.has(source):
		var mesh := CollisionSource.load_mesh(source)
		_hashes[source] = CollisionSource.get_mesh_hash(mesh) if mesh else ""
	return _hashes[source]


## A changed hash is not enough: another computer may import a mesh with slightly
## different numbers, and a convex shape ignores changes inside of it.
func _is_outdated(shape: Shape3D, source: String, mesh_hash: String) -> bool:
	if mesh_hash.is_empty() or mesh_hash == CollisionSource.get_stored_hash(shape):
		return false
	var mesh := CollisionSource.load_mesh(source)
	return mesh != null and not CollisionSource.is_same_shape(shape,
			CollisionSource.create_shape(mesh, shape is ConvexPolygonShape3D))


func _read_shapes(path: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	# Loading every scene of the project would be slow.
	if path.get_extension() == "tscn" \
			and not FileAccess.get_file_as_string(path).contains(CollisionSource.META):
		return entries
	for shape in _get_shapes(_load(path, ResourceLoader.CACHE_MODE_IGNORE)):
		entries.append({
			"source": CollisionSource.get_source_path(shape),
			"hash": CollisionSource.get_stored_hash(shape),
		})
	return entries


func _load(path: String, cache_mode: ResourceLoader.CacheMode) -> Resource:
	return ResourceLoader.load(path, "", cache_mode)


## Returns the tracked shapes that are stored in this resource itself.
func _get_shapes(resource: Resource) -> Array[Shape3D]:
	var shapes: Array[Shape3D] = []
	if resource is Shape3D:
		if CollisionSource.is_tracked(resource):
			shapes.append(resource)
	elif resource is PackedScene:
		var state: SceneState = resource.get_state()
		for node in state.get_node_count():
			for property in state.get_node_property_count(node):
				var value: Variant = state.get_node_property_value(node, property)
				if not value is Shape3D:
					continue
				var shape: Shape3D = value
				# Shapes with a file of their own are checked with that file.
				if shape.is_built_in() and shape not in shapes \
						and CollisionSource.is_tracked(shape):
					shapes.append(shape)
	return shapes
