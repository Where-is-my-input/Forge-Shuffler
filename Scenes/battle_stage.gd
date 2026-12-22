class_name BattleStage
extends Node2D
## The room the battle is fought in: a 3D dungeon, drawn very small and blown up into
## big pixels behind the cards, the bars and the words, as a PS1 would have drawn it.
##
## The enemy's figure stands in it (stand()), and is moved with the numbers of the flat
## view: a place on the screen and a size. feetToFloor() and screenOf() go from the one
## to the other. They go by the camera at rest: its slow drift turns about the enemy, so
## what is on it stays under the numbers that pop off it.
##
## The model is made by tools/blender/dungeon_room.py, its textures by
## tools/paint_stage.gd.

## The view, and how much more is drawn on every side: a full shake moves it 17 pixels.
const VIEW: Vector2 = Vector2(1152, 648)
const MARGIN: int = 24
## It is drawn this often, however fast the game runs (and at once when a hit lands).
const FRAME_SECONDS: float = 1.0 / 30.0
## The camera: where, how far down it looks, and how many pixels of the view a metre is
## at a distance of one.
const EYE: Vector3 = Vector3(0.0, 1.5, 4.5)
const LOOKS_DOWN: float = 0.2129
const FOCAL: float = 695.0
## Its drift, in metres each way, and the seconds each takes to come back.
const DRIFT: Vector2 = Vector2(0.17, 0.06)
const DRIFT_SECONDS: Vector2 = Vector2(17.0, 11.0)
## It turns about this, the enemy's middle.
const DRIFT_ABOUT: Vector3 = Vector3(0.0, 1.25, 0.0)
## The flames' four pictures.
const FLAME_SECONDS: float = 0.1
const FLAME_SIZE: Vector2 = Vector2(0.44, 0.50)
## The left torch, then the right one: where the room's model has them, and their light's
## name in its material.
const FLAME_PLACES: Array[String] = ["FlameA", "FlameB"]
const LAMPS: Array[StringName] = [&"lamp_a", &"lamp_b"]

## Pixels of the view to one of the 3D picture: 3 draws it 384×216, 2 draws it 576×324.
@export_range(1, 6) var pixelSize: int = 3:
	set(value):
		pixelSize = value
		_fit()
## How far the camera drifts, of 1: 0 keeps it still.
@export_range(0.0, 2.0) var driftStrength: float = 1.0
## How much corners jump to the nearest big pixel, of 1: 0 turns it off.
@export_range(0.0, 1.0) var wobbleStrength: float = 1.0:
	set(value):
		wobbleStrength = value
		_setAll(&"wobble", value)
## The torches' light. Linear, and over 1: what it falls on is dark stone.
@export var torchLight: Vector3 = Vector3(4.8, 2.15, 0.85)
## How much of it comes and goes.
@export_range(0.0, 1.0) var flicker: float = 0.16

@onready var view: SubViewport = $View
@onready var picture: Sprite2D = $Picture
@onready var camera: Camera3D = $View/Camera
@onready var room: Node3D = $View/Room
@onready var figures: Node3D = $View/Figures
@onready var flames: Array[MeshInstance3D] = [$View/FlameA, $View/FlameB]
@onready var halos: Array[MeshInstance3D] = [$View/HaloA, $View/HaloB]

## The room's materials, by its meshes' names.
var _materials: Dictionary[String, ShaderMaterial] = {
	"Wall": preload("res://assets/stage/wall.tres"),
	"Floor": preload("res://assets/stage/floor.tres"),
	"Trim": preload("res://assets/stage/trim.tres"),
}
## How many times the 3D picture has been asked for.
var picturesAsked: int = 0

## Seconds of the game's clock the scene has been going.
var _time: float = 0.0
## Seconds since it was last drawn, by the clock that runs faster, the game's or the real
## one, and when that was last looked at (µs).
var _since: float = 0.0
var _lookedAt: int = 0


func _ready() -> void:
	for mesh_name: String in _materials:
		(room.get_node(mesh_name) as MeshInstance3D).material_override = _materials[mesh_name]
	for i: int in 2:
		var at: Vector3 = (room.get_node(FLAME_PLACES[i]) as Node3D).position
		flames[i].position = at + Vector3(0.0, FLAME_SIZE.y * 0.42, 0.0)
		halos[i].position = at + Vector3(0.0, 0.1, 0.05)
	_setAll(&"wobble", wobbleStrength)
	_lookedAt = Time.get_ticks_usec()
	_fit()
	visibility_changed.connect(redraw)
	redraw()


