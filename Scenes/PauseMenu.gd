class_name PauseMenu
extends CanvasLayer
## The pause menu, over the battle or the forge. Whoever opens it stops the clock; Resume,
## Esc, Start and a pad's B start it again, and the focus goes back where it was.

@onready var rows: Control = $MarginContainer
@onready var resume_button: Button = $MarginContainer/VBContainer/ResumeButton
@onready var main_menu_button: Button = $MarginContainer/VBContainer/MainMenuButton
@onready var warning_label: Label = $"MarginContainer/VBContainer/Warning Label"
@onready var how_to_play: HowToPlay = $HowToPlay
@onready var how_to_play_button: Button = $MarginContainer/VBContainer/HowToPlayButton

## What had the focus as the menu opened.
var _before: Control = null
## The mouse is on Go to Main Menu.
var _pointed: bool = false


func _ready() -> void:
	warning_label.visible = false
	rows.theme = GameTheme.get_ring_theme()
	Controls.addFocus(rows)
	visibility_changed.connect(moveFocus)
	main_menu_button.mouse_entered.connect(setPointed.bind(true))
	main_menu_button.mouse_exited.connect(setPointed.bind(false))
	for change: Signal in [main_menu_button.focus_entered, main_menu_button.focus_exited, Controls.deviceChanged] as Array[Signal]:
		change.connect(showWarning)


func moveFocus() -> void:
	if visible:
		_before = get_viewport().gui_get_focus_owner()
		Controls.focus(resume_button)
	elif is_instance_valid(_before) && _before.is_visible_in_tree():
		Controls.focus(_before)


## The page over the menu, How to play, has had the press before this.
func _unhandled_input(event: InputEvent) -> void:
	if visible && (event.is_action_pressed(&"ui_cancel") || event.is_action_pressed(Controls.PAUSE)):
		get_viewport().set_input_as_handled()
		_on_resume_button_pressed()


func _on_resume_button_pressed() -> void:
	Engine.time_scale = 1
	visible = false


func _on_main_menu_button_pressed() -> void:
	LoadMainMenu()


func LoadMainMenu() -> void:
	get_tree().change_scene_to_file(BattleScene.MAIN_MENU_SCENE)


func setPointed(on: bool) -> void:
	_pointed = on
	showWarning()


## What Go to Main Menu loses, while it is pointed at or has the focus.
func showWarning() -> void:
	warning_label.visible = main_menu_button.has_focus() if Controls.keysLead() else _pointed


## Over the pause menu: the battle stays paused under both.
func _on_how_to_play_button_pressed() -> void:
	how_to_play.open(how_to_play_button)
