class_name WimiOrbitCamera
extends Camera3D
## RTS-style overview camera: orthographic, orbiting a focus point on the
## ground of a rectangular play area (x/z).
##
## - show_overview(): fit the whole area at the current yaw and pitch.
## - follow(node): keep a Node3D in the middle, at `play_size`.
## - pan_to(point) and the pan actions (arrows by default): move the focus,
##   kept inside `area`, at a speed that scales with the zoom.
## - zoom_by(amount) and the mouse wheel: change `size` within min/max_size.
## - hold `orbit_button` (middle mouse) and drag to orbit (yaw, and pitch
##   within min/max_pitch_deg).
## - ground_at(screen_point): the ground point under the cursor, ray-marched
##   against `height_at` (a Callable, Vector2 -> float) and refined by
##   bisection, so picking works on hilly terrain. Without `height_at` the
##   ground is the plane y = 0.
##
## The focus eases toward its target with frame-rate independent smoothing.
## Input only applies while this is the current camera.

## The play area on the ground (x, z).
@export var area: Rect2 = Rect2(-20.0, -20.0, 40.0, 40.0)
## How far the camera sits from its focus (it is orthographic: this only
## sets what the near/far planes can see).
@export var distance: float = 27.2
## The size used by follow().
@export var play_size: float = 18.0
@export var min_size: float = 8.0
@export var max_size: float = 40.0
## pan_to() zooms in to at most this size.
@export var pan_size_cap: float = 24.0
## Extra room around the area in show_overview().
@export var overview_margin: float = 1.28
@export var yaw_degrees: float = 0.0
@export var pitch_degrees: float = 50.0
@export var min_pitch_deg: float = 35.0
@export var max_pitch_deg: float = 75.0
## Radians of yaw / pitch per pixel of orbit drag.
@export var orbit_sensitivity: Vector2 = Vector2(0.006, 0.004)
@export var orbit_button: MouseButton = MOUSE_BUTTON_MIDDLE
## How quickly the focus catches up with its target (1/s).
@export var follow_rate: float = 8.0
## Pan speed, in screen heights (sizes) per second.
@export var pan_speed: float = 0.85
## Size change per mouse-wheel notch; 0 turns wheel zoom off.
@export var wheel_zoom_step: float = 2.0

@export_group("Actions")
## Pan actions; an empty name (or one missing from the InputMap) is ignored.
@export var action_pan_left: StringName = &"ui_left"
@export var action_pan_right: StringName = &"ui_right"
@export var action_pan_up: StringName = &"ui_up"
@export var action_pan_down: StringName = &"ui_down"

@export_group("Ground picking")
## The terrain's height range: the ray march only searches between these.
@export var ground_min_height: float = -3.0
@export var ground_max_height: float = 14.0
## Ray-march step (world units) and bisection iterations after the first hit.
@export var march_step: float = 1.0
@export var refine_steps: int = 12

## func(point: Vector2) -> float: ground height at x/z. Unset = flat y = 0.
var height_at: Callable
## The node follow() keeps centred (null when panning or in overview).
var follow_target: Node3D
## Where the camera looks now.
var focus: Vector3 = Vector3.ZERO
## Where the focus is heading while not following (x, z).
var pan_target: Vector2 = Vector2.ZERO
## True after show_overview() until something else moves the view.
var overview: bool = false
## True while the orbit button is held.
var rotating: bool = false


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	pan_target = area.get_center()
	focus = Vector3(pan_target.x, elevation(pan_target), pan_target.y)
	place()


func _process(delta: float) -> void:
	if current and not rotating and not _typing():
		var direction := Vector2(_strength(action_pan_right) - _strength(action_pan_left),
			_strength(action_pan_down) - _strength(action_pan_up))
		if direction.length_squared() > 0.0:
			pan(direction, delta)
	update_focus(delta)


## Fits the whole area at the current yaw and pitch, centred.
func show_overview() -> void:
	follow_target = null
	pan_target = area.get_center()
	overview = true
	fit_overview()
	focus = Vector3(pan_target.x, elevation(pan_target), pan_target.y)
	place()


## Keeps `node` centred at play_size.
func follow(node: Node3D) -> void:
	follow_target = node
	overview = false
	size = play_size


## Moves the focus to `point` (x, z), kept inside the area.
func pan_to(point: Vector2) -> void:
	follow_target = null
	overview = false
	pan_target = _clamp_to_area(point)
	size = minf(size, pan_size_cap)


## Pans along screen `direction` (x right, y down; keyboard style) for
## `delta` seconds. Stops following.
func pan(direction: Vector2, delta: float) -> void:
	if follow_target != null:
		pan_target = Vector2(focus.x, focus.z)
	follow_target = null
	overview = false
	var step := direction.normalized().rotated(-deg_to_rad(yaw_degrees)) * delta * size * pan_speed
	pan_target = _clamp_to_area(pan_target + step)


## Changes the size by `amount` (positive zooms out), within min/max_size.
func zoom_by(amount: float) -> void:
	overview = false
	size = clampf(size + amount, min_size, max_size)


