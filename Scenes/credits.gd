extends Node2D

const MAIN_MENU_SCENE: String = "res://Scenes/main_menu.tscn"


func _on_btn_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
