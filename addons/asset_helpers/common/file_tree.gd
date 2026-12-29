@tool
extends Tree
## A list of files with checkboxes, and a second column for notes.

signal checked_changed


func _init() -> void:
	columns = 1
	hide_root = true
	select_mode = Tree.SELECT_ROW
	item_edited.connect(checked_changed.emit)
	create_item()


func clear_files() -> void:
	clear()
	create_item()


## data is what get_checked() returns for this row.
func add_file(path: String, data: Variant, checked := true, enabled := true) -> TreeItem:
	var item := create_item(get_root())
	item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
	item.set_text(0, path.trim_prefix("res://"))
	item.set_tooltip_text(0, path)
	item.set_checked(0, checked and enabled)
	item.set_editable(0, enabled)
	item.set_metadata(0, data)
	return item


func get_checked() -> Array:
	var result := []
	for item in get_root().get_children():
		if item.is_checked(0):
			result.append(item.get_metadata(0))
	return result
