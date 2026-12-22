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
		raws.append(Vector2(Input.get_joy_axis(device, x_axis), Input.get_joy_axis(device, y_axis)))
	return strongest(raws, deadzone, curve)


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
