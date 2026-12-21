class_name HitEffects
extends Node2D
## What the enemy's hit looks like as it lands, over the battle: its lunge home or
## past you, the slash across the view, the red edge, the shield that takes it or
## shatters, the blood. showHit() reads what happened off the model's hit and
## calls one function per outcome; each says which effects it played. Nothing
## waits for them, and clear() ends them all at once.

## An effect was played.
signal effectPlayed(effect: Effect)

enum Effect {
	## The enemy goes past you, with a pale stroke beside you.
	WHIFF,
	## The enemy's blow lands: a slash across the view.
	SLASH,
	## The shield jolts, and lights up.
	SHIELD_JOLT,
	## The shield flies apart, and a new one comes up.
	SHIELD_SHATTER,
	## The edge of the view turns red.
	RED_EDGE,
	## Drops fall from the bleeding line's drop: BLEED as it starts, DRIP at a tick.
	BLEED,
	DRIP,
}

## The strokes, in the view: from, the point they bulge towards, to.
const SLASH_PATH: Array[Vector2] = [Vector2(930, 90), Vector2(700, 420), Vector2(210, 540)]
const WHIFF_PATH: Array[Vector2] = [Vector2(960, 190), Vector2(930, 400), Vector2(690, 560)]
const SLASH_COLOR: Color = Color("e0141c")
const WHIFF_COLOR: Color = Color(0.78, 0.78, 0.8, 0.55)
## The slash's width, from a scratch up to a hit that takes all your max HP.
const THINNEST: float = 40.0
const WIDEST: float = 100.0
const GLANCE_WIDTH: float = 34.0
const WHIFF_WIDTH: float = 20.0

const JOLT_SECONDS: float = 0.35
const JOLT_SCALE: float = 1.4
const JOLT_TILT: float = -0.35
## The shield's pieces: cut from its picture round CRACK, each by the corners
## that follow it (all in shares of the picture's size).
const CRACK: Vector2 = Vector2(0.46, 0.42)
const PIECES: Array[Array] = [
	[Vector2(0, 0), Vector2(0.5, 0)],
	[Vector2(0.5, 0), Vector2(1, 0), Vector2(1, 0.3)],
	[Vector2(1, 0.3), Vector2(1, 0.75)],
	[Vector2(1, 0.75), Vector2(1, 1), Vector2(0.5, 1)],
	[Vector2(0.5, 1), Vector2(0, 1), Vector2(0, 0.6)],
	[Vector2(0, 0.6), Vector2(0, 0)],
]
const SHARD_SECONDS: float = 0.7
const SHARD_REACH: float = 62.0
const SHARD_FALL: float = 46.0
## The shield is in the view's corner: they all drift away from its edge, and grow.
const SHARD_DRIFT: float = 40.0
const SHARD_SCALE: float = 1.7
## The shield is whole again this long after it broke.
const SHIELD_BACK_SECONDS: float = 0.8

## Drops at the start and at a tick, one after another, and how they fall.
const BLEED_DROPS: int = 6
const DRIP_DROPS: int = 2
const DROP_STEP: float = 0.08
const DROP_SECONDS: float = 0.45
const DROP_FALL: float = 52.0
const DROP_SCALE: float = 0.16
const DROP_SPREAD: float = 9.0

@onready var player: Player = $"../Player"
@onready var enemies: Enemies = $"../Enemies"
@onready var edge: HurtEdge = $Edge
@onready var slash: SlashMark = $Slash
## The shield's pieces and the drops.
@onready var bits: Node2D = $Bits
@onready var shieldTint: Color = shieldMaterial().get_shader_parameter(&"tint")

var _shieldTween: Tween
var _dropTween: Tween


