class_name WimiChaseCamera
extends Camera3D
## Third-person chase camera: follows a target Node3D from behind with
## frame-rate independent smoothing, and lets the player orbit and zoom.
##
## - Runs in _process and reads the target's interpolated transform, so it
##   stays smooth with physics interpolation on, above and below 60 Hz.
## - Hold `orbit_button` (left mouse) to orbit around the target, or turn
##   `mouse_look` on for captured-cursor free look. The orbit is kept relative
##   to the target, so it turns with it, until reset_view() (middle mouse or
##   `action_reset`) eases it back behind. With `recenter_when_idle` it swings
##   back by itself once the mouse has been still for a while.
## - A gamepad's right stick orbits too (`pad_look`).
## - The mouse wheel zooms (distance and height scale together).
## - With `world_collision_mask` set, a ray from the target keeps the camera
##   out of walls and ground.
## - A RigidBody3D / CharacterBody3D target pulls the camera back as it
##   speeds up (`speed_pullback`).

@export var target: Node3D:
	set(value):
		target = value
		if target != null and is_inside_tree():
			snap()
## Distance behind and height above the target, in metres (at zoom 1).
@export var distance: float = 12.0
@export var height: float = 4.5
## Metres ahead of the target that the camera aims at.
@export var look_ahead: float = 6.0
## Seconds to close most of the gap. Lower is snappier.
@export var position_smoothing: float = 0.18
@export var rotation_smoothing: float = 0.12
## Metres of pull-back per m/s of target speed, and the most it pulls back.
@export var speed_pullback: float = 0.06
@export var max_pullback: float = 5.0

@export_group("Orbit")
@export var orbit_button: MouseButton = MOUSE_BUTTON_LEFT
@export var look_sensitivity: float = 0.0025
## Up looks down and down looks up, for the mouse and the stick alike.
@export var invert_look: bool = false
@export var max_look_pitch_deg: float = 50.0
## Captured-cursor free look while this camera is current.
@export var mouse_look: bool = false
## The right stick orbits while this camera is current.
@export var pad_look: bool = true
@export var pad_look_speed_deg: float = 140.0
@export var pad_deadzone: float = 0.2
## Seconds for the orbit to close most of the way back behind.
@export var look_recenter_smoothing: float = 0.25
@export var recenter_when_idle: bool = false
@export var recenter_delay: float = 1.5
## Optional InputMap action that calls reset_view().
@export var action_reset: StringName = &""

@export_group("Zoom")
@export var zoom: float = 1.0
@export var min_zoom: float = 0.45
@export var max_zoom: float = 2.5
## What one wheel notch multiplies the zoom by.
@export var zoom_step: float = 1.1

@export_group("Collision")
## Physics layers the camera may not pass through (0 = no check).
@export_flags_3d_physics var world_collision_mask: int = 0
## Height above the target's origin the anti-clip ray starts from.
@export var clip_pivot_height: float = 1.5
## Gap kept between the camera and what it would have gone through.
@export var clip_margin: float = 0.4

var _look_point: Vector3 = Vector3.ZERO
var _looking: bool = false
var _orbit_yaw: float = 0.0
var _orbit_pitch: float = 0.0
var _idle_time: float = 0.0
var _resetting: bool = false
var _was_current: bool = false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if target != null:
		snap()


## The orbit, in radians: yaw about world up, pitch about the camera's right.
func get_orbit() -> Vector2:
	return Vector2(_orbit_yaw, _orbit_pitch)


func set_orbit(yaw: float, pitch: float) -> void:
	var limit := deg_to_rad(max_look_pitch_deg)
	_orbit_yaw = wrapf(yaw, -PI, PI)
	_orbit_pitch = clampf(pitch, -limit, limit)
	_resetting = false
	_idle_time = 0.0


## Eases the orbit back behind the target.
func reset_view() -> void:
	_resetting = true


## Multiplies the zoom by `factor`, within min_zoom..max_zoom.
func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, min_zoom, max_zoom)


## Lets go of the mouse (call before opening a menu).
func release_mouse() -> void:
	_looking = false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Puts the camera straight where it belongs, no smoothing.
func snap() -> void:
	if target == null:
		return
	var drawn := _target_transform()
	var forward := _orbit_forward(drawn.basis)
	global_position = _clear_of_world(drawn.origin, _orbit_position(drawn.origin, forward, 0.0))
	_look_point = drawn.origin + forward * look_ahead
	_look_at_point()


func _unhandled_input(event: InputEvent) -> void:
	if not current:
		return
	if action_reset != &"" and InputMap.has_action(action_reset) and event.is_action_pressed(action_reset):
		reset_view()
		return
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index == orbit_button:
			_looking = button.pressed
		elif button.button_index == MOUSE_BUTTON_MIDDLE and button.pressed:
			reset_view()
		elif button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			# A touchpad scrolls in fractions of a notch.
			var step := pow(zoom_step, button.factor if button.factor > 0.0 else 1.0)
			zoom_by(1.0 / step if button.button_index == MOUSE_BUTTON_WHEEL_UP else step)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and (_looking or mouse_look):
		orbit_by(motion.relative)


