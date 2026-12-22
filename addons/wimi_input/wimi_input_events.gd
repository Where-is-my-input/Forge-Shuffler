class_name WimiInputEvents
extends RefCounted
## Plain-data form, player-facing names and device kinds for input events:
## what a settings file stores, what a controls screen shows, and which kind
## of pad is plugged in.
##
##   var data := WimiInputEvents.to_dict(event)    # {"type": "key", "physical": 87}
##   var back := WimiInputEvents.from_dict(data)   # an InputEventKey, or null if malformed
##   button.text = WimiInputEvents.label(event)    # "W", "Left mouse", "A / Cross", "Left stick up"
##   var style := WimiInputEvents.pad_style(0)     # PadStyle.PLAYSTATION for a DualSense
##
## Two events are "the same input" when their plain-data forms match: device,
## modifiers, pressure and echo are ignored, so "is this key already bound?"
## has one answer. Keys are stored by physical position, so WASD stays WASD on
## an AZERTY keyboard, and are named by what is printed on the player's own
## keyboard. All functions are static.

## Which column of a controls screen an input belongs in. Mouse buttons share
## the keyboard's column; NONE is anything that cannot be bound.
enum Slot { KEYBOARD, PAD, NONE }

## How pad buttons and triggers are named. BOTH shows the Xbox name first and
## the PlayStation one second ("A / Cross"), for when the pad is unknown.
enum PadStyle { BOTH, XBOX, PLAYSTATION }

## Lower-case fragments of the names PlayStation pads report.
const PLAYSTATION_HINTS: PackedStringArray = ["playstation", "ps3", "ps4", "ps5", "dualshock", "dualsense", "sony"]
## Sony's USB vendor id as an SDL GUID writes it (little-endian, characters 8-11).
const SONY_GUID_VENDOR := "4c05"

