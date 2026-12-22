class_name WimiLookInput
extends RefCounted
## Camera look from a gamepad's right stick and, optionally, keys: a shaped
## vector with a deadzone and a response curve, for first-person heads, orbit
## cameras and turrets. Mouse look stays with InputEventMouseMotion.relative.
##
##   var look := WimiLookInput.new()
##   look.key_actions = [&"look_left", &"look_right", &"look_up", &"look_down"]
##   # each frame:
##   var turn := look.get_vector() * TURN_SPEED * delta
##   head.rotation.y -= turn.x
##   head.rotation.x = clampf(head.rotation.x - turn.y, -1.4, 1.4)
##
## The result points the stick's way: x > 0 looks right, y > 0 looks down
## (like mouse motion). Its length is at most `sensitivity`.
##
## Only the right stick looks, never the left (which usually moves), and the
## key actions are read for their keys alone. Godot's ui_* actions also hold
## the left stick and the d-pad, so reading them with Input.get_vector()
## would turn the view while walking; this does not.
##
## A game that lets the player rebind the look on the pad sets `pad_actions`:
## the pad's inputs of those four actions then look instead of `x_axis` and
## `y_axis` (the other stick, the d-pad, a mix), a stick shaped as ever.

## Share of the stick's travel that does nothing (a stick at rest rarely reads
## exactly 0). Past it the push is rescaled to 0..1.
var deadzone := 0.2
## The rescaled push is raised to this power: a small push looks slowly (to
## aim), a full one turns quickly. 1 is linear.
var curve := 2.0
## Multiplies the whole result.
var sensitivity := 1.0
## Flips y, for players who look up by pulling down.
var invert_y := false
## Pads read; empty means every connected one (the one pushed furthest wins).
var devices: Array[int] = []
## The stick's axes.
var x_axis := JOY_AXIS_RIGHT_X
var y_axis := JOY_AXIS_RIGHT_Y
## Optional [left, right, up, down] actions whose keys also look (each held
## key counts fully). Their pad and mouse events are ignored.
var key_actions: Array[StringName] = []
## Optional [left, right, up, down] actions whose pad inputs look, in place of
## `x_axis` and `y_axis`. Their key and mouse events are ignored, so they can
## be the same four as `key_actions`.
var pad_actions: Array[StringName] = []


## Stick and keys added, capped at length 1, then inverted and scaled as
## configured.
func get_vector() -> Vector2:
	var push := stick() + keys()
	push = push.limit_length(1.0)
	if invert_y:
		push.y = -push.y
	return push * sensitivity


## The shaped stick of the pad pushed furthest (see shape()).
func stick() -> Vector2:
	var raws: Array[Vector2] = []
	var pads: Array[int] = devices
	if pads.is_empty():
		pads = Input.get_connected_joypads()
	for device in pads:
		raws.append(raw_push(device))
	return strongest(raws, deadzone, curve)


## The pad `device`'s push as read, before any shaping: the stick's axes, or
## what its `pad_actions` inputs say (a button held counts fully).
func raw_push(device: int) -> Vector2:
	if pad_actions.size() < 4:
		return Vector2(Input.get_joy_axis(device, x_axis), Input.get_joy_axis(device, y_axis))
	return Vector2(
		action_pad_strength(pad_actions[1], device) - action_pad_strength(pad_actions[0], device),
		action_pad_strength(pad_actions[3], device) - action_pad_strength(pad_actions[2], device))


## The look keys held now, as -1/0/+1 per axis.
func keys() -> Vector2:
	if key_actions.size() < 4:
		return Vector2.ZERO
	return Vector2(
		action_key_strength(key_actions[1]) - action_key_strength(key_actions[0]),
		action_key_strength(key_actions[3]) - action_key_strength(key_actions[2]))


## The push furthest from centre of `raws`, shaped (see shape()).
static func strongest(raws: Array[Vector2], dead: float, power: float) -> Vector2:
	var push := Vector2.ZERO
	for raw in raws:
		if raw.length() > push.length():
			push = raw
	return shape(push, dead, power)


## A raw stick reading with a radial deadzone and a response curve: zero up
## to `dead`, then (rescaled reach)^`power` along the same direction.
static func shape(raw: Vector2, dead: float, power: float) -> Vector2:
	var reach := raw.length()
	if reach <= dead or reach <= 0.0:
		return Vector2.ZERO
	var amount := minf((reach - dead) / maxf(1.0 - dead, 0.0001), 1.0)
	return raw / reach * pow(amount, maxf(power, 0.01))


## How far the pad `device` pushes `action`, 0..1: the furthest of its stick or
## trigger directions and its buttons. Its key and mouse events don't count.
static func action_pad_strength(action: StringName, device: int) -> float:
	if not InputMap.has_action(action):
		return 0.0
	var most := 0.0
	for event in InputMap.action_get_events(action):
		if event.device >= 0 and event.device != device:
			continue
		if event is InputEventJoypadMotion:
			var motion := event as InputEventJoypadMotion
			var reach := Input.get_joy_axis(device, motion.axis) * signf(motion.axis_value)
			most = maxf(most, clampf(reach, 0.0, 1.0))
		elif event is InputEventJoypadButton and Input.is_joy_button_pressed(device, (event as InputEventJoypadButton).button_index):
			most = 1.0
	return most


## 1 while one of `action`'s keys is held, else 0. Only its keyboard events
## count, by physical key or by keycode.
static func action_key_strength(action: StringName) -> float:
	if not InputMap.has_action(action):
		return 0.0
	for event in InputMap.action_get_events(action):
		var key_event := event as InputEventKey
		if key_event == null:
			continue
		if key_event.physical_keycode != KEY_NONE and Input.is_physical_key_pressed(key_event.physical_keycode):
			return 1.0
		if key_event.keycode != KEY_NONE and Input.is_key_pressed(key_event.keycode):
			return 1.0
	return 0.0
