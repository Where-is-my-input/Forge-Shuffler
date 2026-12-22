extends PileButton

@onready var player: Player = $"../.."
@onready var deck: Deck = $".."


func _pressed() -> void:
	if deck.getDeckSize() > 0 && !player.viewingCards:
		player.deckCemeteryView = 2
		player.viewCards(deck.getCards())
