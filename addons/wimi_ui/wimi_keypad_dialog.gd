class_name WimiKeypadDialog
extends Control
## An on-screen number pad over the screen, for typing digits with a pad (or a
## finger) where there is no keyboard: a lobby ID, a seed, a code. It takes
## over the input while it is up - the screen under it gets nothing - and
## puts the focus back on whatever opened it when it closes.
##
##   var pad := WimiKeypadDialog.new()
##   pad.max_length = 7
##   pad.max_value = 9999999
##   screen.add_child(pad)                      # hidden until opened
##   pad.submitted.connect(func(text: String) -> void: seed_row.value = text.to_int())
##   seed_row.activated.connect(func() -> void: pad.open(str(int(seed_row.value)), seed_row, "WORLD SEED"))
##
## Pad: the d-pad / stick moves over the keys, A presses, B cancels (the value
## stays as it was), X deletes the digit before the caret, Y pastes the
## clipboard, Start finishes. Keyboard: digits type, Backspace deletes, Delete
## clears, Esc cancels; typing moves the focus to Done so Enter finishes.
## Mouse or touch: the keys, the Cancel, Paste and Done buttons.
##
## The focus never leaves the dialog (every key and button leads only to its
## neighbours, and a focus that strays is pulled back), and the page under it
## gets neither Back, Start nor the shoulders. Back (the dismissable group of
## WimiBackNavigation, Esc, B) is Cancel.
##
## The text is held to the rules: only digits, at most `max_length` of them
## (0: no limit), and nothing above `max_value` (-1: no limit) - a digit that
## would pass either is refused, and text that arrives some other way (paste,
## the system keyboard) is cut down to fit. submitted carries the text as it
## stands, "" included.
##
## `external_entry` lets a platform keyboard answer instead (Steam's
## gamepad text input on a Steam Deck or in Big Picture): see below.

## Done was chosen: `text` is the value, within the rules.
signal submitted(text: String)
## Cancel, Back, Esc or B: nothing changed.
signal canceled
## The dialog opened (or handed over to `external_entry`).
signal opened

## The heading. open() can give another.
@export var title: String = ""
## A line under the number (its range, say). Hidden when empty.
@export var note: String = ""
## The most digits. 0: no limit.
@export var max_length: int = 0
## The largest number. -1: no limit. Digits that would pass it are refused.
@export var max_value: int = -1
## Offer the Paste button and Y.
@export var allow_paste: bool = true
## The buttons' words (translated like any text).
@export var done_text: String = "Done"
@export var cancel_text: String = "Cancel"
@export var paste_text: String = "Paste"
## The clear key's text ("C").
@export var clear_key: String = "C"
## The least size of each key and the keys' text size (0: the theme's).
@export var key_min_size: Vector2 = Vector2(88, 60)
@export var key_font_size: int = 0
## The number's text size.
@export var display_font_size: int = 30
## The card's width.
@export var card_width: float = 460.0
## The card's look. Null: the theme's CardPanel variation.
@export var card_style: StyleBox = null
## Behind the card.
@export var backdrop_color: Color = Color(0.0, 0.0, 0.0, 0.6)
## Shown under the keys for the device in hand; the verbs are translated.
@export var show_hints: bool = true
## Focused when the dialog opens, if it is among the keys.
@export var first_key: String = "5"
## Where the focus goes when what opened the dialog is gone.
@export var focus_fallback: Control = null
## A platform keyboard that may take the entry instead of the dialog:
## func(text: String, title: String, max_length: int, done: Callable) -> bool.
## Return true when it took it - the dialog then stays hidden - and later
## call done.call(accepted: bool, entered: String). Return false (not there,
## refused) and the dialog opens as usual.
var external_entry: Callable = Callable()

var display: LineEdit = null
var keypad: WimiNumericKeypad = null
var cancel_button: Button = null
var paste_button: Button = null
var done_button: Button = null

var _title_label: Label = null
var _note_label: Label = null
var _hints: Label = null
var _hint_kind: WimiMenuKeys.Kind = WimiMenuKeys.Kind.KEYBOARD
var _opener: Control = null
var _waiting_external: bool = false
var _built: bool = false
var _inside_focus: Control = null


