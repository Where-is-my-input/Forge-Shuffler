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
@onready var main: BattleScene = $".."


func _ready() -> void:
	ui.theme = GameTheme.get_theme()
	ore_counter.setOre(GameTheme.Ore.ORE, tr("Ore"), tr("Pays for Upgrade. Every floor you clear gives some."))
	regenerate_counter.setOre(GameTheme.Ore.REGENERATE, tr("Regenerate ore"))
	buff_counter.setOre(GameTheme.Ore.BUFF, tr("Buff ore"))
	Global.oreSpent.connect(refresh)
	Global.regenerateOreSpent.connect(refresh)
	Global.buffLvlOreSpent.connect(refresh)
	visible = false


## Lays the deck out, a slot for each card.
func viewCards(pile: Array[Card]) -> void:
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
