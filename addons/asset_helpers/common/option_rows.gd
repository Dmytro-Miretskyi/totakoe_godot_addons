@tool
extends ScrollContainer
## Edits an OptionsObject like the inspector does, with a checkbox per option.
## EditorInspector shows every checkable property as ticked, so it is not used.

signal changed

const OptionsObject := preload("options_object.gd")

var _rows: VBoxContainer
var _options: OptionsObject


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED


func edit(options: OptionsObject) -> void:
	_options = options
	if _rows:
		remove_child(_rows)
		_rows.queue_free()
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_rows)
	if options == null:
		return
	# Files do not always list the options of a section together.
	var sections := {"": []}
	var properties := {}
	for property in options.get_property_list():
		if options.has_option(property.name):
			properties[property.name] = property
			if options.is_attached(property.name):
				continue
			var section: String = property.name.get_slice("/", 0) if "/" in property.name else ""
			sections.get_or_add(section, []).append(property)
	for section: String in sections:
		if section:
			_add_header(section)
		for property: Dictionary in sections[section]:
			var attached: Array[Dictionary] = []
			for name in options.get_attached(property.name):
				attached.append(properties[name])
			_add_row(property, attached)


func _add_header(section: String) -> void:
	var header := Label.new()
	header.text = section.capitalize()
	header.theme_type_variation = "HeaderSmall"
	_rows.add_child(header)


func _add_row(property: Dictionary, attached: Array[Dictionary]) -> void:
	var name: String = property.name
	var check := CheckBox.new()
	var editor := _create_editor(property, check)
	if editor == null:
		check.free()
		return
	var row := HBoxContainer.new()
	_rows.add_child(row)
	check.tooltip_text = "Apply this setting to all files"
	check.toggled.connect(func(on: bool) -> void:
		_options.set_checked(name, on)
		changed.emit())
	row.add_child(check)
	var editors := VBoxContainer.new()
	editors.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(editors)
	editors.add_child(editor)
	editor.update_property()
	for attached_property in attached:
		var attached_editor := _create_editor(attached_property, check)
		if attached_editor == null:
			continue
		editors.add_child(attached_editor)
		attached_editor.update_property()
		attached_editor.visible = _options.get(name)
		editor.property_changed.connect(
			func(_property: StringName, value: Variant, _field: StringName, _changing: bool) -> void:
				attached_editor.visible = value)


## The editor needs update_property() after it was added to the tree.
func _create_editor(property: Dictionary, check: CheckBox) -> EditorProperty:
	var name: String = property.name
	var editor := EditorInspector.instantiate_property_editor(
			_options, property.type, name, property.hint, property.hint_string, property.usage)
	if editor == null:
		return null
	editor.set_object_and_property(_options, name)
	editor.label = name.trim_prefix(name.get_slice("/", 0) + "/").capitalize()
	editor.tooltip_text = name
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.property_changed.connect(
		func(_property: StringName, value: Variant, _field: StringName, _changing: bool) -> void:
			_options.set(name, value)
			editor.update_property()
			# A changed setting is meant to be applied.
			if check.button_pressed:
				changed.emit()
			else:
				check.button_pressed = true)
	return editor
