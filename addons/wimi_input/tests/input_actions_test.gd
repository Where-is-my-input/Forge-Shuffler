extends WimiTestCase
## WimiInputActions: data-driven registration that never overrides the
## project's own actions, and snapshot/restore. Uses its own action names
## and erases them after each test.

const NAMES: Array[String] = ["wimi_t_walk", "wimi_t_jump", "wimi_t_use", "wimi_t_existing", "wimi_t_new"]

var _before: Dictionary


func before_each() -> void:
	_before = WimiInputActions.snapshot(NAMES)
	WimiInputActions.erase(NAMES)


func after_each() -> void:
	WimiInputActions.restore(_before)


func _pressed_key(physical: Key) -> InputEventKey:
	var event := WimiInputEvents.key(physical)
	event.pressed = true
	return event


func test_registers_every_form_of_event() -> void:
	var added := WimiInputActions.register({
		"wimi_t_walk": [KEY_W, KEY_UP, WimiInputEvents.pad_axis(JOY_AXIS_LEFT_Y, -1.0)],
		"wimi_t_jump": [KEY_SPACE, {"type": "joy_button", "button": JOY_BUTTON_A}],
		"wimi_t_use": {"events": [WimiInputEvents.mouse_button(MOUSE_BUTTON_LEFT)], "deadzone": 0.35},
	})
	check_eq(added.size(), 3, "three actions added")
	check(InputMap.event_is_action(_pressed_key(KEY_W), "wimi_t_walk"), "a Key constant is a physical key")
	check(InputMap.event_is_action(_pressed_key(KEY_UP), "wimi_t_walk"), "second key")
	check(InputMap.event_is_action(WimiInputEvents.pad_axis(JOY_AXIS_LEFT_Y, -1.0), "wimi_t_walk"), "an InputEvent")
	check(InputMap.event_is_action(WimiInputEvents.pad_button(JOY_BUTTON_A), "wimi_t_jump"), "a plain-data dictionary")
	check(InputMap.event_is_action(WimiInputEvents.mouse_button(MOUSE_BUTTON_LEFT), "wimi_t_use"), "the {events} form")
	check_near(InputMap.action_get_deadzone("wimi_t_use"), 0.35, 0.001, "with its deadzone")
	check_near(InputMap.action_get_deadzone("wimi_t_jump"), WimiInputActions.DEFAULT_DEADZONE, 0.001, "default deadzone")


func test_the_project_definition_wins_unless_replaced() -> void:
	InputMap.add_action("wimi_t_existing")
	InputMap.action_add_event("wimi_t_existing", WimiInputEvents.key(KEY_E))
	var added := WimiInputActions.register({"wimi_t_existing": [KEY_F], "wimi_t_new": [KEY_G]})
	check_eq(added, PackedStringArray(["wimi_t_new"]), "only the missing action is added")
	check(InputMap.event_is_action(_pressed_key(KEY_E), "wimi_t_existing"), "the project's key stays")
	check(not InputMap.event_is_action(_pressed_key(KEY_F), "wimi_t_existing"), "and no key is added to it")
	WimiInputActions.register({"wimi_t_existing": [KEY_F]}, true)
	check(InputMap.event_is_action(_pressed_key(KEY_F), "wimi_t_existing"), "replace sets the new key")
	check(not InputMap.event_is_action(_pressed_key(KEY_E), "wimi_t_existing"), "and drops the old")


func test_bad_specs_are_skipped() -> void:
	check(WimiInputActions.to_event("space") == null, "text is not an input")
	check(WimiInputActions.to_event(0) == null, "KEY_NONE is not an input")
	check(WimiInputActions.to_event({"type": "nope"}) == null, "an unknown dictionary")
	var original := WimiInputEvents.key(KEY_Z)
	var copy := WimiInputActions.to_event(original)
	check(copy != original and WimiInputEvents.same(copy, original), "an InputEvent is copied")
	WimiInputActions.add(&"wimi_t_new", [KEY_H, Vector2.ONE])
	check_eq(InputMap.action_get_events("wimi_t_new").size(), 1, "the good event is kept, the bad one skipped")


func test_snapshot_and_restore() -> void:
	WimiInputActions.register({"wimi_t_jump": [KEY_SPACE]})
	var state := WimiInputActions.snapshot(["wimi_t_jump", "wimi_t_new"])
	InputMap.action_erase_events("wimi_t_jump")
	InputMap.action_add_event("wimi_t_jump", WimiInputEvents.key(KEY_J))
	InputMap.action_set_deadzone("wimi_t_jump", 0.9)
	WimiInputActions.register({"wimi_t_new": [KEY_N]})
	WimiInputActions.restore(state)
	check(InputMap.event_is_action(_pressed_key(KEY_SPACE), "wimi_t_jump"), "the old key is back")
	check(not InputMap.event_is_action(_pressed_key(KEY_J), "wimi_t_jump"), "the new one is gone")
	check_near(InputMap.action_get_deadzone("wimi_t_jump"), WimiInputActions.DEFAULT_DEADZONE, 0.001, "and the deadzone")
	check(not InputMap.has_action("wimi_t_new"), "an action added since is erased again")


func _pad_press(device: int, button: JoyButton) -> InputEventJoypadButton:
	var event := WimiInputEvents.pad_button(button)
	event.device = device
	event.pressed = true
	return event


func test_pad_inputs_can_be_kept_to_some_devices() -> void:
	var menus := WimiInputActions.snapshot(InputMap.get_actions())
	WimiInputActions.register({"wimi_t_jump": [KEY_SPACE, WimiInputEvents.pad_button(JOY_BUTTON_A)]})
	WimiInputActions.route_pads([0, 2])
	WimiInputActions.route_pads([0, 2])
	check_eq(InputMap.action_get_events("wimi_t_jump").size(), 3, "a key, and the button once for each pad")
	check(InputMap.event_is_action(_pad_press(2, JOY_BUTTON_A), "wimi_t_jump"), "heard from the second pad")
	check(not InputMap.event_is_action(_pad_press(3, JOY_BUTTON_A), "wimi_t_jump"), "and not from the wheel")
	check(InputMap.event_is_action(_pressed_key(KEY_SPACE), "wimi_t_jump"), "keys are left alone")
	check(not InputMap.event_is_action(_pad_press(3, JOY_BUTTON_DPAD_DOWN), "ui_down"), "nor do Godot's own actions hear it")
	WimiInputActions.route_pads([])
	check(not InputMap.event_is_action(_pad_press(0, JOY_BUTTON_A), "wimi_t_jump"), "with no pad nothing is heard")
	WimiInputActions.route_pads([-1])
	check(InputMap.event_is_action(_pad_press(3, JOY_BUTTON_A), "wimi_t_jump"), "and the binding was kept all the while")
	check_eq(InputMap.action_get_events("wimi_t_jump").size(), 2, "once")
	WimiInputActions.restore(menus)
