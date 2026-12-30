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


## Buttons that change the checkboxes of all files, to be placed next to the list.
func create_selection_buttons() -> HBoxContainer:
	var row := HBoxContainer.new()
	_add_button(row, "Select All", func(_checked: bool) -> bool: return true)
	_add_button(row, "Select None", func(_checked: bool) -> bool: return false)
	_add_button(row, "Invert Selection", func(checked: bool) -> bool: return not checked)
	return row


func _add_button(row: HBoxContainer, text: String, get_new_state: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(_change_checked.bind(get_new_state))
	row.add_child(button)


## Rows that the user cannot tick are left alone.
func _change_checked(get_new_state: Callable) -> void:
	for item in get_root().get_children():
		if item.is_editable(0):
			item.set_checked(0, get_new_state.call(item.is_checked(0)))
	# Only edits by the user emit item_edited.
	checked_changed.emit()


func get_checked() -> Array:
	var result := []
	for item in get_root().get_children():
		if item.is_checked(0):
			result.append(item.get_metadata(0))
	return result
