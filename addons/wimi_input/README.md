# wimi_input

Input helpers that every game ends up rewriting: register InputMap actions
from a table, store and compare inputs as plain data, name them the way a
player expects, tell an Xbox pad from a PlayStation one, and turn a right
stick into a usable camera look, follow which device the player used last (so
prompts say "[E]" or "[A]"), and step through a panel with a pad's D-pad and
stick.

No autoload and no dependencies. Everything is static except
`WimiInputDevice`, `WimiPadStepper`, `WimiPadRegistry` and `WimiLookInput` (small RefCounteds)
and `WimiInputBuffer` (a Node).

## Setup

Call `WimiInputActions.register()` before anything reads the actions: from
the `_ready` of your first autoload or main scene. If you use `wimi_settings`,
put the same table in `WimiSettings.default_actions` instead and it registers
them before capturing the defaults. An action already defined in
Project Settings > Input Map wins and is left alone.

## WimiInputActions (static)

```gdscript
WimiInputActions.register({
    "move_left": [KEY_A, KEY_LEFT, WimiInputEvents.pad_axis(JOY_AXIS_LEFT_X, -1)],
    "jump": [KEY_SPACE, WimiInputEvents.pad_button(JOY_BUTTON_A)],
    "use": {"events": [WimiInputEvents.mouse_button(MOUSE_BUTTON_LEFT)], "deadzone": 0.3},
})
```

An event is a `Key` constant (a physical key, so WASD works on any layout),
an `InputEvent` (copied), or a `WimiInputEvents.to_dict()` dictionary.

| Function | Purpose |
|---|---|
| `register(actions, replace = false)` | Adds the missing actions; returns their names. `replace` overwrites existing ones |
| `add(action, events, deadzone, replace)` | One action |
| `to_event(spec)` | A spec as an InputEvent, or null |
| `snapshot(actions)` / `restore(state)` | Save and put back actions (tests, "reset") |
| `erase(actions)` | Remove actions |

## WimiInputEvents (static)

```gdscript
var data := WimiInputEvents.to_dict(event)     # {"type": "key", "physical": 87}
var back := WimiInputEvents.from_dict(data)    # null if malformed
button.text = WimiInputEvents.label(event)     # "W", "Left mouse", "A / Cross", "Left stick up"
var style := WimiInputEvents.pad_style(device) # PadStyle.XBOX / PLAYSTATION
```

| Function | Purpose |
|---|---|
| `key(physical)`, `mouse_button(b)`, `pad_button(b)`, `pad_axis(axis, dir)` | Build events for any device |
| `to_dict(event)` / `from_dict(data)` | Plain-data form for settings files. Keys by physical position, then keycode, then label; mouse buttons; pad buttons; stick or trigger direction. Device, modifiers and pressure are dropped. |
| `same(a, b)` | Same bindable input |
| `slot_of(event)` | `Slot.KEYBOARD` (keys and mouse buttons), `PAD`, or `NONE` |
| `label(event, style)` | The player's name for it. Keys come from this keyboard's layout via `DisplayServer.keyboard_get_label_from_physical` (keypad keys and headless runs use the physical name). Pads are named per `PadStyle.BOTH / XBOX / PLAYSTATION`. Text goes through `TranslationServer`. |
| `key_label`, `button_name`, `axis_name` | The parts of `label` |
| `pad_style_of(name, guid)` / `pad_style(device)` / `connected_pad_style()` | PlayStation by name hints or Sony's vendor id in the SDL GUID, else Xbox |
| `connected_pads()` | `[{"device", "name", "guid", "style"}]` |
| `find_pad(pads, guid, name, skip)` | Find a remembered pad again by GUID, then name. Device numbers change with plug order. For all the pads at once, with identical ones told by order, see WimiPadRegistry. |

## WimiPadRegistry

