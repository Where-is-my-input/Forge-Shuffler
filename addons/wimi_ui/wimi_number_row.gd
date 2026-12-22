class_name WimiNumberRow
extends SpinBox
## A number settings row drawn like WimiCycler: its title on the left,
## ‹ value › on the right.
##
##   Left / Right (keys, d-pad, stick)  step the value by `step`
##   Up / Down                          leave the row (never change it)
##   Accept                             steps up, with `accept_steps`; with it
##                                      off, emits `activated` (if connected)
##   digits typed                       replace the value; Backspace corrects.
##                                      With decimals, "." or "," too
##   a click on ‹ or ›                  steps; the wheel over the row too, with
##                                      `wheel_steps`
##   Shift held while stepping          moves `big_step_multiplier` steps
##
## Whole numbers, unless `step` has decimals: a step of 0.1 shows one place
## ("4.0"), 0.25 two (`decimals` sets it by hand).
##
## The value never wraps: it stops at min_value / max_value (unless
## allow_greater / allow_lesser). The text field inside is never focused, so
## moving over the row never starts editing.

## The row's name, drawn at its left (translated).
@export var title: String = "":
	set(value):
		title = value
		if _overlay != null:
			_overlay.queue_redraw()
## Accept (Enter, a pad's A) steps the value up.
@export var accept_steps: bool = true
## The most digits typing may enter.
@export var max_digits: int = 7
## Places shown after the decimal point, and how many typing may enter. -1: as
## many as `step` has (0.1: one, 0.25: two), none when `rounded`.
@export_range(-1, 6) var decimals: int = -1:
	set(value):
		decimals = value
		if is_node_ready():
			_show_value(true)
## How many steps one step moves while Shift is held. 1: Shift changes nothing.
@export var big_step_multiplier: float = 1.0
## The wheel over the row steps the value. Off: it scrolls the list around it.
@export var wheel_steps: bool = false
## A press off the arrows, dragged up or down, scrubs the value (SpinBox does
## this by itself). Off: such a press only focuses the row.
@export var drag_steps: bool = true
## Room kept right of the value for the › arrow.
@export var arrow_room: float = 36.0
## How far left of the value's start the ‹ starts. Negative: its own width
## plus 10.
@export var left_arrow_offset: float = -1.0
## How far left of the row's right edge the › starts. Negative: centred in
## arrow_room.
@export var right_arrow_inset: float = -1.0
## Look like the other rows (the theme's WimiRow `row` box, else its Button
## box) rather than a text field (the theme's LineEdit box).
@export var row_look: bool = true
## The title's size. 0: the field's font size less 1.
@export var title_font_size: int = 0
## Transparent: the theme's WimiRow colour, else a muted font colour.
@export var title_color: Color = Color(0, 0, 0, 0)
@export var arrow_color: Color = Color(0, 0, 0, 0)
@export var arrow_focus_color: Color = Color(0, 0, 0, 0)

## Accept (Enter, a pad's A) was pressed with `accept_steps` off: the owner
## does something with the row, such as opening a keypad to type the number.
signal activated

## Digits (and the decimal point) typed since the row was focused or last
## stepped.
var typed_digits: String = ""

var _overlay: Control = null


func _ready() -> void:
	focus_mode = FOCUS_ALL
	alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var field := get_line_edit()
	field.focus_mode = FOCUS_NONE
	field.mouse_filter = MOUSE_FILTER_IGNORE
	field.context_menu_enabled = false
	# No spin buttons: the field spans the row, with room for the drawn ›.
	var blank := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for icon_name: StringName in [&"updown", &"up", &"up_hover", &"up_pressed", &"up_disabled", &"down", &"down_hover", &"down_pressed", &"down_disabled"]:
		add_theme_icon_override(icon_name, blank)
	var empty := StyleBoxEmpty.new()
	for style_name: StringName in [&"up_background", &"up_background_hovered", &"up_background_pressed", &"up_background_disabled",
			&"down_background", &"down_background_hovered", &"down_background_pressed", &"down_background_disabled",
			&"field_and_buttons_separator", &"up_down_buttons_separator"]:
		add_theme_stylebox_override(style_name, empty)
	add_theme_constant_override(&"buttons_width", 0)
	add_theme_constant_override(&"field_and_buttons_separation", 0)
	add_theme_constant_override(&"set_min_buttons_width_from_icons", 0)
	_style_field()
	_overlay = Control.new()
	_overlay.name = "Arrows"
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay.mouse_filter = MOUSE_FILTER_PASS
	_overlay.draw.connect(_draw_overlay)
	_overlay.gui_input.connect(_on_overlay_input)
	add_child(_overlay, false, INTERNAL_MODE_BACK)
	value_changed.connect(func(_value: float) -> void:
		_show_value()
		_overlay.queue_redraw())
	# SpinBox writes its own text (no trailing zeros) when it draws after a new
	# step or range.
	draw.connect(_show_value)
	_show_value()
	focus_entered.connect(_on_focus_changed.bind(true))
	focus_exited.connect(_on_focus_changed.bind(false))
	if tooltip_text == "":
		tooltip_text = "Left / right to adjust. Type digits to replace; Backspace to correct."


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_style_field()


