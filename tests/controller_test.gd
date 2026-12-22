extends WimiTestCase
## N16: the whole game without a mouse. A floor, a forge visit and the next battle, and
## every menu, by key events and then by a pad's; and the mouse and the keys taking over
## from each other, with one card up at most and a ring only for who needs it.

const VIEW: Vector2i = Vector2i(1152, 648)
## The waits run this much faster.
const FAST: float = 4.0
## A pad that isn't the first: any must work.
const PAD_DEVICE: int = 3
const DEVICES: Array[WimiMenuKeys.Kind] = [WimiMenuKeys.Kind.KEYBOARD, WimiMenuKeys.Kind.PAD]
const KEYS: Dictionary[String, Key] = {
	"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN,
	"confirm": KEY_ENTER, "back": KEY_ESCAPE, "pause": KEY_ESCAPE, "continue": KEY_C,
}
const BUTTONS: Dictionary[String, JoyButton] = {
	"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
	"confirm": JOY_BUTTON_A, "back": JOY_BUTTON_B, "pause": JOY_BUTTON_START, "continue": JOY_BUTTON_Y,
}

var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant
var _original_size: Vector2i
var _original_scene: Node
## What presses: the keyboard or the pad.
var _device: WimiMenuKeys.Kind = WimiMenuKeys.Kind.KEYBOARD
var _mouse_events: int = 0


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	_original_size = tree.root.size
	_original_scene = tree.current_scene
	# A headless window is tiny: at the game's size the mouse is where the tests say.
	tree.root.size = VIEW
	Global.stock.reset()
	Engine.time_scale = 1.0
	Controls.use(WimiMenuKeys.Kind.MOUSE)
	_mouse_events = 0
	tree.root.window_input.connect(_count_mouse)
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	await wait_until(func() -> bool: return not WimiHitStop.is_active())
	tree.root.window_input.disconnect(_count_mouse)
	Controls.use(WimiMenuKeys.Kind.MOUSE)
	if tree.current_scene != _original_scene:
		var left: Node = tree.current_scene
		tree.current_scene = _original_scene
		if left != null:
			left.queue_free()
			await tree.process_frame
	tree.root.size = _original_size
	Engine.time_scale = 1.0
	Global.rng = _original_rng
	Global.ores = _original_stock["ores"]
	Global.regenerateOres = _original_stock["regenerate_ores"]
	Global.buffLvlOres = _original_stock["buff_ores"]
	Global.deck = _original_deck if is_instance_valid(_original_deck) else null
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "no script or engine errors: %s" % "\n".join(errors))


# --- Helpers -----------------------------------------------------------------

