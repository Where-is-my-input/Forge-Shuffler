class_name WimiTextScroll
extends ScrollContainer
## A long text on a menu screen (how to play, credits, a licence) in the room
## its container gives it, however long: the rows under it (Back) stay on
## screen with the focus on them, and the text scrolls by
##   - the mouse wheel, a finger and its scroll bar (ScrollContainer's own);
##   - a pad's right stick (a WimiStickScroll of its own);
##   - Up / Down (ui_up, ui_down) where the focus has nowhere to go that way:
##     a step each press, on while held;
##   - Page Up / Page Down and Home / End.
##
##   var text := WimiTextScroll.new()
##   text.text = tr("HOW_TO_PLAY")
##   screen.add_child(text)          # above the screen's Back button
##   screen.hint_jobs = ["select", "back", "scroll"]   # "Right stick: scroll"
##
## A very long text (every licence of WimiLicences, 90,000 letters) goes in as
## sections instead: a title and its paragraphs each, laid out over a few frames
## in many labels, so the menu never stops for it.
##
##   text.show_sections([WimiLicences.section("My Game", tr("CREDITS")),
##       WimiLicences.engine(), WimiLicences.components()] + WimiLicences.licences())
##
## It never takes the focus and is no row of a WimiMenuScreen. The keys count
## while the focus is under `scope`, not while text is typed, nor in a
## question over it (WimiMenuConfirm). A press it can't use (the text is at
## its end, or fits) goes on as if it weren't there.

## The last of show_sections() is laid out.
signal filled

## Pixels a press of Up or Down scrolls.
const DEFAULT_STEP := 72.0
## Up or Down held scrolls on after this long.
const HOLD_DELAY := 0.3

## The text, wrapped to the width.
@export_multiline var text: String = "":
	set(value):
		text = value
		if label != null:
			label.text = value
## The label's theme type variation ("" for a plain Label).
@export var variation: StringName = &"":
	set(value):
		variation = value
		if label != null:
			label.theme_type_variation = value
## Pixels a press of Up or Down scrolls.
@export var step: float = DEFAULT_STEP
## Pixels a second while Up or Down is held, and with the stick all the way.
@export var speed: float = 600.0
## Back at the top each time it is shown again.
@export var top_when_shown: bool = true
## The focus under this may scroll it: the WimiMenuScreen it is in, or its
## parent, when null.
@export var scope: Node = null

## The look of a section's title.
@export var title_variation: StringName = &"HeadingLabel"
## Letters of the sections laid out in a frame, about: whole labels, so some go over.
@export var letters_a_frame: int = 2500
## Letters in a label, about: whole paragraphs, so some go over.
@export var letters_a_label: int = 600

## The label holding the text.
var label: Label = null
## Its right stick.
var stick: WimiStickScroll = null
var _held: StringName = &""
var _held_for: float = 0.0
var _fraction: float = 0.0
## The labels of show_sections(), and what is still to come: [text, look].
var _pieces: VBoxContainer = null
var _to_come: Array[Array] = []


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The words keep clear of the scroll bar.
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override(&"margin_right", 16)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(margin)
	label = Label.new()
	label.name = "Text"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(label)
	stick = WimiStickScroll.new()
	stick.name = "Stick"
	stick.scroll = self


func _ready() -> void:
	if scope == null:
		scope = _screen_above()
	stick.scope = scope
	stick.speed = speed
	add_child(stick, false, Node.INTERNAL_MODE_BACK)
	set_process(false)


## Shows `sections`, each {"title", "paragraphs"} as WimiLicences makes them (and
## "variation", its own look), in place of `text`: the first ones at once, the rest
## over the next frames. The words stay as they are written, in whatever language
## the game is: translate the game's own first.
func show_sections(sections: Array[Dictionary]) -> void:
	clear_sections()
	if _pieces == null:
		_pieces = VBoxContainer.new()
		_pieces.name = "Sections"
		_pieces.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pieces.mouse_filter = Control.MOUSE_FILTER_PASS
		_pieces.add_theme_constant_override(&"separation", 12)
		label.get_parent().add_child(_pieces)
	label.visible = false
	_pieces.visible = true
	scroll_vertical = 0
	for section in sections:
		var title := String(section.get("title", ""))
		if not title.is_empty():
			_to_come.append([title, title_variation])
		var look := StringName(section.get("variation", variation))
		var held := PackedStringArray()
		var letters := 0
		for paragraph: String in section.get("paragraphs", PackedStringArray()):
			if letters > 0 and letters + paragraph.length() > letters_a_label:
				_to_come.append(["\n\n".join(held), look])
				held.clear()
				letters = 0
			held.append(paragraph)
			letters += paragraph.length()
		if not held.is_empty():
			_to_come.append(["\n\n".join(held), look])
	_to_come.reverse()
	_lay_out()


## Takes the sections away and shows `text` again. For a screen that is left:
## showing hundreds of labels again takes longer than making the first ones anew.
func clear_sections() -> void:
	_to_come.clear()
	_listen(false)
	label.visible = true
	if _pieces == null:
		return
	_pieces.visible = false
	for piece in _pieces.get_children():
		_pieces.remove_child(piece)
		piece.queue_free()


