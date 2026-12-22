class_name WimiWheelInput
extends RefCounted
## A steering wheel and its pedals: which devices they are, and how far each is
## turned or pressed.
##
## A wheel doesn't go through the InputMap for its axes: a pedal rests at one end
## of its travel instead of in the middle, so as an action it would be held down
## for ever. This reads the raw axes, and says which devices are the wheel's so
## the game keeps its pad bindings off them.
##
##   var wheel := WimiWheelInput.new()
##   wheel.from_data(saved)                 # to_data() of last time, or anything
##   Input.joy_connection_changed.connect(func(_d: int, _on: bool) -> void: wheel.refresh())
##   wheel.refresh()
##   func _input(event): wheel.feed(event)  # learning, and each pedal's first reading
##   if wheel.wheel_device() >= 0:          # each tick
##       car.steer = wheel.steer()          # -1 left .. 1 right
##       car.throttle = wheel.pedal(WimiWheelInput.THROTTLE)   # 0..1
##
## The pedals are the wheel's own, or a set that is a device of its own.
## A pedal that was never calibrated works out where it rests by itself; see
## AxisReadings.ends().

## Which devices are used, or an axis setup, changed. (Not the plain numbers:
## sensitivity and the dead zones.)
signal changed
## The wheel or the pedal set in use was unplugged / is there (again). Only
## plugging does this, never a choice in a menu.
signal lost(device: int)
signal found(device: int)
## begin_learn() has its axis. `displaced`: what was on that axis and lost it.
signal learned(function: StringName, displaced: Array[StringName])

const STEER := &"steer"
const THROTTLE := &"throttle"
const BRAKE := &"brake"
const FUNCTIONS: Array[StringName] = [STEER, THROTTLE, BRAKE]

## `mode`: whatever looks like a wheel, or none. Else it is a device's GUID.
const AUTO := "auto"
const OFF := "off"
## `pedals_mode`: the wheel's own pedals. Else it is a device's GUID.
const WITH_WHEEL := ""

## A Logitech G29 as Godot 4.8 numbers it on Windows (SDL, with no gamepad
## mapping for it): raw axes and raw button numbers. From UnsTRUCK's
## autoload/settings.gd (WHEEL_DEFAULT_AXES, G29_BUTTON_NAMES,
## MENU_WHEEL_BUTTONS), where the menu's jobs are marked as still to be checked
## on the wheel. The d-pad is a hat, which Godot reports as buttons 11 to 14:
## its up is L3's number, the rest are an H-shifter's first gears, held while a
## gear is in. Every wheel starts from these axes; a G920 or another make may
## differ, which is what learning an axis is for.
const DEFAULTS := {
	"axes": {"steer": 0, "throttle": 1, "brake": 2},
	## Where its pedals rest; floored they read the other end.
	"pedal_rest": 1.0,
	"buttons": {
		"cross": 0, "square": 1, "circle": 2, "triangle": 3, "right_paddle": 4, "left_paddle": 5,
		"r2": 6, "l2": 7, "share": 8, "options": 9, "r3": 10, "l3": 11,
		"dpad_up": 11, "dpad_down": 12, "dpad_left": 13, "dpad_right": 14,
		"plus": 19, "minus": 20, "dial_right": 21, "dial_left": 22, "dial_press": 23, "ps": 24,
	},
	## Buttons for the menus' actions. Never an axis: a pedal at rest must not
	## move the focus.
	"menu": {
		"ui_up": [11, 22], "ui_down": [12, 21], "ui_left": [13], "ui_right": [14],
		"ui_accept": [0, 23], "ui_cancel": [2],
	},
}
const G29_BUTTON_NAMES := {
	0: "Cross", 1: "Square", 2: "Circle", 3: "Triangle", 4: "Right paddle", 5: "Left paddle",
	6: "R2", 7: "L2", 8: "Share", 9: "Options", 10: "R3", 11: "L3 / D-pad up", 12: "D-pad down",
	13: "D-pad left", 14: "D-pad right", 15: "Gear 4", 16: "Gear 5", 17: "Gear 6", 18: "Reverse gear",
	19: "Plus", 20: "Minus", 21: "Dial right", 22: "Dial left", 23: "Dial press", 24: "PS",
}

