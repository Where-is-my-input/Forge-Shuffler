class_name WimiShot
extends RefCounted
## Screenshot helpers for render checks, preview tools and store-art captures.
##
## Rendering needs a real display: run windowed (not --headless), e.g.
##   godot --path . --resolution 960x540 --script res://tools/_my_preview.gd -- --out=build/shots
## A clean log does not prove a shader compiled; look at the PNG.


## Waits `frames` drawn frames (so the scene, its shaders and any SubViewport
## caught up), then saves `viewport` as a PNG at `path` (folders are made).
## Returns ERR_UNAVAILABLE on a headless display, where nothing is drawn.
static func save(viewport: Viewport, path: String, frames: int = 3) -> Error:
	if is_headless():
		push_warning("WimiShot: headless display, nothing to capture for %s" % path)
		return ERR_UNAVAILABLE
	for i in maxi(frames, 1):
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		return ERR_CANT_CREATE
	var folder := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	_keep_out_of_import(folder)
	return image.save_png(path)


## The folder given as `--out=<dir>` (or `--out <dir>`) after `--`, else `default`.
static func out_dir(default: String = "user://shots") -> String:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i].begins_with("--out="):
			return args[i].trim_prefix("--out=")
		if args[i] == "--out" and i + 1 < args.size():
			return args[i + 1]
	return default


## Whether this run has no real display (screenshots come out empty).
static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## A SubViewport with its own 3D world, redrawn every frame, added under
## `parent`. Put a Camera3D and the subject inside, then save() it.
static func make_viewport(parent: Node, size: Vector2i = Vector2i(960, 540), transparent: bool = false) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.own_world_3d = true
	viewport.transparent_bg = transparent
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(viewport)
	return viewport


## A capture folder inside the project gets a .gdignore, so the editor does
## not import the PNGs.
static func _keep_out_of_import(folder: String) -> void:
	var global := ProjectSettings.globalize_path(folder)
	var project := ProjectSettings.globalize_path("res://")
	if not global.begins_with(project):
		return
	var marker := folder.path_join(".gdignore")
	if not FileAccess.file_exists(marker):
		var file := FileAccess.open(marker, FileAccess.WRITE)
		if file != null:
			file.close()
