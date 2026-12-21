class_name OreStock
extends RefCounted
## The forge's three ores. Every floor cleared gives ore; every few floors also
## give a regenerate and a buff ore (BattleModel.end_floor()). Restart keeps all
## three; Play from the main menu starts a new stock (reset()).

const STARTING_ORES: int = 0
const STARTING_REGENERATE_ORES: int = 3
const STARTING_BUFF_ORES: int = 5

## Pays for Upgrade.
var ores: int = STARTING_ORES
## Pays for Regenerate.
var regenerate_ores: int = STARTING_REGENERATE_ORES
## Pays for Buff+.
var buff_ores: int = STARTING_BUFF_ORES


## A new game's stock.
func reset() -> void:
	ores = STARTING_ORES
	regenerate_ores = STARTING_REGENERATE_ORES
	buff_ores = STARTING_BUFF_ORES


## Every field, for logs and tests.
func to_dict() -> Dictionary:
	return {
		"ores": ores,
		"regenerate_ores": regenerate_ores,
		"buff_ores": buff_ores,
	}
