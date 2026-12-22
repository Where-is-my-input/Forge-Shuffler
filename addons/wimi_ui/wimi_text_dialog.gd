class_name WimiTextDialog
extends Control
## A text field over the screen, for a name or a few lines: typed on the
## keyboard as anywhere (the field has the focus, so accents and an IME work),
## or, with a pad, on the letters it shows under the field. WimiKeypadDialog is
## its sibling for digits. It takes over the input while it is up - the screen
## under it gets nothing - and puts the focus back on what opened it.
##
##   var dialog := WimiTextDialog.new()
##   dialog.max_length = 40
##   screen.add_child(dialog)                    # hidden until opened
##   dialog.submitted.connect(func(text: String) -> void: _rename(text))
##   dialog.keys_on_open = on_a_pad              # the letters are up from the start
##   dialog.open(_name, name_button, "Room name")
##
## Keyboard: types; Enter finishes (with `max_lines` above 1 it breaks the line
## and Ctrl+Enter finishes); Tab goes to the buttons; Esc cancels.
## Pad: the letters come up at its first press; the d-pad / stick moves over
## them, A types, X deletes (held, it goes on), Y types a space, LB / RB move
## the caret, Start finishes, B cancels (the text stays as it was).
## Mouse or touch: the field, the letters (`keys_on_open`) and the buttons.
##
## The text is held to the rules: at most `max_length` characters (0: no limit)
## and `max_lines` lines. What was just typed or pasted is cut to fit, never the
## text that was already there. submitted carries the text as it stands, ""
## included.
##
## `ask_before_losing` makes cancelling a text that changed ask first: one Esc or
## B by mistake then loses nothing. The question starts on the button that goes
## on typing, which Esc and B answer too.
##
## `external_entry` lets a platform keyboard answer instead (Steam's on a Steam
## Deck or in Big Picture), as in WimiKeypadDialog; it types one line, so it is
## only asked with `max_lines` 1.

## Done was chosen: `text` is the value, within the rules.
signal submitted(text: String)
## Cancel, Back, Esc or B: nothing changed.
signal canceled
## The dialog opened (or handed over to `external_entry`).
signal opened

## The letters, a page of rows each; every row as long as the first. Shift makes
## capitals of what it can. Replace them for another alphabet.
const LETTERS: Array[String] = ["1234567890", "qwertyuiop", "asdfghjklç", "zxcvbnm,.?"]
const ACCENTS: Array[String] = ["áàâãäéèêëí", "ìîïóòôõöúù", "ûüñßæœøåý¿", "¡ºª«»“”‘’…"]
## Russian, laid out as its keyboard is (not among the default pages: a game whose
## players write it adds it to `pages`, with a name such as "абв").
const CYRILLIC: Array[String] = ["йцукенгшщз", "фывапролдх", "ячсмитьбюж", "ёъэ.,?!-«»"]
const SYMBOLS: Array[String] = ["1234567890", "!?.,:;'\"()", "-_+=*/@#%&", "[]{}<>$€£~"]
## A held delete button waits this long (s), then deletes this often.
const DELETE_BEFORE := 0.4
const DELETE_EVERY := 0.06
## Where the names of the pads' buttons are, when the project has them.
const INPUT_EVENTS := "res://addons/wimi_input/wimi_input_events.gd"