const LOGITECH_VENDOR := 0x046d
## G29 (PS3 and PS4 modes), G920, G923 (PlayStation and Xbox), G27, G25,
## Driving Force GT and Pro.
const LOGITECH_WHEELS: Array[int] = [
	0xc24f, 0xc260, 0xc262, 0xc266, 0xc267, 0xc26d, 0xc26e, 0xc29b, 0xc299, 0xc29a, 0xc298,
]
## Those laid out as a G29: itself, and the G923 for PlayStation.
const G29_WHEELS: Array[int] = [0xc24f, 0xc260, 0xc266, 0xc267]
const G29_HINTS: Array[String] = ["g29", "g923 racing wheel for playstation"]
## Lower-case parts of the names of wheels the ids don't cover.
const WHEEL_HINTS: Array[String] = ["g29", "g920", "g923", "driving force", "fanatec", "thrustmaster", "moza", "simucube"]
## Those makers sell these too. None is a wheel, unless its name says "wheel".
const OTHER_HINTS: Array[String] = ["pedal", "shifter", "handbrake", "gamepad", "joystick", "hotas"]

const MIN_SENSITIVITY := 1.0
const MAX_SENSITIVITY := 3.0
const MAX_DEADZONE := 0.2
const DEFAULT_PEDAL_DEADZONE := 0.05

## Travel that picks the steering axis: a quarter turn or so of a 900 degree wheel.
const LEARN_STEER_TRAVEL := 0.25
## A pedal is learned once it went down this far and came back to within the slack.
const LEARN_PEDAL_TRAVEL := 0.5
const LEARN_PEDAL_SLACK := 0.15
## Movement under this is a hand resting on the wheel, or a noisy sensor.
const LEARN_NOISE := 0.1
## What the travel of an axis with another job counts for: pressing a pedal
## rocks the wheel, and that must not make the wheel the pedal.
const LEARN_TAKEN_SHARE := 0.5

const _DATA_VERSION := 1
const _MAX_TEXT := 128


## Where the devices come from: a Callable() -> Array of {"device", "name",
## "guid"} and, if known, {"vendor", "product"}. Unset, Input's. Set together
## with `read_axis`, a Callable(device: int, axis: int) -> float, it plugs in a
## pretend wheel. (A Callable doesn't keep its object alive.)
var devices: Callable = Callable()
var read_axis: Callable = Callable()

## AUTO, OFF or a GUID, and the name that finds the device when its GUID changed
## with a driver. Read them; pick_wheel() and pick_pedals() set them.
var mode: String = AUTO
var mode_name: String = ""
## WITH_WHEEL or a GUID.
var pedals_mode: String = WITH_WHEEL
var pedals_name: String = ""

## 1 needs the wheel's whole rotation for full lock, 2 half of it, 3 a third.
var sensitivity: float = MIN_SENSITIVITY:
	set(value):
		sensitivity = _number(value, MIN_SENSITIVITY, MIN_SENSITIVITY, MAX_SENSITIVITY)
var steer_deadzone: float = 0.0:
	set(value):
		steer_deadzone = _number(value, 0.0, 0.0, MAX_DEADZONE)
## The first of a pedal's travel ignored, for one that doesn't quite come home.
var pedal_deadzone: float = DEFAULT_PEDAL_DEADZONE:
	set(value):
		pedal_deadzone = _number(value, DEFAULT_PEDAL_DEADZONE, 0.0, MAX_DEADZONE)

