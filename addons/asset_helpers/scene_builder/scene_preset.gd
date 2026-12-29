@tool
extends RefCounted
## Base class of scene presets.
##
## To add a preset, put a script that extends this one into the presets folder.
## It is found automatically.

const OptionsObject := preload("../common/options_object.gd")


func get_title() -> String:
	return ""


func get_description() -> String:
	return ""


## Importer the model must use, for example "scene" or "ArrayMesh" (Single Mesh).
## Models with another importer are switched to it and reimported.
func get_importer() -> String:
	return "scene"


## Adds the settings that the dialog shows for this preset.
func add_options(_options: OptionsObject) -> void:
	pass


## Looks at a model that is about to be switched from the "scene" importer.
## Returns {"skip": reason} if the preset does not suit it, {"warning": text} if
## something would be lost, or an empty dictionary.
func check_model(_scene_root: Node) -> Dictionary:
	return {}


## Looks at the scene that already exists for a model. Returns why the preset
## cannot update it, or an empty string.
func check_existing_scene(_root: Node) -> String:
	return ""


## Builds the scene. root is the root node of the existing scene, or null if the
## scene is new. Change only what the preset is responsible for, so that manual
## changes survive. Added nodes need their owner set to the root.
##
## Returns {"root": Node, "changed": bool} or {"error": text}.
func build(_root: Node, _asset_name: String, _model: Resource, _options: Dictionary) -> Dictionary:
	return {"error": "The preset does not implement build()."}
