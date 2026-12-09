class_name Deck
extends Node2D
## The draw pile's card nodes, in the BattleModel's draw pile order.

const CardBase: PackedScene = preload("res://Scenes/card.tscn")

@onready var deck_cards: Node = $DeckCards
@onready var text_edit: Label = $TextEdit


func _process(_delta: float) -> void:
	# TODO optimize
	text_edit.text = str(getDeckSize())


## Makes a hidden card node for each card of a new deck, in order.
func generateDeck(pile: Array[CardData]) -> void:
	for card: CardData in pile:
		var newCard: Card = CardBase.instantiate() as Card
		newCard.visible = false
		newCard.data = card
		deck_cards.add_child(newCard)


func getCard(index: int) -> Card:
	return deck_cards.get_child(index) as Card


## The node showing `card` in the draw pile, or null.
func cardFor(card: CardData) -> Card:
	for node: Card in getCards():
		if node.data == card:
			return node
	return null


func getDeckSize() -> int:
	return deck_cards.get_child_count()


func addCard(card: Card) -> void:
	deck_cards.add_child(card)


func getCards() -> Array[Card]:
	var nodes: Array[Card] = []
	nodes.assign(deck_cards.get_children())
	return nodes


func hideCards() -> void:
	for c: Card in getCards():
		c.hideCard()
