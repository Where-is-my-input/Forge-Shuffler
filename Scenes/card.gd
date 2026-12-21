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

var _flight: Tween
var _lifting: Tween


func _ready() -> void:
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
	if click != null && !click.pressed && state > 0:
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


## The upright box around the card's picture on screen now.
func drawnRect() -> Rect2:
	var picture: Vector2 = card_sprite.sprite_frames.get_frame_texture(card_sprite.animation, 0).get_size()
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
## full size, solid, not lifted. Every way to put a card somewhere starts here.
func still() -> void:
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


## Shows everything the card is now, after the forge changed it.
func showData() -> void:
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
	scale = Vector2.ONE * (ForgeSlot.CARD_SCALE if on else 1.0)
	lbl_lvl.scale = Vector2.ONE * (FORGE_LEVEL_SCALE if on else restLevelScale)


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