## Plays what this hit does (BattleRules.preview_hit's keys), as it lands.
func showHit(hit: Dictionary) -> void:
	if hit["miss"]:
		missed()
		return
	var damage: int = hit["damage"]
	# A covered hit that takes the last block sounds like a break too (Player.showHit).
	if hit["block_broken"] or hit["block_emptied"]:
		blockBroken()
	elif hit["blocked"]:
		blocked()
	elif hit["halved"]:
		halved()
	if damage > 0:
		hurt(damage, player.battle.player.max_hp)
	else:
		glanced()
	if hit["wounds"]:
		bleeding()


## It misses: the enemy goes past you.
func missed() -> void:
	enemies.current().lungePast()
	swing(WHIFF_PATH, WHIFF_WIDTH, WHIFF_COLOR)
	effectPlayed.emit(Effect.WHIFF)


## Your block covers it: the shield takes it.
func blocked() -> void:
	joltShield()


## Your block takes half of it: so does this.
func halved() -> void:
	joltShield()


## None of your block is left: the shield shatters.
func blockBroken() -> void:
	shatterShield()


## It takes HP from you: the slash, wider with the damage, and the red edge.
func hurt(damage: int, max_hp: int) -> void:
	enemies.current().lungeHome(false)
	var share: float = clampf(float(damage) / maxi(max_hp, 1), 0.0, 1.0)
	swing(SLASH_PATH, lerpf(THINNEST, WIDEST, share), SLASH_COLOR)
	effectPlayed.emit(Effect.SLASH)
	edge.hurt(damage, max_hp)
	effectPlayed.emit(Effect.RED_EDGE)


## It lands and takes nothing: the enemy bounces off, the slash is the shield's.
func glanced() -> void:
	enemies.current().lungeHome(true)
	swing(SLASH_PATH, GLANCE_WIDTH, HitPops.BLOCK_COLOR)
	effectPlayed.emit(Effect.SLASH)


