extends WimiTestCase
## N10: cards that deal, lift, fly and shuffle, in the real battle scene. The
## pictures take their time but the nodes and the counters are the model's at
## every frame; only a whole, dealt hand can be played, once; and whatever
## interrupts the motion (pause, a pile, the forge, game over, the menu) leaves
## every card where it belongs: whole, upright and still.

const VIEW_SIZE: Vector2i = Vector2i(1152, 648)
## Nothing to point at here.
const AWAY: Vector2 = Vector2(250, 300)
## The hit area's half size at rest (Scenes/card.tscn).
const HALF_HIT: Vector2 = Vector2(54, 75)
## Slow enough to click around while cards fly. (A long frame can't skip a
## flight at any speed here: Godot counts at most 8 physics steps of it.)
const SLOW: float = 0.4
const FAST: float = 4.0

## What is moving when something interrupts it.
enum Moment { DEAL, PLAY, RESHUFFLE, LIFT }

const MOMENT_NAMES: Array[String] = ["mid-deal", "mid-play", "mid-reshuffle", "mid-lift"]

var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant
var _original_window_size: Vector2i
var _original_ticks: int
var _original_scene: Node
var _battle_scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	_original_window_size = tree.root.size
	_original_scene = tree.current_scene
	# The tests wait for the mouse in physics frames: shorter ones, same steps.
	_original_ticks = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 300
	tree.root.size = VIEW_SIZE
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	Engine.time_scale = 1.0
	await _point_at(AWAY)
	tree.root.size = _original_window_size
	tree.current_scene = _original_scene
	Engine.physics_ticks_per_second = _original_ticks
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


## Opens a battle whose cards are still being dealt. Nobody dies in it.
func _open_battle(time_scale: float, seed_value: int = 7) -> BattleScene:
	Global.rng = _rng(seed_value)
	var battle: BattleScene = add_node(_battle_scene.instantiate()) as BattleScene
	_nobody_dies(battle.battle)
	# The battle resets the time scale when it opens.
	Engine.time_scale = time_scale
	return battle


func _nobody_dies(model: BattleModel) -> void:
	model.player.max_hp = 100000
	model.player.hp = 50000
	model.enemy.max_hp = 100000
	model.enemy.hp = 50000


func _dealt(battle: BattleScene) -> void:
	check(await wait_until(func() -> bool: return battle.player.cards.phase == HandCards.Phase.READY, 20.0), "the hand is dealt")


func _card(battle: BattleScene, index: int) -> Card:
	return battle.player.cards.get_child(index) as Card


func _hand(battle: BattleScene) -> Array[Card]:
	var hand: Array[Card] = []
	hand.assign(battle.player.cards.get_children())
	return hand


func _all_cards(battle: BattleScene) -> Array[Card]:
	return _hand(battle) + battle.player.deck.getCards() + battle.player.cemetery.getCards()


