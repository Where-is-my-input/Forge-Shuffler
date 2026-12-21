class_name ForgePreview
extends RefCounted
## What the forge says about one card: its buff and when the next buff level
## comes, what each button would do to it and costs, and whether the stock pays
## for it. Worked out from BattleRules, changing nothing. Scenes/forge_slot.gd
## only shows the strings; tests/forge_test.gd checks them against the rules.

## "Buff at Lvl 6:\n+Block" while the buff is off, "+Block Lvl 1\nnext at Lvl 12"
## once it's on.
var buff_text: String = ""
## What the buff does each time the card is played, in a sentence or two.
var buff_tip: String = ""

## The buttons' captions with their price: "Upgrade · 1".
var upgrade_text: String = ""
var buff_up_text: String = ""
var regenerate_text: String = ""

## What pointing at each button says.
var upgrade_tip: String = ""
var buff_up_tip: String = ""
var regenerate_tip: String = ""

## Whether the stock pays for each.
var can_upgrade: bool = false
var can_buff_up: bool = false
var can_regenerate: bool = false


func _init(card: CardData, stock: OreStock) -> void:
	can_upgrade = BattleRules.can_upgrade(stock)
	can_buff_up = BattleRules.can_buff_up(stock)
	can_regenerate = BattleRules.can_regenerate(stock)
	_word_buff(card)
	_word_upgrade(card)
	_word_buff_up(card)
	_word_regenerate()


func _word_buff(card: CardData) -> void:
	var buff_name: String = tr(CardData.BUFF_NAMES[card.buff])
	var next_level: int = BattleRules.next_buff_level(card)
	if card.buff_active:
		buff_text = tr("%s Lvl %d\nnext at Lvl %d") % [buff_name, card.buff_level, next_level]
		buff_tip = tr("Each time you play this card: %s. The buff gains a level when the card reaches Lvl %d.") % [_effect(card.buff, card.buff_level), next_level]
	else:
		buff_text = tr("Buff at Lvl %d:\n%s") % [next_level, buff_name]
		buff_tip = tr("Its buff is off until the card reaches Lvl %d, or you use Buff+. Then, each time you play it: %s.") % [next_level, _effect(card.buff, 1)]


func _word_upgrade(card: CardData) -> void:
	var after: Dictionary = BattleRules.preview_upgrade(card)
	var price: int = after["price"]
	var power: int = after["power_after"]
	var level: int = after["level_after"]
	upgrade_text = tr("Upgrade · %d") % price
	upgrade_tip = tr("Power %d → %d, Lvl %d → %d.") % [card.power, power, card.level, level]
	if after["buff_level_up"]:
		var buff_level: int = after["buff_level_after"]
		upgrade_tip += " " + tr("Its buff becomes %s Lvl %d.") % [tr(CardData.BUFF_NAMES[card.buff]), buff_level]
	upgrade_tip += "\n" + tr("Costs %d ore. Hold to repeat.") % price
	if not can_upgrade:
		upgrade_tip += "\n" + tr("You don't have enough ore.")


func _word_buff_up(card: CardData) -> void:
	var after: Dictionary = BattleRules.preview_buff_up(card)
	var price: int = after["price"]
	var level: int = after["buff_level_after"]
	var buff_name: String = tr(CardData.BUFF_NAMES[card.buff])
	buff_up_text = tr("Buff+ · %d") % price
	if after["switches_on"]:
		buff_up_tip = tr("Turns its buff on now: %s Lvl %d.") % [buff_name, level]
	else:
		buff_up_tip = tr("Raises its buff: %s Lvl %d → %d.") % [buff_name, card.buff_level, level]
	buff_up_tip += " " + tr("Each time you play it: %s.") % _effect(card.buff, level)
	buff_up_tip += "\n" + tr("Costs %d buff ore. Hold to repeat.") % price
	if not can_buff_up:
		buff_up_tip += "\n" + tr("You don't have enough buff ore.")


func _word_regenerate() -> void:
	var price: int = BattleRules.REGENERATE_PRICE
	regenerate_text = tr("Regenerate · %d") % price
	regenerate_tip = tr("Rerolls this card into a new random one: type, power and buff. It goes back to Lvl 1 and loses its buff.")
	regenerate_tip += "\n" + tr("Costs %d regenerate ore.") % price
	if not can_regenerate:
		regenerate_tip += "\n" + tr("You don't have enough regenerate ore.")


## What a buff at `level` does when its card is played.
func _effect(buff: CardData.Buff, level: int) -> String:
	match buff:
		CardData.Buff.BLOCK:
			return tr("max block +%d for the rest of the run") % level
		CardData.Buff.MAX_HP:
			return tr("max HP +%d for the rest of the run") % level
	return tr_n("%d bleeding turn less", "%d bleeding turns less", level) % level
