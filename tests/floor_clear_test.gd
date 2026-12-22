extends WimiTestCase
## N13: a floor cleared. In the real battle scene: a killed enemy sinks and fades
## once the card has landed; a second after the click the banner says which floor
## and what it gave, and the ore flies to the counter, which ends on the model's
## number before the forge opens at 3 s, with a tick for each that lands; the random
## numbers are drawn in the same order as ever; if the bleed tick kills you too there
## is no floor cleared and no forge; and whatever comes in the middle of it finds the
## battle clean.

## The waits run this much faster; what they measure is game time.
const FAST: float = 4.0

var _battle_scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	Global.stock.reset()
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	await wait_until(func() -> bool: return not WimiHitStop.is_active())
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

func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## Both sides as the tests want them: a hand that kills with its first card.
func _set_up(model: BattleModel, on_floor: int) -> void:
	model.current_floor = on_floor
	model.enemy.max_hp = 100
	model.enemy.hp = 5
	model.hand[0].kind = CardData.Kind.ATTACK
	model.hand[0].power = 10
	model.hand[0].buff_active = false


## A model opened the way the battle scene opens, set up the same.
func _twin(seed_value: int, on_floor: int) -> BattleModel:
	var model: BattleModel = BattleModel.new(_rng(seed_value), OreStock.new())
	model.new_deck()
	model.draw()
	model.new_enemy()
	_set_up(model, on_floor)
	return model


func _open_battle(seed_value: int, on_floor: int) -> BattleScene:
	Global.rng = _rng(seed_value)
	var battle: BattleScene = add_node(_battle_scene.instantiate()) as BattleScene
	await tree.process_frame
	_set_up(battle.battle, on_floor)
	battle.enemies.current().setup(battle.battle.enemy)
	battle.updateHUD()
	battle.player.cards.finishMotion()
	return battle


func _close(battle: BattleScene) -> void:
	battle.queue_free()
	await tree.process_frame


## Plays the killing card, and the same on `twin` up to the end of the floor.
## Returns what the twin's floor gave.
func _kill(battle: BattleScene, twin: BattleModel) -> Dictionary:
	battle.player.cards.cardAction(battle.player.cards.get_child(0) as Card)
	twin.play_card(twin.hand[0])
	twin.discard_hand()
	twin.bleed_tick()
	return twin.end_floor()


## The first seed whose floor `on_floor` gives this much ore.
func _seed_giving(ore: int, on_floor: int) -> int:
	for seed_value: int in range(1, 500):
		var twin: BattleModel = _twin(seed_value, on_floor)
		twin.play_card(twin.hand[0])
		if twin.end_floor()["ore"] == ore:
			return seed_value
	fail("no seed gives %d ore on floor %d" % [ore, on_floor])
	return 1


func _counter(battle: BattleScene) -> int:
	return battle.player.lbl_ore.text.trim_prefix("x").to_int()


## What the banner says it gave, icon and words together.
func _gains(battle: BattleScene) -> Array[String]:
	var gains: Array[String] = []
	var row: HBoxContainer = battle.floor_clear.banner.gains
	for ore: int in GameTheme.Ore.size():
		var icon: TextureRect = row.get_child(ore * 2) as TextureRect
		var label: Label = row.get_child(ore * 2 + 1) as Label
		check_eq(icon.is_visible_in_tree(), label.is_visible_in_tree(), "an icon with its words")
		check_eq(icon.texture, GameTheme.ore_icon(ore as GameTheme.Ore, FloorBanner.ICON), "that ore's icon")
		if label.is_visible_in_tree():
			gains.append(label.text)
	return gains


func _check_clean(battle: BattleScene, label: String) -> void:
	check(not battle.floor_clear.banner.visible, "%s: no banner" % label)
	check(not battle.floor_clear.flight.visible, "%s: no ore in the air" % label)
	check_eq(_counter(battle), Global.stock.ores, "%s: the counter is the stock" % label)
	check_eq(battle.player.ore_sprite.scale, battle.floor_clear.counterScale, "%s: at its size" % label)


func _check_whole(battle: BattleScene, label: String) -> void:
	var enemy: Enemy = battle.enemies.current()
	check_eq([enemy.fall, enemy.sprite_2d.position, enemy.sprite_2d.rotation], [0.0, enemy.restPosition, 0.0], "%s: the enemy stands in its place" % label)
	for shown: CanvasItem in [enemy.sprite_2d, enemy.hp, enemy.intent_panel] as Array[CanvasItem]:
		check(shown.is_visible_in_tree() and shown.modulate.a == 1.0, "%s: %s is all there" % [label, shown.name])