## The drift and the flames go by the game's clock. The drawing goes by the real one too,
## so what a big hit shows is seen while it holds the game still.
func _process(delta: float) -> void:
	_time += delta
	var now: int = Time.get_ticks_usec()
	_since += maxf(delta, (now - _lookedAt) / 1000000.0)
	_lookedAt = now
	if _since >= FRAME_SECONDS:
		_since = fmod(_since, FRAME_SECONDS)
		redraw()


## Draws the 3D picture once more, as things are now; not while something covers it.
func redraw() -> void:
	if not is_visible_in_tree():
		return
	_moveCamera()
	_burn()
	picturesAsked += 1
	view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Something just changed that mustn't wait its turn: it is drawn with the next frame.
func redrawNow() -> void:
	_since = FRAME_SECONDS


## An enemy's figure comes into the room.
func stand(figure: EnemyFigure) -> void:
	figures.add_child(figure)
	figure.setWobble(wobbleStrength)


# --- Between the screen and the room, by the camera at rest ---------------------------

## Where on the screen this point of the room is seen.
func screenOf(point: Vector3) -> Vector2:
	var seen: Vector3 = (point - EYE) * _restBasis()
	return VIEW * 0.5 + Vector2(seen.x, -seen.y) * FOCAL / -seen.z


## How far in front of the camera this point is, along the way it looks: the size of
## what is there goes down with it.
func depthOf(point: Vector3) -> float:
	return -((point - EYE) * _restBasis()).z


## The place on the floor seen at this point of the screen.
func feetToFloor(feet: Vector2) -> Vector3:
	var off: Vector2 = feet - VIEW * 0.5
	var ray: Vector3 = _restBasis() * Vector3(off.x, -off.y, -FOCAL)
	# At the horizon and over it there is no floor: as far as the passage goes.
	return EYE + ray * (EYE.y / maxf(-ray.y, 50.0))


## How tall something standing at `floor_point` is, in metres, to be seen `pixels` tall.
func heightSeen(floor_point: Vector3, pixels: float) -> float:
	var foot: Vector3 = (floor_point - EYE) * _restBasis()
	var up: Vector3 = Vector3.UP * _restBasis()
	var top: float = foot.y / -foot.z + pixels / FOCAL
	return (top * -foot.z - foot.y) / (up.y + top * up.z)


func _restBasis() -> Basis:
	return Basis(Vector3.RIGHT, -LOOKS_DOWN)


# --- What moves by itself ---------------------------------------------------------------

func _moveCamera() -> void:
	var rest: Transform3D = Transform3D(_restBasis(), EYE)
	var way: Vector2 = Vector2(sin(_time * TAU / DRIFT_SECONDS.x), sin(_time * TAU / DRIFT_SECONDS.y)) * DRIFT * driftStrength
	var reach: float = EYE.distance_to(DRIFT_ABOUT)
	var turn: Basis = Basis(Vector3.UP, way.x / reach) * Basis(Vector3.RIGHT, -way.y / reach)
	camera.transform = Transform3D(turn * rest.basis, DRIFT_ABOUT + turn * (EYE - DRIFT_ABOUT))


## The flames' next picture, and their light on everything.
func _burn() -> void:
	for i: int in 2:
		var bright: float = 1.0 + flicker * _gust(_time + i * 7.3)
		_setAll(LAMPS[i], torchLight * bright)
		var frame: int = (floori(_time / FLAME_SECONDS) + i * 2) % 4
		(flames[i].material_override as ShaderMaterial).set_shader_parameter(&"uv_offset", Vector2(frame % 2, floori(frame / 2.0)) * 0.5)
		(halos[i].material_override as ShaderMaterial).set_shader_parameter(&"intensity", clampf(0.82 * bright, 0.0, 1.0))


## Between −1 and 1, restless, never the same twice in a while.
func _gust(at: float) -> float:
	return sin(at * 11.0) * 0.35 + sin(at * 17.3 + 1.0) * 0.3 + sin(at * 4.1 + 2.0) * 0.35


## The materials of the room and of who stands in it.
func _setAll(parameter: StringName, value: Variant) -> void:
	for stone: ShaderMaterial in _materials.values():
		stone.set_shader_parameter(parameter, value)
	if is_node_ready():
		for figure: Node in figures.get_children():
			(figure as EnemyFigure).setParameter(parameter, value)


## Makes the 3D picture the size pixelSize says, and blows it up to the view's.
func _fit() -> void:
	if not is_node_ready():
		return
	var size: Vector2i = Vector2i((VIEW + Vector2.ONE * MARGIN * 2.0) / pixelSize)
	view.size = size
	picture.scale = Vector2.ONE * pixelSize
	picture.position = VIEW * 0.5
	camera.fov = rad_to_deg(atan(size.y * pixelSize * 0.5 / FOCAL)) * 2.0
	redraw()