func _init() -> void:
	name = "WimiKeypadDialog"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 100


func _ready() -> void:
	_build()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


## Whether the dialog is up or a platform keyboard is answering for it.
func is_open() -> bool:
	return visible or _waiting_external


## Opens the dialog with `text` in it, remembering `opener` (null: whatever has
## the focus now) to give the focus back to. `heading` replaces `title` for
## this time. A platform keyboard (`external_entry`) is asked first.
func open(text: String = "", opener: Control = null, heading: String = "") -> void:
	if is_open():
		return
	_build()
	_opener = opener if opener != null else get_viewport().gui_get_focus_owner()
	var shown_title := heading if not heading.is_empty() else title
	var start := sanitize(text)
	opened.emit()
	if external_entry.is_valid():
		_waiting_external = true
		if bool(external_entry.call(start, shown_title, max_length, _external_done)):
			return
		_waiting_external = false
	_title_label.text = shown_title
	_title_label.visible = not shown_title.is_empty()
	_note_label.text = note
	_note_label.visible = not note.is_empty()
	paste_button.visible = allow_paste
	_wire()
	display.text = start
	display.caret_column = start.length()
	show()
	add_to_group(WimiBackNavigation.DISMISSABLE_GROUP)
	_refresh_hints()
	_focus_start()


## Finishes: emits submitted with the text, closes, and returns the focus.
func finish() -> void:
	if not visible:
		return
	var text := sanitize(display.text)
	_close()
	submitted.emit(text)


## Cancels: emits canceled, closes, and returns the focus.
func cancel() -> void:
	if not visible:
		return
	_close()
	canceled.emit()


## WimiBackNavigation calls this for a node in its dismissable group.
func dismiss() -> void:
	cancel()


## The digits of `text`, cut to max_length and held to max_value.
func sanitize(text: String) -> String:
	var digits := ""
	for index in text.length():
		var code := text.unicode_at(index)
		if code >= 48 and code <= 57:
			digits += text[index]
	if max_length > 0:
		digits = digits.left(max_length)
	if max_value >= 0 and _exceeds(digits):
		digits = str(max_value)
	return digits


## Types `text`'s digits at the caret, stopping at the first one the rules
## refuse. Returns how many went in.
func type_text(text: String) -> int:
	var count := 0
	for index in text.length():
		var code := text.unicode_at(index)
		if code < 48 or code > 57:
			continue
		if not _insert(text[index]):
			break
		count += 1
	return count


## Deletes the digit before the caret.
func backspace() -> void:
	var at := display.caret_column
	if at <= 0:
		return
	display.text = display.text.erase(at - 1, 1)
	display.caret_column = at - 1
	display.text_changed.emit(display.text)


## Empties the number.
func clear() -> void:
	if display.text.is_empty():
		return
	display.text = ""
	display.caret_column = 0
	display.text_changed.emit(display.text)


## Types the digits of `text` (the clipboard, if none is given) at the caret.
func paste(text: String = "") -> int:
	var source := text if not text.is_empty() else DisplayServer.clipboard_get()
	return type_text(source.strip_edges())


## Every control that takes the focus: the keys, then Cancel, Paste, Done, so a
## game can give them its own focus look.
func focus_controls() -> Array[Control]:
	_build()
	var list: Array[Control] = []
	for child in keypad.get_children():
		list.append(child as Control)
	list.append(cancel_button)
	list.append(paste_button)
	list.append(done_button)
	return list


