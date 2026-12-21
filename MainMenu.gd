extends Control

const GAME_SCENE: String = "res://Scenes/main.tscn"
const CREDITS_SCENE: String = "res://Scenes/credits.tscn"

@onready var how_to_play: HowToPlay = $HowToPlay
@onready var btn_how_to_play: Button = $VBoxContainer/btnHowToPlay


func _ready() -> void:
	Engine.time_scale = 1.0


func _on_credits_pressed() -> void:
	LoadCreditsScene()


func LoadGameScene() -> void:
	Global.newGame()
	get_tree().change_scene_to_file(GAME_SCENE)


func LoadCreditsScene() -> void:
	get_tree().change_scene_to_file(CREDITS_SCENE)


func _on_btn_play_pressed() -> void:
	LoadGameScene()


func _on_btn_credits_pressed() -> void:
	LoadCreditsScene()


func _on_btn_how_to_play_pressed() -> void:
	how_to_play.open(btn_how_to_play)
