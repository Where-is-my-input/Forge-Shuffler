class_name WimiNumericKeypad
extends GridContainer
## An on-screen keypad - digits by default, or any keys (a formula pad's "^",
## "(", "²") - so a touch player is not left hunting through the system
## keyboard's symbol layout, and a pad player can type at all.
##
## It emits key presses rather than touching a field, so the owner decides
## which field gets them; or set `target` to a LineEdit and it types into it
## (at its caret, keeping its max_length, emitting its text_changed).
##
##   $Keypad.keys = PackedStringArray(["7", "8", "9", "4", "5", "6", "1", "2", "3", "-", "0", "⌫"])
##   $Keypad.key_pressed.connect(func(key: String) -> void: _answer += key)
##
## With `focusable` the keys take the focus: arrows / d-pad move over the
## grid and Accept presses. Off, they never take it, so a field keeps its
## caret and the system keyboard stays shut on a phone.

## A key other than the backspace key was pressed.
signal key_pressed(text: String)
## The backspace key was pressed.
signal backspace_pressed
## One of `action_keys` was pressed (nothing was typed).
signal action_pressed(key: String)

## The keys, row by row (`columns` to a row).
@export var keys: PackedStringArray = PackedStringArray(["7", "8", "9", "4", "5", "6", "1", "2", "3", ".", "0", "⌫"]):
	set(value):
		keys = value
		if is_inside_tree():
			rebuild()
## The key that deletes instead of typing.
@export var backspace_key: String = "⌫"
## Keys that do something instead of typing ("C" to clear, "✓" to finish):
## pressing one emits `action_pressed(key)` and types nothing, whatever the
## `target`.
@export var action_keys: PackedStringArray = PackedStringArray()
## Keys take the focus (pad and keyboard use). It can change while the keypad is
## up, for a game that lets a pad onto the keys and keeps a tapped key from taking
## the focus: the keys stay the same buttons, and one with the focus loses it when
## this goes off.
@export var focusable: bool = true:
	set(value):
		focusable = value
		for child in get_children():
			if child is Button:
				(child as Button).focus_mode = _key_focus_mode()
## The least size of each key.
@export var key_min_size: Vector2 = Vector2(56, 56)
## The keys' text size. 0: the theme's Button font_size.
@export var key_font_size: int = 0
## A LineEdit typed into. Empty: none (only the signals).
@export_node_path("LineEdit") var target: NodePath = NodePath()


func _init() -> void:
	columns = 3
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	rebuild()


## Makes the key buttons afresh from `keys`.
func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for key in keys:
		var button := Button.new()
		button.name = "Key%d" % get_child_count()
		button.text = key
		button.custom_minimum_size = key_min_size
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = _key_focus_mode()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		if key_font_size > 0:
			button.add_theme_font_size_override(&"font_size", key_font_size)
		button.pressed.connect(press.bind(key))
		add_child(button)


## The button of `key`, or null.
func key_button(key: String) -> Button:
	var index := keys.find(key)
	return get_child(index) as Button if index >= 0 and index < get_child_count() else null


## Presses `key` as if tapped.
func press(key: String) -> void:
	if action_keys.has(key) and key != backspace_key:
		action_pressed.emit(key)
		return
	var field: LineEdit = null
	if not target.is_empty():
		field = get_node_or_null(target) as LineEdit
	if key == backspace_key:
		if field != null:
			_backspace(field)
		backspace_pressed.emit()
		return
	if field != null:
		_type(field, key)
	key_pressed.emit(key)


func _key_focus_mode() -> Control.FocusMode:
	return Control.FOCUS_ALL if focusable else Control.FOCUS_NONE


static func _type(field: LineEdit, key: String) -> void:
	if not field.editable:
		return
	var text := field.text
	if field.max_length > 0 and text.length() + key.length() > field.max_length:
		return
	var at := field.caret_column
	field.text = text.insert(at, key)
	field.caret_column = at + key.length()
	field.text_changed.emit(field.text)


static func _backspace(field: LineEdit) -> void:
	var at := field.caret_column
	if not field.editable or at <= 0:
		return
	field.text = field.text.erase(at - 1, 1)
	field.caret_column = at - 1
	field.text_changed.emit(field.text)
