extends Node
## The autoload "Global": the one random number generator every game rule
## draws from, the forge's ore stock, and the signals the battle scenes talk
## through (they are emitted from other scripts, hence the warning_ignores).

@warning_ignore("unused_signal")
signal cardAction(card: Node2D)
@warning_ignore("unused_signal")
signal enemyAction(enemy: Node2D)
@warning_ignore("unused_signal")
signal enemyDead()
@warning_ignore("unused_signal")
signal gameOver()
@warning_ignore("unused_signal")
signal oreSpent()
@warning_ignore("unused_signal")
signal regenerateOreSpent()
@warning_ignore("unused_signal")
signal buffLvlOreSpent()

## Every game rule draws from this one generator: the deck's draw order, card
## and enemy rolls, the enemy's hits, ore rewards and Regenerate. Randomized
## when the game starts; seed_rng() replays a run. Sounds (which hammer, which
## game-over jingle) draw from Godot's global generator instead, so they never
## shift a replay.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Ore, buff ore and regenerate ore: kept across Restart, refilled by newGame().
var stock: OreStock = OreStock.new()
## The player's Deck node, kept across Restart.
var deck: Deck
## The battle's scene, once the main menu has loaded it (MainMenu.prepareBattle): Play opens
## it from here.
var battleScene: PackedScene

## stock.ores, under its jam-build name.
var ores: int:
	get:
		return stock.ores
	set(value):
		stock.ores = value
## stock.regenerate_ores, under its jam-build name.
var regenerateOres: int:
	get:
		return stock.regenerate_ores
	set(value):
		stock.regenerate_ores = value
## stock.buff_ores, under its jam-build name.
var buffLvlOres: int:
	get:
		return stock.buff_ores
	set(value):
		stock.buff_ores = value


func _init() -> void:
	rng.randomize()


## Restarts the game's random numbers from `value`: the same seed and the same
## choices play the same run.
func seed_rng(value: int) -> void:
	rng.seed = value


## Play from the main menu: a new ore stock.
func newGame() -> void:
	stock.reset()


func setDeck(cards: Deck) -> void:
	deck = cards
