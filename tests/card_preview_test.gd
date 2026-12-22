extends WimiTestCase
## N6: pointing at a card in the hand lifts it and says what playing it does
## now. Every card kind, with and without each buff, is pointed at with the
## mouse against every enemy in the real battle scene; the panel's words and
## the bars' chunks are read from the nodes, then the card is played and what
## really changed must be what they said. Then: the lift doesn't flicker, the
## preview is gone whenever the card can't be played, the panel stays in the
## view, and the wording's edge cases.

const VIEW: Rect2 = Rect2(0, 0, 1152, 648)
## Nothing to point at here.
const AWAY: Vector2 = Vector2(250, 300)
## The hit area's half size at rest (Scenes/card.tscn).
const HALF_HIT: Vector2 = Vector2(54, 75)
const CARD_NAMES: Array[String] = ["Attack", "Heal", "Magic", "Block"]
const ENEMY_NAMES: Array[String] = ["Chupa-Cu", "Greato Doggo", "Samara", "Orc"]
const BUFF_LEVEL: int = 2

var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant
var _original_window_size: Vector2i
var _original_ticks: int
## Kept through a test, or every battle opened would load its music and art again.
var _battle_scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	_original_window_size = tree.root.size
	# The tests wait for the mouse in physics frames: shorter ones, same steps.
	_original_ticks = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 300
	tree.root.size = Vector2i(VIEW.size)
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	Engine.time_scale = 1.0
	await _point_at(AWAY)
	tree.root.size = _original_window_size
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

func _open_battle(seed_value: int = 7, deck_size: int = BattleRules.DECK_SIZE) -> BattleScene:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	Global.rng = rng
	var opened: Node = _battle_scene.instantiate()
	(opened.get_node("GameScene/Player") as Player).DeckSize = deck_size
	var battle: BattleScene = add_node(opened) as BattleScene
	await physics_frames(2)
	# The deal has its own tests (card_motion_test.gd).
	battle.player.cards.finishMotion()
	return battle