## Whether all of show_sections() is laid out (true with none).
func is_filled() -> bool:
	return _to_come.is_empty()


## The words on it so far: the sections', or `text`.
func shown_text() -> String:
	if label.visible:
		return text
	var out := PackedStringArray()
	for piece: Label in _pieces.get_children():
		out.append(piece.text)
	return "\n\n".join(out)


## Whether the text is longer than its room.
func overflows() -> bool:
	return stick.overflows()


## Whether there is text left to scroll to, up (-1) or down (1).
func can_scroll(direction: int) -> bool:
	if direction < 0:
		return scroll_vertical > 0
	var bar := get_v_scroll_bar()
	return scroll_vertical < int(ceilf(bar.max_value - bar.page))


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and not _to_come.is_empty():
		_listen(true)
	elif what == NOTIFICATION_EXIT_TREE:
		_listen(false)
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_stop()
		if top_when_shown and is_visible_in_tree():
			scroll_vertical = 0


# In _input, ahead of the GUI: Godot takes Up and Down for its focus moves
# even when they lead nowhere.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_type():
		return
	for action: StringName in [&"ui_up", &"ui_down"]:
		# A stick sends an event for each move past its dead zone: only the first counts.
		var pressed := Input.is_action_just_pressed(action) and event.is_action_pressed(action) \
			if event is InputEventJoypadMotion else event.is_action_pressed(action, true)
		if not pressed:
			continue
		var direction := -1 if action == &"ui_up" else 1
		if not can_scroll(direction) or not _focus_stays(SIDE_TOP if direction < 0 else SIDE_BOTTOM):
			return
		get_viewport().set_input_as_handled()
		if event.is_echo() and _held == action:
			return
		scroll_vertical += int(direction * step)
		# An action sent by code (a WimiMenuStack's repeats) is one step.
		if not event is InputEventAction:
			_held = action
			_held_for = 0.0
			_fraction = 0.0
			set_process(true)
		return
	var target := _jump(event)
	if target >= 0 and target != scroll_vertical and _focus_here() != null:
		get_viewport().set_input_as_handled()
		scroll_vertical = target


func _process(delta: float) -> void:
	var direction := -1 if _held == &"ui_up" else 1
	if _held == &"" or not Input.is_action_pressed(_held) or not is_visible_in_tree() \
			or not _focus_stays(SIDE_TOP if direction < 0 else SIDE_BOTTOM):
		_stop()
		return
	_held_for += delta
	if _held_for < HOLD_DELAY:
		return
	_fraction += direction * speed * delta
	var whole := int(_fraction)
	_fraction -= whole
	scroll_vertical += whole


func _stop() -> void:
	_held = &""
	set_process(false)


## The next labels, letters_a_frame of them.
func _lay_out() -> void:
	var letters := 0
	while not _to_come.is_empty() and letters < letters_a_frame:
		var next: Array = _to_come.pop_back()
		var piece := Label.new()
		piece.text = next[0]
		piece.theme_type_variation = next[1]
		piece.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piece.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_pieces.add_child(piece)
		letters += piece.text.length()
	var more := not _to_come.is_empty()
	_listen(more)
	if not more:
		filled.emit()


## Lays out more each frame, while in the tree.
func _listen(on: bool) -> void:
	var tree := get_tree() if is_inside_tree() else null
	if tree == null:
		return
	if on and not tree.process_frame.is_connected(_lay_out):
		tree.process_frame.connect(_lay_out)
	elif not on and tree.process_frame.is_connected(_lay_out):
		tree.process_frame.disconnect(_lay_out)


## Where a page or an end key scrolls to; -1 for any other event.
func _jump(event: InputEvent) -> int:
	if not event is InputEventKey:
		return -1
	var bar := get_v_scroll_bar()
	var bottom := maxi(int(ceilf(bar.max_value - bar.page)), 0)
	var paged := int(maxf(size.y - step, step))
	if event.is_action_pressed(&"ui_page_down", true):
		return mini(scroll_vertical + paged, bottom)
	if event.is_action_pressed(&"ui_page_up", true):
		return maxi(scroll_vertical - paged, 0)
	if event.is_action_pressed(&"ui_home"):
		return 0
	if event.is_action_pressed(&"ui_end"):
		return bottom
	return -1


## The focused control when its keys may scroll the text, else null.
func _focus_here() -> Control:
	var owner_now := get_viewport().gui_get_focus_owner()
	if owner_now == null or WimiMenuKeys.is_typing(get_viewport()) or not scope.is_ancestor_of(owner_now):
		return null
	var node: Node = owner_now
	while node != null and node != scope:
		if node is WimiMenuConfirm:
			return null
		node = node.get_parent()
	return owner_now


## Whether the focus is here and a move towards `side` would leave it there.
func _focus_stays(side: Side) -> bool:
	var focused := _focus_here()
	if focused == null:
		return false
	var next := focused.find_valid_focus_neighbor(side)
	return next == null or next == focused


func _screen_above() -> Node:
	var node := get_parent()
	while node != null:
		if node is WimiMenuScreen:
			return node
		node = node.get_parent()
	return get_parent()
