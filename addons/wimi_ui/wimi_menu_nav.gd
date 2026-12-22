class_name WimiMenuNav
extends RefCounted
## Row behaviours for a menu worked by keys or a pad, for plain Godot
## controls (WimiCycler, WimiToggleRow and WimiNumberRow do this themselves):
## Left / Right change a row's value rather than the focus, text fields are
## never typed into by just moving over them, and tooltips - which a pad
## cannot hover - become help text a WimiMenuFooter shows.
##
##   WimiMenuNav.cycle_keys($Quality)       # Left / Right step the list
##   WimiMenuNav.toggle_keys($Vsync)        # Left off, Right on
##   WimiMenuNav.number_keys($Rounds)       # Left / Right step a SpinBox
##   WimiMenuNav.text_row($NameEdit)        # Accept edits; Up/Down/Esc end it
##   WimiMenuNav.adopt_tooltips(self)       # tooltips -> footer help
##   WimiMenuNav.focus($JoinButton)         # focus without starting to edit
##
## Godot 4.8: moving the focus onto a LineEdit with the keys does not start
## editing it, but grab_focus() does, and so do Enter and a click. Each call
## wires a control once, however often it is made. All static.

## Meta set on a control once wired, by what: "cycle", "toggle", "number", "text".
const WIRED_META := &"wimi_menu_nav"
## Meta holding a control's help text.
const HELP_META := &"wimi_help"
## Meta keeping a focusable control out of a WimiMenuScreen's rows.
const SKIP_META := &"wimi_menu_skip"
## Meta on a Container whose focusable children are one row, walked with
## Left / Right (two buttons side by side).
const ROW_META := &"wimi_menu_row"
const PAD_CANCELS_META := &"wimi_pad_cancels"

## A pad holds a direction down without repeating it, as keys do: this steps a
## SpinBox on while Left or Right stays held on it (see number_keys).
class HeldStep extends Node:
	## The first repeat comes after this long, the next ones this far apart (s).
	const DELAY := 0.4
	const INTERVAL := 0.06

	var spin: SpinBox = null
	var _step: int = 0
	var _wait: float = 0.0


	func _ready() -> void:
		set_process(_step != 0)


	func hold(step: int) -> void:
		_step = step
		_wait = DELAY
		set_process(true)


	func _process(delta: float) -> void:
		var action := &"ui_left" if _step < 0 else &"ui_right"
		if not spin.has_focus() or not spin.editable or not Input.is_action_pressed(action):
			_step = 0
			set_process(false)
			return
		_wait -= delta
		while _wait <= 0.0:
			_wait += INTERVAL
			spin.value += spin.step * _step


## Left / Right step `option` to the previous / next item it can show -
## stopping at the ends, skipping separators and disabled items - and emit
## item_selected as a pick from its list would. Accept still opens the list.
static func cycle_keys(option: OptionButton) -> void:
	if not _wire(option, "cycle"):
		return
	option.gui_input.connect(func(event: InputEvent) -> void:
		var step := WimiFocus.horizontal_step(event)
		if step == 0:
			return
		option.accept_event()
		var index := step_index(option, step)
		if index != option.selected:
			option.select(index)
			option.item_selected.emit(index))


## The item `step` (-1 / +1) from `option`'s selected one that can be picked,
## or the selected one at an end.
static func step_index(option: OptionButton, step: int) -> int:
	var index := option.selected
	var at := index + step
	while at >= 0 and at < option.item_count:
		if not option.is_item_separator(at) and not option.is_item_disabled(at):
			return at
		at += step
	return index


## Left / Right on `control` call `on_step` with -1 / +1; the focus stays.
static func cycle_callable(control: Control, on_step: Callable) -> void:
	if not _wire(control, "cycle"):
		return
	control.gui_input.connect(func(event: InputEvent) -> void:
		var step := WimiFocus.horizontal_step(event)
		if step == 0:
			return
		control.accept_event()
		on_step.call(step))


