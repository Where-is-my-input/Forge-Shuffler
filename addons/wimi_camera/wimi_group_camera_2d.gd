class_name WimiGroupCamera2D
extends Camera2D
## One shared Camera2D that frames every node in a group at once.
##
## It centres on the middle of the members' bounding box and zooms out just
## enough to keep everyone on screen (plus `margin`), zooming back in as they
## regroup. Smoothing is exponential and frame-rate independent. It only reads
## positions, never writes them, so it is safe on every client of a
## networked game.
##
## Camera2D.zoom: LARGER values zoom IN (magnify), SMALLER values zoom OUT, so
## `min_zoom` is the farthest-out view and `max_zoom` the closest.
##
##   var camera := WimiGroupCamera2D.new()
##   camera.group = &"players"
##   add_child(camera)   # frames every Node2D in the "players" group
##
## Call frame_points() yourself (with `auto_update` off) to frame positions
## that are not nodes.

## Every Node2D in this group is framed.
@export var group: StringName = &"players"
## World-space room kept around the members, in pixels.
@export var margin: float = 150.0
## Farthest-out zoom, used when the members are spread apart.
@export var min_zoom: float = 0.5
## Closest-in zoom, used when the members are bunched together.
@export var max_zoom: float = 1.4
## How quickly the position catches up (1/s; higher is snappier).
@export var follow_speed: float = 6.0
## How quickly the zoom catches up (1/s).
@export var zoom_speed: float = 4.0
## Share of the screen's height above the members (0.5 is dead centre; 2/3
## leaves more room above, for a platformer).
@export_range(0.0, 1.0) var above_fraction: float = 2.0 / 3.0
## Frame the group every physics frame. Off: call frame_points() yourself.
@export var auto_update: bool = true
## Make this the viewport's current camera when it enters the tree.
@export var make_current_on_ready: bool = true

var _initialized: bool = false


func _ready() -> void:
	if make_current_on_ready:
		make_current()


func _physics_process(delta: float) -> void:
	if auto_update:
		frame_points(member_positions(), delta)


## Global positions of the valid Node2D members of `group`.
func member_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if not is_inside_tree():
		return out
	for node in get_tree().get_nodes_in_group(group):
		var item := node as Node2D
		if item != null and is_instance_valid(item):
			out.append(item.global_position)
	return out


## Moves and zooms toward framing `positions`. The first call after snap()
## (or ever) jumps straight there. Returns false (and does nothing) when
## `positions` is empty.
func frame_points(positions: Array[Vector2], delta: float) -> bool:
	if positions.is_empty():
		return false
	var bounds := Rect2(positions[0], Vector2.ZERO)
	for point in positions:
		bounds = bounds.expand(point)
	var center := bounds.get_center()
	var viewport_size := get_viewport_rect().size
	var target := zoom_for(bounds.size, viewport_size)
	if not _initialized:
		global_position = center
		zoom = Vector2(target, target)
		_initialized = true
	else:
		global_position = global_position.lerp(center, smoothing_weight(follow_speed, delta))
		var scalar := lerpf(zoom.x, target, smoothing_weight(zoom_speed, delta))
		zoom = Vector2(scalar, scalar)
	# Recomputed every frame so the above/below split stays a constant share
	# of the SCREEN as the zoom changes: offset is in world units.
	var visible_height := viewport_size.y / maxf(zoom.y, 0.0001)
	offset = Vector2(0.0, -(above_fraction - 0.5) * visible_height)
	return true


## The zoom scalar that fits a bounding box of `box_size` (before margin)
## into `viewport_size`, clamped to min_zoom..max_zoom.
func zoom_for(box_size: Vector2, viewport_size: Vector2) -> float:
	var padded := box_size + Vector2.ONE * margin * 2.0
	var coverage := maxf(padded.x / maxf(viewport_size.x, 1.0), padded.y / maxf(viewport_size.y, 1.0))
	return clampf(1.0 / maxf(coverage, 0.0001), min_zoom, max_zoom)


## Jump straight to the framing on the next update instead of easing there
## (after a respawn or a level change).
func snap() -> void:
	_initialized = false


## The lerp weight that closes the same share of the gap per second whatever
## the frame rate: 1 - e^(-rate * delta).
static func smoothing_weight(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * maxf(delta, 0.0))
