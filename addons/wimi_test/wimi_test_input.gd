class_name WimiTestInput
extends RefCounted
## A made-up player's hands: keys, a pad, a mouse and fingers, sent as real devices send
## them (Input.parse_input_event, flushed at once), so they reach _input, the control with
## the focus and _unhandled_input, and set the action states. All static:
##
##   await WimiTestInput.tap_key(KEY_ENTER)
##   await WimiTestInput.tap_pad(JOY_BUTTON_DPAD_DOWN)
##   await WimiTestInput.click_on(menu.find_child("Start"))
##   WimiTestInput.stick(Vector2(1, 0))                # held until told otherwise
##   check(await wait_until(func() -> bool: return player.position.x > 100.0), "it walks")
##
## What a test leaves held down is let go of after it: the runner calls release_all().
## Coordinates are those of the root window: nothing here looks into a SubViewport.

## The pad's number when none is given. The PC needs no such pad.
const PAD := 0
## How long a tap is held, in screen frames; a physics frame always passes too, since some
## games read their input there.
const HELD_FRAMES := 2

## What is down now, as [what, which, device] -> true.
static var _down: Dictionary = {}


static func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## `unicode`: the letter it types, where text is being written (type_text() does it).
static func key(code: Key, pressed: bool, unicode: int = 0) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.unicode = unicode if pressed else 0
	_note([&"key", code, 0], pressed)
	send(event)


static func pad_button(button: JoyButton, pressed: bool, device: int = PAD) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = pressed
	event.pressure = 1.0 if pressed else 0.0
	_note([&"button", button, device], pressed)
	send(event)


## A stick's one axis, or a trigger, to `value`; it stays there until sent back to 0.
static func pad_axis(axis: JoyAxis, value: float, device: int = PAD) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	_note([&"axis", axis, device], value != 0.0)
	send(event)


## The left stick, or the right one: an event for each axis, as a pad sends them. Down is +y.
static func stick(to: Vector2, right: bool = false, device: int = PAD) -> void:
	pad_axis(JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X, to.x, device)
	pad_axis(JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y, to.y, device)


static func mouse_button(pressed: bool, at: Vector2 = Vector2.ZERO, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.button_mask = _mask(button) if pressed else 0
	event.pressed = pressed
	event.position = at
	event.global_position = at
	_note([&"mouse", button, 0], pressed)
	send(event)


## The mouse moving `by` pixels of the screen, to `at` in the window. Read `screen_relative`
## in a game for the same distance in any window (see the README on `relative`).
static func mouse_move(by: Vector2, at: Vector2 = Vector2.ZERO) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = by
	event.screen_relative = by
	event.position = at
	event.global_position = at
	send(event)


## A finger put down at a place of the window, or lifted. Godot makes a mouse click of it, as
## on a phone, while Input.emulate_mouse_from_touch is on.
static func touch(pressed: bool, at: Vector2 = Vector2.ZERO, finger: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.pressed = pressed
	event.position = at
	_note([&"finger", finger, 0], pressed)
	send(event)


## A finger that is down, dragged `by` pixels to `at`.
static func drag(by: Vector2, at: Vector2, finger: int = 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.relative = by
	event.screen_relative = by
	event.position = at
	send(event)


## Down and up again, `held` screen frames apart, and time for it to have been seen.
static func tap_key(code: Key, held: int = HELD_FRAMES) -> void:
	key(code, true)
	await _wait(held)
	key(code, false)
	await _wait(1)


static func tap_pad(button: JoyButton, held: int = HELD_FRAMES, device: int = PAD) -> void:
	pad_button(button, true, device)
	await _wait(held)
	pad_button(button, false, device)
	await _wait(1)


## The stick pushed and let back.
static func flick(to: Vector2, held: int = HELD_FRAMES, right: bool = false, device: int = PAD) -> void:
	stick(to, right, device)
	await _wait(held)
	stick(Vector2.ZERO, right, device)
	await _wait(1)


## Typed into whatever has the focus, a letter at a time.
static func type_text(text: String) -> void:
	for i in text.length():
		var code := OS.find_keycode_from_string(text[i].to_upper())
		key(code, true, text.unicode_at(i))
		key(code, false)
	await _wait(1)


## The left mouse button pressed and let go of over `item`: over the middle of a Control,
## or where a Node2D is; `at` is another place, in the item's own coordinates.
static func click_on(item: CanvasItem, at: Vector2 = Vector2.INF) -> void:
	var there := place_of(item, at)
	mouse_move(Vector2.ZERO, there)
	mouse_button(true, there)
	await _wait(1)
	mouse_button(false, there)
	await _wait(1)


## The same with a finger.
static func touch_on(item: CanvasItem, at: Vector2 = Vector2.INF, finger: int = 0) -> void:
	var there := place_of(item, at)
	touch(true, there, finger)
	await _wait(1)
	touch(false, there, finger)
	await _wait(1)


## Where a point of `item` is in the window; its middle, or its origin without a size.
static func place_of(item: CanvasItem, at: Vector2 = Vector2.INF) -> Vector2:
	var point := at
	if not at.is_finite():
		point = (item as Control).size / 2.0 if item is Control else Vector2.ZERO
	return item.get_tree().root.get_final_transform() * item.get_global_transform_with_canvas() * point


## Whether anything sent from here is still down.
static func is_anything_held() -> bool:
	return not _down.is_empty()


## Lets go of every key, button, stick, trigger and finger that is still down.
static func release_all() -> void:
	for held: Array in _down.keys():
		var which: int = held[1]
		match held[0]:
			&"key":
				key(which as Key, false)
			&"button":
				pad_button(which as JoyButton, false, held[2])
			&"axis":
				pad_axis(which as JoyAxis, 0.0, held[2])
			&"mouse":
				mouse_button(false, Vector2.ZERO, which as MouseButton)
			&"finger":
				touch(false, Vector2.ZERO, which)
	_down.clear()


static func _note(what: Array, pressed: bool) -> void:
	if pressed:
		_down[what] = true
	else:
		_down.erase(what)


static func _mask(button: MouseButton) -> int:
	return 1 << (int(button) - 1)


static func _wait(frames: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.physics_frame
	for i in frames:
		await tree.process_frame
