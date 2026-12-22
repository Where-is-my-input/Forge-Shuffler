class_name WimiUiPalette
extends Resource
## The few colours, sizes and fonts WimiThemeBuilder turns into a complete
## Theme. Make one in code or save it as a .tres; every field has a default (a
## neutral dark slate with a teal accent), so `WimiUiPalette.new()` already
## builds a usable theme.
##
##   var palette := WimiUiPalette.new()
##   palette.accent = Color("ff9e2c")
##   palette.font_names = PackedStringArray(["Segoe UI", "Helvetica Neue", "sans-serif"])
##   $Menu.theme = WimiThemeBuilder.build(palette)

@export_group("Colours")
## Behind everything (WimiUiFactory.background()).
@export var background: Color = Color("161a22")
## Panels and cards.
@export var panel: Color = Color("1e2430")
## Buttons and settings rows.
@export var row: Color = Color("283040")
@export var row_hover: Color = Color("323c4f")
## Text fields, slider tracks, progress bar backgrounds.
@export var field: Color = Color("12161d")
## Edges of cards, fields and popups.
@export var border: Color = Color("3b4658")
## The focus ring, the primary button, a switch that is on, progress fills.
@export var accent: Color = Color("4fd1c5")
## Text drawn on the accent colour.
@export var accent_text: Color = Color("0b1716")
@export var text: Color = Color("eef2f7")
## Row titles, help lines, secondary text.
@export var text_muted: Color = Color("9aa6b8")
@export var text_disabled: Color = Color("5f6b7c")
@export var good: Color = Color("6fdc8c")
@export var warn: Color = Color("f2b45c")
@export var danger: Color = Color("ef6f6c")

@export_group("Sizes")
@export var font_size: int = 20
@export var font_size_small: int = 16
@export var font_size_heading: int = 24
@export var font_size_title: int = 32
@export var corner_radius: int = 8
## The least height of a button or settings row, so a finger or a pad user
## always has a big target.
@export var row_height: int = 44
## Room inside a row: left/right, top/bottom.
@export var padding: Vector2 = Vector2(16, 8)
## Room inside a panel or card.
@export var panel_padding: int = 16
## Width of the focus ring; the left edge gets twice this (a bar), so focus
## reads at a glance on a TV.
@export var focus_width: int = 3

@export_group("Fonts")
## System font families tried in order (SystemFont), when no `font` is
## bundled. Empty: the engine's default font.
@export var font_names: PackedStringArray = PackedStringArray()
@export var font_weight: int = 400
@export var bold_weight: int = 700
## Add the system's CJK fonts as fallbacks (Japanese, Chinese, Korean), so
## those languages render without shipping a font.
@export var cjk_fallbacks: bool = false
## Which CJK script is tried first (Han characters differ per language):
## "ja", "zh_CN", "zh_TW" or "ko". Empty: the current locale's, else "ja".
@export var cjk_locale: String = ""
## Bundled fonts (a FontFile, or a FontVariation the game owns, with its own
## fallbacks) win over font_names. `font` is the body text; `title_font` is
## for titles, headings, buttons and tabs (null: the bold body font). A
## variable font's weights come from font_weight, bold_weight and
## title_weight through its "wght" axis; a static one is emboldened.
@export var font: Font = null
@export var title_font: Font = null
@export var title_weight: int = 700

@export_group("Shape")
## How far buttons and tabs lean, as a share of their height (the top edge
## moves right by skew x height against the bottom). Settings rows, fields
## and panels stay upright. 0: upright, the look before 1.7.
@export var skew: float = 0.0
## The most a tall button leans, in pixels. 0: no limit.
@export var max_slant: float = 0.0
## Cut (chamfered) corners this many pixels deep instead of corner_radius's
## round ones. 0: round corners.
@export var chamfer: int = 0
## Which corners are cut.
@export_flags("Top left", "Top right", "Bottom right", "Bottom left") var chamfer_corners: int = 15
## A 1 px edge round buttons and rows in `border` (the accent when hovered).
## 0: none.
@export var row_border_width: int = 0
## Diagonal stripes at the right end of a PrimaryButton.
@export var hatch: bool = false
## The selected tab (TabBar, TabContainer) filled with the accent, its text
## in accent_text, instead of a lighter row with accent text.
@export var filled_tabs: bool = false

@export_group("Depth")
## A drop shadow this many pixels wide under buttons, settings rows and
## panels. 0: none, but the one a CardPanel always has. Leaning buttons
## (`skew`) have none.
@export var shadow_size: int = 0
@export var shadow_color: Color = Color(0, 0, 0, 0.35)
@export var shadow_offset: Vector2 = Vector2(0, 3)
## An outline this wide round the letters of every Label, so they read over
## a game. 0: none.
@export var label_outline: int = 0
@export var label_outline_color: Color = Color(0, 0, 0, 0.6)

@export_group("Button states")
## The accent edge of a hovered or pressed button or settings row, in pixels.
## 0: as wide as row_border_width.
@export var hover_border: int = 0
## Captions while hovered or pressed. Transparent: `text`.
@export var text_hover: Color = Color(0, 0, 0, 0)
## A pressed button's fill and edge. Transparent: a darker `row`, a darker
## accent.
@export var row_pressed: Color = Color(0, 0, 0, 0)
@export var row_pressed_border: Color = Color(0, 0, 0, 0)
## A disabled button's fill, its edge then staying `border`. Transparent:
## `row` half faded, with a fainter edge.
@export var row_disabled: Color = Color(0, 0, 0, 0)

@export_group("Kinds")
## Corner radii of their own for text fields, sliders and progress bars.
## Under 0: corner_radius. Cut corners (`chamfer`) win.
@export var field_radius: int = -1
@export var slider_radius: int = -1
@export var bar_radius: int = -1
## Room inside a text field: left/right, top/bottom. Zero: from `padding` and
## row_height, as a row.
@export var field_padding: Vector2 = Vector2.ZERO
## Room left and right inside a panel. Under 0: panel_padding, as above and
## below.
@export var panel_padding_side: int = -1
## How thick a slider's track is.
@export var slider_height: int = 8
## Sliders without an edge round the track, and with the same fill hovered or
## focused as not.
@export var slider_plain: bool = false

@export_group("Focus")
## The focus colour. Transparent: the accent.
@export var focus: Color = Color(0, 0, 0, 0)
## Focus drawn as four corner brackets just outside the control
## (WimiBracketFrame) instead of the outline with a bar down the left.
@export var focus_brackets: bool = false
## The brackets' arm length in pixels.
@export var bracket_length: float = 14.0
## The outline the same width all round and nothing drawn over the control,
## instead of a thicker bar down the left and a faint tint.
@export var focus_even: bool = false
## A focused text field's edge: its box is drawn again, edged in this colour,
## in place of the focus mark. Transparent: the mark, as on everything else.
@export var field_focus: Color = Color(0, 0, 0, 0)

@export_group("Status bar")
## A StatusBar's fill runs from status_from (left) to status_to (right).
## Transparent: good and accent.
@export var status_from: Color = Color(0, 0, 0, 0)
@export var status_to: Color = Color(0, 0, 0, 0)


## The focus colour: `focus`, else the accent.
func focus_color() -> Color:
	return focus if focus.a > 0.0 else accent


## A StatusBar's fill colours, left and right.
func status_colors() -> PackedColorArray:
	return PackedColorArray([status_from if status_from.a > 0.0 else good, status_to if status_to.a > 0.0 else accent])


## Room inside a panel: left/right, top/bottom.
func panel_room() -> Vector2:
	return Vector2(panel_padding_side if panel_padding_side >= 0 else panel_padding, panel_padding)
