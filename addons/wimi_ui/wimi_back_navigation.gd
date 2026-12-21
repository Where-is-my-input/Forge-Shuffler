class_name WimiBackNavigation
extends Node
## One Back for the whole game: Android's system Back (button or gesture),
## Esc (ui_cancel) and a pad's B all do whatever "back" already means on the
## current screen, instead of Godot's default of quitting the app from
## anywhere on Android.
##
## Register it as an autoload (any name, e.g. "BackNavigation") and turn off
## Project Settings > Application > Config > Quit On Go Back
## (application/config/quit_on_go_back=false). First match wins:
##   1. a visible node in `dismissable_group` with a dismiss() method: called
##      (a pinned card, a tooltip, a cut-scene that skips);
##   2. a visible Window (popup, dialog) inside the screen: hidden, and an
##      AcceptDialog's `canceled` emitted;
##   3. a visible, enabled BaseButton named one of `back_button_names`: its
##      pressed signal is emitted, so the screen's own handler runs;
##   4. on the main menu (`main_menu_path`, or a screen in `main_menu_group`):
##      quit_requested, and with `auto_quit` the game quits (`cancel_quits` off:
##      from Android's Back only);
##   5. otherwise nothing: a screen with a forced flow has no way back.
## So a new screen gets Back for free by naming its exit button "BackButton".
##
## A press is only taken (set_input_as_handled) when Back did something; one
## with nothing to go back to goes on to the game's other handlers. So it also
## works as a plain node inside a menu, `screen` set to that menu, beside a
## game's own Back key: while the menu is shut its Back button is hidden and
## the press reaches, say, the player's key that opens a pause menu. A Node
## gets _unhandled_input after every node later in the tree, so one deeper in
## the scene answers before an autoload does.

## Back did something: `how` is &"dismissed", &"popup", &"button" or &"quit";
## `target` the node it acted on (the screen, for quit).
signal back_handled(how: StringName, target: Node)
## Back was pressed on the main menu.
signal quit_requested

## Nodes in this group with a dismiss() method are dismissed first.
const DISMISSABLE_GROUP := &"wimi_back_dismissable"

## The group searched in step 1.
@export var dismissable_group: StringName = DISMISSABLE_GROUP
## Names of the buttons pressed in step 3, tried in order.
@export var back_button_names: PackedStringArray = PackedStringArray(["BackButton"])
## The main menu's scene file: Back there quits. Empty: only `main_menu_group`.
@export_file("*.tscn") var main_menu_path: String = ""
## A current scene in this group counts as the main menu too.
@export var main_menu_group: StringName = &"wimi_main_menu"
## Quit the game after quit_requested.
@export var auto_quit: bool = true
## Esc and a pad's B quit on the main menu too. Off: there they do nothing, and
## only Android's Back quits (one stray press would close the game).
@export var cancel_quits: bool = true
## The action that means Back (Esc). Empty: none.
@export var cancel_action: StringName = &"ui_cancel"
## A joypad button that means Back on any pad, whether or not it is mapped to
## `cancel_action`. JOY_BUTTON_INVALID: none.
@export var joypad_button: JoyButton = JOY_BUTTON_B
## Esc goes back even while a text field is being typed in. Off: the field takes
## the first Esc to end the typing, as Godot does, and the second goes back.
@export var over_fields: bool = false
## The screen searched. Null: the current scene.
@export var screen: Node = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Later this frame: the tree is telling every node now, and no node can be
		# taken out meanwhile (a Back button that changes the scene does).
		handle_back.call_deferred()


func _input(event: InputEvent) -> void:
	if over_fields and _typing() and is_back_event(event):
		_go_back()


func _unhandled_input(event: InputEvent) -> void:
	if is_back_event(event):
		_go_back()


func _go_back() -> void:
	# Read first: the screen's own handler may take this node out of the tree.
	var viewport := get_viewport()
	if handle_back(cancel_quits) != &"":
		viewport.set_input_as_handled()


## Whether `event` is a Back press: `cancel_action` or `joypad_button`.
func is_back_event(event: InputEvent) -> bool:
	if event.is_echo() or not event.is_pressed():
		return false
	if cancel_action != &"" and InputMap.has_action(cancel_action) and event.is_action_pressed(cancel_action):
		return true
	var pad := event as InputEventJoypadButton
	return pad != null and joypad_button != JOY_BUTTON_INVALID and pad.button_index == joypad_button


## Does what Back means now (see the class doc). Returns what it did:
## &"dismissed", &"popup", &"button", &"quit", or &"" for nothing. With
## `may_quit` off, Back on the main menu does nothing.
func handle_back(may_quit: bool = true) -> StringName:
	var scene := current_screen()
	if scene == null:
		return &""
	for node in get_tree().get_nodes_in_group(dismissable_group):
		var item := node as CanvasItem
		if item != null and item.is_visible_in_tree() and item.has_method(&"dismiss"):
			item.call(&"dismiss")
			back_handled.emit(&"dismissed", item)
			return &"dismissed"
	for found in scene.find_children("*", "Window", true, false):
		var window := found as Window
		if window != null and window.visible:
			window.hide()
			if window is AcceptDialog:
				(window as AcceptDialog).canceled.emit()
			back_handled.emit(&"popup", window)
			return &"popup"
	for button_name in back_button_names:
		var button := scene.find_child(button_name, true, false) as BaseButton
		if button != null and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			back_handled.emit(&"button", button)
			return &"button"
	if may_quit and is_main_menu(scene):
		back_handled.emit(&"quit", scene)
		quit_requested.emit()
		if auto_quit:
			get_tree().quit()
		return &"quit"
	return &""


## Whether the focus is on a text field being typed in.
func _typing() -> bool:
	var owner := get_viewport().gui_get_focus_owner()
	return (owner is LineEdit and (owner as LineEdit).is_editing()) or owner is TextEdit


## The screen Back acts on: `screen`, else the current scene.
func current_screen() -> Node:
	if screen != null and is_instance_valid(screen):
		return screen
	return get_tree().current_scene


## Whether `scene` is the main menu, where Back quits.
func is_main_menu(scene: Node) -> bool:
	if main_menu_group != &"" and scene.is_in_group(main_menu_group):
		return true
	return main_menu_path != "" and scene.scene_file_path == main_menu_path