## Orbits by a mouse drag of `relative` pixels.
func rotate_by(relative: Vector2) -> void:
	yaw_degrees = wrapf(yaw_degrees - rad_to_deg(relative.x * orbit_sensitivity.x), -180.0, 180.0)
	pitch_degrees = clampf(pitch_degrees + rad_to_deg(relative.y * orbit_sensitivity.y), min_pitch_deg, max_pitch_deg)
	if overview:
		fit_overview()
	place()


## Sets the size that shows the whole area at the current yaw and pitch.
func fit_overview() -> void:
	var yaw := deg_to_rad(yaw_degrees)
	var half := area.size * 0.5
	var aspect := _viewport_size().aspect()
	var width := 2.0 * (absf(cos(yaw)) * half.x + absf(sin(yaw)) * half.y)
	var depth := 2.0 * (absf(sin(yaw)) * half.x + absf(cos(yaw)) * half.y)
	size = maxf(width / maxf(aspect, 1.0), depth * sin(deg_to_rad(pitch_degrees))) * overview_margin


## Eases the focus toward the followed node or the pan target, then places
## the camera.
func update_focus(delta: float) -> void:
	var goal := pan_target
	if follow_target != null and is_instance_valid(follow_target):
		goal = Vector2(follow_target.global_position.x, follow_target.global_position.z)
	var target := Vector3(goal.x, elevation(goal), goal.y)
	focus = focus.lerp(target, 1.0 - exp(-follow_rate * maxf(delta, 0.0)))
	place()


## Puts the camera `distance` from the focus at the current yaw and pitch,
## looking at it.
func place() -> void:
	var yaw := deg_to_rad(yaw_degrees)
	var pitch := deg_to_rad(pitch_degrees)
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	var eye := focus + offset
	var basis_now := Basis.looking_at(focus - eye, Vector3.UP)
	if is_inside_tree():
		global_transform = Transform3D(basis_now, eye)
	else:
		transform = Transform3D(basis_now, eye)


## Ground height at `point` (x, z): height_at's answer, or 0.
func elevation(point: Vector2) -> float:
	if height_at.is_valid():
		var value: float = height_at.call(point)
		return value
	return 0.0


## The ground point (x, z) under `screen_point` (viewport pixels), or
## Vector2(INF, INF) when the ray runs parallel to the ground.
func ground_at(screen_point: Vector2) -> Vector2:
	var origin := project_ray_origin(screen_point)
	var direction := project_ray_normal(screen_point)
	if absf(direction.y) < 0.001:
		return Vector2(INF, INF)
	if height_at.is_valid():
		# March only through the terrain's height range, then refine the
		# first step that went under the ground.
		var previous := maxf(0.0, (ground_max_height - origin.y) / direction.y)
		var end := (ground_min_height - origin.y) / direction.y
		var travelled := previous
		var step := maxf(march_step, 0.01)
		while travelled <= end + step:
			var sample := origin + direction * travelled
			if sample.y <= elevation(Vector2(sample.x, sample.z)):
				var low := previous
				var high := travelled
				for i in refine_steps:
					var middle := (low + high) * 0.5
					var probe := origin + direction * middle
					if probe.y > elevation(Vector2(probe.x, probe.z)):
						low = middle
					else:
						high = middle
				var hit := origin + direction * high
				return Vector2(hit.x, hit.z)
			previous = travelled
			travelled += step
	var flat := origin + direction * (-origin.y / direction.y)
	return Vector2(flat.x, flat.z)


## ground_at() as a 3D point on the ground (INF when there is none).
func ground_point(screen_point: Vector2) -> Vector3:
	var point := ground_at(screen_point)
	if is_inf(point.x):
		return Vector3(INF, INF, INF)
	return Vector3(point.x, elevation(point), point.y)


func _unhandled_input(event: InputEvent) -> void:
	if not current:
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == orbit_button:
		rotating = true
		get_viewport().set_input_as_handled()
	elif wheel_zoom_step > 0.0 and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var notches := button.factor if button.factor > 0.0 else 1.0
		zoom_by(wheel_zoom_step * notches * (-1.0 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))
		get_viewport().set_input_as_handled()


# Release and drag go through _input so a GUI under the cursor cannot keep the
# orbit stuck on.
func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == orbit_button and not button.pressed:
		rotating = false
	var motion := event as InputEventMouseMotion
	if rotating and motion != null:
		rotate_by(motion.relative)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		rotating = false


func _clamp_to_area(point: Vector2) -> Vector2:
	return point.clamp(area.position, area.end)


func _typing() -> bool:
	var viewport := get_viewport()
	if viewport == null:
		return false
	var owner_control := viewport.gui_get_focus_owner()
	return (owner_control is LineEdit or owner_control is TextEdit) and owner_control.is_visible_in_tree()


func _strength(action: StringName) -> float:
	if action == &"" or not InputMap.has_action(action):
		return 0.0
	return Input.get_action_strength(action)


func _viewport_size() -> Vector2:
	var viewport := get_viewport()
	var rect_size := viewport.get_visible_rect().size if viewport != null else Vector2(16.0, 9.0)
	return Vector2(maxf(rect_size.x, 1.0), maxf(rect_size.y, 1.0))
