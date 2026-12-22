class_name WimiCameraShake
extends Node
## Camera shake and FOV punch for big moments (a goal, a hit, a crash).
##
## shake(strength) jitters the camera's offset and decays on its own;
## punch(strength) shakes and also kicks a Camera3D's field of view in and
## eases it back. Works on a Camera3D (h_offset / v_offset, fov) or a Camera2D
## (offset, added on top of whatever else sets it). With no `camera` set it
## uses the viewport's current 3D camera, else its current 2D camera.
##
## It goes by the game clock: with Engine.time_scale 0 the camera is at rest, and
## what is left of the shake goes on once the clock runs again.
##
## `strength_scale` multiplies everything: feed it a comfort setting (see
## WimiComfortOptions.shake in wimi_accessibility) so players can turn shake
## down or off.

## The camera to shake; empty = the viewport's current camera.
@export var camera: Node
## Offset at strength 1: world units on a Camera3D, pixels on a Camera2D.
@export var max_offset_3d: float = 0.14
@export var max_offset_2d: float = 12.0
## Strength lost per second.
@export var decay: float = 2.0
## Degrees the FOV narrows at strength 1, and the kick's in/out times.
@export var fov_punch_degrees: float = 8.0
@export var fov_in_time: float = 0.07
@export var fov_out_time: float = 0.55
## A new FOV punch is ignored this long after the last one started.
@export var fov_cooldown: float = 0.7
## Multiplies every shake and punch (0 turns them off).
@export_range(0.0, 1.0) var strength_scale: float = 1.0

## Current shake strength (0 = still).
var trauma: float = 0.0

var _rng := RandomNumberGenerator.new()
var _applied_2d: Vector2 = Vector2.ZERO
var _fov_busy_until: float = 0.0
var _fov_tween: Tween
var _fov_base: float = 0.0
var _fov_camera: Camera3D


func _ready() -> void:
	_rng.randomize()


## Starts (or tops up) a shake of `strength` (1 = a big hit).
func shake(strength: float = 1.0) -> void:
	trauma = maxf(trauma, strength * strength_scale)


## shake() plus a quick FOV kick on a Camera3D.
func punch(strength: float = 1.0) -> void:
	shake(strength)
	var cam := _current_camera() as Camera3D
	var now := Time.get_ticks_msec() / 1000.0
	if cam == null or now < _fov_busy_until or strength * strength_scale <= 0.0:
		return
	_fov_busy_until = now + fov_cooldown
	if _fov_tween != null and _fov_tween.is_valid():
		_fov_tween.kill()
		if _fov_camera != null and is_instance_valid(_fov_camera):
			_fov_camera.fov = _fov_base
	_fov_camera = cam
	_fov_base = cam.fov
	_fov_tween = create_tween()
	_fov_tween.tween_property(cam, "fov", _fov_base - fov_punch_degrees * strength * strength_scale, fov_in_time)
	_fov_tween.tween_property(cam, "fov", _fov_base, fov_out_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Ends any shake and FOV kick at once and puts the camera back.
func stop() -> void:
	trauma = 0.0
	if _fov_tween != null and _fov_tween.is_valid():
		_fov_tween.kill()
		if _fov_camera != null and is_instance_valid(_fov_camera):
			_fov_camera.fov = _fov_base
	_apply(Vector2.ZERO)


## Seeds the jitter, for repeatable tests and replays.
func set_seed(value: int) -> void:
	_rng.seed = value


func _process(delta: float) -> void:
	if trauma <= 0.0:
		return
	# The clock is stopped (time_scale 0): nothing would ever fade. At rest, not
	# at the last offset, which would leave the view crooked behind a pause menu.
	if delta <= 0.0:
		_apply(Vector2.ZERO)
		return
	trauma = move_toward(trauma, 0.0, delta * decay)
	if trauma <= 0.0:
		_apply(Vector2.ZERO)
		return
	_apply(Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * trauma)


func _apply(unit_offset: Vector2) -> void:
	var cam := _current_camera()
	var cam_3d := cam as Camera3D
	if cam_3d != null:
		cam_3d.h_offset = unit_offset.x * max_offset_3d
		cam_3d.v_offset = unit_offset.y * max_offset_3d
		return
	var cam_2d := cam as Camera2D
	if cam_2d != null:
		var next := unit_offset * max_offset_2d
		cam_2d.offset += next - _applied_2d
		_applied_2d = next


func _current_camera() -> Node:
	if camera != null and is_instance_valid(camera):
		return camera
	var viewport := get_viewport()
	if viewport == null:
		return null
	var cam_3d := viewport.get_camera_3d()
	if cam_3d != null:
		return cam_3d
	return viewport.get_camera_2d()
