extends Control
## WimiInputEvents and WimiLookInput live: press anything to see its name in
## each pad style, its column and its plain-data form; push the right stick
## (or I/J/K/L) to see the shaped look vector. The demo's look actions are
## removed again on exit.

const LOOK_ACTIONS := {
	"demo_look_left": [KEY_J], "demo_look_right": [KEY_L],
	"demo_look_up": [KEY_I], "demo_look_down": [KEY_K],
}

var _look := WimiLookInput.new()
var _last: Label
var _pads: Label
var _vector: Label
var _dot: ColorRect
var _before: Dictionary


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_before = WimiInputActions.snapshot(LOOK_ACTIONS.keys())
	WimiInputActions.register(LOOK_ACTIONS)
	_look.key_actions = [&"demo_look_left", &"demo_look_right", &"demo_look_up", &"demo_look_down"]
	var column := VBoxContainer.new()
	column.position = Vector2(24, 56)
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	_last = Label.new()
	_last.text = "Press a key, a mouse button or a pad button."
	column.add_child(_last)
	_pads = Label.new()
	column.add_child(_pads)
	_vector = Label.new()
	column.add_child(_vector)
	var field := ColorRect.new()
	field.color = Color(0.15, 0.15, 0.18)
	field.custom_minimum_size = Vector2(160, 160)
	column.add_child(field)
	_dot = ColorRect.new()
	_dot.color = Color(0.9, 0.7, 0.3)
	_dot.size = Vector2(10, 10)
	field.add_child(_dot)
	Input.joy_connection_changed.connect(func(_device: int, _connected: bool) -> void: _show_pads())
	_show_pads()


func _exit_tree() -> void:
	WimiInputActions.restore(_before)


func _input(event: InputEvent) -> void:
	var data := WimiInputEvents.to_dict(event)
	if data.is_empty() or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) < 0.5:
		return
	_last.text = "Both: %s\nXbox: %s\nPlayStation: %s\nColumn: %s\nPlain data: %s" % [
		WimiInputEvents.label(event),
		WimiInputEvents.label(event, WimiInputEvents.PadStyle.XBOX),
		WimiInputEvents.label(event, WimiInputEvents.PadStyle.PLAYSTATION),
		WimiInputEvents.Slot.keys()[WimiInputEvents.slot_of(event)],
		JSON.stringify(data)]


func _process(_delta: float) -> void:
	var look := _look.get_vector()
	_vector.text = "Look (right stick or I/J/K/L): (%.2f, %.2f)" % [look.x, look.y]
	_dot.position = Vector2(75, 75) + look * 75.0


func _show_pads() -> void:
	var lines := PackedStringArray()
	for pad in WimiInputEvents.connected_pads():
		lines.append("Pad %d: %s (%s)" % [pad["device"], pad["name"], WimiInputEvents.PadStyle.keys()[pad["style"]]])
	_pads.text = "No pads connected." if lines.is_empty() else "\n".join(lines)