## Orbits by a mouse movement of `relative` pixels.
func orbit_by(relative: Vector2) -> void:
	set_orbit(_orbit_yaw - relative.x * look_sensitivity, _orbit_pitch - relative.y * look_sensitivity * (-1.0 if invert_look else 1.0))


func _exit_tree() -> void:
	if current:
		release_mouse()


func _process(delta: float) -> void:
	if _was_current and not current:
		release_mouse()
	_was_current = current
	if current and (mouse_look or _looking):
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif current and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not mouse_look:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if current and not mouse_look and _looking and not Input.is_mouse_button_pressed(orbit_button):
		_looking = false
	if target == null or not is_instance_valid(target):
		return
	follow(delta)


## Moves one frame of `delta` seconds toward the target (called by
## _process; call it yourself to drive the camera manually).
func follow(delta: float) -> void:
	_idle_time += delta
	var stick := _right_stick() if current and pad_look else Vector2.ZERO
	if stick != Vector2.ZERO:
		var turn := deg_to_rad(pad_look_speed_deg) * delta
		set_orbit(_orbit_yaw + stick.x * turn, _orbit_pitch + stick.y * turn * (-1.0 if invert_look else 1.0))
	if _resetting or (recenter_when_idle and not _looking and _idle_time >= recenter_delay):
		var recenter := 1.0 - exp(-delta / maxf(0.001, look_recenter_smoothing))
		_orbit_yaw = lerp_angle(_orbit_yaw, 0.0, recenter)
		_orbit_pitch = lerpf(_orbit_pitch, 0.0, recenter)
		if absf(_orbit_yaw) < 0.001 and absf(_orbit_pitch) < 0.001:
			_orbit_yaw = 0.0
			_orbit_pitch = 0.0
			_resetting = false
	var drawn := _target_transform()
	var forward := _orbit_forward(drawn.basis)
	var pullback := minf(_target_speed() * speed_pullback, max_pullback)
	var desired := _orbit_position(drawn.origin, forward, pullback)
	var position_weight := 1.0 - exp(-delta / maxf(0.001, position_smoothing))
	var rotation_weight := 1.0 - exp(-delta / maxf(0.001, rotation_smoothing))
	global_position = _clear_of_world(drawn.origin, global_position.lerp(desired, position_weight))
	_look_point = _look_point.lerp(drawn.origin + forward * look_ahead, rotation_weight)
	_look_at_point()


## The target's forward (-Z) turned by the orbit: yawed about world up, then
## pitched about its own right, so dragging up and down means the same on
## either side of the target.
func _orbit_forward(target_basis: Basis) -> Vector3:
	var forward := -target_basis.z
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	if _orbit_yaw != 0.0:
		forward = forward.rotated(Vector3.UP, _orbit_yaw)
	if _orbit_pitch != 0.0:
		var right := forward.cross(Vector3.UP).normalized()
		if not right.is_zero_approx():
			forward = forward.rotated(right, _orbit_pitch)
	return forward


func _orbit_position(origin: Vector3, forward: Vector3, pullback: float) -> Vector3:
	return origin - forward * (distance * zoom + pullback) + Vector3.UP * height * zoom


## Pulls `point` in toward the target when world geometry sits between them.
func _clear_of_world(target_origin: Vector3, point: Vector3) -> Vector3:
	if world_collision_mask == 0 or not is_inside_tree():
		return point
	var pivot := target_origin + Vector3.UP * clip_pivot_height
	var reach := pivot.distance_to(point)
	if reach < 0.001:
		return point
	var direction := (point - pivot) / reach
	var query := PhysicsRayQueryParameters3D.create(pivot, point + direction * clip_margin, world_collision_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return point
	var hit_point: Vector3 = hit["position"]
	var along := pivot.distance_to(hit_point) - clip_margin
	return pivot + direction * clampf(along, 0.0, reach)


func _look_at_point() -> void:
	if _look_point.distance_squared_to(global_position) < 0.0001:
		return
	var up := Vector3.UP
	if absf((_look_point - global_position).normalized().dot(up)) > 0.999:
		up = Vector3.FORWARD
	if is_inside_tree():
		look_at(_look_point, up)


func _target_transform() -> Transform3D:
	if target.is_inside_tree():
		return target.get_global_transform_interpolated()
	return target.transform


func _target_speed() -> float:
	var body := target as RigidBody3D
	if body != null:
		return body.linear_velocity.length()
	var character := target as CharacterBody3D
	if character != null:
		return character.velocity.length()
	return 0.0


## The strongest right stick among connected pads, past the deadzone.
func _right_stick() -> Vector2:
	var best := Vector2.ZERO
	for device in Input.get_connected_joypads():
		var stick := Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
		if stick.length() > best.length():
			best = stick
	if best.length() < pad_deadzone:
		return Vector2.ZERO
	# Stick up looks up, as the mouse does.
	return Vector2(-best.x, -best.y)
