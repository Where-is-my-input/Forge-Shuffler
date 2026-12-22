extends WimiTestCase
## WimiShot's contact sheet: the grid, from given images (it needs no display),
## saving one, and what a headless run gets. The capture itself needs a window.

const COLORS: Array[Color] = [Color.RED, Color.GREEN, Color.BLUE, Color.WHITE]


func _image(color: Color, size: Vector2i = Vector2i(40, 20), format: Image.Format = Image.FORMAT_RGB8) -> Image:
	var image := Image.create_empty(size.x, size.y, false, format)
	image.fill(color)
	return image


func _images() -> Array[Image]:
	var images: Array[Image] = []
	for color in COLORS:
		images.append(_image(color))
	return images


func test_a_grid_goes_left_to_right_then_down() -> void:
	var sheet := WimiShot.grid(_images(), 3, 20)
	check_eq(sheet.get_size(), Vector2i(60, 20), "three across, two down, each 20 wide in the frames' shape")
	for index in COLORS.size():
		var corner := Vector2i(index % 3, floori(index / 3.0)) * Vector2i(20, 10)
		for at: Vector2i in [corner, corner + Vector2i(19, 9)]:
			check_near(sheet.get_pixelv(at), COLORS[index], 0.02, "frame %d fills its cell (%s)" % [index, at])
	check_near(sheet.get_pixel(30, 15), Color.BLACK, 0.02, "the cells left over are empty")


func test_a_grid_of_other_columns_and_widths() -> void:
	check_eq(WimiShot.grid(_images(), 2, 0).get_size(), Vector2i(80, 40), "width 0: the frames' own size")
	check_eq(WimiShot.grid(_images(), 1, 20).get_size(), Vector2i(20, 40), "one column")
	check_eq(WimiShot.grid(_images(), 0, 20).get_size(), Vector2i(20, 40), "never fewer than one")
	check_eq(WimiShot.grid(_images().slice(0, 1)).get_size(), Vector2i(1920, 320), "by default three of 640 across")
	check(WimiShot.grid([] as Array[Image]) == null, "no images, no picture")


func test_a_grid_leaves_its_images_alone_and_takes_mixed_ones() -> void:
	var images: Array[Image] = [_image(Color.RED), _image(Color.BLUE, Vector2i(80, 40), Image.FORMAT_RGBA8)]
	var sheet := WimiShot.grid(images, 2, 20)
	check_eq(sheet.get_size(), Vector2i(40, 10), "cells of the first one's shape")
	check_near(sheet.get_pixel(30, 5), Color.BLUE, 0.02, "one of another size and format is brought to them")
	check_eq([images[0].get_size(), images[1].get_size()], [Vector2i(40, 20), Vector2i(80, 40)], "the given images keep their size")
	check_eq(images[1].get_format(), Image.FORMAT_RGBA8, "and format")


func test_save_image() -> void:
	var path := temp_dir().path_join("sheets/colors.png")
	check_eq(WimiShot.save_image(WimiShot.grid(_images(), 2, 0), path), OK, "saved, its folder made")
	var back := Image.load_from_file(path)
	check(back != null and back.get_size() == Vector2i(80, 40), "and read back whole")
	check_eq(WimiShot.save_image(null, path), ERR_CANT_CREATE, "no picture: an error")


func test_a_headless_run_captures_nothing() -> void:
	if not WimiShot.is_headless():
		return
	var path := temp_dir().path_join("sheet.png")
	check_eq(await WimiShot.save_sheet(tree.root, path), ERR_UNAVAILABLE, "save_sheet says so")
	check(not FileAccess.file_exists(path), "and saves nothing")
	check_eq((await WimiShot.capture(tree.root, 3, 0.1)).size(), 0, "no frames")