## Gives the field inside the row's box (or its own) with room on the right
## for the ›. Overrides on the field never notify this row, so no loop. Both
## states keep the normal box's right margin, so the value stays put when the
## row turns read-only.
func _style_field() -> void:
	var row_box := _row_box()
	var field := get_line_edit()
	for state: StringName in [&"normal", &"read_only"]:
		field.remove_theme_stylebox_override(state)
	var right := (row_box if row_look else field.get_theme_stylebox(&"normal")).get_margin(SIDE_RIGHT) + arrow_room
	for state: StringName in [&"normal", &"read_only"]:
		var base := row_box if row_look else field.get_theme_stylebox(state)
		var style := base.duplicate() as StyleBox
		style.content_margin_right = right
		field.add_theme_stylebox_override(state, style)
	if _overlay != null:
		_overlay.queue_redraw()


## The row box: the theme's WimiRow `row` (upright when buttons lean), else
## its Button box.
func _row_box() -> StyleBox:
	if has_theme_stylebox(&"row", WimiThemeBuilder.ROW_TYPE):
		return get_theme_stylebox(&"row", WimiThemeBuilder.ROW_TYPE)
	return get_theme_stylebox(&"normal", &"Button")


func _gui_input(event: InputEvent) -> void:
	if not editable:
		return
	var key := event as InputEventKey
	if key != null and key.pressed:
		var character := _typed_character(key)
		if character != "":
			var next := typed_digits + character
			if _may_type(next):
				typed_digits = next
				value = _typed_value(next)
			accept_event()
			return
		if key.keycode == KEY_BACKSPACE:
			typed_digits = typed_digits.left(maxi(0, typed_digits.length() - 1))
			value = _typed_value(typed_digits)
			accept_event()
			return
	var wheel := event as InputEventMouseButton
	if wheel_steps and wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_step(1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else -1, wheel)
		accept_event()
		return
	var direction := WimiFocus.horizontal_step(event)
	if direction != 0:
		_step(direction, event)
		accept_event()
		return
	if event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_right", true):
		accept_event()  # a held stick: stepped once already
		return
	if event.is_action_pressed(&"ui_up", true):
		_leave(SIDE_TOP)
		return
	if event.is_action_pressed(&"ui_down", true):
		_leave(SIDE_BOTTOM)
		return
	if event.is_action_pressed(&"ui_accept"):
		if accept_steps:
			_step(1, event)
			accept_event()
		elif not get_signal_connection_list(&"activated").is_empty():
			typed_digits = ""
			activated.emit()
			accept_event()


## One step up (1) or down (-1), or `big_step_multiplier` of them with Shift
## held. A menu stack's repeated presses don't carry the key: ask Input too.
func _step(direction: int, event: InputEvent) -> void:
	typed_digits = ""
	var keys := event as InputEventWithModifiers
	var big := Input.is_key_pressed(KEY_SHIFT) or (keys != null and keys.shift_pressed)
	value += step * direction * (big_step_multiplier if big else 1.0)


## What `key` types into the value: a digit, "." for either decimal point (and
## the keypad's) in a row with decimals, else nothing.
func _typed_character(key: InputEventKey) -> String:
	if key.unicode >= 48 and key.unicode <= 57:
		return String.chr(key.unicode)
	if shown_decimals() > 0 and (key.unicode == 46 or key.unicode == 44 or key.keycode == KEY_KP_PERIOD):
		return "."
	return ""


func _may_type(typed: String) -> bool:
	if typed.count(".") > 1 or typed.replace(".", "").length() > max_digits:
		return false
	if typed.contains(".") and typed.get_slice(".", 1).length() > shown_decimals():
		return false
	return allow_greater or _typed_value(typed) <= max_value


static func _typed_value(typed: String) -> float:
	return typed.to_float() if typed.contains(".") else float(typed.to_int())


## The places shown after the decimal point: `decimals`, or those `step` has.
func shown_decimals() -> int:
	if decimals >= 0:
		return decimals
	if rounded or step <= 0.0:
		return 0
	for places in 6:
		if is_equal_approx(snappedf(step, pow(10.0, -places)), step):
			return places
	return 6