Godot numbers pads in the order they were plugged in and gives an unplugged
pad's number to the next one, so "the second pad" changes with the cables. The
registry remembers the pads themselves. Every pad gets a stable key
(`"pad:" + guid`, `"pad:<guid>#2"` for a second identical one) and a place in
the order the pads were first seen. Key a pad's bindings, kit and seat by the
key, and list the pads in the registry's order instead of Godot's.

```gdscript
var pads := WimiPadRegistry.new()
pads.from_data(saved["pads"])                       # to_data() of last time
var new_keys := pads.sync(WimiInputEvents.connected_pads())   # when pads may have changed
for device in pads.devices(): ...                   # plugged in, in slot order
var key := pads.key_of(device)                      # "" if no pad is there
var device := pads.device_of(key)                   # -1 while it is unplugged
saved["pads"] = pads.to_data()
```

Which remembered pad a plugged-in one is: its **GUID**, with its **name**
settling pads of one model and then the **lowest free number** among them;
else its **name** alone (a GUID can change with the driver; the pad keeps its
key); else it is **new**: last in the order, with the next free number of its
model. A pad stays what it was while it stays plugged in, however the others
come and go. A pad that returns takes its old place back, on whatever device
number it gets; a new pad goes after the ones remembered.

Identical pads share a GUID (it names the model, not the unit), so two of them
can only be told apart by their order among themselves: whichever is plugged
in first is the first. Swap them and they swap places (and whatever is keyed
to them). The same device number twice, or a negative one, is one pad or none.

`release(device)` takes the pad off a number at once (call it from
`Input.joy_connection_changed` when a pad leaves, so a pad plugged in as that
number before the next `sync()` is not mistaken for it). Nothing here can tell
that two device numbers are one pair of hands (Steam Input's virtual pad beside
the real one, XInput and DirectInput both): Godot doesn't report that.

| Member | Purpose |
|---|---|
| `sync(pads) -> Array[String]` | Matches the plugged-in pads (`connected_pads()`' form); the keys of the new ones |
| `devices()`, `slot_of(device)`, `key_of(device)`, `device_of(key)`, `name_of(key)`, `has_key(key)`, `known()` | Read it: plugged in, in slot order; by device or by key; everyone remembered |
| `release(device)` | A pad left |
| `to_data()` / `from_data(data)` | Plain data to keep between sessions (at most `MAX_KNOWN` pads, the oldest unplugged forgotten first) |
| `key_for(guid, name, ordinal)` | The key a pad would have |
| signal `changed` | Pads came, went, or were first seen |

## WimiLookInput

```gdscript
var look := WimiLookInput.new()
look.key_actions = [&"look_left", &"look_right", &"look_up", &"look_down"]
look.sensitivity = settings.get_float("look_sensitivity")   # e.g. from wimi_settings
# per frame:
var turn := look.get_vector() * TURN_SPEED * delta   # x > 0 looks right, y > 0 looks down
```

Only the right stick looks (`x_axis`/`y_axis`), from the pad pushed furthest
(`devices`, or all). The push gets a radial `deadzone` and a response
`curve` (`shape()` and `strongest()` are static and pure). Look keys are read
for their keys alone. Godot's `ui_*` actions also hold the left stick and the
d-pad, so `Input.get_vector("ui_left", …)` would turn the camera while
walking. `invert_y` and `sensitivity` apply last.

## WimiInputDevice

The device the player used last: the keyboard and mouse, or a pad. Feed it
every input event and read `pad`, or listen to `device_changed`:

```gdscript
var device := WimiInputDevice.new()
device.device_changed.connect(func(on_pad: bool) -> void: refresh_prompts(on_pad))
func _input(event: InputEvent) -> void:
    device.note(event)                   # true when the device changed
# prompts that tell the mouse from the keys as well:
device.mouse_changed.connect(func(_on_mouse: bool) -> void: refresh_prompts(device.pad))
# where the game shows or hides the cursor:
device.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
```

What counts: a key or mouse button pressed, the mouse moved past
`mouse_nudge` (default 3) screen pixels in one event, a pad's button pressed,
a stick or trigger pushed past `stick_noise` (default 0.35). A release, a key
repeating, a stick resting a little off centre and the mouse jittering leave
the device as it was. The nudge is measured in `screen_relative`, because
`relative` is scaled by the window's stretch (an event that carries only
`relative` is measured by it).

