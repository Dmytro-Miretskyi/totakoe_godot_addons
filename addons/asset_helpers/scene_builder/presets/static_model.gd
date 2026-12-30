@tool
extends "../scene_preset.gd"
## MeshInstance3D > StaticBody3D > CollisionShape3D

enum Collision { CONCAVE_POLYGON, CONVEX_POLYGON }


func get_title() -> String:
	return "Static Model"


func get_description() -> String:
	return "MeshInstance3D > StaticBody3D > CollisionShape3D. Models are switched to Single Mesh import, so the scene uses the model file directly."


func get_importer() -> String:
	return "ArrayMesh"


func add_options(options: OptionsObject) -> void:
	options.add_option("collision_shape", Collision.CONCAVE_POLYGON, TYPE_INT, PROPERTY_HINT_ENUM,
			"ConcavePolygonShape3D,ConvexPolygonShape3D")


func check_model(scene_root: Node) -> Dictionary:
	if scene_root.find_children("*", "Skeleton3D", true, false):
		return {"skip": "has a skeleton, not a static model"}
	if scene_root.find_children("*", "AnimationPlayer", true, false):
		return {"skip": "has animations, not a static model"}
	var meshes := scene_root.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return {"skip": "has no meshes"}

	var warnings := PackedStringArray()
	if scene_root.find_children("*", "CollisionShape3D", true, false):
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


func check_existing_scene(root: Node) -> String:
	return "" if root is MeshInstance3D else "the root of the existing scene is not a MeshInstance3D"


func build(root: Node, asset_name: String, model: Resource, options: Dictionary) -> Dictionary:
	var changed := false
	if root == null:
		root = MeshInstance3D.new()
		root.name = asset_name.validate_node_name()
		changed = true
	var mesh_instance := root as MeshInstance3D
	var mesh := model as Mesh
	if mesh_instance.mesh != mesh:
		mesh_instance.mesh = mesh
		changed = true

	var body := _find_child(root, "StaticBody3D") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "StaticBody3D"
		root.add_child(body)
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
		var shape: Shape3D
		if options.collision_shape == Collision.CONVEX_POLYGON:
			shape = mesh.create_convex_shape()
		else:
			shape = mesh.create_trimesh_shape()
		if shape == null:
			return {"error": "could not create a collision shape from the mesh"}
		if not _is_same_shape(old, shape):
			collision.shape = shape
			changed = true
	return {"root": root, "changed": changed}


func _find_child(parent: Node, type: String) -> Node:
	for child in parent.get_children():
		if child.is_class(type):
			return child
	return null


func _is_same_shape(a: Shape3D, b: Shape3D) -> bool:
	if a is ConcavePolygonShape3D and b is ConcavePolygonShape3D:
		return _is_same_points(a.get_faces(), b.get_faces())
	if a is ConvexPolygonShape3D and b is ConvexPolygonShape3D:
		return _is_same_points(a.points, b.points)
	return false


## Text scenes round numbers, so an exact comparison would always differ.
func _is_same_points(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not a[i].is_equal_approx(b[i]):
			return false
	return true
