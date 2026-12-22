class_name Card
extends Node2D
## A card node: shows its CardData in a pile, the hand, the deck viewer or the
## forge. Playing it is the battle scene's job; forging it is the ForgeSlot's.

## Whether the card is on its way somewhere: dealt into the hand, or leaving it.
enum Motion { NONE, DEALT, LEAVING }

## How far up a pointed-at card is drawn, in pixels, and how long it takes.
const LIFT: float = 26.0
const LIFT_SECONDS: float = 0.09
## Lifted, a card is drawn over its neighbours and their numbers.
const LIFTED_Z: int = 2
## On the piles the card is as big as their pictures' cards.
const PILE_SCALE: float = 0.8
## A played card fades over this last share of its flight.
const FADE_SHARE: float = 0.2
## The level label's scale in the forge: 13 px on screen.
const FORGE_LEVEL_SCALE: float = 0.28

## Struck in the forge: this much smaller, pushed down and leaning by turns, then
## it springs back.
const STRIKE_SQUASH: float = 0.09
const STRIKE_PUSH: Vector2 = Vector2(0, 5)
const STRIKE_LEAN: float = 0.035
const STRIKE_SECONDS: float = 0.24
## Its power jumps to this much bigger, in gold, and settles.
const TICK_SCALE: float = 1.6
const TICK_SECONDS: float = 0.3
## Regenerated: once round, face to back to the new face. Never thinner than this
## share of its width, edge on.
const TURN_SECONDS: float = 0.5
const THINNEST: float = 0.02
## A buff unlocked: this much of the gold covers it, kept up for a little longer
## than a held button takes to come round again (so it glows, and doesn't flicker),
## then fading.
const GILT: float = 0.7
const GILT_HOLD: float = 0.14
const GILT_SECONDS: float = 0.4
const GILT_SHADER: Shader = preload("res://Scenes/hit_flash.gdshader")

var defaultZ: int = z_index
## What the card is. The deck gives each node its data before adding it.
var data: CardData = CardData.new()

@onready var text_edit: Label = $TextEdit
@onready var card_sprite: AnimatedSprite2D = $cardSprite
@onready var lbl_buff: Label = $lblBuff
@onready var lbl_buff_level: Label = $lblBuffLevel
@onready var lbl_lvl: Label = $lblLvl
@onready var aud_forging: AudioStreamPlayer2D = $ForgingSounds/audForging
@onready var aud_forging_2: AudioStreamPlayer2D = $ForgingSounds/audForging2
@onready var aud_forging_3: AudioStreamPlayer2D = $ForgingSounds/audForging3
@onready var aud_forging_4: AudioStreamPlayer2D = $ForgingSounds/audForging4
@onready var hit_shape: CollisionShape2D = $Area2D/CollisionShape2D
## Its back, over all of it: only seen as it turns over.
@onready var back: Sprite2D = $Back
## Where its power is written, from the scene.
@onready var restPowerPlace: Vector2 = text_edit.position
@onready var restPowerScale: Vector2 = text_edit.scale

## 1 while in the hand (clickable), 0 elsewhere.
var state: int = 0
## The mouse is on the card.
var pointed: bool = false
## Where the card is when it isn't lifted. Move the card with this, not with
## `position`.
var place: Vector2 = Vector2.ZERO:
	set = setPlace
## Raised for the preview, or on its way up.
var lifted: bool = false
## How far up the card is drawn now, 0 to LIFT.
var lift: float = 0.0:
	set = setLift
var motion: Motion = Motion.NONE
## Its place in the hand and how it leans there, from deal().
var handPlace: Vector2 = Vector2.ZERO
var handTilt: float = 0.0
## The hit area's height at rest, from the scene.
var restHitHeight: float = 0.0
## The level label's scale in the hand and the piles, from the scene.
var restLevelScale: float = 1.0
## In its place in the forge.
var inForge: bool = false

## What the forge's effects do to it, each from 1 (just started) to 0 (at rest),
## and how far round it has turned, from 0 to 1. placeForged() adds them up.
var strike: float = 0.0:
	set(value):
		strike = value
		placeForged()
