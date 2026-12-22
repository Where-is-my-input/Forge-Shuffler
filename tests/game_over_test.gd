extends WimiTestCase
## N15: the end of a run, in the real battle scene. The panel says the floor you
## reached, your record and "New record!" only when this run beat it, and what each
## button keeps or loses; it fades in over the battle, which is at rest behind it
## and out of reach; and you die once, with no enemy hit after it.

const VIEW: Rect2 = Rect2(0, 0, 1152, 648)
## The waits run this much faster; what they measure is game time.
const FAST: float = 4.0
## The smallest text allowed on the panel.
const SMALLEST_FONT: int = 16

var _battle_scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant
var _original_size: Vector2i


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	_original_size = tree.root.size
	Global.stock.reset()
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	await wait_until(func() -> bool: return not WimiHitStop.is_active())
	Input.action_release("Pause_Exit")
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

func _open_battle(seed_value: int = 3) -> BattleScene:
	# A headless window is tiny: at the game's size the mouse is where the tests say.
	tree.root.size = Vector2i(VIEW.size)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	Global.rng = rng
	var battle: BattleScene = add_node(_battle_scene.instantiate()) as BattleScene
	await tree.process_frame
	battle.player.cards.finishMotion()
	return battle


func _close(battle: BattleScene) -> void:
	battle.queue_free()
	await tree.process_frame


## Plays a card that leaves the enemy standing, with you at 1 HP and bleeding: the
## tick a second later kills you.
func _bleed_to_death(battle: BattleScene) -> void:
	var model: BattleModel = battle.battle
	model.enemy.max_hp = 100
	model.enemy.hp = 100
	battle.enemies.current().setup(model.enemy)
	model.player.hp = 1
	model.player.bleeding = true
	model.player.bleeding_turns = 3
	battle.player.updateHUD()
	model.hand[0].kind = CardData.Kind.ATTACK
	model.hand[0].power = 1
	model.hand[0].buff_active = false
	battle.player.cards.cardAction(battle.player.cards.get_child(0) as Card)


# --- Dead is dead ------------------------------------------------------------

func test_the_bleed_tick_kills_you_and_the_enemy_does_not_hit() -> void:
	var battle: BattleScene = await _open_battle()
	var model: BattleModel = battle.battle
	watch_signals(Global)
	var played: Array[HitEffects.Effect] = []
	battle.effects.effectPlayed.connect(func(effect: HitEffects.Effect) -> void: played.append(effect))
	_bleed_to_death(battle)
	var state: int = Global.rng.state
	check(await wait_until(func() -> bool: return battle.flGameOver, 3.0), "the tick kills you")
	var hp: int = model.player.hp
	await frames(3)
	check_signal_count(Global, &"gameOver", 1, "you die once")
	check_signal_count(Global, &"enemyAction", 0, "the enemy has no turn")
	check_eq(Global.rng.state, state, "nothing is rolled")
	check_eq(model.player.hp, hp, "and takes no more HP")
	check_eq(played, [HitEffects.Effect.DRIP] as Array[HitEffects.Effect], "only the tick shows")
	var enemy: Enemy = battle.enemies.current()
	check(await wait_until(func() -> bool: return enemy.lunge == Vector2.ZERO and enemy.lungeSize == 1.0 and enemy.lean == 0.0, 2.0), "the enemy goes back to its place")


func test_the_model_gives_no_hit_once_either_is_dead() -> void:
	var model: BattleModel = BattleModel.new()
	for hp: Array in [[5, 5, true], [0, 5, false], [5, 0, false], [-1, -1, false]]:
		model.player.hp = hp[0]
		model.enemy.hp = hp[1]
		check_eq(model.enemy_can_hit(), hp[2], "you at %d, it at %d" % [hp[0], hp[1]])


# --- The record --------------------------------------------------------------

func test_the_model_knows_a_beaten_record() -> void:
	var model: BattleModel = BattleModel.new()
	model.new_deck()
	# How high each run climbs, from Play on, and whether that beats the ones before.
	for run: Array in [[0, false], [2, true], [1, false], [2, false], [3, true], [3, false]]:
		var floors: int = run[0]
		for climbed: int in floors:
			check_eq(model.end_floor()["floor"], climbed + 1, "a floor up")
		check_eq([model.current_floor, model.beat_record()], run, "a run to floor %d" % floors)
		model.game_over()
		model.prepare_restart()
		model.end_floor()
		check(not model.beat_record(), "the next run has beaten nothing yet")


## Climbs to `floors` and dies there of the enemy's hit, then waits for the panel.
func _run_to(battle: BattleScene, floors: int) -> void:
	for climbed: int in floors:
		battle.endFloor(true)
		battle.continueGameScene()
	battle.player.cards.finishMotion()
	battle.battle.player.hp = 1
	battle.battle.player.block = 0
	battle.battle.player.bleeding = false
	battle.battle.enemy.hp = 50
	battle.battle.enemy.max_hp = 50
	battle.battle.enemy.attack = 20
	battle.enemies.current().setup(battle.battle.enemy)
	battle.enemies.playTurn()
	check(battle.flGameOver, "the hit kills you")
	check(not battle.game_over_menu.visible, "the panel isn't up yet")
	check_near(battle.timer_game_over.time_left, 5.0, 0.05, "but in 5 s")
	Engine.time_scale = FAST
	check(await wait_until(func() -> bool: return battle.game_over_menu.visible, 4.0), "the panel comes")
	Engine.time_scale = 1.0


