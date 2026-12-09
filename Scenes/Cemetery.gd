class_name Cemetery
extends Node2D
## The discard pile's card nodes, in the BattleModel's discard pile order.

@onready var text_edit: Label = $TextEdit
@onready var cemetery_cards: Node = $CemeteryCards


func _process(_delta: float) -> void:
	# TODO optimize
	text_edit.text = str(getCemeterySize())


func getCemeterySize() -> int:
	return cemetery_cards.get_child_count()


func getCards() -> Array[Card]:
	var nodes: Array[Card] = []
	nodes.assign(cemetery_cards.get_children())
	return nodes


func addCard(card: Card) -> void:
	cemetery_cards.add_child(card)
