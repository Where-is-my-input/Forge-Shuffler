extends WimiTestCase
## The battle scene plays back its BattleModel. With a fixed seed, the cards,
## the enemy, the labels and the order of the cards in each pile match a model
## replaying the same steps on its own; the forge's buttons do what
## BattleRules says.

var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	Global.rng = _original_rng
	Global.ores = _original_stock["ores"]
	Global.regenerateOres = _original_stock["regenerate_ores"]
	Global.buffLvlOres = _original_stock["buff_ores"]
	Global.deck = _original_deck if is_instance_valid(_original_deck) else null
	Engine.time_scale = 1.0
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "the battle plays without script or engine errors: %s" % "\n".join(errors))


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## A model opened the way the battle scene opens: deck, hand, enemy.
func _opened(seed_value: int) -> BattleModel:
	var model: BattleModel = BattleModel.new(_rng(seed_value), OreStock.new())
	model.new_deck()
	model.draw()
	model.new_enemy()
	return model


## The first seed whose opening hand starts with a card of `kind` that won't
## kill the enemy (so the enemy's turn comes).
func _seed_for(kind: CardData.Kind) -> int:
	for seed_value: int in range(1, 1000):
		var model: BattleModel = _opened(seed_value)
		if model.hand[0].kind == kind and not _yes(model.preview_card(model.hand[0]), "enemy_dies"):
			return seed_value
	return -1


func _yes(result: Dictionary, key: String) -> bool:
	var value: bool = result[key]
	return value


func _open_battle(seed_value: int) -> BattleScene:
	Global.rng = _rng(seed_value)
	var scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
	var battle: BattleScene = add_node(scene.instantiate()) as BattleScene
	await settle()
	battle.player.cards.finishMotion()
	# The battle resets the time scale when it opens; its 1-5 s timers run 4× faster.
	Engine.time_scale = 4.0
	return battle


func _text(battle: Node, path: String) -> String:
	return (battle.get_node(path) as Label).text


## What pops on screen, the oldest first.
func _pops(battle: BattleScene) -> Array[String]:
	var texts: Array[String] = []
	for pop: WimiPopText in battle.pops.pops():
		texts.append(pop.text)
	return texts


func _shown(battle: Node, path: String) -> bool:
	return (battle.get_node(path) as CanvasItem).is_visible_in_tree()


func _datas(nodes: Array[Node]) -> Array[CardData]:
	var datas: Array[CardData] = []
	for node: Node in nodes:
		datas.append((node as Card).data)
	return datas


func _dicts(cards: Array[CardData]) -> Array[Dictionary]:
	var dicts: Array[Dictionary] = []
	for card: CardData in cards:
		dicts.append(card.to_dict())
	return dicts


func _check_piles(battle: BattleScene, label: String) -> void:
	var model: BattleModel = battle.battle
	check_eq(_datas(battle.get_node("GameScene/Player/Cards").get_children()), model.hand, "%s: the hand's nodes are the model's hand, in order" % label)
	check_eq(_datas(battle.get_node("GameScene/Player/Deck/DeckCards").get_children()), model.draw_pile, "%s: the deck's nodes are the draw pile, in order" % label)
	check_eq(_datas(battle.get_node("GameScene/Player/Cemetery/CemeteryCards").get_children()), model.discard_pile, "%s: the discard nodes are the discard pile, in order" % label)


func _check_player_labels(battle: BattleScene, player: PlayerState, label: String) -> void:
	check_eq(_text(battle, "GameScene/Player/HP/hpLabel"), "%d/%d" % [maxi(player.hp, 0), player.max_hp], "%s: HP label" % label)
	check_eq(_text(battle, "GameScene/Player/Block/lblBlock"), "Block %d/%d" % [player.block, player.max_block], "%s: block label" % label)
	check_eq(_shown(battle, "GameScene/Player/Bleeding"), player.bleeding, "%s: the bleeding line shows while bleeding" % label)


