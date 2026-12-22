extends WimiTestCase
## N8: the forge shows its three stocks, each button's price and what each card
## will become. In the real battle scene, with the mouse: each ore is spent to
## nothing and the counters, every card's greyed buttons and the buff lines are
## read from the nodes, with the numbers worked out from BattleRules. Then:
## holding repeats, after a longer first wait, and stops with the ore, pressing
## twice doesn't double the speed, and everything fits the view without overlapping.

const VIEW: Rect2 = Rect2(0, 0, 1152, 648)
const UPGRADE: String = "btnUpgrade"
const BUFF_UP: String = "btnBuffLvlUp"
const REGENERATE: String = "btnRegenerate"
const BUFF_NAMES: Array[String] = ["+Block", "+MaxHP", "-Bleed"]
## The smallest text the forge may show, in pixels of the view.
const MIN_TEXT: float = 12.0

var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant
var _original_window_size: Vector2i
var _battle_scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	_original_window_size = tree.root.size
	tree.root.size = Vector2i(VIEW.size)
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	tree.root.size = _original_window_size
	Global.rng = _original_rng
	Global.ores = _original_stock["ores"]
	Global.regenerateOres = _original_stock["regenerate_ores"]
	Global.buffLvlOres = _original_stock["buff_ores"]
	Global.deck = _original_deck if is_instance_valid(_original_deck) else null
	Engine.time_scale = 1.0
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "no script or engine errors: %s" % "\n".join(errors))


# --- Helpers -----------------------------------------------------------------

## A seeded battle whose first floor is over, with this stock in the forge.
func _open_forge(ores: int, regenerate_ores: int, buff_ores: int) -> BattleScene:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	Global.rng = rng
	var battle: BattleScene = add_node(_battle_scene.instantiate()) as BattleScene
	await settle()
	battle.endFloor(true)
	Global.stock.ores = ores
	Global.stock.regenerate_ores = regenerate_ores
	Global.stock.buff_ores = buff_ores
	battle.forge.refresh()
	await settle()
	return battle


func _button(slot: ForgeSlot, path: String) -> ForgeButton:
	return slot.get_node(path) as ForgeButton


func _buff_line(slot: ForgeSlot) -> String:
	return (slot.get_node("lblBuff") as Label).text