## The heading. open() can give another.
@export var title: String = ""
## A line under the field. Hidden when empty. "{left}" is how many characters
## still fit, followed as the text changes.
@export var note: String = ""
## The most characters. 0: no limit.
@export var max_length: int = 0
## The most lines. 1: the text is one line and Enter finishes.
@export var max_lines: int = 1
## The buttons' words (translated like any text).
@export var done_text: String = "Done"
@export var cancel_text: String = "Cancel"
@export var space_text: String = "Space"
## What each page's button says (the page it goes to), as many as `pages`.
@export var page_names: PackedStringArray = PackedStringArray(["abc", "áéñ", "#+="])
## Cancelling asks first when the text changed.
@export var ask_before_losing: bool = false
## What it asks, and its two answers (translated like any text).
@export var lose_text: String = "Throw away what you typed?"
@export var keep_text: String = "Keep typing"
@export var throw_text: String = "Throw it away"
## The least size of each letter and its text size.
@export var key_min_size: Vector2 = Vector2(58, 46)
@export var key_font_size: int = 22
## The field's text size (0: the theme's).
@export var field_font_size: int = 22
## The card's width.
@export var card_width: float = 700.0
## The card's look. Null: the theme's CardPanel variation.
@export var card_style: StyleBox = null
## Behind the card.
@export var backdrop_color: Color = Color(0.0, 0.0, 0.0, 0.6)
## The letters are up when the dialog opens (the player is on a pad, or a touch
## screen without a keyboard of its own). Off, a pad's first press brings them.
@export var keys_on_open: bool = false
## Shown under everything for the device in hand.
@export var show_hints: bool = true
## Where the focus goes when what opened the dialog is gone.
@export var focus_fallback: Control = null

## The pages of letters (see LETTERS). Set before the dialog first opens.
var pages: Array = [LETTERS, ACCENTS, SYMBOLS]
## The hint line of a game that has its own words for it:
## func(on_pad: bool, lines: int) -> String. Unset: English, translated.
var hint_line: Callable = Callable()
## What the default hint line calls a pad's button: func(button: JoyButton) ->
## String. Unset, the names of the pad in hand (Xbox's, PlayStation's) when
## wimi_input is in the project, else Xbox's.
var pad_button_name: Callable = Callable()
## A platform keyboard that may take the entry instead of the dialog, as in
## WimiKeypadDialog: func(text, title, max_length, done: Callable) -> bool.
var external_entry: Callable = Callable()

var field: TextEdit = null
var keys: GridContainer = null
var shift_button: Button = null
var page_button: Button = null
var space_button: Button = null
var delete_button: Button = null
var line_button: Button = null
var cancel_button: Button = null
var done_button: Button = null
## The question of `ask_before_losing`.
var keep_button: Button = null
var throw_button: Button = null

var _title_label: Label = null
var _note_label: Label = null
var _hints: Label = null
var _tools: HBoxContainer = null
var _focus: WimiFocus = null
var _opener: Control = null
var _waiting_external: bool = false
var _built: bool = false
var _inside_focus: Control = null
var _page: int = 0
var _shift: bool = false
var _on_pad: bool = false
## The text the last time it was within the rules.
var _good: String = ""
## The text the dialog opened with.
var _start: String = ""
var _card: PanelContainer = null
var _question: PanelContainer = null
var _before_question: Control = null
## The pad and the button held to delete (-1: none), and how long until the next.
var _pad: int = 0
var _delete_held: int = -1
var _delete_in: float = 0.0
## What a paste brings (a test gives its own).
var _clipboard: Callable = DisplayServer.clipboard_get


func _init() -> void:
	name = "WimiTextDialog"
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
	var start := fit(text)
	opened.emit()
	if external_entry.is_valid() and max_lines <= 1:
		_waiting_external = true
		if bool(external_entry.call(start, shown_title, max_length, _external_done)):
			return
		_waiting_external = false
	_title_label.text = shown_title
	_title_label.visible = not shown_title.is_empty()
	line_button.visible = max_lines > 1
	field.custom_minimum_size = Vector2(0.0, 30.0 * clampi(max_lines, 1, 6) + 18.0)
	_good = start
	_start = start
	_ask(false)
	_delete_held = -1
	field.text = start
	field.clear_undo_history()
	_caret_to(start.length())
	_page = 0
	_shift = false
	_fill_keys()
	_on_pad = keys_on_open
	show()
	add_to_group(WimiBackNavigation.DISMISSABLE_GROUP)
	_show_keys(keys_on_open)
	_refresh()


## Finishes: emits submitted with the text, closes, and returns the focus.
func finish() -> void:
	if not visible:
		return
	_hold_rules()
	var text := field.text
	_close()
	submitted.emit(text)


