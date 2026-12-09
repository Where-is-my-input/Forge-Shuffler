class_name Forge
extends Node2D

@onready var lbl_ore: Label = $oreSprite/lblOre
@onready var main: BattleScene = $".."


func _ready() -> void:
	Global.oreSpent.connect(updateHUD)
	visible = false


func viewCards(pile: Array[Card]) -> void:
	updateHUD()
	var initialX: int = 100
	var at: Vector2 = Vector2(initialX, 150)
	var offset: Vector2 = Vector2(120, 220)
	var viewportSize: Vector2i = (get_viewport() as Window).content_scale_size
	for c: Card in pile:
		c.view(at, true)
		at.x += offset.x
		if at.x >= viewportSize.x:
			at.x = initialX
			at.y += offset.y


func updateHUD() -> void:
	lbl_ore.text = str("x", Global.ores)


func _on_continue_pressed() -> void:
	main.continueGameScene()
