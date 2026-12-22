class_name Forge
extends Node2D
## The forge between floors: the three ore stocks and the whole deck, each card
## in a ForgeSlot with its buttons. Every price paid ends in refresh().

const SLOT: PackedScene = preload("res://Scenes/forge_slot.tscn")
## The ores' icons, in pixels: on the buttons and on the counters.
const PRICE_ICON: int = 16
const STOCK_ICON: int = 34

@onready var ui: Control = $ui
@onready var lbl_reward: Label = $ui/lblReward
@onready var slots: GridContainer = $ui/slots
@onready var ore_counter: OreCounter = $ui/stocks/ore
@onready var regenerate_counter: OreCounter = $ui/stocks/regenerateOre
@onready var buff_counter: OreCounter = $ui/stocks/buffOre
@onready var effects: ForgeEffects = $Effects
@onready var btn_continue: Button = $ui/continue
@onready var main: BattleScene = $".."

@onready var _focus: WimiFocus = Controls.addFocus(ui, false)


func _ready() -> void:
	ui.theme = GameTheme.get_theme()
	ore_counter.setOre(GameTheme.Ore.ORE, tr("Ore"), tr("Pays for Upgrade. Every floor you clear gives some."))
	regenerate_counter.setOre(GameTheme.Ore.REGENERATE, tr("Regenerate ore"))
	buff_counter.setOre(GameTheme.Ore.BUFF, tr("Buff ore"))
	Global.oreSpent.connect(refresh)
	Global.regenerateOreSpent.connect(refresh)
	Global.buffLvlOreSpent.connect(refresh)
	get_viewport().gui_focus_changed.connect(focusMoved)
	visible = false


## Lays the deck out, a slot for each card. The keys and the pad start on the first one.
func viewCards(pile: Array[Card]) -> void:
	var slots_before: int = slots.get_child_count()
	while slots.get_child_count() < pile.size():
		var added: ForgeSlot = SLOT.instantiate() as ForgeSlot
		added.effects = effects
		slots.add_child(added)
	var places: Array[ForgeSlot] = getSlots()
	# The grid places its slots at the end of the frame: the cards need them now.
	slots.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for i: int in pile.size():
		places[i].setCard(pile[i])
	refresh()
	if slots.get_child_count() != slots_before:
		linkPlaces()
	if !places.is_empty():
		Controls.focus(places[0].btn_upgrade)


## Up and Down go over a card's buff line and three buttons, then on to the card above or
## below; Left and Right stay on the same line of the next card. The ore counters are over
## the first row, Continue under the last (and at the right end of its row). The focus
## goes by these links, so a greyed button is reached too and says why it is grey.
func linkPlaces() -> void:
	var places: Array[ForgeSlot] = getSlots()
	var counters: Array[Control] = [ore_counter, regenerate_counter, buff_counter]
	var all: Array[Control] = counters.duplicate()
	for slot: ForgeSlot in places:
		all.append_array(slot.stops())
	all.append(btn_continue)
	for i: int in all.size():
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			WimiFocus.link(all[i], side, all[i])
		all[i].focus_next = all[i].get_path_to(all[(i + 1) % all.size()])
		all[i].focus_previous = all[i].get_path_to(all[i - 1])
	for i: int in counters.size():
		WimiFocus.link(counters[i], SIDE_LEFT, counters[maxi(i - 1, 0)])
		WimiFocus.link(counters[i], SIDE_RIGHT, counters[mini(i + 1, counters.size() - 1)])
		WimiFocus.link(counters[i], SIDE_BOTTOM, places[_slotUnder(counters[i], places)].btn_upgrade)
	for i: int in places.size():
		var stops: Array[Control] = places[i].stops()
		var column: int = i % slots.columns
		for line: int in stops.size():
			var stop: Control = stops[line]
			if line > 0:
				_linkBoth(stops[line - 1], SIDE_BOTTOM, stop, SIDE_TOP)
			if column > 0:
				_linkBoth(places[i - 1].stops()[line], SIDE_RIGHT, stop, SIDE_LEFT)
		if i >= slots.columns:
			_linkBoth(places[i - slots.columns].stops()[-1], SIDE_BOTTOM, stops[0], SIDE_TOP)
		else:
			WimiFocus.link(stops[0], SIDE_TOP, counters[_nearest(counters, stops[0])])
		if i + slots.columns >= places.size():
			WimiFocus.link(stops[-1], SIDE_BOTTOM, btn_continue)
	if !places.is_empty():
		for stop: Control in places[-1].stops():
			WimiFocus.link(stop, SIDE_RIGHT, btn_continue)
		leadBack(places[-1].btn_regenerate)
	_focus.controls = all


