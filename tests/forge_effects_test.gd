extends WimiTestCase
## N14: the forge's effects. In the real battle scene, with the mouse: an upgrade
## strikes (the card bounces, its number ticks, sparks fly), a buff coming on lights
## the card up with its name, by Upgrade and by Buff+; Regenerate turns the old card
## over into the new one; asking for ore that isn't there shakes that ore's counter,
## once per press. Then everything is at rest, also when Continue comes in the
## middle of it, and the next hand's cards carry nothing over.

const VIEW: Vector2i = Vector2i(1152, 648)
## The waits with nothing to look at run this much faster; what they wait is game time.
const FAST: float = 6.0
const UPGRADE: String = "btnUpgrade"
const BUFF_UP: String = "btnBuffLvlUp"
const REGENERATE: String = "btnRegenerate"
const BUFF_NAMES: Array[String] = ["+Block", "+MaxHP", "-Bleed"]
const FACES: Array[String] = ["attack", "heal", "magic", "block"]
const STRIKE: ForgeEffects.Effect = ForgeEffects.Effect.STRIKE
const UNLOCK: ForgeEffects.Effect = ForgeEffects.Effect.UNLOCK
const FLIP: ForgeEffects.Effect = ForgeEffects.Effect.FLIP
const REFUSED: ForgeEffects.Effect = ForgeEffects.Effect.REFUSED

var _battle_scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
var _errors: WimiErrorLog = WimiErrorLog.new()
var _started: Array[ForgeEffects.Effect] = []
var _heard: Array[StringName] = []
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant
var _original_window_size: Vector2i


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	_original_window_size = tree.root.size
	tree.root.size = VIEW
	_started.clear()
	_heard.clear()
	Engine.time_scale = 1.0
	Sfx.clear_cooldowns()
	Sfx.played.connect(_on_heard)
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	Sfx.played.disconnect(_on_heard)
	tree.root.size = _original_window_size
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

func _on_started(effect: ForgeEffects.Effect) -> void:
	_started.append(effect)


func _on_heard(event: StringName, _player: Node) -> void:
	_heard.append(event)


## A seeded battle whose first floor is over, with this stock in the forge.
func _open_forge(ores: int, regenerate_ores: int, buff_ores: int) -> BattleScene:
	Global.rng = RandomNumberGenerator.new()
	Global.rng.seed = 5
	var battle: BattleScene = add_node(_battle_scene.instantiate()) as BattleScene
	await settle()
	battle.endFloor(true)
	Global.stock.ores = ores
	Global.stock.regenerate_ores = regenerate_ores
	Global.stock.buff_ores = buff_ores
	battle.forge.refresh()
	battle.forge.effects.effectPlayed.connect(_on_started)
	await settle()
	_heard.clear()
	return battle


func _button(slot: ForgeSlot, path: String) -> ForgeButton:
	return slot.get_node(path) as ForgeButton


