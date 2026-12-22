class_name WimiFocus
extends Node
## Spatial focus wiring for a page of controls, so a d-pad, a stick and the
## arrow keys always land on the control that is visibly up, down, left or
## right - not wherever Godot's own search happens to go - and the shoulder
## buttons (LB / RB) walk the page or switch its tabs.
##
## Add one under a page (its `root` defaults to its parent):
##
##   var focus := WimiFocus.new()
##   $Page.add_child(focus)          # wires once laid out, focuses the first row
##   ...
##   focus.wire_later()               # after enabling/disabling a row
##
## wire() collects the visible, enabled controls under `root` that take focus
## (focus_mode ALL) in tree order, and for each sets:
##   - focus_neighbor_* to the nearest control in that direction, scored by
##     distance along the direction plus a penalty for being off to the side;
##     left/right only reach controls on (nearly) the same row. With no
##     control that way the neighbour is the control itself, so the focus
##     stays rather than jumping somewhere surprising;
##   - focus_next / focus_previous to the next / previous in tree order
##     (wrapping with `wrap_cycle`), which Tab and the shoulders follow.
## Controls inside a SpinBox or a SubViewportContainer stay internal.
## A list in a ScrollContainer longer than what shows is walked row by row, its
## rows out of sight included, before the focus leaves it, and entered from above
## at its first row and from below at its last (set the ScrollContainer's
## follow_focus, so it scrolls along).
##
## It wires again by itself when `root` is shown, a control under it is shown
## or hidden, added or removed, or `tabs` changes tab. Enabling or disabling
## has no signal: call wire_later() after it.
##
## Input (only while `root` is visible and the focus is under it, or nowhere):
##   - LB / RB (or `previous_action` / `next_action`): with `tabs` set, the
##     previous / next tab, focusing its first control; else the previous /
##     next control of the page;
##   - an ItemList keeps Up / Down to itself until its first / last item, then
##     they leave it; Left / Right always leave it;
##   - with nothing focused, any direction or Accept focuses the page.
## With `handles_input` off the node reads no input: the game passes events
## to handle_input() where its own input handling puts them.
##
## Godot 4.8 maps no joypad button to ui_accept or ui_cancel by default: call
## WimiFocus.ensure_pad_actions() once at boot (or map them in the project).
##
## Focus that goes missing (the Steam overlay, an OS dialog, the window losing
## focus): tell the node when an overlay opens and closes with
## overlay_toggled(open), e.g. from GodotSteam's overlay_toggled signal, and
## it puts the focus back on the control that had it. The same happens when
## the application gets the window back with nothing focused
## (`restore_lost_focus`). A popup that closes does the same for itself with
## the static restore(opener, fallback). is_overlay_open() says an overlay is
## up: a game that refocuses a page whose focus went missing waits for it.
##
## A game also played by touch or mouse can keep the focus frame off until the
## player navigates: with `shows_focus` set, a page opens with its first
## control focused but not drawn so, and the first direction or Accept only
## shows where the focus is (nothing unseen is pressed).
##
## The static helpers (collect, wire_controls, neighbor, horizontal_step) work
## without a node.

## wire() just ran over `controls`.
signal wired(controls: Array[Control])
## The shoulders (or the page actions) switched `tabs` to `index`.
signal tab_switched(index: int)

## The page. Null: this node's parent.
@export var root: Control = null
## A TabContainer or TabBar whose tabs the shoulders switch. Null: the
## shoulders walk the page's controls instead.
@export var tabs: Control = null
## With `tabs` a TabContainer whose tab bar shows: the bar is one of the page's
## controls (Left / Right on it switch tabs, Up / Down leave it), so the tabs
## can be found without knowing the shoulders switch them.
@export var tab_bar_in_page: bool = false
## Wire on ready and again whenever the page changes (see the class doc).
@export var auto_wire: bool = true
## focus_next of the last control is the first, and back.
@export var wrap_cycle: bool = true
## After wiring, focus the page if the focus is nowhere or on a control that
## left it. Never takes the focus from outside the page (a popup, a dialog).
@export var grab_focus: bool = true
## LB / RB on any joypad walk the page or switch tabs.
@export var shoulder_buttons: bool = true
## Optional actions doing the same as LB / RB (e.g. Q / E, PgUp / PgDn).
@export var previous_action: StringName = &""
@export var next_action: StringName = &""
## How far apart (pixels) two controls' rows may be for left/right to link
## them.
@export var row_tolerance: float = 16.0
## Up / Down / Left / Right leave an ItemList at its ends.
@export var exit_item_lists: bool = true
## Read input itself (_input). Off: the game calls handle_input() from its
## own input handling instead, so a dialog or a rebinding prompt can take
## the shoulders first.
@export var handles_input: bool = true:
	set(value):
		handles_input = value
		if is_inside_tree():
			set_process_input(value)

