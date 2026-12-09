extends Node

signal cardAction(Card: Node2D)
signal enemyAction(Enemy: Node2D)
signal enemyDead()
signal gameOver()
signal oreSpent()
signal regenerateOreSpent()
signal buffLvlOreSpent()
const MAIN_SCENE : PackedScene = preload("res://Scenes/main_menu.tscn")

const STARTING_ORES: int = 0
const STARTING_REGENERATE_ORES: int = 3
const STARTING_BUFF_ORES: int = 5

var ores: int = STARTING_ORES
var regenerateOres: int = STARTING_REGENERATE_ORES
var buffLvlOres: int = STARTING_BUFF_ORES
var deck

func newGame() -> void:
	ores = STARTING_ORES
	regenerateOres = STARTING_REGENERATE_ORES
	buffLvlOres = STARTING_BUFF_ORES

func setDeck(cards):
	deck = cards