func test_each_card_kind_plays_as_the_model_says() -> void:
	var names: Array[String] = ["attack", "heal", "magic", "block"]
	for kind: int in CardData.Kind.size():
		var kind_name: String = names[kind]
		var seed_value: int = _seed_for(kind as CardData.Kind)
		if not check(seed_value > 0, "some seed opens with a %s card" % kind_name):
			continue
		var replay: BattleModel = _opened(seed_value)
		var battle: BattleScene = await _open_battle(seed_value)
		var model: BattleModel = battle.battle
		check_eq(_dicts(model.hand), _dicts(replay.hand), "%s: the opening hand is the seed's" % kind_name)
		check_eq(model.enemy.to_dict(), replay.enemy.to_dict(), "%s: the opening enemy is the seed's" % kind_name)
		_check_piles(battle, kind_name + " opening")
		var enemy_path: String = "GameScene/Enemies/" + String(battle.get_node("GameScene/Enemies").get_child(0).name)
		check_eq(_text(battle, enemy_path + "/HP/hpLabel"), "%d/%d" % [model.enemy.hp, model.enemy.max_hp], "%s: enemy HP label" % kind_name)
		var intent: EnemyIntent = EnemyIntent.new(model.enemy)
		check_eq([_text(battle, enemy_path + "/Intent/Lines/lblName"), _text(battle, enemy_path + "/Intent/Lines/Hit/lblHit"), _text(battle, enemy_path + "/Intent/Lines/lblTrait")], [intent.name_text, intent.hit_text, intent.trait_text], "%s: the enemy's name, hits and trait" % kind_name)
		var card: Card = battle.get_node("GameScene/Player/Cards").get_child(0) as Card
		check_eq(_text(card, "TextEdit"), str(card.data.power), "%s: the card shows its power" % kind_name)
		var preview: Dictionary = model.preview_card(card.data)
		var enemy_hp_after: int = preview["enemy_hp_after"]
		var enemy_damage: int = preview["enemy_damage"]
		var heal_gained: int = preview["heal_gained"]
		var enemy_heal_gained: int = preview["enemy_heal_gained"]
		var block_gain: int = preview["block_gain"]
		var replay_hp_before: int = replay.enemy.hp
		var expected: Dictionary = replay.play_card(replay.hand[0])
		check_eq(preview, expected, "%s: the scene's preview is what the replay does" % kind_name)

		(battle.get_node("GameScene/Player/Cards") as HandCards).cardAction(card)
		check_eq(_text(battle, enemy_path + "/HP/hpLabel"), "%d/%d" % [replay_hp_before, model.enemy.max_hp], "%s: the enemy's HP shows nothing yet" % kind_name)
		check_eq(_pops(battle), [] as Array[String], "%s: nor does anything pop" % kind_name)
		check(await wait_until(func() -> bool: return card.motion == Card.Motion.NONE), "%s: the card lands" % kind_name)
		check_eq(_text(battle, enemy_path + "/HP/hpLabel"), "%d/%d" % [maxi(enemy_hp_after, 0), model.enemy.max_hp], "%s: the enemy's HP is the preview's" % kind_name)
		match kind:
			CardData.Kind.ATTACK, CardData.Kind.MAGIC:
				check_has(_pops(battle), "−%d" % enemy_damage, "%s: the damage pops" % kind_name)
			CardData.Kind.HEAL:
				check_has(_pops(battle), "+%d" % heal_gained, "heal: what you gained pops")
				if enemy_heal_gained > 0:
					check_has(_pops(battle), "+%d" % enemy_heal_gained, "heal: and what the enemy stole")
			CardData.Kind.BLOCK:
				check_has(_pops(battle), "Block +%d" % block_gain, "block: the block gained pops")
		_check_player_labels(battle, replay.player, kind_name + ", after the card")
		replay.discard_hand()
		_check_piles(battle, kind_name + " after the card")

		# A second later: the bleed tick, then the enemy's hit.
		replay.bleed_tick()
		var hit: Dictionary = replay.enemy_turn()
		check(await wait_until(func() -> bool: return Global.rng.state == replay.rng.state), "%s: the enemy hits back" % kind_name)
		_check_player_labels(battle, replay.player, kind_name + ", after the enemy's hit")
		var damage: int = hit["damage"]
		if damage > 0:
			check_has(_pops(battle), "−%d" % damage, "%s: the hit pops" % kind_name)
		elif _yes(hit, "miss"):
			check_has(_pops(battle), "Miss", "%s: the miss pops" % kind_name)
		check_eq(Global.rng.state, replay.rng.state, "%s: the scene drew exactly the model's numbers" % kind_name)

		# Two seconds after that: the next hand.
		if replay.player.hp > 0:
			replay.draw()
			await tree.create_timer(2.1).timeout
			check_eq(_dicts(model.hand), _dicts(replay.hand), "%s: the next hand is the seed's" % kind_name)
			_check_piles(battle, kind_name + " next hand")
			check_eq(Global.rng.state, replay.rng.state, "%s: still in step with the model" % kind_name)
		battle.queue_free()
		await settle()