## It leaves you bleeding.
func bleeding() -> void:
	drip(BLEED_DROPS)
	if _dropTween != null:
		_dropTween.kill()
	var drop: TextureRect = player.drop
	drop.pivot_offset = drop.custom_minimum_size / 2.0
	drop.scale = Vector2.ONE * JOLT_SCALE
	_dropTween = create_tween()
	_dropTween.tween_property(drop, "scale", Vector2.ONE, JOLT_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	effectPlayed.emit(Effect.BLEED)


## The bleed tick took its HP.
func bleedTick() -> void:
	drip(DRIP_DROPS)
	effectPlayed.emit(Effect.DRIP)


## Everything as if nothing had happened, at once: something opens over the
## battle, or it starts again.
func clear() -> void:
	slash.clear()
	edge.clear()
	for bit: Node in bits.get_children():
		bit.queue_free()
	if _shieldTween != null:
		_shieldTween.kill()
	if _dropTween != null:
		_dropTween.kill()
	player.drop.scale = Vector2.ONE
	setShield(Vector2.ONE, 0.0, 0.0)
	player.shield.modulate.a = 1.0
	player.hp_lag.reset()
	enemies.rest()


func swing(path: Array[Vector2], width: float, color: Color) -> void:
	slash.swing(path[0], path[1], path[2], width, color)


func joltShield() -> void:
	if _shieldTween != null:
		_shieldTween.kill()
	player.shield.modulate.a = 1.0
	_shieldTween = create_tween()
	_shieldTween.tween_method(joltedBy, 1.0, 0.0, JOLT_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	joltedBy(1.0)
	effectPlayed.emit(Effect.SHIELD_JOLT)


## The shield as far into its jolt as `amount`, from 1 back to 0.
func joltedBy(amount: float) -> void:
	setShield(Vector2.ONE * lerpf(1.0, JOLT_SCALE, amount), JOLT_TILT * amount, clampf(amount, 0.0, 1.0))


func setShield(at_scale: Vector2, tilt: float, whiteness: float) -> void:
	var shield: TextureRect = player.shield
	shield.pivot_offset = shield.size / 2.0
	shield.scale = at_scale
	shield.rotation = tilt
	shieldMaterial().set_shader_parameter(&"tint", shieldTint.lerp(Color.WHITE, whiteness))


func shieldMaterial() -> ShaderMaterial:
	return player.shield.material as ShaderMaterial


## Its pieces fly off and fall; the shield is there again when they are gone.
func shatterShield() -> void:
	if _shieldTween != null:
		_shieldTween.kill()
	setShield(Vector2.ONE, 0.0, 0.0)
	var picture: Rect2 = shieldPicture()
	for corners: Array in PIECES:
		throwPiece(picture, PackedVector2Array(corners))
	player.shield.modulate.a = 0.0
	_shieldTween = create_tween()
	_shieldTween.tween_property(player.shield, "modulate:a", 1.0, SHIELD_BACK_SECONDS - SHARD_SECONDS / 2.0).set_delay(SHARD_SECONDS / 2.0)
	effectPlayed.emit(Effect.SHIELD_SHATTER)


## Where the shield's picture is drawn: whole, in the middle of its box.
func shieldPicture() -> Rect2:
	var box: Rect2 = Rect2(player.shield.global_position, player.shield.size)
	var art: Vector2 = player.shield.texture.get_size()
	var drawn: Vector2 = art * minf(box.size.x / art.x, box.size.y / art.y)
	return Rect2(box.get_center() - drawn / 2.0, drawn)


func throwPiece(picture: Rect2, corners: PackedVector2Array) -> void:
	var shape: PackedVector2Array = PackedVector2Array([CRACK])
	shape.append_array(corners)
	var middle: Vector2 = Vector2.ZERO
	for corner: Vector2 in shape:
		middle += corner / shape.size()
	var polygon: PackedVector2Array = PackedVector2Array()
	var uv: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in shape:
		polygon.append((corner - middle) * picture.size)
		uv.append(corner * player.shield.texture.get_size())
	var piece: Polygon2D = Polygon2D.new()
	piece.texture = player.shield.texture
	piece.material = player.shield.material
	piece.polygon = polygon
	piece.uv = uv
	bits.add_child(piece)
	piece.global_position = picture.position + middle * picture.size
	var out: Vector2 = (middle - CRACK).normalized()
	var way: Tween = piece.create_tween().set_parallel()
	way.tween_property(piece, "position:x", piece.position.x + out.x * SHARD_REACH + SHARD_DRIFT, SHARD_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	way.tween_property(piece, "position:y", piece.position.y + out.y * SHARD_REACH / 2.0 + SHARD_FALL, SHARD_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	way.tween_property(piece, "scale", Vector2.ONE * SHARD_SCALE, SHARD_SECONDS)
	way.tween_property(piece, "rotation", signf(out.x) * PI, SHARD_SECONDS)
	way.tween_property(piece, "modulate:a", 0.0, SHARD_SECONDS / 2.0).set_delay(SHARD_SECONDS / 2.0)
	way.chain().tween_callback(piece.queue_free)


## `count` drops fall, one after another, from the bleeding line's drop.
func drip(count: int) -> void:
	# The line may have come up only now, its row not laid out yet: it is first.
	var from: Vector2 = player.bleeding_line.global_position + player.drop.custom_minimum_size / 2.0
	for i: int in count:
		var drop: Sprite2D = Sprite2D.new()
		drop.texture = player.drop.texture
		drop.modulate = player.drop.modulate
		drop.scale = Vector2.ONE * DROP_SCALE
		drop.visible = false
		bits.add_child(drop)
		drop.global_position = from + Vector2(DROP_SPREAD * (i % 3 - 1), 0.0)
		var way: Tween = drop.create_tween()
		way.tween_interval(DROP_STEP * i)
		way.tween_callback(drop.show)
		way.tween_property(drop, "position:y", drop.position.y + DROP_FALL, DROP_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		way.parallel().tween_property(drop, "modulate:a", 0.0, DROP_SECONDS / 2.0).set_delay(DROP_SECONDS / 2.0)
		way.tween_callback(drop.queue_free)