## The key button of `key` ("7", "⌫", "C").
func key_button(key: String) -> Button:
	_build()
	return keypad.key_button(key)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var kind := WimiMenuKeys.device_kind(event)
	if kind != WimiMenuKeys.Kind.NONE and kind != _hint_kind:
		_hint_kind = kind
		_refresh_hints()
	var owner := get_viewport().gui_get_focus_owner()
	if (owner == null or not is_ancestor_of(owner)) and _is_navigation(event):
		# Focus that strayed (an overlay took the window) comes back first.
		_focus_start()
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed:
		if pad.button_index == JOY_BUTTON_B or event.is_action_pressed(&"ui_cancel"):
			_take(cancel)
		elif WimiMenuKeys.is_launch(event):
			_take(finish)
		elif WimiMenuKeys.is_secondary(event):
			_take(backspace)
		elif pad.button_index == JOY_BUTTON_Y:
			_take(_paste_if_allowed)
		elif WimiMenuKeys.page_step(event) != 0:
			get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null:
		if not key.pressed:
			return
		if event.is_action_pressed(&"ui_cancel") or key.keycode == KEY_ESCAPE:
			_take(cancel)  # a held Esc cancels once; the repeats go nowhere either
			return
		if key.keycode == KEY_BACKSPACE:
			_typed_by_keyboard()
			_take(backspace)
		elif key.keycode == KEY_DELETE:
			_typed_by_keyboard()
			_take(clear)
		elif key.unicode >= 48 and key.unicode <= 57:
			_typed_by_keyboard()
			_take(type_text.bind(String.chr(key.unicode)))
		return
	if event.is_action_pressed(&"ui_cancel"):
		_take(cancel)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_XBUTTON1:
		get_viewport().set_input_as_handled()


func _take(action: Callable) -> void:
	# Read first: the action may close the dialog.
	var viewport := get_viewport()
	action.call()
	viewport.set_input_as_handled()


func _paste_if_allowed() -> void:
	if allow_paste:
		paste()


func _typed_by_keyboard() -> void:
	# Enter finishes: after typing on the keyboard the focus rests on Done.
	var owner := get_viewport().gui_get_focus_owner()
	if owner != done_button and owner != null and keypad.is_ancestor_of(owner):
		done_button.grab_focus()


func _is_navigation(event: InputEvent) -> bool:
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
		if event.is_action_pressed(action):
			return true
	return false


func _insert(character: String) -> bool:
	var at := display.caret_column
	var candidate := display.text.insert(at, character)
	if max_length > 0 and candidate.length() > max_length:
		return false
	if max_value >= 0 and _exceeds(candidate):
		return false
	display.text = candidate
	display.caret_column = at + character.length()
	display.text_changed.emit(display.text)
	return true


## Whether the digits of `digits` make a number above max_value.
func _exceeds(digits: String) -> bool:
	var number := digits.lstrip("0")
	var limit := str(max_value)
	if number.length() != limit.length():
		return number.length() > limit.length()
	return number > limit


func _close() -> void:
	hide()
	remove_from_group(WimiBackNavigation.DISMISSABLE_GROUP)
	_inside_focus = null
	var opener := _opener
	_opener = null
	WimiFocus.restore(opener, focus_fallback)


func _external_done(accepted: bool, entered: String) -> void:
	if not _waiting_external:
		return
	_waiting_external = false
	var opener := _opener
	_opener = null
	WimiFocus.restore(opener, focus_fallback)
	if accepted:
		submitted.emit(sanitize(entered))
	else:
		canceled.emit()


func _focus_start() -> void:
	var start := keypad.key_button(first_key)
	if start == null:
		start = done_button
	start.grab_focus()


func _on_focus_changed(control: Control) -> void:
	if not visible or control == null:
		return
	if is_ancestor_of(control):
		_inside_focus = control
	elif _inside_focus != null and is_instance_valid(_inside_focus) and _inside_focus.is_visible_in_tree():
		_inside_focus.grab_focus()
	else:
		_focus_start()


func _refresh_hints() -> void:
	if _hints == null:
		return
	_hints.visible = show_hints
	var jobs := PackedStringArray(["select:press", "back:cancel", "secondary:delete", "launch:done"])
	var text := WimiMenuKeys.hint_text(_hint_kind, jobs)
	if _hint_kind == WimiMenuKeys.Kind.PAD and allow_paste:
		text += " · Y: " + String(TranslationServer.translate("paste"))
	_hints.text = text


