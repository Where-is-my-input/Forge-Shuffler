class_name WimiCycler
extends OptionButton
## A settings row for a list of choices: its title on the left and
## ‹ value › on the right.
##
##   Left / Right (arrow keys, d-pad, stick)  step through the enabled items
##                                            in place and emit item_selected;
##                                            the focus stays on the row
##   Accept / a click on the value            opens the whole list, as any
##                                            OptionButton
##   a click on ‹ or ›                        steps
##
## Long titles and values shrink (title first, then value) so a translation
## never overlaps. Colours come from the theme type WimiRow (title_color,
## arrow_color, arrow_focus_color; see WimiThemeBuilder) unless set here.

var _font := WimiFontFit.new(self)
var _signature: String = ""

## The row's name, drawn at its left (translated).
@export var title: String = "":
	set(value):
		title = value
		_signature = ""
		queue_redraw()
## Left from the first item goes to the last, and right from the last to the
## first.
@export var wrap_around: bool = true
## The value's size when it fits. 0: its font_size override, else the theme's.
@export var preferred_font_size: int = 0:
	set(value):
		preferred_font_size = value
		_font.preferred = value
		_signature = ""
## Neither the title nor the value is drawn smaller than this.
@export var min_font_size: int = 11
## Room kept right of the value for the › arrow.
@export var arrow_room: float = 36.0
## The title's size when it fits. 0: the same as the value's.
@export var title_font_size: int = 0
## The size of ‹ and ›. 0: the value's fitted size plus 2.
@export var arrow_font_size: int = 0
## How far left of the value's start the ‹ starts. Negative: its own width
## plus 10.
@export var left_arrow_offset: float = -1.0
## How far left of the row's right edge the › starts. Negative: centred in
## arrow_room.
@export var right_arrow_inset: float = -1.0
## Room kept between the title and the ‹ when fitting them side by side.
@export var title_gap: float = 24.0
## Transparent: the theme's WimiRow colour, else a muted font colour.
@export var title_color: Color = Color(0, 0, 0, 0)
@export var arrow_color: Color = Color(0, 0, 0, 0)
@export var arrow_focus_color: Color = Color(0, 0, 0, 0)

## The title's font size as fitted (the value's is the font_size override).
var title_size: int = 0


func _init() -> void:
	# Clipped from the start, so a long value never widens the row before it
	# is fitted.
	clip_text = true
	fit_to_longest_item = false


func _ready() -> void:
	_font.capture()
	alignment = HORIZONTAL_ALIGNMENT_RIGHT
	icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if focus_mode == FOCUS_NONE:
		focus_mode = FOCUS_ALL
	# OptionButton keeps room for its arrow icon: a blank one as wide as
	# arrow_room keeps room for the drawn › instead.
	var blank := Image.create(maxi(1, roundi(arrow_room)), 1, false, Image.FORMAT_RGBA8)
	add_theme_icon_override(&"arrow", ImageTexture.create_from_image(blank))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	item_selected.connect(func(_index: int) -> void: queue_redraw())


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var signature := "%s|%s|%s|%s" % [title, text, size, TranslationServer.get_locale()]
	if signature != _signature:
		_signature = signature
		fit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_signature = ""
	elif what == NOTIFICATION_THEME_CHANGED and _font.theme_changed():
		_signature = ""


## Shrinks the title first, then the value, until both fit side by side.
func fit() -> void:
	var font := get_theme_font(&"font")
	var caption := atr(title)
	var value := atr(text)
	var base := _font.base_size()
	title_size = title_font_size if title_font_size > 0 else base
	var value_size := base
	var room := _content_width() - _arrow_width(font) - title_gap - _icon_width()
	while title_size > min_font_size and _width(font, caption, title_size) + _width(font, value, value_size) > room:
		title_size -= 1
	while value_size > min_font_size and _width(font, caption, title_size) + _width(font, value, value_size) > room:
		value_size -= 1
	_font.apply(value_size)
	queue_redraw()


## Selects the next (+1) or previous (-1) item that is neither disabled nor a
## separator and emits item_selected. Returns whether the selection changed.
func step(direction: int) -> bool:
	if item_count == 0 or direction == 0:
		return false
	var index := selected
	for _attempt in item_count:
		var next := index + direction
		if not wrap_around and (next < 0 or next >= item_count):
			return false
		index = posmod(next, item_count)
		if not is_item_disabled(index) and not is_item_separator(index):
			break
	if index == selected or index < 0 or is_item_disabled(index) or is_item_separator(index):
		return false
	select(index)
	item_selected.emit(index)
	return true


