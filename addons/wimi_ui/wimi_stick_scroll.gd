class_name WimiStickScroll
extends Node
## A pad's right stick scrolls a list up and down wherever the focus is in its
## window - for a list nothing in it takes the focus to scroll to (a roster, a
## results table, credits). The focus stays where it is; the left stick and
## the d-pad still move it. Not while text is typed, nor while the focus is
## outside `scope`, nor under a WimiMenuConfirm (or a question of the game's
## own, see `is_question`); not a device `reads_device` leaves out (a racing
## wheel or pedals, whose axes rest anywhere).
##
##   var stick := WimiStickScroll.new()
##   stick.scroll = $Roster/Scroll
##   stick.scope = self
##   stick.reads_device = func(device: int) -> bool: return device != wheel_device
##   add_child(stick)

## The list it scrolls.
@export var scroll: ScrollContainer = null
## The window it scrolls for: the focus under it (or nowhere). Null: anywhere.
@export var scope: Node = null
## Pixels a second with the stick pushed all the way.
@export var speed: float = 600.0
## The share of the stick's travel that does nothing.
@export_range(0.0, 0.9, 0.05) var deadzone: float = 0.25
## The axis read.
@export var axis: JoyAxis = JOY_AXIS_RIGHT_Y
## Which devices' sticks it reads: called with a joypad's device id, false
## leaves that device out (a wheel's or pedals' axes, which rest anywhere and
## would scroll the list on their own). Empty: every device.
var reads_device: Callable = Callable()
## Called with each node from the focus up to `scope`: true for a question
## asked over the list (a confirm of a game's own menus), under which the
## stick leaves the list alone, as under a WimiMenuConfirm. Empty: only those.
var is_question: Callable = Callable()

## The stick's push now, -1 (up) to 1 (down) past its dead zone.
var push: float = 0.0
var _fraction: float = 0.0


## Whether the list runs past its room: something for the stick to scroll
## (for a footer's "Right stick: scroll" hint).
func overflows() -> bool:
	if scroll == null or not scroll.is_visible_in_tree():
		return false
	var content := scroll.get_child(0) as Control if scroll.get_child_count() > 0 else null
	return content != null and content.get_combined_minimum_size().y > scroll.size.y + 0.5


func _input(event: InputEvent) -> void:
	var motion := event as InputEventJoypadMotion
	if motion == null or motion.axis != axis:
		return
	if reads_device.is_valid() and not bool(reads_device.call(motion.device)):
		return
	var value := motion.axis_value
	push = signf(value) * maxf(absf(value) - deadzone, 0.0) / (1.0 - deadzone)


func _process(delta: float) -> void:
	if is_zero_approx(push) or scroll == null or not scroll.is_visible_in_tree() or not _focus_here():
		_fraction = 0.0
		return
	_fraction += push * speed * delta
	var step := int(_fraction)
	_fraction -= step
	scroll.scroll_vertical += step


## Whether the focus is where the stick scrolls for: nowhere, or under the
## scope and not in a question over it, nor typing.
func _focus_here() -> bool:
	var viewport := get_viewport()
	if WimiMenuKeys.is_typing(viewport):
		return false
	var owner := viewport.gui_get_focus_owner()
	if owner == null or scope == null:
		return true
	if not scope.is_ancestor_of(owner):
		return false
	var node: Node = owner
	while node != null and node != scope:
		if node is WimiMenuConfirm or (is_question.is_valid() and bool(is_question.call(node))):
			return false
		node = node.get_parent()
	return true
