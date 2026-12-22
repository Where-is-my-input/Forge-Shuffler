class_name EnemyFigure
extends Node3D
## An enemy as it stands in the battle's room: its drawing, small, cut out and upright,
## with a shadow at its feet. Enemy says where it is, how big and how it leans.
##
## The small drawings are made from the ones in Art/ by tools/shrink_enemies.gd.

## By kind, then variant: its pictures, one after the other.
const PICTURES: Dictionary[EnemyData.Kind, Array] = {
	EnemyData.Kind.CHUPA_CU: [
		[preload("res://assets/enemies/chupa_cu.png")],
		[preload("res://assets/enemies/chupa_cu2.png")],
		[preload("res://assets/enemies/chupa_cu3.png")]],
	EnemyData.Kind.GREATO_DOGGO: [
		[preload("res://assets/enemies/greatodoggo.png")],
		[preload("res://assets/enemies/greatodoggo2.png")],
		[preload("res://assets/enemies/greatodoggo3.png")]],
	EnemyData.Kind.SAMARA: [
		[preload("res://assets/enemies/mina_maluca.png"), preload("res://assets/enemies/samara.png")],
		[preload("res://assets/enemies/samara2.png")],
		[preload("res://assets/enemies/samara3.png")]],
	EnemyData.Kind.ORC: [
		[preload("res://assets/enemies/orc.png")],
		[preload("res://assets/enemies/orc2.png")],
		[preload("res://assets/enemies/orc3.png")]],
}
## How tall each is on the screen, in the view's pixels, where nothing moves it.
const TALL: Dictionary[EnemyData.Kind, float] = {
	EnemyData.Kind.CHUPA_CU: 398.0,
	EnemyData.Kind.GREATO_DOGGO: 383.0,
	EnemyData.Kind.SAMARA: 398.0,
	EnemyData.Kind.ORC: 368.0,
}
## How long one with more than one picture shows each.
const PICTURE_SECONDS: float = 1.1
## The shadow, of the figure's width, and how deep it is of that.
const SHADOW_WIDTH: float = 1.1
const SHADOW_DEPTH: float = 0.5
const SHADOW_STRENGTH: float = 0.85

@onready var cutout: MeshInstance3D = $Cutout
@onready var shadow: MeshInstance3D = $Shadow

## How it is placed now, as place(), setFlash() and setGone() were last told.
var scaled: float = 1.0
var leaning: float = 0.0
var sunk: float = 0.0
var flash: float = 0.0
var gone: float = 0.0
## Its size in metres, at a size of 1.
var size: Vector2 = Vector2.ONE

var _pictures: Array = []
var _time: float = 0.0


func _process(delta: float) -> void:
	if _pictures.size() > 1:
		_time += delta
		_show(floori(_time / PICTURE_SECONDS) % _pictures.size())


## Becomes this enemy, `tall` metres tall.
func setup(data: EnemyData, tall: float) -> void:
	_pictures = PICTURES[data.kind][data.variant]
	_show(0)
	var picture: Texture2D = _pictures[0]
	size = Vector2(tall * picture.get_width() / picture.get_height(), tall)
	(cutout.mesh as PlaneMesh).size = size
	(shadow.mesh as PlaneMesh).size = Vector2(size.x * SHADOW_WIDTH, size.x * SHADOW_DEPTH)


## Its feet at `feet`, `times` its size, leaning about its middle (radians, to your
## right), and that many metres into the floor.
func place(feet: Vector3, times: float, leans: float, sinks: float) -> void:
	scaled = times
	leaning = leans
	sunk = sinks
	position = feet
	shadow.scale = Vector3.ONE * scaled
	cutout.position = Vector3(0.0, size.y * 0.5 * scaled - sunk, 0.0)
	cutout.basis = Basis(Vector3.BACK, -leaning).scaled(Vector3.ONE * scaled)


## How white it is, 0 to 1.
func setFlash(amount: float) -> void:
	flash = amount
	setParameter(&"flash", amount)


## How much of it is gone, 0 to 1: it goes in dots, and its shadow fades.
func setGone(amount: float) -> void:
	gone = amount
	setParameter(&"vanish", amount)
	(shadow.material_override as ShaderMaterial).set_shader_parameter(&"strength", SHADOW_STRENGTH * (1.0 - amount))
	visible = amount < 1.0


func setWobble(strength: float) -> void:
	setParameter(&"wobble", strength)


func setParameter(parameter: StringName, value: Variant) -> void:
	_material().set_shader_parameter(parameter, value)


func _show(index: int) -> void:
	setParameter(&"albedo_texture", _pictures[index])


func _material() -> ShaderMaterial:
	return ($Cutout as MeshInstance3D).material_override as ShaderMaterial
