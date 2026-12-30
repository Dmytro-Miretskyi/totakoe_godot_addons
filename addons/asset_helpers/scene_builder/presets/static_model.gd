@tool
extends "../scene_preset.gd"
## MeshInstance3D > StaticBody3D > CollisionShape3D

const CollisionSource := preload("../../common/collision_source.gd")
const GeneratedNodes := preload("../../common/generated_nodes.gd")

## Which node of the preset a node in the scene is.
const MESH := "mesh"
const BODY := "body"
const SHAPE := "shape"

enum Collision { CONCAVE_POLYGON, CONVEX_POLYGON }


func get_title() -> String:
	return "Static Collision from Single Mesh"


func get_description() -> String:
	return "MeshInstance3D > StaticBody3D > CollisionShape3D. Models are switched to Single Mesh import, so the scene uses the model file directly."


func get_importer() -> String:
	return "ArrayMesh"


func add_options(options: OptionsObject) -> void:
	options.add_option("collision_shape", Collision.CONCAVE_POLYGON, TYPE_INT, PROPERTY_HINT_ENUM,
			"ConcavePolygonShape3D,ConvexPolygonShape3D")
	options.add_option("skip_collision", false, TYPE_BOOL)


func affects_models(option: String) -> bool:
	return option == "skip_collision"


func check_model(scene_root: Node, model_name: String, options: Dictionary) -> Dictionary:
	if scene_root.find_children("*", "Skeleton3D", true, false):
		return {"skip": "has a skeleton, not a static model"}
	if scene_root.find_children("*", "AnimationPlayer", true, false):
		return {"skip": "has animations, not a static model"}
	var meshes := scene_root.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return {"skip": "has no meshes"}

	var warnings := PackedStringArray()
	if _loses_collision(scene_root, model_name, options):
		warnings.append("its own collision (-col, -colonly...) is not used")
	# With several meshes the importer keeps their transforms.
	if meshes.size() == 1:
		var transform := Transform3D.IDENTITY
		var node: Node = meshes[0]
		while node is Node3D:
			transform = node.transform * transform
			node = node.get_parent()
		if not transform.is_equal_approx(Transform3D.IDENTITY):
			warnings.append("the object's position, rotation and scale in the file are lost")
	return {"warning": "; ".join(warnings)} if warnings else {}


## Collision that the model has as a scene is not part of a Single Mesh import.
func _loses_collision(scene_root: Node, _model_name: String, _options: Dictionary) -> bool:
	return not scene_root.find_children("*", "CollisionShape3D", true, false).is_empty()


func check_existing_scene(root: Node, model_paths: Dictionary, options: Dictionary) -> Dictionary:
	if not root is MeshInstance3D:
		return {"skip": "the root of the existing scene is not a MeshInstance3D"}
	var path: String = model_paths.values()[0]
	_claim_nodes(root, root as MeshInstance3D, path)
	return _check_removal(root, path, options)


func build(root: Node, asset_name: String, models: Dictionary, options: Dictionary) -> Dictionary:
	var changed := false
	if root == null:
		root = MeshInstance3D.new()
		root.name = asset_name.validate_node_name()
		changed = true
	var mesh := models[asset_name] as Mesh
	var result := _update_mesh(root as MeshInstance3D, root, mesh, mesh, options)
	if result.has("error"):
		return result
	return {"root": root, "changed": changed or result.changed}


## Sets the mesh and its collision. Returns {"changed": bool} or {"error": text}.
func _update_mesh(mesh_instance: MeshInstance3D, root: Node, mesh: Mesh, collision_mesh: Mesh,
		options: Dictionary) -> Dictionary:
	var changed := _claim_nodes(root, mesh_instance, mesh.resource_path)
	if mesh_instance.mesh != mesh:
		mesh_instance.mesh = mesh
		changed = true

	var source := GeneratedNodes.get_source(mesh_instance)
	if options.skip_collision:
		return {"changed": _remove_collision(root, source) or changed}

	var new_shape := CollisionSource.create_shape(
			collision_mesh, options.collision_shape == Collision.CONVEX_POLYGON)
	if new_shape == null:
		return {"error": "could not create a collision shape from the mesh"}
	if GeneratedNodes.find(root, SHAPE, source).is_empty():
		_add_collision(root, mesh_instance, source)
		changed = true
	for collision: CollisionShape3D in GeneratedNodes.find(root, SHAPE, source):
		var old := collision.shape
		# A box or another shape was set by hand: keep it.
		if old and not CollisionSource.is_tracked(old):
			continue
		if CollisionSource.is_same_shape(old, new_shape) \
				and CollisionSource.has_same_source(old, new_shape):
			continue
		if old:
			_copy_shape_settings(old, new_shape)
		collision.shape = new_shape
		changed = true
	return {"changed": changed}