## When the application gets its window back and nothing has the focus, put it
## back on the control that had it last (anywhere, not only under `root`).
@export var restore_lost_focus: bool = true

## Whether the focus this node gives is drawn: a `func() -> bool`, true while the
## player navigates (the pad is the device in use, say). While it returns false,
## the focus is given hidden (Control.grab_focus(true)), and a press of a
## direction or Accept on a control whose focus is hidden only shows it. Not
## set: always drawn, every press acts.
var shows_focus: Callable = Callable()

## The controls of the page as of the last wire(), in tree order.
var controls: Array[Control] = []
## Focused first by focus_first() while it is one of `controls`; else the
## control focused last on this page, else the first one.
var preferred: Control = null

var _last_focused: Control = null
var _last_anywhere: Variant = null
var _overlay_owner: Variant = null
var _overlay_open: bool = false
var _pending: bool = false


func _ready() -> void:
	set_process_input(handles_input)
	if root == null:
		root = get_parent() as Control
	if root == null:
		push_warning("WimiFocus: no root Control to wire")
		return
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	if not auto_wire:
		return
	root.visibility_changed.connect(wire_later)
	get_tree().node_added.connect(_on_tree_changed)
	get_tree().node_removed.connect(_on_tree_changed)
	if tabs is TabContainer:
		(tabs as TabContainer).tab_changed.connect(_on_tab_changed)
	elif tabs is TabBar:
		(tabs as TabBar).tab_changed.connect(_on_tab_changed)
	wire_later()


## Wires the page now (see the class doc) and returns its controls.
func wire() -> Array[Control]:
	_pending = false
	if root == null or not is_instance_valid(root):
		controls.clear()
		return controls
	controls = collect(root, _watch if auto_wire else Callable())
	_add_tab_bar()
	wire_controls(controls, wrap_cycle, row_tolerance)
	if tab_bar_in_page and tabs is TabContainer and controls.has((tabs as TabContainer).get_tab_bar()):
		_link_beside_tab_bar((tabs as TabContainer).get_tab_bar())
	wired.emit(controls)
	if grab_focus and root.is_visible_in_tree():
		var owner := get_viewport().gui_get_focus_owner()
		if owner == null or (root.is_ancestor_of(owner) and not controls.has(owner)):
			focus_first()
	return controls


## wire() once, after this frame's layout: several changes in a frame wire
## once. Rows added or removed as the frame ends are laid out only in the next one,
## so it wires again while the page is still moving.
func wire_later() -> void:
	if _pending or not is_inside_tree():
		return
	_pending = true
	_next_frame(_wire_pending)


func _wire_pending() -> void:
	if not _pending:
		return # wire() came first
	_pending = false
	if is_inside_tree():
		wire()
		_next_frame(_wire_if_moved.bind(_layout(), 3))


## wire() again if the page isn't laid out as it was last frame, `times` times at most.
func _wire_if_moved(laid_out: Array[Rect2], times: int) -> void:
	if _pending or not is_inside_tree() or _layout() == laid_out:
		return
	wire()
	if times > 1:
		_next_frame(_wire_if_moved.bind(_layout(), times - 1))


## Calls `what` as the next frame begins. A connection, not an await: a node freed in
## that same frame has its connections skipped, but a function of its that waits goes on
## without it, which Godot logs as an error.
func _next_frame(what: Callable) -> void:
	if not is_inside_tree():
		return
	var frame := get_tree().process_frame
	if not frame.is_connected(what):
		frame.connect(what, CONNECT_ONE_SHOT)


