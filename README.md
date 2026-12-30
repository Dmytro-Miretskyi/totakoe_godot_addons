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
git submodule update --remote --merge addons/totakoe_godot_addons
```

## Asset Helpers

Right-click a folder in the FileSystem dock, or select it and use
**Project > Tools**. Subfolders are always included.

### Batch Import Settings

Changes the import settings of all assets of one type, also when the folder has
mixed types.

1. Choose the **Asset Type**. Types are the importers Godot uses, such as 3D
   Scene or Texture2D.
2. Untick the files you want to leave out. **Select All**, **Select None** and
   **Invert Selection** change the whole list.
3. To import the files as something else, such as **Single Mesh** or **Mesh
   Library**, choose it in **Import As** and reimport. See below.
4. Change settings. Only ticked settings are applied; changing one ticks it. The
   other settings of each file stay as they are.
5. Click **Apply Changes and Reimport Files**. With nothing ticked, the files are
   only reimported.

Settings start with their most common value. The ones that differ between files
are listed below. Settings that the type does not use are hidden, like in the
Import dock.

**External Materials** replaces the materials of 3D files by slot. Turn on **Use
External Material** for a slot and choose a material: it is used for that slot in
all ticked files, whatever the materials in the files are called. Turn it off to
go back to the materials of the models.

- For 3D Scene and Mesh Library, a slot is the surface number in each mesh of the
  file. For Single Mesh, it is the surface number in the resulting mesh.
- Godot stores external materials by name, so a material that a file uses in
  several slots is replaced in all of them. If those slots have different
  settings, the lowest slot is used.
- The result is the same as **Use External** in the Advanced Import Settings, and
  works without this addon.
- Files with **Materials > Extract** set to **Extract and Overwrite** are skipped,
  since Godot would overwrite the external material.
- Not available for **OBJ as Mesh**. Import the file as Scene or Single Mesh.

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
Models are `.glb`, `.gltf` or `.fbx` files. A model must be in a folder with its
own name, except for [Static Collision from Folder](#static-collision-from-folder),
and the scene is saved next to that folder:

```
props/
    crate.tscn        <- created or updated
    crate/
        crate.glb
```

The list shows what will happen to each scene. Rows with a warning start
unticked; hover over them to read the full text. **Select All**, **Select None**
and **Invert Selection** change all rows except skipped ones, so **Select All**
also ticks rows with a warning.

#### Static Collision from Single Mesh

```
MeshInstance3D            uses crate.glb
    StaticBody3D
        CollisionShape3D  shape made from crate.glb
```

- **Collision Shape**: **ConcavePolygonShape3D** (default) follows the mesh
  exactly, **ConvexPolygonShape3D** wraps around it.
- **Skip Collision**: off by default. On makes the scene without StaticBody3D and
  CollisionShape3D, and deletes the ones this tool made before. See
  [Manual changes](#manual-changes).
- **Import type**: the model is switched to **Single Mesh** import, so that the
  scene uses the file directly. The model can then no longer be placed as a scene
  itself. To go back, set **Import As** to **Scene** in the Import dock.
- **Lost in Single Mesh import**: collision made with name suffixes such as
  `-colonly`, and the position, rotation and scale of a lone object. Export with
  the object at the origin and its transforms applied. The dialog warns about
  both.
- **Skipped**: models with a skeleton or animations.
- **After changing a model**: the mesh in the scene updates by itself, the
  collision shape is updated by the [Collision Watcher](#collision-watcher).
- **Existing scenes**: see [Manual changes](#manual-changes).

#### Static Collision from Folder

Makes one scene from all models in a folder, whatever they are called. The scene
gets the name of the folder:

```
props/
    thing.tscn            <- created or updated
    thing/
        thing_part1.glb
        thing_part2.glb
        thing_part2_col.glb
        other/            <- ignored
```

```
Node3D                        thing
    MeshInstance3D            uses thing_part1.glb
        StaticBody3D
            CollisionShape3D  shape made from thing_part1.glb
    MeshInstance3D            uses thing_part2.glb
        StaticBody3D
            CollisionShape3D  shape made from thing_part2_col.glb
```

With only one mesh, the MeshInstance3D is the root and there is no Node3D.

- **Which folders**: the search stops at the first folder that contains models, so
  folders inside of it are ignored. Models directly in `res://` are ignored too.
- **Collision Shape** and **Skip Collision**: as above. Collision models are not
  used while collision is skipped.
- **Collision External**: on (default) makes the shape of a mesh from the model
  with the same name and the suffix, if there is one. Off makes all shapes from
  the meshes themselves.
- **Collision Suffix**: `_col` by default. Models with this suffix are never shown
  as a mesh, also when **Collision External** is off. To use all models as meshes,
  leave it empty.
- **Skipped**: the whole folder, if one of its used models has a skeleton or
  animations. Also if a collision model only has objects named `-colonly` or
  similar, since Godot removes their meshes: name them without that suffix.
- **Existing scenes**: see [Manual changes](#manual-changes). Nodes of models that are no longer used stay, delete them by hand. If a
  folder with one mesh gets more, delete its scene first, since the root has to
  change from MeshInstance3D to Node3D.
- The import type and what is lost with it are the same as above.

#### Manual changes

Nodes made by a preset are marked with metadata (`asset_helpers_node`): which node
of the preset it is, and the UID of its model. Only marked nodes are updated or
deleted, so you can rename and move them, and rename or move the model.

- **Kept**: your own nodes (also your own StaticBody3D), scripts, groups, signals
  and other properties. A shape you set by hand, such as a box, is kept while
  collision is on.
- **Skip Collision** also deletes a shape set by hand, if it is in a marked
  CollisionShape3D. The dialog warns about it first. Settings of the deleted nodes,
  such as collision layers, are lost.
- A marked collision node with a script, group, saved signal connection or child
  nodes of yours is not deleted, it only loses its shape.
- Duplicated nodes keep the mark, so their collision is updated and deleted too.
- **Scenes from before the marks**: nodes are found by their type and mesh once,
  and marked. In these, the StaticBody3D under the mesh is taken as made by this
  tool, even if you added it yourself.

### Collision Watcher

Collision shapes made by **Create Scenes from Preset** remember their mesh. When
the mesh changes, a dialog lists the outdated shapes and offers to update them.
The check runs when the project is opened and after files are imported.

- **Skip**: you are asked again when you open the project the next time, or when
  the mesh changes again. Unticked files count as skipped.
- **Project > Tools > Check for Outdated Collisions** checks at any time. It also
  lists shapes whose mesh is missing or no longer imported as a mesh.
- Only changed triangles count, not materials or UVs. Changed import settings
  count too, if they change the triangles.
- The shape keeps its type and other properties, such as **Backface Collision**.
- **Scenes from before this tool**: run **Create Scenes from Preset** on them once,
  so that their shapes remember the mesh.
- **Not watched**: shapes made with Godot's own **Mesh** menu, and shapes inside
  binary scenes (`.scn`).

The mesh is stored as metadata of the shape, with its UID, so it is still found
after it was moved in the project.

### Add a preset

Put a script in `addons/asset_helpers/scene_builder/presets/` that extends
`../scene_preset.gd`. It appears in the dialog automatically. See
`static_model.gd` for an example. Make collision shapes with `create_shape()` from
`common/collision_source.gd`, so that the Collision Watcher can update them. Mark
added nodes with `mark()` from `common/generated_nodes.gd` to find them again.

## License

GPL-3.0-or-later
