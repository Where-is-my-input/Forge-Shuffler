class_name Cemetery
extends Node2D
## The discard pile's card nodes, in the BattleModel's discard pile order.

@onready var text_edit: Label = $TextEdit
@onready var cemetery_cards: Node = $CemeteryCards
@onready var picture: PileButton = $CemeteryDraw


func _ready() -> void:
	cemetery_cards.child_order_changed.connect(showCount)
	showCount()


## The counter: called whenever a card joins or leaves the pile.
func showCount() -> void:
	# Also emitted while the scene is being freed, the label maybe already gone.
	if is_inside_tree():
		text_edit.text = tr("Discard %d") % getCemeterySize()


func getCemeterySize() -> int:
	return cemetery_cards.get_child_count()


func getCards() -> Array[Card]:
	var nodes: Array[Card] = []
	nodes.assign(cemetery_cards.get_children())
	return nodes


## The middle of the pile's picture: played hands slide here.
func middle() -> Vector2:
	return picture.middle()


## A card landed on the pile.
func bump() -> void:
	picture.bump()


func addCard(card: Card) -> void:
	cemetery_cards.add_child(card)