func _point_at(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await physics_frames(3)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = button
		click.pressed = pressed
		click.position = at
		click.global_position = at
		Input.parse_input_event(click)
		Input.flush_buffered_events()
		await physics_frames(3)


func _datas(cards: Array[Card]) -> Array[CardData]:
	var datas: Array[CardData] = []
	for card: Card in cards:
		datas.append(card.data)
	return datas


func _text(battle: BattleScene, path: String) -> String:
	return (battle.get_node("GameScene/Player/" + path) as Label).text


## The nodes and the counters are the model's piles, whatever is still moving.
func _piles_match(battle: BattleScene) -> bool:
	var model: BattleModel = battle.battle
	return (_datas(_hand(battle)) == model.hand
			and _datas(battle.player.deck.getCards()) == model.draw_pile
			and _datas(battle.player.cemetery.getCards()) == model.discard_pile
			and _text(battle, "Deck/TextEdit") == "Deck %d" % model.draw_pile.size()
			and _text(battle, "Cemetery/TextEdit") == "Discard %d" % model.discard_pile.size())


## Nothing of a flight or a lift is left on the card.
func _check_whole(card: Card, size: float, label: String) -> void:
	check_eq(card.motion, Card.Motion.NONE, "%s: it isn't moving" % label)
	check_near(card.scale, Vector2.ONE * size, 0.0001, "%s: full size" % label)
	check_near(card.modulate.a, 1.0, 0.0001, "%s: solid" % label)
	check_near(card.lift, 0.0, 0.0001, "%s: not raised" % label)
	check_near(card.hitRect().size, HALF_HIT * 2.0, 0.0001, "%s: its own hit area" % label)


## A card in a pile: out of sight.
func _check_put_away(cards: Array[Card], label: String) -> void:
	for card: Card in cards:
		check(not card.visible, "%s: out of sight" % label)
		check_eq(card.state, 0, "%s: not in the hand" % label)
		_check_whole(card, 1.0, label)
		check_near(card.rotation, 0.0, 0.0001, "%s: upright" % label)


## The hand is where Player.handPosition() says, leaning as handTilt() says.
func _check_hand_in_place(battle: BattleScene, label: String) -> void:
	var hand: Array[Card] = _hand(battle)
	check_eq(hand.size(), BattleRules.HAND_SIZE, "%s: a full hand" % label)
	for slot: int in hand.size():
		var card_label: String = "%s, hand card %d" % [label, slot]
		check(hand[slot].is_visible_in_tree(), "%s: it shows" % card_label)
		check_near(hand[slot].global_position, battle.player.handPosition(slot), 0.001, "%s: in its place" % card_label)
		check_near(hand[slot].rotation, battle.player.handTilt(slot), 0.0001, "%s: leaning as the hand fans" % card_label)
		_check_whole(hand[slot], 1.0, card_label)


func _check_no_backs(battle: BattleScene, label: String) -> void:
	check(not battle.player.reshuffle_flight.visible, "%s: no card backs in the air" % label)


# --- The deal ----------------------------------------------------------------

func test_the_hand_is_dealt_one_card_after_another() -> void:
	var battle: BattleScene = _open_battle(SLOW)
	var hand: HandCards = battle.player.cards
	var pile: Vector2 = battle.player.deck.middle()
	check_eq(hand.phase, HandCards.Phase.DEALING, "the battle opens on a deal")
	check(_piles_match(battle), "the piles are the model's already")
	for card: Card in _hand(battle):
		check_near(card.global_position, pile, 0.001, "every card starts from the deck pile")
		check(not card.visible, "unseen until its turn")
	var out_order: Array[int] = []
	var landed_order: Array[int] = []
	var farthest: Array[float] = [0.0, 0.0, 0.0]
	var clicked: bool = false
	while hand.phase == HandCards.Phase.DEALING:
		await tree.process_frame
		for slot: int in 3:
			var card: Card = _card(battle, slot)
			if card.visible and not slot in out_order:
				out_order.append(slot)
			if card.motion == Card.Motion.NONE and not slot in landed_order:
				landed_order.append(slot)
			var gone: float = card.global_position.distance_to(pile)
			if card.motion == Card.Motion.DEALT:
				check(gone >= farthest[slot] - 0.001, "card %d only moves away from the deck" % slot)
				farthest[slot] = gone
		if not clicked and landed_order == ([0] as Array[int]):
			clicked = true
			await _point_at(battle.player.handPosition(0))
			check_eq(hand.previewed, _card(battle, 0), "a card already dealt can be pointed at")
			check(battle.player.preview_panel.is_visible_in_tree(), "and says what it does")
			if check(hand.phase == HandCards.Phase.DEALING, "the others are still on their way"):
				await _click(battle.player.handPosition(0))
				check_eq(battle.battle.hand.size(), 3, "a click during the deal plays nothing")
				check_eq(battle.battle.discard_pile.size(), 0, "and discards nothing")
	check(clicked, "the click came mid-deal")
	check_eq(out_order, [0, 1, 2] as Array[int], "they leave the deck one after another")
	check_eq(landed_order, [0, 1, 2] as Array[int], "and land one after another")
	await _point_at(AWAY)
	check(await wait_until(func() -> bool: return is_zero_approx(_card(battle, 0).lift)), "the card goes back down")
	_check_hand_in_place(battle, "dealt")
	await _click(battle.player.handPosition(0))
	check_eq(battle.battle.discard_pile.size(), 3, "once it's dealt, a click plays")


func test_the_rhythm_stays() -> void:
	check_between(HandCards.DEAL_STEP * 2 + HandCards.DEAL_SECONDS, 0.4, 0.6, "three cards are dealt in about half a second")
	check_between(HandCards.PLAY_SECONDS, 0.15, 0.3, "a play flies in about a quarter")
	check_lt(HandCards.DISCARD_STEP + HandCards.DISCARD_SECONDS, 0.4, "the others are gone well before the enemy's turn")
	check_lt(ReshuffleFlight.SECONDS, 0.5, "a reshuffle is under half a second")
	check_lt(Player.RESHUFFLE_DELAY, ReshuffleFlight.SECONDS, "and the deal doesn't wait for all of it")


# --- A play ------------------------------------------------------------------

func test_only_the_left_button_plays_a_card() -> void:
	var battle: BattleScene = _open_battle(FAST)
	await _dealt(battle)
	var card: Card = _card(battle, 1)
	var at: Vector2 = card.global_position
	watch_signals(Global)
	await _point_at(at)
	for button: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE] as Array[MouseButton]:
		await _click(at, button)
		check_signal_count(Global, &"cardAction", 0, "mouse button %d plays nothing" % button)
		check_eq(battle.battle.hand.size(), BattleRules.HAND_SIZE, "and the hand is whole")
	await _click(at)
	check_signal_count(Global, &"cardAction", 1, "the left one plays it")


