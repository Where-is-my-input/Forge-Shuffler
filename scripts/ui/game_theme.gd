class_name GameTheme
extends RefCounted
## The game's look for panels, buttons and text: dark iron and warm gold, built
## once with wimi_ui. Set it on a screen's root Control: `theme = GameTheme.get_theme()`.
## Also the three ores' icons, the game's ore art in three colours.
##
## The game's own type variations, on top of WimiThemeBuilder's:
##   Button          ForgeButton (small and compact, for the buttons under a card)
##   Panel           ForgeSlot (what a card and its buttons sit on)
##   PanelContainer  OreCounter (an ore stock's box)
##   Label           SmallLabel, SmallMutedLabel, SmallGoldLabel (12 px)

## The forge's three ores, in the order the screen shows them.
enum Ore { ORE, REGENERATE, BUFF }

const ORE_ART: Texture2D = preload("res://Art/ore.png")
## Each ore's hue; plain ore keeps the art's green, as in battle.
const ORE_HUES: Array[float] = [-1.0, 0.56, 0.09]
## How much brighter than the art each ore is drawn.
const ORE_GAINS: Array[float] = [1.0, 1.35, 1.5]

const IRON: Color = Color("1c1716")
const GOLD: Color = Color("e8b04a")
const SMALL_FONT: int = 12

static var _theme: Theme
static var _ring_theme: Theme
static var _icons: Dictionary[Vector2i, Texture2D] = {}


## The one theme every themed screen shares.
static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## The gold ring around the focused control. For one that isn't on a themed screen, and
## draws no ring of its own.
static func focus_ring() -> StyleBox:
	return WimiThemeBuilder.focus_frame(_palette())


## The same around a line of text, a little away from its letters.
static func text_ring() -> StyleBox:
	var ring: StyleBoxFlat = WimiThemeBuilder.focus_ring(_palette())
	ring.set_expand_margin_all(4.0)
	ring.expand_margin_top = 0.0
	ring.expand_margin_bottom = 0.0
	return ring


## Only that ring, for the screens in Godot's own look (the main menu, credits, pause).
static func get_ring_theme() -> Theme:
	if _ring_theme == null:
		_ring_theme = Theme.new()
		_ring_theme.set_stylebox(&"focus", &"Button", focus_ring())
		_ring_theme.set_stylebox(&"focus", &"Label", text_ring())
	return _ring_theme


## An ore's picture, `height` pixels tall: the art, recoloured.
static func ore_icon(ore: Ore, height: int) -> Texture2D:
	var key: Vector2i = Vector2i(ore, height)
	if not _icons.has(key):
		# A copy: without a renderer, get_image() gives the texture's own image.
		var image: Image = ORE_ART.get_image().duplicate() as Image
		image.convert(Image.FORMAT_RGBA8)
		image.resize(roundi(float(height) * image.get_width() / image.get_height()), height, Image.INTERPOLATE_LANCZOS)
		_recolour(image, ORE_HUES[ore], ORE_GAINS[ore])
		_icons[key] = ImageTexture.create_from_image(image)
	return _icons[key]


static func _recolour(image: Image, hue: float, gain: float) -> void:
	if hue < 0.0:
		return
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			image.set_pixel(x, y, Color.from_hsv(hue, minf(pixel.s * 1.4, 1.0), minf(pixel.v * gain, 1.0), pixel.a))


static func _palette() -> WimiUiPalette:
	var palette: WimiUiPalette = WimiUiPalette.new()
	palette.background = Color("0f0c0c")
	palette.panel = Color(IRON, 0.88)
	palette.row = Color("3a2f2a")
	palette.row_hover = Color("54433a")
	palette.field = Color("120e0d")
	palette.border = Color("5c4a3a")
	palette.accent = GOLD
	palette.accent_text = Color("1c1006")
	palette.text = Color("f6eee0")
	palette.text_muted = Color("c2b39c")
	palette.text_disabled = Color("85796c")
	palette.danger = Color("e0483e")
	palette.font_size = 16
	palette.font_size_small = 14
	palette.font_size_heading = 20
	palette.font_size_title = 28
	palette.corner_radius = 4
	palette.row_height = 40
	palette.panel_padding = 8
	palette.row_border_width = 1
	palette.focus_width = 2
	return palette


static func _build() -> Theme:
	var palette: WimiUiPalette = _palette()
	var theme: Theme = WimiThemeBuilder.build(palette)
	_add_forge_button(theme, palette)
	theme.add_type(&"ForgeSlot")
	theme.set_type_variation(&"ForgeSlot", &"Panel")
	theme.set_stylebox(&"panel", &"ForgeSlot", WimiThemeBuilder.shaped(palette, palette.panel, palette.border, 1, Vector2.ZERO))
	theme.add_type(&"OreCounter")
	theme.set_type_variation(&"OreCounter", &"PanelContainer")
	theme.set_stylebox(&"panel", &"OreCounter", WimiThemeBuilder.shaped(palette, palette.panel, palette.border, 1, Vector2(10, 4)))
	theme.set_stylebox(&"focus", &"Label", text_ring())
	theme.set_constant(&"min_width", WimiHoverTip.TYPE, WimiHoverTip.DEFAULT_WIDTH)
	_add_small_label(theme, &"SmallLabel", palette.text)
	_add_small_label(theme, &"SmallMutedLabel", palette.text_muted)
	_add_small_label(theme, &"SmallGoldLabel", palette.accent)
	return theme


static func _add_forge_button(theme: Theme, palette: WimiUiPalette) -> void:
	var type: StringName = &"ForgeButton"
	var margin: Vector2 = Vector2(7, 2)
	var pressed: StyleBox = WimiThemeBuilder.shaped(palette, palette.row.darkened(0.3), palette.accent, 1, margin)
	theme.add_type(type)
	theme.set_type_variation(type, &"Button")
	theme.set_stylebox(&"normal", type, WimiThemeBuilder.shaped(palette, palette.row, palette.border, 1, margin))
	theme.set_stylebox(&"hover", type, WimiThemeBuilder.shaped(palette, palette.row_hover, palette.accent, 1, margin))
	theme.set_stylebox(&"pressed", type, pressed)
	theme.set_stylebox(&"hover_pressed", type, pressed)
	theme.set_stylebox(&"disabled", type, WimiThemeBuilder.shaped(palette, palette.field, Color(palette.border, 0.45), 1, margin))
	theme.set_font_size(&"font_size", type, 13)
	theme.set_constant(&"h_separation", type, 4)
	theme.set_color(&"icon_disabled_color", type, Color(1, 1, 1, 0.35))


static func _add_small_label(theme: Theme, type: StringName, color: Color) -> void:
	theme.add_type(type)
	theme.set_type_variation(type, &"Label")
	theme.set_font_size(&"font_size", type, SMALL_FONT)
	theme.set_color(&"font_color", type, color)
