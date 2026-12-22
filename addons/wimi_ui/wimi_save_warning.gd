class_name WimiSaveWarning
extends RefCounted
## Tells the player when the game can't be saved, which nearly always means a full disk
## or phone. Without it the game plays on, and the progress is gone at the next start.
##
##   static var warning := WimiSaveWarning.new()
##   warning.report(get_tree(), WimiStorage.write_json(path, data))
##
## Hand it what every write returned. It says so once, and again only if saving works and then
## fails once more. The dialog is a child of the current scene, so whatever Back does with a
## dialog closes it. Leaving the scene first doesn't count as reading it: the next failed save
## shows it again.

const DIALOG_NAME := "SaveWarningDialog"

## Translated through the scene it opens over.
var title: String = "Your progress isn't being saved"
var text: String = "The game can't write its save file. The disk may be full: free some space, and the game saves again by itself as you play."
var ok_text: String = "OK"
## The width of the words, px.
var width: float = 460.0
## How it is shown: func(dialog: AcceptDialog), called once it is in the scene. For a game with
## sizes, sounds or a way of its own. The default fits it to the screen, in the middle.
var show: Callable = func(dialog: AcceptDialog) -> void: WimiDialogFit.popup(dialog)

## The player closed it, and no save has worked since.
var _told: bool = false


## `error`: what the write of a save returned.
func report(tree: SceneTree, error: Error) -> void:
	if error == OK:
		_told = false
		return
	push_warning("A save couldn't be written: %s" % error_string(error))
	if _told or tree == null:
		return
	# A game often saves and leaves the scene in the same breath: wait for the one that stays.
	await tree.process_frame
	await tree.process_frame
	_open_on(tree.current_scene)


## As if no save had failed yet.
func forget() -> void:
	_told = false


func _open_on(screen: Node) -> void:
	if _told or screen == null or screen.has_node(DIALOG_NAME):
		return
	var dialog := AcceptDialog.new()
	dialog.name = DIALOG_NAME
	dialog.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	dialog.title = screen.tr(title)
	dialog.dialog_text = screen.tr(text)
	dialog.dialog_autowrap = true
	dialog.ok_button_text = screen.tr(ok_text)
	dialog.get_label().custom_minimum_size.x = width
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			_told = true
			dialog.queue_free())
	screen.add_child(dialog)
	show.call(dialog)