func _count_mouse(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse_events += 1


func _seed(value: int) -> void:
	Global.rng = RandomNumberGenerator.new()
	Global.rng.seed = value


func _open_battle(seed_value: int = 3) -> BattleScene:
	_seed(seed_value)
	var battle: BattleScene = add_node((load("res://Scenes/main.tscn") as PackedScene).instantiate()) as BattleScene
	await tree.process_frame
	battle.player.cards.finishMotion()
	return battle


## Sends `what` down (or up), as the device in use would.
func _send(what: String, down: bool) -> void:
	if _device == WimiMenuKeys.Kind.PAD:
		var button: InputEventJoypadButton = InputEventJoypadButton.new()
		button.device = PAD_DEVICE
		button.button_index = BUTTONS[what]
		button.pressed = down
		Input.parse_input_event(button)
	else:
		_send_key(KEYS[what], down)


func _send_key(code: Key, down: bool, alt: bool = false) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.alt_pressed = alt
	key.pressed = down
	Input.parse_input_event(key)


func _press(what: String, times: int = 1) -> void:
	for again: int in times:
		for down: bool in [true, false]:
			_send(what, down)
			await frames(2)


func _point_at(at: Vector2, by: Vector2 = Vector2(40, 0)) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	motion.relative = by
	motion.screen_relative = by
	Input.parse_input_event(motion)
	await physics_frames(3)
	await frames(1)


func _click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		Input.parse_input_event(click)
		await physics_frames(2)
		await frames(1)


func _focused() -> Control:
	return tree.root.gui_get_focus_owner()


## Checks that `control` has the focus, and that it shows.
func _check_on(control: Control, message: String) -> void:
	check_eq(_focused(), control, "%s: %s" % [_name(), message])
	check(control.has_focus(true) and control.is_visible_in_tree(), "%s: %s, and it shows" % [_name(), message])


func _name() -> String:
	return "keys" if _device == WimiMenuKeys.Kind.KEYBOARD else "pad"


func _lifted(battle: BattleScene) -> Array[Card]:
	var up: Array[Card] = []
	for card: Card in battle.player.cards.get_children():
		if card.lifted:
			up.append(card)
	return up


## Checks that only `card` is up, with its preview.
func _check_up(battle: BattleScene, card: Card, message: String) -> void:
	check_eq(_lifted(battle), [card] as Array[Card], "%s: %s" % [_name(), message])
	check_eq(battle.player.preview_panel.visible, true, "%s: %s: with its preview" % [_name(), message])


func _ready_hand(battle: BattleScene) -> bool:
	return await wait_until(func() -> bool: return battle.player.cards.phase == HandCards.Phase.READY, 8.0)


## An enemy that lasts, and a player who does.
func _toughen(battle: BattleScene) -> void:
	battle.battle.enemy.max_hp = 100
	battle.battle.enemy.hp = 100
	battle.battle.enemy.attack = 1
	battle.enemies.current().setup(battle.battle.enemy)
	battle.battle.player.max_hp = 200
	battle.battle.player.hp = 100
	battle.player.updateHUD()


# --- A floor and the forge ---------------------------------------------------

func test_a_floor_the_forge_and_the_next_battle() -> void:
	for device: WimiMenuKeys.Kind in DEVICES:
		_device = device
		Controls.use(WimiMenuKeys.Kind.MOUSE)
		Global.stock.reset()
		var battle: BattleScene = await _open_battle()
		_toughen(battle)
		await _walk_the_battle(battle)
		await _play_each_kind(battle)
		await _kill(battle)
		await _forge(battle)
		await _next_battle(battle)
		check_eq(_mouse_events, 0, "%s: with no mouse event" % _name())
		battle.queue_free()
		await tree.process_frame


func _walk_the_battle(battle: BattleScene) -> void:
	var player: Player = battle.player
	var hand: HandCards = player.cards
	var cards: Array[Card] = hand.inOrder()
	check(cards[0].place.x < cards[1].place.x and cards[1].place.x < cards[2].place.x, "the hand from left to right")
	check(_lifted(battle).is_empty() and not player.hand_focus.prompt.visible, "%s: nothing is up, and no prompt, before the first press" % _name())
	await _press("confirm")
	_check_up(battle, cards[1], "the first press only lifts the middle card")
	check_eq(battle.battle.hand.size(), 3, "%s: and plays nothing" % _name())
	var pad: bool = _device == WimiMenuKeys.Kind.PAD
	check_eq(player.hand_focus.prompt.text, "A play · Start: pause" if pad else "Enter play · Esc: pause", "the prompt names the device's buttons")
	check(player.hand_focus.prompt.is_visible_in_tree(), "%s: and shows" % _name())
	await _press("right")
	_check_up(battle, cards[2], "right")
	await _press("left", 2)
	_check_up(battle, cards[0], "left twice")

	# Past the ends: the piles.
	await _press("left")
	_check_on(player.deck.picture, "past the first card, the deck")
	check(_lifted(battle).is_empty() and not player.preview_panel.visible, "%s: and the cards are down" % _name())
	await _press("confirm")
	check(player.viewingCards and player.view_cards.visible, "%s: Confirm opens the deck" % _name())
	_check_on(player.btn_close, "on its close button")
	await _press("back")
	check(not player.viewingCards, "%s: Back closes it" % _name())
	check(not player.pause_menu.visible, "%s: and does nothing else" % _name())
	_check_on(player.deck.picture, "back on the deck")
	await _press("right")
	_check_up(battle, cards[0], "right from the deck, the first card")
	await _press("right", 3)
	_check_on(player.cemetery.picture, "past the last card, the discard pile")
	await _press("confirm")
	check(not player.viewingCards, "%s: with nothing in it, it stays shut" % _name())
	await _press("left")
	_check_up(battle, cards[2], "left from it, the last card")

	# Up: the lines that say more.
	var enemy: Enemy = battle.enemies.current()
	for line: Array in [["up", enemy.lbl_trait], ["up", enemy.lbl_hit], ["left", player.lbl_block], ["right", enemy.lbl_hit], ["down", enemy.lbl_trait]]:
		var label: Label = line[1]
		var way: String = line[0]
		await _press(way)
		_check_on(label, "%s to %s" % [way, label.name])
		check(await wait_until(func() -> bool: return Controls.tip.shown_text() == label.tooltip_text, 2.0), "%s: with its hover text" % _name())
		check(not Controls.tip.shown_rect().intersects(label.get_global_rect()), "%s: beside it" % _name())
	check(_lifted(battle).is_empty(), "%s: no card is up meanwhile" % _name())
	await _press("down")
	_check_up(battle, cards[2], "down, back on the same card")
	await frames(2)
	check(not Controls.tip.is_showing(), "%s: the hover text is gone" % _name())


## Plays a card of each kind, and waits for the next hand after each.
func _play_each_kind(battle: BattleScene) -> void:
	var hand: HandCards = battle.player.cards
	for kind: int in CardData.Kind.size():
		var card: Card = hand.previewed
		if not check(card != null, "%s: a card is up in the new hand, without a press" % _name()):
			return
		check_eq(card, hand.inOrder()[1] if kind > 0 else card, "%s: the middle one" % _name())
		card.data.kind = kind as CardData.Kind
		card.data.power = 1
		card.data.buff_active = false
		var expected: Dictionary = BattleRules.preview_card(card.data, battle.battle.player, battle.battle.enemy)
		await _press("confirm")
		var model: BattleModel = battle.battle
		check_eq([model.player.hp, model.player.block, model.enemy.hp], [expected["hp_after"], expected["block_after"], expected["enemy_hp_after"]], "%s: Confirm plays the lifted card (kind %d)" % [_name(), kind])
		check(model.discard_pile.has(card.data) or model.draw_pile.has(card.data), "%s: it left the hand" % _name())
		var after: Array = [model.enemy.hp, model.player.block, model.discard_pile.size()]
		await _press("confirm")
		await _press("left")
		await _press("right")
		check_eq([model.enemy.hp, model.player.block, model.discard_pile.size()], after, "%s: nothing more can be played this turn" % _name())
		check_eq(_focused(), battle.player.hand_focus, "%s: the focus waits on the hand" % _name())
		Engine.time_scale = FAST
		check(await _ready_hand(battle), "%s: the next hand" % _name())
		Engine.time_scale = 1.0
		await frames(2)
	check(hand.previewed != null, "%s: and again" % _name())


func _kill(battle: BattleScene) -> void:
	var card: Card = battle.player.cards.previewed
	card.data.kind = CardData.Kind.ATTACK
	card.data.power = 5
	battle.battle.enemy.hp = 1
	await _press("confirm")
	check_le(battle.battle.enemy.hp, 0, "%s: the enemy falls" % _name())
	Engine.time_scale = FAST
	check(await wait_until(func() -> bool: return battle.forge.visible, 5.0), "%s: the forge opens" % _name())
	Engine.time_scale = 1.0


func _forge(battle: BattleScene) -> void:
	var forge: Forge = battle.forge
	var slots: Array[ForgeSlot] = forge.getSlots()
	Global.ores = 4
	Global.regenerateOres = 1
	Global.buffLvlOres = 1
	forge.refresh()
	await frames(2)
	var first: ForgeSlot = slots[0]
	_check_on(first.btn_upgrade, "the forge starts on the first card's Upgrade")
	check(await wait_until(func() -> bool: return Controls.tip.shown_text() == first.btn_upgrade.tooltip_text, 2.0), "%s: with what it would do" % _name())

	# Held until the ore runs out.
	var power: int = first.card.data.power
	_send("confirm", true)
	check(await wait_until(func() -> bool: return Global.ores == 0, 3.0), "%s: holding Confirm repeats Upgrade" % _name())
	check_eq(first.card.data.power, power + 4, "%s: once per ore" % _name())
	await tree.create_timer(0.25).timeout
	_send("confirm", false)
	await frames(2)
	check(first.btn_upgrade.disabled, "%s: greyed out now" % _name())
	_check_on(first.btn_upgrade, "it keeps the focus")
	check_has(Controls.tip.shown_text(), "You don't have enough ore", "%s: and says why" % _name())
	check(first.hold_timer.is_stopped(), "%s: nothing is held any more" % _name())
	forge.ore_counter.still()
	await _press("confirm")
	check(forge.ore_counter.isShaking(), "%s: pressed while grey, its counter shakes" % _name())

	# The other two, on the next card.
	await _press("right")
	await _press("down")
	var second: ForgeSlot = slots[1]
	_check_on(second.btn_buff_up, "right and down: the next card's Buff+")
	var buff: int = second.card.data.buff_level
	await _press("confirm")
	check_eq([second.card.data.buff_level, Global.buffLvlOres], [buff + 1, 0], "%s: Buff+ raises its buff" % _name())
	await _press("down")
	_check_on(second.btn_regenerate, "Regenerate")
	second.card.data.level = 9
	await _press("confirm")
	check_eq([second.card.data.level, Global.regenerateOres], [1, 0], "%s: a new card" % _name())

	# A held button stops when the focus leaves it.
	Global.ores = 1000
	forge.refresh()
	await _press("up", 2)
	_check_on(second.btn_upgrade, "back up to Upgrade")
	_send("confirm", true)
	await tree.create_timer(0.6).timeout
	await _press("down")
	var left: int = Global.ores
	check_lt(left, 999, "%s: it repeated" % _name())
	await tree.create_timer(0.3).timeout
	check_eq(Global.ores, left, "%s: the focus gone, it stops" % _name())
	_send("confirm", false)
	await frames(2)
	await _press("up")

	# Up to the counters, and down to Continue.
	await _press("up")
	_check_on(second.lbl_buff, "over the buttons, the buff line")
	check(await wait_until(func() -> bool: return Controls.tip.shown_text() == second.lbl_buff.tooltip_text, 2.0), "%s: with its hover text" % _name())
	await _press("up")
	_check_on(forge.ore_counter, "over the cards, the ores")
	await _press("right", 3)
	_check_on(forge.buff_counter, "the last one")
	await _press("down")
	check(_focused() is ForgeButton, "%s: down, a card again" % _name())
	await _press("continue")
	_check_on(forge.btn_continue, "straight to Continue")
	check(forge.visible, "%s: that press only goes there" % _name())
	await _press("up")
	check(_focused() is ForgeButton, "%s: up, back on the card" % _name())
	slots[8].btn_regenerate.grab_focus()
	await _press("down")
	_check_on(forge.btn_continue, "Continue is under the last row too")
	await _press("up")
	_check_on(slots[8].btn_regenerate, "and up goes back to where it came from")
	await _press("down")

	# The pause opens over the forge as well, and gives the focus back.
	await _press("pause")
	check(battle.player.pause_menu.visible, "%s: paused in the forge" % _name())
	await _press("continue")
	_check_on(battle.player.pause_menu.resume_button, "on Resume, whatever is pressed for the forge")
	await _press("back")
	_check_on(forge.btn_continue, "back on Continue")


func _next_battle(battle: BattleScene) -> void:
	await _press("confirm")
	check(not forge_open(battle) and battle.game_scene.visible, "%s: Continue starts the next floor" % _name())
	check_eq(battle.battle.current_floor, 1, "%s: floor 1" % _name())
	check(await _ready_hand(battle), "%s: its hand is dealt" % _name())
	await frames(2)
	_check_up(battle, battle.player.cards.inOrder()[1], "a card is up in it")
	await _press("up")
	_check_on(battle.enemies.current().lbl_trait, "up goes to the new enemy's line")
	await _press("down")
	_toughen(battle)
	await _press("confirm")
	check(battle.battle.hand.is_empty(), "%s: and a card can be played" % _name())


func forge_open(battle: BattleScene) -> bool:
	return battle.forge.visible


## Every stop in the forge is reached by the directions alone, and none leads to
## something that isn't in the forge.
func test_every_place_in_the_forge_can_be_reached() -> void:
	var battle: BattleScene = await _open_battle()
	battle.endFloor(true)
	await frames(2)
	var forge: Forge = battle.forge
	var found: Array[Control] = [_focused()]
	var at: int = 0
	while at < found.size():
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var next: Control = found[at].get_node(found[at].get_focus_neighbor(side)) as Control
			check(forge.is_ancestor_of(next) and next.is_visible_in_tree(), "%s leads to %s, in the forge" % [found[at].name, next.name])
			if not found.has(next):
				found.append(next)
		at += 1
	check_eq(found.size(), 15 * 4 + 3 + 1, "a buff line and three buttons for each card, three ores and Continue")


# --- The menus ---------------------------------------------------------------

func _scene() -> Node:
	return tree.current_scene


## Presses Confirm on what opens the scene at `path`, and waits for it.
func _confirm_to(path: String) -> bool:
	await _press("confirm")
	var opened: bool = await wait_until(func() -> bool: return _scene() != null and _scene().scene_file_path == path, 3.0)
	await settle()
	return check(opened, "%s: %s opens" % [_name(), path])


func test_the_menus() -> void:
	for device: WimiMenuKeys.Kind in DEVICES:
		_device = device
		Controls.use(WimiMenuKeys.Kind.MOUSE)
		_seed(3)
		if _scene() == null or _scene().scene_file_path != "res://Scenes/main_menu.tscn":
			var opened: Node = (load("res://Scenes/main_menu.tscn") as PackedScene).instantiate()
			tree.root.add_child(opened)
			tree.current_scene = opened
			await settle()
		await _walk_the_main_menu()
		await _walk_the_pause()
		await _walk_the_game_over()
		check_eq(_mouse_events, 0, "%s: with no mouse event" % _name())


func _main_menu_button(button: String) -> Button:
	return _scene().get_node("VBoxContainer/" + button) as Button


func _walk_the_main_menu() -> void:
	check(_focused() == null or not _focused().has_focus(true), "%s: no ring before the first press" % _name())
	await _press("down")
	_check_on(_main_menu_button("btnPlay"), "the first press shows the focus, on Play")
	await _press("back")
	_check_on(_main_menu_button("btnPlay"), "Back does nothing on the main menu")
	await _press("down")
	var opener: Button = _main_menu_button("btnHowToPlay")
	_check_on(opener, "down to How to play")
	for way: String in ["back", "pause", "confirm"]:
		await _press("confirm")
		var page: HowToPlay = _scene().get_node("HowToPlay") as HowToPlay
		check(page.visible, "%s: the page opens" % _name())
		_check_on(page.btn_back, "on its Back")
		await _press("down")
		_check_on(page.btn_back, "and stays there")
		await _press(way)
		check(not page.visible, "%s: %s closes it" % [_name(), way])
		_check_on(opener, "back on the button that opened it")
	await _press("down")
	_check_on(_main_menu_button("btnCredits"), "down to credits")
	await _press("down")
	_check_on(_main_menu_button("btnCredits"), "the last one")
	for way: String in ["back", "confirm"]:
		if not await _confirm_to("res://Scenes/credits.tscn"):
			return
		_check_on(_scene().get_node("Page/btnBack") as Button, "the credits, on Back")
		await _press(way)
		check(await wait_until(func() -> bool: return _scene() is MainMenu, 3.0), "%s: %s goes back" % [_name(), way])
		await settle()
		_check_on(_main_menu_button("btnCredits"), "on the button that opened them")
	await _press("up", 2)
	_check_on(_main_menu_button("btnPlay"), "up to Play")


func _walk_the_pause() -> void:
	if not await _confirm_to(MainMenu.GAME_SCENE):
		return
	var battle: BattleScene = _scene() as BattleScene
	var player: Player = battle.player
	var pause: PauseMenu = player.pause_menu
	check(await _ready_hand(battle), "%s: Play deals a hand" % _name())
	await frames(2)
	var card: Card = player.cards.inOrder()[1]
	_check_up(battle, card, "with a card up, no other press")
	await _press("left")
	card = player.cards.inOrder()[0]
	for way: String in ["pause", "back", "confirm"]:
		await _press("pause")
		check(pause.visible and Engine.time_scale == 0.0, "%s: paused" % _name())
		_check_on(pause.resume_button, "on Resume")
		check(_lifted(battle).is_empty(), "%s: the card is down" % _name())
		await _press(way)
		check(not pause.visible and Engine.time_scale == 1.0, "%s: %s goes on" % [_name(), way])
		check_eq(battle.battle.hand.size(), 3, "%s: and plays nothing" % _name())
		_check_up(battle, card, "with the same card up")
	await _press("pause")
	await _press("down")
	_check_on(pause.how_to_play_button, "down to How to play")
	for way: String in ["pause", "back"]:
		await _press("confirm")
		check(pause.how_to_play.visible, "%s: the page opens over the pause" % _name())
		await _press(way)
		check(not pause.how_to_play.visible and pause.visible and Engine.time_scale == 0.0, "%s: %s closes the page only" % [_name(), way])
		_check_on(pause.how_to_play_button, "back on its button")
	check(not pause.warning_label.visible, "%s: no warning yet" % _name())
	await _press("down")
	_check_on(pause.main_menu_button, "down to the main menu")
	check(pause.warning_label.visible, "%s: which says the progress is lost" % _name())
	if not await _confirm_to("res://Scenes/main_menu.tscn"):
		return
	check_eq(Engine.time_scale, 1.0, "%s: the clock runs" % _name())
	_check_on(_main_menu_button("btnPlay"), "the main menu, on Play")


func _walk_the_game_over() -> void:
	if not await _confirm_to(MainMenu.GAME_SCENE):
		return
	var battle: BattleScene = _scene() as BattleScene
	var menu: GameOverMenu = battle.game_over_menu
	battle.player.gameOver()
	Engine.time_scale = FAST
	check(await wait_until(func() -> bool: return menu.visible, 5.0), "%s: the panel comes" % _name())
	Engine.time_scale = 1.0
	check(await wait_until(func() -> bool: return _focused() != null, 2.0), "%s: its buttons work" % _name())
	_check_on(menu.btn_restart, "Restart first")
	await _press("back")
	await _press("pause")
	check(menu.visible and not battle.player.pause_menu.visible, "%s: Back and pause do nothing here" % _name())
	await _press("down")
	_check_on(menu.btn_main_menu, "down to Main menu")
	await _press("up")
	await _press("confirm")
	check(not menu.visible, "%s: Restart" % _name())
	check(await _ready_hand(battle), "%s: deals a hand" % _name())
	await frames(2)
	_check_up(battle, battle.player.cards.inOrder()[1], "with a card up")
	battle.player.gameOver()
	battle.gameOver()
	await wait_until(func() -> bool: return _focused() == menu.btn_restart, 2.0)
	await _press("down")
	await _confirm_to("res://Scenes/main_menu.tscn")


# --- One press, one thing ----------------------------------------------------

func test_back_closes_the_pile_and_start_pauses_over_it() -> void:
	for device: WimiMenuKeys.Kind in DEVICES:
		_device = device
		var battle: BattleScene = await _open_battle()
		var player: Player = battle.player
		# With the mouse in the lead Esc and B do the same, and no ring comes of Esc.
		Controls.use(WimiMenuKeys.Kind.MOUSE)
		await _click(player.deck.picture.middle())
		check(player.viewingCards, "a click opens the deck")
		check(not _focused().has_focus(true), "with no ring")
		await _press("back")
		check(not player.viewingCards and not player.pause_menu.visible, "%s: Back closes it, no pause" % _name())
		if device == WimiMenuKeys.Kind.KEYBOARD:
			check_eq(Controls.kind, WimiMenuKeys.Kind.MOUSE, "Esc leaves the mouse in the lead")
			await _press("pause")
			check(player.pause_menu.visible and not _focused().has_focus(true), "Esc again pauses, with no ring")
			await _press("pause")
			check(not player.pause_menu.visible, "and goes on")
		else:
			await _press("left")
			await _press("confirm")
			await _press("pause")
			check(player.pause_menu.visible and player.viewingCards, "Start pauses over the pile")
			await _press("back")
			check(not player.pause_menu.visible and player.viewingCards, "Back closes the pause first")
			_check_on(player.btn_close, "on the pile's button again")
			await _press("back")
			check(not player.viewingCards, "then the pile")
		battle.queue_free()
		await tree.process_frame


## Loose end: the viewer of a pile left open stayed up, empty, on the next floor.
func test_the_forge_puts_an_open_pile_away() -> void:
	var battle: BattleScene = await _open_battle()
	battle.player.viewCards(battle.player.deck.getCards())
	battle.endFloor(true)
	check(not battle.player.viewingCards and not battle.player.view_cards.visible, "the pile is put away")
	for card: Card in battle.player.getDeckCards():
		check(card.visible and card.inForge, "each card is in its place in the forge")
	battle.continueGameScene()
	check(not battle.player.view_cards.is_visible_in_tree(), "it isn't there on the next floor")
	battle.player.cards.finishMotion()
	check(battle.player.cards.canPlay(battle.player.cards.get_child(0) as Card), "where a card can be played")


# --- The mouse and the keys --------------------------------------------------

func test_the_last_device_used_leads() -> void:
	for device: WimiMenuKeys.Kind in DEVICES:
		_device = device
		Controls.use(WimiMenuKeys.Kind.MOUSE)
		var battle: BattleScene = await _open_battle()
		_toughen(battle)
		var hand: HandCards = battle.player.cards
		var cards: Array[Card] = hand.inOrder()
		await _point_at(cards[2].global_position)
		check_eq(_lifted(battle), [cards[2]] as Array[Card], "the mouse lifts a card")
		check(not battle.player.hand_focus.prompt.visible, "and there is no prompt")
		await _press("left")
		_check_up(battle, cards[1], "the keys go on from the card the mouse lifted")
		# The mouse rests on the last card, nudged a little.
		await _point_at(cards[2].global_position + Vector2(1, 0), Vector2(1, 0))
		await physics_frames(5)
		_check_up(battle, cards[1], "a mouse at rest takes nothing back")
		# Not even when a nudge, or the hand moving under it, brings it onto another card.
		await _point_at(Vector2(576, 300), Vector2(1, 0))
		await _point_at(cards[2].global_position, Vector2(1, 0))
		await physics_frames(5)
		_check_up(battle, cards[1], "nor when it comes onto another card by itself")
		await _press("left")
		_check_up(battle, cards[0], "nor in the way")
		await _point_at(cards[2].global_position)
		check_eq(_lifted(battle), [cards[2]] as Array[Card], "%s: moved, the mouse leads: only its card is up" % _name())
		check(not battle.player.hand_focus.prompt.visible and not _focused().has_focus(true), "%s: and no prompt or ring" % _name())
		await _point_at(Vector2(576, 300))
		check(_lifted(battle).is_empty(), "%s: off the hand, none is up" % _name())
		await _press("up")
		_check_up(battle, cards[1], "a press with none up only lifts one")
		await _press("left")
		# A click takes over and plays what it is on, not what the keys were on.
		await _click(cards[2].global_position)
		check(cards[2].get_parent() != hand and battle.battle.hand.is_empty(), "%s: a click plays the card under it" % _name())
		check_eq(battle.battle.discard_pile.size(), 3, "%s: once" % _name())
		check_eq(Controls.kind, WimiMenuKeys.Kind.MOUSE, "%s: and the mouse leads" % _name())
		Engine.time_scale = FAST
		check(await _ready_hand(battle), "the next hand")
		await frames(2)
		var pointed: Array[Card] = hand.inOrder().filter(func(card: Card) -> bool: return card.pointed)
		check_eq(_lifted(battle), pointed.slice(0, 1), "%s: for the mouse, only a card it is on goes up" % _name())
		Engine.time_scale = 1.0
		battle.queue_free()
		await tree.process_frame


func test_a_mouse_only_player_sees_no_ring() -> void:
	var battle: BattleScene = await _open_battle()
	var player: Player = battle.player
	var steps: Array[Callable] = [
		func() -> void: await _click(player.lbl_block.get_global_rect().get_center()),
		func() -> void: await _click(player.deck.picture.middle()),
		func() -> void: await _click(player.btn_close.get_global_rect().get_center()),
		func() -> void: player.pauseGame(),
		func() -> void: await _click(player.pause_menu.how_to_play_button.get_global_rect().get_center()),
		func() -> void: await _click(player.pause_menu.how_to_play.btn_back.get_global_rect().get_center()),
		func() -> void: await _click(player.pause_menu.resume_button.get_global_rect().get_center()),
		func() -> void: battle.endFloor(true),
		func() -> void: await _click(battle.forge.getSlots()[3].btn_regenerate.get_global_rect().get_center()),
		func() -> void: await _click(battle.forge.btn_continue.get_global_rect().get_center()),
		func() -> void: battle.gameOver(),
	]
	for i: int in steps.size():
		await steps[i].call()
		await frames(3)
		var focused: Control = _focused()
		check(focused == null or not focused.has_focus(true), "step %d: no ring" % i)
		for prompt: Node in battle.find_children("*", "Label", true, false):
			if prompt is PromptLine:
				check(not (prompt as PromptLine).visible, "step %d: no prompt" % i)
	check_eq(Global.regenerateOres, OreStock.STARTING_REGENERATE_ORES - 1, "the clicks did what they do")
	check(await wait_until(func() -> bool: return _focused() == battle.game_over_menu.btn_restart, 2.0), "Restart is ready for a key")
	check(not _focused().has_focus(true), "with no ring")


func test_only_a_real_press_takes_the_lead() -> void:
	for code: Key in [KEY_ESCAPE, KEY_ALT, KEY_PRINT, KEY_F12, KEY_M]:
		_send_key(code, true)
		_send_key(code, false)
		await frames(1)
		check_eq(Controls.kind, WimiMenuKeys.Kind.MOUSE, "%s leaves the mouse in the lead" % OS.get_keycode_string(code))
	_send_key(KEY_ENTER, true, true)
	_send_key(KEY_ENTER, false, true)
	await frames(1)
	check_eq(Controls.kind, WimiMenuKeys.Kind.MOUSE, "so does Alt+Enter")
	await _stick(0.3)
	check_eq(Controls.kind, WimiMenuKeys.Kind.MOUSE, "and a stick's drift")
	await _stick(0.9)
	check_eq(Controls.kind, WimiMenuKeys.Kind.PAD, "a stick pushed leads")
	await _stick(0.0)
	_send_key(KEY_A, true)
	_send_key(KEY_A, false)
	await frames(1)
	check_eq(Controls.kind, WimiMenuKeys.Kind.KEYBOARD, "then a key")


func _stick(value: float) -> void:
	var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
	motion.device = PAD_DEVICE
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = value
	Input.parse_input_event(motion)
	await frames(2)


func test_the_stick_and_the_letters_move_too() -> void:
	var battle: BattleScene = await _open_battle()
	var cards: Array[Card] = battle.player.cards.inOrder()
	await _stick(0.9)
	_device = WimiMenuKeys.Kind.PAD
	_check_up(battle, cards[1], "the stick's first push lifts a card")
	await _stick(1.0)
	_check_up(battle, cards[1], "pushed further, it is the same push")
	await _stick(0.0)
	await _stick(-1.0)
	_check_up(battle, cards[0], "a push moves one card")
	await _stick(0.0)
	_device = WimiMenuKeys.Kind.KEYBOARD
	for step: Array in [[KEY_D, cards[1]], [KEY_D, cards[2]], [KEY_A, cards[1]]]:
		var code: Key = step[0]
		var card: Card = step[1]
		_send_key(code, true)
		await frames(1)
		_send_key(code, false)
		await frames(1)
		_check_up(battle, card, OS.get_keycode_string(code))


func test_a_held_direction_repeats() -> void:
	_device = WimiMenuKeys.Kind.PAD
	var battle: BattleScene = await _open_battle()
	battle.endFloor(true)
	Controls.use(WimiMenuKeys.Kind.PAD)
	Controls.showFocus()
	var slots: Array[ForgeSlot] = battle.forge.getSlots()
	_send("right", true)
	check(await wait_until(func() -> bool: return _focused() == slots[4].btn_upgrade, 3.0), "held, the d-pad goes on from card to card")
	_send("right", false)
	await frames(2)
	var stopped: Control = _focused()
	await tree.create_timer(0.5).timeout
	check_eq(_focused(), stopped, "let go, it stops")


func test_a_press_after_a_slow_frame_is_one_step() -> void:
	_device = WimiMenuKeys.Kind.PAD
	var battle: BattleScene = await _open_battle()
	battle.endFloor(true)
	Controls.use(WimiMenuKeys.Kind.PAD)
	Controls.showFocus()
	var slots: Array[ForgeSlot] = battle.forge.getSlots()
	slots[0].btn_upgrade.grab_focus()
	await frames(2)
	# Longer than a direction is held before it repeats (a screen that loads), and the press
	# comes in right after it, before the next tick.
	OS.delay_msec(500)
	_send("right", true)
	Input.flush_buffered_events()
	await frames(2)
	_send("right", false)
	await frames(2)
	check_eq(_focused(), slots[1].btn_upgrade, "one card on, not two")