func _shown(battle: BattleScene) -> bool:
	return battle.floor_clear.banner.visible


# --- A floor cleared ---------------------------------------------------------

func test_the_enemy_falls_when_the_card_lands() -> void:
	var battle: BattleScene = await _open_battle(3, 1)
	var enemy: Enemy = battle.enemies.current()
	var card: Card = battle.player.cards.get_child(0) as Card
	battle.player.cards.cardAction(card)
	await wait_until(func() -> bool: return card.motion == Card.Motion.NONE or enemy.fall > 0.0)
	check_eq(card.motion, Card.Motion.NONE, "not before the card lands")
	var last: Vector3 = Vector3(enemy.sprite_2d.modulate.a, 0.0, 0.0)
	var backwards: int = 0
	while enemy.fall < 1.0 and enemy.sprite_2d.modulate.a >= 0.0:
		await tree.process_frame
		if enemy.sprite_2d.modulate.a > last.x or enemy.fall < last.y:
			backwards += 1
		last = Vector3(enemy.sprite_2d.modulate.a, enemy.fall, 0.0)
	check_eq(backwards, 0, "it only ever sinks and fades")
	check_eq([enemy.sprite_2d.modulate.a, enemy.sprite_2d.visible, enemy.hp.visible, enemy.intent_panel.visible], [0.0, false, false, false], "and is gone, no further than that")
	check_eq(enemy.sprite_2d.position, enemy.restPosition + Enemy.SINK, "all the way down")


func test_the_banner_the_reward_and_the_counter_before_the_forge() -> void:
	# Floor 3 (reaching 4): ore alone. Floor 5 (reaching 6): the other two as well.
	for on_floor: int in [3, 5]:
		var label: String = "floor %d" % on_floor
		var seed_value: int = _seed_giving(on_floor + 2, on_floor)
		var battle: BattleScene = await _open_battle(seed_value, on_floor)
		var twin: BattleModel = _twin(seed_value, on_floor)
		Global.stock.ores = 7
		twin.stock.ores = 7
		battle.player.updateHUD()
		var ended: Dictionary = _kill(battle, twin)
		var ore: int = ended["ore"]
		check_gt(ore, 3, "%s: some ore" % label)
		check(not _shown(battle), "%s: no banner at the click" % label)
		check_eq(Global.stock.ores, 7, "%s: nor any ore" % label)

		Engine.time_scale = FAST
		check(await wait_until(_shown.bind(battle), 2.0), "%s: the banner shows" % label)
		check_near(battle.timer_floor_end.time_left, 2.0, 0.3, "%s: a second after the click" % label)
		check_eq(battle.floor_clear.banner.lbl_title.text, "Floor %d cleared" % on_floor, "%s: which floor" % label)
		check_eq(battle.floor_number.text, str(on_floor), "%s: as the HUD counts it" % label)
		var expected: Array[String] = ["+%d ore" % ore]
		if on_floor == 5:
			expected.append_array(["+1 regenerate ore", "+1 buff ore"] as Array[String])
		check_eq(_gains(battle), expected, "%s: what it gave" % label)
		check_eq(Global.stock.to_dict(), twin.stock.to_dict(), "%s: the stock is the model's" % label)
		check_eq(Global.rng.state, twin.rng.state, "%s: drawn in the same order" % label)
		check_eq(_counter(battle), 7, "%s: the counter hasn't moved yet" % label)
		check_eq(battle.floor_clear.flight.icons, mini(ore, OreFlight.MOST), "%s: a handful of icons" % label)
		check(battle.get_viewport_rect().encloses(battle.floor_clear.banner.get_global_rect()), "%s: the banner is in the view" % label)
		check_near(battle.floor_clear.banner.get_global_rect().get_center().x, 576.0, 1.0, "%s: in the middle" % label)

		var counts: Array[int] = [7]
		while battle.floor_clear.flight.visible and not battle.forge.visible:
			if _counter(battle) != counts[-1]:
				counts.append(_counter(battle))
			await tree.process_frame
		if _counter(battle) != counts[-1]:
			counts.append(_counter(battle))
		var sorted: Array[int] = counts.duplicate()
		sorted.sort()
		check_eq(counts, sorted, "%s: it counts up" % label)
		check_ge(counts.size(), 3, "%s: in steps: %s" % [label, counts])
		check_eq(counts[-1], twin.stock.ores, "%s: to the model's number" % label)
		check(not battle.forge.visible, "%s: before the forge opens" % label)
		check_gt(battle.timer_floor_end.time_left, 0.2, "%s: with time to read it" % label)

		check(await wait_until(func() -> bool: return battle.forge.visible, 2.0), "%s: the forge opens" % label)
		Engine.time_scale = 1.0
		_check_clean(battle, "%s, the forge" % label)
		check_eq(battle.forge.lbl_reward.text, FloorReward.new(ended).text, "%s: the forge says the same" % label)
		check_eq([battle.battle.current_floor, battle.floor_number.text], [on_floor + 1, str(on_floor + 1)], "%s: one floor up, once" % label)
		check_eq(battle.player.deck.getDeckSize(), BattleRules.DECK_SIZE, "%s: every card in the deck" % label)
		check_eq(battle.enemies.get_child_count(), 0, "%s: no enemy left" % label)

		battle.continueGameScene()
		twin.new_enemy()
		twin.draw()
		_check_whole(battle, "%s, the next enemy" % label)
		check_eq(battle.battle.enemy.to_dict(), twin.enemy.to_dict(), "%s: the seed's" % label)
		var hands: Array[Array] = [[], []]
		for card: CardData in battle.battle.hand:
			hands[0].append(card.to_dict())
		for card: CardData in twin.hand:
			hands[1].append(card.to_dict())
		check_eq(hands[0], hands[1], "%s: and so is the hand" % label)
		check_eq(Global.rng.state, twin.rng.state, "%s: still in step" % label)
		await _close(battle)