## From Continue, Up and Left go back to `stop`: the button it was reached from.
func leadBack(stop: Control) -> void:
	WimiFocus.link(btn_continue, SIDE_TOP, stop)
	WimiFocus.link(btn_continue, SIDE_LEFT, stop)


func _linkBoth(first: Control, side: Side, second: Control, back: Side) -> void:
	WimiFocus.link(first, side, second)
	WimiFocus.link(second, back, first)


## Which slot of the first row is under `counter`.
func _slotUnder(counter: Control, places: Array[ForgeSlot]) -> int:
	var row: Array[Control] = []
	row.assign(places.slice(0, slots.columns))
	return _nearest(row, counter)


## Which of `controls` is nearest to `to`, from left to right.
func _nearest(controls: Array[Control], to: Control) -> int:
	var middle: float = to.get_global_rect().get_center().x
	var best: int = 0
	for i: int in controls.size():
		if absf(controls[i].get_global_rect().get_center().x - middle) < absf(controls[best].get_global_rect().get_center().x - middle):
			best = i
	return best


func focusMoved(to: Control) -> void:
	if visible && to != btn_continue && slots.is_ancestor_of(to):
		leadBack(to)


## Straight to Continue. (The pause menu, if it is open, is in front.)
func _unhandled_input(event: InputEvent) -> void:
	if visible && !main.player.pause_menu.visible && event.is_action_pressed(Controls.TO_CONTINUE):
		get_viewport().set_input_as_handled()
		Controls.focus(btn_continue)


func getSlots() -> Array[ForgeSlot]:
	var places: Array[ForgeSlot] = []
	places.assign(slots.get_children())
	return places


func counterOf(ore: GameTheme.Ore) -> OreCounter:
	match ore:
		GameTheme.Ore.REGENERATE:
			return regenerate_counter
		GameTheme.Ore.BUFF:
			return buff_counter
	return ore_counter


## What the floor just cleared gave (BattleModel.end_floor()'s result), and on
## the regenerate and buff ore's counters when the next ones come.
func showReward(ended: Dictionary) -> void:
	lbl_reward.text = FloorReward.new(ended).text
	var reached: int = ended["floor"]
	var next_ores: String = tr("Every %d floors you earn %d more: next on reaching floor %d.") % [
			BattleRules.SPECIAL_ORE_FLOORS, BattleRules.SPECIAL_ORE_REWARD, BattleRules.next_special_ore_floor(reached)]
	regenerate_counter.tooltip_text = tr("Pays for Regenerate. A new game starts with %d.") % OreStock.STARTING_REGENERATE_ORES + " " + next_ores
	buff_counter.tooltip_text = tr("Pays for Buff+. A new game starts with %d.") % OreStock.STARTING_BUFF_ORES + " " + next_ores


## Shows the stocks, and what each card's buttons and buff line say with them.
func refresh() -> void:
	ore_counter.showCount(Global.stock.ores)
	regenerate_counter.showCount(Global.stock.regenerate_ores)
	buff_counter.showCount(Global.stock.buff_ores)
	for slot: ForgeSlot in getSlots():
		slot.refresh()


## Leaving the forge: a button still held stops, and so does every effect.
func close() -> void:
	visible = false
	for slot: ForgeSlot in getSlots():
		slot.stopHolding()
	effects.clear()


func _on_continue_pressed() -> void:
	main.continueGameScene()