var turned: float = 0.0:
	set = setTurned
## How much of the jump its power still has to settle, and of the gold to fade.
var tick: float = 0.0:
	set = setTick
var gilt: float = 0.0:
	set = setGilt
## It is turning over, and the old card's face is still on this side.
var oldFace: bool = false

var _flight: Tween
var _lifting: Tween
var _striking: Tween
var _turning: Tween
var _gilding: Tween
var _strikeSide: float = 1.0
var _giltMaterial: ShaderMaterial


func _ready() -> void:
	back.texture = ReshuffleFlight.DECK_ART
	back.region_enabled = true
	back.region_rect = ReshuffleFlight.BACK_REGION
	back.scale = facePicture() * card_sprite.scale / ReshuffleFlight.BACK_REGION.size
	restHitHeight = hitRect().size.y
	restLevelScale = lbl_lvl.scale.x
	updateBuff()
	setSprite()


func setSprite() -> void:
	match data.kind:
		CardData.Kind.ATTACK:
			card_sprite.animation = "attack"
		CardData.Kind.HEAL:
			card_sprite.animation = "heal"
		CardData.Kind.MAGIC:
			card_sprite.animation = "magic"
		CardData.Kind.BLOCK:
			card_sprite.animation = "block"


func _on_area_2d_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null && click.button_index == MOUSE_BUTTON_LEFT && !click.pressed && state > 0:
		(get_parent() as HandCards).cardClicked(self)


func _on_area_2d_mouse_entered() -> void:
	pointAt(true)


func _on_area_2d_mouse_exited() -> void:
	pointAt(false)


func pointAt(on: bool) -> void:
	pointed = on
	if state > 0:
		(get_parent() as HandCards).cardPointed(self)