var _setups: Dictionary[StringName, AxisSetup] = {}
var _wheel: int = -1
var _wheel_id: String = ""
var _wheel_label: String = ""
var _g29: bool = false
## The pedal set of its own, -1 without; `_apart` is whether one is picked,
## plugged in or not.
var _pedals: int = -1
var _pedals_id: String = ""
var _apart: bool = false
## What the pedals' axes have shown since the device came.
var _readings: Dictionary[int, AxisReadings] = {}

var _learning: StringName = &""
var _learn_to_right: bool = true
var _travels: Dictionary[int, AxisTravel] = {}


## Which axis does a job, and between which readings.
class AxisSetup extends RefCounted:
	## -1 for none.
	var axis: int = -1
	## The steering's: the axis goes down as the wheel turns right.
	var invert: bool = false
	## The pedals': `rest` and `full` are known, not guessed.
	var calibrated: bool = false
	var rest: float = 0.0
	var full: float = 0.0

	func _init(on_axis: int = -1) -> void:
		axis = on_axis


## What an axis has shown so far, to guess where an uncalibrated pedal rests.
class AxisReadings extends RefCounted:
	## An axis reads 0 until the device first reports it, wherever it is, so
	## this is the first reading that isn't 0.
	var first: float = 0.0
	## The end it came near first, -1 or 1, and whether it then went to the other.
	var reached: float = 0.0
	var crossed: bool = false

	func _init(reading: float) -> void:
		first = reading

	func note(reading: float) -> void:
		if absf(reading) < 0.5:
			return
		if reached == 0.0:
			reached = signf(reading)
		elif signf(reading) != reached:
			crossed = true

	## (rest, full). The first reading comes as the pedal leaves its rest: close
	## to an end, that end is the rest. A first reading further in is a pedal
	## stamped on between two readings: `known_rest` (0 for unknown) settles it.
	## Near the middle and unknown, it is an axis that rests at 0 and goes one
	## way, until it is seen at both ends.
	func ends(reading: float, known_rest: float) -> Vector2:
		var rest: float = 0.0
		if absf(first) >= 0.9:
			rest = signf(first)
		elif known_rest != 0.0:
			rest = signf(known_rest)
		elif absf(first) >= 0.5:
			rest = signf(first)
		elif crossed:
			rest = -reached
		if rest != 0.0:
			return Vector2(rest, -rest)
		return Vector2(0.0, reached if reached != 0.0 else signf(reading))


## How far an axis went while one is being learned.
class AxisTravel extends RefCounted:
	var start: float = 0.0
	## The reading furthest from the start, and the extremes.
	var peak: float = 0.0
	var low: float = 0.0
	var high: float = 0.0

	func _init(reading: float) -> void:
		start = reading
		peak = reading
		low = reading
		high = reading

	func note(reading: float) -> void:
		low = minf(low, reading)
		high = maxf(high, reading)
		if absf(reading - start) > absf(peak - start):
			peak = reading

	func reach() -> float:
		return absf(peak - start)


func _init() -> void:
	_default_setups()


# --- which devices -----------------------------------------------------------

## Looks for the wheel and the pedals among the connected devices. Call it once
## at the start and on every Input.joy_connection_changed.
func refresh() -> void:
	_resolve(true)


## AUTO, OFF, or a device's GUID with its name.
func pick_wheel(new_mode: String, device_name: String = "") -> void:
	mode = _text(new_mode, AUTO)
	mode_name = "" if mode == AUTO or mode == OFF else _text(device_name, "")
	_resolve(false)


## WITH_WHEEL, or the GUID and name of a pedal set that is a device of its own.
func pick_pedals(new_mode: String, device_name: String = "") -> void:
	pedals_mode = _text(new_mode, WITH_WHEEL)
	pedals_name = "" if pedals_mode == WITH_WHEEL else _text(device_name, "")
	# Back on the wheel, a pedal on the steering's axis would follow the steering.
	_free_axis(axis_of(STEER), STEER)
	_resolve(false)


## The device that steers, or -1.
func wheel_device() -> int:
	return _wheel


