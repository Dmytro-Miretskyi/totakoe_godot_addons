@tool
extends "../scene_preset.gd"
## MeshInstance3D > StaticBody3D > CollisionShape3D

const CollisionSource := preload("../../common/collision_source.gd")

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


func check_existing_scene(root: Node, _names: PackedStringArray, _options: Dictionary) -> String:
	return "" if root is MeshInstance3D else "the root of the existing scene is not a MeshInstance3D"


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
	var changed := false
	if mesh_instance.mesh != mesh:
		mesh_instance.mesh = mesh
		changed = true

	var body := _find_child(mesh_instance, "StaticBody3D") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "StaticBody3D"
		mesh_instance.add_child(body)
		body.owner = root
		changed = true
	var collision := _find_child(body, "CollisionShape3D") as CollisionShape3D
	if collision == null:
		collision = CollisionShape3D.new()
		collision.name = "CollisionShape3D"
		body.add_child(collision)
		collision.owner = root
		changed = true

	# A box or another simple shape was set by hand: keep it.
	var old := collision.shape
	if old == null or old is ConcavePolygonShape3D or old is ConvexPolygonShape3D:
		var shape := CollisionSource.create_shape(
				collision_mesh, options.collision_shape == Collision.CONVEX_POLYGON)
		if shape == null:
			return {"error": "could not create a collision shape from the mesh"}
		# Shapes from before the Collision Watcher do not have a source yet.
		if not CollisionSource.is_same_shape(old, shape) \
				or not CollisionSource.has_same_source(old, shape):
			collision.shape = shape
			changed = true
	return {"changed": changed}


func _find_child(parent: Node, type: String) -> Node:
	for child in parent.get_children():
		if child.is_class(type):
			return child
	return null
