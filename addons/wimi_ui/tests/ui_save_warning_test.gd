extends WimiTestCase
## WimiSaveWarning: a save that can't be written is told once, until one works again.

var _before: Node = null
var _screen: Control = null


func before_each() -> void:
	_before = tree.current_scene
	_new_screen()


func after_each() -> void:
	tree.current_scene = _before
	_screen.queue_free()


func _new_screen() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.free()
	_screen = Control.new()
	tree.root.add_child(_screen)
	tree.current_scene = _screen


func _dialog() -> AcceptDialog:
	return _screen.get_node_or_null(WimiSaveWarning.DIALOG_NAME) as AcceptDialog


func _report(warning: WimiSaveWarning, error: Error) -> void:
	warning.report(tree, error)
	await settle()


func test_told_once_until_a_save_works() -> void:
	var warning := WimiSaveWarning.new()
	await _report(warning, OK)
	check(_dialog() == null, "a save that works says nothing")
	await _report(warning, ERR_FILE_CANT_WRITE)
	await _report(warning, ERR_FILE_CANT_WRITE)
	if not check(_dialog() != null and _dialog().visible, "one that doesn't opens the warning"):
		return
	check_eq(_screen.find_children("*", "AcceptDialog", true, false).size(), 1, "one, however often it fails")
	check_eq(_dialog().dialog_text, warning.text, "with the reason")
	_dialog().hide()
	await settle()
	await _report(warning, ERR_FILE_CANT_WRITE)
	check(_dialog() == null, "read, it stays away while saving keeps failing")
	await _report(warning, OK)
	await _report(warning, ERR_FILE_CANT_WRITE)
	check(_dialog() != null, "failing anew after one that worked, it is told again")


func test_a_scene_left_is_not_a_warning_read() -> void:
	var warning := WimiSaveWarning.new()
	await _report(warning, ERR_FILE_CANT_WRITE)
	_new_screen()
	await _report(warning, ERR_FILE_CANT_WRITE)
	check(_dialog() != null, "the next scene has it again")
	_new_screen()
	warning.report(tree, ERR_FILE_CANT_WRITE)
	_new_screen()
	await settle()
	check(_dialog() != null, "saved on the way out: the scene that stays shows it")


func test_a_games_own_words_and_way() -> void:
	var warning := WimiSaveWarning.new()
	warning.text = "No room"
	var shown: Array[AcceptDialog] = []
	warning.show = func(dialog: AcceptDialog) -> void: shown.append(dialog)
	await _report(warning, ERR_FILE_CANT_WRITE)
	check_eq([shown.size(), shown[0].dialog_text, shown[0].visible], [1, "No room", false], "shown as the game shows things")
	shown.clear()
	warning.forget()
