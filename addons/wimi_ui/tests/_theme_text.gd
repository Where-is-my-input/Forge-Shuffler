extends RefCounted
## A Theme as text, a line for each of its items, sorted: two themes are the same look
## when their lines are, and what differs can be read. (Not a suite: see _ui_case.gd.)

## The parts of a StyleBox that aren't written when they are as a new one has them.
const FLAT := ["bg_color", "draw_center", "skew", "corner_radius_top_left", "corner_radius_top_right",
	"corner_radius_bottom_right", "corner_radius_bottom_left", "corner_detail", "border_width_left", "border_width_top",
	"border_width_right", "border_width_bottom", "border_color", "border_blend", "expand_margin_left", "expand_margin_top",
	"expand_margin_right", "expand_margin_bottom", "shadow_color", "shadow_size", "shadow_offset", "anti_aliasing"]
const LINE := ["color", "thickness", "vertical", "grow_begin", "grow_end"]
const MARGINS := ["content_margin_left", "content_margin_top", "content_margin_right", "content_margin_bottom"]


static func lines(theme: Theme) -> PackedStringArray:
	var out := PackedStringArray()
	out.append("default_font_size = %d" % theme.default_font_size)
	out.append("default_font = %s" % _font(theme.default_font))
	for type in theme.get_type_list():
		if theme.get_type_variation_base(type) != &"":
			out.append("%s is a %s" % [type, theme.get_type_variation_base(type)])
		for item in theme.get_color_list(type):
			out.append("%s/colors/%s = %s" % [type, item, theme.get_color(item, type).to_html()])
		for item in theme.get_constant_list(type):
			out.append("%s/constants/%s = %d" % [type, item, theme.get_constant(item, type)])
		for item in theme.get_font_size_list(type):
			out.append("%s/font_sizes/%s = %d" % [type, item, theme.get_font_size(item, type)])
		for item in theme.get_font_list(type):
			out.append("%s/fonts/%s = %s" % [type, item, _font(theme.get_font(item, type))])
		for item in theme.get_icon_list(type):
			var image := theme.get_icon(item, type).get_image()
			out.append("%s/icons/%s = %s %d" % [type, item, image.get_size(), hash(image.get_data())])
		for item in theme.get_stylebox_list(type):
			out.append("%s/styles/%s = %s" % [type, item, style(theme.get_stylebox(item, type))])
	out.sort()
	return out


static func style(box: StyleBox) -> String:
	if box == null:
		return "none"
	var kind := box.get_class()
	var names: Array = MARGINS.duplicate()
	if box is StyleBoxFlat:
		names.append_array(FLAT)
	elif box is StyleBoxLine:
		names.append_array(LINE)
	var script := box.get_script() as Script
	if script != null:
		kind = script.get_global_name()
		for property: Dictionary in script.get_script_property_list():
			if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				names.append(property["name"])
	var plain: StyleBox = (script as GDScript).new() if script != null else ClassDB.instantiate(box.get_class())
	var parts := PackedStringArray()
	for property: String in names:
		var value: Variant = box.get(property)
		if value is StyleBox:
			parts.append("%s=(%s)" % [property, style(value as StyleBox)])
		elif value != plain.get(property):
			parts.append("%s=%s" % [property, (value as Color).to_html() if value is Color else str(value)])
	return ("%s %s" % [kind, " ".join(parts)]).strip_edges()


static func _font(font: Font) -> String:
	if font == null:
		return "none"
	var variation := font as FontVariation
	return font.get_class() if variation == null else "FontVariation embolden=%s" % variation.variation_embolden
