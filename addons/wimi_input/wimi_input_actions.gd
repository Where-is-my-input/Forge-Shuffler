class_name WimiInputActions
extends RefCounted
## Registers InputMap actions at runtime from data, so a game's bindings live
## in one readable table instead of project.godot. An action the project
## already defines (Project Settings > Input Map) wins and is left alone,
## unless `replace` is asked for.
##
##   WimiInputActions.register({
##       "move_left": [KEY_A, KEY_LEFT, WimiInputEvents.pad_axis(JOY_AXIS_LEFT_X, -1)],
##       "jump": [KEY_SPACE, WimiInputEvents.pad_button(JOY_BUTTON_A)],
##       "use": {"events": [WimiInputEvents.mouse_button(MOUSE_BUTTON_LEFT)], "deadzone": 0.3},
##   })
##
## An event can be given as:
## - a Key constant (an int): that key by physical position, so WASD works on
##   any keyboard layout;
## - an InputEvent (copied, so the caller's stays untouched);
## - a WimiInputEvents.to_dict() Dictionary, e.g. {"type": "joy_button", "button": 0}.
## Anything else is skipped with a warning.
##
## snapshot() / restore() put actions back the way they were, for tests and
## for "reset to defaults".

## Deadzone of actions registered without one (Godot's own default).
const DEFAULT_DEADZONE := 0.2
## A device number no pad has (see route_pads()).
const NO_PAD := 1 << 20


## Adds every action in `actions` (name -> Array of events, or name ->
## {"events": Array, "deadzone": float}) that the InputMap does not have yet.
## With `replace`, existing actions get exactly these events instead.
## Returns the names that were added or replaced.
static func register(actions: Dictionary, replace: bool = false) -> PackedStringArray:
	var out := PackedStringArray()
	for action: Variant in actions:
		var spec: Variant = actions[action]
		var events: Variant = spec
		var deadzone := DEFAULT_DEADZONE
		if typeof(spec) == TYPE_DICTIONARY:
			var entry: Dictionary = spec
			events = entry.get("events", [])
			var given: Variant = entry.get("deadzone", DEFAULT_DEADZONE)
			if typeof(given) == TYPE_FLOAT or typeof(given) == TYPE_INT:
				deadzone = float(given)
		if typeof(events) != TYPE_ARRAY:
			events = [events]
		if add(StringName(str(action)), events, deadzone, replace):
			out.append(str(action))
	return out


## Adds `action` with `events` (see the class notes for their forms). Returns
## false, changing nothing, when the action exists and `replace` is false.
static func add(action: StringName, events: Array, deadzone: float = DEFAULT_DEADZONE, replace: bool = false) -> bool:
	if InputMap.has_action(action):
		if not replace:
			return false
		InputMap.action_erase_events(action)
		InputMap.action_set_deadzone(action, deadzone)
	else:
		InputMap.add_action(action, deadzone)
	for spec: Variant in events:
		var event := to_event(spec)
		if event == null:
			push_warning("WimiInputActions: %s: cannot make an input of %s" % [action, str(spec)])
			continue
		InputMap.action_add_event(action, event)
	return true


## `spec` as an InputEvent (see the class notes), or null.
static func to_event(spec: Variant) -> InputEvent:
	match typeof(spec):
		TYPE_INT:
			return WimiInputEvents.key(int(spec) as Key) if int(spec) > 0 else null
		TYPE_DICTIONARY:
			return WimiInputEvents.from_dict(spec)
		TYPE_OBJECT:
			var event := spec as InputEvent
			return event.duplicate() as InputEvent if event != null else null
	return null


## The current state of `actions` (names), for restore(): each one's
## deadzone and events, or null for one the InputMap does not have.
static func snapshot(actions: Array) -> Dictionary:
	var out := {}
	for action: Variant in actions:
		var action_name := StringName(str(action))
		if not InputMap.has_action(action_name):
			out[action_name] = null
			continue
		var events: Array[InputEvent] = []
		for event in InputMap.action_get_events(action_name):
			events.append(event.duplicate() as InputEvent)
		out[action_name] = {"deadzone": InputMap.action_get_deadzone(action_name), "events": events}
	return out


## Puts actions back as snapshot() saw them: one that did not exist then is
## erased again.
static func restore(state: Dictionary) -> void:
	for action: Variant in state:
		var action_name := StringName(str(action))
		var saved: Variant = state[action]
		if saved == null:
			if InputMap.has_action(action_name):
				InputMap.erase_action(action_name)
			continue
		var entry: Dictionary = saved
		if InputMap.has_action(action_name):
			InputMap.action_erase_events(action_name)
		else:
			InputMap.add_action(action_name)
		InputMap.action_set_deadzone(action_name, float(entry.get("deadzone", DEFAULT_DEADZONE)))
		for event: InputEvent in entry.get("events", []):
			InputMap.action_add_event(action_name, event.duplicate() as InputEvent)


## Erases every action in `actions` that exists.
static func erase(actions: Array) -> void:
	for action: Variant in actions:
		var action_name := StringName(str(action))
		if InputMap.has_action(action_name):
			InputMap.erase_action(action_name)


## Puts every joypad input of every action, Godot's own `ui_*` ones too, on
## these devices alone: a steering wheel (WimiWheelInput) must not hear a pad's
## bindings, and the InputMap has no "every device but this one". None at all
## leaves them on NO_PAD, bound still but heard by nobody; [-1] is every device.
## Call it again when a pad comes or goes, or something binds an input anew.
static func route_pads(devices: Array[int]) -> void:
	var to: Array[int] = [NO_PAD]
	if not devices.is_empty():
		to = devices
	for action in InputMap.get_actions():
		var inputs: Array[Dictionary] = []
		var on: Array[InputEvent] = []
		for event in InputMap.action_get_events(action):
			if WimiInputEvents.slot_of(event) != WimiInputEvents.Slot.PAD:
				continue
			on.append(event)
			var data := WimiInputEvents.to_dict(event)
			if not data.is_empty() and not inputs.has(data):
				inputs.append(data)
		if _is_on(on, inputs.size(), to):
			# Erasing lets go of an action that is held: only where it must.
			continue
		for event in on:
			InputMap.action_erase_event(action, event)
		for data in inputs:
			for device in to:
				var event := WimiInputEvents.from_dict(data)
				event.device = device
				InputMap.action_add_event(action, event)


static func _is_on(events: Array[InputEvent], inputs: int, devices: Array[int]) -> bool:
	if events.size() != inputs * devices.size():
		return false
	for event in events:
		if not devices.has(event.device):
			return false
	return true
