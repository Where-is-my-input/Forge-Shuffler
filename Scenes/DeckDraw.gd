extends TextureButton

@onready var player: Player = $"../.."
@onready var deck: Deck = $".."


func _gui_input(_event: InputEvent) -> void:
	if Input.is_action_just_released("action"):
		if deck.getDeckSize() > 0 && !player.viewingCards:
			player.viewCards(deck.getCards())
			player.deckCemeteryView = 2
