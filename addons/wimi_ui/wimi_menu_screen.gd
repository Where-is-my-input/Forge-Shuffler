class_name WimiMenuScreen
extends VBoxContainer
## One screen of a menu: a column of rows, one goal, pushed onto a
## WimiMenuStack. Put it straight under the stack, or in a ScrollContainer
## under it (with follow_focus on, so a long screen scrolls to the focused
## row).
##
##   options.entered.connect(func(args: Dictionary) -> void: _refresh())
##   options.preferred = $Options/Volume
##   $Screens.push(options, {"title": "Audio", "path_id": "options:audio"})
##   # Back pops it; the focus goes back to the row that opened it.
##
## Rows are the visible, enabled controls under it that take keyboard focus,
## in tree order. chain_focus() links them top to bottom into one column:
## Up / Down and Tab walk it and stop at its ends - never wrapping, so a stray
## Up never lands on Quit - and Left / Right lead nowhere, because on a row
## they change its value. It runs again by itself when a control under the
## screen is shown or hidden, added or removed; call queue_chain() after
## enabling or disabling a row, which has no signal.
##
## Two exceptions: a control with the meta WimiMenuNav.SKIP_META is no row,
## and a Container with the meta WimiMenuNav.ROW_META makes its focusable
## children one row, walked with Left / Right (two buttons side by side),
## which Up / Down enter at its first control.

## Pushed onto the stack; `args` as push() was given them (also in `args`).
signal entered(args: Dictionary)
## Popped off the stack (not when covered by a screen pushed over it).
signal left
## Back was pressed and the stack did not pop this screen: it is the root,
## the stack is locked, or can_back said no. The screen decides what to do.
signal back_requested
## chain_focus() has just linked the rows: a screen set among other controls
## links the ends of its column on to them here.
signal chained

## What WimiMenuStack.path() lists for this screen ("home", "options"...).
## args["path_id"], when push() was given one, wins.
@export var screen_id: String = ""
## The screen's title, for a header and crumbs. args["title"] wins.
@export var title: String = ""
## The screen's main (launch) button: focused when the screen is pushed
## (unless focus_first), and where a pad's Start jumps. It may be outside the
## screen (see usable_primary()).
@export var primary: NodePath = NodePath()
## Focus the first row when pushed even when there is a primary button.
@export var focus_first: bool = false
## Remember the focused row when popped and focus it again next time.
@export var remember_focus: bool = false
## The footer's hints on this screen (see WimiMenuFooter.set_hint_jobs());
## empty for the footer's default.
@export var hint_jobs: PackedStringArray = PackedStringArray()
## The footer takes no more room than what it has to say (see WimiMenuFooter):
## for a screen that is a long text (WimiTextScroll), which gets the rest.
@export var compact_footer: bool = false

## Focused when the screen is pushed, ahead of everything else, while it is
## one of the rows.
var preferred: Control = null
## Asked when Back is pressed with this screen on top: false keeps it there
## and emits back_requested instead. Unset means Back pops.
var can_back: Callable = Callable()
## The args of the last push().
var args: Dictionary = {}

var _chain_queued: bool = false


func _ready() -> void:
	_watch(self)


## The rows, top to bottom (a ROW_META group by its first control).
func rows() -> Array[Control]:
	var out: Array[Control] = []
	for group in row_groups():
		out.append(group[0])
	return out


## The rows as groups: one control each, or a ROW_META container's focusable
## controls left to right.
func row_groups() -> Array[Array]:
	var out: Array[Array] = []
	_collect(self, out, false)
	return out


## Whether `control` is one of this screen's rows (or in a ROW_META group).
func has_row(control: Control) -> bool:
	if control == null:
		return false
	for group in row_groups():
		if group.has(control):
			return true
	return false


## Links the rows into one column: top / bottom and next / previous to the
## neighbours (themselves at the ends), left / right to themselves - or, in a
## ROW_META group, to each other.
func chain_focus() -> void:
	_chain_queued = false
	var groups := row_groups()
	var flat: Array[Control] = []
	for group in groups:
		for control: Control in group:
			flat.append(control)
	for i in groups.size():
		var group: Array = groups[i]
		var above: Control = (groups[i - 1] as Array)[0] if i > 0 else null
		var below: Control = (groups[i + 1] as Array)[0] if i < groups.size() - 1 else null
		for j in group.size():
			var control: Control = group[j]
			var k := flat.find(control)
			var before: Control = group[j - 1] if j > 0 else null
			var after: Control = group[j + 1] if j < group.size() - 1 else null
			_link(control, SIDE_TOP, above)
			_link(control, SIDE_BOTTOM, below)
			_link(control, SIDE_LEFT, before)
			_link(control, SIDE_RIGHT, after)
			control.focus_previous = control.get_path_to(flat[k - 1] if k > 0 else control)
			control.focus_next = control.get_path_to(flat[k + 1] if k < flat.size() - 1 else control)
	chained.emit()


