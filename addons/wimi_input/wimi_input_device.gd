class_name WimiInputDevice
extends RefCounted
## The device the player used last: the keyboard and mouse, or a pad. A game
## whose prompts follow the device ("[E]" or "[A]", a cursor shown or hidden)
## feeds every input event to note() and reads `pad`, or listens to
## device_changed.
##
##   var device := WimiInputDevice.new()
##   device.device_changed.connect(func(on_pad: bool) -> void: _refresh_prompts(on_pad))
##   func _input(event: InputEvent) -> void:
##       device.note(event)
##   # when the game shows or hides the cursor:
##   device.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
##
## prompt() names an action's button on that device, for a hint on screen:
##
##   hint.text = "[%s] Open" % device.prompt(&"interact")   # [E], [X] or [Square]
##   hint.text = device.fill(tr("[{interact}] Open"))             # the same, in one sentence
##
## What counts: a key or a mouse button pressed, the mouse moved more than a
## nudge, a pad's button pressed, a stick or a trigger pushed past its drift.
## Anything else (a release, a key repeating, a stick resting a little off
## centre, the mouse jittering on the desk) leaves the device as it was. So do
## a pad's events while the window has no focus (a game that plays nothing on
## the pad then should not follow it), and the mouse's moves just after the
## game shows or hides the cursor (set_mouse_mode): Windows may send a move of
## its own then.
##
## The mouse's nudge is measured in screen pixels (InputEventMouseMotion.
## screen_relative): `relative` is scaled by the window's stretch, so the same
## hand movement would count differently at each window size. An event that
## carries only `relative` (one a test or a script builds) is measured by it.

## A change of the device in use: `on_pad` is true for the pad, false for the
## keyboard and mouse. Emitted once per change.
signal device_changed(on_pad: bool)
## The mouse was taken up (true), or left for the keys or a pad (false). For
## a game whose prompts tell the mouse from the keys; one that doesn't can
## leave it. Emitted once per change, after `pad` and `mouse` are both set, and
## after device_changed when that changed too.
signal mouse_changed(on_mouse: bool)

## What an event says about the device in use.
enum Kind { NONE, KEYS, PAD }

## The defaults of stick_noise, mouse_nudge and hush_frames.
const DEFAULT_STICK_NOISE := 0.35
const DEFAULT_MOUSE_NUDGE := 3.0
const DEFAULT_HUSH_FRAMES := 2

## How far a stick or trigger must be pushed (0..1) to count as the pad in use:
## well past a worn stick's drift and any deadzone.
var stick_noise := DEFAULT_STICK_NOISE
## How far the mouse must move in one event (screen pixels) to count as the
## mouse in use.
var mouse_nudge := DEFAULT_MOUSE_NUDGE
## How many frames the mouse's moves are let go by after the cursor is shown
## or hidden.
var hush_frames := DEFAULT_HUSH_FRAMES
## Tests and scripted tours only: -1 asks the window whether it has the focus;
## 0 says it hasn't, 1 that it has (a headless run's window always has it).
var focus_override := -1
## Tests and scripted tours only: how pads' buttons are named
## (WimiInputEvents.PadStyle), or -1 to ask the pad itself.
var style_override := -1
## Whether the pad is the last device used (read it; change it with
## use_pad(), which emits device_changed).
var pad := false
## The number (Input's device) of the pad used last, or -1 before any: with two
## pads of different kinds, prompt() names the buttons of the one in hand.
var pad_id := -1
## Whether the mouse is the last thing used: moved past the nudge, or clicked
## (its wheel too), with no key or pad since. Never true together with `pad`
## (read it; change it with use_mouse(), which emits mouse_changed).
var mouse := false

## The last frame whose mouse moves say nothing (set_mouse_mode).
var _hushed_until := -1
## The mouse mode last asked for (set_mouse_mode), -1 before any.
var _mode_asked := -1


## What `event` says about the device in use: KEYS, PAD, or NONE when it says
## nothing (a release, noise). It does not look at the window's focus or the
## hush: note() does.
func kind_of(event: InputEvent) -> Kind:
	if event is InputEventJoypadButton:
		return Kind.PAD if (event as InputEventJoypadButton).pressed else Kind.NONE
	if event is InputEventJoypadMotion:
		return Kind.PAD if absf((event as InputEventJoypadMotion).axis_value) > stick_noise else Kind.NONE
	if event is InputEventKey:
		var key := event as InputEventKey
		return Kind.KEYS if key.pressed and not key.echo else Kind.NONE
	if event is InputEventMouseButton:
		return Kind.KEYS if (event as InputEventMouseButton).pressed else Kind.NONE
	if event is InputEventMouseMotion:
		return Kind.KEYS if nudge_of(event as InputEventMouseMotion) > mouse_nudge else Kind.NONE
	return Kind.NONE


## How far a mouse event moved, in screen pixels: its `screen_relative`, or
## its `relative` when it carries no screen one.
static func nudge_of(motion: InputEventMouseMotion) -> float:
	var screen := motion.screen_relative.length()
	return screen if screen > 0.0 else motion.relative.length()


