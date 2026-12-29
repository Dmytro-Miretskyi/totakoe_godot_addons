@tool
extends RefCounted
## Types and hints of import options, read from the Import dock of Godot 4.8.
##
## Godot does not expose these to scripts, and .import files hold only the values.
## Options that are not listed here are shown by the type of their value.
## Keys are "option", or "importer:option" where an importer differs.

const HINTS := {
	"animation/fps": [3, 1, "1,120,1"],
	"antialiasing": [2, 2, "None,Grayscale,LCD Subpixel"],
	"atlas_file": [4, 27, "*.png"],
	"base_scale": [3, 1, "0.001,100,0.001"],
	"color_map": [27, 38, "Color;Color"],
	"columns": [2, 1, "1,1024,1,or_greater"],
	"compress": [2, 2, "Disabled,Auto"],
	"compress/channel_pack": [2, 2, "sRGB Friendly,Optimized"],
	"compress/hdr_compression": [2, 2, "Disabled,Opaque Only,Always"],
	"compress/lossy_quality": [3, 1, "0,1,0.01"],
	"compress/mode": [2, 2, "Lossless,Lossy,VRAM Compressed,VRAM Uncompressed,Basis Universal"],
	"compress/normal_map": [2, 2, "Detect,Enable,Disabled"],
	"compress/rdo_quality_loss": [3, 1, "0,10,0.001,or_greater"],
	"compress/uastc_level": [2, 2, "Fastest,Faster,Medium,Slower,Slowest"],
	"create_from": [2, 2, "Black & White,Alpha"],
	"delimiter": [2, 2, "Comma,Semicolon,Tab"],
	"detect_3d/compress_to": [2, 2, "Disabled,VRAM Compressed,Basis Universal"],
	"edit/loop_mode": [2, 2, "Detect From WAV,Disabled,Forward,Ping-Pong,Backward"],
	"fallbacks": [28, 31, "24/17:Font"],
	"fbx/embedded_image_handling": [2, 2, "Discard All Textures,Extract Textures,Embed as Basis Universal,Embed as Uncompressed"],
	"fbx/importer": [2, 2, "ufbx,FBX2glTF"],
	"fbx/naming_version": [2, 2, "Godot 4.0 or 4.1,Godot 4.2 to 4.4,Godot 4.5 or later"],
	"force/max_rate_hz": [3, 1, "11025,192000,1,exp"],
	"gltf/embedded_image_handling": [2, 2, "Discard All Textures,Extract Textures,Embed as Basis Universal,Embed as Uncompressed"],
	"gltf/naming_version": [2, 2, "Godot 4.0 or 4.1,Godot 4.2 to 4.4,Godot 4.5 or later"],
	"gltf/texture_map_mode": [2, 2, "Do Not Remap,Remap to StandardMaterial3D"],
	"hinting": [2, 2, "None,Light,Normal,Light (Except Pixel Fonts),Normal (Except Pixel Fonts)"],
	"import_mode": [2, 2, "Region,Mesh2D"],
	"import_script/path": [4, 13, "*.tres,*.res,*.gd,*.gdc"],
	"materials/extract": [2, 2, "Keep Internal,Extract Once,Extract and Overwrite"],
	"materials/extract_format": [2, 2, "Text (*.tres),Binary (*.res),Material (*.material)"],
	"materials/extract_path": [4, 14, ""],
	"meshes/light_baking": [2, 2, "Disabled,Static,Static Lightmaps,Dynamic"],
	"meshes/lightmap_texel_size": [3, 1, "0.001,100,0.001"],
	"mipmaps/limit": [2, 1, "-1,256"],
	"nodes/root_scale": [3, 1, "0.001,1000,0.001"],
	"nodes/root_script": [24, 17, "Script"],
	"nodes/root_type": [4, 23, "Node"],
	"oversampling": [3, 1, "0,10,0.1"],
	"process/channel_remap/alpha": [2, 2, "Red,Green,Blue,Alpha,Inverted Red,Inverted Green,Inverted Blue,Inverted Alpha,Unused,Zero,One"],
	"process/channel_remap/blue": [2, 2, "Red,Green,Blue,Alpha,Inverted Red,Inverted Green,Inverted Blue,Inverted Alpha,Unused,Zero,One"],
	"process/channel_remap/green": [2, 2, "Red,Green,Blue,Alpha,Inverted Red,Inverted Green,Inverted Blue,Inverted Alpha,Unused,Zero,One"],
	"process/channel_remap/red": [2, 2, "Red,Green,Blue,Alpha,Inverted Red,Inverted Green,Inverted Blue,Inverted Alpha,Unused,Zero,One"],
	"process/size_limit": [2, 1, "0,16383,1"],
	"roughness/mode": [2, 2, "Detect,Disabled,Red,Green,Blue,Alpha,Gray"],
	"roughness/src_normal": [4, 13, "*.bmp,*.dds,*.exr,*.jpeg,*.jpg,*.hdr,*.png,*.svg,*.tga,*.webp"],
	"rows": [2, 1, "1,1024,1,or_greater"],
	"saturation": [3, 1, "0.0,1.0,0.01"],
	"scaling_mode": [2, 2, "Disabled,Enabled (Integer),Enabled (Fractional)"],
	"slices/amount": [2, 1, "1,1024,1,or_greater"],
	"slices/arrangement": [2, 2, "1x6,2x3,3x2,6x1"],
	"slices/horizontal": [2, 1, "1,256,1"],
	"slices/layout": [2, 2, "Horizontal,Vertical"],
	"slices/vertical": [2, 1, "1,256,1"],
	"streaming/max_lod_override": [2, 2, "Settings,0,1,2,3,4,5,6,7,8,9,10,11,12,13"],
	"streaming/min_lod_override": [2, 2, "Settings,0,1,2,3,4,5,6,7,8,9,10,11,12,13"],
	"subpixel_positioning": [2, 2, "Disabled,Auto,One Half of a Pixel,One Quarter of a Pixel,Auto (Except Pixel Fonts)"],
	"svg/scale": [3, 1, "0.001,100,0.001"],
	"threshold": [3, 1, "0,1,0.01"],
	"2d_array_texture:compress/channel_pack": [2, 2, "sRGB Friendly,Optimized,Normal Map (RG Channels)"],
	"3d_texture:compress/channel_pack": [2, 2, "sRGB Friendly,Optimized,Normal Map (RG Channels)"],
	"cubemap_array_texture:compress/channel_pack": [2, 2, "sRGB Friendly,Optimized,Normal Map (RG Channels)"],
	"cubemap_texture:compress/channel_pack": [2, 2, "sRGB Friendly,Optimized,Normal Map (RG Channels)"],
	"streamed_texture_2d:roughness/src_normal": [4, 13, "*.bmp,*.exr,*.jpeg,*.jpg,*.hdr,*.png,*.svg,*.tga,*.webp"],
	"wav:compress/mode": [2, 2, "PCM (Uncompressed),IMA ADPCM,Quite OK Audio"],
}

