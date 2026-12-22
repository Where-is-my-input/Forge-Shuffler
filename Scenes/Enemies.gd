class_name Enemies
extends Node
## Holds the current enemy's node.

const EnemyBase: PackedScene = preload("res://Scenes/enemy.tscn")

@onready var main: BattleScene = $"../.."


func current() -> Enemy:
	return get_child(0) as Enemy


## The one that is there to stay: as a new one comes, the old one may still be going.
func newest() -> Enemy:
	return get_child(-1) as Enemy if get_child_count() > 0 else null


## A card hit the enemy (BattleRules.preview_card's keys).
func showHit(played: Dictionary) -> void:
	current().showHit(played)


## Rolls the floor's enemy (BattleModel.new_enemy) and shows it.
func newEnemy() -> void:
	var generateNewEnemy: Enemy = EnemyBase.instantiate() as Enemy
	self.add_child(generateNewEnemy)
	generateNewEnemy.setup(main.battle.new_enemy())


## Where a card that hits the enemy flies to.
func middle() -> Vector2:
	return current().middle()


## The enemy's hit lands in `seconds`.
func windUp(seconds: float) -> void:
	current().windUp(seconds)


func playTurn() -> void:
	current().playTurn()


## You died before its hit landed: it goes back to its place.
func standDown() -> void:
	current().standDown()


## Where a killed enemy falls to.
func fallenAt() -> Vector2:
	return current().fallenAt()


## The enemy stops where it belongs, or is gone if it was killed, if there is one.
func rest() -> void:
	if get_child_count() > 0:
		current().rest()


func restart() -> void:
	get_child(0).queue_free()
	newEnemy()


## A Heal card fed the enemy (BattleRules.preview_card's keys).
func showHeal(played: Dictionary) -> void:
	current().showHeal(played)


## A card is pointed at (BattleRules.preview_card's keys).
func showPreview(preview: Dictionary) -> void:
	current().showPreview(preview)


func hidePreview() -> void:
	current().hidePreview()


func die() -> void:
	get_child(0).queue_free()