func _wait_until_faded_in(battle: BattleScene) -> void:
	check(await wait_until(func() -> bool: return battle.game_over_menu.page.modulate.a == 1.0, 2.0), "it fades in")
	# The focus and the layout.
	await frames(2)


## The panel's words, those that show.
func _words(battle: BattleScene) -> Array[String]:
	var words: Array[String] = []
	for node: Node in battle.game_over_menu.page.find_children("*", "Label", true, false):
		var label: Label = node as Label
		if label.is_visible_in_tree():
			words.append(label.text)
	return words


const KEEPS: String = "Back to floor 0. You keep your forged deck, your ore, your max HP, your max block and your record."
const LOSES: String = "You lose all of that, your record too. The next game starts with a new deck."


func test_the_panel_after_each_run() -> void:
	var battle: BattleScene = await _open_battle()
	# Each run: the floor it ends on, the record then, and whether it is a new one.
	for run: Array in [[0, 0, false], [2, 2, true], [1, 2, false], [2, 2, false], [3, 3, true]]:
		var label: String = "to floor %d" % run[0]
		var reached: int = run[0]
		await _run_to(battle, reached)
		var expected: Array[String] = ["Game over", "You reached floor %d" % reached]
		if run[2]:
			expected.append("New record!")
		expected.append_array(["Your record: floor %d" % run[1], KEEPS, LOSES] as Array[String])
		check_eq(_words(battle), expected, "%s: the words" % label)
		check_eq([battle.floor_number.text, battle.lbl_floor_record.text], [str(run[0]), str(run[1])], "%s: as the battle's own counters" % label)
		await _wait_until_faded_in(battle)
		_check_layout(battle, label)
		battle.game_over_menu.btn_restart.pressed.emit()
		check(not battle.game_over_menu.visible, "%s: Restart closes it" % label)
		check_eq([battle.battle.current_floor, battle.battle.record], [0, run[1]], "%s: floor 0, the record kept" % label)
		await tree.process_frame


## Everything is in the panel, the panel in the view, and nothing is tiny or cut.
func _check_layout(battle: BattleScene, label: String) -> void:
	var menu: GameOverMenu = battle.game_over_menu
	var panel: Rect2 = (menu.page.get_node("Middle/Panel") as Control).get_global_rect()
	check(VIEW.encloses(panel), "%s: the panel is in the view: %s" % [label, panel])
	for node: Node in menu.page.get_node("Middle/Panel/Margin/Rows").find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree():
			continue
		check(panel.encloses(control.get_global_rect()), "%s: %s is in the panel" % [label, control.name])
		check_eq(control.get_global_transform().get_scale(), Vector2.ONE, "%s: %s is at its real size" % [label, control.name])
		if control is Label or control is Button:
			check_ge(control.get_theme_font_size(&"font_size"), SMALLEST_FONT, "%s: %s can be read" % [label, control.name])
		if control is Label:
			var words: Label = control as Label
			check_eq(words.get_visible_line_count(), words.get_line_count(), "%s: %s shows all its lines" % [label, control.name])


# --- The battle behind it ----------------------------------------------------

func test_the_battle_stays_behind_at_rest_and_out_of_reach() -> void:
	var battle: BattleScene = await _open_battle()
	var player: Player = battle.player
	_bleed_to_death(battle)
	await wait_until(func() -> bool: return battle.flGameOver, 3.0)
	# The deck is being looked through as the panel comes.
	player.viewCards(player.deck.getCards())
	battle.camera.shakeBy(1.0)
	battle.effects.bleeding()
	battle.gameOver()
	var enemy: Enemy = battle.enemies.current()
	check(battle.game_scene.is_visible_in_tree() and enemy.sprite_2d.is_visible_in_tree() and player.hp.is_visible_in_tree(), "the battle is still drawn")
	check_eq(player.hp_label.text, "0/%d" % battle.battle.player.max_hp, "with you at 0 HP")
	check_eq([enemy.sprite_2d.position, enemy.sprite_2d.scale], [enemy.restPosition, enemy.restScale], "the enemy in its place")
	check_eq([battle.camera.offset, battle.pops.getPops().size(), battle.effects.slash.visible, battle.effects.edge.visible], [Vector2.ZERO, 0, false, false], "nothing shakes, pops or flashes")
	check(not player.viewingCards and not player.view_cards.visible, "the deck is put away")
	for card: Card in player.deck.getCards():
		check(not card.visible, "with its cards")
	await _wait_until_faded_in(battle)

	for place: Control in [player.deck.picture, player.cemetery.picture, player.shield, player.lbl_block, enemy.lbl_hit, enemy.lbl_trait] as Array[Control]:
		await _click(place.get_global_rect().get_center())
		check(not player.viewingCards, "a click on %s opens nothing" % place.name)
		check_eq(tree.root.gui_get_hovered_control(), battle.game_over_menu.page.get_node("Middle"), "and the mouse isn't on it")
	await _tap(KEY_ESCAPE)
	check(not player.pause_menu.visible, "Esc doesn't pause")
	check_eq(Engine.time_scale, 1.0, "nor stop the clock")
	check(battle.game_over_menu.visible, "the panel is still up")

	battle.game_over_menu.btn_restart.pressed.emit()
	check(await wait_until(func() -> bool: return player.cards.phase == HandCards.Phase.READY, 5.0), "Restart deals a hand")
	check(player.cards.canPlay(player.cards.get_child(0) as Card), "that can be played")
	await _click(player.deck.picture.get_global_rect().get_center())
	check(player.viewingCards, "the deck can be clicked again")
	await _click((player.view_cards.get_node("Button") as Control).get_global_rect().get_center())
	check(not player.viewingCards, "and closed")
	await _tap(KEY_ESCAPE)
	check(player.pause_menu.visible, "and Esc pauses again")