## The left mouse button goes down, or up, over the middle of `control`.
func _mouse(control: Control, down: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0 as MouseButtonMask
	event.pressed = down
	event.position = control.get_global_rect().get_center()
	event.global_position = event.position
	tree.root.push_input(event)


func _click(control: Control) -> void:
	_mouse(control, true)
	_mouse(control, false)


## `control` is pressed, or let go of, with the mouse or the accept key.
func _hold(control: Control, down: bool, by_key: bool) -> void:
	if !by_key:
		_mouse(control, down)
		return
	control.grab_focus()
	var event: InputEventAction = InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = down
	tree.root.push_input(event)


## What the buff line must say for this card, from the rules.
func _expected_line(card: CardData) -> String:
	var next_level: int = BattleRules.next_buff_level(card)
	if card.buff_active:
		return "%s Lvl %d\nnext at Lvl %d" % [BUFF_NAMES[card.buff], card.buff_level, next_level]
	return "Buff at Lvl %d:\n%s" % [next_level, BUFF_NAMES[card.buff]]


## The counters show the stock; every card's buttons are grey exactly when it
## can't pay; every buff line is its card's.
func _check_shown(battle: BattleScene, label: String) -> void:
	var stock: OreStock = Global.stock
	var counts: Array[String] = []
	for counter: String in ["ore", "regenerateOre", "buffOre"]:
		counts.append((battle.get_node("Forge/ui/stocks/%s/row/texts/lblCount" % counter) as Label).text)
	check_eq(counts, ["x%d" % stock.ores, "x%d" % stock.regenerate_ores, "x%d" % stock.buff_ores], "%s: the counters" % label)
	for slot: ForgeSlot in battle.forge.getSlots():
		var grey: Array[bool] = [_button(slot, UPGRADE).disabled, _button(slot, BUFF_UP).disabled, _button(slot, REGENERATE).disabled]
		check_eq(grey, [stock.ores < 1, stock.buff_ores < 1, stock.regenerate_ores < 1], "%s: card %d's greyed buttons" % [label, slot.get_index()])
		check_eq(_buff_line(slot), _expected_line(slot.card.data), "%s: card %d's buff line" % [label, slot.get_index()])


# --- Tests -------------------------------------------------------------------

func test_the_forge_says_what_it_is_and_what_things_cost() -> void:
	var battle: BattleScene = await _open_forge(3, 3, 5)
	check_eq((battle.get_node("Forge/ui/lblTitle") as Label).text, "The forge", "a title")
	check((battle.get_node("Forge/ui/lblPurpose") as Label).text.contains("Spend ore"), "a line on what it's for")
	check((battle.get_node("Forge/ui/lblHold") as Label).text.contains("Hold"), "a hint that holding repeats")
	_check_shown(battle, "opened")
	var slots: Array[ForgeSlot] = battle.forge.getSlots()
	check_eq(slots.size(), BattleRules.DECK_SIZE, "a slot for each card")
	for i: int in slots.size():
		check_eq(slots[i].card, battle.player.getDeckCards()[i], "slot %d holds the deck's card %d" % [i, i])
		check_near(slots[i].card.global_position, slots[i].card_place.get_global_rect().get_center(), 0.5, "card %d is drawn in its slot" % i)
	var slot: ForgeSlot = slots[0]
	check_eq(_button(slot, UPGRADE).text, "Upgrade · %d" % BattleRules.UPGRADE_PRICE, "Upgrade's price")
	check_eq(_button(slot, BUFF_UP).text, "Buff+ · %d" % BattleRules.BUFF_UP_PRICE, "Buff+'s price")
	check_eq(_button(slot, REGENERATE).text, "Regenerate · %d" % BattleRules.REGENERATE_PRICE, "Regenerate's price")
	check(_button(slot, REGENERATE).tooltip_text.contains("loses its buff"), "Regenerate warns that the buff goes")
	var after: Dictionary = BattleRules.preview_upgrade(slot.card.data)
	check(_button(slot, UPGRADE).tooltip_text.contains("Power %d → %d" % [slot.card.data.power, after["power_after"]]), "Upgrade says the power it gives")


func test_the_forge_says_what_the_floor_gave() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	Global.rng = rng
	Global.stock.reset()
	var battle: BattleScene = add_node(_battle_scene.instantiate()) as BattleScene
	await settle()
	var reward: Label = battle.get_node("Forge/ui/lblReward") as Label
	for new_floor: int in range(1, 5):
		var ore_before: int = Global.stock.ores
		battle.endFloor(true)
		await settle()
		var ore: int = Global.stock.ores - ore_before
		var gains: String = "+%d ore" % ore if ore > 0 else "no ore this time"
		if new_floor == 3:
			gains += ", +1 regenerate ore, +1 buff ore"
		check(reward.is_visible_in_tree(), "floor %d: the line shows" % new_floor)
		check_eq(reward.text, "Floor %d cleared: %s" % [new_floor - 1, gains], "reaching floor %d: what it gave" % new_floor)
		var earned: int = 1 if new_floor >= 3 else 0
		check_eq([Global.stock.regenerate_ores, Global.stock.buff_ores], [3 + earned, 5 + earned], "floor %d: the stock" % new_floor)
		_check_shown(battle, "floor %d" % new_floor)
		for counter: String in ["regenerateOre", "buffOre"]:
			var tip: String = (battle.get_node("Forge/ui/stocks/%s" % counter) as Control).tooltip_text
			check(tip.contains("next on reaching floor %d." % (3 if new_floor < 3 else 6)), "floor %d: %s says when the next comes: %s" % [new_floor, counter, tip])
		battle.continueGameScene()
		await settle()
	var nothing: Dictionary = {"floor": 1, "ore": 0, "regenerate_ore": 0, "buff_ore": 0}
	check_eq(FloorReward.new(nothing).text, "Floor 0 cleared: no ore this time", "a floor that gave nothing says so")


func test_each_ore_has_its_own_colour_on_the_counter_and_its_button() -> void:
	var battle: BattleScene = await _open_forge(1, 1, 1)
	var slot: ForgeSlot = battle.forge.getSlots()[0]
	var hues: Array[float] = []
	var pairs: Dictionary[String, String] = {"ore": UPGRADE, "regenerateOre": REGENERATE, "buffOre": BUFF_UP}
	for counter: String in pairs:
		var on_counter: float = _hue((battle.get_node("Forge/ui/stocks/%s/row/icon" % counter) as TextureRect).texture)
		var on_button: float = _hue(_button(slot, pairs[counter]).icon)
		check_near(on_button, on_counter, 0.06, "%s: the button's ore is the counter's colour" % counter)
		hues.append(on_counter)
	for i: int in 3:
		check_gt(absf(hues[i] - hues[(i + 1) % 3]), 0.1, "ores %d and %d are told apart by colour" % [i, (i + 1) % 3])


## The hue of a picture's coloured pixels, averaged.
func _hue(texture: Texture2D) -> float:
	var image: Image = texture.get_image()
	var total: float = 0.0
	var count: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a > 0.9 and pixel.s > 0.25 and pixel.v > 0.2:
				total += pixel.h
				count += 1
	check_gt(count, 10, "the ore's picture has coloured pixels")
	return total / maxi(count, 1)


func test_ore_spent_to_nothing() -> void:
	var battle: BattleScene = await _open_forge(0, 3, 5)
	_check_shown(battle, "no ore")
	var slot: ForgeSlot = battle.forge.getSlots()[2]
	var card: CardData = slot.card.data
	var to_buff: int = BattleRules.next_buff_level(card) - card.level
	Global.stock.ores = to_buff + 1
	battle.forge.refresh()
	for i: int in to_buff - 1:
		_click(_button(slot, UPGRADE))
	check(not card.buff_active and _buff_line(slot).begins_with("Buff at Lvl"), "one upgrade before its buff, the line still says when")
	check(_button(slot, UPGRADE).tooltip_text.contains("Its buff becomes"), "and Upgrade says the buff is next")
	_check_shown(battle, "before the buff")
	_click(_button(slot, UPGRADE))
	check(card.buff_active and _buff_line(slot).begins_with(BUFF_NAMES[card.buff] + " Lvl 1\nnext at"), "the buff turns on and the line says so")
	check_eq((slot.card.get_node("lblLvl") as Label).text, "Lvl %d" % card.level, "the card spells its level out")
	check((slot.card.get_node("lblBuff") as Label).is_visible_in_tree(), "the card shows its buff")
	_check_shown(battle, "one ore left")
	_click(_button(slot, UPGRADE))
	check_eq(Global.stock.ores, 0, "the last ore is spent")
	_check_shown(battle, "ore gone")
	var kept: Dictionary = card.to_dict()
	_click(_button(slot, UPGRADE))
	check_eq([card.to_dict(), Global.stock.ores], [kept, 0], "a greyed Upgrade does nothing")


func test_buff_ore_and_regenerate_ore_spent_to_nothing() -> void:
	var battle: BattleScene = await _open_forge(2, 2, 2)
	var slot: ForgeSlot = battle.forge.getSlots()[4]
	var card: CardData = slot.card.data
	_click(_button(slot, BUFF_UP))
	check_eq([card.buff_active, card.buff_level], [true, 1], "Buff+ turns the buff on")
	_check_shown(battle, "one buff ore left")
	_click(_button(slot, BUFF_UP))
	check_eq(card.buff_level, 2, "and raises it")
	_check_shown(battle, "buff ore gone")
	_click(_button(slot, REGENERATE))
	check(not card.buff_active and card.level == 1, "Regenerate drops the buff and the level")
	check_eq(Global.stock.regenerate_ores, 1, "once a press")
	check(await wait_until(func() -> bool: return not (slot.card.get_node("lblBuff") as Label).visible), "the card's own buff label goes too, as it turns over")
	_check_shown(battle, "one regenerate ore left")
	_click(_button(slot, REGENERATE))
	_check_shown(battle, "regenerate ore gone")
	check_eq(Global.stock.ores, 2, "neither spends plain ore")


func test_holding_repeats_and_stops_with_the_ore() -> void:
	var battle: BattleScene = await _open_forge(5, 3, 3)
	var slot: ForgeSlot = battle.forge.getSlots()[1]
	var level: int = slot.card.data.level
	_mouse(_button(slot, UPGRADE), true)
	check_eq(Global.stock.ores, 4, "a press upgrades at once")
	check(await wait_until(func() -> bool: return Global.stock.ores == 0), "holding spends the rest")
	check_eq(slot.card.data.level, level + 5, "a level for each ore")
	_check_shown(battle, "held to nothing")
	check(await wait_until(func() -> bool: return slot.hold_timer.is_stopped()), "then it stops by itself")
	_mouse(_button(slot, UPGRADE), false)

	_mouse(_button(slot, BUFF_UP), true)
	check(await wait_until(func() -> bool: return Global.stock.buff_ores == 0), "holding Buff+ repeats too")
	_mouse(_button(slot, BUFF_UP), false)

	_mouse(_button(slot, REGENERATE), true)
	await tree.create_timer(0.5).timeout
	check_eq(Global.stock.regenerate_ores, 2, "Regenerate acts once however long it's held")
	_mouse(_button(slot, REGENERATE), false)

	Global.stock.ores = 50
	battle.forge.refresh()
	_mouse(_button(slot, UPGRADE), true)
	battle.continueGameScene()
	var left: int = Global.stock.ores
	await tree.create_timer(0.5).timeout
	check_eq(Global.stock.ores, left, "leaving the forge lets go of the button")
	_mouse(_button(slot, UPGRADE), false)


## A slow click spends one ore: the first repeat waits longer than the rest.
func test_the_first_repeat_waits() -> void:
	var battle: BattleScene = await _open_forge(9, 3, 9)
	var slot: ForgeSlot = battle.forge.getSlots()[2]
	for path: String in [UPGRADE, BUFF_UP] as Array[String]:
		for by_key: bool in [false, true]:
			var label: String = "%s by %s" % [path, "key" if by_key else "mouse"]
			var stock: Callable = func() -> int: return Global.stock.ores if path == UPGRADE else Global.stock.buff_ores
			var before: int = stock.call()
			_hold(_button(slot, path), true, by_key)
			check_eq(stock.call(), before - 1, "%s: one at once" % label)
			check_near(slot.hold_timer.time_left, 0.3, 0.001, "%s: the next in 0.3 s" % label)
			check(await wait_until(func() -> bool: return stock.call() == before - 2), "%s: it repeats" % label)
			check_le(slot.hold_timer.time_left, 0.09, "%s: then every 0.09 s" % label)
			_hold(_button(slot, path), false, by_key)
			check(slot.hold_timer.is_stopped(), "%s: let go, it stops" % label)


func test_pressing_twice_quickly_keeps_the_speed() -> void:
	var battle: BattleScene = await _open_forge(200, 3, 5)
	var slot: ForgeSlot = battle.forge.getSlots()[0]
	var started: int = Time.get_ticks_msec()
	_click(_button(slot, UPGRADE))
	_click(_button(slot, UPGRADE))
	_mouse(_button(slot, UPGRADE), true)
	check_eq(Global.stock.ores, 197, "each press counts")
	check(await wait_until(func() -> bool: return Global.stock.ores <= 187), "the held one repeats")
	_mouse(_button(slot, UPGRADE), false)
	var repeats: int = 197 - Global.stock.ores
	var seconds: float = (Time.get_ticks_msec() - started) / 1000.0
	check_le(repeats, seconds / ForgeSlot.REPEAT_SECONDS + 1.0, "%d repeats in %.2f s: one loop's worth" % [repeats, seconds])
	var left: int = Global.stock.ores
	await tree.create_timer(0.3).timeout
	check_eq(Global.stock.ores, left, "released, it stops")


func test_everything_fits_without_overlapping() -> void:
	var battle: BattleScene = await _open_forge(888, 88, 88)
	battle.forge.showReward({"floor": 199, "ore": 388, "regenerate_ore": 1, "buff_ore": 1})
	# The widest numbers a long run reaches, on every card.
	for slot: ForgeSlot in battle.forge.getSlots():
		var card: CardData = slot.card.data
		card.buff = CardData.Buff.MAX_HP
		card.level = 199
		card.power = 208
		if slot.get_index() % 2 == 0:
			card.buff_active = true
			card.buff_level = 28
		slot.card.showData()
	battle.forge.refresh()
	await settle()
	var rects: Dictionary[String, Rect2] = {}
	var forge: Forge = battle.forge
	for node: Node in forge.ui.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if control is Label or control is Button or control is TextureRect:
			rects[String(forge.get_path_to(control))] = control.get_global_rect()
			var needed: Vector2 = control.get_minimum_size()
			check(needed.x <= control.size.x + 0.5 and needed.y <= control.size.y + 0.5, "%s: its text fits (%s in %s)" % [forge.get_path_to(control), needed, control.size])
		var button: ForgeButton = control as ForgeButton
		if button != null:
			check_ge(button.fitted_size(), int(MIN_TEXT), "%s: readable" % forge.get_path_to(button))
			var font: Font = button.get_theme_font(&"font")
			var width: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.fitted_size()).x
			check_le(width, button.room(), "%s: its whole caption shows" % forge.get_path_to(button))
	for slot: ForgeSlot in forge.getSlots():
		rects["card %d" % slot.get_index()] = slot.card.drawnRect()
		for label_name: String in ["TextEdit", "lblBuff", "lblBuffLevel", "lblLvl"]:
			var label: Label = slot.card.get_node(label_name) as Label
			var pixels: float = label.get_theme_font_size(&"font_size") * label.get_global_transform().get_scale().x
			check_ge(pixels, MIN_TEXT, "card %d's %s is readable" % [slot.get_index(), label_name])
	var names: Array[String] = rects.keys()
	check_ge(names.size(), 15 * 5 + 11, "every card, button and label was measured")
	for i: int in names.size():
		check(VIEW.encloses(rects[names[i]]), "%s is inside the view: %s" % [names[i], rects[names[i]]])
		for j: int in range(i + 1, names.size()):
			check(not rects[names[i]].intersects(rects[names[j]]), "%s and %s don't overlap" % [names[i], names[j]])


func test_the_deck_viewer_has_no_buttons_and_full_size_cards() -> void:
	var battle: BattleScene = await _open_forge(1, 1, 1)
	check(battle.player.getDeckCards()[0].scale.x < 1.0, "in the forge a card is a little smaller")
	battle.continueGameScene()
	await settle()
	check(not battle.forge.getSlots()[0].is_visible_in_tree(), "Continue closes the forge")
	battle.player.viewCards(battle.player.getDeckCards())
	await settle()
	for card: Card in battle.player.getDeckCards():
		check(card.visible and card.scale == Vector2.ONE, "the deck viewer shows the card at its full size")
		check_eq((card.get_node("lblLvl") as Label).text, str(card.data.level), "with the plain level number")
	battle.player.viewCards(battle.player.getDeckCards())
	battle.endFloor(true)
	await settle()
	check_eq(battle.forge.getSlots().size(), BattleRules.DECK_SIZE, "the next forge has a slot for each card again")
	_check_shown(battle, "the next forge")
