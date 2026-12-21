extends WimiTestCase
## The How to play page opens from the main menu and from the pause menu, says
## the rules, and goes back to the menu it came from, with a paused battle as
## it was.

const VIEW: Rect2 = Rect2(0, 0, 1152, 648)
const MENU_BUTTON: String = "VBoxContainer/btnHowToPlay"
const PAUSE_BUTTON: String = "MarginContainer/VBContainer/HowToPlayButton"
## The smallest text allowed on the page.
const SMALLEST_FONT: int = 16

var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	Global.rng = RandomNumberGenerator.new()
	Global.rng.seed = 7
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	Input.action_release("Pause_Exit")
	Global.rng = _original_rng
	Global.ores = _original_stock["ores"]
	Global.regenerateOres = _original_stock["regenerate_ores"]
	Global.buffLvlOres = _original_stock["buff_ores"]
	Global.deck = _original_deck if is_instance_valid(_original_deck) else null
	Engine.time_scale = 1.0
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "the page works without script or engine errors: %s" % "\n".join(errors))


func _open_main_menu() -> Node:
	var menu: Node = add_node((load("res://Scenes/main_menu.tscn") as PackedScene).instantiate())
	await settle()
	return menu


func _open_battle() -> BattleScene:
	var battle: BattleScene = add_node((load("res://Scenes/main.tscn") as PackedScene).instantiate()) as BattleScene
	await settle()
	return battle


## Presses and lets go of `key`, through the game's whole input path.
func _tap(key: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)


func _focused() -> Control:
	return tree.root.gui_get_focus_owner()


## Everything of the battle a player could see change.
func _state(battle: BattleScene) -> Array:
	var model: BattleModel = battle.battle
	return [model.player.to_dict(), model.enemy.to_dict(), model.hand.duplicate(), model.draw_pile.duplicate(),
			model.discard_pile.duplicate(), model.current_floor, Global.stock.to_dict(), Global.rng.state,
			battle.player.cards.get_children()]


func test_from_the_main_menu_and_back() -> void:
	var menu: Node = await _open_main_menu()
	var page: HowToPlay = menu.get_node("HowToPlay") as HowToPlay
	var opener: Button = menu.get_node(MENU_BUTTON) as Button
	check(opener.is_visible_in_tree() and VIEW.encloses(opener.get_global_rect()), "the main menu has the button, in the view")
	check(not page.page.is_visible_in_tree(), "the page starts closed")
	opener.pressed.emit()
	await frames(2)
	check(page.page.is_visible_in_tree(), "the button opens the page")
	check_eq(_focused(), page.btn_back, "Back is focused")
	for key: Key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB]:
		await _tap(key)
		check_eq(_focused(), page.btn_back, "%s doesn't reach the menu under the page" % OS.get_keycode_string(key))
	await _tap(KEY_ENTER)
	check(not page.visible, "Enter on Back closes it")
	check(opener.is_visible_in_tree(), "the main menu is there")
	check_eq(_focused(), opener, "with the focus back on the button")
	opener.pressed.emit()
	await _tap(KEY_ESCAPE)
	check(not page.visible, "Esc closes it too")


func test_from_the_pause_menu_and_back() -> void:
	var battle: BattleScene = await _open_battle()
	var pause: CanvasLayer = battle.player.pause_menu
	var page: HowToPlay = pause.get_node("HowToPlay") as HowToPlay
	var opener: Button = pause.get_node(PAUSE_BUTTON) as Button
	var before: Array = _state(battle)
	await _tap(KEY_ESCAPE)
	check(pause.visible and opener.is_visible_in_tree(), "Esc pauses; the pause menu has the button")
	check(not page.visible, "pausing doesn't open the page")
	for way: String in ["Back", "Esc", "a pad's B"]:
		opener.pressed.emit()
		await frames(2)
		check(page.page.is_visible_in_tree(), "%s: the page opens over the pause" % way)
		check(page.layer > pause.layer, "%s: above it" % way)
		check_eq(_focused(), page.btn_back, "%s: Back is focused" % way)
		match way:
			"Back":
				await _tap(KEY_ENTER)
			"Esc":
				await _tap(KEY_ESCAPE)
			_:
				var press: InputEventJoypadButton = InputEventJoypadButton.new()
				press.button_index = JOY_BUTTON_B
				press.pressed = true
				Input.parse_input_event(press)
				await frames(2)
		check(not page.visible, "%s closes the page" % way)
		check(pause.visible and opener.is_visible_in_tree(), "%s: the pause menu is still open" % way)
		check_eq(_focused(), opener, "%s: with the focus back on the button" % way)
		check_eq(Engine.time_scale, 0.0, "%s: still paused" % way)
		check_eq(_state(battle), before, "%s: the battle is as it was" % way)
	pause.call("_on_resume_button_pressed")
	check_eq(Engine.time_scale, 1.0, "Resume goes on with the battle")


func test_the_page_says_the_rules_inside_the_view() -> void:
	var menu: Node = await _open_main_menu()
	var page: HowToPlay = menu.get_node("HowToPlay") as HowToPlay
	page.open(null)
	await settle()
	for node: Node in page.page.find_children("*", "Control", true, false):
		var control: Control = node as Control
		check(VIEW.encloses(control.get_global_rect()), "%s %s is in the view" % [control.name, control.get_global_rect()])
		var label: Label = control as Label
		# A card's own numbers are drawn as they are in the hand.
		if label != null and not label.get_parent() is Card:
			check(label.text != "", "%s says something" % label.name)
			check(label.get_theme_font_size(&"font_size") >= SMALLEST_FONT, "%s is big enough to read" % label.name)
	var lines: Array[Node] = page.get_node("Page/Margin/Rows/Loop/Lines").get_children()
	check_eq(lines.size(), 5, "the loop is five lines")
	check_has((lines[0] as Label).text, "draw %d cards" % BattleRules.HAND_SIZE, "the first says how many cards you draw")
	var kinds: Array[CardData.Kind] = []
	for place: Node in page.get_node("Page/Margin/Rows/Cards").get_children():
		var card: Card = place.get_node("Row/Place").get_child(0) as Card
		kinds.append(card.data.kind)
		check_eq(String(place.name).to_lower(), String(card.card_sprite.animation), "%s has its own card's frame" % place.name)
		check((place as Control).get_global_rect().encloses(card.drawnRect()), "%s: the card %s is inside its box" % [place.name, card.drawnRect()])
	kinds.sort()
	check_eq(kinds.size(), CardData.Kind.size(), "one card for each type")
	for kind: int in CardData.Kind.size():
		check(kinds.has(kind), "type %d is there" % kind)