## Moves the mouse there. Through Input: Godot asks it where the mouse is on
## every physics frame, as it does for a mouse that isn't moving.
func _point_at(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	# Now, not at the next drawn frame: a slow one covers several physics frames.
	Input.flush_buffered_events()
	await physics_frames(3)


func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		Input.parse_input_event(click)
		Input.flush_buffered_events()
		await physics_frames(3)


func _card(battle: BattleScene, index: int) -> Card:
	return battle.player.cards.get_child(index) as Card


func _lifted(battle: BattleScene) -> Array[Card]:
	var lifted: Array[Card] = []
	for card: Card in battle.player.cards.get_children():
		if card.lifted:
			lifted.append(card)
	return lifted


func _label(battle: BattleScene, line: String) -> Label:
	return battle.get_node("GameScene/Player/Preview/Lines/" + line) as Label


func _panel(battle: BattleScene) -> Control:
	return battle.get_node("GameScene/Player/Preview") as Control


func _own_chunk(battle: BattleScene) -> WimiBarChunk:
	return battle.get_node("GameScene/Player/HP/Chunk") as WimiBarChunk


func _enemy_chunk(battle: BattleScene) -> WimiBarChunk:
	return battle.enemies.current().get_node("HP/Chunk") as WimiBarChunk


func _check_no_preview(battle: BattleScene, label: String) -> void:
	check(not _panel(battle).is_visible_in_tree(), "%s: no panel" % label)
	check(_lifted(battle).is_empty(), "%s: no card is lifted" % label)
	check(not _own_chunk(battle).visible, "%s: no chunk on your HP bar" % label)
	check(not _enemy_chunk(battle).visible, "%s: no chunk on the enemy's HP bar" % label)
	check_eq((battle.get_node("GameScene/Player/HP") as ProgressBar).max_value, float(battle.battle.player.max_hp), "%s: your bar is on your max HP" % label)


func _set_card(card: Card, kind: int, power: int, buff: int = -1, buff_level: int = 0) -> void:
	card.data.kind = kind as CardData.Kind
	card.data.power = power
	card.data.buff_active = buff >= 0
	card.data.buff = maxi(buff, 0) as CardData.Buff
	card.data.buff_level = buff_level


func _set_enemy(battle: BattleScene, kind: int, variant: int, hp: int, max_hp: int) -> void:
	var enemy: EnemyData = battle.battle.enemy
	enemy.kind = kind as EnemyData.Kind
	enemy.variant = variant
	enemy.hp = hp
	enemy.max_hp = max_hp
	battle.enemies.current().setup(enemy)


func _wasted(amount: int) -> String:
	return "1 is wasted" if amount == 1 else "%d are wasted" % amount


## The effect line the card should have shown, from what playing it changed.
func _effect_that_happened(card: CardData, you: PlayerState, before: Dictionary, enemy: EnemyData, enemy_before: Dictionary) -> String:
	var hp_before: int = before["hp"]
	var block_before: int = before["block"]
	var enemy_hp_before: int = enemy_before["hp"]
	match card.kind:
		CardData.Kind.ATTACK, CardData.Kind.MAGIC:
			var lost: int = enemy_hp_before - enemy.hp
			if lost != card.power:
				return "Deal %d → %d (weak to magic)" % [card.power, lost]
			return "Deal %d" % lost
		CardData.Kind.HEAL:
			var gained: int = you.hp - hp_before
			var given: int = BattleRules.int_div(card.power * BattleRules.heal_kept(enemy), 100)
			var waste: String = _wasted(given - gained) if given > gained else ""
			if enemy.kind == EnemyData.Kind.CHUPA_CU:
				var percent: int = [30, 50, 80][enemy.variant]
				return "Heal %d: you +%d, it +%d (it steals %d%%%s)" % [card.power, gained, enemy.hp - enemy_hp_before, percent, "; " + waste if waste != "" else ""]
			return "Heal %d: you +%d%s" % [card.power, gained, " (%s)" % waste if waste != "" else ""]
	var block: int = you.block - block_before
	return "Block +%d (you'd have %d/%d%s)" % [block, you.block, you.max_block, "; " + _wasted(card.power - block) if card.power > block else ""]


## The buff line it should have shown.
func _buff_that_happened(card: CardData, you: PlayerState, before: Dictionary) -> String:
	if not card.buff_active:
		return ""
	var max_block_before: int = before["max_block"]
	var max_hp_before: int = before["max_hp"]
	var turns_before: int = before["bleeding_turns"]
	match card.buff:
		CardData.Buff.BLOCK:
			return "Buff Lvl %d: max block +%d for this run" % [card.buff_level, you.max_block - max_block_before]
		CardData.Buff.MAX_HP:
			return "Buff Lvl %d: max HP +%d for this run" % [card.buff_level, you.max_hp - max_hp_before]
	if not you.bleeding:
		return "Buff Lvl %d: stops your bleeding" % card.buff_level
	return "Buff Lvl %d: %d bleeding turns less (%d left)" % [card.buff_level, turns_before - you.bleeding_turns, you.bleeding_turns]


## A chunk must run between these two HP values, where the bar's fill ends for
## each of them; none when nothing changes.
func _check_chunk(chunk: WimiBarChunk, from: int, to: int, max_value: int, label: String) -> void:
	check_eq(chunk.visible, from != to, "%s: a chunk shows only for a change (%d to %d)" % [label, from, to])
	if from == to:
		return
	var bar: ProgressBar = chunk.get_parent() as ProgressBar
	check_eq([chunk.from_value, chunk.to_value], [float(from), float(to)], "%s: the chunk's ends" % label)
	check_eq(bar.max_value, float(max_value), "%s: the bar's scale" % label)
	var rect: Rect2 = Rect2(chunk.outline()[0], chunk.outline()[2] - chunk.outline()[0])
	check_near(rect.position.x, bar.size.x * mini(from, to) / max_value, 9.0, "%s: the chunk's left edge" % label)
	check_near(rect.end.x, bar.size.x * maxi(from, to) / max_value, 9.0, "%s: the chunk's right edge" % label)
	check(chunk.get_index() < bar.get_node("hpLabel").get_index(), "%s: it is under the bar's number" % label)


## Points at each card kind, with each buff and none, against the three
## variants of one enemy kind, then plays it.
func _check_against(enemy_kind: int) -> void:
	for variant: int in BattleRules.ENEMY_VARIANTS:
		for kind: int in CardData.Kind.size():
			for buff: int in range(-1, CardData.Buff.size()):
				var label: String = "%s %d, %s, buff %d" % [ENEMY_NAMES[enemy_kind], variant, CARD_NAMES[kind], buff]
				# Just the hand: this opens 192 battles.
				var battle: BattleScene = await _open_battle(7, BattleRules.HAND_SIZE)
				var model: BattleModel = battle.battle
				var card: Card = _card(battle, (kind + buff + 1) % 3)
				var you: PlayerState = model.player
				you.hp = 6
				you.block = 1
				you.bleeding = true
				you.bleeding_turns = 2 + variant # The buff stops it, or leaves 1 or 2.
				battle.player.updateHUD()
				_set_enemy(battle, enemy_kind, variant, 40, 42)
				_set_card(card, kind, 3 + variant * 2, buff, BUFF_LEVEL)
				_check_no_preview(battle, label + " before")

				await _point_at(card.global_position)
				check_eq(_lifted(battle), [card] as Array[Card], "%s: pointing at it lifts it, alone" % label)
				check(_panel(battle).is_visible_in_tree(), "%s: the panel shows" % label)
				var effect: String = _label(battle, "lblEffect").text
				var buff_line: String = _label(battle, "lblBuff").text if _label(battle, "lblBuff").is_visible_in_tree() else ""
				var before: Dictionary = you.to_dict()
				var enemy_before: Dictionary = model.enemy.to_dict()
				var expected: Dictionary = model.preview_card(card.data)
				var hp_after: int = expected["hp_after"]
				var max_hp_after: int = expected["max_hp_after"]
				var enemy_hp_after: int = expected["enemy_hp_after"]
				_check_chunk(_own_chunk(battle), 6, hp_after, max_hp_after, label + ", you")
				_check_chunk(_enemy_chunk(battle), 40, enemy_hp_after, 42, label + ", enemy")

				battle.player.cards.cardAction(card)
				check_eq(effect, _effect_that_happened(card.data, you, before, model.enemy, enemy_before), "%s: the card did what the panel said" % label)
				check_eq(buff_line, _buff_that_happened(card.data, you, before), "%s: so did its buff" % label)
				check_eq([you.hp, you.max_hp, model.enemy.hp], [hp_after, max_hp_after, enemy_hp_after], "%s: the bars went where the chunks said" % label)
				battle.player.cards.finishMotion() # The card lands.
				_check_no_preview(battle, label + " played")
				await _point_at(AWAY)
				battle.queue_free()
				await tree.process_frame


# --- What it says is what happens --------------------------------------------

func test_every_card_against_chupa_cu() -> void:
	await _check_against(EnemyData.Kind.CHUPA_CU)


func test_every_card_against_greato_doggo() -> void:
	await _check_against(EnemyData.Kind.GREATO_DOGGO)


func test_every_card_against_samara() -> void:
	await _check_against(EnemyData.Kind.SAMARA)


func test_every_card_against_orc() -> void:
	await _check_against(EnemyData.Kind.ORC)


func _say(card: CardData, you: PlayerState, enemy: EnemyData) -> Array[String]:
	var preview: CardPreview = CardPreview.new(card, you, enemy)
	return [preview.effect_text, preview.buff_text]


func _made_card(kind: CardData.Kind, power: int, buff: int = -1, buff_level: int = 1) -> CardData:
	var card: CardData = CardData.new()
	card.kind = kind
	card.power = power
	card.buff_active = buff >= 0
	card.buff = maxi(buff, 0) as CardData.Buff
	card.buff_level = buff_level if buff >= 0 else 0
	return card


func _made_enemy(kind: EnemyData.Kind, variant: int, hp: int, max_hp: int) -> EnemyData:
	var enemy: EnemyData = EnemyData.new()
	enemy.kind = kind
	enemy.variant = variant
	enemy.hp = hp
	enemy.max_hp = max_hp
	return enemy


func test_wording_edge_cases() -> void:
	var you: PlayerState = PlayerState.new()
	var orc: EnemyData = _made_enemy(EnemyData.Kind.ORC, 0, 6, 10)
	var doggo: EnemyData = _made_enemy(EnemyData.Kind.GREATO_DOGGO, 0, 9, 10)
	var chupa: EnemyData = _made_enemy(EnemyData.Kind.CHUPA_CU, 1, 5, 10)
	var full_chupa: EnemyData = _made_enemy(EnemyData.Kind.CHUPA_CU, 1, 10, 10)
	var attack: CardData.Kind = CardData.Kind.ATTACK
	var magic: CardData.Kind = CardData.Kind.MAGIC
	var heal: CardData.Kind = CardData.Kind.HEAL
	var block: CardData.Kind = CardData.Kind.BLOCK
	check_eq(_say(_made_card(attack, 5), you, orc)[0], "Deal 5", "1 HP left")
	check_eq(_say(_made_card(attack, 6), you, orc)[0], "Deal 6: kills it", "exactly its HP")
	check_eq(_say(_made_card(attack, 9), you, orc)[0], "Deal 9: kills it", "over its HP")
	check_eq(_say(_made_card(magic, 6), you, orc)[0], "Deal 6: kills it", "magic on an enemy without the weakness")
	check_eq(_say(_made_card(magic, 5), you, doggo)[0], "Deal 5 → 7 (weak to magic)", "×1.5, rounded down")
	check_eq(_say(_made_card(magic, 6), you, doggo)[0], "Deal 6 → 9 (weak to magic): kills it", "a kill by weakness")
	check_eq(_say(_made_card(magic, 1), you, doggo)[0], "Deal 1", "×1.5 on 1 adds nothing")
	check_eq(_say(_made_card(attack, 5), you, doggo)[0], "Deal 5", "an attack has no weakness")
	check_eq(_say(_made_card(heal, 4), you, orc)[0], "Heal 4: you +0 (you're at full HP)", "a heal at full HP")
	check_eq(_say(_made_card(heal, 4), you, chupa)[0], "Heal 4: you +0, it +2 (it steals 50%; you're at full HP)", "at full HP a Chupa-Cu still heals")
	check_eq(_say(_made_card(heal, 4, CardData.Buff.MAX_HP, 3), you, orc), ["Heal 4: you +3 (1 is wasted)", "Buff Lvl 3: max HP +3 for this run"] as Array[String], "a +MaxHP heal fills the new max")
	you.hp = 5
	check_eq(_say(_made_card(heal, 4), you, orc)[0], "Heal 4: you +4", "all of it")
	check_eq(_say(_made_card(heal, 5), you, orc)[0], "Heal 5: you +5", "just to full")
	check_eq(_say(_made_card(heal, 6), you, orc)[0], "Heal 6: you +5 (1 is wasted)", "one over")
	check_eq(_say(_made_card(heal, 8), you, orc)[0], "Heal 8: you +5 (3 are wasted)", "three over")
	check_eq(_say(_made_card(heal, 4), you, chupa)[0], "Heal 4: you +2, it +2 (it steals 50%)", "stolen")
	check_eq(_say(_made_card(heal, 4), you, full_chupa)[0], "Heal 4: you +2, it +0 (it steals 50%)", "a Chupa-Cu at full HP gains nothing")
	check_eq(_say(_made_card(heal, 1), you, chupa)[0], "Heal 1: you +0, it +0 (it steals 50%)", "both halves round down to 0")
	check_eq(_say(_made_card(block, 3), you, orc)[0], "Block +3 (you'd have 3/3)", "just the max")
	check_eq(_say(_made_card(block, 4), you, orc)[0], "Block +3 (you'd have 3/3; 1 is wasted)", "one over")
	you.block = 3
	check_eq(_say(_made_card(block, 4), you, orc)[0], "Block +0 (you're at the max, 3/3)", "no room")
	check_eq(_say(_made_card(block, 4, CardData.Buff.BLOCK, 2), you, orc), ["Block +2 (you'd have 5/5; 2 are wasted)", "Buff Lvl 2: max block +2 for this run"] as Array[String], "its own buff makes room")
	var bleed: CardData = _made_card(attack, 1, CardData.Buff.BLEED, 1)
	check_eq(_say(bleed, you, orc)[1], "Buff Lvl 1: cuts bleeding (you aren't bleeding)", "nothing to cut")
	you.bleeding = true
	you.bleeding_turns = 3
	check_eq(_say(bleed, you, orc)[1], "Buff Lvl 1: 1 bleeding turn less (2 left)", "one turn off")
	you.bleeding_turns = 1
	check_eq(_say(bleed, you, orc)[1], "Buff Lvl 1: stops your bleeding", "the last turn off")
	check_eq(_say(_made_card(attack, 1), you, orc)[1], "", "no buff, no line")


# --- The lift ----------------------------------------------------------------

func test_the_lift_does_not_flicker() -> void:
	var battle: BattleScene = await _open_battle()
	var card: Card = _card(battle, 1)
	var rest: Vector2 = card.global_position
	watch_signals(card.get_node("Area2D"))
	for edge: Vector2 in [Vector2(0, HALF_HIT.y - 1), Vector2(-HALF_HIT.x + 1, HALF_HIT.y - 1), Vector2(HALF_HIT.x - 1, 0), Vector2(0, -HALF_HIT.y + 1)]:
		await _point_at(rest + edge)
		for frame: int in 15:
			await physics_frames(1)
			if not check(card.lifted and card.pointed, "pointed at %s from its middle it stays up, frame %d" % [edge, frame]):
				break
	check_signal_count(card.get_node("Area2D"), &"mouse_entered", 1, "the mouse came once")
	check_no_signal(card.get_node("Area2D"), &"mouse_exited", "and never left")
	check(await wait_until(func() -> bool: return is_equal_approx(card.lift, Card.LIFT)), "it goes all the way up")
	check_near(card.global_position, rest - Vector2(0, Card.LIFT), 0.001, "the card is drawn LIFT above its place")
	for other: int in [0, 2]:
		check_eq(_card(battle, other).hitRect().size, HALF_HIT * 2.0, "card %d keeps its own hit area" % other)
	await _point_at(rest - Vector2(0, HALF_HIT.y + Card.LIFT - 2))
	check(card.lifted, "the top of the lifted card is still the card")
	await _point_at(rest - Vector2(0, HALF_HIT.y + Card.LIFT + 4))
	_check_no_preview(battle, "above the lifted card")
	check(await wait_until(func() -> bool: return is_zero_approx(card.lift)), "it goes down")
	check_near(card.global_position, rest, 0.001, "back in its place")
	await _point_at(rest - Vector2(0, HALF_HIT.y + 6))
	_check_no_preview(battle, "just above a card at rest")


func test_one_card_at_a_time_in_front() -> void:
	var battle: BattleScene = await _open_battle()
	var places: Array[Vector2] = []
	for index: int in 3:
		places.append(_card(battle, index).global_position)
	for index: int in [0, 1, 2, 0]:
		await _point_at(places[index])
		var card: Card = _card(battle, index)
		check_eq(_lifted(battle), [card] as Array[Card], "only card %d is lifted" % index)
		for other: int in 3:
			if other != index:
				# A card's numbers are drawn one above the card itself.
				check_gt(card.z_index, _card(battle, other).z_index + 1, "card %d is in front of card %d" % [index, other])
				check_near(_card(battle, other).place, places[other], 0.001, "card %d is in its place" % other)
	await _point_at(AWAY)
	_check_no_preview(battle, "off the hand")


func test_the_hand_previews_without_a_mouse() -> void:
	var battle: BattleScene = await _open_battle()
	var hand: HandCards = battle.player.cards
	hand.previewCard(_card(battle, 2))
	check_eq(_lifted(battle), [_card(battle, 2)] as Array[Card], "previewCard() lifts it")
	check(_panel(battle).is_visible_in_tree(), "and shows its panel")
	hand.previewCard(_card(battle, 0))
	check_eq(_lifted(battle), [_card(battle, 0)] as Array[Card], "the next one takes over")
	hand.clearPreview()
	_check_no_preview(battle, "clearPreview()")
	hand.previewCard(battle.player.deck.getCard(0))
	_check_no_preview(battle, "a card of the draw pile")


func test_clicking_a_lifted_card_plays_it_once() -> void:
	var battle: BattleScene = await _open_battle()
	var card: Card = _card(battle, 1)
	_set_enemy(battle, EnemyData.Kind.ORC, 0, 40, 40)
	_set_card(card, CardData.Kind.ATTACK, 5)
	var strip: Vector2 = card.global_position - Vector2(0, HALF_HIT.y + Card.LIFT - 4)
	await _point_at(card.global_position)
	check(await wait_until(func() -> bool: return is_equal_approx(card.lift, Card.LIFT)), "it goes all the way up")
	await _point_at(strip)
	await _click(strip)
	check_eq(battle.battle.enemy.hp, 35, "one click on the raised part plays it, once")
	check_eq(battle.battle.discard_pile.size(), 3, "and the hand is discarded")
	_check_no_preview(battle, "clicked")


# --- When it shows -----------------------------------------------------------

func test_gone_through_the_turn_and_back_with_the_new_hand() -> void:
	var battle: BattleScene = await _open_battle()
	battle.battle.player.max_hp = 500
	battle.battle.player.hp = 400
	battle.player.updateHUD()
	_set_enemy(battle, EnemyData.Kind.ORC, 0, 400, 400)
	var card: Card = _card(battle, 1)
	await _point_at(card.global_position)
	check(_panel(battle).is_visible_in_tree(), "the preview shows")
	Engine.time_scale = 4.0
	await _click(card.global_position)
	check_eq(battle.player.cards.get_child_count(), 0, "the click played the card")
	for frame: int in 2000:
		if battle.player.cards.get_child_count() > 0:
			break
		if _panel(battle).is_visible_in_tree() or _own_chunk(battle).visible or _enemy_chunk(battle).visible:
			fail("no preview from the click to the next hand")
			break
		await physics_frames(1)
	check(await wait_until(func() -> bool: return battle.player.cards.phase == HandCards.Phase.READY), "the next hand is dealt")
	await physics_frames(3)
	check_eq(_lifted(battle), [_card(battle, 1)] as Array[Card], "the new card under the mouse, which hasn't moved, is lifted")
	check_eq(_label(battle, "lblEffect").text, CardPreview.new(_card(battle, 1).data, battle.battle.player, battle.battle.enemy).effect_text, "with its own preview")


func test_none_while_looking_through_a_pile() -> void:
	var battle: BattleScene = await _open_battle()
	var card: Card = _card(battle, 0)
	await _point_at(card.global_position)
	battle.player.viewCards(battle.player.deck.getCards())
	_check_no_preview(battle, "a pile opens")
	await _point_at(_card(battle, 1).global_position)
	_check_no_preview(battle, "pointing at the hand under the pile")
	battle.player.viewCards(battle.player.deck.getCards())
	await physics_frames(4)
	check_eq(_lifted(battle), [_card(battle, 1)] as Array[Card], "the pile closed: the card under the mouse")
	check(_panel(battle).is_visible_in_tree(), "has its preview")


func test_none_while_paused() -> void:
	var battle: BattleScene = await _open_battle()
	await _point_at(_card(battle, 1).global_position)
	var esc: InputEventAction = InputEventAction.new()
	esc.action = &"Pause_Exit"
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(2)
	Input.action_release("Pause_Exit")
	check(battle.player.pause_menu.visible, "Esc pauses")
	_check_no_preview(battle, "paused")
	await frames(3)
	_check_no_preview(battle, "still paused")
	battle.player.cards.previewCard(_card(battle, 1))
	_check_no_preview(battle, "asked for while paused")
	battle.player.pause_menu.call("_on_resume_button_pressed")
	await physics_frames(5)
	check_eq(_lifted(battle), [_card(battle, 1)] as Array[Card], "resumed: the card under the mouse is back up")


func test_resuming_with_the_mouse_elsewhere_lifts_nothing() -> void:
	var battle: BattleScene = await _open_battle()
	await _point_at(_card(battle, 1).global_position)
	battle.player.pause_menu.visible = true
	Engine.time_scale = 0.0
	await frames(2)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = AWAY
	motion.global_position = AWAY
	Input.parse_input_event(motion)
	await frames(2)
	battle.player.pause_menu.call("_on_resume_button_pressed")
	for frame: int in 6:
		_check_no_preview(battle, "resumed, frame %d" % frame)
		await physics_frames(1)


func test_none_in_the_forge_or_at_game_over() -> void:
	var battle: BattleScene = await _open_battle()
	var place: Vector2 = _card(battle, 1).global_position
	await _point_at(place)
	battle.endFloor(true)
	check(not _panel(battle).visible and not _own_chunk(battle).visible, "the forge opens: no preview")
	await physics_frames(5)
	check(not _panel(battle).visible, "none in the forge, with the mouse still there")
	battle.continueGameScene()
	battle.player.cards.finishMotion()
	await physics_frames(5)
	check_eq(_lifted(battle).size(), 1, "the next floor's hand is dealt under the mouse: a card is lifted")
	check(_panel(battle).is_visible_in_tree(), "with its preview")
	battle.player.gameOver()
	battle.gameOver()
	await physics_frames(5)
	_check_no_preview(battle, "game over")


# --- Where it shows ----------------------------------------------------------

func test_the_panel_is_in_the_view_and_clear_of_the_cards() -> void:
	var battle: BattleScene = await _open_battle()
	battle.battle.player.hp = 7
	battle.battle.player.block = 1
	battle.player.updateHUD()
	_set_enemy(battle, EnemyData.Kind.CHUPA_CU, 1, 5, 10)
	var hp_bar: Rect2 = (battle.get_node("GameScene/Player/HP") as Control).get_global_rect()
	for index: int in 3:
		for kind: int in CardData.Kind.size():
			for buff: int in [-1, CardData.Buff.MAX_HP]:
				var card: Card = _card(battle, index)
				_set_card(card, kind, 25, buff, 12)
				await _point_at(card.global_position)
				check(await wait_until(func() -> bool: return is_equal_approx(card.lift, Card.LIFT)), "card %d goes all the way up" % index)
				var label: String = "card %d, %s, buff %d" % [index, CARD_NAMES[kind], buff]
				var rect: Rect2 = _panel(battle).get_global_rect()
				check(VIEW.encloses(rect), "%s: the panel %s is in the view" % [label, rect])
				check_near(rect.size, _panel(battle).get_combined_minimum_size(), 1.0, "%s: no bigger than its lines" % label)
				check(not rect.intersects(hp_bar), "%s: clear of the HP bar" % label)
				for other: Card in battle.player.cards.get_children():
					check(not rect.intersects(other.drawnRect()), "%s: clear of the cards" % label)
				check_near(rect.get_center().x, card.global_position.x, 1.0, "%s: over its card" % label)
				await _point_at(AWAY)


func test_a_card_at_the_edge_keeps_its_panel_in_the_view() -> void:
	var battle: BattleScene = await _open_battle()
	for corner: Vector2 in [Vector2.ZERO, VIEW.size]:
		battle.player.cards.previewCard(_card(battle, 0))
		battle.player.placePreview(Rect2(corner, Vector2.ZERO))
		check(VIEW.encloses(_panel(battle).get_global_rect()), "a card at %s: the panel %s is in the view" % [corner, _panel(battle).get_global_rect()])
