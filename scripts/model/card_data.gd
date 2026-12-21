class_name CardData
extends RefCounted
## One card of the deck: what it does and how far the forge has taken it.
## Plain data: BattleRules rolls and changes it, Scenes/card.gd shows it.

## What playing the card does. The values are the jam build's card `type`.
enum Kind { ATTACK, HEAL, MAGIC, BLOCK }
## The card's hidden buff, which acts once the forge switches it on.
enum Buff { BLOCK, MAX_HP, BLEED }

## The buffs' names on screen, by Buff.
const BUFF_NAMES: Array[String] = ["+Block", "+MaxHP", "-Bleed"]

## Attack, Heal, Magic or Block (the frame).
var kind: Kind = Kind.ATTACK
## The big number: the damage, healing or block it gives.
var power: int = 2
## The small number, from 1. Each Upgrade adds 1.
var level: int = 1
## Each time Upgrade raises `level` to a multiple of this, the buff gains a
## level. Rolled with the card, between power + 1 and 2 × power + 1.
var level_threshold: int = 3
## +Block, +MaxHP or −Bleed. Hidden until the buff is on.
var buff: Buff = Buff.BLOCK
## Whether the buff acts when the card is played.
var buff_active: bool = false
## How strong the buff is: +Block and +MaxHP add this much, −Bleed takes this
## many bleeding turns off.
var buff_level: int = 0


## Every field, for logs and tests.
func to_dict() -> Dictionary:
	return {
		"kind": kind,
		"power": power,
		"level": level,
		"level_threshold": level_threshold,
		"buff": buff,
		"buff_active": buff_active,
		"buff_level": buff_level,
	}
