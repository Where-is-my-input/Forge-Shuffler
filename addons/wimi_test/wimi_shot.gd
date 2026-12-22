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
	return save_image(viewport.get_texture().get_image(), path)


## Films `viewport` and saves the frames as one picture, a contact sheet, at
## `path`: the way to look at an animation. See capture() for when and what it
## takes, and grid() for how they are laid out. Start what is to be seen, then
## await this. Returns ERR_UNAVAILABLE on a headless display.
##
##   await WimiShot.save_sheet(root, "build/shots/hit.png", 6, 0.08)
static func save_sheet(viewport: Viewport, path: String, count: int = 6, every: float = 0.08, from: float = 0.0,
		crop: Rect2i = Rect2i(), columns: int = 3, cell_width: int = 640) -> Error:
	if is_headless():
		push_warning("WimiShot: headless display, nothing to capture for %s" % path)
		return ERR_UNAVAILABLE
	var images := await capture(viewport, count, every, from, crop)
	return save_image(grid(images, columns, cell_width), path)


## `count` pictures of `viewport`, `every` seconds of game time apart, the first
## one `from` seconds from now; only the part `crop` of the view, if it has a
## size. Game time is the sum of the frames' deltas: run Godot with
## `--fixed-fps 60` so that slow frames don't skip any of it. It stands still
## while Engine.time_scale is 0, and this waits. Empty on a headless display.
static func capture(viewport: Viewport, count: int, every: float, from: float = 0.0, crop: Rect2i = Rect2i()) -> Array[Image]:
	var images: Array[Image] = []
	if is_headless():
		push_warning("WimiShot: headless display, no frames to capture")
		return images
	var clock := 0.0
	for index in count:
		while clock < from + every * index:
			await viewport.get_tree().process_frame
			clock += viewport.get_process_delta_time()
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		if image == null or image.is_empty():
			return images
		images.append(image.get_region(crop) if crop.has_area() else image)
	return images


## `images` in one picture, left to right, then down, `columns` in a row, each
## `cell_width` pixels wide (0: as wide as the first) and as high as the first
## one's shape makes it. They are meant to be of one size: another shape is
## stretched. The given images aren't changed. Null without images. Needs no
## display.
static func grid(images: Array[Image], columns: int = 3, cell_width: int = 640) -> Image:
	if images.is_empty():
		return null
	var first := images[0]
	var across := maxi(columns, 1)
	var width := cell_width if cell_width > 0 else first.get_width()
	var cell := Vector2i(width, maxi(roundi(float(width) * first.get_height() / first.get_width()), 1))
	var rows := ceili(float(images.size()) / across)
	var sheet := Image.create_empty(cell.x * across, cell.y * rows, false, first.get_format())
	for index in images.size():
		var image := images[index].duplicate() as Image
		image.convert(first.get_format())
		if image.get_size() != cell:
			image.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
		var at := Vector2i(index % across, floori(float(index) / across)) * cell
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, cell), at)
	return sheet


## Saves `image` as a PNG at `path` (folders are made, and kept out of the
## editor's import). ERR_CANT_CREATE when there is no picture.
static func save_image(image: Image, path: String) -> Error:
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
