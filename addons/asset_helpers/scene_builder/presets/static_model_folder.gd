@tool
extends "static_model.gd"
## All meshes of a folder in one scene, each with
## MeshInstance3D > StaticBody3D > CollisionShape3D


func get_title() -> String:
	return "Static Collision from Folder"


func get_description() -> String:
	return "One scene per folder that contains models. Each mesh becomes MeshInstance3D > StaticBody3D > CollisionShape3D, under a Node3D if there are several. Models are switched to Single Mesh import, so the scene uses the model files directly."


func uses_folders() -> bool:
	return true


func add_options(options: OptionsObject) -> void:
	super(options)
	options.add_option("collision_external", true, TYPE_BOOL)
	options.add_option("collision_suffix", "_col", TYPE_STRING)


func affects_models(option: String) -> bool:
	return super(option) or option in ["collision_external", "collision_suffix"]


func select_models(names: PackedStringArray, options: Dictionary) -> Dictionary:
	var meshes := PackedStringArray()
	var collisions := PackedStringArray()
	for name in names:
		if _is_collision(name, options):
			collisions.append(name)
		else:
			meshes.append(name)
	if meshes.is_empty():
		return {"skip": "has only collision meshes"}

	var note := "1 mesh" if meshes.size() == 1 else "%d meshes" % meshes.size()
	if options.skip_collision or not options.collision_external:
		if collisions:
			note += " (not used: %s)" % ", ".join(collisions)
		return {"names": meshes, "note": note}

	var used := meshes.duplicate()
	var unused := PackedStringArray()
	for name in collisions:
		if name.trim_suffix(options.collision_suffix) in meshes:
			used.append(name)
		else:
			unused.append(name)
	var used_count := used.size() - meshes.size()
	if used_count:
		note += " and %d collision mesh%s" % [used_count, "" if used_count == 1 else "es"]
	var selection := {"names": used, "note": note}
	if unused:
		selection.warning = "no mesh belongs to %s" % ", ".join(unused)
	return selection


func check_model(scene_root: Node, model_name: String, options: Dictionary) -> Dictionary:
	if _is_collision(model_name, options) \
			and scene_root.find_children("*", "MeshInstance3D", true, false).is_empty() \
			and scene_root.find_children("*", "CollisionShape3D", true, false):
		return {"skip": "has no meshes, because its objects have -colonly or a similar suffix. Rename them"}
	return super(scene_root, model_name, options)


## Objects in collision files are often named like "thing_col". The importer adds
## collision to those, but the mesh, which is all that is needed here, stays.
func _loses_collision(scene_root: Node, model_name: String, options: Dictionary) -> bool:
	if not _is_collision(model_name, options):
		return super(scene_root, model_name, options)
	for shape in scene_root.find_children("*", "CollisionShape3D", true, false):
		if not shape.get_parent().get_parent() is MeshInstance3D:
			return true
	return false


func check_existing_scene(root: Node, model_paths: Dictionary, options: Dictionary) -> Dictionary:
	var names := PackedStringArray()
	for name: String in model_paths:
		if not _is_collision(name, options):
			names.append(name)
	if root is MeshInstance3D:
		if names.size() != 1:
			return {"skip": "the folder has several meshes, but the root of the existing scene is a MeshInstance3D"}
	# Other types are most likely not made by this preset.
	elif root.get_class() != "Node3D":
		return {"skip": "the root of the existing scene is not a Node3D or MeshInstance3D"}
	for name in names:
		var path: String = model_paths[name]
		var mesh_instance := root as MeshInstance3D
		if mesh_instance == null:
			mesh_instance = _find_mesh_instance(root, name, path)
		if mesh_instance == null:
			continue
		_claim_nodes(root, mesh_instance, path)
		var result := _check_removal(root, path, options)
		if result:
			return result
	return {}


func build(root: Node, asset_name: String, models: Dictionary, options: Dictionary) -> Dictionary:
	var names := PackedStringArray()
	for name: String in models:
		if not _is_collision(name, options):
			names.append(name)
	names.sort()

	var changed := false
	if root == null:
		root = MeshInstance3D.new() if names.size() == 1 else Node3D.new()
		root.name = asset_name.validate_node_name()
		changed = true
	for name in names:
		var mesh: Mesh = models[name]
		var mesh_instance := root as MeshInstance3D
		if mesh_instance == null:
			mesh_instance = _find_mesh_instance(root, name, mesh.resource_path)
		if mesh_instance == null:
			mesh_instance = MeshInstance3D.new()
			mesh_instance.name = name.validate_node_name()
			root.add_child(mesh_instance, true)
			mesh_instance.owner = root
			changed = true
		var collision_mesh: Mesh = mesh
		if options.collision_external:
			collision_mesh = models.get(name + options.collision_suffix, mesh)
		var result := _update_mesh(mesh_instance, root, mesh, collision_mesh, options)
		if result.has("error"):
			return {"error": "%s: %s" % [name, result.error]}
		changed = changed or result.changed
	return {"root": root, "changed": changed}


func _is_collision(name: String, options: Dictionary) -> bool:
	var suffix: String = options.collision_suffix
	return not suffix.is_empty() and name.ends_with(suffix)


## The node may have been renamed or moved to another parent.
func _find_mesh_instance(root: Node, name: String, path: String) -> MeshInstance3D:
	var marked := GeneratedNodes.find(root, MESH, GeneratedNodes.get_source_id(path))
	if marked:
		return marked[0] as MeshInstance3D
	# Scenes from before nodes were marked, or the model was replaced by a file
	# with the same name.
	var by_name: MeshInstance3D = null
	for node in GeneratedNodes.get_own_nodes(root):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or _belongs_to_other_model(mesh_instance, path):
			continue
		if mesh_instance.mesh == null:
			if by_name == null and mesh_instance.name == name.validate_node_name():
				by_name = mesh_instance
		elif mesh_instance.mesh.resource_path.get_basename() == path.get_basename():
			return mesh_instance
	return by_name


func _belongs_to_other_model(node: Node, path: String) -> bool:
	var source_path := GeneratedNodes.get_source_path(GeneratedNodes.get_source(node))
	return not source_path.is_empty() and source_path.get_basename() != path.get_basename()