## The device the pedals are read from, or -1. While a set of its own is picked
## and unplugged there are no pedals: the wheel's axes are not taken for it.
func pedal_device() -> int:
	return _pedals if _apart else _wheel


## The wheel's own name, "" without one.
func wheel_name() -> String:
	return _wheel_label


## Whether `device` is the wheel or its pedals. Keep pad bindings off it.
func owns(device: int) -> bool:
	return device >= 0 and (device == _wheel or device == _pedals)


## The connected devices that are neither: the ones pad bindings are for.
func gamepads() -> Array[int]:
	var out: Array[int] = []
	for info in connected():
		var device := _int(info.get("device"), -1)
		if device >= 0 and not owns(device):
			out.append(device)
	return out


## Every connected controller, for a list to pick from. See `devices`.
func connected() -> Array[Dictionary]:
	if not devices.is_valid():
		return connected_devices()
	var out: Array[Dictionary] = []
	var listed: Variant = devices.call()
	if listed is Array:
		for entry: Variant in listed as Array:
			if entry is Dictionary:
				out.append(entry as Dictionary)
	return out


## Input's connected controllers, in `devices`' form.
static func connected_devices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for device in Input.get_connected_joypads():
		var info: Dictionary = Input.get_joy_info(device)
		# Ints or decimal strings, by the backend.
		out.append({"device": device, "name": Input.get_joy_name(device), "guid": Input.get_joy_guid(device),
			"vendor": str(info.get("vendor_id", 0)).to_int(), "product": str(info.get("product_id", 0)).to_int()})
	return out


## Whether a device of `devices`' form looks like a steering wheel: by its USB
## ids, then by its name.
static func is_wheel(info: Dictionary) -> bool:
	if _is_logitech(info, LOGITECH_WHEELS):
		return true
	var lower := str(info.get("name", "")).to_lower()
	if lower.contains("wheel"):
		return true
	return _has_hint(lower, WHEEL_HINTS) and not _has_hint(lower, OTHER_HINTS)


## Whether its buttons and axes are a G29's (see DEFAULTS).
static func is_g29(info: Dictionary) -> bool:
	return _is_logitech(info, G29_WHEELS) or _has_hint(str(info.get("name", "")).to_lower(), G29_HINTS)


# --- reading -----------------------------------------------------------------

## -1 full left to 1 full right, 0 without a wheel.
func steer() -> float:
	var setup: AxisSetup = _setups[STEER]
	if _wheel < 0 or setup.axis < 0:
		return 0.0
	return steer_amount(_read(_wheel, setup.axis), setup.invert, sensitivity, steer_deadzone)


## How far THROTTLE or BRAKE is pressed, 0 to 1. 0 until the device has said
## anything about that axis.
func pedal(function: StringName) -> float:
	var device := pedal_device()
	if function == STEER or not _setups.has(function) or device < 0:
		return 0.0
	var setup: AxisSetup = _setups[function]
	if setup.axis < 0 or (device == _wheel and setup.axis == axis_of(STEER)):
		return 0.0
	var raw := _read(device, setup.axis)
	if not _note(setup.axis, raw):
		return 0.0
	if setup.calibrated:
		return pedal_amount(raw, setup.rest, setup.full, pedal_deadzone)
	var known_rest: float = DEFAULTS["pedal_rest"] if _g29 and not _apart else 0.0
	var ends: Vector2 = _readings[setup.axis].ends(raw, known_rest)
	return pedal_amount(raw, ends.x, ends.y, pedal_deadzone)


static func steer_amount(raw: float, invert: bool, gain: float, dead: float = 0.0) -> float:
	var turned: float = -raw if invert else raw
	var past: float = maxf(0.0, absf(turned) - dead) / maxf(0.01, 1.0 - dead)
	return clampf(signf(turned) * past * gain, -1.0, 1.0)


