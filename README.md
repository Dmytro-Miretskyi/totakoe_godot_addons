# Totakoe Godot Addons

Editor tools for Godot projects, made to be added as a git submodule. Tested
with Godot 4.8.

## Install

In the root of your Godot project:

```
git submodule add https://github.com/Dmytro-Miretskyi/totakoe_godot_addons addons/totakoe_godot_addons
```

Then turn on **Asset Helpers** in **Project > Project Settings > Plugins**.

The folder can have any name and place inside `addons/`. Do not add a
`project.godot` to this repository: Godot ignores folders that contain one.
Commit the `.uid` files that Godot creates next to new scripts.

Update

```
git submodule update --remote --merge addons/your_addon_name
```

## Asset Helpers

Right-click a folder in the FileSystem dock, or select it and use
**Project > Tools**. Subfolders are always included.

### Batch Import Settings

Changes the import settings of all assets of one type, also when the folder has
mixed types.

1. Choose the **Asset Type**. Types are the importers Godot uses, such as 3D
   Scene or Texture2D.
2. Untick the files you want to leave out.
3. To import the files as something else, such as **Single Mesh** or **Mesh
   Library**, choose it in **Import As** and reimport. See below.
4. Change settings. Only ticked settings are applied; changing one ticks it. The
   other settings of each file stay as they are.
5. Click **Apply Changes and Reimport Files**. With nothing ticked, the files are
   only reimported.

Settings start with their most common value. The ones that differ between files
are listed below.

**Import As** offers what all listed files support. Switched files start with the
project's default settings for the new type, so settings made per mesh or material
are lost. After the reimport the dialog shows the new type and its settings. Files
that cannot be imported that way keep their old import settings. The dialog lists
the scenes and resources that use the files, since they may break: a scene cannot
instance a model that is now a mesh. Close those scenes first, otherwise the
editor may need a restart. **Texture Atlas**, **Keep File** and **Skip
File** are only available in the Import dock.

### Create Scenes from Preset

Creates a scene for each model in the folder, or updates the scene if it exists.
A model must be in a folder with its own name (`.glb`, `.gltf` or `.fbx`), and
the scene is saved next to that folder:

```
props/
    crate.tscn        <- created or updated
    crate/
        crate.glb
```

The list shows what will happen to each scene. Rows with a warning start
unticked; hover over them to read the full text.

#### Static Model

```
MeshInstance3D            uses crate.glb
    StaticBody3D
        CollisionShape3D  trimesh or convex shape made from crate.glb
```

- **Import type**: the model is switched to **Single Mesh** import, so that the
  scene uses the file directly. The model can then no longer be placed as a scene
  itself. To go back, set **Import As** to **Scene** in the Import dock.
- **Lost in Single Mesh import**: collision made with name suffixes such as
  `-colonly`, and the position, rotation and scale of a lone object. Export with
  the object at the origin and its transforms applied. The dialog warns about
  both.
- **Skipped**: models with a skeleton or animations.
- **After changing a model**: the mesh in the scene updates by itself, the
  collision shape does not. Run the tool again to update it.
- **Existing scenes**: added nodes, other properties and hand-made simple shapes,
  such as a box, are kept.

### Add a preset

Put a script in `addons/asset_helpers/scene_builder/presets/` that extends
`../scene_preset.gd`. It appears in the dialog automatically. See
`static_model.gd` for an example.

## License

GPL-3.0-or-later
