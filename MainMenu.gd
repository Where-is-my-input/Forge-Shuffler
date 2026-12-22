class_name MainMenu
extends Control

const GAME_SCENE: String = "res://Scenes/main.tscn"
const CREDITS_SCENE: String = "res://Scenes/credits.tscn"

## The credits were opened from here: coming back, the focus is on their button again.
static var fromCredits: bool = false

@onready var how_to_play: HowToPlay = $HowToPlay
@onready var btn_how_to_play: Button = $VBoxContainer/btnHowToPlay
@onready var btn_credits: Button = $VBoxContainer/btnCredits


func _ready() -> void:
	Engine.time_scale = 1.0
	theme = GameTheme.get_ring_theme()
	var focus: WimiFocus = Controls.addFocus($VBoxContainer as Control)
	if fromCredits:
		focus.preferred = btn_credits
	fromCredits = false


func _on_credits_pressed() -> void:
	LoadCreditsScene()


func LoadGameScene() -> void:
	Global.newGame()
	get_tree().change_scene_to_file(GAME_SCENE)


func LoadCreditsScene() -> void:
	fromCredits = true
	get_tree().change_scene_to_file(CREDITS_SCENE)


func _on_btn_play_pressed() -> void:
	LoadGameScene()


func _on_btn_credits_pressed() -> void:
	LoadCreditsScene()


func _on_btn_how_to_play_pressed() -> void:
	how_to_play.open(btn_how_to_play)
