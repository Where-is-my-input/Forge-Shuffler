extends WimiTestCase
## Shared helpers for the wimi_ui suites (not a suite itself: its name starts
## with "_"): a 1280x720 root drawn 1:1 whatever the host project's window size
## and stretch, a page to put widgets on, and input sent the
## way a player sends it - through Input.parse_input_event, so it reaches the
## focused control, then Godot's own focus navigation, then _unhandled_input.

## Joypad events come from this device: any pad must work, not just pad 0.
const PAD_DEVICE := 3

var _old_root_size: Vector2i = Vector2i.ZERO
var _old_content_size: Vector2i = Vector2i.ZERO
var _old_content_factor: float = 1.0
var _old_input_events: Dictionary[StringName, Array] = {}
var _old_input_deadzones: Dictionary[StringName, float] = {}
var _old_theme: Theme = null


func before_each() -> void:
	# The suites measure the module's own widgets, so a game's project theme (touch-sized
	# buttons, bigger text) must not change what they see: the root carries the
	# engine's default theme, which wins over the project's.
	_old_theme = tree.root.theme
	tree.root.theme = ThemeDB.get_default_theme().duplicate()
	_old_root_size = tree.root.size
	_old_content_size = tree.root.content_scale_size
	_old_content_factor = tree.root.content_scale_factor
	tree.root.size = Vector2i(1280, 720)
	# A project whose base size isn't 1280x720 (a 1280x800 game, say) would otherwise
	# stretch the root: the room would not be 1280x720 and clicks would land elsewhere.
	tree.root.content_scale_size = Vector2i(1280, 720)
	tree.root.content_scale_factor = 1.0
	# A game's autoload may consume Start (or another test key) through its
	# own action before the module sees it. Keep only UI actions during a test,
	# with Godot's own keys on them: a host may bind more (A to ui_left, say).
	for action: StringName in InputMap.get_actions():
		_remember_action(action)
		if String(action).begins_with("ui_"):
			_bind_default_keys(action)
		else:
			InputMap.action_erase_events(action)
	# A host may bind its menu to pad 0 only. These tests send pad 3, with
	# their own bindings and deadzones, then restore the host's map exactly.
	_bind_test_pad(&"ui_accept", JOY_BUTTON_A)
	_bind_test_pad(&"ui_cancel", JOY_BUTTON_B)
	_bind_test_pad(&"ui_left", JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0)
	_bind_test_pad(&"ui_right", JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0)
	_bind_test_pad(&"ui_up", JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0)
	_bind_test_pad(&"ui_down", JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0)


func after_each() -> void:
	tree.root.theme = _old_theme
	tree.root.gui_release_focus()
	tree.root.size = _old_root_size
	tree.root.content_scale_size = _old_content_size
	tree.root.content_scale_factor = _old_content_factor
	for action: StringName in _old_input_events:
		InputMap.action_erase_events(action)
		for event: InputEvent in _old_input_events[action]:
			InputMap.action_add_event(action, event)
		InputMap.action_set_deadzone(action, _old_input_deadzones[action])
	_old_input_events.clear()
	_old_input_deadzones.clear()


func _remember_action(action: StringName) -> void:
	_old_input_events[action] = InputMap.action_get_events(action)
	_old_input_deadzones[action] = InputMap.action_get_deadzone(action)


## Swaps the host's keys on `action` for the engine's defaults (none for an
## action Godot doesn't have); its other events stay.
func _bind_default_keys(action: StringName) -> void:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			InputMap.action_erase_event(action, event)
	# The setting's revert value is what the engine starts with, before project.godot.
	var setting: Variant = ProjectSettings.property_get_revert("input/%s" % action)
	if not setting is Dictionary:
		return
	var default_events: Array = (setting as Dictionary).get("events", [])
	for event: InputEvent in default_events:
		if event is InputEventKey:
			InputMap.action_add_event(action, event)


func _bind_test_pad(action: StringName, button: JoyButton,
		axis: JoyAxis = JOY_AXIS_INVALID, axis_value: float = 0.0) -> void:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			InputMap.action_erase_event(action, event)
	InputMap.action_set_deadzone(action, 0.5)
	var pad_button := InputEventJoypadButton.new()
	pad_button.device = PAD_DEVICE
	pad_button.button_index = button
	InputMap.action_add_event(action, pad_button)
	if axis != JOY_AXIS_INVALID:
		var motion := InputEventJoypadMotion.new()
		motion.device = PAD_DEVICE
		motion.axis = axis
		motion.axis_value = axis_value
		InputMap.action_add_event(action, motion)


## A full-rect Control on the root, freed after the test.
func page() -> Control:
	var control := Control.new()
	control.name = "Page"
	control.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_node(control)
	return control


## Adds `control` to `parent` at `rect` and returns it.
func put(parent: Node, control: Control, rect: Rect2) -> Control:
	parent.add_child(control)
	# After it is in the tree, so its minimum size comes from the tree's theme: before,
	# a game's project theme would clamp the size up.
	control.position = rect.position
	control.size = rect.size
	return control


## Presses and releases `action`, a frame each.
func press(action: StringName) -> void:
	await _send_pair(_action_event(action, true), _action_event(action, false))


## Presses and releases joypad `button` on PAD_DEVICE.
func pad(button: JoyButton) -> void:
	var down := InputEventJoypadButton.new()
	down.device = PAD_DEVICE
	down.button_index = button
	down.pressed = true
	var up := down.duplicate() as InputEventJoypadButton
	up.pressed = false
	await _send_pair(down, up)


## Moves joypad axis `axis` to `value` (no release), then waits a frame.
func stick(axis: JoyAxis, value: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.device = PAD_DEVICE
	motion.axis = axis
	motion.axis_value = value
	send(motion)
	await frames(1)


## Types `keycode` (with `unicode` for a character) and lets it go.
func key(keycode: Key, unicode: int = 0) -> void:
	var down := InputEventKey.new()
	down.keycode = keycode
	down.physical_keycode = keycode
	down.unicode = unicode
	down.pressed = true
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	await _send_pair(down, up)


## A left click at `at` (viewport coordinates), pressed and released.
func click(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	send(move)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = at
	down.global_position = at
	down.pressed = true
	var up := down.duplicate() as InputEventMouseButton
	up.pressed = false
	await _send_pair(down, up)


## Sends `event` through Input at once.
func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## The control with the focus, or null.
func focused() -> Control:
	return tree.root.gui_get_focus_owner()


## The name of the focused control, or "<none>", for readable failures.
func focused_name() -> String:
	var owner := focused()
	return String(owner.name) if owner != null else "<none>"


func _send_pair(down: InputEvent, up: InputEvent) -> void:
	send(down)
	await frames(1)
	send(up)
	await frames(1)


func _action_event(action: StringName, pressed: bool) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	return event
