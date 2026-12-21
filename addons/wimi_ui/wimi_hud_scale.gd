class_name WimiHudScale
extends Control
## The root of a HUD's controls: everything under it is drawn at `hud_scale`,
## each part still at its own corner or edge of the screen.
##
## It is the screen divided by the scale, drawn that much bigger from the top
## left. So a child anchored to a corner, an edge or the middle lays out
## against it as it would against the screen and lands on the screen's own
## corner, edge or middle, with its size, text and margins scaled together.
## Code that lays out by hand uses room() where it used the viewport's size,
## and to_local_point() / to_local_rect() for screen positions.
##
##   $Hud/Scale.hud_scale = 1.25                    # set it directly, or
##   $Hud/Scale.settings_path = ^"/root/Settings"   # follow a settings node
##
## With `settings_path` set, the scale is read from that node's
## `scale_property`, again whenever it emits `scale_signal`, and again on
## every apply() (the window resized), so a change it made without its signal
## is taken up there too. Code that sizes something by the HUD's scale
## without a WimiHudScale of its own reads it with read_scale().

## Sized and scaled again (see apply()). Once as it is ready.
signal rescaled

## The scale everything under it is drawn at.
@export_range(0.25, 4.0, 0.05) var hud_scale: float = 1.0:
	set(value):
		hud_scale = maxf(value, 0.05)
		_lay_out()
## An optional node holding the player's HUD scale (a settings autoload: an
## absolute path like ^"/root/Settings" works). Empty: only `hud_scale`.
@export_node_path("Node") var settings_path: NodePath = NodePath()
## The property of that node read as the scale.
@export var scale_property: StringName = &"hud_scale"
## The signal of that node meaning the scale changed (any arguments).
@export var scale_signal: StringName = &"hud_scale_changed"

var _source: Node = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	if not get_viewport().size_changed.is_connected(apply):
		get_viewport().size_changed.connect(apply)
	if not settings_path.is_empty():
		follow(get_node_or_null(settings_path))
	else:
		apply()


## The HUD scale the node at `path` holds in its `property`, read from
## anywhere: for code that sizes something by the HUD's scale without a
## WimiHudScale of its own (a marker over the 3D view, a test). 1 where there
## is no such node or it holds no number. `path` is taken from the root:
## ^"/root/Settings".
static func read_scale(path: NodePath, property: StringName = &"hud_scale") -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or path.is_empty():
		return 1.0
	var source := tree.root.get_node_or_null(path)
	if source == null:
		return 1.0
	var value: Variant = source.get(property)
	return float(value) if value is float or value is int else 1.0


## Reads the scale from `source` (its `scale_property`) now and whenever it
## emits `scale_signal`, and lays out. Null stops following.
func follow(source: Node) -> void:
	if _source != null and is_instance_valid(_source) and _source.has_signal(scale_signal) \
			and _source.is_connected(scale_signal, _on_source_changed):
		_source.disconnect(scale_signal, _on_source_changed)
	_source = source
	if _source != null and _source.has_signal(scale_signal):
		_source.connect(scale_signal, _on_source_changed)
	apply()


## Sizes and scales it again for the screen as it is now: at the scale the
## node it follows holds now, else at `hud_scale`.
func apply() -> void:
	var value: Variant = _source_scale()
	if value != null:
		hud_scale = float(value)
	else:
		_lay_out()


## The room its children lay out in: the screen at the HUD's scale.
func room() -> Vector2:
	return size


## `rect` on the screen (as get_global_rect() gives it) in this root's units.
func to_local_rect(rect: Rect2) -> Rect2:
	return get_global_transform().affine_inverse() * rect


## `point` on the screen in this root's units.
func to_local_point(point: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * point


func _lay_out() -> void:
	if not is_inside_tree():
		return
	scale = Vector2(hud_scale, hud_scale)
	position = Vector2.ZERO
	size = get_viewport_rect().size / hud_scale
	rescaled.emit()


## The scale the followed node holds, or null (none followed, or not a number).
func _source_scale() -> Variant:
	if _source == null or not is_instance_valid(_source):
		return null
	var value: Variant = _source.get(scale_property)
	return float(value) if value is float or value is int else null


func _on_source_changed(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	apply()
