extends RefCounted
## Pretend controllers for WimiWheelInput: plug, unplug, move an axis. An axis
## nobody moved reads 0, as a real one that hasn't been reported yet. Keep it in
## a variable while the wheel is in use: a Callable doesn't keep it alive.

const G29 := {"name": "Logitech G29 Driving Force Racing Wheel", "guid": "030000006d0400004fc2000000006801"}
const PEDALS := {"name": "Test Pedals", "guid": "0300000011110000222200000000aaaa"}
const PAD := {"name": "Test Gamepad", "guid": "030000005e0400008e02000000007801"}
const BOARD := {"name": "Arduino Leonardo", "guid": "03000000412300003680000000000000"}

var list: Array[Dictionary] = []
var _axes: Dictionary[Vector2i, float] = {}


## A wheel input that sees these devices and nothing else. Not refreshed yet.
func wheel_input() -> WimiWheelInput:
	var input := WimiWheelInput.new()
	input.devices = listed
	input.read_axis = read
	return input


func plug(device: int, kind: Dictionary) -> void:
	unplug(device)
	list.append({"device": device, "name": kind["name"], "guid": kind["guid"]})


func unplug(device: int) -> void:
	for i in range(list.size() - 1, -1, -1):
		var plugged: int = list[i]["device"]
		if plugged == device:
			list.remove_at(i)
	for key: Vector2i in _axes.keys():
		if key.x == device:
			_axes.erase(key)


func listed() -> Array[Dictionary]:
	return list


func read(device: int, axis: int) -> float:
	return _axes.get(Vector2i(device, axis), 0.0)


func move(device: int, axis: int, value: float) -> void:
	_axes[Vector2i(device, axis)] = value


## Moves an axis through `values` and hands each to `input`, as events would be.
func play(input: WimiWheelInput, device: int, axis: int, values: Array[float]) -> void:
	for value in values:
		move(device, axis, value)
		input.feed_axis(device, axis, value)
