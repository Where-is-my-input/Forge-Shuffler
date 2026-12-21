class_name Deck
extends Node2D
## The draw pile's card nodes, in the BattleModel's draw pile order.

const CardBase: PackedScene = preload("res://Scenes/card.tscn")

@onready var deck_cards: Node = $DeckCards
@onready var text_edit: Label = $TextEdit
@onready var picture: PileButton = $DeckDraw


func _ready() -> void:
	deck_cards.child_order_changed.connect(showCount)
	showCount()


## The counter: called whenever a card joins or leaves the pile.
func showCount() -> void:
	# Also emitted while the scene is being freed, the label maybe already gone.
	if is_inside_tree():
		text_edit.text = tr("Deck %d") % getDeckSize()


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


## The middle of the pile's picture: cards are dealt from here.
func middle() -> Vector2:
	return picture.middle()


## Cards landed on the pile.
func bump() -> void:
	picture.bump()


func hideCards() -> void:
	for c: Card in getCards():
		c.hideCard()