## Where `raw` is between a pedal's `rest` and `full` readings, 0 to 1, with the
## first `dead` of the travel ignored.
static func pedal_amount(raw: float, rest: float, full: float, dead: float = 0.0) -> float:
	if is_equal_approx(rest, full):
		return 0.0
	var amount := clampf(inverse_lerp(rest, full, raw), 0.0, 1.0)
	if amount <= dead:
		return 0.0
	return (amount - dead) / maxf(0.01, 1.0 - dead)


# --- the axes' setup ---------------------------------------------------------

## The axis that does `function`, -1 for none.
func axis_of(function: StringName) -> int:
	return _setups[function].axis if _setups.has(function) else -1


func is_inverted() -> bool:
	return _setups[STEER].invert


## Whether a pedal's two ends were learned or set, not guessed.
func is_calibrated(function: StringName) -> bool:
	return _setups.has(function) and _setups[function].calibrated


## Puts the steering on `axis`. Returns what was on it and is on none now.
func set_steer(axis: int, invert: bool) -> Array[StringName]:
	var setup := AxisSetup.new(_valid_axis(axis))
	setup.invert = invert
	_setups[STEER] = setup
	var displaced := _free_axis(setup.axis, STEER)
	changed.emit()
	return displaced


func set_inverted(invert: bool) -> void:
	_setups[STEER].invert = invert
	changed.emit()


## Puts a pedal on `axis`, reading `rest` let go and `full` floored; the same
## number for both leaves them to be guessed. Returns as set_steer().
func set_pedal(function: StringName, axis: int, rest: float = 0.0, full: float = 0.0) -> Array[StringName]:
	var displaced: Array[StringName] = []
	if function == STEER or not _setups.has(function):
		return displaced
	_setups[function] = _pedal_setup(axis, rest, full)
	displaced = _free_axis(axis_of(function), function)
	changed.emit()
	return displaced


func clear_axis(function: StringName) -> void:
	if _setups.has(function):
		_setups[function] = AxisSetup.new()
		changed.emit()


## Axes and tuning as shipped. The devices picked stay picked.
func reset() -> void:
	cancel_learn()
	_default_setups()
	sensitivity = MIN_SENSITIVITY
	steer_deadzone = 0.0
	pedal_deadzone = DEFAULT_PEDAL_DEADZONE
	changed.emit()


# --- learning ----------------------------------------------------------------

## Waits for the player to turn the wheel (to the right, or to the left with
## `to_right` false) or to press the pedal down and let it go, and gives
## `function` the axis that moved. Feed it every event; `learned` says when.
func begin_learn(function: StringName, to_right: bool = true) -> void:
	cancel_learn()
	if not _setups.has(function):
		return
	_learning = function
	_learn_to_right = to_right
	var device := _learn_device()
	if device < 0:
		return
	# An axis at 0 may only be one the device hasn't reported yet: that one
	# starts from its first event.
	for axis: int in range(int(JOY_AXIS_MAX)):
		var raw := _read(device, axis)
		if raw != 0.0:
			_travels[axis] = AxisTravel.new(raw)


func cancel_learn() -> void:
	_learning = &""
	_travels.clear()


## What is being learned, &"" for nothing.
func learning() -> StringName:
	return _learning


## Takes an input event into account; anything but an axis is let by. Returns
## whether it moved an axis for begin_learn(), so a screen can restart its
## time-out.
func feed(event: InputEvent) -> bool:
	var motion := event as InputEventJoypadMotion
	if motion == null:
		return false
	return feed_axis(motion.device, int(motion.axis), motion.axis_value)


func feed_axis(device: int, axis: int, value: float) -> bool:
	if device < 0 or _valid_axis(axis) < 0 or not is_finite(value):
		return false
	var raw := clampf(value, -1.0, 1.0)
	if device == pedal_device():
		_note(axis, raw)
	if _learning == &"" or device != _learn_device():
		return false
	if not _travels.has(axis):
		_travels[axis] = AxisTravel.new(raw)
	var travel: AxisTravel = _travels[axis]
	travel.note(raw)
	if axis == _furthest_axis():
		if _learning == STEER:
			_try_learn_steer(axis, travel, raw)
		else:
			_try_learn_pedal(axis, travel, raw)
	return absf(raw - travel.start) > LEARN_NOISE