func test_a_second_click_mid_flight_plays_nothing() -> void:
	var battle: BattleScene = _open_battle(FAST)
	await _dealt(battle)
	var model: BattleModel = battle.battle
	var cards: Array[Card] = _hand(battle)
	var places: Array[Vector2] = []
	for card: Card in cards:
		card.data.kind = CardData.Kind.ATTACK
		card.data.buff_active = false
		places.append(card.global_position)
	Engine.time_scale = SLOW
	watch_signals(Global)
	await _point_at(places[1])
	await _click(places[1])
	var enemy_hp: int = model.enemy.hp
	check_eq(enemy_hp, 50000 - cards[1].data.power, "the click plays the card under it")
	check(_piles_match(battle), "all three are in the discard pile at once")
	check_eq(model.discard_pile.size(), 3, "all three")
	for card: Card in cards:
		check(card.visible and card.motion == Card.Motion.LEAVING, "and still on their way there on screen")
	for at: Vector2 in places + ([cards[0].global_position, cards[1].global_position, cards[2].global_position] as Array[Vector2]):
		await _point_at(at)
		await _click(at)
	for card: Card in cards:
		battle.player.cards.cardAction(card)
	check(cards[1].motion == Card.Motion.LEAVING, "the card was in the air all along")
	check_signal_count(Global, &"cardAction", 1, "one turn, one card")
	check_eq(model.enemy.hp, enemy_hp, "the enemy is hit once")
	check_eq(battle.player.cards.previewed, null, "nothing lifts either")
	check(await wait_until(func() -> bool: return cards.all(func(card: Card) -> bool: return card.motion == Card.Motion.NONE), 10.0), "they arrive")
	_check_put_away(cards, "after the play")


func test_a_played_card_flies_to_its_target() -> void:
	for kind: int in CardData.Kind.size():
		var battle: BattleScene = _open_battle(FAST)
		await _dealt(battle)
		var card: Card = _card(battle, 2)
		var others: Array[Card] = [_card(battle, 0), _card(battle, 1)]
		card.data.kind = kind as CardData.Kind
		var target: Vector2 = battle.enemies.current().sprite_2d.global_position
		match kind:
			CardData.Kind.HEAL:
				target = (battle.get_node("GameScene/Player/HP") as Control).get_global_rect().get_center()
			CardData.Kind.BLOCK:
				target = (battle.get_node("GameScene/Player/Block/Shield") as Control).get_global_rect().get_center()
		Engine.time_scale = SLOW
		battle.player.cards.cardAction(card)
		var start: float = card.position.distance_to(target)
		var nearest: float = start
		var pile: Vector2 = battle.player.cemetery.middle()
		var slid: Array[float] = [others[0].position.distance_to(pile), others[1].position.distance_to(pile)]
		var starts: Array[float] = slid.duplicate()
		while card.motion == Card.Motion.LEAVING or others[1].motion == Card.Motion.LEAVING:
			await tree.process_frame
			if card.motion == Card.Motion.LEAVING:
				nearest = minf(nearest, card.position.distance_to(target))
			for i: int in 2:
				if others[i].motion == Card.Motion.LEAVING:
					slid[i] = minf(slid[i], others[i].position.distance_to(pile))
		check_lt(nearest, start * 0.5, "card kind %d gets to its target (%.0f px of %.0f left)" % [kind, nearest, start])
		for i: int in 2:
			check_lt(slid[i], starts[i] * 0.5, "card kind %d: the other card %d slides to the discard pile" % [kind, i])
		_check_put_away([card, others[0], others[1]] as Array[Card], "kind %d" % kind)
		battle.queue_free()
		await tree.process_frame