## The control to focus when pushed: `preferred` when it is a row; else the
## primary button, unless focus_first; else the first row that is not a text
## field (focusing one only invites typing); else the first row; else null.
func default_focus() -> Control:
	if is_instance_valid(preferred) and has_row(preferred):
		return preferred
	var launch := usable_primary()
	if launch != null and not focus_first:
		return launch
	var list := rows()
	for row in list:
		if not row is LineEdit:
			return row
	return list[0] if not list.is_empty() else null


## The primary button, or null.
func primary_control() -> Control:
	if primary.is_empty():
		return null
	return get_node_or_null(primary) as Control


## The primary button when it can be focused now, else null: one of the rows,
## or - a primary outside the screen - one shown, enabled and taking focus.
func usable_primary() -> Control:
	var launch := primary_control()
	if launch == null:
		return null
	if is_ancestor_of(launch):
		return launch if has_row(launch) else null
	return launch if launch.is_visible_in_tree() and _is_row(launch) else null


## The title to show: args["title"] when given, else `title`.
func display_title() -> String:
	return String(args.get("title", title))


## What WimiMenuStack.path() lists: args["path_id"] when given, else
## screen_id.
func path_id() -> String:
	return String(args.get("path_id", screen_id))


## Whether Back may pop this screen (see can_back).
func allows_back() -> bool:
	return not can_back.is_valid() or bool(can_back.call())


## chain_focus() once at the end of the frame, however often asked.
func queue_chain() -> void:
	if _chain_queued or not is_inside_tree():
		return
	_chain_queued = true
	chain_focus.call_deferred()


func _collect(node: Node, out: Array[Array], in_group: bool) -> void:
	for child in node.get_children():
		var control := child as Control
		if control == null or not control.visible or control.is_queued_for_deletion():
			continue
		if not in_group and control.has_meta(WimiMenuNav.ROW_META):
			var group: Array[Array] = []
			_collect(control, group, true)
			var members: Array = []
			for one in group:
				members.append_array(one)
			if not members.is_empty():
				out.append(members)
			continue
		# A SpinBox is a row when it takes the focus itself (WimiNumberRow);
		# else its text field, an internal child get_children() never lists.
		if control is SpinBox:
			if _is_row(control):
				out.append([control])
			else:
				var edit := (control as SpinBox).get_line_edit()
				if edit != null and edit.visible and _is_row(edit):
					out.append([edit])
			continue
		if _is_row(control):
			out.append([control])
		_collect(control, out, in_group)


static func _is_row(control: Control) -> bool:
	if control.focus_mode != Control.FOCUS_ALL or control.has_meta(WimiMenuNav.SKIP_META):
		return false
	if control is ScrollContainer or control is ScrollBar:
		return false
	if control is BaseButton and (control as BaseButton).disabled:
		return false
	if control is LineEdit and not (control as LineEdit).editable:
		return false
	if control is SpinBox and not (control as SpinBox).editable:
		return false
	return true


func _link(control: Control, side: Side, target: Control) -> void:
	control.set_focus_neighbor(side, control.get_path_to(target if target != null else control))


## Chains again when anything under the screen comes, goes, shows or hides.
func _watch(node: Node) -> void:
	var control := node as Control
	if control != null and not control.visibility_changed.is_connected(queue_chain):
		control.visibility_changed.connect(queue_chain)
	if not node.child_entered_tree.is_connected(_on_descendant_added):
		node.child_entered_tree.connect(_on_descendant_added)
		node.child_exiting_tree.connect(_on_descendant_removed)
	for child in node.get_children():
		_watch(child)


func _on_descendant_added(node: Node) -> void:
	_watch(node)
	queue_chain()


func _on_descendant_removed(node: Node) -> void:
	if node != self and node.child_entered_tree.is_connected(_on_descendant_added):
		node.child_entered_tree.disconnect(_on_descendant_added)
		node.child_exiting_tree.disconnect(_on_descendant_removed)
	queue_chain()
