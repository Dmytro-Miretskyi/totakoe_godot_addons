@tool
extends RefCounted
## Remembers which nodes of a scene were made by a preset, as metadata of the node.
## Nodes without it belong to the user and are never deleted.

const META := &"asset_helpers_node"


## The model as it is stored in the metadata: its UID, which stays the same when
## the file is moved or renamed.
static func get_source_id(path: String) -> String:
	var id := ResourceLoader.get_resource_uid(path)
	return ResourceUID.id_to_text(id) if id != ResourceUID.INVALID_ID else path


## Returns the current path of a model, or an empty string if it no longer exists.
static func get_source_path(source: String) -> String:
	var path := source
	if source.begins_with("uid://"):
		var id := ResourceUID.text_to_id(source)
		path = ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
	return path if FileAccess.file_exists(path) else ""


## id says which node of the preset this is, source which model it was made for.
static func mark(node: Node, id: String, source: String) -> void:
	node.set_meta(META, {"id": id, "source": source})


static func is_marked(node: Node) -> bool:
	return node.has_meta(META) and node.get_meta(META) is Dictionary


## Returns an empty string if the node was not made by a preset.
static func get_source(node: Node) -> String:
	return node.get_meta(META).get("source", "") if is_marked(node) else ""


static func get_id(node: Node) -> String:
	return node.get_meta(META).get("id", "") if is_marked(node) else ""


## There can be several, since the user may have duplicated nodes.
static func find(root: Node, id: String, source: String) -> Array[Node]:
	return get_own_nodes(root).filter(func(node: Node) -> bool:
		return get_id(node) == id and get_source(node) == source)


## Assigns all nodes of one model to another one.
static func change_source(root: Node, old_source: String, new_source: String) -> void:
	for node in get_own_nodes(root):
		if get_source(node) == old_source:
			mark(node, get_id(node), new_source)


## Returns the nodes that are stored in the scene itself, without instanced scenes.
static func get_own_nodes(root: Node) -> Array[Node]:
	var nodes: Array[Node] = [root]
	for node in root.find_children("*", "", true, false):
		if node.owner == root and node.scene_file_path.is_empty():
			nodes.append(node)
	return nodes


## Returns true if the user has added something to the node that would be lost with it.
static func has_additions(node: Node) -> bool:
	if node.get_child_count() or node.get_script() or node.get_groups():
		return true
	var connections := node.get_incoming_connections()
	for info in node.get_signal_list():
		connections.append_array(node.get_signal_connection_list(info.name))
	return connections.any(func(connection: Dictionary) -> bool:
		return connection.flags & Object.CONNECT_PERSIST != 0)