`mouse` is true while the mouse was the last thing touched, and false on the keys
or a pad. A game with one prompt for "keyboard and mouse" needs only `pad`.
Hands on both a mouse and WASD go back and forth many times a minute: a prompt
that follows `mouse` may want to wait for a key only the keyboard's way of
playing uses.

Two more rules:

- **The hush.** `set_mouse_mode()` sets the mouse mode and, when it changed,
  lets the mouse's moves go by for `hush_frames` (default 2) frames: showing
  or hiding the cursor can make Windows send a move of its own.
- **The focus.** A pad's events say nothing while the window has no focus
  (the engine hands them over anyway unless
  `Input.set_ignore_joypad_on_unfocused_application` is on). `focus_override`
  (-1 asks the window, 0 no focus, 1 focus) is for tests and scripted tours.

| Function | Purpose |
|---|---|
| `note(event)` | Takes the event into account; whether the device changed |
| `kind_of(event)` | `Kind.KEYS`, `Kind.PAD` or `Kind.NONE`, without the focus and the hush |
| `use_pad(on)` | Sets the device (emits `device_changed` when it changed) |
| `use_mouse(on)` | Sets whether the mouse is the last thing used (emits `mouse_changed` when it changed) |
| `window_focused()` / `window_has_focus()` | The focus with, and without, `focus_override` |
| `set_mouse_mode(mode)` / `hush_mouse()` | The cursor, and the hush |
| `reset()` | Keys, own focus, nothing hushed (a test runner, after each test); emits nothing |

## WimiPadStepper

A pad inside a panel that reads the buttons itself: the D-pad and the left
stick as steps (a `Vector2i` up, down, left or right) that repeat while held,
trigger edges, and the sticks' values.

```gdscript
var stepper := WimiPadStepper.new(device)    # the device is optional: its focus counts
func _input(event: InputEvent) -> void:
    var pull := stepper.trigger_pulled(event)  # -1 left, 1 right, 0 none; before feed()
    var step := stepper.feed(event)            # a new direction, or Vector2i.ZERO
    if step != Vector2i.ZERO:
        move_focus(step)
func _process(delta: float) -> void:
    var again := stepper.tick(delta)           # a held direction, after repeat_delay
    if again != Vector2i.ZERO:                 # (0.35 s), then every repeat_interval (0.09 s)
        move_focus(again)
```

The left stick steps along its stronger axis once leaned past
`stick_threshold` (0.5); `stick_steps = false` leaves it to be read as a speed
(`left_stick()`). `right_stick()` and `triggers()` give the other values. While
the window has no focus (`awake()`) nothing held counts and all of it is let
go of, since the engine drops the pad's events meanwhile and a release never
comes. `WimiFocus` and `WimiMenuStack` move Godot's own focus inside menus;
this is for panels where each button means that panel's thing.
## WimiInputBuffer

WimiInputBuffer: buffered action presses (see wimi_input_buffer.gd).

## Notes

- Modifiers aren't stored, so Ctrl+S binds as S. That suits game controls.
- No glyph images. The prompt pictures in UnsTRUCK are a third-party pack and
  stay there. `label()` gives text.

## Demo and tests

`demo/input_demo.tscn` shows the name, column and plain data of whatever you
press, the connected pads and their kind, and the shaped look vector.
Tests in `tests/` cover plain-data round trips and malformed data, labels,
pad kind detection, `find_pad`, the pad registry (places by first sight, reconnects, restarts, identical pads, a changed GUID, one device one pad), registration precedence, snapshot/restore,
look shaping and key-only look, the device in use (events, noise, the nudge in screen pixels, the hush, the focus, `device_changed`, the mouse told from the keys) and the pad stepper (steps, repeats, trigger edges, the focus).