## Xbox-style names; SDL maps every recognised pad onto this layout.
const XBOX_BUTTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_MISC1: "Share", JOY_BUTTON_PADDLE1: "Paddle 1", JOY_BUTTON_PADDLE2: "Paddle 2",
	JOY_BUTTON_PADDLE3: "Paddle 3", JOY_BUTTON_PADDLE4: "Paddle 4", JOY_BUTTON_TOUCHPAD: "Touchpad",
}
## PlayStation names for the same buttons.
const PLAYSTATION_BUTTONS := {
	JOY_BUTTON_A: "Cross", JOY_BUTTON_B: "Circle", JOY_BUTTON_X: "Square", JOY_BUTTON_Y: "Triangle",
	JOY_BUTTON_BACK: "Share", JOY_BUTTON_GUIDE: "PS", JOY_BUTTON_START: "Options",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_MISC1: "Mic", JOY_BUTTON_PADDLE1: "Paddle 1", JOY_BUTTON_PADDLE2: "Paddle 2",
	JOY_BUTTON_PADDLE3: "Paddle 3", JOY_BUTTON_PADDLE4: "Paddle 4", JOY_BUTTON_TOUCHPAD: "Touchpad",
}
## axis -> [name pushed negative, name pushed positive]. Triggers only push one way.
const AXIS_NAMES := {
	JOY_AXIS_LEFT_X: ["Left stick left", "Left stick right"],
	JOY_AXIS_LEFT_Y: ["Left stick up", "Left stick down"],
	JOY_AXIS_RIGHT_X: ["Right stick left", "Right stick right"],
	JOY_AXIS_RIGHT_Y: ["Right stick up", "Right stick down"],
}
const XBOX_TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}
const PLAYSTATION_TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: "L2", JOY_AXIS_TRIGGER_RIGHT: "R2"}
const MOUSE_BUTTON_NAMES := {
	MOUSE_BUTTON_LEFT: "Left mouse", MOUSE_BUTTON_RIGHT: "Right mouse",
	MOUSE_BUTTON_MIDDLE: "Middle mouse",
	MOUSE_BUTTON_WHEEL_UP: "Wheel up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel down",
	MOUSE_BUTTON_WHEEL_LEFT: "Wheel left", MOUSE_BUTTON_WHEEL_RIGHT: "Wheel right",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5",
}
## What label() shows for no input at all.
const NONE_LABEL := "-"
## Names short enough for a key cap: see short_label().
const SHORT_KEYS := {KEY_ESCAPE: "Esc", KEY_LEFT: "◄", KEY_RIGHT: "►", KEY_UP: "▲", KEY_DOWN: "▼"}
const SHORT_MOUSE := {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB"}
const SHORT_PAD := {JOY_BUTTON_DPAD_LEFT: "◄", JOY_BUTTON_DPAD_RIGHT: "►", JOY_BUTTON_DPAD_UP: "▲", JOY_BUTTON_DPAD_DOWN: "▼"}
const PLAYSTATION_SIGNS := {JOY_BUTTON_A: "✕", JOY_BUTTON_B: "○", JOY_BUTTON_X: "□", JOY_BUTTON_Y: "△"}
const SHORT_STICKS := {JOY_AXIS_LEFT_X: "LS", JOY_AXIS_LEFT_Y: "LS", JOY_AXIS_RIGHT_X: "RS", JOY_AXIS_RIGHT_Y: "RS"}


# --- building events ---------------------------------------------------------

## A key by physical position (layout-independent), for any device.
static func key(physical: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = physical
	event.device = -1
	return event


## A mouse button, for any device.
static func mouse_button(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.device = -1
	return event


## A pad button, for any pad.
static func pad_button(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.device = -1
	return event


## A stick or trigger pushed towards `direction` (its sign), for any pad.
static func pad_axis(axis: JoyAxis, direction: float = 1.0) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = -1.0 if direction < 0.0 else 1.0
	event.device = -1
	return event


# --- plain data --------------------------------------------------------------

## Plain-data form of a bindable input, for a settings file and for comparing
## two inputs whatever device or modifier state they came with. Empty for
## anything that cannot be bound (mouse motion, a released stick, null).
static func to_dict(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.physical_keycode != KEY_NONE:
			return {"type": "key", "physical": int(key_event.physical_keycode)}
		if key_event.keycode != KEY_NONE:
			return {"type": "key", "keycode": int(key_event.keycode)}
		if key_event.key_label != KEY_NONE:
			return {"type": "key", "label": int(key_event.key_label)}
	elif event is InputEventMouseButton:
		var button := int((event as InputEventMouseButton).button_index)
		if button != MOUSE_BUTTON_NONE:
			return {"type": "mouse_button", "button": button}
	elif event is InputEventJoypadButton:
		return {"type": "joy_button", "button": int((event as InputEventJoypadButton).button_index)}
	elif event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if absf(motion.axis_value) > 0.0:
			return {"type": "joy_axis", "axis": int(motion.axis), "dir": 1 if motion.axis_value > 0.0 else -1}
	return {}


## The inverse of to_dict(), for any device. Settings files are hand-editable,
## so anything malformed comes back null rather than half-built.
static func from_dict(data: Variant) -> InputEvent:
	if typeof(data) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = data
	var kind: Variant = d.get("type")
	match kind:
		"key":
			for field: String in ["physical", "keycode", "label"]:
				if not d.has(field):
					continue
				var code := _int_or(d[field], 0)
				if code <= 0:
					return null
				var event := InputEventKey.new()
				event.device = -1
				match field:
					"physical":
						event.physical_keycode = code as Key
					"keycode":
						event.keycode = code as Key
					_:
						event.key_label = code as Key
				return event
			return null
		"mouse_button":
			var button := _int_or(d.get("button"), 0)
			if button <= MOUSE_BUTTON_NONE or button > MOUSE_BUTTON_XBUTTON2:
				return null
			return mouse_button(button as MouseButton)
		"joy_button":
			var index := _int_or(d.get("button"), -1)
			if index < 0 or index >= JOY_BUTTON_MAX:
				return null
			return pad_button(index as JoyButton)
		"joy_axis":
			var axis := _int_or(d.get("axis"), -1)
			var direction := _int_or(d.get("dir"), 0)
			if axis < 0 or axis >= JOY_AXIS_MAX or direction == 0:
				return null
			return pad_axis(axis as JoyAxis, float(direction))
	return null


## Whether `a` and `b` are the same bindable input (see to_dict()).
static func same(a: InputEvent, b: InputEvent) -> bool:
	var data := to_dict(a)
	return not data.is_empty() and data == to_dict(b)


## Which column of a controls screen `event` belongs in.
static func slot_of(event: InputEvent) -> Slot:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return Slot.PAD
	if event is InputEventKey or event is InputEventMouseButton:
		return Slot.KEYBOARD
	return Slot.NONE


# --- names -------------------------------------------------------------------

## What the player sees for one input, translated through TranslationServer.
## Keys are named as printed on this keyboard's layout (an AZERTY player sees
## Z where the default put W); pads per `style`.
static func label(event: InputEvent, style: PadStyle = PadStyle.BOTH) -> String:
	if event == null:
		return NONE_LABEL
	if event is InputEventKey:
		return key_label(event as InputEventKey)
	if event is InputEventMouseButton:
		var button := int((event as InputEventMouseButton).button_index)
		if MOUSE_BUTTON_NAMES.has(button):
			return _tr(MOUSE_BUTTON_NAMES[button])
		return _tr("Mouse %d") % button
	if event is InputEventJoypadButton:
		return button_name(int((event as InputEventJoypadButton).button_index), style)
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		return axis_name(int(motion.axis), motion.axis_value, style)
	return event.as_text()


## label(), short enough for a small key cap on a HUD: "Esc", "LMB", "◄", "LS", a PlayStation
## button's sign. Told by what the input is, not by its name, which may be a translator's.
## A pad of unknown kind is taken for an Xbox one: a cap has no room for two names. (The font
## needs the arrows ◄ ► ▲ ▼ and the signs ✕ ○ □ △; Godot's own has them.)
static func short_label(event: InputEvent, style: PadStyle = PadStyle.BOTH) -> String:
	var one := PadStyle.XBOX if style == PadStyle.BOTH else style
	var short := ""
	if event is InputEventKey:
		var pressed := event as InputEventKey
		short = SHORT_KEYS.get(int(pressed.physical_keycode if pressed.physical_keycode != KEY_NONE else pressed.keycode), "")
	elif event is InputEventMouseButton:
		short = SHORT_MOUSE.get(int((event as InputEventMouseButton).button_index), "")
	elif event is InputEventJoypadButton:
		var button := int((event as InputEventJoypadButton).button_index)
		short = SHORT_PAD.get(button, PLAYSTATION_SIGNS.get(button, "") if one == PadStyle.PLAYSTATION else "")
	elif event is InputEventJoypadMotion:
		short = SHORT_STICKS.get(int((event as InputEventJoypadMotion).axis), "")
	return label(event, one) if short.is_empty() else _tr(short)


## A key's name on this keyboard's layout. Keypad keys keep their own names:
## asked, Windows names them as with NumLock off (keypad 0 "Insert"). A
## headless run and a browser have no layout to ask and use the physical (US) names.
static func key_label(event: InputEventKey) -> String:
	if event.physical_keycode != KEY_NONE:
		var shown := event.physical_keycode
		var keypad := shown >= KEY_KP_MULTIPLY and shown <= KEY_KP_9
		if not keypad and DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
			var local := DisplayServer.keyboard_get_label_from_physical(event.physical_keycode)
			if local != KEY_NONE:
				shown = local
		var text := OS.get_keycode_string(shown)
		if not text.is_empty():
			return text
	if event.keycode != KEY_NONE:
		return OS.get_keycode_string(event.keycode)
	if event.key_label != KEY_NONE:
		return OS.get_keycode_string(event.key_label)
	return NONE_LABEL


## A pad button's name in `style`.
static func button_name(button: int, style: PadStyle = PadStyle.BOTH) -> String:
	var xbox: String = XBOX_BUTTONS.get(button, "")
	var playstation: String = PLAYSTATION_BUTTONS.get(button, "")
	if xbox.is_empty():
		return _tr("Button %d") % button
	return _styled(xbox, playstation, style)


## A stick or trigger pushed towards the sign of `value`, in `style`.
static func axis_name(axis: int, value: float, style: PadStyle = PadStyle.BOTH) -> String:
	if XBOX_TRIGGERS.has(axis):
		return _styled(XBOX_TRIGGERS[axis], PLAYSTATION_TRIGGERS[axis], style)
	if AXIS_NAMES.has(axis):
		var names: Array = AXIS_NAMES[axis]
		return _tr(names[1] if value > 0.0 else names[0])
	return _tr("Axis %d %s") % [axis, "+" if value > 0.0 else "-"]


# --- devices -----------------------------------------------------------------

## Which naming suits a pad called `pad_name` with SDL GUID `guid`:
## PLAYSTATION by its name or Sony's vendor id, else XBOX (any XInput pad,
## a Steam Deck and most others are laid out like one).
static func pad_style_of(pad_name: String, guid: String = "") -> PadStyle:
	var lower := pad_name.to_lower()
	for hint in PLAYSTATION_HINTS:
		if lower.contains(hint):
			return PadStyle.PLAYSTATION
	if guid.length() >= 12 and guid.substr(8, 4).to_lower() == SONY_GUID_VENDOR:
		return PadStyle.PLAYSTATION
	return PadStyle.XBOX


## pad_style_of() for a connected device; BOTH when it is not connected.
static func pad_style(device: int) -> PadStyle:
	if not Input.get_connected_joypads().has(device):
		return PadStyle.BOTH
	return pad_style_of(Input.get_joy_name(device), Input.get_joy_guid(device))


## The style of the first connected pad, or BOTH with none.
static func connected_pad_style() -> PadStyle:
	var pads := Input.get_connected_joypads()
	return PadStyle.BOTH if pads.is_empty() else pad_style(pads[0])


## Every connected pad as {"device", "name", "guid", "style"}, in Input's order.
static func connected_pads() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for device in Input.get_connected_joypads():
		var pad_name := Input.get_joy_name(device)
		var guid := Input.get_joy_guid(device)
		out.append({"device": device, "name": pad_name, "guid": guid, "style": pad_style_of(pad_name, guid)})
	return out


## Which of `pads` (connected_pads()' form) is the one remembered as `guid`
## and `pad_name`, or -1; never `skip`. By GUID first, the name settling two
## of one kind; then by name alone, as a GUID can change with the driver.
## Device numbers are no use for this: they follow the order of plugging in.
static func find_pad(pads: Array, guid: String, pad_name: String, skip: int = -1) -> int:
	var by_guid := -1
	for pad: Dictionary in pads:
		var device := _int_or(pad.get("device"), -1)
		if device < 0 or device == skip or guid.is_empty() or str(pad.get("guid", "")) != guid:
			continue
		if pad_name.is_empty() or str(pad.get("name", "")) == pad_name:
			return device
		if by_guid < 0:
			by_guid = device
	if by_guid >= 0 or pad_name.is_empty():
		return by_guid
	for pad: Dictionary in pads:
		var device := _int_or(pad.get("device"), -1)
		if device >= 0 and device != skip and str(pad.get("name", "")) == pad_name:
			return device
	return -1


static func _styled(xbox: String, playstation: String, style: PadStyle) -> String:
	match style:
		PadStyle.XBOX:
			return _tr(xbox)
		PadStyle.PLAYSTATION:
			return _tr(playstation)
	if xbox == playstation:
		return _tr(xbox)
	return "%s / %s" % [_tr(xbox), _tr(playstation)]


static func _tr(text: String) -> String:
	return String(TranslationServer.translate(text))


## `value` as an int when it is a number (JSON gives floats), else `fallback`.
static func _int_or(value: Variant, fallback: int) -> int:
	if typeof(value) == TYPE_INT:
		return value
	if typeof(value) == TYPE_FLOAT and is_finite(value) and float(value) == floorf(value):
		return int(value)
	return fallback