func test_the_forge_opens_3_s_after_the_click() -> void:
	var battle: BattleScene = await _open_battle(3, 1)
	battle.player.cards.cardAction(battle.player.cards.get_child(0) as Card)
	check_near(battle.timer_floor_end.time_left, 3.0, 0.05, "counted from the click")
	var clock: float = 0.0
	Engine.time_scale = FAST
	while not battle.forge.visible and clock < 5.0:
		await tree.process_frame
		clock += tree.root.get_process_delta_time()
	check_near(clock, 3.0, 0.3, "and there it is")


func test_no_ore_is_the_banner_alone() -> void:
	var seed_value: int = _seed_giving(0, 0)
	var battle: BattleScene = await _open_battle(seed_value, 0)
	_kill(battle, _twin(seed_value, 0))
	Engine.time_scale = FAST
	check(await wait_until(_shown.bind(battle), 2.0), "the banner shows")
	check_eq(battle.floor_clear.banner.lbl_title.text, "Floor 0 cleared", "the first floor is 0")
	check_eq(_gains(battle), [] as Array[String], "and nothing under it")
	check(not battle.floor_clear.flight.visible, "nothing flies")
	check_eq(_counter(battle), 0, "the counter stays")


func test_each_ore_ticks_as_it_lands() -> void:
	var battle: BattleScene = await _open_battle(3, 1)
	var flight: OreFlight = battle.floor_clear.flight
	var heard: Array[StringName] = []
	var listen: Callable = func(event: StringName, _voice: Node) -> void: heard.append(event)
	Sfx.played.connect(listen)
	# The clock stands still: the test moves the ores.
	Engine.time_scale = 0.0
	for ore: int in [0, 1, 4, 20]:
		heard.clear()
		battle.floor_clear.play({"floor": 2, "ore": ore, "regenerate_ore": 0, "buff_ore": 0}, Vector2(576, 200))
		var icons: int = mini(ore, OreFlight.MOST)
		var ticks: Array[StringName] = []
		for index: int in icons:
			var lands: float = flight.leavesAt(index) + OreFlight.SECONDS
			flight.elapsed = lands - 0.01
			check_eq(heard, ticks, "%d ore: nothing before number %d lands" % [ore, index + 1])
			flight.elapsed = lands + 0.01
			ticks.append(BattleSounds.ORE_TICK)
			check_eq(heard, ticks, "%d ore: a tick as number %d lands" % [ore, index + 1])
			await tree.process_frame
		check_eq(heard.size(), icons, "%d ore: %d ticks" % [ore, icons])
		battle.floor_clear.clear()
	Sfx.played.disconnect(listen)
	Engine.time_scale = 1.0



# --- Dying in the same turn --------------------------------------------------