## Cancels: emits canceled, closes, and returns the focus. With
## `ask_before_losing` and a text that changed, it asks first (and asked
## already, it goes back to the text). throw_away() cancels without asking.
func cancel() -> void:
	if not visible:
		return
	if is_asking():
		_ask(false)
	elif ask_before_losing and field.text != _start:
		_ask(true)
	else:
		throw_away()


## Closes without the text, whatever it is: emits canceled.
func throw_away() -> void:
	if not visible:
		return
	_close()
	canceled.emit()


## Whether it is asking before losing the text.
func is_asking() -> bool:
	return _question != null and _question.visible


## Writes the hint line again: the pad in hand is another kind of pad, or the
## game's own words changed.
func refresh_hints() -> void:
	_refresh()


## WimiBackNavigation calls this for a node in its dismissable group.
func dismiss() -> void:
	cancel()


## `text` cut to the rules: line breaks become spaces with one line.
func fit(text: String) -> String:
	var out := text.replace("\r\n", "\n").replace("\r", "\n").replace("\t", " ")
	if max_lines <= 1:
		out = out.replace("\n", " ")
	else:
		out = "\n".join(out.split("\n").slice(0, max_lines))
	return out.left(max_length) if max_length > 0 else out


## Types `text` at the caret (over what is selected), as much of it as the rules
## allow. It is cut before it goes in: a TextEdit given a whole book to lay out
## would hold the game up for seconds.
func type_text(text: String) -> void:
	var chosen := field.get_selected_text()
	var added := _cut(text, field.text.length() - chosen.length(), field.text.count("\n") - chosen.count("\n"))
	if not added.is_empty() or not chosen.is_empty():
		field.insert_text_at_caret(added)
	_hold_rules()


## Pastes what is copied, as Ctrl+V does.
func paste() -> void:
	type_text(String(_clipboard.call()))


## Deletes the character before the caret.
func backspace() -> void:
	field.backspace()
	_hold_rules()


## Moves the caret `step` characters, over line ends too.
func move_caret(step: int) -> void:
	_caret_to(clampi(_caret_index() + step, 0, field.text.length()))


## The key that types `key` ("q", "Q" with shift on), or null.
func key_button(key: String) -> Button:
	for child in keys.get_children():
		if (child as Button).text == key:
			return child as Button
	return null


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventJoypadButton:
		_pad = event.device
	var kind := WimiMenuKeys.device_kind(event)
	if kind != WimiMenuKeys.Kind.NONE and (kind == WimiMenuKeys.Kind.PAD) != _on_pad:
		_on_pad = kind == WimiMenuKeys.Kind.PAD
		if _on_pad and not keys.visible and not is_asking():
			# The pad's first press only brings the letters up.
			_show_keys(true)
			_refresh()
			var first := event as InputEventJoypadButton
			if first == null or first.button_index != JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				return
		_refresh()
	if is_asking():
		_question_input(event)
	elif event is InputEventJoypadButton:
		_pad_input(event as InputEventJoypadButton)
	elif event is InputEventKey:
		_key_input(event as InputEventKey)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_XBUTTON1:
		get_viewport().set_input_as_handled()


## While it asks, only the two answers: the focus moves between them, and B and
## Esc go back to the text.
func _question_input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	var key := event as InputEventKey
	if (pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B) \
			or (key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE):
		_take(_ask.bind(false))
	elif pad != null and (WimiMenuKeys.is_launch(pad) or WimiMenuKeys.is_secondary(pad)):
		_take(Callable())


func _ask(on: bool) -> void:
	var was := is_asking()
	_question.visible = on
	_card.visible = not on
	_delete_held = -1
	if on:
		_before_question = _inside_focus
		_inside_focus = keep_button
		keep_button.grab_focus()
	elif was and visible:
		_inside_focus = null
		if not WimiFocus.restore(_before_question):
			_focus_start()