# --- names -------------------------------------------------------------------

## A wheel button's name: a G29's own on a wheel laid out as one, else its raw
## number. Never a pad's names, which would be wrong on a wheel.
func button_name(button: int) -> String:
	if button < 0:
		return WimiInputEvents.NONE_LABEL
	if _g29 and G29_BUTTON_NAMES.has(button):
		return tr(str(G29_BUTTON_NAMES[button]))
	return tr("Button %d") % button


# --- plain data --------------------------------------------------------------

func to_data() -> Dictionary:
	var axes := {}
	for function in FUNCTIONS:
		var setup: AxisSetup = _setups[function]
		if function == STEER:
			axes[String(function)] = {"axis": setup.axis, "invert": setup.invert}
		else:
			axes[String(function)] = {"axis": setup.axis, "calibrated": setup.calibrated,
				"rest": setup.rest, "full": setup.full}
	return {"version": _DATA_VERSION, "mode": mode, "mode_name": mode_name,
		"pedals": pedals_mode, "pedals_name": pedals_name, "sensitivity": sensitivity,
		"steer_deadzone": steer_deadzone, "pedal_deadzone": pedal_deadzone, "axes": axes}


## Takes to_data()'s form back, from a file anybody can edit: whatever is
## missing or makes no sense is as shipped.
func from_data(data: Variant) -> void:
	var saved := _dictionary(data)
	cancel_learn()
	mode = _text(saved.get("mode"), AUTO)
	mode_name = "" if mode == AUTO or mode == OFF else _text(saved.get("mode_name"), "")
	pedals_mode = _text(saved.get("pedals"), WITH_WHEEL)
	pedals_name = "" if pedals_mode == WITH_WHEEL else _text(saved.get("pedals_name"), "")
	sensitivity = _number(saved.get("sensitivity"), MIN_SENSITIVITY, MIN_SENSITIVITY, MAX_SENSITIVITY)
	steer_deadzone = _number(saved.get("steer_deadzone"), 0.0, 0.0, MAX_DEADZONE)
	pedal_deadzone = _number(saved.get("pedal_deadzone"), DEFAULT_PEDAL_DEADZONE, 0.0, MAX_DEADZONE)
	_default_setups()
	var axes := _dictionary(saved.get("axes"))
	for function in FUNCTIONS:
		var entry := _dictionary(axes.get(String(function)))
		var axis := _int(entry.get("axis"), axis_of(function))
		if axis != -1 and _valid_axis(axis) < 0:
			axis = axis_of(function)
		if function == STEER:
			_setups[function].axis = axis
			_setups[function].invert = _flag(entry.get("invert"))
		elif _flag(entry.get("calibrated")):
			_setups[function] = _pedal_setup(axis, _number(entry.get("rest"), 0.0, -1.0, 1.0),
				_number(entry.get("full"), 0.0, -1.0, 1.0))
		else:
			_setups[function] = AxisSetup.new(axis)
	# Two jobs on one axis: the first of FUNCTIONS keeps it.
	_free_axis(axis_of(STEER), STEER)
	_free_axis(axis_of(THROTTLE), THROTTLE)
	_resolve(false)


# --- inside ------------------------------------------------------------------

func _default_setups() -> void:
	var axes: Dictionary = DEFAULTS["axes"]
	for function in FUNCTIONS:
		_setups[function] = AxisSetup.new(_int(axes.get(String(function)), -1))


