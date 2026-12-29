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
	for property in options.get_property_list():
		if options.has_option(property.name):
			var section: String = property.name.get_slice("/", 0) if "/" in property.name else ""
			sections.get_or_add(section, []).append(property)
	for section: String in sections:
		if section:
			_add_header(section)
		for property: Dictionary in sections[section]:
			_add_row(property)


func _add_header(section: String) -> void:
	var header := Label.new()
	header.text = section.capitalize()
	header.theme_type_variation = "HeaderSmall"
	_rows.add_child(header)


func _add_row(property: Dictionary) -> void:
	var name: String = property.name
	var editor := EditorInspector.instantiate_property_editor(
			_options, property.type, name, property.hint, property.hint_string, property.usage)
	if editor == null:
		return
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var check := CheckBox.new()
	check.tooltip_text = "Apply this setting to all files"
	check.toggled.connect(func(on: bool) -> void:
		_options.set_checked(name, on)
		changed.emit())
	row.add_child(check)
	editor.set_object_and_property(_options, name)
	editor.label = name.trim_prefix(name.get_slice("/", 0) + "/").capitalize()
	editor.tooltip_text = name
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.property_changed.connect(
		func(_property: StringName, value: Variant, _field: StringName, _changing: bool) -> void:
			_options.set(name, value)
			editor.update_property()
			# A changed setting is meant to be applied.
			check.button_pressed = true)
	row.add_child(editor)
	editor.update_property()