## A mouse button goes down, or up, over the middle of `control`.
func _mouse(control: Control, down: bool, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = which
	event.pressed = down
	event.position = control.get_global_rect().get_center()
	event.global_position = event.position
	tree.root.push_input(event)


func _click(control: Control, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_mouse(control, true, which)
	_mouse(control, false, which)


func _accept(down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = down
	tree.root.push_input(event)


func _wait(seconds: float) -> void:
	await tree.create_timer(seconds).timeout


## Everything runs out, faster than it would.
func _let_it_end() -> void:
	Engine.time_scale = FAST
	await _wait(1.4)
	Engine.time_scale = 1.0


## What started since the last call.
func _took() -> Array[ForgeEffects.Effect]:
	var took: Array[ForgeEffects.Effect] = _started.duplicate()
	_started.clear()
	return took


func _flying(battle: BattleScene) -> int:
	return battle.forge.effects.getBursts().filter(func(burst: CPUParticles2D) -> bool: return burst.emitting and burst.visible).size()


## Upgrades the card, unpaid, until its next level brings its buff up.
func _one_before_buff(slot: ForgeSlot) -> void:
	var card: CardData = slot.card.data
	while BattleRules.next_buff_level(card) > card.level + 1:
		BattleRules.upgrade_card(card)
	slot.card.showData()
	slot.refresh()


## The card shows this data: its type, power and buff.
func _shows(card: Card, data: CardData) -> bool:
	return card.card_sprite.animation == FACES[data.kind] and card.text_edit.text == str(data.power) \
			and card.lbl_buff.visible == data.buff_active


## Nothing of an effect is left on the card, and it shows what it is.
func _check_clean(card: Card, label: String) -> void:
	check_eq([card.strike, card.turned, card.tick, card.gilt, card.oldFace], [0.0, 0.0, 0.0, 0.0, false], "%s: no effect left" % label)
	check(card.card_sprite.material == null, "%s: no gold on it" % label)
	check(not card.back.visible, "%s: face up" % label)
	check_eq([card.text_edit.position, card.text_edit.scale, card.text_edit.self_modulate], [card.restPowerPlace, card.restPowerScale, Color.WHITE], "%s: its power as it was" % label)
	check(_shows(card, card.data), "%s: it shows what it is" % label)


## Every card is exactly in its place in the forge, and nothing plays.
func _check_at_rest(battle: BattleScene, label: String) -> void:
	for slot: ForgeSlot in battle.forge.getSlots():
		var card: Card = slot.card
		var name: String = "%s, card %d" % [label, slot.get_index()]
		_check_clean(card, name)
		check_eq([card.position, card.rotation, card.scale], [slot.card_place.get_global_rect().get_center(), 0.0, Vector2.ONE * ForgeSlot.CARD_SCALE], "%s: in its place, upright, at its size" % name)
	check_eq(battle.forge.effects.names.get_child_count(), 0, "%s: no name up" % label)
	check_eq(_flying(battle), 0, "%s: no sparks" % label)
	for ore: GameTheme.Ore in GameTheme.Ore.values() as Array[GameTheme.Ore]:
		var counter: OreCounter = battle.forge.counterOf(ore)
		check_eq([counter.isShaking(), counter.offset_transform_enabled, counter.lbl_count.self_modulate], [false, false, Color.WHITE], "%s: counter %d is still" % [label, ore])


# --- Tests -------------------------------------------------------------------

func test_an_upgrade_strikes() -> void:
	var battle: BattleScene = await _open_forge(3, 3, 5)
	var slot: ForgeSlot = battle.forge.getSlots()[2]
	var card: Card = slot.card
	card.data.level_threshold = 9
	var power: int = card.data.power
	_click(_button(slot, UPGRADE))
	check_eq(_took(), [STRIKE] as Array[ForgeEffects.Effect], "an upgrade strikes")
	check_eq(card.text_edit.text, str(power + 1), "the number is the new one at once")
	check(card.text_edit.scale.x > card.restPowerScale.x and card.text_edit.self_modulate != Color.WHITE, "and jumps, in another colour")
	check(card.scale.x < ForgeSlot.CARD_SCALE and card.position != card.place and card.rotation != 0.0, "the card is knocked")
	check_eq(_flying(battle), 1, "sparks fly")
	var burst: CPUParticles2D = battle.forge.effects.getBursts()[0]
	check(card.drawnRect().has_point(burst.global_position), "from the card")
	var hammers: Array[AudioStreamPlayer2D] = [card.aud_forging, card.aud_forging_2, card.aud_forging_3, card.aud_forging_4]
	check_eq(hammers.filter(func(hammer: AudioStreamPlayer2D) -> bool: return hammer.playing).size(), 1, "one hammer sounds")
	for other: ForgeSlot in battle.forge.getSlots():
		if other != slot:
			_check_clean(other.card, "card %d, not struck" % other.get_index())
	await _let_it_end()
	_check_at_rest(battle, "after an upgrade")


func test_a_buff_unlocking_lights_the_card_up_with_its_name() -> void:
	var battle: BattleScene = await _open_forge(1, 3, 5)
	var slots: Array[ForgeSlot] = battle.forge.getSlots()
	var by_upgrade: Card = slots[1].card
	var by_buff: Card = slots[6].card
	_one_before_buff(slots[1])
	_click(_button(slots[1], UPGRADE))
	check_eq(_took(), [STRIKE, UNLOCK] as Array[ForgeEffects.Effect], "the upgrade that brings the buff on strikes and unlocks")
	_click(_button(slots[6], BUFF_UP))
	check_eq(_took(), [UNLOCK] as Array[ForgeEffects.Effect], "Buff+ unlocks")
	check(BattleSounds.UNLOCK in _heard, "with its bell")
	for card: Card in [by_upgrade, by_buff] as Array[Card]:
		var said: WimiPopText = battle.forge.effects.nameOver(card)
		check(card.gilt > 0.0 and card.card_sprite.material != null, "both cards are gold at once")
		if check(said != null, "with a name over each"):
			check_eq(said.text, "%s Lvl 1" % BUFF_NAMES[card.data.buff], "that is its buff's")
			check(card.drawnRect().has_point(said.get_global_rect().get_center()), "over its own card")
	_click(_button(slots[6], BUFF_UP))
	check_eq(battle.forge.effects.names.get_child_count(), 2, "a second level says so in the same place")
	check_eq(battle.forge.effects.nameOver(by_buff).text, "%s Lvl 2" % BUFF_NAMES[by_buff.data.buff], "with the new level")
	await _let_it_end()
	_check_at_rest(battle, "after two unlocks")


func test_a_held_buff_glows_and_counts_up_in_one_place() -> void:
	var battle: BattleScene = await _open_forge(0, 0, 8)
	var slot: ForgeSlot = battle.forge.getSlots()[3]
	_mouse(_button(slot, BUFF_UP), true)
	var dimmest: float = 1.0
	# It dims a little over the first repeat's longer wait, which this leaves out.
	check(await wait_until(func() -> bool: return Global.stock.buff_ores < 7), "held, it repeats")
	while Global.stock.buff_ores > 0:
		await tree.process_frame
		# (A stalled frame may let it fade: that is the PC, not a flicker.)
		if tree.root.get_process_delta_time() < 0.05:
			dimmest = minf(dimmest, slot.card.gilt)
		if not check_eq(battle.forge.effects.names.get_child_count(), 1, "one name, however many levels"):
			break
	_mouse(_button(slot, BUFF_UP), false)
	check_ge(dimmest, 0.6, "the gold stays up all along, without flickering")
	check_eq(battle.forge.effects.nameOver(slot.card).text, "%s Lvl 8" % BUFF_NAMES[slot.card.data.buff], "it counted up")
	await _let_it_end()
	_check_at_rest(battle, "after a held Buff+")


func test_regenerate_turns_the_old_card_into_the_new_one() -> void:
	var battle: BattleScene = await _open_forge(5, 6, 5)
	var slot: ForgeSlot = battle.forge.getSlots()[4]
	var card: Card = slot.card
	BattleRules.buff_up_card(card.data)
	card.showData()
	card.data.power = 99
	card.updateHUD()
	var old: CardData = CardData.new()
	old.kind = card.data.kind
	old.power = 99
	old.buff_active = true
	_click(_button(slot, REGENERATE))
	check_eq(_took(), [FLIP] as Array[ForgeEffects.Effect], "the card turns over")
	check_eq(_heard, [BattleSounds.FLIP] as Array[StringName], "with its sound")
	check(card.data.power < 99 and not card.data.buff_active, "the model has the new card at once")
	var seen_back: bool = false
	while card.turned < 0.5 and card.turned >= 0.0 and card.oldFace:
		check(_shows(card, old), "the old face until it's out of sight")
		check_eq(card.back.visible, card.turned > 0.25, "then its back")
		seen_back = seen_back or card.back.visible
		await tree.process_frame
	check(seen_back or card.back.visible, "its back was seen")
	check(_shows(card, card.data), "the new face is behind it")
	check(await wait_until(func() -> bool: return card.turned == 0.0), "it comes round")
	await _let_it_end()
	_check_at_rest(battle, "after a regenerate")

	# Pressed again at any moment, with an upgrade on top: it ends on the last card.
	for part: float in [0.1, 0.4, 0.6, 0.9]:
		_click(_button(slot, REGENERATE))
		card._turning.custom_step(Card.TURN_SECONDS * part)
		var width: float = card.scale.x
		_click(_button(slot, REGENERATE))
		check_near(card.scale.x, width, 0.001, "pressed again %d%% round, it doesn't jump" % roundi(part * 100.0))
		_click(_button(slot, UPGRADE))
		Global.stock.regenerate_ores = 6
		Global.stock.ores = 5
		battle.forge.refresh()
		check(await wait_until(func() -> bool: return card.turned == 0.0 and card.strike == 0.0 and card.tick == 0.0), "and comes round")
		check(_shows(card, card.data), "on the last card")
	await _let_it_end()
	_check_at_rest(battle, "after regenerating on the way round")


func test_a_press_that_cant_be_paid_shakes_that_ore() -> void:
	var battle: BattleScene = await _open_forge(0, 0, 0)
	var slot: ForgeSlot = battle.forge.getSlots()[7]
	var kept: Dictionary = slot.card.data.to_dict()
	var ores: Dictionary[String, GameTheme.Ore] = {UPGRADE: GameTheme.Ore.ORE, BUFF_UP: GameTheme.Ore.BUFF, REGENERATE: GameTheme.Ore.REGENERATE}
	for path: String in ores:
		_heard.clear()
		var counter: OreCounter = battle.forge.counterOf(ores[path])
		var at: Vector2 = counter.position
		_mouse(_button(slot, path), true)
		check_eq(_took(), [REFUSED] as Array[ForgeEffects.Effect], "%s: refused" % path)
		check_eq(_heard, [BattleSounds.REFUSE] as Array[StringName], "%s: with one dull sound" % path)
		for ore: GameTheme.Ore in GameTheme.Ore.values() as Array[GameTheme.Ore]:
			check_eq(battle.forge.counterOf(ore).isShaking(), ore == ores[path], "%s: only its own ore's counter shakes (%d)" % [path, ore])
		var reach: float = 0.0
		while counter.isShaking():
			reach = maxf(reach, absf(counter.offset_transform_position.x))
			check_eq(counter.position, at, "%s: its place in the row stays" % path)
			await tree.process_frame
		check_gt(reach, 2.0, "%s: it moved" % path)
		await _wait(0.2)
		_mouse(_button(slot, path), false)
		check_eq(_took(), [] as Array[ForgeEffects.Effect], "%s: once, however long it's held" % path)
		_click(_button(slot, path), MOUSE_BUTTON_RIGHT)
		check_eq(_took(), [] as Array[ForgeEffects.Effect], "%s: the right button asks for nothing" % path)
		_button(slot, path).grab_focus()
		_accept(true)
		_accept(false)
		check_eq(_took(), [REFUSED] as Array[ForgeEffects.Effect], "%s: the accept key is refused the same" % path)
		check_eq(tree.root.gui_get_focus_owner(), _button(slot, path), "%s: and the focus stays" % path)
		await _wait(0.45)
	check_eq(slot.card.data.to_dict(), kept, "nothing was done to the card")
	_check_at_rest(battle, "after being refused")


func test_a_hold_that_runs_out_is_refused_once() -> void:
	var battle: BattleScene = await _open_forge(12, 0, 0)
	var slot: ForgeSlot = battle.forge.getSlots()[0]
	slot.card.data.level_threshold = 50
	var nodes: int = battle.forge.effects.find_children("*", "", true, false).size()
	_mouse(_button(slot, UPGRADE), true)
	check(await wait_until(func() -> bool: return slot.hold_timer.is_stopped()), "it stops by itself")
	await _wait(0.3)
	_mouse(_button(slot, UPGRADE), false)
	var strikes: Array[ForgeEffects.Effect] = []
	strikes.resize(12)
	strikes.fill(STRIKE)
	strikes.append(REFUSED)
	check_eq(_took(), strikes, "a strike for each ore, then one shake")
	check_eq(battle.forge.effects.find_children("*", "", true, false).size(), nodes, "no node was added for them")
	await _let_it_end()
	_check_at_rest(battle, "held to nothing")

	Global.stock.ores = 1
	battle.forge.refresh()
	_click(_button(slot, UPGRADE))
	await _wait(0.5)
	check_eq(_took(), [STRIKE] as Array[ForgeEffects.Effect], "a click that takes the last ore isn't a hold that ran out")


func test_continue_in_the_middle_leaves_nothing_behind() -> void:
	var battle: BattleScene = await _open_forge(90, 90, 90)
	for seconds: float in [0.0, 0.06, 0.12, 0.2, 0.31, 0.42]:
		var label: String = "Continue after %.2f s" % seconds
		var slots: Array[ForgeSlot] = battle.forge.getSlots()
		for slot: ForgeSlot in slots:
			match slot.get_index() % 3:
				0:
					_click(_button(slot, UPGRADE))
				1:
					_click(_button(slot, BUFF_UP))
				2:
					_click(_button(slot, REGENERATE))
		_click(_button(slots[2], UPGRADE))
		Global.stock.ores = 0
		battle.forge.refresh()
		_click(_button(slots[0], UPGRADE))
		if seconds > 0.0:
			await _wait(seconds)
		battle.continueGameScene()
		# Names are freed at the end of the frame.
		check(battle.forge.effects.names.get_children().all(func(shown: Node) -> bool: return shown.is_queued_for_deletion()), "%s: the names go" % label)
		check_eq(_flying(battle), 0, "%s: so do the sparks" % label)
		check(not battle.forge.ore_counter.isShaking(), "%s: the counter is still" % label)
		var hand: HandCards = battle.player.cards
		for card: Card in battle.player.getDeckCards():
			_check_clean(card, label)
			check_eq([card.rotation, card.scale, card.visible], [0.0, Vector2.ONE, false], "%s: put away in the pile" % label)
		Engine.time_scale = FAST
		check(await wait_until(func() -> bool: return hand.phase == HandCards.Phase.READY), "%s: the next hand is dealt" % label)
		Engine.time_scale = 1.0
		for card: Card in hand.get_children():
			_check_clean(card, "%s, in the hand" % label)
			check_eq([card.position, card.scale, card.modulate], [card.handPlace, Vector2.ONE, Color.WHITE], "%s: a card as any other in the hand" % label)
			check_near(card.rotation, card.handTilt, 0.00001, "%s: leaning as the hand does" % label)
		battle.endFloor(true)
		Global.stock.ores = 90
		battle.forge.refresh()
		await settle()
		_check_at_rest(battle, "%s, the next forge" % label)


func test_a_pause_holds_them_and_nothing_takes_the_mouse() -> void:
	var battle: BattleScene = await _open_forge(9, 9, 9)
	var slot: ForgeSlot = battle.forge.getSlots()[5]
	_click(_button(slot, REGENERATE))
	_click(_button(slot, BUFF_UP))
	await _wait(0.1)
	for node: Node in battle.forge.effects.find_children("*", "Control", true, false):
		var control: Control = node as Control
		check_eq([control.mouse_filter, control.focus_mode], [Control.MOUSE_FILTER_IGNORE, Control.FOCUS_NONE], "%s takes no mouse and no focus" % control.name)
	Engine.time_scale = 0.0
	await frames(2)
	var turned: float = slot.card.turned
	await frames(5)
	check(turned > 0.0 and slot.card.turned == turned, "paused, the card holds still half way round")
	Engine.time_scale = 1.0
	await _let_it_end()
	_check_at_rest(battle, "after a pause")
