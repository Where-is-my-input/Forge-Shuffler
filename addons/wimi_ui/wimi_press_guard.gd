class_name WimiPressGuard
extends Node
## For a panel that comes up by itself while people are playing (an end screen,
## a reward, "connection lost"): its buttons take nothing for the first moment,
## dimmed, and never a press that began before. Without it the jump somebody was
## making is also "accept", and it picks the panel's first button for them.
##
## Put one under the panel. Each time the panel is shown, every button in it is
## disabled for `wait` seconds, and longer while accept or the mouse is still
## held; then they are as they were, and `released` is emitted.
##
##   var guard := WimiPressGuard.new()
##   guard.focus = focus   # the panel's WimiFocus, which then focuses the first button
##   results_panel.add_child(guard)
##
## Works with the game paused, and counts real seconds (a slow motion at the end
## of a match doesn't stretch it). Back isn't a button: a panel that closes on it
## asks is_holding() first.

## The buttons take presses from now on.
signal released

## Seconds the buttons wait after the panel is shown.
@export_range(0.0, 10.0, 0.05, "or_greater") var wait: float = 1.0
## The panel; the parent when empty.
@export var panel: Control = null
## The panel's focus wiring, if it has one: wired again when the buttons change,
## which has no signal. A panel that is a WimiMenuScreen needs nothing here.
@export var focus: WimiFocus = null
## Presses that must have ended too: these actions and the left mouse button.
@export var actions: Array[StringName] = [&"ui_accept"]

var _until: int = 0
var _holding: bool = false
var _shown: bool = false
## The buttons this node disabled.
var _held: Array[BaseButton] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if panel == null:
		panel = get_parent() as Control
	if panel == null:
		push_warning("WimiPressGuard: no panel to guard")
		return
	panel.visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _exit_tree() -> void:
	_let_go()


## Whether the buttons are waiting.
func is_holding() -> bool:
	return _holding


## Holds the buttons again from now, as if the panel had just been shown (its
## contents changed under the player, say).
func hold() -> void:
	if panel == null:
		return
	_until = Time.get_ticks_msec() + int(wait * 1000.0)
	_holding = true
	set_process(true)
	_disable_all()
	_rewire()


func _process(_delta: float) -> void:
	# Buttons added meanwhile wait too.
	_disable_all()
	if Time.get_ticks_msec() < _until or _still_pressed():
		return
	_let_go()
	_rewire()
	released.emit()


func _on_visibility_changed() -> void:
	var shown := panel.is_visible_in_tree()
	if shown == _shown:
		return
	_shown = shown
	if shown:
		hold()
	else:
		_let_go()


func _still_pressed() -> bool:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return true
	for action in actions:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			return true
	return false


func _disable_all() -> void:
	for node in panel.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if not button.disabled:
			button.disabled = true
			_held.append(button)


## The buttons as they were: only those this node disabled.
func _let_go() -> void:
	_holding = false
	set_process(false)
	for button: Variant in _held:
		if is_instance_valid(button):
			(button as BaseButton).disabled = false
	_held.clear()


func _rewire() -> void:
	if focus != null:
		focus.wire_later()
	if panel is WimiMenuScreen:
		(panel as WimiMenuScreen).queue_chain()
