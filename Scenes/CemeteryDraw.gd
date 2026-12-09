extends TextureButton

@onready var player: Player = $"../.."
@onready var cemetery: Cemetery = $".."


func _gui_input(_event: InputEvent) -> void:
	if Input.is_action_just_released("action"):
		if cemetery.getCemeterySize() > 0 && !player.viewingCards:
			player.viewCards(cemetery.getCards())
			player.deckCemeteryView = 1
