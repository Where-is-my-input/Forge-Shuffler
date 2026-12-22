extends Node2D

const MAIN_MENU_SCENE: String = "res://Scenes/main_menu.tscn"

@onready var page: Control = $Page
@onready var back_navigation: WimiBackNavigation = $BackNavigation


func _ready() -> void:
	page.theme = GameTheme.get_ring_theme()
	Controls.addFocus(page)
	back_navigation.screen = self


func _on_btn_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
