class_name ForgeEffects
extends Node2D
## What the forge does, seen and heard, over its cards: one function per outcome,
## each saying which effect it played. The rules are done by then (ForgeSlot):
## nothing waits for these, they take no mouse and no focus, and clear() ends
## them all at once. What moves a card itself is the card's (Card.placeForged).

## An effect was played.
signal effectPlayed(effect: Effect)

enum Effect {
	## Upgrade: the hammer hits, the card bounces, its number ticks up, sparks fly.
	STRIKE,
	## A buff came on or went up: the card lights up in gold, with the buff's name.
	UNLOCK,
	## Regenerate: the card turns over into the new one.
	FLIP,
	## Not enough of an ore: its counter shakes, with a dull sound.
	REFUSED,
}

## Each strike throws this many sparks, which last this long at most.
const SPARKS: int = 14
const SPARK_SECONDS: float = 0.45
## Strikes take turns with this many bursts, so a held button (a strike every
## ForgeSlot.REPEAT_SECONDS) cuts none short and never has more in the air.
const BURSTS: int = 6
const SPARK_FALL: Vector2 = Vector2(0, 760)
const SPARK_SPEED: Vector2 = Vector2(150, 390)
const SPARK_SPREAD: float = 80.0
## A spark's streak, in pixels, and its colours as it cools.
const SPARK_SIZE: Vector2i = Vector2i(3, 13)
const SPARK_COLORS: Array[Color] = [Color("fff6c8"), Color("ffb52e"), Color(0.9, 0.25, 0.05, 0.0)]
## Where the hammer hits, from the card's middle: on the art, clear of the level and
## the power under it.
const STRIKE_AREA: Rect2 = Rect2(-30, -45, 60, 50)

## The name starts this far under the card's middle: risen, it is still clear of the
## buff the card itself shows in its corner.
const NAME_FROM: Vector2 = Vector2(0, 20)
const NAME_SIZE: int = 20
const NAME_OUTLINE: int = 10

@onready var forge: Forge = $".."
@onready var sparks: Node2D = $Sparks
@onready var names: Node2D = $Names

## The unlocks' names on screen, one for each card at most.
var _nameOf: Dictionary[Card, WimiPopText] = {}
var _nextBurst: int = 0


func _ready() -> void:
	for i: int in BURSTS:
		sparks.add_child(makeBurst())


## Upgraded: the hammer.
func upgraded(card: Card) -> void:
	card.playForgingSfx()
	card.strikeIt()
	throwSparks(card.place + STRIKE_AREA.position + STRIKE_AREA.size * Vector2(randf(), randf()))
	effectPlayed.emit(Effect.STRIKE)


## Its buff came on, or went up a level.
func unlocked(card: Card) -> void:
	card.gild()
	sayName(card, tr("%s Lvl %d") % [tr(CardData.BUFF_NAMES[card.data.buff]), card.data.buff_level])
	Sfx.play(BattleSounds.UNLOCK)
	effectPlayed.emit(Effect.UNLOCK)


## Rerolled: the old card turns over, and the new one is on the other side.
func regenerated(card: Card) -> void:
	card.turnOver()
	Sfx.play(BattleSounds.FLIP)
	effectPlayed.emit(Effect.FLIP)


## Something was asked for that there isn't enough `ore` to pay for.
func cantPay(ore: GameTheme.Ore) -> void:
	forge.counterOf(ore).shake()
	Sfx.play(BattleSounds.REFUSE)
	effectPlayed.emit(Effect.REFUSED)


## Everything at rest at once, the cards in their places: the forge closes.
func clear() -> void:
	for slot: ForgeSlot in forge.getSlots():
		slot.card.endForging()
	for burst: CPUParticles2D in getBursts():
		burst.emitting = false
		burst.visible = false
	for shown: Node in names.get_children():
		shown.queue_free()
	_nameOf.clear()
	for ore: GameTheme.Ore in GameTheme.Ore.values() as Array[GameTheme.Ore]:
		forge.counterOf(ore).still()


## The name on screen over `card`, or null.
func nameOver(card: Card) -> WimiPopText:
	if !_nameOf.has(card) || !is_instance_valid(_nameOf[card]) || _nameOf[card].is_queued_for_deletion():
		return null
	return _nameOf[card]


func getBursts() -> Array[CPUParticles2D]:
	var bursts: Array[CPUParticles2D] = []
	bursts.assign(sparks.get_children())
	return bursts


## Pops the unlock's name over the card; one still up there says the new words
## and stays, so a held button counts up in one place.
func sayName(card: Card, words: String) -> void:
	var shown: WimiPopText = nameOver(card)
	if shown != null:
		shown.say_again(words)
		return
	shown = WimiPopText.new()
	names.add_child(shown)
	shown.add_theme_constant_override(&"outline_size", NAME_OUTLINE)
	shown.say(words, HitPops.WEAKNESS_COLOR, NAME_SIZE)
	shown.start = card.place + NAME_FROM - shown.size / 2.0
	shown.go()
	_nameOf[card] = shown


func throwSparks(at: Vector2) -> void:
	var burst: CPUParticles2D = getBursts()[_nextBurst]
	_nextBurst = (_nextBurst + 1) % BURSTS
	burst.position = at
	burst.visible = true
	burst.restart()


## One strike's sparks, waiting. (CPU particles: they draw the same in the web build.)
func makeBurst() -> CPUParticles2D:
	var burst: CPUParticles2D = CPUParticles2D.new()
	burst.emitting = false
	burst.visible = false
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = SPARKS
	burst.lifetime = SPARK_SECONDS
	burst.lifetime_randomness = 0.5
	burst.local_coords = true
	burst.direction = Vector2.UP
	burst.spread = SPARK_SPREAD
	burst.gravity = SPARK_FALL
	burst.initial_velocity_min = SPARK_SPEED.x
	burst.initial_velocity_max = SPARK_SPEED.y
	burst.particle_flag_align_y = true
	burst.scale_amount_min = 0.5
	burst.scale_amount_max = 1.2
	var cooling: Gradient = Gradient.new()
	cooling.colors = PackedColorArray(SPARK_COLORS)
	cooling.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	burst.color_ramp = cooling
	burst.texture = streak()
	return burst


## A spark's picture: a plain white streak, for the ramp to colour.
static func streak() -> Texture2D:
	var image: Image = Image.create_empty(SPARK_SIZE.x, SPARK_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)