## A held delete button goes on deleting.
func _process(delta: float) -> void:
	if _delete_held < 0:
		return
	if not is_visible_in_tree() or not Input.is_joy_button_pressed(_pad, _delete_held as JoyButton):
		_delete_held = -1
		return
	_delete_in -= delta
	while _delete_in <= 0.0:
		_delete_in += DELETE_EVERY
		backspace()


func _pad_input(pad: InputEventJoypadButton) -> void:
	if not pad.pressed:
		return
	if pad.button_index == JOY_BUTTON_B:
		_take(cancel)
	elif WimiMenuKeys.is_launch(pad):
		_take(finish)
	elif WimiMenuKeys.is_secondary(pad):
		_take(backspace)
		_delete_held = int(pad.button_index)
		_delete_in = DELETE_BEFORE
	elif pad.button_index == JOY_BUTTON_Y:
		_take(type_text.bind(" "))
	elif pad.button_index == JOY_BUTTON_LEFT_SHOULDER:
		_take(move_caret.bind(-1))
	elif pad.button_index == JOY_BUTTON_RIGHT_SHOULDER:
		_take(move_caret.bind(1))


func _key_input(key: InputEventKey) -> void:
	if not key.pressed or field.has_ime_text():
		return
	if key.keycode == KEY_ESCAPE:
		_take(cancel)
		return
	var typing := field.has_focus()
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		if (typing and max_lines <= 1) or key.ctrl_pressed or key.meta_pressed:
			_take(finish if not key.echo else Callable())
		return
	if key.keycode == KEY_TAB:
		if typing:
			_take(done_button.grab_focus)
		return
	if not typing and (key.unicode >= 32 or key.keycode == KEY_BACKSPACE):
		# Typed with the focus on a letter or a button: it goes into the field.
		if key.unicode == 32:
			return
		field.grab_focus()


func _take(action: Callable) -> void:
	# Read first: the action may close the dialog.
	var viewport := get_viewport()
	if action.is_valid():
		action.call()
	viewport.set_input_as_handled()


## Whatever just went in beyond the rules comes out again, from its end; the
## rest of the text stays.
func _hold_rules() -> void:
	var now := field.text
	if now == _good:
		return
	if fit(now) != now:
		var head := 0
		var most := mini(now.length(), _good.length())
		while head < most and now[head] == _good[head]:
			head += 1
		var tail := 0
		while tail < most - head and now[now.length() - 1 - tail] == _good[_good.length() - 1 - tail]:
			tail += 1
		var before := now.left(head)
		var after := now.right(tail) if tail > 0 else ""
		var added := _cut(now.substr(head, now.length() - head - tail), before.length() + after.length(),
				before.count("\n") + after.count("\n"))
		field.text = before + added + after
		_caret_to((before + added).length())
	_good = field.text
	_refresh()


## As much of `text` as fits beside `length` characters with `breaks` line ends
## among them, within the rules.
func _cut(text: String, length: int, breaks: int) -> String:
	var room := maxi(max_length - length, 0)
	var out := text
	if max_length > 0:
		# The room first, so the rest works on a short text whatever was pasted.
		# Two for each: a \r may still go.
		out = out.left(2 * room)
	out = out.replace("\r\n", "\n").replace("\r", "\n").replace("\t", " ")
	if max_lines <= 1:
		out = out.replace("\n", " ")
	else:
		var at := -1
		for i in maxi(max_lines - breaks, 1):
			at = out.find("\n", at + 1)
			if at < 0:
				break
		if at >= 0:
			out = out.left(at)
	return out.left(room) if max_length > 0 else out


func _caret_index() -> int:
	var at := field.get_caret_column()
	for line in field.get_caret_line():
		at += field.get_line(line).length() + 1
	return at


func _caret_to(index: int) -> void:
	var line := 0
	var left := index
	while line < field.get_line_count() - 1 and left > field.get_line(line).length():
		left -= field.get_line(line).length() + 1
		line += 1
	field.set_caret_line(line)
	field.set_caret_column(left)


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
		submitted.emit(fit(entered))
	else:
		canceled.emit()


