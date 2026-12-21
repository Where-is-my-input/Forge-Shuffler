class_name WimiWaitingCue
extends Control
## A sign of life while the game waits (loading, a host, a server): a ring
## with a bright comet running round it and, in the middle, how long the wait
## has been - so a screen with nothing else to change for half a minute is
## plainly not a frozen game.
##
## It moves from _process by the frame's own delta and reads its clock from
## the system's, never a Tween, which can be stalled or killed elsewhere: a
## busy frame costs a lurch and no more. It costs nothing while hidden.

## Whole seconds waited, once per change.
signal second_changed(seconds: int)

## Turns of the comet a second.
@export var turns_per_second: float = 0.85
## Thickness of the ring.
@export var ring_width: float = 8.0
## How much of the ring the comet's tail covers (radians), in how many steps
## of fading brightness.
@export var comet_sweep: float = TAU * 0.45
@export var comet_steps: int = 16
@export var track_color: Color = Color(1, 1, 1, 0.12)
@export var comet_color: Color = Color(0.31, 0.82, 0.77, 1)
## The disc inside the ring. Transparent: none.
@export var hub_color: Color = Color(0, 0, 0, 0.25)
## The disc's radius as a share of the ring's: 0.5 a hub half as wide.
## 0: out to the ring.
@export_range(0.0, 1.0, 0.01) var hub_size: float = 0.0
## Dots turning on the hub (0: none), and their colour.
@export var spokes: int = 0
@export var spoke_color: Color = Color(1, 1, 1, 0.6)
## How far out the dots turn, as a share of the ring's radius.
@export_range(0.0, 1.0, 0.01) var spoke_orbit: float = 0.6
## A dot over the middle in `spoke_color` (a wheel's cap), its radius a
## share of the ring's. 0: none.
@export_range(0.0, 1.0, 0.01) var centre_dot: float = 0.0
## Draw the time waited (0:12, 1:02:09) in the middle.
@export var show_elapsed: bool = true
## Its size. 0: a third of the ring's radius.
@export var elapsed_font_size: int = 0
## Transparent: the theme's Label font_color.
@export var elapsed_color: Color = Color(0, 0, 0, 0)

## Where the comet has turned to, radians.
var spin: float = 0.0

var _started_msec: int = Time.get_ticks_msec()
var _seconds: int = 0


func _init() -> void:
	custom_minimum_size = Vector2(0, 112)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_process(is_visible_in_tree())
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))


## Starts the count again from nothing.
func restart() -> void:
	_started_msec = Time.get_ticks_msec()
	_seconds = 0
	second_changed.emit(0)
	queue_redraw()


## Whole seconds since restart() (or since it was made).
func elapsed_seconds() -> int:
	return floori((Time.get_ticks_msec() - _started_msec) / 1000.0)


func _process(delta: float) -> void:
	spin = fposmod(spin + delta * TAU * turns_per_second, TAU)
	var seconds := elapsed_seconds()
	if seconds != _seconds:
		_seconds = seconds
		second_changed.emit(seconds)
	queue_redraw()


## 0:12, or 1:02:09 for a very long wait.
static func clock_text(seconds: int) -> String:
	return WimiNumberFormat.stopwatch(seconds)


func _draw() -> void:
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - ring_width
	if radius < 8.0:
		return
	if hub_color.a > 0.0:
		draw_circle(centre, radius * hub_size if hub_size > 0.0 else radius - ring_width * 0.5, hub_color)
	draw_arc(centre, radius, 0.0, TAU, 72, track_color, ring_width, true)
	var steps := maxi(comet_steps, 1)
	for i in steps:
		var from := spin - comet_sweep * (1.0 - float(i) / steps)
		var to := spin - comet_sweep * (1.0 - float(i + 1) / steps)
		var brightness := float(i + 1) / steps
		var color := comet_color
		color.a *= brightness * brightness
		# A touch longer than its step, so no seam shows between two.
		draw_arc(centre, radius, from, to + 0.03, 4, color, ring_width, true)
	draw_circle(centre + Vector2(cos(spin), sin(spin)) * radius, ring_width * 0.62, comet_color)
	for k in spokes:
		var angle := spin * 0.7 + TAU * k / spokes
		draw_circle(centre + Vector2(cos(angle), sin(angle)) * radius * spoke_orbit, maxf(radius * 0.06, 2.5), spoke_color)
	if centre_dot > 0.0:
		draw_circle(centre, radius * centre_dot, spoke_color)
	if show_elapsed:
		var font := get_theme_font(&"font", &"Label")
		var font_size := elapsed_font_size if elapsed_font_size > 0 else maxi(10, roundi(radius / 3.0))
		var text := clock_text(elapsed_seconds())
		var color := elapsed_color if elapsed_color.a > 0.0 else get_theme_color(&"font_color", &"Label")
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var baseline := centre.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		draw_string(font, Vector2(centre.x - width * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
