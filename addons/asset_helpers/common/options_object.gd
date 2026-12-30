@tool
extends RefCounted
## Holds a list of options so that property editors can edit them.

signal value_changed(name: String)

## Dictionaries in the format of Object.get_property_list().
var _properties: Array[Dictionary] = []
var _values := {}
var _checked := {}
## Option -> the bool option that it belongs to.
var _attached := {}


func add_option(name: String, value: Variant, type: int, hint := PROPERTY_HINT_NONE, hint_string := "") -> void:
	_properties.append({"name": name, "type": type, "hint": hint, "hint_string": hint_string})
	_values[name] = value


func has_option(name: String) -> bool:
	return _values.has(name)


## Makes an option part of a bool option: it is only used while that one is on,
## and both are checked together.
func attach(name: String, parent: String) -> void:
	_attached[name] = parent


func get_attached(parent: String) -> PackedStringArray:
	return PackedStringArray(_attached.keys().filter(
			func(name: String) -> bool: return _attached[name] == parent))


func is_attached(name: String) -> bool:
	return _attached.has(name)


func set_checked(name: String, checked: bool) -> void:
	if checked:
		_checked[name] = true
	else:
		_checked.erase(name)


func get_values() -> Dictionary:
	return _values.duplicate()


## Attached options are not counted.
func get_checked_count() -> int:
	return _checked.size()


func get_checked_values() -> Dictionary:
	var values := {}
	for name: String in _values:
		if _checked.has(_attached.get(name, name)):
			values[name] = _values[name]
	return values


func _get(property: StringName) -> Variant:
	return _values.get(String(property))


func _set(property: StringName, value: Variant) -> bool:
	var name := String(property)
	if not _values.has(name):
		return false
	_values[name] = value
	value_changed.emit(name)
	return true


func _get_property_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for property in _properties:
		var entry := property.duplicate()
		entry.usage = PROPERTY_USAGE_EDITOR
		list.append(entry)
	return list