func test_floor_end_and_restart_follow_the_model() -> void:
	var battle: BattleScene = await _open_battle(321)
	var replay: BattleModel = _opened(321)
	var model: BattleModel = battle.battle
	var ores_before: int = Global.ores
	battle.endFloor(true)
	var ended: Dictionary = replay.end_floor()
	check_eq(model.current_floor, 1, "a floor end reaches floor 1")
	check_eq(_text(battle, "GameScene/lblFloor/floorNumber"), "1", "the floor label follows")
	check_eq(_text(battle, "GameScene/lblRecord/lblFloorRecord"), "1", "and the record")
	check_eq(Global.ores - ores_before, ended["ore"], "the ore reward is the seed's")
	check_eq(_text(battle, "Forge/ui/stocks/ore/row/texts/lblCount"), "x%d" % Global.ores, "the forge shows the ore")
	_check_piles(battle, "floor end")
	battle.continueGameScene()
	await settle()
	replay.new_enemy()
	replay.draw()
	check_eq(model.enemy.to_dict(), replay.enemy.to_dict(), "Continue rolls the next enemy")
	check_eq(_dicts(model.hand), _dicts(replay.hand), "then draws")
	_check_piles(battle, "next floor")
	battle.player.gameOver()
	battle.gameOver()
	replay.game_over()
	_check_piles(battle, "game over")
	battle._on_btn_restart_pressed()
	replay.prepare_restart()
	replay.end_floor()
	replay.new_enemy()
	replay.revive_player()
	check_eq(_text(battle, "GameScene/lblFloor/floorNumber"), "0", "Restart goes back to floor 0")
	check_eq(model.record, 1, "and keeps the record")
	check_eq(Global.rng.state, replay.rng.state, "Restart draws what the model draws")
	await settle()
	check_eq(model.enemy.to_dict(), replay.enemy.to_dict(), "Restart rolls a floor-0 enemy")
	_check_player_labels(battle, replay.player, "after Restart")


func test_forge_buttons_follow_the_rules() -> void:
	var battle: BattleScene = await _open_battle(99)
	battle.endFloor(true)
	await settle()
	var deck: Array[Node] = battle.get_node("GameScene/Player/Deck/DeckCards").get_children()
	var card: Card = deck[0] as Card
	var slot: ForgeSlot = battle.forge.getSlots()[0]
	Global.ores = 2
	var level: int = card.data.level
	var power: int = card.data.power
	slot.btn_upgrade.button_down.emit()
	slot.btn_upgrade.button_up.emit()
	check_eq([card.data.level, card.data.power, Global.ores], [level + 1, power + 1, 1], "Upgrade: level +1, power +1, for 1 ore")
	check_eq([_text(card, "lblLvl"), _text(card, "TextEdit")], ["Lvl %d" % (level + 1), str(power + 1)], "the card shows it")
	check_eq(_text(battle, "Forge/ui/stocks/ore/row/texts/lblCount"), "x1", "the forge's ore label follows")
	await tree.create_timer(0.2).timeout
	check_eq(Global.ores, 1, "a released button stops upgrading")
	Global.buffLvlOres = 5
	slot.btn_buff_up.button_down.emit()
	slot.btn_buff_up.button_up.emit()
	check(card.data.buff_active, "Buff+ switches the buff on")
	check_eq(card.data.buff_level, 1, "at level 1")
	check_eq(Global.buffLvlOres, 4, "for 1 buff ore")
	check(_shown(card, "lblBuff") and _shown(card, "lblBuffLevel"), "the buff shows on the card")
	check_eq([_text(card, "lblBuff"), _text(card, "lblBuffLevel")], [CardData.BUFF_NAMES[card.data.buff], "Lvl1"], "with its name and level")
	await tree.create_timer(0.2).timeout
	var other: Card = deck[1] as Card
	Global.regenerateOres = 3
	var twin: RandomNumberGenerator = RandomNumberGenerator.new()
	twin.seed = Global.rng.seed
	twin.state = Global.rng.state
	var expected: CardData = BattleRules.roll_card(twin)
	battle.forge.getSlots()[1].btn_regenerate.button_down.emit()
	check_eq(other.data.to_dict(), expected.to_dict(), "Regenerate rolls the card from the game's generator")
	check_eq(Global.regenerateOres, 2, "for 1 regenerate ore")
	var animations: Array[String] = ["attack", "heal", "magic", "block"]
	check(await wait_until(func() -> bool: return not other.oldFace), "it turns over")
	check_eq(String((other.get_node("cardSprite") as AnimatedSprite2D).animation), animations[other.data.kind], "the frame follows the new kind")
	check(not _shown(other, "lblBuff"), "a regenerated card's buff is off")
	Global.ores = 0
	var kept: Dictionary = card.data.to_dict()
	slot.btn_upgrade.button_down.emit()
	slot.btn_upgrade.button_up.emit()
	check_eq(card.data.to_dict(), kept, "no ore, no upgrade")
	await tree.create_timer(0.2).timeout


