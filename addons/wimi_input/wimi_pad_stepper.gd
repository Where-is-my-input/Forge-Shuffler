class_name WimiPadStepper
extends RefCounted
## A pad inside a panel: the D-pad and the left stick as steps (up, down,
## left, right) that repeat while held, the triggers as edges, and the sticks'
## values. A panel that reads the pad itself keeps one: feed it every pad
## event, tick it every frame, and move its own focus by the steps it gives.
##
##   var stepper := WimiPadStepper.new()
##   func _input(event: InputEvent) -> void:
##       var pull := stepper.trigger_pulled(event)   # -1 left, 1 right, 0 none (before feed)
##       var step := stepper.feed(event)             # a new direction, or ZERO
##       if step != Vector2i.ZERO: move_focus(step)
##   func _process(delta: float) -> void:
##       var again := stepper.tick(delta)            # a held direction, repeated
##       if again != Vector2i.ZERO: move_focus(again)
##
## A step: the D-pad pressed, or the left stick leaned past `stick_threshold`
## on its stronger axis. Held, it steps again after `repeat_delay` seconds,
## then every `repeat_interval`. The keyboard's arrows are not read: only the
## pad's events count here.
##
## While the window has no focus nothing held counts and all of it is let go
## of (awake()): the engine drops a pad's events meanwhile (Input.
## set_ignore_joypad_on_unfocused_application), so the release of a button
## held when the player switched windows never comes. Give the stepper the
## game's WimiInputDevice to follow its focus_override too (tests).
##
## WimiFocus and WimiMenuStack move Godot's own focus inside a menu stack; this
## is for a panel that reads the pad's buttons itself, each meaning that
## panel's thing.

## The D-pad's buttons, as steps.
const DPAD := {
	JOY_BUTTON_DPAD_UP: Vector2i(0, -1), JOY_BUTTON_DPAD_DOWN: Vector2i(0, 1),
	JOY_BUTTON_DPAD_LEFT: Vector2i(-1, 0), JOY_BUTTON_DPAD_RIGHT: Vector2i(1, 0),
}

## Seconds a held direction waits before it repeats...
var repeat_delay := 0.35
## ...then between repeats.
var repeat_interval := 0.09
## How far the left stick leans (0..1) to step as the D-pad does.
var stick_threshold := 0.5
## How far a trigger is pulled (0..1) to count as pressed.
var trigger_threshold := 0.5
## Whether the left stick steps too (a panel that reads it as a speed turns
## this off and uses left_stick()).
var stick_steps := true
## Whose window focus counts; null asks the main window.
var device: WimiInputDevice

## The D-pad's buttons held (button -> its step).
var _buttons := {}
## The sticks as last leaned: the left one (x, y) and the right one.
var _left := Vector2.ZERO
var _right := Vector2.ZERO
## The triggers as last pulled (0..1), left and right.
var _triggers := Vector2.ZERO
## The direction held now, and the time to its next repeat.
var _held := Vector2i.ZERO
var _wait := 0.0


func _init(p_device: WimiInputDevice = null) -> void:
	device = p_device


## Whether `event` is a pad's direction: the D-pad or the left stick (a panel
## that reads the pad keeps them from Godot's own focus moves).
static func is_direction(event: InputEvent) -> bool:
	var b := event as InputEventJoypadButton
	if b != null:
		return DPAD.has(b.button_index)
	var m := event as InputEventJoypadMotion
	return m != null and (m.axis == JOY_AXIS_LEFT_X or m.axis == JOY_AXIS_LEFT_Y)


## Whether `event` is a pad's button pressed, `button`.
static func pressed(event: InputEvent, button: JoyButton) -> bool:
	var b := event as InputEventJoypadButton
	return b != null and b.pressed and b.button_index == button


## The step `event` asks for now (ZERO for none), noting what it holds: the
## D-pad's buttons, the sticks and the triggers.
func feed(event: InputEvent) -> Vector2i:
	var b := event as InputEventJoypadButton
	var m := event as InputEventJoypadMotion
	if b != null and DPAD.has(b.button_index):
		if b.pressed:
			_buttons[b.button_index] = DPAD[b.button_index]
		else:
			_buttons.erase(b.button_index)
	elif m != null:
		match m.axis:
			JOY_AXIS_LEFT_X:
				_left.x = m.axis_value
			JOY_AXIS_LEFT_Y:
				_left.y = m.axis_value
			JOY_AXIS_RIGHT_X:
				_right.x = m.axis_value
			JOY_AXIS_RIGHT_Y:
				_right.y = m.axis_value
			JOY_AXIS_TRIGGER_LEFT:
				_triggers.x = m.axis_value
			JOY_AXIS_TRIGGER_RIGHT:
				_triggers.y = m.axis_value
			_:
				return Vector2i.ZERO
	else:
		return Vector2i.ZERO
	var now := _direction()
	if now == _held:
		return Vector2i.ZERO
	_held = now
	_wait = repeat_delay
	return now


## The trigger `event` pulls past `trigger_threshold` just now: -1 the left
## one, 1 the right one, 0 none. Call it before feed(), which notes the new
## value.
func trigger_pulled(event: InputEvent) -> int:
	var m := event as InputEventJoypadMotion
	if m == null:
		return 0
	if m.axis == JOY_AXIS_TRIGGER_LEFT and _triggers.x < trigger_threshold and m.axis_value >= trigger_threshold:
		return -1
	if m.axis == JOY_AXIS_TRIGGER_RIGHT and _triggers.y < trigger_threshold and m.axis_value >= trigger_threshold:
		return 1
	return 0


## Whether the window has the focus. Without it nothing held counts, and all
## of it is let go of.
func awake() -> bool:
	var focused := device.window_focused() if device != null else WimiInputDevice.window_has_focus()
	if focused:
		return true
	reset()
	return false


## The step a held direction repeats now (ZERO for none), `delta` seconds on;
## none while the window has no focus (awake()).
func tick(delta: float) -> Vector2i:
	if not awake() or _held == Vector2i.ZERO:
		return Vector2i.ZERO
	_wait -= delta
	if _wait > 0.0:
		return Vector2i.ZERO
	_wait += repeat_interval
	return _held


## The direction held now (ZERO for none).
func held() -> Vector2i:
	return _held


## The left stick as last leaned (a cursor moves at its speed); at rest while
## the window has no focus (awake()).
func left_stick() -> Vector2:
	return _left if awake() else Vector2.ZERO


## The right stick as last leaned (a map pans with it); at rest while the
## window has no focus (awake()).
func right_stick() -> Vector2:
	return _right if awake() else Vector2.ZERO


## The triggers as last pulled (0..1), left in x and right in y; at rest while
## the window has no focus (awake()).
func triggers() -> Vector2:
	return _triggers if awake() else Vector2.ZERO


## Nothing held (a panel opened or closed: a press from before isn't a step).
func reset() -> void:
	_buttons.clear()
	_left = Vector2.ZERO
	_right = Vector2.ZERO
	_triggers = Vector2.ZERO
	_held = Vector2i.ZERO
	_wait = 0.0


## The direction held: the D-pad's last button, else the stick leaned past
## `stick_threshold` on its stronger axis.
func _direction() -> Vector2i:
	if not _buttons.is_empty():
		var last: Vector2i = _buttons.values().back()
		return last
	if not stick_steps:
		return Vector2i.ZERO
	if maxf(absf(_left.x), absf(_left.y)) < stick_threshold:
		return Vector2i.ZERO
	if absf(_left.x) >= absf(_left.y):
		return Vector2i(int(signf(_left.x)), 0)
	return Vector2i(0, int(signf(_left.y)))
