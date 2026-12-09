class_name PlayerState
extends RefCounted
## The player's side of a battle. Max HP and max block only grow (buffs) and
## last the whole run; Restart refills HP and clears block and bleeding.

const START_MAX_HP: int = 10
const START_MAX_BLOCK: int = 3
const START_BLEEDING_TURNS: int = 3

var max_hp: int = START_MAX_HP
## Like the jam build, the killing hit or bleed can leave this below 0 (the HP
## label shows it). Nothing reads it again until Restart refills it.
var hp: int = START_MAX_HP
## Block can't go above this.
var max_block: int = START_MAX_BLOCK
## Block charges. A hit that meets block takes one (see BattleRules.preview_hit).
var block: int = 0
var bleeding: bool = false
## Bleed ticks left. Only counts while `bleeding`: −Bleed buffs played while not
## bleeding push it down (even below 0) to no effect, as in the jam build.
var bleeding_turns: int = START_BLEEDING_TURNS


## Every field, for logs and tests.
func to_dict() -> Dictionary:
	return {
		"max_hp": max_hp,
		"hp": hp,
		"max_block": max_block,
		"block": block,
		"bleeding": bleeding,
		"bleeding_turns": bleeding_turns,
	}
