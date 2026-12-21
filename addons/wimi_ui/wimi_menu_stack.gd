class_name WimiMenuStack
extends Container
## A menu's screens, one shown at a time, with Back leading to the one
## before. Its children are WimiMenuScreens - each straight under it or in a
## ScrollContainer (or any wrapper) under it - and anything else it leaves
## alone. Every child is fitted to the stack's rect; only the top screen's
## page is visible.
##
##   $Screens.push($Screens/Home)                     # the root: never popped
##   $Home/PlayEntry.pressed.connect(func() -> void: $Screens.push($Screens/Play))
##   $Screens/Home.back_requested.connect(_ask_to_quit)
##   $Screens.changed.connect(_on_screen_changed)      # header, crumbs, footer
##
## Input, only while the stack is visible in the tree:
##   - Back (ui_cancel; the mouse's back button) pops the top screen or, when
##     it cannot (the root, `locked`, its can_back says no), emits the
##     screen's back_requested;
##   - a pad's Start (WimiMenuKeys.is_launch) focuses the top screen's primary
##     button;
##   - a d-pad or stick direction held repeats after `repeat_delay`, every
##     `repeat_interval`: Godot repeats held keys but no joypad input;
##   - with nothing focused (the focused row was hidden), the next move or
##     Accept focuses the top screen's default.
## Only one stack should be visible at a time, or a held direction would
## repeat twice. Sounds are left to the game: connect sound_requested.

## `screen` was pushed and is on top now.
signal pushed(screen: WimiMenuScreen)
## `screen` was popped; `changed` gives the one on top now.
signal popped(screen: WimiMenuScreen)
## The top screen is another one now (after a push, pop, pop_to or replace).
signal changed(screen: WimiMenuScreen)
## A UI sound fits here (&"ui_back" on a pop): play it if the game has one.
signal sound_requested(event: StringName)

const DIRECTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]

## A held joypad direction repeats after this long...
@export var repeat_delay: float = 0.4
## ...and then this often.
@export var repeat_interval: float = 0.09
## While true Back never pops: the top screen's back_requested fires instead
## (a screen busy connecting: Back cancels and stays).
@export var locked: bool = false

var _stack: Array[WimiMenuScreen] = []
## screen -> the control focused when it was pushed, focused again on pop.
var _openers: Dictionary = {}
var _held: StringName = &""
var _held_time: float = 0.0


func _ready() -> void:
	set_process(false)
	child_entered_tree.connect(func(_child: Node) -> void: _sync_pages.call_deferred())
	_sync_pages()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		for child in get_children():
			var control := child as Control
			if control != null and not control.top_level:
				fit_child_in_rect(control, Rect2(Vector2.ZERO, size))


func _get_minimum_size() -> Vector2:
	var out := Vector2.ZERO
	for child in get_children():
		var control := child as Control
		if control != null and control.visible and not control.top_level:
			out = out.max(control.get_combined_minimum_size())
	return out


## Shows `screen` over the current top, which stays underneath for Back.
## `args` reach it as `screen.args` and through its `entered` signal ("title"
## and "path_id" mean something to it). The focus goes to its
## default_focus(). Pushing a screen already in the stack pops back to it.
func push(screen: WimiMenuScreen, args: Dictionary = {}) -> void:
	if screen == null:
		return
	if _stack.has(screen):
		pop_to(screen)
		return
	_openers[screen] = _focus_inside()
	if not _stack.is_empty():
		_page_of(top()).visible = false
	_stack.append(screen)
	_show(screen, args)
	_focus_default(screen)
	pushed.emit(screen)
	changed.emit(screen)


## Takes the top screen off and goes back to the one under it, focusing the
## row that opened it. False on the root, which is never popped.
func pop() -> bool:
	if _stack.size() <= 1:
		return false
	var opener := _pop_one()
	_back_to(opener)
	sound_requested.emit(&"ui_back")
	return true


## Pops until `screen` is on top, focusing the row on it that opened the next
## one. False when `screen` is not in the stack.
func pop_to(screen: WimiMenuScreen) -> bool:
	if not _stack.has(screen):
		return false
	if top() == screen:
		return true
	var opener: Control = null
	while top() != screen:
		opener = _pop_one()
	_back_to(opener)
	sound_requested.emit(&"ui_back")
	return true


## Swaps the top screen for `screen`: Back from it then leads where Back from
## the old one did. On an empty stack it is a push.
func replace(screen: WimiMenuScreen, args: Dictionary = {}) -> void:
	if _stack.is_empty():
		push(screen, args)
		return
	if _stack.has(screen):
		pop_to(screen)
		return
	var old := top()
	var opener: Variant = _openers.get(old)
	_stack.pop_back()
	_openers.erase(old)
	_leave(old)
	_openers[screen] = opener
	_stack.append(screen)
	_show(screen, args)
	_focus_default(screen)
	popped.emit(old)
	changed.emit(screen)


## Empties the stack and pushes `screen` as its root.
func reset(screen: WimiMenuScreen, args: Dictionary = {}) -> void:
	while not _stack.is_empty():
		var old: WimiMenuScreen = _stack.pop_back()
		_openers.erase(old)
		_leave(old)
	push(screen, args)


## What Back does: pop, or the top screen's back_requested when it cannot.
## A header's mouse-only "‹" can call this.
func back() -> void:
	var screen := top()
	if screen == null:
		return
	if locked or _stack.size() <= 1 or not screen.allows_back():
		screen.back_requested.emit()
		return
	pop()