func _show_keys(on: bool) -> void:
	keys.visible = on
	_tools.visible = on
	_focus_start()
	_focus.wire_later()


## On the letters while they are up, else in the field.
func _focus_start() -> void:
	if keys.visible and keys.get_child_count() > 0:
		(keys.get_child(mini(keys.columns, keys.get_child_count() - 1)) as Control).grab_focus()
	else:
		field.grab_focus()


func _on_focus_changed(control: Control) -> void:
	if not visible or control == null:
		return
	if is_ancestor_of(control):
		_inside_focus = control
	elif _inside_focus != null and is_instance_valid(_inside_focus) and _inside_focus.is_visible_in_tree():
		_inside_focus.grab_focus()
	else:
		_focus_start()


func _refresh() -> void:
	if not _built:
		return
	_note_label.text = String(TranslationServer.translate(note)).replace("{left}", str(maxi(max_length - field.text.length(), 0)))
	_note_label.visible = not note.is_empty()
	_hints.visible = show_hints
	if hint_line.is_valid():
		_hints.text = String(hint_line.call(_on_pad, max_lines))
	elif _on_pad:
		var jobs := PackedStringArray()
		for job: Array in [[[JOY_BUTTON_A], "type"], [WimiMenuKeys.pad_buttons["secondary"], "delete"], [[JOY_BUTTON_Y], "space"],
				[[JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER], "move"], [WimiMenuKeys.pad_buttons["launch"], "done"],
				[[JOY_BUTTON_B], "cancel"]]:
			var buttons := PackedStringArray()
			for button: int in job[0]:
				buttons.append(_pad_name(button as JoyButton))
			jobs.append("%s: %s" % [" / ".join(buttons), TranslationServer.translate(String(job[1]))])
		_hints.text = " · ".join(jobs)
	else:
		_hints.text = ("Enter %s" if max_lines <= 1 else "Ctrl+Enter %s") % TranslationServer.translate("done") + " · Esc %s" % TranslationServer.translate("cancel")


## What the pad in hand calls `button`.
func _pad_name(button: JoyButton) -> String:
	if pad_button_name.is_valid():
		return String(pad_button_name.call(button))
	if ResourceLoader.exists(INPUT_EVENTS):
		var names := load(INPUT_EVENTS) as GDScript
		return String(names.call(&"button_name", button, names.call(&"pad_style", _pad)))
	var xbox := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_START: "Start",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB"}
	return String(xbox.get(button, "Button %d" % button))


## The buttons of the page shown, as shift has them. The same buttons stay (the
## focus does too): only what they type changes.
func _fill_keys() -> void:
	var rows: Array = pages[_page]
	keys.columns = String(rows[0]).length()
	var letters := "".join(PackedStringArray(rows))
	while keys.get_child_count() > letters.length():
		var last := keys.get_child(-1)
		keys.remove_child(last)
		last.queue_free()
	for i in letters.length():
		var button: Button = null
		if i < keys.get_child_count():
			button = keys.get_child(i) as Button
		else:
			button = Button.new()
			button.name = "Key%d" % i
			button.custom_minimum_size = key_min_size
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			button.add_theme_font_size_override(&"font_size", key_font_size)
			button.pressed.connect(_on_key.bind(button))
			keys.add_child(button)
		var upper := letters[i].to_upper()
		button.text = upper if _shift and upper.length() == 1 else letters[i]
	shift_button.set_pressed_no_signal(_shift)
	page_button.text = page_names[(_page + 1) % pages.size()]