func _layout() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for control: Variant in controls:
		rects.append((control as Control).get_global_rect() if is_instance_valid(control) else Rect2())
	return rects


## Focuses `preferred`, else the control focused last on this page, else the
## first control. Returns whether anything took the focus.
func focus_first() -> bool:
	for candidate: Variant in [preferred, _last_focused]:
		if is_instance_valid(candidate) and controls.has(candidate):
			_give_focus(candidate as Control)
			return true
	if controls.is_empty():
		return false
	_give_focus(controls[0])
	return true


## An overlay (the Steam overlay, a system dialog) opened (`open`) or closed.
## Opening remembers which control has the focus; closing, a frame later,
## puts the focus back on it if it went missing meanwhile. A focus that is
## somewhere else by then stays where it is.
func overlay_toggled(open: bool) -> void:
	if open:
		_overlay_open = true
		_overlay_owner = _focus_now_or_last()
		return
	_overlay_open = false
	var remembered: Variant = _overlay_owner
	_overlay_owner = null
	if not is_inside_tree():
		return
	_next_frame(_restore_if_lost.bind(remembered))


## Whether an overlay is open (between overlay_toggled(true) and (false)). A
## game that refocuses a page whose focus went missing should wait for it, so
## the focus comes back to what had it instead of to the page's first control.
func is_overlay_open() -> bool:
	return _overlay_open


## Focuses `control` if it can take the focus now (in the tree, visible, not
## disabled), else `fallback`: for a popup that closes, so the focus returns
## to what opened it - or, when that has gone, somewhere sensible. Returns
## whether either took it. A LineEdit gets the focus without editing starting.
static func restore(control: Variant, fallback: Variant = null) -> bool:
	for candidate: Variant in [control, fallback]:
		if can_focus(candidate):
			WimiMenuNav.focus(candidate)
			return true
	return false


## Whether `control` can take the focus right now.
static func can_focus(control: Variant) -> bool:
	if control == null or not is_instance_valid(control) or not control.is_inside_tree():
		return false
	if control.focus_mode == Control.FOCUS_NONE or not control.is_visible_in_tree():
		return false
	return not (control is BaseButton and (control as BaseButton).disabled)


## Moves the focus to the previous (-1) or next (+1) control of the page, or
## switches tab when `tabs` is set.
func step_page(direction: int) -> void:
	if tabs != null and _tab_count() > 0:
		_switch_tab(direction)
		return
	var owner := get_viewport().gui_get_focus_owner()
	if owner == null or not controls.has(owner):
		focus_first()
		return
	var path := owner.focus_next if direction > 0 else owner.focus_previous
	var target := owner.get_node_or_null(path) as Control
	if target != null:
		target.grab_focus()


func _input(event: InputEvent) -> void:
	if handle_input(event):
		get_viewport().set_input_as_handled()


## Does what this node does with `event` on its own (the shoulders, an
## ItemList's ends, a page with no focus or a hidden one; see the class doc) and returns
## whether it took it. With `handles_input` off, the game calls this from its
## own input handling, so it decides what comes first.
func handle_input(event: InputEvent) -> bool:
	if root == null or not root.is_visible_in_tree() or not event.is_pressed():
		return false
	var owner := get_viewport().gui_get_focus_owner()
	if owner != null and not root.is_ancestor_of(owner):
		return false
	var page := page_step(event, shoulder_buttons, previous_action, next_action)
	if page != 0:
		if controls.is_empty():
			wire()
		step_page(page)
		return true
	if owner == null:
		return _is_navigation(event) and not controls.is_empty() and focus_first() and _show_focus()
	if shows_focus.is_valid() and not owner.has_focus(true) and _is_navigation(event):
		return _show_focus()
	return exit_item_lists and owner is ItemList and _leave_item_list(owner as ItemList, event)


# --- Static helpers ------------------------------------------------------------------