func _gui_input(event: InputEvent) -> void:
	if disabled or item_count == 0:
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT and item_count > 1:
			var zone := _arrow_zone(click.position.x)
			if zone != 0:
				step(zone)
				grab_focus()
				accept_event()
		return
	var direction := WimiFocus.horizontal_step(event)
	if direction == 0:
		if event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_right", true):
			accept_event()  # a held stick: stepped once already
		return
	accept_event()
	step(direction)


func _draw() -> void:
	var font := get_theme_font(&"font")
	var muted := get_theme_color(&"font_disabled_color")
	var base_color := get_theme_color(&"font_color")
	var size_now := title_size if title_size > 0 else get_theme_font_size(&"font_size")
	var left := _style().get_margin(SIDE_LEFT)
	var tint_title := muted if disabled else _pick(title_color, &"title_color", Color(base_color, 0.7))
	draw_string(font, Vector2(left, _baseline(font, size_now)), atr(title), HORIZONTAL_ALIGNMENT_LEFT, _title_clip(font), size_now, tint_title)
	if disabled or item_count < 2:
		return
	var arrow_size := _arrow_size()
	var tint := _pick(arrow_focus_color, &"arrow_focus_color", get_theme_color(&"font_focus_color")) if has_focus() \
			else _pick(arrow_color, &"arrow_color", Color(base_color, 0.7))
	var line := _baseline(font, arrow_size)
	draw_string(font, Vector2(_left_arrow_x(font), line), "‹", HORIZONTAL_ALIGNMENT_LEFT, -1, arrow_size, tint)
	draw_string(font, Vector2(_right_arrow_x(font), line), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, arrow_size, tint)


## The widest the title is drawn: short of the ‹ (or, with no arrows, of the
## value), so a title too long even at min_font_size is cut, never drawn over
## them.
func _title_clip(font: Font) -> float:
	var end := _left_arrow_x(font) if not disabled and item_count > 1 else _value_left(font)
	return maxf(end - _style().get_margin(SIDE_LEFT) - 4.0, 1.0)


## -1 over ‹, +1 over ›, 0 elsewhere (the value: the list opens).
func _arrow_zone(x: float) -> int:
	var font := get_theme_font(&"font")
	var right_start := minf(size.x - _style().get_margin(SIDE_RIGHT) - arrow_room, _right_arrow_x(font))
	if x >= right_start - 4.0:
		return 1
	var left_start := _left_arrow_x(font) - 8.0
	if x >= left_start and x < left_start + _arrow_width(font) + 14.0:
		return -1
	return 0


func _style() -> StyleBox:
	return get_theme_stylebox(&"normal")


func _content_width() -> float:
	var style := _style()
	return size.x - style.get_margin(SIDE_LEFT) - style.get_margin(SIDE_RIGHT) - arrow_room - get_theme_constant(&"h_separation")


func _arrow_size() -> int:
	return arrow_font_size if arrow_font_size > 0 else _font.current() + 2


## The room the ‹ takes left of the value.
func _arrow_width(font: Font) -> float:
	if left_arrow_offset >= 0.0:
		return left_arrow_offset
	return font.get_string_size("‹", HORIZONTAL_ALIGNMENT_LEFT, -1, _arrow_size()).x + 10.0


func _icon_width() -> float:
	return 0.0 if icon == null else icon.get_width() + float(get_theme_constant(&"h_separation"))


## Where the value's text starts, the value right-aligned before the arrow
## room.
func _value_left(font: Font) -> float:
	# Button keeps h_separation between its text and the arrow icon's room.
	var right := size.x - _style().get_margin(SIDE_RIGHT) - arrow_room - get_theme_constant(&"h_separation")
	return right - _width(font, atr(text), _font.current()) - _icon_width()


func _left_arrow_x(font: Font) -> float:
	return _value_left(font) - _arrow_width(font)


func _right_arrow_x(font: Font) -> float:
	if right_arrow_inset >= 0.0:
		return size.x - right_arrow_inset
	var glyph := font.get_string_size("›", HORIZONTAL_ALIGNMENT_LEFT, -1, _arrow_size()).x
	return size.x - _style().get_margin(SIDE_RIGHT) - arrow_room + (arrow_room - glyph) * 0.5


func _baseline(font: Font, font_size: int) -> float:
	return (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5


func _pick(own: Color, item: StringName, fallback: Color) -> Color:
	return own if own.a > 0.0 else WimiThemeBuilder.row_color(self, item, fallback)


static func _width(font: Font, value: String, font_size: int) -> float:
	return font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