## Marks the nodes that belong to the model, if they are not marked yet.
## Returns true if something changed.
func _claim_nodes(root: Node, mesh_instance: MeshInstance3D, path: String) -> bool:
	var changed := false
	var source := GeneratedNodes.get_source_id(path)
	var old_source := GeneratedNodes.get_source(mesh_instance)
	if old_source.is_empty():
		_claim_unmarked_nodes(mesh_instance, source)
		changed = true
	elif old_source != source:
		GeneratedNodes.change_source(root, old_source, source)
		changed = true

	# The user may have replaced the collision node instead of its shape.
	if GeneratedNodes.find(root, SHAPE, source).is_empty():
		for body in GeneratedNodes.find(root, BODY, source):
			var collision := _find_unmarked_child(body, "CollisionShape3D")
			if collision:
				GeneratedNodes.mark(collision, SHAPE, source)
				changed = true
	return changed


## For scenes from before nodes were marked.
func _claim_unmarked_nodes(mesh_instance: MeshInstance3D, source: String) -> void:
	GeneratedNodes.mark(mesh_instance, MESH, source)
	var body := _find_unmarked_child(mesh_instance, "StaticBody3D")
	# If there are several, a shape that was made by this tool shows which one.
	for child in mesh_instance.get_children():
		if child is StaticBody3D and not GeneratedNodes.is_marked(child):
			var child_collision := _find_unmarked_child(child, "CollisionShape3D") as CollisionShape3D
			if child_collision and CollisionSource.is_tracked(child_collision.shape):
				body = child
				break
	if body == null:
		return
	GeneratedNodes.mark(body, BODY, source)
	var collision := _find_unmarked_child(body, "CollisionShape3D") as CollisionShape3D
	if collision == null:
		return
	GeneratedNodes.mark(collision, SHAPE, source)
	# Shapes from before the Collision Watcher do not have a source yet.
	var shape := collision.shape
	if (shape is ConcavePolygonShape3D or shape is ConvexPolygonShape3D) \
			and shape.is_built_in() and not CollisionSource.is_tracked(shape):
		shape.set_meta(CollisionSource.META, {})


func _add_collision(root: Node, mesh_instance: MeshInstance3D, source: String) -> void:
	var bodies := GeneratedNodes.find(root, BODY, source)
	var body: Node = bodies[0] if bodies else null
	if body == null:
		body = StaticBody3D.new()
		body.name = "StaticBody3D"
		mesh_instance.add_child(body, true)
		body.owner = root
		GeneratedNodes.mark(body, BODY, source)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	body.add_child(collision, true)
	collision.owner = root
	GeneratedNodes.mark(collision, SHAPE, source)


## Deletes the collision nodes of the model. Nodes that the user has added
## something to stay, but without a shape. Returns true if something changed.
func _remove_collision(root: Node, source: String) -> bool:
	var changed := false
	for id: String in [SHAPE, BODY]:
		for node in GeneratedNodes.find(root, id, source):
			if not GeneratedNodes.has_additions(node):
				node.get_parent().remove_child(node)
				node.free()
				changed = true
			elif node is CollisionShape3D and node.shape:
				node.shape = null
				changed = true
	return changed


func _check_removal(root: Node, path: String, options: Dictionary) -> Dictionary:
	if options.skip_collision:
		var source := GeneratedNodes.get_source_id(path)
		for collision: CollisionShape3D in GeneratedNodes.find(root, SHAPE, source):
			if collision.shape and not CollisionSource.is_tracked(collision.shape):
				return {"warning": "deletes a collision shape that was set by hand"}
	return {}


func _copy_shape_settings(from: Shape3D, to: Shape3D) -> void:
	to.margin = from.margin
	to.custom_solver_bias = from.custom_solver_bias
	if from is ConcavePolygonShape3D and to is ConcavePolygonShape3D:
		to.backface_collision = from.backface_collision


func _find_unmarked_child(parent: Node, type: String) -> Node:
	for child in parent.get_children():
		if child.is_class(type) and child.scene_file_path.is_empty() \
				and not GeneratedNodes.is_marked(child):
			return child
	return null