## Lifts the card out of the hand, in front of the others, or puts it back:
## in front at once, the rest in LIFT_SECONDS. The hit area follows `lift` at
## every step.
func setLifted(on: bool) -> void:
	lifted = on
	z_index = defaultZ + LIFTED_Z if on else defaultZ
	if _lifting != null:
		_lifting.kill()
	_lifting = create_tween()
	_lifting.tween_property(self, "lift", LIFT if on else 0.0, LIFT_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Puts the card back in its place at once.
func dropLift() -> void:
	if _lifting != null:
		_lifting.kill()
	_lifting = null
	lifted = false
	z_index = defaultZ
	lift = 0.0


## Draws the card `value` pixels above its place, along its own upright. Its
## hit area grows up with it and still covers the place itself, so a mouse at
## the card's bottom edge stays on it.
func setLift(value: float) -> void:
	lift = value
	hitRect().size.y = restHitHeight + value
	hit_shape.position.y = value / 2.0
	position = liftedPosition(lift)


func setPlace(at: Vector2) -> void:
	place = at
	position = liftedPosition(lift)


## Where the card is when it's lifted this far.
func liftedPosition(by: float) -> Vector2:
	return place + Vector2.UP.rotated(rotation) * by


func hitRect() -> RectangleShape2D:
	return hit_shape.shape as RectangleShape2D


## The size of its art.
func facePicture() -> Vector2:
	return card_sprite.sprite_frames.get_frame_texture(card_sprite.animation, 0).get_size()


## The upright box around the card's picture on screen now.
func drawnRect() -> Rect2:
	var picture: Vector2 = facePicture()
	return card_sprite.global_transform * Rect2(-picture / 2.0, picture)


## The same once it's all the way up.
func liftedRect() -> Rect2:
	var drawn: Rect2 = drawnRect()
	drawn.position += liftedPosition(LIFT) - position
	return drawn


func removeParent() -> void:
	get_parent().remove_child(self)


## The card leaves the hand: it can't be pointed at or played any more. It
## stays drawn where it is until flyTo(), slideTo() or hideCard().
func takeFromHand() -> void:
	pointed = false
	state = 0


## Deals the card into the hand: after `delay` it leaves the deck pile at
## `from` and flies to its place `at`, leaning by `tilt`. Then calls `landed`.
func deal(from: Vector2, at: Vector2, tilt: float, delay: float, seconds: float, landed: Callable) -> void:
	hideCard()
	pointed = false
	state = 1
	updateHUD()
	handPlace = at
	handTilt = tilt
	motion = Motion.DEALT
	place = from
	scale = Vector2.ONE * PILE_SCALE
	_flight = create_tween()
	_flight.tween_interval(delay)
	_flight.tween_callback(leavePile)
	_flight.tween_property(self, "place", at, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_flight.parallel().tween_property(self, "rotation", tilt, seconds)
	_flight.parallel().tween_property(self, "scale", Vector2.ONE, seconds)
	_flight.tween_callback(arrive.bind(landed))


## It's this card's turn to leave the deck pile.
func leavePile() -> void:
	visible = true
	Sfx.play(BattleSounds.CARD_DEAL)


## Its flight is over. (One callback: land() ends the tween that calls it.)
func arrive(landed: Callable) -> void:
	land()
	landed.call()


## Puts the card in its place in the hand, wherever it was on the way.
func land() -> void:
	still()
	place = handPlace
	rotation = handTilt
	visible = true


## Played: the card flies to `target`, in front of everything, and is gone.
## Then calls `landed`.
func flyTo(target: Vector2, end_scale: float, seconds: float, landed: Callable) -> void:
	startLeaving()
	z_index = defaultZ + LIFTED_Z
	_flight.tween_property(self, "place", target, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_flight.parallel().tween_property(self, "rotation", 0.0, seconds)
	_flight.parallel().tween_property(self, "scale", Vector2.ONE * end_scale, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_flight.parallel().tween_property(self, "modulate:a", 0.0, seconds * FADE_SHARE).set_delay(seconds * (1.0 - FADE_SHARE))
	_flight.tween_callback(leaveTable.bind(landed))


## Not played: after `delay` the card slides onto the discard pile at `to`,
## then calls `landed`.
func slideTo(to: Vector2, delay: float, seconds: float, landed: Callable) -> void:
	startLeaving()
	_flight.tween_interval(delay)
	_flight.tween_property(self, "place", to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_flight.parallel().tween_property(self, "rotation", 0.0, seconds)
	_flight.parallel().tween_property(self, "scale", Vector2.ONE * PILE_SCALE, seconds)
	_flight.tween_callback(leaveTable.bind(landed))


## It got where it was going: the discard pile, or what it was played on.
func leaveTable(landed: Callable) -> void:
	hideCard()
	landed.call()


## A flight out of the hand starts from where the card is drawn now, lifted
## or not.
func startLeaving() -> void:
	var from: Vector2 = position
	var tilt: float = rotation
	still()
	place = from
	rotation = tilt
	visible = true
	motion = Motion.LEAVING
	_flight = create_tween()


## Ends any motion where it is and undoes what it left on the card: upright,
## full size, solid, not lifted, and nothing of the forge's effects. Every way to
## put a card somewhere starts here.
func still() -> void:
	endForging()
	if _flight != null:
		_flight.kill()
	_flight = null
	motion = Motion.NONE
	dropLift()
	rotation = 0.0
	scale = Vector2.ONE
	modulate.a = 1.0


func updateHUD() -> void:
	text_edit.text = str(data.power)
	lbl_lvl.text = tr("Lvl %d") % data.level if inForge else str(data.level)


## Shows everything the card is now, after the forge changed it. While it turns over
## the old face stays until it's out of sight (setTurned).
func showData() -> void:
	if oldFace:
		return
	setSprite()
	updateBuff()
	updateHUD()


## Shows the buff's name and level once it's on.
func updateBuff() -> void:
	lbl_buff.visible = data.buff_active
	lbl_buff_level.visible = data.buff_active
	if data.buff_active:
		lbl_buff.text = tr(CardData.BUFF_NAMES[data.buff])
		lbl_buff_level.text = tr("Lvl%d") % data.buff_level


## Shows the card in a pile being looked through, or in its place in the forge.
func view(at: Vector2, flForge: bool = false) -> void:
	still()
	z_index = 10
	setForgeLook(flForge)
	place = at
	visible = true
	updateHUD()


func hideCard() -> void:
	still()
	visible = false
	setForgeLook(false)


## In the forge a card is a little smaller, and its level, which the buff line
## there counts, is spelled out and larger.
func setForgeLook(on: bool) -> void:
	inForge = on
	if on:
		placeForged()
	else:
		scale = Vector2.ONE
	lbl_lvl.scale = Vector2.ONE * (FORGE_LEVEL_SCALE if on else restLevelScale)


## Puts the card where the forge's effects have it now: in its place, upright and at
## its size there when nothing plays. The only thing that moves a forged card.
func placeForged() -> void:
	if !inForge:
		return
	var height: float = ForgeSlot.CARD_SCALE * (1.0 - STRIKE_SQUASH * strike)
	scale = Vector2(height * maxf(absf(cos(TAU * turned)), THINNEST), height)
	rotation = STRIKE_LEAN * _strikeSide * strike
	position = place + STRIKE_PUSH * strike


## The hammer hit it: it bounces and its power ticks up. Struck again before it's
## at rest, it starts over.
func strikeIt() -> void:
	if _striking != null:
		_striking.kill()
	_strikeSide = -_strikeSide
	strike = 1.0
	tick = 1.0
	_striking = create_tween().set_parallel()
	_striking.tween_property(self, "strike", 0.0, STRIKE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_striking.tween_property(self, "tick", 0.0, TICK_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func setTick(left: float) -> void:
	tick = left
	text_edit.scale = restPowerScale * lerpf(1.0, TICK_SCALE, left)
	# Bigger from its middle.
	text_edit.position = restPowerPlace + text_edit.size * (restPowerScale - text_edit.scale) / 2.0
	colourPower()


## Its power is gold as it jumps, but not on a card that is gold itself.
func colourPower() -> void:
	text_edit.self_modulate = Color.WHITE.lerp(HitPops.WEAKNESS_COLOR, minf(tick * 2.0, 1.0) * (1.0 - gilt))


## Its data is a new card's already: it turns once round, the old face, its back,
## then the new one. Asked again on the way it goes on, back the way it came if it
## was past its back, so the last one is what it ends on.
func turnOver() -> void:
	if _turning != null:
		_turning.kill()
	if turned >= 0.5:
		turned = 1.0 - turned
	oldFace = true
	_turning = create_tween()
	_turning.tween_property(self, "turned", 1.0, TURN_SECONDS * (1.0 - turned))
	_turning.tween_property(self, "turned", 0.0, 0.0)


func setTurned(value: float) -> void:
	turned = value
	if oldFace && turned >= 0.5:
		oldFace = false
		showData()
	back.visible = turned > 0.25 && turned < 0.75
	placeForged()


## Its buff came on or went up: it lights up in gold.
func gild() -> void:
	if _gilding != null:
		_gilding.kill()
	gilt = 1.0
	_gilding = create_tween()
	_gilding.tween_property(self, "gilt", 0.0, GILT_SECONDS).set_delay(GILT_HOLD)


func setGilt(left: float) -> void:
	gilt = left
	colourPower()
	if left <= 0.0:
		card_sprite.material = null
		return
	if _giltMaterial == null:
		_giltMaterial = ShaderMaterial.new()
		_giltMaterial.shader = GILT_SHADER
		_giltMaterial.set_shader_parameter(&"tint", HitPops.WEAKNESS_COLOR)
	_giltMaterial.set_shader_parameter(&"flash", GILT * left)
	card_sprite.material = _giltMaterial


## Ends the forge's effects on it at once: it is in its place as if nothing had
## played, showing what it is now.
func endForging() -> void:
	for playing: Tween in [_striking, _turning, _gilding] as Array[Tween]:
		if playing != null:
			playing.kill()
	_striking = null
	_turning = null
	_gilding = null
	if oldFace:
		oldFace = false
		showData()
	strike = 0.0
	turned = 0.0
	tick = 0.0
	gilt = 0.0


## A random hammer sound (Godot's global generator: not a game rule).
func playForgingSfx() -> void:
	match randi_range(0, 3):
		0:
			aud_forging.play()
		1:
			aud_forging_2.play()
		2:
			aud_forging_3.play()
		3:
			aud_forging_4.play()