## The screen on top, or null.
func top() -> WimiMenuScreen:
	return null if _stack.is_empty() else _stack[-1]


## The screens, root first.
func screens() -> Array[WimiMenuScreen]:
	return _stack.duplicate()


## How many screens are in the stack.
func depth() -> int:
	return _stack.size()


## Every screen's path_id(), root first: ["home", "options", "audio"].
func path() -> PackedStringArray:
	var out := PackedStringArray()
	for screen in _stack:
		out.append(screen.path_id())
	return out


## Every screen's display_title(), root first, translated.
func titles() -> PackedStringArray:
	var out := PackedStringArray()
	for screen in _stack:
		out.append(tr(screen.display_title()))
	return out


## The crumb over the top screen's title: the titles of the screens under it,
## the root's left out, joined by " › " ("Options › Audio"); "" on the root
## and the screen just above it.
func crumb() -> String:
	var list := titles()
	if list.size() <= 2:
		return ""
	return " › ".join(list.slice(1, list.size() - 1))


## Focuses the top screen's primary button, if it can be. Returns whether.
func focus_primary() -> bool:
	var screen := top()
	if screen == null:
		return false
	var launch := screen.usable_primary()
	if launch == null:
		return false
	WimiMenuNav.focus(launch)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if _stack.is_empty() or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
		return
	if WimiMenuKeys.is_launch(event):
		get_viewport().set_input_as_handled()
		focus_primary()
		return
	# Nothing focused - the focused row was hidden: a move or Accept brings
	# the focus back rather than doing nothing.
	if get_viewport().gui_get_focus_owner() == null:
		for action: StringName in DIRECTIONS + [&"ui_accept"]:
			if event.is_action_pressed(action, true):
				get_viewport().set_input_as_handled()
				_focus_default(top())
				return


func _input(event: InputEvent) -> void:
	# The mouse's back button here, ahead of the GUI: a click lands on the
	# Control under the pointer, which keeps it from _unhandled_input.
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_XBUTTON1:
		if not _stack.is_empty() and is_visible_in_tree():
			get_viewport().set_input_as_handled()
			back()
		return
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	if not is_visible_in_tree():
		_stop_repeat()
		return
	for action in DIRECTIONS:
		if event.is_action_pressed(action):
			if _held != action:
				_held = action
				_held_time = -repeat_delay
				set_process(true)
			return
		if event.is_action_released(action) and _held == action:
			_stop_repeat()


func _process(delta: float) -> void:
	if _held == &"" or not is_visible_in_tree():
		_stop_repeat()
		return
	_held_time += delta
	while _held_time >= 0.0:
		_held_time -= maxf(repeat_interval, 0.01)
		_repeat(_held)


## One more press of `action`, straight to the GUI: through the viewport
## rather than Input, so the action's held state stays as the device has it.
func _repeat(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		get_viewport().push_input(event)


func _stop_repeat() -> void:
	_held = &""
	set_process(false)


func _show(screen: WimiMenuScreen, args: Dictionary) -> void:
	screen.args = args
	_page_of(screen).visible = true
	screen.visible = true
	screen.entered.emit(args)
	screen.chain_focus()


## `old` is off the stack: it keeps its focused row when it remembers one,
## its page goes, and it hears it was left.
func _leave(old: WimiMenuScreen) -> void:
	if old.remember_focus:
		var focused := _focus_inside()
		if focused != null and old.is_ancestor_of(focused):
			old.preferred = focused
	_page_of(old).visible = false
	old.left.emit()


## Pops the top screen without focusing anything; returns its opener.
func _pop_one() -> Control:
	var old: WimiMenuScreen = _stack.pop_back()
	var opener: Variant = _openers.get(old)
	_openers.erase(old)
	_leave(old)
	var screen := top()
	_page_of(screen).visible = true
	screen.chain_focus()
	popped.emit(old)
	return opener as Control if is_instance_valid(opener) else null


func _back_to(opener: Control) -> void:
	var screen := top()
	if opener != null and is_instance_valid(opener) and screen.has_row(opener):
		WimiMenuNav.focus(opener)
	else:
		_focus_default(screen)
	changed.emit(screen)


func _focus_default(screen: WimiMenuScreen) -> void:
	if screen == null:
		return
	var target := screen.default_focus()
	if target != null:
		WimiMenuNav.focus(target)
	else:
		var owner := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if owner != null and is_ancestor_of(owner):
			owner.release_focus()


## The focused control when it is inside this stack, else null.
func _focus_inside() -> Control:
	if not is_inside_tree():
		return null
	var owner := get_viewport().gui_get_focus_owner()
	return owner if owner != null and is_ancestor_of(owner) else null


## The child of the stack holding `screen`: the screen itself, or its wrapper.
func _page_of(screen: Control) -> Control:
	var node: Node = screen
	while node != null and node.get_parent() != self:
		node = node.get_parent()
	return node as Control if node != null else screen


## Hides every page holding a screen but the top one's, however the children
## came: from the scene, or added since.
func _sync_pages() -> void:
	var shown: Control = _page_of(top()) if not _stack.is_empty() else null
	for child in get_children():
		var page := child as Control
		if page != null and page != shown and _holds_screen(page):
			page.visible = false


## Whether `node` is a WimiMenuScreen or holds one.
static func _holds_screen(node: Node) -> bool:
	if node is WimiMenuScreen:
		return true
	for child in node.get_children():
		if _holds_screen(child):
			return true
	return false