# --- Turns and the reshuffle -------------------------------------------------

func test_turns_through_a_reshuffle_keep_the_models_piles() -> void:
	var battle: BattleScene = _open_battle(FAST, 321)
	var replay: BattleModel = BattleModel.new(_rng(321), OreStock.new())
	replay.new_deck()
	replay.draw()
	replay.new_enemy()
	_nobody_dies(replay)
	var backs_flew: int = 0
	var frames_seen: int = 0
	for turn: int in 7:
		await _dealt(battle)
		var label: String = "turn %d" % turn
		var model: BattleModel = battle.battle
		check_eq([model.draw_pile.size(), model.hand.size(), model.discard_pile.size()], [replay.draw_pile.size(), 3, replay.discard_pile.size()], "%s: the piles are the replay's" % label)
		check_eq([model.draw_pile.size(), model.discard_pile.size()], [12 - 3 * (turn % 5), 3 * (turn % 5)], "%s: 15 cards last five turns" % label)
		_check_hand_in_place(battle, label)
		_check_put_away(battle.player.deck.getCards(), label + ", in the deck")
		_check_put_away(battle.player.cemetery.getCards(), label + ", discarded")
		var played: int = turn % 3
		battle.player.cards.cardAction(_card(battle, played))
		check_eq(battle.player.cards.phase, HandCards.Phase.WAITING, "%s: played" % label)
		replay.play_card(replay.hand[played])
		replay.discard_hand()
		replay.bleed_tick()
		replay.enemy_turn()
		replay.draw()
		var backs: bool = false
		while battle.player.cards.phase != HandCards.Phase.READY:
			frames_seen += 1
			if not check(_piles_match(battle), "%s: the nodes and the counters are the model's at every frame" % label):
				return
			backs = backs or battle.player.reshuffle_flight.visible
			await tree.process_frame
			if frames_seen > 20000:
				fail("%s: the next hand never came" % label)
				return
		backs_flew += 1 if backs else 0
		check_eq(backs, turn == 4, "%s: card backs fly only when the discard pile goes back" % label)
	check_eq(backs_flew, 1, "one reshuffle in seven turns")
	check(await wait_until(func() -> bool: return not battle.player.reshuffle_flight.visible), "the backs are gone")


func test_a_reshuffle_under_an_open_discard_pile_leaves_no_card_on_the_table() -> void:
	var battle: BattleScene = _open_battle(FAST)
	_to_the_last_hand(battle)
	battle.player.deckCemeteryView = 1
	battle.player.viewCards(battle.player.cemetery.getCards())
	check(battle.player.cemetery.getCards()[0].visible, "looking through the discard pile")
	battle.player.draw(BattleRules.HAND_SIZE)
	check(_piles_match(battle), "the hand is dealt under it")
	battle.player._on_button_pressed()
	check(not battle.player.viewingCards, "the viewer closes")
	await _dealt(battle)
	_check_hand_in_place(battle, "closed")
	_check_put_away(battle.player.deck.getCards(), "closed, in the deck")


## Skips to the turn after the deck's last hand: 0 in the deck, 15 discarded.
func _to_the_last_hand(battle: BattleScene) -> void:
	battle.player.cards.finishMotion()
	while true:
		battle.battle.discard_hand()
		battle.player.cards.killCards()
		if battle.battle.draw_pile.is_empty():
			return
		battle.player.draw(BattleRules.HAND_SIZE)
		battle.player.cards.finishMotion()


# --- Interruptions -----------------------------------------------------------

