extends PileButton

@onready var player: Player = $"../.."
@onready var cemetery: Cemetery = $".."


func _pressed() -> void:
	if cemetery.getCemeterySize() > 0 && !player.viewingCards:
		player.deckCemeteryView = 1
		player.viewCards(cemetery.getCards())