## Writes the value with all its places. A whole-number row keeps SpinBox's own
## text, unless `anyway` (its `decimals` just changed).
func _show_value(anyway: bool = false) -> void:
	var places := shown_decimals()
	if places == 0 and decimals < 0 and not anyway:
		return
	# Snapped first, so a rounding error below zero never reads "-0.0".
	var shown := ("%." + str(places) + "f") % snappedf(value, pow(10.0, -places))
	if prefix != "":
		shown = prefix + " " + shown
	if suffix != "":
		shown += " " + suffix
	var field := get_line_edit()
	if field.text != shown:
		field.text = shown
		if _overlay != null:
			_overlay.queue_redraw()


## The width of the value as drawn.
func number_width() -> float:
	var field := get_line_edit()
	return field.get_theme_font(&"font").get_string_size(field.text, HORIZONTAL_ALIGNMENT_LEFT, -1, field.get_theme_font_size(&"font_size")).x


## Up / Down move the focus out of the row rather than changing the value.
func _leave(side: Side) -> void:
	var target := get_node_or_null(get_focus_neighbor(side)) as Control
	if target == null:
		target = find_valid_focus_neighbor(side)
	if target != null and target != self:
		target.grab_focus()
	accept_event()


func _on_focus_changed(_focused: bool) -> void:
	typed_digits = ""
	queue_redraw()
	_overlay.queue_redraw()


func _on_overlay_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if not editable or click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	grab_focus()
	if click.position.x >= minf(_right_arrow_room_x(), _right_arrow_x()) - 4.0:
		_step(1, click)
		_overlay.accept_event()
	elif click.position.x >= _left_arrow_x() - 8.0 and click.position.x < _value_left():
		_step(-1, click)
		_overlay.accept_event()
	elif not drag_steps:
		_overlay.accept_event()


func _draw_overlay() -> void:
	var field := get_line_edit()
	var font := field.get_theme_font(&"font")
	var field_size := field.get_theme_font_size(&"font_size")
	var base_color := field.get_theme_color(&"font_color")
	if has_focus():
		var ring := get_theme_stylebox(&"focus") if has_theme_stylebox(&"focus") else field.get_theme_stylebox(&"focus")
		_overlay.draw_style_box(ring, Rect2(Vector2.ZERO, size))
	var caption_size := title_font_size if title_font_size > 0 else maxi(field_size - 1, 8)
	var left := field.get_theme_stylebox(&"normal").get_margin(SIDE_LEFT)
	var tint_title := field.get_theme_color(&"font_uneditable_color") if not editable else _pick(title_color, &"title_color", Color(base_color, 0.7))
	_overlay.draw_string(font, Vector2(left, _baseline(font, caption_size)), atr(title), HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, tint_title)
	if not editable:
		return
	var arrow_size := field_size + 2
	var tint := _pick(arrow_focus_color, &"arrow_focus_color", field.get_theme_color(&"caret_color")) if has_focus() \
			else _pick(arrow_color, &"arrow_color", Color(base_color, 0.7))
	var line := _baseline(font, arrow_size)
	_overlay.draw_string(font, Vector2(_left_arrow_x(), line), "‹", HORIZONTAL_ALIGNMENT_LEFT, -1, arrow_size, tint)
	_overlay.draw_string(font, Vector2(_right_arrow_x(), line), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, arrow_size, tint)


## Where the value's text starts (it is right-aligned before the › room).
func _value_left() -> float:
	return size.x - get_line_edit().get_theme_stylebox(&"normal").get_margin(SIDE_RIGHT) - number_width()


## Where the › room starts: inside the field's right margin.
func _right_arrow_room_x() -> float:
	return size.x - get_line_edit().get_theme_stylebox(&"normal").get_margin(SIDE_RIGHT) + 6.0


func _left_arrow_x() -> float:
	if left_arrow_offset >= 0.0:
		return _value_left() - left_arrow_offset
	var field := get_line_edit()
	var glyph := field.get_theme_font(&"font").get_string_size("‹", HORIZONTAL_ALIGNMENT_LEFT, -1, field.get_theme_font_size(&"font_size") + 2).x
	return _value_left() - glyph - 10.0


func _right_arrow_x() -> float:
	if right_arrow_inset >= 0.0:
		return size.x - right_arrow_inset
	var field := get_line_edit()
	var glyph := field.get_theme_font(&"font").get_string_size("›", HORIZONTAL_ALIGNMENT_LEFT, -1, field.get_theme_font_size(&"font_size") + 2).x
	return _right_arrow_room_x() + (arrow_room - glyph) * 0.5


func _baseline(font: Font, font_size: int) -> float:
	return (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5


func _pick(own: Color, item: StringName, fallback: Color) -> Color:
	return own if own.a > 0.0 else WimiThemeBuilder.row_color(self, item, fallback)