## A battle caught with cards (or card backs) in the air, or a card half way up.
func _caught(moment: Moment) -> BattleScene:
	var battle: BattleScene = _open_battle(1.0)
	# This frame was measured at the last speed set, up to FAST: a lift begun in it
	# could be over in its first step. The next one goes by the new speed.
	await tree.process_frame
	var player: Player = battle.player
	var middle: Callable = func() -> bool:
		var card: Card = _card(battle, 1)
		return card.visible and card.position.distance_to(player.deck.middle()) > 60.0
	match moment:
		Moment.PLAY:
			player.cards.finishMotion()
			var played: Card = _card(battle, 0)
			var from: Vector2 = played.position
			player.cards.cardAction(played)
			middle = func() -> bool: return played.position.distance_to(from) > 40.0
		Moment.RESHUFFLE:
			_to_the_last_hand(battle)
			player.draw(BattleRules.HAND_SIZE)
			middle = func() -> bool: return player.reshuffle_flight.progress > 0.2
		Moment.LIFT:
			player.cards.finishMotion()
			player.cards.previewCard(_card(battle, 0))
			middle = func() -> bool: return _card(battle, 0).lift > 2.0
	check(await wait_until(middle, 20.0), "%s: under way" % MOMENT_NAMES[moment])
	check(_in_the_air(battle, moment), "%s: caught before the end" % MOMENT_NAMES[moment])
	return battle


func _in_the_air(battle: BattleScene, moment: Moment) -> bool:
	match moment:
		Moment.RESHUFFLE:
			return battle.player.reshuffle_flight.visible
		Moment.LIFT:
			return _card(battle, 0).lift > 0.0 and _card(battle, 0).lift < Card.LIFT
	return _all_cards(battle).any(func(card: Card) -> bool: return card.motion != Card.Motion.NONE)


## Longer than any flight: one that wasn't stopped would show by now.
func _let_time_pass() -> void:
	Engine.time_scale = FAST
	await tree.create_timer(0.8).timeout


func _check_forge(battle: BattleScene, label: String) -> void:
	_check_no_backs(battle, label)
	var slots: Array[ForgeSlot] = battle.forge.getSlots()
	check_eq(battle.player.deck.getDeckSize(), 15, "%s: every card is in the forge" % label)
	for slot: ForgeSlot in slots:
		check(slot.card.visible, "%s: the card shows" % label)
		check_near(slot.card.global_position, slot.card_place.get_global_rect().get_center(), 0.5, "%s: in its slot" % label)
		check_near(slot.card.rotation, 0.0, 0.0001, "%s: upright" % label)
		_check_whole(slot.card, ForgeSlot.CARD_SCALE, label)


func test_the_forge_opening_mid_flight() -> void:
	for moment: int in Moment.size():
		var battle: BattleScene = await _caught(moment as Moment)
		var label: String = "the forge, " + MOMENT_NAMES[moment]
		battle.endFloor(true)
		_check_forge(battle, label)
		await _let_time_pass()
		_check_forge(battle, label + ", later")
		check(_piles_match(battle), "%s: the piles are the model's" % label)
		battle.continueGameScene()
		_nobody_dies(battle.battle)
		await _dealt(battle)
		_check_hand_in_place(battle, label + ", the next floor")
		_check_put_away(battle.player.deck.getCards(), label + ", the next floor's deck")
		battle.queue_free()
		await tree.process_frame


func test_game_over_and_restart_mid_flight() -> void:
	for moment: int in Moment.size():
		var battle: BattleScene = await _caught(moment as Moment)
		var label: String = "game over, " + MOMENT_NAMES[moment]
		battle.player.gameOver()
		_check_no_backs(battle, label)
		_check_put_away(_all_cards(battle), label)
		check_eq(battle.player.deck.getDeckSize(), 15, "%s: every card is back in the deck" % label)
		battle.gameOver()
		await _let_time_pass()
		_check_put_away(_all_cards(battle), label + ", later")
		battle._on_btn_restart_pressed()
		_check_put_away(_all_cards(battle), label + ", Restart")
		await _dealt(battle)
		_check_hand_in_place(battle, label + ", Restart's hand")
		check(_piles_match(battle), "%s: the piles are the model's" % label)
		check(battle.player.cards.canPlay(_card(battle, 0)), "%s: and it can be played" % label)
		battle.queue_free()
		await tree.process_frame


func test_restart_straight_from_a_flight() -> void:
	for moment: int in Moment.size():
		var battle: BattleScene = await _caught(moment as Moment)
		var label: String = "Restart, " + MOMENT_NAMES[moment]
		Engine.time_scale = FAST
		battle._on_btn_restart_pressed()
		_check_no_backs(battle, label)
		_check_put_away(_all_cards(battle), label)
		await _dealt(battle)
		_check_hand_in_place(battle, label)
		battle.queue_free()
		await tree.process_frame