## Works out the wheel and the pedals again. `plugging`: because something was
## plugged in or out, so a device that went is lost and one that came is found.
func _resolve(plugging: bool) -> void:
	var listed := connected()
	var pedals := -1
	var apart := mode != OFF and pedals_mode != WITH_WHEEL
	if apart:
		pedals = WimiInputEvents.find_pad(listed, pedals_mode, pedals_name)
	var wheel := -1
	if mode == AUTO:
		wheel = _auto_wheel(listed, pedals)
	elif mode != OFF:
		wheel = WimiInputEvents.find_pad(listed, mode, mode_name)
		# Two boards alike picked as the wheel and the pedals: one is each.
		if pedals >= 0 and pedals == wheel:
			var other := WimiInputEvents.find_pad(listed, pedals_mode, pedals_name, wheel)
			if other >= 0:
				pedals = other
	if wheel >= 0 and pedals == wheel:
		pedals = -1
		apart = false

	var wheel_info := _info_of(listed, wheel)
	var wheel_id := str(wheel_info.get("guid", ""))
	var pedals_id := str(_info_of(listed, pedals).get("guid", ""))
	var old_wheel := _wheel
	var old_pedals := _pedals
	var moved := wheel != _wheel or wheel_id != _wheel_id or pedals != _pedals or pedals_id != _pedals_id \
		or apart != _apart
	_wheel = wheel
	_wheel_id = wheel_id
	_wheel_label = str(wheel_info.get("name", ""))
	_g29 = is_g29(wheel_info)
	_pedals = pedals
	_pedals_id = pedals_id
	_apart = apart
	if moved:
		_readings.clear()
		cancel_learn()
	if moved or not plugging:
		changed.emit()
	if not plugging:
		return
	for pair: Vector2i in [Vector2i(old_wheel, wheel), Vector2i(old_pedals, pedals)]:
		if pair.x >= 0 and pair.y < 0:
			lost.emit(pair.x)
		elif pair.x < 0 and pair.y >= 0:
			found.emit(pair.y)


## The wheel in use while it is still there, so plugging another in changes
## nothing; else the first that looks like one. Never the set picked as pedals.
func _auto_wheel(listed: Array[Dictionary], pedals: int) -> int:
	var first := -1
	for info in listed:
		var device := _int(info.get("device"), -1)
		if device < 0 or device == pedals or not is_wheel(info):
			continue
		if device == _wheel and str(info.get("guid", "")) == _wheel_id:
			return device
		if first < 0:
			first = device
	return first


func _info_of(listed: Array[Dictionary], device: int) -> Dictionary:
	if device >= 0:
		for info in listed:
			if _int(info.get("device"), -1) == device:
				return info
	return {}


