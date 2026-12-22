class_name WimiRefusedPress
extends Node
## Tells when a greyed-out button is pressed, which a disabled Button keeps to
## itself: "you can't pay for that", "not your turn". Put one under any button:
##
##   var press := WimiRefusedPress.new()
##   buy.add_child(press)
##   press.refused.connect(func() -> void: WimiShake.play(coins, coins_label))
##
## By mouse, by key or by pad, as long as the button can have the focus: a
## WimiFocus or a menu that skips disabled buttons leaves only the mouse.

## Pressed while disabled: once per press. The press that itself disables the
## button (the last coin spent) isn't one.
signal refused
## Let go of, disabled or not. Unlike `button_up`, which also comes the moment a
## button is disabled under the press; for one that repeats while held.
signal let_go

## The keys and pad buttons that press it, beside the left mouse button.
@export var action: StringName = &"ui_accept"
## The button; the parent when empty.
@export var button: BaseButton = null


func _ready() -> void:
	if button == null:
		button = get_parent() as BaseButton
	if button == null:
		push_error("WimiRefusedPress goes under a button, or gets one in `button`")
		return
	button.gui_input.connect(_on_input)
	button.button_up.connect(_on_up)


func _on_up() -> void:
	if not button.disabled:
		let_go.emit()


## Comes before the button handles the event itself.
func _on_input(event: InputEvent) -> void:
	if not button.disabled:
		return
	var click := event as InputEventMouseButton
	var left := click != null and click.button_index == MOUSE_BUTTON_LEFT
	if (left and click.pressed) or event.is_action_pressed(action):
		refused.emit()
	elif left or event.is_action_released(action):
		let_go.emit()
