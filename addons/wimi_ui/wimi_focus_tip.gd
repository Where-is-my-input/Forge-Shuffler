class_name WimiFocusTip
extends CanvasLayer
## Shows the focused control's tooltip beside it, so a keyboard or a pad reads what a
## mouse reads by pointing: Godot shows tooltips only under the mouse. One for the whole
## game (an autoload's child, say) is enough: it follows the focus wherever it goes.
##
##   add_child(WimiFocusTip.new())
##
## The tip is the one the mouse would get: the control's own _make_custom_tooltip, else a
## WimiHoverTip panel of its tooltip_text, in the TooltipPanel box of its theme. It comes
## `delay` seconds after the control got the focus (in real time, so also in a paused
## game), says at once what the text changes to, and goes with the focus. A focus that
## isn't drawn (a click's, or one given with grab_focus(true)) shows no tip, so a player
## with only a mouse never sees one.
##
## It never covers the focused control: it goes to the first of `sides` with room for it,
## inside the view. The mouse goes through it.

## How long a control keeps the focus before its tip shows, in seconds.
@export var delay: float = 0.35
## The tip's distance from the control, and from the view's edges.
@export var gap: float = 8.0
@export var margin: float = 4.0
## Where the tip may go, the first with enough room first.
@export var sides: Array[Side] = [SIDE_RIGHT, SIDE_LEFT, SIDE_BOTTOM, SIDE_TOP]

var _panel: PanelContainer = null
var _text := ""
## The id of the control the tip is for, or waits for.
var _owner_id := 0
var _since := 0


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	refresh()


## Whether a tip is up.
func is_showing() -> bool:
	return _panel != null


## What the tip says; "" while none is up.
func shown_text() -> String:
	return _text if _panel != null else ""


## Where the tip is, in the view.
func shown_rect() -> Rect2:
	return _panel.get_rect() if _panel != null else Rect2()


## Takes the tip away; the focused control's comes again after the delay.
func clear() -> void:
	_owner_id = 0
	_drop()


## Shows, changes, moves or takes away the tip, as the focus is now. Called every frame.
func refresh() -> void:
	var target := get_viewport().gui_get_focus_owner()
	var text := ""
	if target != null and target.is_visible_in_tree() and target.has_focus(true):
		text = target.get_tooltip(target.size / 2.0)
	if text.is_empty():
		clear()
		return
	var id := target.get_instance_id()
	if id != _owner_id:
		_drop()
		_owner_id = id
		_since = Time.get_ticks_msec()
	if _panel == null and Time.get_ticks_msec() - _since < delay * 1000.0:
		return
	if _panel == null or text != _text:
		_drop()
		_show(target, text)
	_panel.reset_size()
	var area := target.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, target.size)
	_panel.position = place(area, _panel.size, get_viewport().get_visible_rect().size)


## Where a tip `tip_size` big goes beside `area`, in a view `room` big: on the first of
## `sides` where it fits, else on the first of them, over the control, but in the view.
func place(area: Rect2, tip_size: Vector2, room: Vector2) -> Vector2:
	var space := Rect2(Vector2(margin, margin), room - Vector2(margin, margin) * 2.0)
	for side: Side in sides:
		var at := _beside(area, tip_size, side)
		if side == SIDE_LEFT or side == SIDE_RIGHT:
			at.y = _into(at.y, tip_size.y, space.position.y, space.end.y)
		else:
			at.x = _into(at.x, tip_size.x, space.position.x, space.end.x)
		if space.encloses(Rect2(at, tip_size)):
			return at.round()
	var fallback := _beside(area, tip_size, sides[0] if not sides.is_empty() else SIDE_BOTTOM)
	fallback.x = _into(fallback.x, tip_size.x, space.position.x, space.end.x)
	fallback.y = _into(fallback.y, tip_size.y, space.position.y, space.end.y)
	return fallback.round()


func _beside(area: Rect2, tip_size: Vector2, side: Side) -> Vector2:
	match side:
		SIDE_LEFT:
			return Vector2(area.position.x - gap - tip_size.x, area.position.y)
		SIDE_RIGHT:
			return Vector2(area.end.x + gap, area.position.y)
		SIDE_TOP:
			return Vector2(area.position.x, area.position.y - gap - tip_size.y)
	return Vector2(area.position.x, area.end.y + gap)


## `at` moved so that `length` from it on stays between `from` and `to` (at `from` when
## it is too long).
static func _into(at: float, length: float, from: float, to: float) -> float:
	return maxf(minf(at, to - length), from)


func _show(target: Control, text: String) -> void:
	_text = text
	_panel = PanelContainer.new()
	_panel.name = "Tip"
	_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_panel.theme = _theme_of(target)
	# What Godot puts around a tooltip.
	_panel.add_theme_stylebox_override(&"panel", target.get_theme_stylebox(&"panel", &"TooltipPanel"))
	var words: Control = null
	if target.has_method(&"_make_custom_tooltip"):
		words = target.call(&"_make_custom_tooltip", text) as Control
	if words == null:
		words = WimiHoverTip.panel(text, target)
	_panel.add_child(words)
	add_child(_panel)


## The theme the target's own popup would inherit: the nearest one above it.
static func _theme_of(target: Control) -> Theme:
	var node: Node = target
	while node != null:
		var control := node as Control
		if control != null and control.theme != null:
			return control.theme
		var window := node as Window
		if window != null and window.theme != null:
			return window.theme
		node = node.get_parent()
	return null


func _drop() -> void:
	_text = ""
	if _panel != null:
		_panel.queue_free()
		remove_child(_panel)
		_panel = null
