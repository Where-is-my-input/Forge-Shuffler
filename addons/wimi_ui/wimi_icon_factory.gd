class_name WimiIconFactory
extends RefCounted
## Small vector icons drawn at runtime from SVG strings: no image files to
## import, any size and colour, each texture made once and shared.
##
##   var close := WimiIconFactory.icon("close", Color.WHITE, 32)
##   WimiIconFactory.register("coin", '<circle cx="32" cy="32" r="20" fill="$ACCENT" fill-opacity=".3"/>')
##   $Coins.texture = WimiIconFactory.icon("coin", Color.GOLD, 24)
##
## A drawing is the inside of a 64 x 64 SVG whose group strokes with the
## icon's colour (round caps and joins, `stroke` wide, no fill); "$ACCENT" in
## it is that colour too, for fills. A handful of generic icons are built in
## (see BUILT_IN); register() adds or replaces one. All static.

## The built-in drawings, 64 x 64.
const BUILT_IN := {
	"close": '<path d="m16 16 32 32m0-32L16 48"/>',
	"check": '<path d="m13 34 12 12 26-28"/>',
	"plus": '<path d="M32 12v40M12 32h40"/>',
	"minus": '<path d="M12 32h40"/>',
	"info": '<circle cx="32" cy="32" r="24"/><path d="M32 29v18m-5 0h10"/><circle cx="32" cy="18" r="2"/>',
	"reset": '<path d="M12 28a21 21 0 1 1 4 20M12 12v16h16"/>',
	"play": '<path d="m20 10 32 22-32 22z" fill="$ACCENT" fill-opacity=".3"/>',
	"back": '<path d="M40 12 20 32l20 20"/>',
	"next": '<path d="m24 12 20 20-20 20"/>',
	"lock": '<rect x="14" y="27" width="36" height="29" rx="4" fill="$ACCENT" fill-opacity=".16"/><path d="M22 27V18c0-16 20-16 20 0v9M32 38v8"/>',
	"heart": '<path d="M32 55 10 34C-5 14 19 1 32 18 45 1 69 14 54 34z" fill="$ACCENT" fill-opacity=".22"/>',
	"bolt": '<path d="M36 5 13 35h17l-3 24 24-32H35z" fill="$ACCENT" fill-opacity=".3"/>',
	"move": '<path d="M32 6v52M6 32h52M23 15l9-9 9 9M23 49l9 9 9-9M15 23l-9 9 9 9M49 23l9 9-9 9"/>',
	"stop": '<path d="m22 7 20 0 15 15v20L42 57H22L7 42V22z" fill="$ACCENT" fill-opacity=".16"/><rect x="23" y="23" width="18" height="18" rx="2" fill="$ACCENT"/>',
	"crosshair": '<circle cx="32" cy="32" r="18"/><path d="M32 6v14M32 44v14M6 32h14M44 32h14"/><circle cx="32" cy="32" r="2.5" fill="$ACCENT"/>',
	"shield": '<path d="M32 6 53 14v16c0 14-9 22-21 28-12-6-21-14-21-28V14z" fill="$ACCENT" fill-opacity=".16"/><path d="M32 22v18m-9-9h18"/>',
	"crate": '<path d="M32 6 54 18v28L32 58 10 46V18z" fill="$ACCENT" fill-opacity=".12"/><path d="m10 18 22 12 22-12M32 30v28"/>',
	"gear": '<circle cx="32" cy="32" r="15" fill="$ACCENT" fill-opacity=".16"/><circle cx="32" cy="32" r="6"/><g stroke-width="8" stroke-linecap="butt"><path d="M32 7v9M32 48v9M7 32h9M48 32h9M14.3 14.3l6.4 6.4M43.3 43.3l6.4 6.4M14.3 49.7l6.4-6.4M43.3 20.7l6.4-6.4"/></g>',
	"hanger": '<path d="M26 16a6 6 0 1 1 6 6v8M32 30 6 49h52z"/>',
	"power": '<path d="M32 7v23"/><path d="M19 15a21 21 0 1 0 26 0"/>',
	"warning": '<path d="M32 7 59 55H5z" fill="$ACCENT" fill-opacity=".16"/><path d="M32 24v15"/><circle cx="32" cy="47" r="2.5" fill="$ACCENT"/>',
	"film": '<rect x="10" y="12" width="44" height="40" rx="3" fill="$ACCENT" fill-opacity=".12"/><path d="M20 12v40M44 12v40M10 22h10M10 32h10M10 42h10M44 22h10M44 32h10M44 42h10"/>',
}
## Drawn for a key nobody registered.
const MISSING := '<rect x="12" y="12" width="40" height="40" rx="6" stroke-dasharray="4 6"/><path d="M24 32h16M32 24v16"/>'

static var _drawings: Dictionary = {}
static var _cache: Dictionary = {}


## Adds or replaces the drawing `key` (the inside of a 64 x 64 SVG; see the
## class doc). Textures made from the old drawing are forgotten.
static func register(key: String, drawing: String) -> void:
	_drawings[key] = drawing
	for cached: String in _cache.keys():
		if cached.begins_with(key + "|"):
			_cache.erase(cached)


## Whether `key` has a drawing (registered or built in).
static func has_icon(key: String) -> bool:
	return _drawings.has(key) or BUILT_IN.has(key)


## The icon `key` in `color`, `size` pixels square, strokes `stroke` wide (in
## the 64-unit drawing). Made once, then shared. A dashed box for an unknown
## key.
static func icon(key: String, color: Color = Color.WHITE, size: int = 64, stroke: float = 3.0) -> Texture2D:
	var cache_key := "%s|%s|%d|%.2f" % [key, color.to_html(true), size, stroke]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var drawing: String = _drawings.get(key, BUILT_IN.get(key, MISSING))
	var made := from_svg(drawing, color, size, stroke)
	if made != null:
		_cache[cache_key] = made
	return made


## An ImageTexture from `drawing` (see the class doc) - not cached.
static func from_svg(drawing: String, color: Color, size: int = 64, stroke: float = 3.0) -> ImageTexture:
	var hex := "#" + color.to_html(false)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><g fill="none" stroke="%s" stroke-opacity="%.3f" stroke-width="%.2f" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' \
			% [hex, color.a, stroke, drawing.replace("$ACCENT", hex)]
	var image := Image.new()
	if image.load_svg_from_string(svg, maxf(size, 1) / 64.0) != OK:
		push_warning("WimiIconFactory: could not draw an icon")
		return null
	return ImageTexture.create_from_image(image)


## Forgets every made texture (after a palette change, say).
static func clear_cache() -> void:
	_cache.clear()
