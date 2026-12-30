@tool
extends EditorPlugin

const FileSystemMenu := preload("common/file_system_menu.gd")
const BatchImportDialog := preload("batch_import/batch_import_dialog.gd")
const SceneBuilderDialog := preload("scene_builder/scene_builder_dialog.gd")
const CollisionWatcher := preload("collision_watcher/collision_watcher.gd")

const BATCH_IMPORT := "Batch Import Settings..."
const BUILD_SCENES := "Create Scenes from Preset..."
const CHECK_COLLISIONS := "Check for Outdated Collisions..."

var _menu: FileSystemMenu
var _batch_import: BatchImportDialog
var _scene_builder: SceneBuilderDialog
var _collision_watcher: CollisionWatcher


func _enter_tree() -> void:
	_batch_import = BatchImportDialog.new()
	_batch_import.plugin = self
	_scene_builder = SceneBuilderDialog.new()
	EditorInterface.get_base_control().add_child(_batch_import)
	EditorInterface.get_base_control().add_child(_scene_builder)
	_collision_watcher = CollisionWatcher.new()
	EditorInterface.get_base_control().add_child(_collision_watcher)

	_menu = FileSystemMenu.new()
	_menu.items = {
		BATCH_IMPORT: _batch_import.open,
		BUILD_SCENES: _scene_builder.open,
	}
	add_context_menu_plugin(EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM, _menu)
	for title: String in _menu.items:
		add_tool_menu_item(title, _open_for_selection.bind(_menu.items[title]))
	add_tool_menu_item(CHECK_COLLISIONS, _collision_watcher.check_now)


func _exit_tree() -> void:
	for title: String in _menu.items:
		remove_tool_menu_item(title)
	remove_tool_menu_item(CHECK_COLLISIONS)
	remove_context_menu_plugin(_menu)
	_menu = null
	_batch_import.queue_free()
	_scene_builder.queue_free()
	_collision_watcher.queue_free()


func _open_for_selection(open: Callable) -> void:
	open.call(EditorInterface.get_selected_paths())
