class_name WimiColorSwatches
extends Control
## A row of ready-made colours, for choosing one with a pad: Left / Right (and A)
## go through them, round and round, and a click picks one. A ColorPicker beside
## it can stay for the mouse; a colour chosen there shows here as none of them.
##
##   swatches.value = profile.color
##   swatches.color_picked.connect(func(color: Color) -> void: profile.color = color)

## The player chose `color` here.
signal color_picked(color: Color)

const COLORS: Array[Color] = [
	Color(0.9, 0.25, 0.15), Color(1.0, 0.55, 0.1), Color(1.0, 0.85, 0.2), Color(0.3, 0.75, 0.3), Color(0.15, 0.7, 0.7),
	Color(0.2, 0.5, 0.9), Color(0.5, 0.3, 0.85), Color(1.0, 0.45, 0.7), Color(1.0, 1.0, 1.0), Color(0.1, 0.1, 0.1),
]

@export var colors: Array[Color] = COLORS:
	set(new_colors):
		colors = new_colors
		_measure()
@export var swatch: Vector2 = Vector2(15.0, 20.0):
	set(new_swatch):
		swatch = new_swatch
		_measure()
@export var gap: float = 3.0:
	set(new_gap):
		gap = new_gap
		_measure()
## Room round the row for the focus frame.
@export var pad: Vector2 = Vector2(6.0, 6.0):
	set(new_pad):
		pad = new_pad
		_measure()
## The edge of each, and of the one in use: `ring_on_light` where `ring` wouldn't show.
@export var edge: Color = Color(0.0, 0.0, 0.0, 0.6)
@export var ring: Color = Color.WHITE
@export var ring_on_light: Color = Color(1.0, 0.55, 0.1)

## The colour in use.
var value: Color = Color.WHITE:
	set(color):
		value = color
		queue_redraw()


func _init() -> void:
	focus_mode = FOCUS_ALL
	_measure()


## Which of `colors` is in use, or -1.
func index() -> int:
	for i in colors.size():
		if colors[i].is_equal_approx(value):
			return i
	return -1


## Where swatch `i` is drawn, in this control.
func place_of(i: int) -> Rect2:
	return Rect2(pad + Vector2(i * (swatch.x + gap), 0.0), swatch)


func _measure() -> void:
	custom_minimum_size = pad * 2.0 + Vector2(maxf(colors.size() * (swatch.x + gap) - gap, 0.0), swatch.y)
	queue_redraw()


func _pick(at: int) -> void:
	value = colors[at]
	color_picked.emit(value)


## The next colour that way. From one that is none of these: the first, or the last.
func _step(direction: int) -> void:
	if colors.is_empty():
		return
	var at := index()
	if at < 0:
		at = -1 if direction > 0 else colors.size()
	_pick(posmod(at + direction, colors.size()))


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var at := floori((click.position.x - pad.x + gap * 0.5) / (swatch.x + gap))
		if at >= 0 and at < colors.size():
			_pick(at)
			accept_event()
		return
	var direction := WimiFocus.horizontal_step(event)
	if direction == 0 and event.is_action_pressed(&"ui_accept"):
		direction = 1
	if direction != 0:
		_step(direction)
		accept_event()
	elif event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_right", true):
		accept_event() # a held stick: stepped once already


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()


func _draw() -> void:
	var chosen := index()
	for i in colors.size():
		var box := StyleBoxFlat.new()
		box.bg_color = colors[i]
		box.border_color = edge
		box.set_corner_radius_all(4)
		box.set_border_width_all(1)
		var rect := place_of(i)
		if i == chosen:
			box.border_color = ring if colors[i].get_luminance() < 0.8 else ring_on_light
			box.set_border_width_all(2)
			rect = rect.grow_individual(0.0, 3.0, 0.0, 3.0)
		draw_style_box(box, rect)
	if has_focus():
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))