## The visible, enabled controls under `parent` that take focus (focus_mode
## ALL), in tree order; a SpinBox's or SubViewportContainer's insides are
## left out. `visit` (optional) is called with every Control looked at, shown
## or not.
static func collect(parent: Node, visit: Callable = Callable()) -> Array[Control]:
	var out: Array[Control] = []
	_collect(parent, out, visit)
	return out


static func _collect(parent: Node, out: Array[Control], visit: Callable) -> void:
	for child in parent.get_children():
		var control := child as Control
		if control == null:
			continue
		if visit.is_valid():
			visit.call(control)
		if not control.is_visible_in_tree():
			continue
		if control is BaseButton and (control as BaseButton).disabled:
			continue
		if control is SpinBox and not (control as SpinBox).editable:
			continue
		if control.focus_mode == Control.FOCUS_ALL:
			out.append(control)
		if control is SpinBox or control is SubViewportContainer:
			continue
		_collect(control, out, visit)


## Sets every control's four focus neighbours to its spatial neighbour among
## `list`, and focus_next / focus_previous along the list.
static func wire_controls(list: Array[Control], wrap: bool = true, tolerance: float = 16.0) -> void:
	var count := list.size()
	for i in count:
		var control := list[i]
		var next_index := i + 1
		var previous_index := i - 1
		if wrap:
			next_index = posmod(next_index, count)
			previous_index = posmod(previous_index, count)
		else:
			next_index = mini(next_index, count - 1)
			previous_index = maxi(previous_index, 0)
		control.focus_next = control.get_path_to(list[next_index])
		control.focus_previous = control.get_path_to(list[previous_index])
		link(control, SIDE_TOP, neighbor(control, list, Vector2.UP, tolerance))
		link(control, SIDE_BOTTOM, neighbor(control, list, Vector2.DOWN, tolerance))
		link(control, SIDE_LEFT, neighbor(control, list, Vector2.LEFT, tolerance))
		link(control, SIDE_RIGHT, neighbor(control, list, Vector2.RIGHT, tolerance))


## The control of `candidates` nearest to `control` in `direction` (a unit
## Vector2), or `control` itself when there is none. Left/right only reach
## controls whose rows are within `tolerance` pixels of this one's.
static func neighbor(control: Control, candidates: Array[Control], direction: Vector2, tolerance: float = 16.0) -> Control:
	var list := _overflowing_scroll(control)
	var best := control
	var best_score := INF
	var best_here := false
	for candidate in candidates:
		if candidate == control:
			continue
		var here := list != null and list.is_ancestor_of(candidate)
		if best_here and not here:
			continue
		var rect := _rect_seen_from(control, candidate)
		var other := _rect_seen_from(candidate, control)
		var offset := other.get_center() - rect.get_center()
		var along := offset.dot(direction)
		var across := absf(offset.cross(direction))
		if along < 8.0:
			continue
		var span := (rect.size.x + other.size.x) * 0.5 if direction.y != 0.0 else (rect.size.y + other.size.y) * 0.5
		var gap := maxf(0.0, across - span)
		if direction.x != 0.0 and gap > tolerance:
			continue
		var score := along + gap * 3.0 + across * 0.05
		if score < best_score or (here and not best_here):
			best = candidate
			best_score = score
			best_here = here
	return best


## The innermost ScrollContainer around `control` with more in it than it shows,
## or null.
static func _overflowing_scroll(control: Control) -> ScrollContainer:
	var node := control.get_parent()
	while node != null:
		if node is ScrollContainer and _overflows(node as ScrollContainer):
			return node as ScrollContainer
		node = node.get_parent()
	return null


static func _overflows(scroll: ScrollContainer) -> bool:
	var down := scroll.get_v_scroll_bar()
	var across := scroll.get_h_scroll_bar()
	return down.max_value > down.page + 0.5 or across.max_value > across.page + 0.5