func test_a_hover_tip_goes_away() -> void:
	var battle: BattleScene = await _open_battle()
	await _point_at(battle.player.lbl_block.get_global_rect().get_center())
	var delay: float = ProjectSettings.get_setting("gui/timers/tooltip_delay_sec", 0.5)
	await tree.create_timer(delay + 0.3).timeout
	check(_tip_shown(tree.root), "a hover tip is up")
	battle.player.gameOver()
	battle.gameOver()
	await frames(3)
	check(not _tip_shown(tree.root), "gone under the panel")


func _tip_shown(node: Node) -> bool:
	for child: Node in node.get_children(true):
		var popup: PopupPanel = child as PopupPanel
		if (popup != null and popup.visible) or _tip_shown(child):
			return true
	return false


# --- The buttons -------------------------------------------------------------

func _point_at(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	await frames(2)


func _click(at: Vector2) -> void:
	await _point_at(at)
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)
		await frames(2)


func _tap(key: Key) -> void:
	# Pressed as a frame starts, as a real key is.
	await tree.process_frame
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)


func test_no_press_until_it_can_be_read() -> void:
	var battle: BattleScene = await _open_battle()
	var menu: GameOverMenu = battle.game_over_menu
	watch_signals(menu)
	battle.player.gameOver()
	battle.gameOver()
	await tree.process_frame
	var restart: Vector2 = menu.btn_restart.get_global_rect().get_center()
	# Held at the start of the fade, whatever the PC's speed.
	Engine.time_scale = 0.0
	check_lt(menu.page.modulate.a, 0.9, "only starting to show")
	await _click(restart)
	await _tap(KEY_ENTER)
	await _tap(KEY_SPACE)
	check_signal_count(menu, &"restartPressed", 0, "nothing is pressed yet")
	check(menu.visible, "the panel stays")
	Engine.time_scale = 1.0
	var clock: float = 0.0
	while tree.root.gui_get_focus_owner() != menu.btn_restart and clock < 2.0:
		await tree.process_frame
		clock += tree.root.get_process_delta_time()
	check_between(clock, 0.1, 0.4, "Restart has the focus a quarter of a second in")
	check_ge(menu.page.modulate.a, 0.75, "when it can be read")
	for keys: Array in [[KEY_DOWN, menu.btn_main_menu], [KEY_UP, menu.btn_restart], [KEY_TAB, menu.btn_main_menu], [KEY_TAB, menu.btn_restart], [KEY_LEFT, menu.btn_restart], [KEY_RIGHT, menu.btn_restart]]:
		var key: Key = keys[0]
		await _tap(key)
		check_eq(tree.root.gui_get_focus_owner(), keys[1], "%s stays on the panel's buttons" % OS.get_keycode_string(key))
	await _click(restart)
	check_signal_count(menu, &"restartPressed", 1, "a click restarts")
	check(not menu.visible and battle.battle.current_floor == 0 and not battle.flGameOver, "and the run starts again")


func test_enter_restarts_and_the_main_menu_opens() -> void:
	var battle: BattleScene = await _open_battle()
	await _run_to(battle, 1)
	await _wait_until_faded_in(battle)
	Controls.use(WimiMenuKeys.Kind.MOUSE)
	await _tap(KEY_ENTER)
	check(battle.game_over_menu.visible and battle.game_over_menu.btn_restart.has_focus(true), "the first key after the mouse only shows the focus")
	await _tap(KEY_ENTER)
	check(not battle.game_over_menu.visible, "Enter restarts")
	await _run_to(battle, 0)
	await _wait_until_faded_in(battle)
	var original: Node = tree.current_scene
	tree.current_scene = battle
	await _click(battle.game_over_menu.btn_main_menu.get_global_rect().get_center())
	await settle()
	check(not is_instance_valid(battle), "Main menu leaves the battle")
	var menu: Node = tree.current_scene
	check_eq(menu.scene_file_path, "res://Scenes/main_menu.tscn", "for the main menu")
	tree.current_scene = original
	menu.queue_free()
	await tree.process_frame
