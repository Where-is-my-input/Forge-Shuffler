class_name EnemyFigure
extends Node3D
## An enemy as it stands in the battle's room, with a shadow at its feet: a 3D model that
## moves (play()), or, for a kind that has none yet, its drawing, small, cut out and
## upright. Enemy says where it is, how big and how it leans, and what it is doing.
##
## What a kind needs is here and nowhere else: its model in MODELS, made by its script in
## tools/blender/; its pictures, by tools/paint_enemies.gd for a model and by
## tools/shrink_enemies.gd for a cut-out; and how tall it is.

const MODELS: Dictionary[EnemyData.Kind, PackedScene] = {
	EnemyData.Kind.GREATO_DOGGO: preload("res://assets/enemies/greatodoggo.glb"),
	EnemyData.Kind.SAMARA: preload("res://assets/enemies/samara.glb"),
	EnemyData.Kind.ORC: preload("res://assets/enemies/orc.glb"),
}
## By kind, then variant: a model's texture, or a cut-out's drawing.
const PICTURES: Dictionary[EnemyData.Kind, Array] = {
	EnemyData.Kind.CHUPA_CU: [
		preload("res://assets/enemies/chupa_cu.png"),
		preload("res://assets/enemies/chupa_cu2.png"),
		preload("res://assets/enemies/chupa_cu3.png")],
	EnemyData.Kind.GREATO_DOGGO: [
		preload("res://assets/enemies/greatodoggo_1.png"),
		preload("res://assets/enemies/greatodoggo_2.png"),
		preload("res://assets/enemies/greatodoggo_3.png")],
	EnemyData.Kind.SAMARA: [
		preload("res://assets/enemies/samara_1.png"),
		preload("res://assets/enemies/samara_2.png"),
		preload("res://assets/enemies/samara_3.png")],
	EnemyData.Kind.ORC: [
		preload("res://assets/enemies/orc_1.png"),
		preload("res://assets/enemies/orc_2.png"),
		preload("res://assets/enemies/orc_3.png")],
}
## How tall each is on the screen, in the view's pixels, where nothing moves it.
const TALL: Dictionary[EnemyData.Kind, float] = {
	EnemyData.Kind.CHUPA_CU: 398.0,
	EnemyData.Kind.GREATO_DOGGO: 383.0,
	EnemyData.Kind.SAMARA: 398.0,
	EnemyData.Kind.ORC: 384.0,
}

## A model's takes. IDLE goes round; after STRIKE and HIT it goes back to it by itself;
## DRAW_BACK and FALL stay as they end.
const IDLE: StringName = &"idle"
const DRAW_BACK: StringName = &"draw_back"
const STRIKE: StringName = &"strike"
const HIT: StringName = &"hit"
const FALL: StringName = &"fall"
## It changes pose this often, as a PS1's models did, and twice as often in a quick move.
const POSE_SECONDS: float = 1.0 / 15.0
const QUICK_POSE_SECONDS: float = 1.0 / 30.0
## From one take into another that doesn't begin where it was.
const BLEND_SECONDS: float = 0.12
const HOME_BLEND_SECONDS: float = 0.35

## The shadow, of the figure's width, and how deep it is of that.
const SHADOW_WIDTH: float = 1.1
const SHADOW_DEPTH: float = 0.5
const SHADOW_STRENGTH: float = 0.85

## What the models are drawn with.
@export var modelMaterial: ShaderMaterial

## What Enemy moves, about the figure's middle.
@onready var body: Node3D = $Body
@onready var cutout: MeshInstance3D = $Body/Cutout
@onready var shadow: MeshInstance3D = $Shadow

## Its model, if its kind has one, and what plays its takes.
var model: Node3D
var takes: AnimationPlayer
## How it is placed now, as place(), setFlash() and setGone() were last told.
var scaled: float = 1.0
var leaning: float = 0.0
var sunk: float = 0.0
var flash: float = 0.0
var gone: float = 0.0
## Its size in metres, at a size of 1.
var size: Vector2 = Vector2.ONE

var _modelScene: PackedScene
## Seconds since the last pose.
var _sincePose: float = 0.0


## The takes go by the game's clock, so what holds the game still holds the figure too.
func _process(delta: float) -> void:
	if model == null:
		return
	_sincePose += delta
	if _sincePose < (POSE_SECONDS if takes.current_animation == IDLE else QUICK_POSE_SECONDS):
		return
	takes.advance(_sincePose)
	_sincePose = 0.0
	if not takes.is_playing() and takes.assigned_animation in [HIT, STRIKE]:
		play(IDLE, 0.0, HOME_BLEND_SECONDS)


## Becomes this enemy, `tall` metres tall.
func setup(data: EnemyData, tall: float) -> void:
	var picture: Texture2D = PICTURES[data.kind][data.variant]
	_wear(MODELS[data.kind] if MODELS.has(data.kind) else null)
	var drawn: Vector2 = picture.get_size()
	if model != null:
		var mesh: MeshInstance3D = _mesh()
		drawn = Vector2(mesh.get_aabb().size.x, mesh.get_aabb().size.y)
		modelMaterial.set_shader_parameter(&"albedo_texture", picture)
	else:
		_cutoutMaterial().set_shader_parameter(&"albedo_texture", picture)
	size = Vector2(tall * drawn.x / drawn.y, tall)
	(cutout.mesh as PlaneMesh).size = size
	(shadow.mesh as PlaneMesh).size = Vector2(size.x * SHADOW_WIDTH, size.x * SHADOW_DEPTH)
	if model != null:
		model.scale = Vector3.ONE * tall / drawn.y
		model.position.y = -tall * 0.5
	play(IDLE)


## Its feet at `feet`, `times` its size, leaning about its middle (radians, to your
## right), and that many metres into the floor.
func place(feet: Vector3, times: float, leans: float, sinks: float) -> void:
	scaled = times
	leaning = leans
	sunk = sinks
	position = feet
	shadow.scale = Vector3.ONE * scaled
	body.position = Vector3(0.0, size.y * 0.5 * scaled - sunk, 0.0)
	body.basis = Basis(Vector3.BACK, -leaning).scaled(Vector3.ONE * scaled)


## Plays a model's take, at once `from` seconds in, going over to it for `blend` seconds.
## A cut-out has none.
func play(take: StringName, from: float = 0.0, blend: float = 0.0) -> void:
	if model == null:
		return
	if blend <= 0.0:
		takes.stop()
	takes.play(take, blend)
	takes.seek(from, true)
	_sincePose = 0.0


## The take it is in.
func doing() -> StringName:
	return takes.assigned_animation if model != null else &""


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


## Both materials take it: which of them shows changes with the kind.
func setParameter(parameter: StringName, value: Variant) -> void:
	_cutoutMaterial().set_shader_parameter(parameter, value)
	modelMaterial.set_shader_parameter(parameter, value)


## Takes this model on in place of the one it has, or none: then it is a cut-out.
func _wear(scene: PackedScene) -> void:
	cutout.visible = scene == null
	if scene == _modelScene:
		return
	_modelScene = scene
	if model != null:
		model.queue_free()
		model = null
		takes = null
	if scene == null:
		return
	model = scene.instantiate() as Node3D
	body.add_child(model)
	_mesh().material_override = modelMaterial
	takes = model.get_node(^"AnimationPlayer") as AnimationPlayer
	takes.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	takes.get_animation(IDLE).loop_mode = Animation.LOOP_LINEAR


func _mesh() -> MeshInstance3D:
	return model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D


func _cutoutMaterial() -> ShaderMaterial:
	return ($Body/Cutout as MeshInstance3D).material_override as ShaderMaterial
