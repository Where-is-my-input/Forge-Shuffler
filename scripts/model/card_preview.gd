class_name CardPreview
extends RefCounted
## What pointing at a card in the hand says: what playing it does right now,
## to this player and against this enemy, in one short line, and what its buff
## does in another. Worked out from BattleRules.preview_card(), and kept with
## the numbers it used (`info`). Player.gd only shows the strings;
## tests/card_preview_test.gd checks them against what playing the card does.
##
## The numbers are what really happens: a heal or block that goes over the max
## says how much of it is wasted, and "it +N" is what a Chupa-Cu gains, not
## what it takes, when it is near its own max HP.

## "Deal 6", "Deal 6 → 12 (weak to magic)", "Deal 6: kills it",
## "Heal 4: you +2, it +2 (it steals 50%)",
## "Block +3 (you'd have 3/3; 1 is wasted)"...
var effect_text: String = ""
## "Buff Lvl 2: max block +2 for this run"... Empty when the buff is off.
var buff_text: String = ""
## BattleRules.preview_card() for this card.
var info: Dictionary = {}


func _init(card: CardData, player: PlayerState, enemy: EnemyData) -> void:
	info = BattleRules.preview_card(card, player, enemy)
	match card.kind:
		CardData.Kind.ATTACK, CardData.Kind.MAGIC:
			effect_text = _damage_text()
		CardData.Kind.HEAL:
			var trait_info: Dictionary = BattleRules.enemy_trait(enemy)
			var stolen_percent: int = trait_info["heal_stolen_percent"]
			effect_text = _heal_text(stolen_percent)
		CardData.Kind.BLOCK:
			effect_text = _block_text()
	if card.buff_active:
		buff_text = _buff_text(card.buff, player.bleeding)


func _damage_text() -> String:
	var power: int = info["power"]
	var damage: int = info["enemy_damage"]
	var kills: bool = info["enemy_dies"]
	# A weakness that rounds away (×1.5 on a power of 1) changes nothing.
	if damage != power:
		if kills:
			return tr("Deal %d → %d (weak to magic): kills it") % [power, damage]
		return tr("Deal %d → %d (weak to magic)") % [power, damage]
	if kills:
		return tr("Deal %d: kills it") % damage
	return tr("Deal %d") % damage


func _heal_text(stolen_percent: int) -> String:
	var power: int = info["power"]
	var gained: int = info["heal_gained"]
	var wasted: int = info["heal_wasted"]
	var notes: PackedStringArray = []
	if stolen_percent > 0:
		notes.append(tr("it steals %d%%") % stolen_percent)
	if wasted > 0:
		notes.append(tr("you're at full HP") if gained == 0 else _wasted_text(wasted))
	var text: String = tr("Heal %d: you +%d") % [power, gained]
	if stolen_percent > 0:
		var enemy_gained: int = info["enemy_heal_gained"]
		text = tr("Heal %d: you +%d, it +%d") % [power, gained, enemy_gained]
	if notes.is_empty():
		return text
	return tr("%s (%s)") % [text, "; ".join(notes)]


func _block_text() -> String:
	var gained: int = info["block_gain"]
	var wasted: int = info["block_wasted"]
	var after: int = info["block_after"]
	var max_after: int = info["max_block_after"]
	if gained == 0:
		return tr("Block +0 (you're at the max, %d/%d)") % [after, max_after]
	if wasted > 0:
		return tr("Block +%d (you'd have %d/%d; %s)") % [gained, after, max_after, _wasted_text(wasted)]
	return tr("Block +%d (you'd have %d/%d)") % [gained, after, max_after]


func _wasted_text(amount: int) -> String:
	return tr_n("%d is wasted", "%d are wasted", amount) % amount


func _buff_text(buff: CardData.Buff, was_bleeding: bool) -> String:
	var level: int = info["buff_level"]
	match buff:
		CardData.Buff.BLOCK:
			var max_block_gain: int = info["max_block_gain"]
			return tr("Buff Lvl %d: max block +%d for this run") % [level, max_block_gain]
		CardData.Buff.MAX_HP:
			var max_hp_gain: int = info["max_hp_gain"]
			return tr("Buff Lvl %d: max HP +%d for this run") % [level, max_hp_gain]
	var stops: bool = info["stops_bleeding"]
	if not was_bleeding:
		return tr("Buff Lvl %d: cuts bleeding (you aren't bleeding)") % level
	if stops:
		return tr("Buff Lvl %d: stops your bleeding") % level
	var removed: int = info["bleed_turns_removed"]
	var left: int = info["bleeding_turns_after"]
	return tr_n("Buff Lvl %d: %d bleeding turn less (%d left)", "Buff Lvl %d: %d bleeding turns less (%d left)", removed) % [level, removed, left]
