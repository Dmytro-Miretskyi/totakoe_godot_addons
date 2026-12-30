@tool
extends RefCounted
## Remembers which mesh a collision shape was made from, as metadata of the shape.
## The metadata goes away with the shape, for example when it is replaced by a box.

const AssetFiles := preload("asset_files.gd")

const META := &"asset_helpers_collision_source"


## Creates a shape that remembers its mesh. Returns null if the mesh has no triangles.
static func create_shape(mesh: Mesh, convex: bool) -> Shape3D:
	var shape: Shape3D = mesh.create_convex_shape() if convex else mesh.create_trimesh_shape()
	if shape:
		_write(shape, mesh.resource_path, get_mesh_hash(mesh))
	return shape


## Makes the shape again from its mesh. Other properties of the shape are kept.
static func update_shape(shape: Shape3D, mesh: Mesh, source_path: String) -> bool:
	var new_shape := create_shape(mesh, shape is ConvexPolygonShape3D)
	if new_shape == null:
		return false
	if shape is ConvexPolygonShape3D:
		shape.points = new_shape.points
	else:
		shape.set_faces(new_shape.get_faces())
	_write(shape, source_path, get_mesh_hash(mesh))
	return true


static func is_tracked(shape: Shape3D) -> bool:
	return (shape is ConcavePolygonShape3D or shape is ConvexPolygonShape3D) \
			and shape.has_meta(META) and shape.get_meta(META) is Dictionary


static func has_same_source(a: Shape3D, b: Shape3D) -> bool:
	return is_tracked(a) and is_tracked(b) and a.get_meta(META) == b.get_meta(META)


## Hash of the mesh when the shape was made.
static func get_stored_hash(shape: Shape3D) -> String:
	return shape.get_meta(META).get("hash", "")


## Current path of the mesh, also after it was moved.
static func get_source_path(shape: Shape3D) -> String:
	var data: Dictionary = shape.get_meta(META)
	var id := ResourceUID.text_to_id(data.get("uid", ""))
	if id != ResourceUID.INVALID_ID and ResourceUID.has_id(id):
		return ResourceUID.get_id_path(id)
	return data.get("path", "")


## Loads the mesh as it is on disk: right after an import, the editor may still
## hold the old one. Returns null if the file is missing or not a mesh.
static func load_mesh(path: String) -> Mesh:
	if not FileAccess.file_exists(path):
		return null
	if FileAccess.file_exists(path + ".import") and not AssetFiles.is_import_valid(path):
		return null
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Mesh


## Only triangles count, so changed materials or UVs do not change the hash.
static func get_mesh_hash(mesh: Mesh) -> String:
	var faces := mesh.get_faces()
	if faces.is_empty():
		return ""
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(faces.to_byte_array())
	return context.finish().hex_encode()


static func is_same_shape(a: Shape3D, b: Shape3D) -> bool:
	if a is ConcavePolygonShape3D and b is ConcavePolygonShape3D:
		return _is_same_points(a.get_faces(), b.get_faces())
	if a is ConvexPolygonShape3D and b is ConvexPolygonShape3D:
		return _is_same_points(a.points, b.points)
	return false


## Text scenes round numbers, so an exact comparison would always differ.
static func _is_same_points(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not a[i].is_equal_approx(b[i]):
			return false
	return true


static func _write(shape: Shape3D, path: String, mesh_hash: String) -> void:
	var id := ResourceLoader.get_resource_uid(path)
	shape.set_meta(META, {
		"uid": ResourceUID.id_to_text(id) if id != ResourceUID.INVALID_ID else "",
		"path": path,
		"hash": mesh_hash,
	})
