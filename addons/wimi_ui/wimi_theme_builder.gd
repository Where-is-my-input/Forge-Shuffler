class_name WimiThemeBuilder
extends RefCounted
## Builds a complete Theme in code from a WimiUiPalette: no .tres to hand-edit,
## and one palette change restyles every screen.
##
##   $Menu.theme = WimiThemeBuilder.build()                 # the default palette
##   get_tree().root.theme = WimiThemeBuilder.build(palette) # the whole game
##
## Every focusable control gets the same loud focus mark (an accent outline
## with a thicker bar down the left, or corner brackets with the palette's
## `focus_brackets`), since focus is all a pad player sees of where they are.
## Rows are at least `row_height` tall.
##
## Type variations - set a Control's `theme_type_variation` to one:
##   Button          PrimaryButton (accent fill; striped at its right end with
##                   the palette's `hatch`), SecondaryButton (an accent
##                   outline), TabButton (a toggle: filled with the accent
##                   while pressed, for tabs made of buttons), DangerButton
##                   (red text), FlatButton (no fill until hovered or focused)
##   Label           TitleLabel, HeadingLabel (bold), MutedLabel, HelpLabel
##                   (small, muted), GoodLabel, WarningLabel, DangerLabel
##   PanelContainer  CardPanel (a bordered card), ToastPanel (WimiToastLog),
##                   WarningPanel (a warn-coloured edge and tint)
##   ProgressBar     StatusBar (WimiStatusBar: a status_from → status_to fill
##                   and diamond pips)
## and the type WimiRow holds the colours WimiCycler, WimiNumberRow and
## WimiToggleRow draw with: title_color, arrow_color, arrow_focus_color, and
## the stylebox `row` (the upright row box WimiNumberRow's row_look uses).
##
## The palette's shape options give the slanted, cut-corner look: `skew`
## leans buttons and tabs (WimiShapeBox keeps them inside their rects),
## `chamfer` cuts corners instead of rounding them (StyleBoxFlat with
## corner_detail 1), `focus_brackets` draws focus as WimiBracketFrame. With
## them all off the theme is the look before 1.7.
##
## Its depth, button-state and per-kind options (a drop shadow, outlined
## labels, an accent edge on hover, corners and room of one kind's own, an even
## focus outline) are off by default too: tests/_default_theme.txt holds what a
## default palette builds.
##
## Fonts: the palette's bundled `font` and `title_font` if set, else
## SystemFonts from font_names. system_font() and cjk_fallbacks() also work on
## their own.

## The theme type holding the row widgets' colours.
const ROW_TYPE := &"WimiRow"