func _on_key(button: Button) -> void:
	type_text(button.text)
	if _shift:
		# One capital at a time.
		_shift = false
		_fill_keys()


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
	var card := _new_card(center, "Card")
	_card = card
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	card.add_child(column)
	_title_label = Label.new()
	_title_label.name = "Title"
	_title_label.theme_type_variation = &"HeadingLabel"
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title_label)
	field = Field.new()
	field.name = "Field"
	(field as Field).dialog = self
	field.caret_multiple = false
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.context_menu_enabled = false
	field.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if field_font_size > 0:
		field.add_theme_font_size_override(&"font_size", field_font_size)
	field.text_changed.connect(_hold_rules)
	column.add_child(field)
	_note_label = Label.new()
	_note_label.name = "Note"
	_note_label.theme_type_variation = &"MutedLabel"
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	column.add_child(_note_label)
	keys = GridContainer.new()
	keys.name = "Keys"
	keys.add_theme_constant_override(&"h_separation", 6)
	keys.add_theme_constant_override(&"v_separation", 6)
	column.add_child(keys)
	_tools = HBoxContainer.new()
	_tools.name = "Tools"
	_tools.add_theme_constant_override(&"separation", 6)
	column.add_child(_tools)
	shift_button = _button(_tools, "ShiftButton", "⇧")
	shift_button.toggle_mode = true
	shift_button.toggled.connect(func(on: bool) -> void:
		_shift = on
		_fill_keys())
	page_button = _button(_tools, "PageButton", "")
	page_button.pressed.connect(func() -> void:
		_page = (_page + 1) % pages.size()
		_fill_keys()
		_focus.wire_later())
	space_button = _button(_tools, "SpaceButton", space_text)
	space_button.size_flags_stretch_ratio = 2.5
	space_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	space_button.pressed.connect(func() -> void: type_text(" "))
	line_button = _button(_tools, "LineButton", "↵")
	line_button.pressed.connect(func() -> void: type_text("\n"))
	delete_button = _button(_tools, "DeleteButton", "⌫")
	delete_button.pressed.connect(backspace)
	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.add_theme_constant_override(&"separation", 8)
	column.add_child(buttons)
	cancel_button = _button(buttons, "CancelButton", cancel_text)
	cancel_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	done_button = _button(buttons, "DoneButton", done_text)
	done_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	done_button.theme_type_variation = &"PrimaryButton"
	cancel_button.pressed.connect(cancel)
	done_button.pressed.connect(finish)
	_hints = Label.new()
	_hints.name = "Hints"
	_hints.theme_type_variation = &"HelpLabel"
	_hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hints.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hints.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	column.add_child(_hints)
	_focus = WimiFocus.new()
	_focus.name = "Focus"
	_focus.root = card
	_focus.shoulder_buttons = false
	_focus.grab_focus = false
	card.add_child(_focus)
	_build_question(center)


func _new_card(parent: Control, card_name: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = card_name
	if card_style != null:
		card.add_theme_stylebox_override(&"panel", card_style)
	else:
		card.theme_type_variation = &"CardPanel"
	card.custom_minimum_size = Vector2(card_width, 0.0)
	parent.add_child(card)
	return card


## The question of `ask_before_losing`, in the card's place while it is up.
func _build_question(parent: Control) -> void:
	_question = _new_card(parent, "Question")
	_question.visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_question.add_child(column)
	var text := Label.new()
	text.name = "Text"
	text.text = lose_text
	text.theme_type_variation = &"HeadingLabel"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(text)
	keep_button = _button(column, "KeepButton", keep_text)
	keep_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	keep_button.pressed.connect(_ask.bind(false))
	throw_button = _button(column, "ThrowButton", throw_text)
	throw_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	throw_button.pressed.connect(throw_away)
	var focus := WimiFocus.new()
	focus.name = "Focus"
	focus.root = _question
	focus.shoulder_buttons = false
	focus.grab_focus = false
	_question.add_child(focus)


func _button(parent: Control, button_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = text
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0.0, 44.0)
	button.add_theme_font_size_override(&"font_size", key_font_size - 2)
	parent.add_child(button)
	return button


## The text field: a paste goes through the dialog, which cuts it first.
class Field extends TextEdit:
	var dialog: WimiTextDialog = null

	func _paste(_caret_index: int) -> void:
		dialog.paste()

	func _paste_primary_clipboard(_caret_index: int) -> void:
		dialog.type_text(DisplayServer.clipboard_get_primary())