## Left turns `button` off, Right on (toggled emitted when it changes); the
## focus stays. Accept still toggles it.
static func toggle_keys(button: BaseButton) -> void:
	if not _wire(button, "toggle"):
		return
	button.gui_input.connect(func(event: InputEvent) -> void:
		var step := WimiFocus.horizontal_step(event)
		if step == 0:
			return
		button.accept_event()
		if not button.disabled:
			button.button_pressed = step > 0)


## A plain SpinBox as a row of a menu, looking as it did. The box takes the
## focus rather than its text (which would swallow the d-pad), drawn with the
## field's own focus frame, and:
##   Left / Right           step the value; held on a pad they repeat, as keys do
##   Up / Down              go on to the next control
##   Accept on a pad        steps up
##   Accept on the keyboard, a digit, a sign or a point, a click on the number
##                          type into it; Enter or Esc goes back to the row
## WimiNumberRow is the same row drawn like a cycler, for whole numbers.
static func number_keys(spin: SpinBox) -> void:
	if not _wire(spin, "number"):
		return
	var field := spin.get_line_edit()
	spin.focus_mode = Control.FOCUS_ALL
	field.focus_mode = Control.FOCUS_CLICK
	field.draw.connect(func() -> void:
		if spin.has_focus():
			field.draw_style_box(_frame_only(field.get_theme_stylebox(&"focus")), Rect2(Vector2.ZERO, field.size)))
	spin.focus_entered.connect(field.queue_redraw)
	spin.focus_exited.connect(field.queue_redraw)
	field.editing_toggled.connect(func(typing: bool) -> void:
		if not typing and field.has_focus():
			spin.grab_focus.call_deferred())
	var held := HeldStep.new()
	held.spin = spin
	spin.add_child(held, false, Node.INTERNAL_MODE_BACK)
	spin.gui_input.connect(func(event: InputEvent) -> void:
		if not spin.editable or not spin.has_focus():
			return
		var step := WimiFocus.horizontal_step(event)
		var typed := event as InputEventKey
		if step != 0:
			spin.accept_event()
			spin.value += spin.step * step
			if typed == null:
				held.hold(step)
		elif event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_right", true):
			spin.accept_event()  # a held stick: stepped already
		elif event.is_action_pressed(&"ui_accept"):
			spin.accept_event()
			if typed == null:
				spin.value += spin.step
			else:
				_type_in(field, "")
		elif typed != null and typed.pressed and typed.unicode > 0 and "0123456789.,-".contains(String.chr(typed.unicode)):
			spin.accept_event()
			_type_in(field, String.chr(typed.unicode)))


## Starts typing in `field`: over the whole of it, or with `start` in its place.
static func _type_in(field: LineEdit, start: String) -> void:
	field.grab_focus()
	if not field.is_editing():
		field.edit()
	if start.is_empty():
		field.select_all()
		return
	# Later this frame: as it starts being typed in, the box writes its value there
	# again and selects it.
	(func() -> void:
		field.text = start
		field.caret_column = start.length()
		field.deselect()).call_deferred()


## A field's focus box without its fill, to draw over the text.
static func _frame_only(box: StyleBox) -> StyleBox:
	var flat := box as StyleBoxFlat
	if flat == null or not flat.draw_center:
		return box
	var frame := flat.duplicate() as StyleBoxFlat
	frame.draw_center = false
	return frame


## A text field in a list of rows. Moving onto it never starts typing, and:
##   not editing, Accept - starts editing;
##   editing, Up / Down - stops editing and moves on, as from any row;
##   editing, Back (Esc, B) - stops editing and stays on the screen;
##   editing, a pad's Accept - stops editing (Enter submits as usual, and
##     Space types a space).
##   editing, a letter or Backspace that an action of the menu is also on (X to go
##     back, W and S to move) - types or deletes.
static func text_row(edit: LineEdit) -> void:
	if not _wire(edit, "text"):
		return
	edit.gui_input.connect(func(event: InputEvent) -> void:
		if not edit.editable:
			return
		if not edit.is_editing():
			if event.is_action_pressed(&"ui_accept"):
				edit.accept_event()
				edit.edit()
			return
		if _is_typing(event) and (event.is_action(&"ui_cancel") or event.is_action(&"ui_up") or event.is_action(&"ui_down")):
			edit.accept_event()
			_type(edit, event as InputEventKey)
		elif event.is_action_pressed(&"ui_cancel"):
			edit.accept_event()
			edit.unedit()
		elif event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_down", true):
			edit.accept_event()
			edit.unedit()
			var side := SIDE_TOP if event.is_action_pressed(&"ui_up", true) else SIDE_BOTTOM
			var next := edit.find_valid_focus_neighbor(side)
			if next != null and next != edit:
				focus(next)
		elif event.is_action_pressed(&"ui_accept") and not (event is InputEventKey):
			edit.accept_event()
			edit.unedit())