## Beginnings of the options that Godot writes to the .import file but hides in the
## Import dock, because the importer has no use for them. From
## ResourceImporterScene::get_option_visibility().
const UNUSED := {
	"scene": ["mesh_library/", "array_mesh/"],
	"ArrayMesh": ["mesh_library/", "animation/", "skins/", "import_script/", "nodes/"],
	"MeshLibrary": ["array_mesh/", "animation/", "skins/", "import_script/", "nodes/"],
	"animation_library": ["mesh_library/", "array_mesh/", "animation/import", "nodes/root_type",
		"nodes/root_name", "nodes/root_script", "meshes/", "skins/"],
}
## Exceptions from UNUSED.
const USED := {
	"ArrayMesh": ["nodes/root_scale"],
	"MeshLibrary": ["nodes/root_scale"],
}


## Returns false for options that do nothing with this importer.
static func is_used(importer: String, option: String) -> bool:
	if option in USED.get(importer, []):
		return true
	return not UNUSED.get(importer, []).any(func(prefix: String) -> bool:
		# "animation/import" must not match "animation/import_rest_as_RESET".
		return option.begins_with(prefix) if prefix.ends_with("/") else option == prefix)


## Returns [type, hint, hint_string], or an empty array if the option is unknown.
static func find(importer: String, option: String) -> Array:
	return HINTS.get(importer + ":" + option, HINTS.get(option, []))