func test_pausing_mid_flight_freezes_it_and_resuming_ends_it() -> void:
	for moment: int in Moment.size():
		var battle: BattleScene = await _caught(moment as Moment)
		var label: String = "paused, " + MOMENT_NAMES[moment]
		var esc: InputEventAction = InputEventAction.new()
		esc.action = &"Pause_Exit"
		esc.pressed = true
		Input.parse_input_event(esc)
		await frames(2)
		Input.action_release("Pause_Exit")
		check(battle.player.pause_menu.visible, "%s: Esc pauses" % label)
		check_eq(Engine.time_scale, 0.0, "%s: time stops" % label)
		if moment == Moment.LIFT:
			_check_hand_in_place(battle, label + ": the raised card is put down at once")
		var before: Array[Transform2D] = []
		for card: Card in _all_cards(battle):
			before.append(card.global_transform)
		var progress: float = battle.player.reshuffle_flight.progress
		await tree.create_timer(0.3, true, false, true).timeout
		var after: Array[Transform2D] = []
		for card: Card in _all_cards(battle):
			after.append(card.global_transform)
		check_eq(after, before, "%s: no card moves" % label)
		check_eq(battle.player.reshuffle_flight.progress, progress, "%s: nor the card backs" % label)
		for card: Card in _all_cards(battle):
			battle.player.cards.cardAction(card)
		check_eq(battle.battle.discard_pile.size(), 3 if moment == Moment.PLAY else 0, "%s: nothing can be played" % label)
		battle.player.pause_menu.call("_on_resume_button_pressed")
		Engine.time_scale = FAST
		await _dealt(battle)
		check(await wait_until(func() -> bool: return not battle.player.reshuffle_flight.visible), "%s: the backs land" % label)
		_check_hand_in_place(battle, label + ", resumed")
		_check_put_away(battle.player.deck.getCards() + battle.player.cemetery.getCards(), label + ", resumed, the piles")
		battle.queue_free()
		await tree.process_frame


func _check_viewed(cards: Array[Card], label: String) -> void:
	for card: Card in cards:
		check(card.visible, "%s: it shows" % label)
		check_eq(card.z_index, 10, "%s: over the table" % label)
		check_near(card.rotation, 0.0, 0.0001, "%s: upright" % label)
		_check_whole(card, 1.0, label)


func test_opening_a_pile_mid_flight() -> void:
	for moment: int in Moment.size():
		for discard: bool in [false, true]:
			if discard and moment != Moment.PLAY:
				continue # The discard pile is empty: it doesn't open.
			var battle: BattleScene = await _caught(moment as Moment)
			var player: Player = battle.player
			var label: String = "the %s open, %s" % ["discard pile" if discard else "deck", MOMENT_NAMES[moment]]
			var pile: Array[Card] = player.cemetery.getCards() if discard else player.deck.getCards()
			var other: Array[Card] = player.deck.getCards() if discard else player.cemetery.getCards()
			player.deckCemeteryView = 1 if discard else 2
			player.viewCards(pile)
			var places: Array[Vector2] = []
			for card: Card in pile:
				places.append(card.position)
			_check_viewed(pile, label)
			_check_put_away(other, label + ", the other pile")
			_check_no_backs(battle, label)
			if moment != Moment.PLAY:
				_check_hand_in_place(battle, label)
				player.cards.cardAction(_card(battle, 0))
				check_eq(battle.battle.hand.size(), 3, "%s: nothing is played under it" % label)
			# Shorter than the enemy's turn, longer than any flight.
			Engine.time_scale = 1.0
			await tree.create_timer(0.5).timeout
			_check_viewed(pile, label + ", later")
			for i: int in pile.size():
				check_near(pile[i].position, places[i], 0.001, "%s: it stays where it's shown" % label)
			player._on_button_pressed()
			_check_put_away(pile, label + ", closed")
			Engine.time_scale = FAST
			await _dealt(battle)
			_check_hand_in_place(battle, label + ", closed")
			check(player.cards.canPlay(_card(battle, 0)), "%s: closed, and the hand can be played" % label)
			battle.queue_free()
			await tree.process_frame


