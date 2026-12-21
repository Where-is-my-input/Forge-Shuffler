class_name WimiSafeArea
extends Node
## Keeps every screen clear of notches, punch-hole cameras and gesture bars:
## whenever a full-rect Control is added straight under the root window (a
## scene being changed to, an overlay), its offsets are inset by the display's
## safe area, converted to canvas units. No scene needs to know about it; the
## inset band shows whatever is behind (the clear colour, a background).
##
## Register it as an autoload (any name, e.g. "SafeArea"), or add it anywhere
## once. Only Controls anchored full rect are touched; put one in the group
## `skip_group` to leave it edge to edge (a background).
##
## Mobile only by default: on desktop the "safe area" is the screen less the
## taskbar, which a windowed game should not react to. A debug build fakes a
## notch on desktop with `-- --fake-safe-area` on the command line (the
## fake_* insets), to check layouts without a phone.

## The insets now in force (see get_insets()).
signal insets_changed(insets: Dictionary)

## Only on mobile platforms (unless faked).
@export var mobile_only: bool = true
## Fake the insets below (also on desktop).
@export var fake: bool = false
## A user command-line argument that turns `fake` on in debug builds; empty:
## none.
@export var fake_argument: String = "--fake-safe-area"
## The faked insets, in canvas units.
@export var fake_top: float = 120.0
@export var fake_bottom: float = 60.0
@export var fake_left: float = 0.0
@export var fake_right: float = 0.0
## Root Controls in this group are never inset.
@export var skip_group: StringName = &"wimi_safe_area_skip"

var _active: bool = false
var _faking: bool = false


func _ready() -> void:
	_faking = fake or (OS.is_debug_build() and fake_argument != "" and OS.get_cmdline_user_args().has(fake_argument))
	_active = _faking or not mobile_only or OS.has_feature("mobile")
	if not _active:
		return
	get_tree().node_added.connect(_on_node_added)
	get_tree().root.size_changed.connect(apply_all)
	# The boot scene may be in before this node: inset what is there once the
	# tree has settled. apply_to() is idempotent.
	apply_all.call_deferred()


## Whether it insets anything on this platform.
func is_active() -> bool:
	return _active


## The safe-area insets now, in canvas units: {top, bottom, left, right}.
## All 0 while it is not active (desktop with `mobile_only`, where the
## display's "safe area" is the screen less the taskbar): code that asks for
## the room a screen has, on any platform, gets the whole screen there. The
## faked insets count as soon as `fake` is on, also when it was switched on
## after the node was ready.
func get_insets() -> Dictionary:
	if fake or _faking:
		return {"top": fake_top, "bottom": fake_bottom, "left": fake_left, "right": fake_right}
	if not _active:
		return {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	return _display_insets()


## Insets every full-rect Control straight under the root window.
func apply_all() -> void:
	if not is_inside_tree():
		return
	var insets := get_insets()
	for child in get_tree().root.get_children():
		if child is Control:
			apply_to(child as Control, insets)
	insets_changed.emit(insets)


## Insets `control` by `insets` (get_insets() when empty) if it is anchored
## full rect and not in `skip_group`. Returns whether it was.
func apply_to(control: Control, insets: Dictionary = {}) -> bool:
	if control.is_in_group(skip_group) or not is_full_rect(control):
		return false
	var use := insets if not insets.is_empty() else get_insets()
	control.offset_left = float(use["left"])
	control.offset_top = float(use["top"])
	control.offset_right = -float(use["right"])
	control.offset_bottom = -float(use["bottom"])
	return true


## What the display reports (a test overrides this to stand in for a phone).
func _display_insets() -> Dictionary:
	return display_insets(get_viewport())


func _on_node_added(node: Node) -> void:
	if node is Control and node.get_parent() == get_tree().root:
		apply_to(node as Control)


## Whether `control` is anchored to the whole of its parent.
static func is_full_rect(control: Control) -> bool:
	return control.anchor_left == 0.0 and control.anchor_top == 0.0 and control.anchor_right == 1.0 and control.anchor_bottom == 1.0


## The display's safe-area insets around the window, in `viewport`'s canvas
## units: {top, bottom, left, right}. All 0 on a platform without a cutout.
static func display_insets(viewport: Viewport) -> Dictionary:
	var window_size := Vector2(DisplayServer.window_get_size())
	if viewport == null or window_size.x <= 0.0 or window_size.y <= 0.0:
		return compute_insets(Rect2(), Rect2(), Vector2.ZERO)
	var window_rect := Rect2(Vector2(DisplayServer.window_get_position()), window_size)
	return compute_insets(window_rect, Rect2(DisplayServer.get_display_safe_area()), viewport.get_visible_rect().size)


## The insets of `safe_rect` within `window_rect` (both in screen pixels),
## scaled to a canvas `canvas_size` big: {top, bottom, left, right}, never
## negative.
static func compute_insets(window_rect: Rect2, safe_rect: Rect2, canvas_size: Vector2) -> Dictionary:
	if not window_rect.has_area() or not safe_rect.has_area():
		return {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	var to_canvas := canvas_size / window_rect.size
	return {
		"top": maxf(0.0, safe_rect.position.y - window_rect.position.y) * to_canvas.y,
		"bottom": maxf(0.0, window_rect.end.y - safe_rect.end.y) * to_canvas.y,
		"left": maxf(0.0, safe_rect.position.x - window_rect.position.x) * to_canvas.x,
		"right": maxf(0.0, window_rect.end.x - safe_rect.end.x) * to_canvas.x,
	}


## How far down the top cutout reaches, in `node`'s canvas units: for a
## layout that pads its own top instead of being inset (0 off mobile).
static func safe_top(node: CanvasItem) -> float:
	if not OS.has_feature("mobile") or node == null or not node.is_inside_tree():
		return 0.0
	return float(display_insets(node.get_viewport())["top"])
