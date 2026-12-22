extends SceneTree
## Makes the small copies of the enemies' drawings that stand in the 3D room, for the kinds
## that have no 3D model yet (their textures are tools/paint_enemies.gd's):
## Art/<name>.png → assets/enemies/<name>.png, its longer side LONGEST pixels, in the
## shape the battle has always shown it: a third taller than it was drawn.
## The drawings in Art/ are only read. Run it from Git Bash, from the project's root,
## then import:
##   godot --headless --path . --log-file build/shrink.log --script res://tools/shrink_enemies.gd
##
## Each small pixel is the average of what it covers, weighed by how solid that is, so
## no dark or white line is left around the figure; then its edge is made clean: solid
## or not there, but for the flames, which stay half see-through. The faint glow round some
## heads goes: in few pixels it was a patch of loose dots.

const OUT: String = "res://assets/enemies/"
const LONGEST: int = 256
const NAMES: Array[String] = ["chupa_cu", "chupa_cu2", "chupa_cu3", "GreatoDoggo", "GreatoDoggo2", "GreatoDoggo3",
	"orc", "orc2", "orc3"]
## The battle shows the drawings this wide and this tall, of what they are.
const SHAPE: Vector2 = Vector2(0.156835, 0.205845)
## Above this it is solid; below that, gone.
const SOLID: float = 0.62
const GONE: float = 0.34


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var failed: bool = false
	for title: String in NAMES:
		var drawing: Image = Image.load_from_file(ProjectSettings.globalize_path("res://Art/%s.png" % title))
		var small: Image = shrink(drawing)
		var error: Error = small.save_png(OUT + title.to_lower() + ".png")
		print("%s: %s → %s, %s" % [title, drawing.get_size(), small.get_size(), error_string(error)])
		failed = failed or error != OK
	quit(1 if failed else 0)


func shrink(drawing: Image) -> Image:
	drawing.convert(Image.FORMAT_RGBA8)
	var shown: Vector2 = Vector2(drawing.get_size()) * SHAPE
	var size: Vector2i = Vector2i((shown * LONGEST / maxf(shown.x, shown.y)).round())
	# What can't be seen has no say in the average.
	drawing.premultiply_alpha()
	while drawing.get_width() >= size.x * 2 and drawing.get_height() >= size.y * 2:
		drawing.shrink_x2()
	drawing.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	var small: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y: int in size.y:
		for x: int in size.x:
			var color: Color = drawing.get_pixel(x, y)
			if color.a <= GONE:
				continue
			var solid: Color = Color(minf(color.r / color.a, 1.0), minf(color.g / color.a, 1.0), minf(color.b / color.a, 1.0))
			solid.a = 1.0 if color.a >= SOLID else color.a
			small.set_pixel(x, y, solid)
	small.fix_alpha_edges()
	return small