## A letter, a sign or Backspace: a menu may also go back on X or walk on W and S.
static func _is_typing(event: InputEvent) -> bool:
	var key := event as InputEventKey
	return key != null and key.pressed and not key.is_command_or_control_pressed() and (key.unicode > 32 or KEY_BACKSPACE in [key.keycode, key.physical_keycode])


## Done here, since LineEdit too stops editing on ui_cancel.
static func _type(edit: LineEdit, key: InputEventKey) -> void:
	var before := edit.text
	if edit.has_selection():
		var from := edit.get_selection_from_column()
		edit.delete_text(from, edit.get_selection_to_column())
		edit.deselect()
		edit.caret_column = from
	elif key.unicode <= 32:
		edit.delete_char_at_caret()
	if key.unicode > 32:
		edit.insert_text_at_caret(String.chr(key.unicode))
	if edit.text != before:
		edit.text_changed.emit(edit.text)


## Moves every tooltip under `root` (and its own) into the help meta and
## clears the tooltip; help already set is kept. Call it again after building
## rows in code.
static func adopt_tooltips(root: Node) -> void:
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "Control", true, false))
	for node in nodes:
		var control := node as Control
		if control == null or control.tooltip_text.is_empty():
			continue
		if not control.has_meta(HELP_META):
			control.set_meta(HELP_META, control.tooltip_text)
		control.tooltip_text = ""


## Sets `control`'s help text.
static func set_help(control: Control, text: String) -> void:
	control.set_meta(HELP_META, text)


## The help text for `control`: its own, else its nearest ancestor's below
## `stop` (exclusive; null: any). "" when there is none.
static func help_of(control: Control, stop: Node = null) -> String:
	var node: Node = control
	while node != null and node != stop:
		if node.has_meta(HELP_META):
			return String(node.get_meta(HELP_META))
		node = node.get_parent()
	return ""


## Focuses `control` without starting to edit it (grab_focus() on a LineEdit
## starts editing, which a pad user could not get out of). Does nothing with
## a control that cannot take the focus.
static func focus(control: Control) -> void:
	if control == null or not control.is_inside_tree() or control.focus_mode == Control.FOCUS_NONE:
		return
	control.grab_focus()
	var edit := control as LineEdit
	if edit != null and edit.is_editing():
		edit.unedit()


## A Godot dialog (AcceptDialog, ConfirmationDialog, FileDialog) cancelled by
## a pad's `button` as Esc cancels it - its own close: hidden, `canceled`
## emitted. Taken in the dialog, so what is under it never sees the press.
## Not while hidden, nor for a dialog Esc does not close. Once per dialog.
static func pad_cancels(dialog: AcceptDialog, button: JoyButton = JOY_BUTTON_B) -> void:
	if dialog == null or dialog.has_meta(PAD_CANCELS_META):
		return
	dialog.set_meta(PAD_CANCELS_META, true)
	dialog.window_input.connect(func(event: InputEvent) -> void:
		var pad := event as InputEventJoypadButton
		if pad == null or not pad.pressed or pad.button_index != button:
			return
		if not dialog.visible or not dialog.dialog_close_on_escape:
			return
		dialog.set_input_as_handled()
		dialog.notification(Window.NOTIFICATION_WM_CLOSE_REQUEST))


## Marks `control` wired for `what`; false when it already was.
static func _wire(control: Control, what: String) -> bool:
	if control == null:
		return false
	var wired: PackedStringArray = control.get_meta(WIRED_META, PackedStringArray())
	if wired.has(what):
		return false
	wired.append(what)
	control.set_meta(WIRED_META, wired)
	return true