## Takes whatever else is on `axis` of the device `keep` is read from off it.
## With pedals of their own the steering's axis numbers and theirs are two
## devices', and can't be in each other's way.
func _free_axis(axis: int, keep: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if axis < 0:
		return out
	for function in FUNCTIONS:
		if function == keep or _setups[function].axis != axis:
			continue
		if pedals_mode != WITH_WHEEL and (function == STEER) != (keep == STEER):
			continue
		_setups[function] = AxisSetup.new()
		out.append(function)
	return out


func _pedal_setup(axis: int, rest: float, full: float) -> AxisSetup:
	var setup := AxisSetup.new(_valid_axis(axis))
	var from := _number(rest, 0.0, -1.0, 1.0)
	var to := _number(full, 0.0, -1.0, 1.0)
	# Two ends this close would make a switch of the pedal.
	if absf(to - from) > LEARN_NOISE:
		setup.calibrated = true
		setup.rest = from
		setup.full = to
	return setup


func _read(device: int, axis: int) -> float:
	if not read_axis.is_valid():
		return Input.get_joy_axis(device, axis as JoyAxis)
	return _number(read_axis.call(device, axis), 0.0, -1.0, 1.0)


## Takes a reading of a pedals' axis in. False while the device hasn't said
## anything about that axis.
func _note(axis: int, raw: float) -> bool:
	if not _readings.has(axis):
		if raw == 0.0:
			return false
		_readings[axis] = AxisReadings.new(raw)
	_readings[axis].note(raw)
	return true


func _learn_device() -> int:
	return _wheel if _learning == STEER else pedal_device()


## The axis that travelled most, one with another job counting for less.
func _furthest_axis() -> int:
	var best := -1
	var best_reach := 0.0
	for axis: int in _travels:
		var reach := _weighted_reach(axis)
		if reach > best_reach:
			best = axis
			best_reach = reach
	return best


func _weighted_reach(axis: int) -> float:
	var taken := false
	for function in FUNCTIONS:
		# A pedal set's axes are not the steering's.
		if function == _learning or (_apart and (function == STEER) != (_learning == STEER)):
			continue
		taken = taken or _setups[function].axis == axis
	return _travels[axis].reach() * (LEARN_TAKEN_SHARE if taken else 1.0)


func _try_learn_steer(axis: int, travel: AxisTravel, raw: float) -> void:
	if _weighted_reach(axis) < LEARN_STEER_TRAVEL or absf(raw - travel.start) < LEARN_STEER_TRAVEL:
		return
	var invert := (raw > travel.start) != _learn_to_right
	cancel_learn()
	learned.emit(STEER, set_steer(axis, invert))


func _try_learn_pedal(axis: int, travel: AxisTravel, raw: float) -> void:
	var way := signf(travel.peak - travel.start)
	if _weighted_reach(axis) < LEARN_PEDAL_TRAVEL or (raw - travel.start) * way > LEARN_PEDAL_SLACK:
		return
	var function := _learning
	var rest: float = travel.low if way > 0.0 else travel.high
	cancel_learn()
	learned.emit(function, set_pedal(function, axis, _snapped_to_end(rest), _snapped_to_end(travel.peak)))


## A reading close to an end is taken as the end, so the last of the travel
## isn't lost to how hard the pedal was pressed while it was learned.
static func _snapped_to_end(value: float) -> float:
	return signf(value) if absf(value) > 0.9 else value


static func _valid_axis(axis: int) -> int:
	return axis if axis >= 0 and axis < int(JOY_AXIS_MAX) else -1


static func _is_logitech(info: Dictionary, products: Array[int]) -> bool:
	var vendor := _int(info.get("vendor"), 0)
	var product := _int(info.get("product"), 0)
	if vendor == 0:
		var guid := str(info.get("guid", ""))
		vendor = _guid_word(guid, 8)
		product = _guid_word(guid, 16)
	return vendor == LOGITECH_VENDOR and products.has(product)


## The 16-bit number at `at` of an SDL GUID, which writes them low byte first:
## the vendor at 8, the product at 16. 0 for what isn't one.
static func _guid_word(guid: String, at: int) -> int:
	var word := guid.substr(at + 2, 2) + guid.substr(at, 2)
	return word.hex_to_int() if word.length() == 4 and word.is_valid_hex_number() else 0


static func _has_hint(lower: String, hints: Array[String]) -> bool:
	for hint in hints:
		if lower.contains(hint):
			return true
	return false


static func _dictionary(value: Variant) -> Dictionary:
	return value as Dictionary if value is Dictionary else {}


static func _flag(value: Variant) -> bool:
	return value is bool and value == true


## `value` when it is a whole number (JSON gives floats), else `fallback`.
static func _int(value: Variant, fallback: int) -> int:
	if value is int:
		return value
	if value is float:
		var number: float = value
		if is_finite(number) and absf(number) < 1.0e9 and number == floorf(number):
			return int(number)
	return fallback


## `value` held to a range when it is a finite number, else `fallback`.
static func _number(value: Variant, fallback: float, low: float, high: float) -> float:
	if not (value is float or value is int):
		return fallback
	var number: float = value
	return clampf(number, low, high) if is_finite(number) else fallback


## A GUID or a device's name as saved: `fallback` for what can't be one.
static func _text(value: Variant, fallback: String) -> String:
	if not (value is String or value is StringName):
		return fallback
	var text := str(value)
	if text.is_empty() or text.length() > _MAX_TEXT:
		return fallback
	for i in text.length():
		if text.unicode_at(i) < 32:
			return fallback
	return text
