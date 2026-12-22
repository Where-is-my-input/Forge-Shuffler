class_name FloorClear
extends Node2D
## What clearing a floor looks like, until the forge opens: the banner, and the ore
## flying from where the enemy fell (behind the banner, which stays readable) to your
## counter, which ticks and counts it up as each lands.
## Nothing waits for it, and clear() ends it at once.

## The banner is read first, then the ore leaves.
const ORE_DELAY: float = 0.25
## The counter's jump as ore lands on it.
const BUMP: float = 0.25
const BUMP_SECONDS: float = 0.16

@onready var player: Player = $"../Player"
@onready var banner: FloorBanner = $Banner
@onready var flight: OreFlight = $OreFlight
@onready var counterScale: Vector2 = player.ore_sprite.scale

var _bump: Tween


func _ready() -> void:
	# Paused, the banner would sit under the menu's buttons. It is back after.
	player.pause_menu.visibility_changed.connect(hideBehindPause)


## Shows what the floor gave (BattleModel.end_floor()'s result); the ore comes from
## `from`, on screen.
func play(ended: Dictionary, from: Vector2) -> void:
	clear()
	banner.announceFloor(FloorReward.new(ended))
	var ore: int = ended["ore"]
	if ore > 0:
		player.oreOnItsWay = ore
		flight.fly(from, player.ore_sprite.global_position, ore, ORE_DELAY, oreLanded.bind(ore))


## `there` of the `ore` has reached the counter.
func oreLanded(there: int, ore: int) -> void:
	player.oreOnItsWay = ore - there
	Sfx.play(BattleSounds.ORE_TICK)
	if _bump != null:
		_bump.kill()
	growCounter(BUMP)
	_bump = create_tween()
	_bump.tween_method(growCounter, BUMP, 0.0, BUMP_SECONDS)


## Draws the counter this much bigger.
func growCounter(by: float) -> void:
	player.ore_sprite.scale = counterScale * (1.0 + by)


func hideBehindPause() -> void:
	visible = !player.pause_menu.visible


## All of it gone at once, the ore in the counter.
func clear() -> void:
	banner.clear()
	flight.clear()
	if _bump != null:
		_bump.kill()
	growCounter(0.0)
	player.oreOnItsWay = 0