func test_leaving_for_the_main_menu_mid_flight() -> void:
	for moment: int in Moment.size():
		var battle: BattleScene = await _caught(moment as Moment)
		var label: String = "the main menu, " + MOMENT_NAMES[moment]
		tree.current_scene = battle
		Engine.time_scale = 0.0
		battle.player.pause_menu.visible = true
		battle.player.pause_menu.call("_on_main_menu_button_pressed")
		await settle()
		check(tree.current_scene is Control, "%s: it opens" % label)
		check(not is_instance_valid(battle), "%s: the battle is gone, cards and all" % label)
		await tree.create_timer(0.1).timeout
		var menu: Node = tree.current_scene
		tree.current_scene = null
		menu.queue_free()
		await tree.process_frame


# --- The fan and the mouse ---------------------------------------------------

func test_hovering_a_leaning_card_does_not_flicker() -> void:
	var battle: BattleScene = _open_battle(FAST)
	await _dealt(battle)
	Engine.time_scale = 1.0
	check_gt(battle.player.handTilt(0), 0.01, "the right card leans right")
	check_near(battle.player.handTilt(1), 0.0, 0.0001, "the middle one is upright")
	check_lt(battle.player.handTilt(2), -0.01, "the left one leans left")
	for slot: int in [0, 2]:
		var outward: float = 1.0 if slot == 0 else -1.0
		var card: Card = _card(battle, slot)
		var area: Area2D = card.get_node("Area2D") as Area2D
		var rest: Transform2D = card.global_transform
		for corner: Vector2 in [Vector2(outward * (HALF_HIT.x - 1), HALF_HIT.y - 1), Vector2(0, HALF_HIT.y - 1), Vector2(outward * (HALF_HIT.x - 1), 1 - HALF_HIT.y)]:
			var label: String = "card %d at %s" % [slot, corner]
			await _point_at(AWAY)
			check(await wait_until(func() -> bool: return is_zero_approx(card.lift)), "%s: down" % label)
			var exits: Array[int] = [0]
			var count: Callable = func() -> void: exits[0] += 1
			area.mouse_exited.connect(count)
			await _point_at(rest * corner)
			check(card.lifted, "%s: pointed at, it's lifted" % label)
			check(await wait_until(func() -> bool: return is_equal_approx(card.lift, Card.LIFT)), "%s: all the way" % label)
			await physics_frames(10)
			check(card.lifted and card.pointed, "%s: and stays" % label)
			check_eq(exits[0], 0, "%s: the mouse never leaves it, on the way up or there" % label)
			check_near(card.global_position, rest * Vector2(0, -Card.LIFT), 0.001, "%s: raised along its own upright" % label)
			area.mouse_exited.disconnect(count)
			var panel: Rect2 = battle.player.preview_panel.get_global_rect()
			check(Rect2(Vector2.ZERO, VIEW_SIZE).encloses(panel), "%s: the panel is in the view" % label)
			check(not panel.intersects(card.drawnRect()), "%s: and clear of the card" % label)
			check_near(panel.get_center().x, card.global_position.x, 1.0, "%s: over it" % label)


func test_where_two_cards_overlap_the_lifted_one_wins() -> void:
	var battle: BattleScene = _open_battle(FAST)
	await _dealt(battle)
	Engine.time_scale = 1.0
	var hand: HandCards = battle.player.cards
	var right: Card = _card(battle, 0)
	var middle: Card = _card(battle, 1)
	# The right card's bottom left corner, over the upright middle card's edge.
	var overlap: Vector2 = right.global_transform * Vector2(3 - HALF_HIT.x, HALF_HIT.y - 3)
	check(Rect2(middle.global_position - HALF_HIT, HALF_HIT * 2.0).has_point(overlap), "the fanned cards overlap there")
	for first: Card in [middle, right]:
		var second: Card = right if first == middle else middle
		await _point_at(first.place)
		await _point_at(overlap)
		check(first.pointed and second.pointed, "the mouse is on both")
		check_eq(hand.previewed, first, "the one already up stays up")
		await _point_at(second.place)
		check_eq(hand.previewed, second, "until the mouse leaves it")
	right.data.kind = CardData.Kind.ATTACK
	middle.data.kind = CardData.Kind.ATTACK
	right.data.power = 1000
	middle.data.power = 2000
	await _point_at(right.place)
	await _point_at(overlap)
	watch_signals(Global)
	await _click(overlap)
	check_signal_count(Global, &"cardAction", 1, "a click there plays one card")
	check_signal_args(Global, &"cardAction", [right], -1, "the lifted one")
