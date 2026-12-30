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


## Returns false if there is one scene per model, which must be in a folder of the
## same name. Returns true if there is one scene per folder that contains models.
func uses_folders() -> bool:
	return false


## Adds the settings that the dialog shows for this preset.
func add_options(_options: OptionsObject) -> void:
	pass


## Returns true if the option changes which models are used, or for what. The list
## of scenes is then made again when the user changes it.
func affects_models(_option: String) -> bool:
	return false


## Chooses which models of a folder are used. names are file names without their
## extension. Returns {"names": PackedStringArray} and optionally "skip" and
## "warning", as in check_model(), and "note" with a text for the list of scenes.
func select_models(names: PackedStringArray, _options: Dictionary) -> Dictionary:
	return {"names": names}


## Looks at a model that is about to be switched from the "scene" importer.
## Returns {"skip": reason} if the preset does not suit it, {"warning": text} if
## something would be lost, or an empty dictionary.
func check_model(_scene_root: Node, _model_name: String, _options: Dictionary) -> Dictionary:
	return {}


## Looks at the scene that already exists for the models. model_paths is model
## name -> path. root is a copy that is thrown away afterwards.
## Returns the same as check_model().
func check_existing_scene(_root: Node, _model_paths: Dictionary, _options: Dictionary) -> Dictionary:
	return {}


## Builds the scene. root is the root node of the existing scene, or null if the
## scene is new. Change only what the preset is responsible for, so that manual
## changes survive. Added nodes need their owner set to the root, and a mark from
## common/generated_nodes.gd to find them again.
## models is model name -> imported resource.
##
## Returns {"root": Node, "changed": bool} or {"error": text}.
func build(_root: Node, _asset_name: String, _models: Dictionary, _options: Dictionary) -> Dictionary:
	return {"error": "The preset does not implement build()."}
