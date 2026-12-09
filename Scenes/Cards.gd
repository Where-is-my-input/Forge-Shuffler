class_name HandCards
extends Node
## The hand's card nodes, in the order they were drawn.

@onready var cemetery: Cemetery = $"../Cemetery"
@onready var player: Player = $".."


func endTurn() -> void:
	killCards()


## Every card in the hand goes to the discard pile.
func killCards() -> void:
	for n: Card in get_children():
		n.removeFromPlay()
		n.removeParent()
		cemetery.addCard(n)


func cardAction(card: Card) -> void:
	if !player.viewingCards:
		Global.cardAction.emit(card)