func _build() -> void:
	if _built:
		return
	_built = true
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = backdrop_color
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := PanelContainer.new()
	card.name = "Card"
	if card_style != null:
		card.add_theme_stylebox_override(&"panel", card_style)
	else:
		card.theme_type_variation = &"CardPanel"
	card.custom_minimum_size = Vector2(card_width, 0.0)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	card.add_child(column)
	_title_label = Label.new()
	_title_label.name = "Title"
	_title_label.theme_type_variation = &"HeadingLabel"
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title_label)
	display = LineEdit.new()
	display.name = "Display"
	display.editable = true
	display.focus_mode = Control.FOCUS_NONE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.context_menu_enabled = false
	display.virtual_keyboard_enabled = false
	display.alignment = HORIZONTAL_ALIGNMENT_CENTER
	display.custom_minimum_size = Vector2(0.0, 56.0)
	display.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if display_font_size > 0:
		display.add_theme_font_size_override(&"font_size", display_font_size)
	column.add_child(display)
	_note_label = Label.new()
	_note_label.name = "Note"
	_note_label.theme_type_variation = &"MutedLabel"
	_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_note_label)
	keypad = WimiNumericKeypad.new()
	keypad.name = "Keypad"
	keypad.keys = PackedStringArray(["7", "8", "9", "4", "5", "6", "1", "2", "3", clear_key, "0", "⌫"])
	keypad.action_keys = PackedStringArray([clear_key])
	keypad.key_min_size = key_min_size
	keypad.key_font_size = key_font_size
	keypad.add_theme_constant_override(&"h_separation", 8)
	keypad.add_theme_constant_override(&"v_separation", 8)
	keypad.key_pressed.connect(func(key: String) -> void: type_text(key))
	keypad.backspace_pressed.connect(backspace)
	keypad.action_pressed.connect(func(_key: String) -> void: clear())
	column.add_child(keypad)
	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.add_theme_constant_override(&"separation", 8)
	column.add_child(buttons)
	cancel_button = _button(buttons, "CancelButton", cancel_text)
	paste_button = _button(buttons, "PasteButton", paste_text)
	done_button = _button(buttons, "DoneButton", done_text)
	done_button.theme_type_variation = &"PrimaryButton"
	cancel_button.pressed.connect(cancel)
	paste_button.pressed.connect(func() -> void: paste())
	done_button.pressed.connect(finish)
	_hints = Label.new()
	_hints.name = "Hints"
	_hints.theme_type_variation = &"HelpLabel"
	_hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hints.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hints.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	column.add_child(_hints)


## Every key and button leads to its neighbours and nowhere else: four rows of
## three keys, then the buttons under them (two or three of them).
func _wire() -> void:
	var rows: Array = []
	for row in 4:
		var keys: Array[Control] = []
		for column in 3:
			keys.append(keypad.get_child(row * 3 + column) as Control)
		rows.append(keys)
	var action: Array[Control] = [cancel_button]
	if allow_paste:
		action.append(paste_button)
	action.append(done_button)
	rows.append(action)
	var order: Array[Control] = []
	for row: Array in rows:
		for control: Control in row:
			order.append(control)
	for r in rows.size():
		var row: Array = rows[r]
		for c in row.size():
			var control: Control = row[c]
			var left: Control = row[maxi(c - 1, 0)]
			var right: Control = row[mini(c + 1, row.size() - 1)]
			var up: Control = control
			var down: Control = control
			if r > 0:
				up = _in_column(rows[r - 1], c, row.size())
			if r < rows.size() - 1:
				down = _in_column(rows[r + 1], c, row.size())
			control.focus_neighbor_left = control.get_path_to(left)
			control.focus_neighbor_right = control.get_path_to(right)
			control.focus_neighbor_top = control.get_path_to(up)
			control.focus_neighbor_bottom = control.get_path_to(down)
			var index := order.find(control)
			control.focus_next = control.get_path_to(order[(index + 1) % order.size()])
			control.focus_previous = control.get_path_to(order[(index - 1 + order.size()) % order.size()])


## The control of `row` under column `c` of a row `width` wide: the rows are
## three wide, the button row two or three, whose ends sit under the ends.
func _in_column(row: Array, c: int, width: int) -> Control:
	if row.size() == width:
		return row[c] as Control
	if row.size() == 3 and width == 2:
		return row[2 if c == 1 else 0] as Control
	if row.size() == 2 and width == 3:
		return row[0 if c == 0 else 1] as Control
	return row[mini(c, row.size() - 1)] as Control


func _button(parent: Control, button_name: String, text: String) -> Button:
	var button := WimiFitButton.new()
	button.name = button_name
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0.0, 52.0)
	parent.add_child(button)
	return button