## Notes `event`: returns whether the device in use changed (from the keyboard
## and mouse to the pad or back; mouse_changed tells the mouse from the keys).
## A pad's events while the window has no focus, and the mouse's moves while
## hushed, say nothing.
func note(event: InputEvent) -> bool:
	var kind := kind_of(event)
	if kind == Kind.NONE:
		return false
	if kind == Kind.PAD and not window_focused():
		return false
	if event is InputEventMouseMotion and Engine.get_process_frames() <= _hushed_until:
		return false
	if kind == Kind.PAD:
		pad_id = event.device
	return _use(kind == Kind.PAD, event is InputEventMouse)


## Sets the device in use (tests, a tour, a game that knows better): returns
## whether it changed.
func use_pad(on: bool) -> bool:
	return on != pad and _use(on, false)


## Sets whether the mouse is the last thing used (tests, a tour): true leaves
## the pad for it, false leaves it for the keys. Returns whether it changed.
func use_mouse(on: bool) -> bool:
	if on == mouse:
		return false
	_use(pad and not on, on)
	return true


## Sets both, then says what changed. Returns whether `pad` did.
func _use(on_pad: bool, on_mouse: bool) -> bool:
	var pad_changed := on_pad != pad
	var from_mouse := mouse
	pad = on_pad
	mouse = on_mouse
	if pad_changed:
		device_changed.emit(on_pad)
	if on_mouse != from_mouse:
		mouse_changed.emit(on_mouse)
	return pad_changed


## The name of `action`'s button on the device used last, for a hint: the
## first input bound to it there, as WimiInputEvents.label() names it ("E",
## "Left mouse", "A", "Cross"). An action with nothing on that device gives
## the other one's, and one with nothing bound at all gives `fallback`. It is
## read from the InputMap at each call, so it follows a rebinding: ask again
## on device_changed, and after the player changes a binding.
## `short`: a name for a small key cap (WimiInputEvents.short_label()).
func prompt(action: StringName, fallback: String = "", short: bool = false) -> String:
	if not InputMap.has_action(action):
		return fallback
	var other := ""
	for event in InputMap.action_get_events(action):
		if WimiInputEvents.to_dict(event).is_empty():
			continue # an empty binding
		var on_pad := WimiInputEvents.slot_of(event) == WimiInputEvents.Slot.PAD
		if on_pad == pad:
			return _named(event, short)
		if other.is_empty():
			other = _named(event, short)
	return fallback if other.is_empty() else other


func _named(event: InputEvent, short: bool) -> String:
	return WimiInputEvents.short_label(event, pad_style()) if short else WimiInputEvents.label(event, pad_style())


## A sentence with its actions' names in curly brackets, each made the button on the device
## used last: fill("[{interact}] Open") is "[E] Open", or "[X] Open" on a pad. So a translator
## has whole sentences, and moves the button where their language wants it.
## `names`: what else may stand in brackets, or what an action is called instead
## ({"move": "WASD"}). What is neither stays as it is. `short`: names for a small key cap.
func fill(text: String, names: Dictionary = {}, short: bool = false) -> String:
	var out := ""
	var from := 0
	while true:
		var open := text.find("{", from)
		var close := text.find("}", open) if open >= 0 else -1
		if close < 0:
			return out + text.substr(from)
		var word := text.substr(open + 1, close - open - 1)
		out += text.substr(from, open - from)
		if names.has(word):
			out += str(names[word])
		elif InputMap.has_action(word):
			out += prompt(word, WimiInputEvents.NONE_LABEL, short)
		else:
			out += "{" + word + "}"
		from = close + 1
	return out


## How to name the pad's buttons: by the pad used last, or the first one
## connected when that one is gone or none was used yet (BOTH with no pad).
func pad_style() -> WimiInputEvents.PadStyle:
	if style_override >= 0:
		return style_override as WimiInputEvents.PadStyle
	if Input.get_connected_joypads().has(pad_id):
		return WimiInputEvents.pad_style(pad_id)
	return WimiInputEvents.connected_pad_style()


## Whether the game's window has the focus (focus_override first): a pad's
## input should play only then (Godot hands a pad's events to a window without
## it too, unless Input.set_ignore_joypad_on_unfocused_application is on).
func window_focused() -> bool:
	if focus_override >= 0:
		return focus_override == 1
	return window_has_focus()


## Whether the main window has the focus now (no override).
static func window_has_focus() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	return tree != null and tree.root.has_focus()


## Shows or hides the cursor (`mode`), and for the next frames lets the
## mouse's moves go by: showing or hiding it may make Windows send a move of
## its own, which isn't the player taking up the mouse. The game asks for
## every change here, so the mode it asked for last is the one to compare.
func set_mouse_mode(mode: Input.MouseMode) -> void:
	var changed := _mode_asked != int(mode)
	_mode_asked = int(mode)
	Input.mouse_mode = mode
	if changed:
		hush_mouse()


## The mouse's moves say nothing until `hush_frames` frames from now.
func hush_mouse() -> void:
	_hushed_until = Engine.get_process_frames() + hush_frames


## Back to the start (a test runner, after each test): the keyboard, no pad, the
## window's own focus, the pads' own names, nothing hushed. Emits nothing; the thresholds stay.
func reset() -> void:
	pad = false
	mouse = false
	focus_override = -1
	style_override = -1
	pad_id = -1
	_hushed_until = -1
	_mode_asked = -1
