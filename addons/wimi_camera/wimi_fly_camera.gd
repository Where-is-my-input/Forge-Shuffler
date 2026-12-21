class_name WimiFlyCamera
extends Camera3D
## Free-flight debug / inspection camera.
##
## Hold `look_button` (left mouse by default) to look around, move with the
## fly actions (WASD, Space / Ctrl for up and down, Shift to go fast). The
## mouse is captured only while the button is held, so the cursor stays
## usable the rest of the time. Horizontal movement follows the view; up and
## down stay world-vertical. It only reacts while it is the current camera.
##
## The action names are exported. With `register_actions` on, any of them
## missing from the InputMap is added on _ready with the default keys (see
## DEFAULT_KEYS), so the camera works in a project that defines none.

## Default physical keys for each action role, used by add_default_actions().
const DEFAULT_KEYS: Dictionary = {
	"forward": KEY_W,
	"back": KEY_S,
	"left": KEY_A,
	"right": KEY_D,
	"up": KEY_SPACE,
	"down": KEY_CTRL,
	"fast": KEY_SHIFT,
}

@export var speed: float = 14.0
@export var fast_multiplier: float = 4.0
@export var mouse_sensitivity: float = 0.0025
## Stops the camera flipping over the top.
@export_range(1.0, 89.9) var max_pitch_deg: float = 89.0
## The mouse button held to look around.
@export var look_button: MouseButton = MOUSE_BUTTON_LEFT

@export_group("Actions")
@export var action_forward: StringName = &"wimi_fly_forward"
@export var action_back: StringName = &"wimi_fly_back"
@export var action_left: StringName = &"wimi_fly_left"
@export var action_right: StringName = &"wimi_fly_right"
@export var action_up: StringName = &"wimi_fly_up"
@export var action_down: StringName = &"wimi_fly_down"
@export var action_fast: StringName = &"wimi_fly_fast"
## Add missing actions to the InputMap on _ready (see DEFAULT_KEYS).
@export var register_actions: bool = true

var _yaw: float = 0.0
var _pitch: float = 0.0
var _looking: bool = false


func _ready() -> void:
	_yaw = rotation.y
	_pitch = rotation.x
	if register_actions:
		add_default_actions()


## Adds each fly action missing from the InputMap, bound to its default key.
## Actions that already exist are left alone.
func add_default_actions() -> void:
	var roles := {
		"forward": action_forward, "back": action_back, "left": action_left, "right": action_right,
		"up": action_up, "down": action_down, "fast": action_fast,
	}
	for role: String in roles:
		var action: StringName = roles[role]
		if action == &"" or InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var key := InputEventKey.new()
		var code: Key = DEFAULT_KEYS[role]
		key.physical_keycode = code
		InputMap.action_add_event(action, key)


func _unhandled_input(event: InputEvent) -> void:
	if not current:
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == look_button:
		_looking = button.pressed
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _looking else Input.MOUSE_MODE_VISIBLE
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _looking:
		look(motion.relative)


## Turns the view by a mouse movement of `relative` pixels.
func look(relative: Vector2) -> void:
	var limit := deg_to_rad(max_pitch_deg)
	_yaw -= relative.x * mouse_sensitivity
	_pitch = clampf(_pitch - relative.y * mouse_sensitivity, -limit, limit)
	rotation = Vector3(_pitch, _yaw, 0.0)


func _process(delta: float) -> void:
	if not current:
		return
	fly(delta)


## Moves the camera by one frame of the fly actions' input.
func fly(delta: float) -> void:
	var direction := Vector3(
		_strength(action_right) - _strength(action_left),
		0.0,
		_strength(action_back) - _strength(action_forward))
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	var vertical := _strength(action_up) - _strength(action_down)
	var move_speed := speed
	if action_fast != &"" and InputMap.has_action(action_fast) and Input.is_action_pressed(action_fast):
		move_speed *= fast_multiplier
	translate(direction * move_speed * delta)
	global_position += Vector3.UP * vertical * move_speed * delta


## Lets go of the mouse (call before opening a menu).
func release_mouse() -> void:
	_looking = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _strength(action: StringName) -> float:
	if action == &"" or not InputMap.has_action(action):
		return 0.0
	return Input.get_action_strength(action)