## System families with CJK glyphs, per script, on Windows, macOS and Linux.
## Only names: the fonts are the system's own.
const CJK_FAMILIES := {
	"ja": ["Yu Gothic UI", "Meiryo UI", "Meiryo", "Hiragino Sans", "Hiragino Kaku Gothic ProN", "Noto Sans CJK JP", "Noto Sans JP", "MS Gothic"],
	"zh_CN": ["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "SimHei"],
	"zh_TW": ["Microsoft JhengHei UI", "Microsoft JhengHei", "PingFang TC", "Noto Sans CJK TC"],
	"ko": ["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "Gulim"],
}
## Tried last, for any other glyph the main font lacks.
const OTHER_FAMILIES := ["Segoe UI", "Helvetica Neue", "Arial", "Noto Sans", "DejaVu Sans", "sans-serif"]
## The weight CJK fallbacks are loaded at: strokes stay apart at small sizes.
const CJK_WEIGHT := 500

## Every button-like type that gets the row look.
const ROW_TYPES: Array[StringName] = [&"Button", &"OptionButton", &"CheckBox", &"CheckButton", &"MenuButton", &"ColorPickerButton"]
## The settings-row types among them: they stay upright when buttons lean.
const SETTING_TYPES: Array[StringName] = [&"OptionButton", &"CheckBox", &"CheckButton", &"MenuButton", &"ColorPickerButton"]
## The theme type WimiStatusBar draws from.
const STATUS_TYPE := &"StatusBar"
## Chamfer corner flags (WimiUiPalette.chamfer_corners).
const CORNER_TOP_LEFT := 1
const CORNER_TOP_RIGHT := 2
const CORNER_BOTTOM_RIGHT := 4
const CORNER_BOTTOM_LEFT := 8

static var _system_fonts: Dictionary = {}


## A complete Theme for `palette` (the default palette when null).
static func build(palette: WimiUiPalette = null) -> Theme:
	var p := palette if palette != null else WimiUiPalette.new()
	var t := Theme.new()
	t.default_font_size = p.font_size
	var font := default_font(p)
	if font != null:
		t.default_font = font
	var bold := bold_font(p)
	var title := title_font(p)
	_rows(t, p)
	_switches(t, p)
	_variations(t, p, bold)
	_fields(t, p)
	_ranges(t, p)
	_panels(t, p)
	_lists(t, p)
	_labels(t, p, bold)
	if p.title_font != null:
		_title_fonts(t, title, font)
	t.set_color(&"title_color", ROW_TYPE, p.text_muted)
	t.set_color(&"arrow_color", ROW_TYPE, p.text_muted)
	t.set_color(&"arrow_focus_color", ROW_TYPE, p.focus_color())
	return t


## The palette's main font: its bundled `font` (with the system's CJK fonts
## after it if cjk_fallbacks), else its font_names as a SystemFont, else (with
## CJK fallbacks asked for) the engine's default font with them, else null
## (the theme then keeps the engine's default).
static func default_font(palette: WimiUiPalette) -> Font:
	var fallbacks: Array[Font] = []
	if palette.cjk_fallbacks:
		fallbacks = cjk_fallbacks(palette.cjk_locale)
	if palette.font != null:
		if fallbacks.is_empty() and palette.font_weight == 400:
			return palette.font
		var bundled := weighted(palette.font, palette.font_weight)
		bundled.fallbacks = fallbacks
		return bundled
	if not palette.font_names.is_empty():
		var system := SystemFont.new()
		system.font_names = palette.font_names
		system.font_weight = palette.font_weight
		system.fallbacks = fallbacks
		return system
	if fallbacks.is_empty():
		return null
	var variation := FontVariation.new()
	variation.base_font = ThemeDB.fallback_font
	variation.fallbacks = fallbacks
	return variation


## A bold face of the palette's font: the bundled font at bold_weight, the
## same families at bold_weight, or the default font emboldened.
static func bold_font(palette: WimiUiPalette) -> Font:
	if palette.font != null:
		return weighted(default_font(palette), palette.bold_weight)
	if not palette.font_names.is_empty():
		var system := SystemFont.new()
		system.font_names = palette.font_names
		system.font_weight = palette.bold_weight
		var main := default_font(palette)
		if main != null:
			system.fallbacks = main.fallbacks
		return system
	var variation := FontVariation.new()
	var base := default_font(palette)
	variation.base_font = base if base != null else ThemeDB.fallback_font
	variation.variation_embolden = 0.7
	return variation


## The font for titles, headings, buttons and tabs: the palette's title_font
## at title_weight, falling back to the main font for any glyph it lacks
## (Cyrillic, CJK, symbols); without one, the bold font.
static func title_font(palette: WimiUiPalette) -> Font:
	if palette.title_font == null:
		return bold_font(palette)
	var title := weighted(palette.title_font, palette.title_weight)
	var main := default_font(palette)
	if main != null:
		title.fallbacks = [main]
	return title


## `base` at `weight`: through its "wght" axis when it is a variable font,
## else emboldened from 600 up.
static func weighted(base: Font, weight: int) -> FontVariation:
	var variation := FontVariation.new()
	variation.base_font = base
	var axis := TextServerManager.get_primary_interface().name_to_tag("wght")
	if base != null and base.get_supported_variation_list().has(axis):
		variation.variation_opentype = {axis: weight}
	elif weight >= 600:
		variation.variation_embolden = 0.7 * (weight - 400) / 300.0
	return variation


## A SystemFont trying `names` in order at `weight`, shared per name list.
static func system_font(names: PackedStringArray, weight: int = 400) -> SystemFont:
	var key := "%s@%d" % [",".join(names), weight]
	if not _system_fonts.has(key):
		var font := SystemFont.new()
		font.font_names = names
		font.font_weight = weight
		_system_fonts[key] = font
	return _system_fonts[key]


## SystemFonts covering Japanese, Chinese and Korean - `locale`'s script first
## (its Han characters are drawn the way its readers write them), then a
## general UI family. `locale` "" uses the current locale; any non-CJK locale
## puts Japanese first.
static func cjk_fallbacks(locale: String = "") -> Array[Font]:
	var first := cjk_script(locale if locale != "" else TranslationServer.get_locale())
	var order: Array[String] = ["ja", "zh_CN", "zh_TW", "ko"]
	order.erase(first)
	order.push_front(first)
	var out: Array[Font] = []
	for script in order:
		var names: Array = CJK_FAMILIES[script]
		out.append(system_font(PackedStringArray(names), CJK_WEIGHT))
	out.append(system_font(PackedStringArray(OTHER_FAMILIES), 400))
	return out


## Gives `font` (ThemeDB.fallback_font when null: every control and drawn
## string without a theme font) the CJK fallbacks for `locale`.
static func apply_cjk_fallbacks(font: Font = null, locale: String = "") -> void:
	var target := font if font != null else ThemeDB.fallback_font
	if target != null:
		target.fallbacks = cjk_fallbacks(locale)


## The CJK_FAMILIES key for a locale ("ja_JP" -> "ja", "zh_Hant_TW" ->
## "zh_TW", "zh-HK" -> "zh_TW"), "ja" for anything else.
static func cjk_script(locale: String) -> String:
	var code := locale.replace("-", "_").to_lower()
	if code.begins_with("ko"):
		return "ko"
	if code.begins_with("zh"):
		return "zh_TW" if code.contains("hant") or code.ends_with("_tw") or code.ends_with("_hk") or code.ends_with("_mo") else "zh_CN"
	return "ja"


## A rounded flat box: `margin` is the content room left/right and top/bottom.
static func box(color: Color, radius: int = 8, border_color: Color = Color(0, 0, 0, 0), border_width: int = 0, margin: Vector2 = Vector2(16, 8)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.content_margin_left = margin.x
	style.content_margin_right = margin.x
	style.content_margin_top = margin.y
	style.content_margin_bottom = margin.y
	style.anti_aliasing = true
	return style


## Cuts `style`'s `corners` (CORNER_* flags) `depth` pixels deep, straight
## (corner_detail 1), and squares the others. Returns `style`.
static func chamfer(style: StyleBoxFlat, depth: int, corners: int = 15) -> StyleBoxFlat:
	style.corner_detail = 1
	style.corner_radius_top_left = depth if corners & CORNER_TOP_LEFT else 0
	style.corner_radius_top_right = depth if corners & CORNER_TOP_RIGHT else 0
	style.corner_radius_bottom_right = depth if corners & CORNER_BOTTOM_RIGHT else 0
	style.corner_radius_bottom_left = depth if corners & CORNER_BOTTOM_LEFT else 0
	return style


## A box in the palette's shape: chamfered when the palette cuts corners
## (`extra` pixels deeper for a bigger panel), else rounded by corner_radius +
## extra.
static func shaped(palette: WimiUiPalette, color: Color, border_color: Color = Color(0, 0, 0, 0), border_width: int = 0, margin: Vector2 = Vector2(16, 8), extra: int = 0) -> StyleBoxFlat:
	var style := box(color, palette.corner_radius + extra, border_color, border_width, margin)
	if palette.chamfer > 0:
		chamfer(style, palette.chamfer + extra, palette.chamfer_corners)
	return style


## `style` with the palette's drop shadow, if it has one. Returns `style`.
static func shadowed(palette: WimiUiPalette, style: StyleBoxFlat) -> StyleBoxFlat:
	if palette.shadow_size > 0:
		style.shadow_color = palette.shadow_color
		style.shadow_size = palette.shadow_size
		style.shadow_offset = palette.shadow_offset
	return style


## `style` leaning by the palette's skew (a WimiShapeBox), or `style` itself
## when the palette stands upright.
static func slanted(palette: WimiUiPalette, style: StyleBoxFlat) -> StyleBox:
	if is_zero_approx(palette.skew):
		return style
	return WimiShapeBox.wrap(style, palette.skew, palette.max_slant)


## The focus ring drawn over a focused control: an accent outline, a bar down
## the left twice as thick, and a faint lighter fill (neither of those with the
## palette's `focus_even`).
static func focus_ring(palette: WimiUiPalette) -> StyleBoxFlat:
	var style := box(Color(1, 1, 1, 0.06), palette.corner_radius, palette.focus_color(), palette.focus_width, Vector2.ZERO)
	if palette.focus_even:
		style.bg_color = Color(0, 0, 0, 0)
	else:
		style.border_width_left = palette.focus_width * 2
	if palette.chamfer > 0:
		chamfer(style, palette.chamfer, palette.chamfer_corners)
	return style


## The palette's focus mark: corner brackets (WimiBracketFrame) with
## `focus_brackets`, else focus_ring().
static func focus_frame(palette: WimiUiPalette) -> StyleBox:
	if not palette.focus_brackets:
		return focus_ring(palette)
	var frame := WimiBracketFrame.make(palette.focus_color(), palette.focus_width, palette.bracket_length, palette.focus_width + 1)
	frame.fill = Color(palette.focus_color(), 0.08)
	return frame


## The colour `item` of WimiRow from `control`'s theme, else `fallback`.
static func row_color(control: Control, item: StringName, fallback: Color) -> Color:
	if control.has_theme_color(item, ROW_TYPE):
		return control.get_theme_color(item, ROW_TYPE)
	return fallback


## A switch icon `size` big: on is an accent pill with its knob at the right,
## off an outlined pill with its knob at the left. Drawn pixel by pixel.
static func switch_icon(on: bool, disabled: bool, palette: WimiUiPalette, size: Vector2i) -> ImageTexture:
	var w := size.x
	var h := size.y
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var radius := h / 2.0
	var knob_radius := radius - maxf(3.0, h * 0.18)
	var knob := Vector2(w - radius, radius) if on else Vector2(radius, radius)
	var fill := palette.accent if on else Color(0, 0, 0, 0)
	var outline := palette.accent if on else palette.text_muted
	var knob_color := palette.accent_text if on else palette.text_muted
	var alpha := 0.4 if disabled else 1.0
	for y in h:
		for x in w:
			var point := Vector2(x + 0.5, y + 0.5)
			var along := clampf(point.x, radius, w - radius)
			var to_pill := point.distance_to(Vector2(along, radius)) - (radius - 0.5)
			var inside := clampf(0.5 - to_pill, 0.0, 1.0)
			var ring := clampf(1.5 - absf(to_pill + 1.0), 0.0, 1.0)
			var color := Color(fill, fill.a * inside)
			color = color.blend(Color(outline, ring * inside))
			var to_knob := point.distance_to(knob) - knob_radius
			color = color.blend(Color(knob_color, clampf(0.5 - to_knob, 0.0, 1.0)))
			color.a *= alpha
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


## Top/bottom content room that makes a one-line row `row_height` tall.
static func _row_margin(p: WimiUiPalette) -> float:
	return maxf(p.padding.y, (p.row_height - p.font_size * 1.4) * 0.5)


## The row look in one state: `fill`, with an edge in `edge`, `width` pixels wide
## (0: the palette's row edge).
static func _row_box(p: WimiUiPalette, fill: Color, edge: Color, margin: Vector2, width: int = 0) -> StyleBoxFlat:
	var edge_width := (width if width > 0 else p.row_border_width) if edge.a > 0.0 else 0
	return shaped(p, fill, edge if edge_width > 0 else Color(0, 0, 0, 0), edge_width, margin)


## `style` with the corner radius of its own kind of control: `radius`, if it is
## set (not under 0) and the palette doesn't cut corners. Returns `style`.
static func _rounded(p: WimiUiPalette, style: StyleBoxFlat, radius: int) -> StyleBoxFlat:
	if radius >= 0 and p.chamfer <= 0:
		style.set_corner_radius_all(radius)
	return style


static func _rows(t: Theme, p: WimiUiPalette) -> void:
	var margin := Vector2(p.padding.x, _row_margin(p))
	var normal := shadowed(p, _row_box(p, p.row, p.border, margin))
	var hover := shadowed(p, _row_box(p, p.row_hover, p.accent, margin, p.hover_border))
	var held := p.row_pressed if p.row_pressed.a > 0.0 else p.row.darkened(0.2)
	var held_edge := p.row_pressed_border if p.row_pressed_border.a > 0.0 else p.accent.darkened(0.2)
	var pressed := shadowed(p, _row_box(p, held, held_edge, margin, p.hover_border))
	var disabled := _row_box(p, Color(p.row, p.row.a * 0.5), Color(p.border, 0.4), margin)
	if p.row_disabled.a > 0.0:
		disabled = _row_box(p, p.row_disabled, p.border, margin)
	shadowed(p, disabled)
	var focus := focus_frame(p)
	for type in ROW_TYPES:
		# Buttons lean with the palette's skew; settings rows stay upright.
		var lean := type == &"Button"
		for state: String in ["normal", "normal_mirrored"]:
			t.set_stylebox(state, type, slanted(p, normal) if lean else normal)
		for state: String in ["hover", "hover_mirrored"]:
			t.set_stylebox(state, type, slanted(p, hover) if lean else hover)
		for state: String in ["pressed", "pressed_mirrored", "hover_pressed", "hover_pressed_mirrored"]:
			t.set_stylebox(state, type, slanted(p, pressed) if lean else pressed)
		for state: String in ["disabled", "disabled_mirrored"]:
			t.set_stylebox(state, type, slanted(p, disabled) if lean else disabled)
		t.set_stylebox(&"focus", type, focus)
		_text_colors(t, type, p.text, p.text_disabled)
		if p.text_hover.a > 0.0:
			for item: StringName in [&"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"]:
				t.set_color(item, type, p.text_hover)
		t.set_font_size(&"font_size", type, p.font_size)
	# WimiNumberRow's box: a settings row, upright.
	t.set_stylebox(&"row", ROW_TYPE, normal)
	# A switch row looks the same on or off: the switch says which.
	for type: StringName in [&"CheckBox", &"CheckButton"]:
		t.set_stylebox(&"pressed", type, normal)
		t.set_stylebox(&"hover_pressed", type, hover)
		t.set_constant(&"h_separation", type, int(p.padding.x))
	t.set_constant(&"h_separation", &"OptionButton", int(p.padding.x * 0.75))


static func _switches(t: Theme, p: WimiUiPalette) -> void:
	var height := maxi(16, roundi(p.font_size * 1.3))
	var size := Vector2i(roundi(height * 2.1), height)
	var on := switch_icon(true, false, p, size)
	var off := switch_icon(false, false, p, size)
	var on_dim := switch_icon(true, true, p, size)
	var off_dim := switch_icon(false, true, p, size)
	for type: StringName in [&"CheckBox", &"CheckButton"]:
		for suffix: String in ["", "_mirrored"]:
			t.set_icon("checked" + suffix, type, on)
			t.set_icon("unchecked" + suffix, type, off)
			t.set_icon("checked_disabled" + suffix, type, on_dim)
			t.set_icon("unchecked_disabled" + suffix, type, off_dim)
	t.set_icon(&"radio_checked", &"CheckBox", on)
	t.set_icon(&"radio_unchecked", &"CheckBox", off)
	t.set_icon(&"radio_checked_disabled", &"CheckBox", on_dim)
	t.set_icon(&"radio_unchecked_disabled", &"CheckBox", off_dim)


## A PrimaryButton state: the accent box, leaning, striped with `hatch` (its
## caption `right` pixels clear of the right edge).
static func _primary(p: WimiUiPalette, color: Color, margin: Vector2, right: float) -> StyleBox:
	var flat := shadowed(p, shaped(p, color, Color(0, 0, 0, 0), 0, margin))
	flat.content_margin_right = right
	if not p.hatch:
		return slanted(p, flat)
	var style := WimiShapeBox.wrap(flat, p.skew, p.max_slant)
	style.hatch_color = Color(p.accent.lightened(0.55), 0.75)
	return style


static func _variations(t: Theme, p: WimiUiPalette, bold: Font) -> void:
	var margin := Vector2(p.padding.x, _row_margin(p))
	# With hatching the caption keeps clear of the stripes at the right end.
	var primary_margin := Vector2(margin.x, margin.y)
	var primary_right := margin.x + (p.font_size * 2.0 if p.hatch else 0.0)
	t.add_type(&"PrimaryButton")
	t.set_type_variation(&"PrimaryButton", &"Button")
	t.set_font(&"font", &"PrimaryButton", bold)
	t.set_stylebox(&"normal", &"PrimaryButton", _primary(p, p.accent, primary_margin, primary_right))
	t.set_stylebox(&"hover", &"PrimaryButton", _primary(p, p.accent.lightened(0.15), primary_margin, primary_right))
	t.set_stylebox(&"pressed", &"PrimaryButton", _primary(p, p.accent.darkened(0.15), primary_margin, primary_right))
	t.set_stylebox(&"hover_pressed", &"PrimaryButton", _primary(p, p.accent.darkened(0.1), primary_margin, primary_right))
	t.set_stylebox(&"disabled", &"PrimaryButton", _primary(p, p.accent.darkened(0.5), primary_margin, primary_right))
	if p.focus_brackets:
		t.set_stylebox(&"focus", &"PrimaryButton", focus_frame(p))
	else:
		var primary_focus := shaped(p, Color(0, 0, 0, 0), p.text, p.focus_width + 1, Vector2.ZERO)
		primary_focus.draw_center = false
		t.set_stylebox(&"focus", &"PrimaryButton", primary_focus)
	_text_colors(t, &"PrimaryButton", p.accent_text, Color(p.accent_text, 0.6))
	t.set_color(&"icon_normal_color", &"PrimaryButton", p.accent_text)

	t.add_type(&"SecondaryButton")
	t.set_type_variation(&"SecondaryButton", &"Button")
	var edge := maxi(1, p.row_border_width)
	t.set_stylebox(&"normal", &"SecondaryButton", slanted(p, shaped(p, Color(p.background, 0.6), p.accent, edge, margin)))
	t.set_stylebox(&"hover", &"SecondaryButton", slanted(p, shaped(p, Color(p.accent, 0.16), p.accent.lightened(0.15), edge, margin)))
	t.set_stylebox(&"pressed", &"SecondaryButton", slanted(p, shaped(p, Color(p.accent, 0.28), p.accent, edge, margin)))
	t.set_stylebox(&"hover_pressed", &"SecondaryButton", slanted(p, shaped(p, Color(p.accent, 0.28), p.accent.lightened(0.15), edge, margin)))
	t.set_stylebox(&"disabled", &"SecondaryButton", slanted(p, shaped(p, Color(0, 0, 0, 0), Color(p.border, 0.6), edge, margin)))
	_text_colors(t, &"SecondaryButton", p.text, p.text_disabled)

	t.add_type(&"TabButton")
	t.set_type_variation(&"TabButton", &"Button")
	var tab_on := slanted(p, shadowed(p, shaped(p, p.accent, Color(0, 0, 0, 0), 0, margin)))
	t.set_stylebox(&"pressed", &"TabButton", tab_on)
	t.set_stylebox(&"hover_pressed", &"TabButton", slanted(p, shadowed(p, shaped(p, p.accent.lightened(0.1), Color(0, 0, 0, 0), 0, margin))))
	for item: StringName in [&"font_pressed_color", &"font_hover_pressed_color"]:
		t.set_color(item, &"TabButton", p.accent_text)
	t.set_color(&"font_color", &"TabButton", p.text_muted)
	t.set_color(&"font_hover_color", &"TabButton", p.text)
	t.set_color(&"font_focus_color", &"TabButton", p.text)

	t.add_type(&"DangerButton")
	t.set_type_variation(&"DangerButton", &"Button")
	_text_colors(t, &"DangerButton", p.danger, p.danger.darkened(0.4))

	t.add_type(&"FlatButton")
	t.set_type_variation(&"FlatButton", &"Button")
	var flat := shaped(p, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, margin)
	t.set_stylebox(&"normal", &"FlatButton", flat)
	t.set_stylebox(&"disabled", &"FlatButton", flat)


static func _fields(t: Theme, p: WimiUiPalette) -> void:
	var margin := p.field_padding if p.field_padding != Vector2.ZERO else Vector2(p.padding.x * 0.75, _row_margin(p))
	var field := _rounded(p, shaped(p, p.field, p.border, 1, margin), p.field_radius)
	var read_only := _rounded(p, shaped(p, Color(p.field, p.field.a * 0.6), Color(p.border, 0.5), 1, margin), p.field_radius)
	var focus := focus_frame(p)
	if p.field_focus.a > 0.0:
		focus = _rounded(p, shaped(p, p.field, p.field_focus, p.focus_width, margin), p.field_radius)
	elif focus is StyleBoxFlat:
		_rounded(p, focus as StyleBoxFlat, p.field_radius)
	for type: StringName in [&"LineEdit", &"TextEdit"]:
		t.set_stylebox(&"normal", type, field)
		t.set_stylebox(&"read_only", type, read_only)
		t.set_stylebox(&"focus", type, focus)
		t.set_color(&"font_color", type, p.text)
		t.set_color(&"font_placeholder_color", type, p.text_disabled)
		t.set_color(&"font_uneditable_color", type, p.text_muted)
		t.set_color(&"caret_color", type, p.accent)
		t.set_color(&"selection_color", type, Color(p.accent, 0.35))
		t.set_font_size(&"font_size", type, p.font_size)
	t.set_stylebox(&"focus", &"SpinBox", focus_frame(p))


static func _ranges(t: Theme, p: WimiUiPalette) -> void:
	var room := Vector2(0, p.slider_height * 0.5)
	var track := _rounded(p, shaped(p, p.field, p.border, 0 if p.slider_plain else 1, room), p.slider_radius)
	var fill := _rounded(p, shaped(p, p.accent, Color(0, 0, 0, 0), 0, room), p.slider_radius)
	var lit := fill if p.slider_plain else _rounded(p, shaped(p, p.accent.lightened(0.15), Color(0, 0, 0, 0), 0, room), p.slider_radius)
	for type: StringName in [&"HSlider", &"VSlider"]:
		t.set_stylebox(&"slider", type, track)
		t.set_stylebox(&"grabber_area", type, fill)
		t.set_stylebox(&"grabber_area_highlight", type, lit)
		t.set_stylebox(&"focus", type, focus_frame(p))
	t.set_stylebox(&"background", &"ProgressBar", _rounded(p, shaped(p, p.field, p.border, 1, Vector2(4, 2)), p.bar_radius))
	t.set_stylebox(&"fill", &"ProgressBar", _rounded(p, shaped(p, p.accent, Color(0, 0, 0, 0), 0, Vector2(4, 2)), p.bar_radius))
	t.set_color(&"font_color", &"ProgressBar", p.text)
	t.set_color(&"font_outline_color", &"ProgressBar", Color(0, 0, 0, 0.8))
	t.set_constant(&"outline_size", &"ProgressBar", 4)
	_status_bar(t, p)
	var line := StyleBoxLine.new()
	line.color = Color(p.border, 0.8)
	line.thickness = 1
	t.set_stylebox(&"separator", &"HSeparator", line)
	var vline := StyleBoxLine.new()
	vline.color = Color(p.border, 0.8)
	vline.thickness = 1
	vline.vertical = true
	t.set_stylebox(&"separator", &"VSeparator", vline)


## StatusBar (WimiStatusBar): a leaning track, a status_from → status_to fill,
## and diamond pips in the fill's end colour.
static func _status_bar(t: Theme, p: WimiUiPalette) -> void:
	t.add_type(STATUS_TYPE)
	t.set_type_variation(STATUS_TYPE, &"ProgressBar")
	var colors := p.status_colors()
	var lean := p.skew if not is_zero_approx(p.skew) else 0.0
	var track := WimiShapeBox.wrap(box(Color(p.field, 0.9), 0, p.border, 1, Vector2(4, 4)), lean, p.max_slant)
	var fill := WimiShapeBox.wrap(null, lean, p.max_slant)
	fill.fill_from = colors[0]
	fill.fill_to = colors[1]
	t.set_stylebox(&"background", STATUS_TYPE, track)
	t.set_stylebox(&"fill", STATUS_TYPE, fill)
	t.set_color(&"pip_color", STATUS_TYPE, colors[1])
	t.set_color(&"pip_off_color", STATUS_TYPE, Color(p.text_muted, 0.8))
	t.set_constant(&"pip_size", STATUS_TYPE, maxi(8, roundi(p.font_size_small * 0.75)))
	t.set_constant(&"pip_gap", STATUS_TYPE, maxi(4, roundi(p.font_size_small * 0.35)))


static func _panels(t: Theme, p: WimiUiPalette) -> void:
	var pad := p.panel_room()
	var panel := shadowed(p, shaped(p, p.panel, p.border, 1, pad, 4))
	t.set_stylebox(&"panel", &"Panel", panel)
	t.set_stylebox(&"panel", &"PanelContainer", panel)
	t.add_type(&"CardPanel")
	t.set_type_variation(&"CardPanel", &"PanelContainer")
	var card := shaped(p, p.panel, p.border, 1, pad * 1.5, 6)
	card.shadow_color = Color(0, 0, 0, 0.35)
	card.shadow_size = 8
	card.shadow_offset = Vector2(0, 3)
	shadowed(p, card)
	t.set_stylebox(&"panel", &"CardPanel", card)
	t.add_type(&"ToastPanel")
	t.set_type_variation(&"ToastPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"ToastPanel", shaped(p, Color(p.panel.lightened(0.05), 0.94), p.border, 1, Vector2(p.padding.x * 0.75, p.padding.y * 0.75)))
	t.add_type(&"WarningPanel")
	t.set_type_variation(&"WarningPanel", &"PanelContainer")
	var warning := shaped(p, p.panel.lerp(p.warn, 0.14), p.warn, 2, p.panel_room() * Vector2(1.0, 0.5), 2)
	t.set_stylebox(&"panel", &"WarningPanel", warning)
	# Dialogs and embedded windows.
	t.set_stylebox(&"panel", &"AcceptDialog", box(p.panel, 0, Color(0, 0, 0, 0), 0, pad))
	var frame := shaped(p, p.panel, p.border, 1, Vector2.ZERO)
	frame.expand_margin_top = 36
	frame.expand_margin_left = 4
	frame.expand_margin_right = 4
	frame.expand_margin_bottom = 4
	frame.bg_color = p.panel.darkened(0.25)
	t.set_stylebox(&"embedded_border", &"Window", frame)
	t.set_stylebox(&"embedded_unfocused_border", &"Window", frame)
	t.set_color(&"title_color", &"Window", p.text)
	t.set_stylebox(&"panel", &"TooltipPanel", shaped(p, p.field, p.border, 1, p.padding * 0.75))
	t.set_color(&"font_color", &"TooltipLabel", p.text)
	t.set_font_size(&"font_size", &"TooltipLabel", p.font_size_small)
	t.set_stylebox(&"panel", WimiHoverTip.TYPE, box(Color(p.background, 0.96), p.corner_radius, Color(0, 0, 0, 0), 0, Vector2(6, 6)))
	t.set_color(&"font_color", WimiHoverTip.TYPE, p.text)


static func _lists(t: Theme, p: WimiUiPalette) -> void:
	var popup := shaped(p, p.row, p.border, 1, Vector2(8, 8))
	t.set_stylebox(&"panel", &"PopupMenu", popup)
	var popup_hover := box(p.row_hover, 4, p.focus_color(), 0, Vector2.ZERO)
	popup_hover.border_width_left = p.focus_width * 2
	if p.chamfer > 0:
		chamfer(popup_hover, 0)
	t.set_stylebox(&"hover", &"PopupMenu", popup_hover)
	t.set_color(&"font_color", &"PopupMenu", p.text)
	t.set_color(&"font_hover_color", &"PopupMenu", p.text)
	t.set_color(&"font_disabled_color", &"PopupMenu", p.text_disabled)
	t.set_font_size(&"font_size", &"PopupMenu", p.font_size)
	t.set_constant(&"v_separation", &"PopupMenu", int(p.padding.y * 1.5))
	t.set_stylebox(&"panel", &"ItemList", shaped(p, p.field, p.border, 1, Vector2(6, 6)))
	t.set_stylebox(&"focus", &"ItemList", focus_frame(p))
	var selected := box(p.row_hover, 4, Color(0, 0, 0, 0), 0, Vector2.ZERO)
	t.set_stylebox(&"selected", &"ItemList", selected)
	var selected_focus := box(p.row_hover, 4, p.focus_color(), 0, Vector2.ZERO)
	selected_focus.border_width_left = p.focus_width * 2
	t.set_stylebox(&"selected_focus", &"ItemList", selected_focus)
	t.set_stylebox(&"cursor", &"ItemList", StyleBoxEmpty.new())
	t.set_stylebox(&"cursor_unfocused", &"ItemList", StyleBoxEmpty.new())
	t.set_color(&"font_color", &"ItemList", p.text)
	t.set_color(&"font_selected_color", &"ItemList", p.text)
	t.set_color(&"font_hovered_color", &"ItemList", p.text)
	var tab_margin := Vector2(p.padding.x, p.padding.y)
	var filled := p.filled_tabs
	for type: StringName in [&"TabContainer", &"TabBar"]:
		t.set_stylebox(&"tab_selected", type, slanted(p, shaped(p, p.accent if filled else p.row_hover, Color(0, 0, 0, 0), 0, tab_margin)))
		t.set_stylebox(&"tab_unselected", type, slanted(p, _row_box(p, p.row, p.border, tab_margin)))
		t.set_stylebox(&"tab_hovered", type, slanted(p, _row_box(p, p.row_hover, p.accent, tab_margin)))
		t.set_stylebox(&"tab_disabled", type, slanted(p, shaped(p, Color(p.row, 0.5), Color(0, 0, 0, 0), 0, tab_margin)))
		t.set_stylebox(&"tab_focus", type, focus_frame(p))
		t.set_color(&"font_selected_color", type, p.accent_text if filled else p.accent)
		t.set_color(&"font_unselected_color", type, p.text_muted)
		t.set_color(&"font_hovered_color", type, p.text)
		t.set_color(&"font_disabled_color", type, p.text_disabled)
		t.set_font_size(&"font_size", type, p.font_size)
	t.set_stylebox(&"panel", &"TabContainer", shaped(p, p.panel, p.border, 1, p.panel_room()))


static func _labels(t: Theme, p: WimiUiPalette, bold: Font) -> void:
	t.set_color(&"font_color", &"Label", p.text)
	t.set_font_size(&"font_size", &"Label", p.font_size)
	if p.label_outline > 0:
		t.set_constant(&"outline_size", &"Label", p.label_outline)
		t.set_color(&"font_outline_color", &"Label", p.label_outline_color)
	t.set_color(&"default_color", &"RichTextLabel", p.text)
	t.set_font(&"bold_font", &"RichTextLabel", bold)
	for size_name: StringName in [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"bold_italics_font_size", &"mono_font_size"]:
		t.set_font_size(size_name, &"RichTextLabel", p.font_size)
	_label(t, &"TitleLabel", p.font_size_title, p.text, bold)
	_label(t, &"HeadingLabel", p.font_size_heading, p.text, bold)
	_label(t, &"MutedLabel", p.font_size, p.text_muted)
	_label(t, &"HelpLabel", p.font_size_small, p.text_muted)
	_label(t, &"GoodLabel", p.font_size, p.good)
	_label(t, &"WarningLabel", p.font_size, p.warn)
	_label(t, &"DangerLabel", p.font_size, p.danger)


## With a title font: titles, headings, buttons and tabs take it; settings
## rows keep the body font (Godot would hand them Button's).
static func _title_fonts(t: Theme, title: Font, body: Font) -> void:
	for type: StringName in [&"Button", &"PrimaryButton", &"TitleLabel", &"HeadingLabel", &"TabContainer", &"TabBar"]:
		t.set_font(&"font", type, title)
	if body != null:
		for type in SETTING_TYPES:
			t.set_font(&"font", type, body)


static func _label(t: Theme, type: StringName, size: int, color: Color, font: Font = null) -> void:
	t.add_type(type)
	t.set_type_variation(type, &"Label")
	t.set_font_size(&"font_size", type, size)
	t.set_color(&"font_color", type, color)
	if font != null:
		t.set_font(&"font", type, font)


static func _text_colors(t: Theme, type: StringName, color: Color, disabled: Color) -> void:
	for item: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		t.set_color(item, type, color)
	t.set_color(&"font_disabled_color", type, disabled)
	t.set_color(&"icon_normal_color", type, color)
