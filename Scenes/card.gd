class_name Card
extends Node2D
## A card node: shows its CardData in a pile, the hand, the deck viewer or the
## forge. Playing it is the battle scene's job; forging it is the ForgeSlot's.

## How far up a pointed-at card is drawn, in pixels.
const LIFT: float = 26.0
## Lifted, a card is drawn over its neighbours and their numbers.
const LIFTED_Z: int = 2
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
## How far up the card is drawn now, 0 to LIFT.
var lift: float = 0.0:
	set = setLift
## The hit area's height at rest, from the scene.
var restHitHeight: float = 0.0
## The level label's scale in the hand and the piles, from the scene.
var restLevelScale: float = 1.0
## In its place in the forge.
var inForge: bool = false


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
		(get_parent() as HandCards).cardAction(self)


func _on_area_2d_mouse_entered() -> void:
	pointAt(true)


func _on_area_2d_mouse_exited() -> void:
	pointAt(false)


func pointAt(on: bool) -> void:
	pointed = on
	if state > 0:
		(get_parent() as HandCards).cardPointed(self)


## Lifts the card out of the hand, in front of the others, or puts it back.
## Animate `lift` here to ease it: the hit area follows at every step.
func setLifted(on: bool) -> void:
	lift = LIFT if on else 0.0
	z_index = defaultZ + LIFTED_Z if on else defaultZ


## Draws the card `value` pixels above its place. Its hit area grows up with
## it and still covers the place itself, so a mouse at the card's bottom edge
## stays on it.
func setLift(value: float) -> void:
	position.y += lift - value
	lift = value
	hitRect().size.y = restHitHeight + value
	hit_shape.position.y = value / 2.0


func hitRect() -> RectangleShape2D:
	return hit_shape.shape as RectangleShape2D


## Where the card's picture is on screen now.
func drawnRect() -> Rect2:
	var picture: Texture2D = card_sprite.sprite_frames.get_frame_texture(card_sprite.animation, 0)
	var drawn: Vector2 = picture.get_size() * card_sprite.global_scale
	return Rect2(global_position - drawn / 2.0, drawn)


func removeParent() -> void:
	get_parent().remove_child(self)


func removeFromPlay() -> void:
	pointed = false
	setLifted(false)
	visible = false
	state = 0


func addToHand(at: Vector2) -> void:
	setForgeLook(false)
	pointed = false
	setLifted(false)
	global_position = at
	state = 1
	visible = true
	updateHUD()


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
		lbl_buff_level.text = str("Lvl", data.buff_level)


## Shows the card in a pile being looked through, or in its place in the forge.
func view(at: Vector2, flForge: bool = false) -> void:
	z_index = 10
	setForgeLook(flForge)
	global_position = at
	visible = true
	updateHUD()


func hideCard() -> void:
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
