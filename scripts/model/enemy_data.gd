class_name EnemyData
extends RefCounted
## The enemy of the current floor. Plain data: BattleRules rolls and changes
## it, Scenes/enemy.gd shows it.

## The four kinds. The values are the jam build's enemy `type`.
enum Kind { CHUPA_CU, GREATO_DOGGO, SAMARA, ORC }

## Which enemy it is: sets its hit range and its trait.
var kind: Kind = Kind.CHUPA_CU
## 0, 1 or 2: the art, and how strong the kind's trait is.
var variant: int = 0
## The number on its sword. Its hits roll around it.
var attack: int = 1
var max_hp: int = 10
var hp: int = 10


## Every field, for logs and tests.
func to_dict() -> Dictionary:
	return {
		"kind": kind,
		"variant": variant,
		"attack": attack,
		"max_hp": max_hp,
		"hp": hp,
	}