## `control`'s rect for finding the way between it and `other`. In a scrolled
## list `other` is outside of, the rows scrolled out of sight lie over whatever is
## above and below the list: there the whole list counts as squeezed into the part
## that shows, so it is entered at its first or last row, wherever it is scrolled.
static func _rect_seen_from(control: Control, other: Control) -> Rect2:
	var rect := control.get_global_rect()
	var scroll: ScrollContainer = null
	var list: Control = null
	var inner := control
	var node := control.get_parent()
	while node != null and not node.is_ancestor_of(other):
		if node is ScrollContainer and _overflows(node as ScrollContainer):
			scroll = node as ScrollContainer
			list = inner
		if node is Control:
			inner = node as Control
		node = node.get_parent()
	if scroll == null:
		return rect
	var area := scroll.get_global_rect()
	var squeeze := (area.size / list.size.max(Vector2.ONE)).min(Vector2.ONE)
	var at := rect.position - list.global_position
	return Rect2(area.position + at * squeeze, rect.size * squeeze)


## Sets `from`'s focus neighbour on `side` to `to`.
static func link(from: Control, side: Side, to: Control) -> void:
	from.set_focus_neighbor(side, from.get_path_to(to))


## -1 for Left, +1 for Right (keys, d-pad, stick), else 0. A stick held over
## sends many motion events: only the first counts, so a row steps once per
## push. Key repeats (echo) count.
static func horizontal_step(event: InputEvent) -> int:
	var direction := 0
	if event.is_action_pressed(&"ui_left", true):
		direction = -1
	elif event.is_action_pressed(&"ui_right", true):
		direction = 1
	if direction != 0 and event is InputEventJoypadMotion \
			and not Input.is_action_just_pressed_by_event(&"ui_left" if direction < 0 else &"ui_right", event):
		return 0
	return direction


## -1 for a previous-page press (LB, or `previous`), +1 for next (RB, or
## `next`), else 0.
static func page_step(event: InputEvent, shoulders: bool = true, previous: StringName = &"", next: StringName = &"") -> int:
	if shoulders and event is InputEventJoypadButton and event.is_pressed():
		var button := (event as InputEventJoypadButton).button_index
		if button == JOY_BUTTON_LEFT_SHOULDER:
			return -1
		if button == JOY_BUTTON_RIGHT_SHOULDER:
			return 1
	if previous != &"" and InputMap.has_action(previous) and event.is_action_pressed(previous):
		return -1
	if next != &"" and InputMap.has_action(next) and event.is_action_pressed(next):
		return 1
	return 0


## Maps a joypad's `accept` button to ui_accept and `cancel` to ui_cancel when
## those actions have no joypad button yet (Godot 4.8 maps none). Safe to
## call more than once. Pass JOY_BUTTON_B / JOY_BUTTON_A for the Nintendo
## layout. Returns {action: event} for each event it added (to undo it).
static func ensure_pad_actions(accept: JoyButton = JOY_BUTTON_A, cancel: JoyButton = JOY_BUTTON_B) -> Dictionary:
	var added := {}
	for action: StringName in [&"ui_accept", &"ui_cancel"]:
		var event := _ensure_pad_action(action, accept if action == &"ui_accept" else cancel)
		if event != null:
			added[action] = event
	return added


static func _ensure_pad_action(action: StringName, button: JoyButton) -> InputEventJoypadButton:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadButton:
			return null
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	InputMap.action_add_event(action, event)
	return event


# --- Internals ------------------------------------------------------------------------

## Focuses `control`, drawn or not as `shows_focus` says.
func _give_focus(control: Control) -> void:
	control.grab_focus(shows_focus.is_valid() and not bool(shows_focus.call()))


## Draws the focus where it is. Always true, for handle_input().
func _show_focus() -> bool:
	var owner := get_viewport().gui_get_focus_owner()
	if owner != null:
		owner.grab_focus()
	return true


func _watch(control: Control) -> void:
	if not control.visibility_changed.is_connected(wire_later):
		control.visibility_changed.connect(wire_later)


func _on_tree_changed(node: Node) -> void:
	if node is Control and root != null and is_instance_valid(root) and root.is_ancestor_of(node):
		wire_later()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and restore_lost_focus and not _overlay_open and is_inside_tree():
		# The window is back: wait a frame for the engine's own refocusing.
		_next_frame(_restore_last)


func _restore_last() -> void:
	_restore_if_lost(_last_anywhere)