## The counters say what they count, as the model has it.
func _check_counters(battle: BattleScene, label: String) -> void:
	check_eq(_text(battle, "GameScene/Player/Deck/TextEdit"), "Deck %d" % battle.battle.draw_pile.size(), "%s: the deck's counter" % label)
	check_eq(_text(battle, "GameScene/Player/Cemetery/TextEdit"), "Discard %d" % battle.battle.discard_pile.size(), "%s: the discard pile's counter" % label)


## The banner is up, clear of the hand and out of the mouse's way.
func _check_banner(battle: BattleScene, label: String) -> void:
	var banner: TurnBanner = battle.player.turn_banner
	check(banner.is_visible_in_tree(), "%s: the banner shows" % label)
	check_eq(_text(banner, "lblTurn"), "Your turn", "%s: it says whose turn it is" % label)
	check_eq([banner.mouse_filter, (banner.get_node("lblTurn") as Control).mouse_filter], [Control.MOUSE_FILTER_IGNORE, Control.MOUSE_FILTER_IGNORE], "%s: it takes no click" % label)
	battle.player.cards.finishMotion()
	for card: Card in battle.player.cards.get_children():
		check(battle.player.cards.canPlay(card), "%s: the cards can be played once they're dealt" % label)
		battle.player.cards.previewCard(card)
		check(not banner.get_global_rect().intersects(card.drawnRect()), "%s: clear of the hand" % label)
		check(not banner.get_global_rect().intersects(battle.player.preview_panel.get_global_rect()), "%s: clear of the preview" % label)
	battle.player.cards.clearPreview()
	check(not banner.get_global_rect().intersects((battle.enemies.current().get_node("Intent") as Control).get_global_rect()), "%s: clear of the enemy's panel" % label)


func test_the_banner_and_the_counters_through_turns_and_floors() -> void:
	var battle: BattleScene = await _open_battle(321)
	var model: BattleModel = battle.battle
	var banner: TurnBanner = battle.player.turn_banner
	# Nobody dies: 15 cards last five turns, so the sixth hand needs a reshuffle.
	var reshuffled: bool = false
	for turn: int in 6:
		var label: String = "turn %d" % turn
		_check_banner(battle, label)
		_check_counters(battle, label)
		check_eq(model.hand.size(), BattleRules.HAND_SIZE, "%s: a full hand" % label)
		if turn == 0:
			await tree.create_timer(TurnBanner.FADE_IN + TurnBanner.HOLD + TurnBanner.FADE_OUT + 0.3).timeout
			check(not banner.visible, "the banner goes away by itself")
		model.player.hp = 1000
		model.enemy.max_hp = 1000
		model.enemy.hp = 1000
		var discarded: int = model.discard_pile.size()
		battle.player.cards.cardAction(battle.player.cards.get_child(0) as Card)
		check(not banner.visible, "%s: played, so the banner is gone" % label)
		_check_counters(battle, label + ", played")
		await tree.create_timer(1.5).timeout
		check(not banner.visible, "%s: no banner in the enemy's turn" % label)
		check(await wait_until(func() -> bool: return not model.hand.is_empty(), 5.0), "%s: the next hand is dealt" % label)
		reshuffled = reshuffled or model.discard_pile.size() < discarded
	check(reshuffled, "the discard pile went back into the deck")

	battle.endFloor(true)
	check(not banner.visible, "the floor's end: no banner")
	_check_counters(battle, "the floor's end")
	battle.continueGameScene()
	_check_banner(battle, "the next floor")
	_check_counters(battle, "the next floor")
	battle.player.pause_menu.visible = true
	check(not banner.visible, "paused: no banner behind the menu")
	battle.player.pause_menu.visible = false

	battle.player.gameOver()
	battle.gameOver()
	_check_counters(battle, "game over")
	battle._on_btn_restart_pressed()
	_check_counters(battle, "Restart")
	check(not banner.visible, "Restart: no banner before the hand")
	check(await wait_until(func() -> bool: return not model.hand.is_empty(), 5.0), "Restart deals a hand")
	_check_banner(battle, "Restart's hand")
	_check_counters(battle, "Restart's hand")
