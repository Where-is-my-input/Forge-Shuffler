class_name WimiFadingOverlay
extends ColorRect
## A full-screen shader overlay that eases in and out on its own.
##
## Set `active` (or call set_active()) and the overlay fades its shader's
## `strength_parameter` toward 1 or 0 at `fade_speed` per second, and hides
## itself at 0 so it costs nothing while there is nothing to show. It fills
## its parent and ignores the mouse.
##
##   var water := WimiFadingOverlay.new()
##   water.shader = preload("res://addons/wimi_shaders/underwater.gdshader")
##   hud.add_child(water)
##   water.active = camera_is_under_water

## The shader to draw (a canvas_item shader with a 0..1 strength uniform).
@export var shader: Shader:
	set(value):
		shader = value
		_ensure_material()
## Whether the effect should be showing; it eases there.
@export var active: bool = false
## Full strengths per second.
@export var fade_speed: float = 4.0
## The shader uniform eased between 0 and 1.
@export var strength_parameter: StringName = &"strength"

## The current eased strength (0..1).
var strength: float = 0.0

var _flash: Tween = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_ensure_material()
	_push()


func set_active(value: bool) -> void:
	active = value


## One flash: up to `peak` (0..1) in `rise_seconds`, then back to where `active`
## leaves it in `fade_seconds`. On top of another it only goes up from where it
## is, never down first. Strength per hit is the game's: a bigger hit, a higher peak.
func flash(peak: float, rise_seconds: float = 0.08, fade_seconds: float = 0.36) -> void:
	_end_flash()
	_flash = create_tween()
	_flash.tween_method(_set_strength, strength, maxf(clampf(peak, 0.0, 1.0), strength), rise_seconds)
	_flash.tween_method(_set_strength, maxf(clampf(peak, 0.0, 1.0), strength), 1.0 if active else 0.0, fade_seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Whether a flash() is still showing.
func is_flashing() -> bool:
	return _flash != null and _flash.is_running()


## Jumps straight to `value` (0..1) without easing, over any flash.
func snap_to(value: float) -> void:
	_end_flash()
	_set_strength(clampf(value, 0.0, 1.0))


func _process(delta: float) -> void:
	if is_flashing():
		return
	var goal := 1.0 if active else 0.0
	if is_equal_approx(strength, goal) and visible == (strength > 0.0):
		return
	strength = move_toward(strength, goal, fade_speed * delta)
	_push()


func _set_strength(value: float) -> void:
	strength = value
	_push()


func _end_flash() -> void:
	if _flash != null:
		_flash.kill()
		_flash = null


func _push() -> void:
	visible = strength > 0.0
	var shader_material := material as ShaderMaterial
	if shader_material != null:
		shader_material.set_shader_parameter(strength_parameter, strength)


func _ensure_material() -> void:
	if shader == null:
		return
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		shader_material = ShaderMaterial.new()
		material = shader_material
	shader_material.shader = shader
