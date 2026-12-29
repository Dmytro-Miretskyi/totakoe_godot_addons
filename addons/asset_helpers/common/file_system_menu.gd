@tool
extends EditorContextMenuPlugin
## Adds items to the right-click menu of folders in the FileSystem dock.

## Item title -> Callable that takes the selected paths.
var items: Dictionary = {}


func _popup_menu(paths: PackedStringArray) -> void:
	for path in paths:
		if path.ends_with("/"):
			for title: String in items:
				add_context_menu_item(title, items[title])
			return
