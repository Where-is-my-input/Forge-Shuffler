class_name WimiMenuFooter
extends VBoxContainer
## The strip pinned under a menu's screens, top to bottom:
##   Status - what went wrong or is going on (at most 2 lines);
##   Help   - what the focused or hovered row does: its help (see
##            WimiMenuNav.adopt_tooltips()), at most 2 lines;
##   Hints  - the buttons for the device last used: "A select · B back ·
##            Start: launch", or "Enter select · Esc back" on the keyboard.
## Each is the child Label of that name when the scene has one, else made
## here. Their heights are fixed, so nothing moves when a text comes or goes;
## under a screen with `compact_footer` (a long text) Status and Help take room
## only while they say something, and the screen has the rest.
##
##   $Footer.follow($Screens, self)      # hints per screen, status cleared
##   $Footer.set_status("Could not reach that address.")
##
## The status clears whenever the followed stack changes screen: a message
## belongs to the screen whose action raised it. One set with `hold`
## survives the changes made in the same frame (the screens a menu pushes as
## it opens) and clears with the next one.

## The hint jobs shown when the screen names none (see set_hint_jobs()).
const DEFAULT_JOBS := ["select", "back", "launch"]
## Lines each label keeps room for.
const STATUS_LINES := 2
const HELP_LINES := 2

## The labels (see the class doc).
var status_label: Label = null
var help_label: Label = null
var hints_label: Label = null
## The device kind the hints are for: the keyboard's to start.
var kind: WimiMenuKeys.Kind = WimiMenuKeys.Kind.KEYBOARD

var _stack: WimiMenuStack = null
## Focus and hover under this feed the help; the footer's parent by default.
var _scope: Node = null
var _jobs: PackedStringArray = PackedStringArray(DEFAULT_JOBS)
var _hold_frame: int = -1
var _hovered: Control = null
var _compact: bool = false


func _ready() -> void:
	status_label = _line("Status", &"WarningLabel", STATUS_LINES)
	help_label = _line("Help", &"HelpLabel", HELP_LINES)
	hints_label = _line("Hints", &"HelpLabel", 1)
	# Built translated (see hint_text()), and built again as the language
	# changes.
	hints_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if _scope == null:
		_scope = get_parent()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_refresh_hints()
	_keep_room()


## Ties the footer to `stack`: its top screen's hint_jobs set the hints, and
## the status clears when the screen changes. Focus and hover under `scope`
## (the stack's parent when null) feed the help line. A null `stack` only sets
## the scope.
func follow(stack: WimiMenuStack, scope: Node = null) -> void:
	if _stack != null and _stack.changed.is_connected(_on_screen_changed):
		_stack.changed.disconnect(_on_screen_changed)
	_stack = stack
	if stack == null:
		_scope = scope if scope != null else get_parent()
		return
	_scope = scope if scope != null else stack.get_parent()
	stack.changed.connect(_on_screen_changed)
	if stack.top() != null:
		_set_compact(stack.top().compact_footer)
		set_hint_jobs(stack.top().hint_jobs)


## Shows `text` as the status. With `hold` it survives this frame's screen
## changes.
func set_status(text: String, hold: bool = false) -> void:
	_put(status_label, text)
	_hold_frame = Engine.get_process_frames() if hold else -1


func clear_status() -> void:
	_put(status_label, "")
	_hold_frame = -1


## Keeps room for `lines` lines of help rather than HELP_LINES.
func set_help_lines(lines: int) -> void:
	help_label.max_lines_visible = maxi(lines, 1)
	_keep_room()


## The hint jobs (see WimiMenuKeys.hint_text()); empty means DEFAULT_JOBS.
func set_hint_jobs(jobs: PackedStringArray) -> void:
	_jobs = PackedStringArray(DEFAULT_JOBS) if jobs.is_empty() else jobs
	_refresh_hints()


## The focused control's help said afresh (its text changed while focused),
## unless the mouse is over another whose help is up.
func refresh_help() -> void:
	if _hovered == null and is_inside_tree():
		_show_help_of(get_viewport().gui_get_focus_owner())


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var now := WimiMenuKeys.device_kind(event)
	if now != WimiMenuKeys.Kind.NONE and now != kind:
		kind = now
		_refresh_hints()
	if event is InputEventMouseMotion:
		_on_hover()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_keep_room.call_deferred()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_hints()
		_reshow_help.call_deferred()


func _refresh_hints() -> void:
	if hints_label != null:
		hints_label.text = WimiMenuKeys.hint_text(kind, _jobs)


func _on_screen_changed(screen: WimiMenuScreen) -> void:
	if _hold_frame != Engine.get_process_frames():
		clear_status()
	_set_compact(screen.compact_footer)
	set_hint_jobs(screen.hint_jobs)
	_show_help_of(get_viewport().gui_get_focus_owner())


func _on_focus_changed(control: Control) -> void:
	if _hovered == null:
		_show_help_of(control)


## The mouse over a row shows its help without moving the focus; off every
## row, the focused one's comes back.
func _on_hover() -> void:
	var viewport := get_viewport()
	var over := viewport.gui_get_hovered_control()
	var text := _help_in_scope(over)
	if not text.is_empty():
		_hovered = over
		_put(help_label, text)
	elif _hovered != null:
		_hovered = null
		_show_help_of(viewport.gui_get_focus_owner())


func _show_help_of(control: Control) -> void:
	if help_label != null:
		_put(help_label, _help_in_scope(control))


func _help_in_scope(control: Control) -> String:
	if control == null or _scope == null or not (_scope == control or _scope.is_ancestor_of(control)):
		return ""
	return WimiMenuNav.help_of(control, _scope.get_parent())


func _reshow_help() -> void:
	if is_inside_tree():
		_show_help_of(_hovered if is_instance_valid(_hovered) else get_viewport().gui_get_focus_owner())


## The child Label `label_name`, made when the scene has none, set up to keep
## room for `lines` lines whatever it holds.
func _line(label_name: String, type: StringName, lines: int) -> Label:
	var label := get_node_or_null(label_name) as Label
	if label == null:
		label = Label.new()
		label.name = label_name
		add_child(label)
	if label.theme_type_variation == &"":
		label.theme_type_variation = type
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = lines
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _put(label: Label, text: String) -> void:
	label.text = text
	if _compact:
		label.visible = not text.is_empty()


func _set_compact(on: bool) -> void:
	if on == _compact:
		return
	_compact = on
	for label: Label in [status_label, help_label]:
		if label != null:
			label.visible = not on or not label.text.is_empty()
	_keep_room()


## Each line keeps room for all its lines at its font's real height.
func _keep_room() -> void:
	for label: Label in [status_label, help_label, hints_label]:
		if label == null or not label.is_inside_tree():
			continue
		var lines := maxi(label.max_lines_visible, 1)
		if _compact:
			lines = 1
		var height := label.get_theme_font(&"font").get_height(label.get_theme_font_size(&"font_size"))
		label.custom_minimum_size.y = ceilf(height * lines + label.get_theme_constant(&"line_spacing") * (lines - 1))