func test_the_bleed_tick_kills_you_too() -> void:
	var battle: BattleScene = await _open_battle(3, 2)
	var model: BattleModel = battle.battle
	model.player.hp = 1
	model.player.bleeding = true
	model.player.bleeding_turns = 3
	var stock: Dictionary = Global.stock.to_dict()
	var state: int = Global.rng.state
	watch_signals(Global)
	var enemy: Enemy = battle.enemies.current()
	battle.player.cards.cardAction(battle.player.cards.get_child(0) as Card)
	Engine.time_scale = FAST
	var seen: Array[String] = []
	check(await wait_until(func() -> bool:
		if _shown(battle):
			seen.append("banner")
		if battle.forge.visible:
			seen.append("forge")
		return battle.game_over_menu.visible, 4.0), "Game Over comes")
	Engine.time_scale = 1.0
	check_eq(seen, [] as Array[String], "with no floor cleared and no forge before it")
	check_eq(enemy.fall, 1.0, "the enemy fell all the same")
	check_signal_count(Global, &"gameOver", 1, "you die once")
	check_eq(Global.stock.to_dict(), stock, "no ore")
	check_eq(Global.rng.state, state, "nothing rolled")
	check_eq([model.current_floor, model.record], [2, 0], "the floor doesn't count")
	check(battle.timer_floor_end.is_stopped(), "nor will the forge come later")
	battle._on_btn_restart_pressed()
	await tree.process_frame
	_check_whole(battle, "Restart")
	_check_clean(battle, "Restart")
	check_eq([model.current_floor, battle.floor_number.text], [0, "0"], "back on floor 0")
	check_eq(battle.player.deck.getDeckSize(), BattleRules.DECK_SIZE, "with every card")


# --- Whatever comes in the middle --------------------------------------------

## A battle with the banner up and ore in the air.
func _in_the_middle() -> BattleScene:
	var seed_value: int = _seed_giving(6, 3)
	var battle: BattleScene = await _open_battle(seed_value, 3)
	battle.player.cards.cardAction(battle.player.cards.get_child(0) as Card)
	Engine.time_scale = FAST
	check(await wait_until(func() -> bool: return battle.floor_clear.flight.landed >= 2, 2.0), "ore is landing")
	Engine.time_scale = 1.0
	check_lt(_counter(battle), Global.stock.ores, "and more is in the air")
	return battle


func test_the_forge_game_over_and_restart_find_it_clean() -> void:
	for opened: String in ["the forge", "game over", "restart"]:
		var battle: BattleScene = await _in_the_middle()
		match opened:
			"the forge":
				battle.endFloor(true)
				check_eq(battle.battle.current_floor, 4, "the floor ends once")
			"game over":
				battle.gameOver()
			"restart":
				battle.gameOver()
				battle._on_btn_restart_pressed()
		_check_clean(battle, opened)
		await tree.create_timer(0.2).timeout
		_check_clean(battle, opened + ", later")
		if opened == "restart":
			_check_whole(battle, opened)
			check_eq(battle.battle.current_floor, 0, "back on floor 0")
		await _close(battle)


func test_a_killed_enemy_does_not_come_back_at_game_over() -> void:
	var battle: BattleScene = await _open_battle(3, 1)
	var enemy: Enemy = battle.enemies.current()
	battle.player.cards.cardAction(battle.player.cards.get_child(0) as Card)
	await wait_until(func() -> bool: return enemy.fall > 0.0)
	battle.gameOver()
	check_eq([enemy.fall, enemy.sprite_2d.visible], [1.0, false], "gone at once, not back on its feet")


func test_a_pause_holds_it() -> void:
	var battle: BattleScene = await _in_the_middle()
	await tree.process_frame
	var esc: InputEventAction = InputEventAction.new()
	esc.action = &"Pause_Exit"
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(2)
	Input.action_release("Pause_Exit")
	check(battle.player.pause_menu.visible, "paused")
	check(not battle.floor_clear.is_visible_in_tree(), "nothing under the menu's buttons")
	var held: Array = [battle.floor_clear.flight.elapsed, _counter(battle), battle.timer_floor_end.time_left]
	await frames(5)
	check_eq([battle.floor_clear.flight.elapsed, _counter(battle), battle.timer_floor_end.time_left], held, "it waits")
	battle.player.pause_menu.call("_on_resume_button_pressed")
	check(battle.floor_clear.banner.is_visible_in_tree(), "the banner is back")
	Engine.time_scale = FAST
	check(await wait_until(func() -> bool: return not battle.floor_clear.flight.visible, 2.0), "and it plays on")
	check_eq(_counter(battle), Global.stock.ores, "to the end")


func test_the_main_menu_in_the_middle_of_it() -> void:
	var battle: BattleScene = await _in_the_middle()
	tree.current_scene = battle
	battle._on_btn_main_menu_pressed()
	await settle()
	check(not is_instance_valid(battle), "the battle is gone, with all of it")
	var menu: Node = tree.current_scene
	tree.current_scene = null
	menu.queue_free()
	await tree.process_frame