func _focus_now_or_last() -> Variant:
	var owner := get_viewport().gui_get_focus_owner()
	return owner if owner != null else _last_anywhere


## If nothing has the focus, gives it to `remembered`, else to the control
## focused last, else (with grab_focus) to the page's first.
func _restore_if_lost(remembered: Variant) -> void:
	if not is_inside_tree():
		return
	var owner := get_viewport().gui_get_focus_owner()
	if owner != null and owner.is_visible_in_tree():
		return
	if restore(remembered, _last_anywhere):
		if shows_focus.is_valid():
			_give_focus(get_viewport().gui_get_focus_owner())
		return
	if grab_focus and root != null and is_instance_valid(root) and root.is_visible_in_tree():
		focus_first()


func _on_focus_changed(control: Control) -> void:
	_last_anywhere = control
	if root != null and is_instance_valid(root) and root.is_ancestor_of(control):
		_last_focused = control


func _on_tab_changed(_index: int) -> void:
	wire_later()


## Puts the TabContainer's own bar among the page's controls (tab_bar_in_page),
## before the first control of the tab.
func _add_tab_bar() -> void:
	var container := tabs as TabContainer
	if not tab_bar_in_page or container == null or not container.tabs_visible:
		return
	var bar := container.get_tab_bar()
	if bar.focus_mode != Control.FOCUS_ALL or not bar.is_visible_in_tree():
		return
	var at := 0
	while at < controls.size() and not container.is_ancestor_of(controls[at]) \
			and controls[at].global_position.y <= bar.global_position.y:
		at += 1
	controls.insert(at, bar)


## Left / Right are the bar's own, to switch tabs: at its first and last tab they
## stay on it, and from the row right under it they don't lead onto it.
func _link_beside_tab_bar(bar: TabBar) -> void:
	var others := controls.duplicate()
	others.erase(bar)
	for side: Side in [SIDE_LEFT, SIDE_RIGHT]:
		link(bar, side, bar)
		var direction := Vector2.LEFT if side == SIDE_LEFT else Vector2.RIGHT
		for control in others:
			link(control, side, neighbor(control, others, direction, row_tolerance))


## Focuses the first control in the current tab; the page's if it has none.
func _focus_tab() -> void:
	var shown: Control = (tabs as TabContainer).get_current_tab_control() if tabs is TabContainer else null
	for control in controls:
		if shown != null and shown.is_ancestor_of(control):
			_give_focus(control)
			return
	focus_first()


func _tab_count() -> int:
	if tabs is TabContainer:
		return (tabs as TabContainer).get_tab_count()
	if tabs is TabBar:
		return (tabs as TabBar).tab_count
	return 0


func _switch_tab(direction: int) -> void:
	var count := _tab_count()
	var index := 0
	if tabs is TabContainer:
		var container := tabs as TabContainer
		index = posmod(container.current_tab + direction, count)
		container.current_tab = index
	else:
		var bar := tabs as TabBar
		index = posmod(bar.current_tab + direction, count)
		bar.current_tab = index
	_last_focused = null
	var keep := preferred
	preferred = null
	wire()
	preferred = keep
	_focus_tab()
	# Again once the tab just shown is laid out.
	wire_later()
	tab_switched.emit(index)


func _is_navigation(event: InputEvent) -> bool:
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept"]:
		if event.is_action_pressed(action):
			return true
	return false


func _leave_item_list(list: ItemList, event: InputEvent) -> bool:
	var selected := list.get_selected_items()
	var side: Side = SIDE_LEFT
	if event.is_action_pressed(&"ui_left", true):
		side = SIDE_LEFT
	elif event.is_action_pressed(&"ui_right", true):
		side = SIDE_RIGHT
	elif event.is_action_pressed(&"ui_up", true) and (selected.is_empty() or selected[0] == 0):
		side = SIDE_TOP
	elif event.is_action_pressed(&"ui_down", true) and (selected.is_empty() or selected[0] >= list.item_count - 1):
		side = SIDE_BOTTOM
	else:
		return false
	var target := list.get_node_or_null(list.get_focus_neighbor(side)) as Control
	if target == null or target == list:
		return false
	target.grab_focus()
	return true
