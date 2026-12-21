class_name FloorReward
extends RefCounted
## What a cleared floor gave, in words, from what BattleModel.end_floor()
## returned. Scenes/Forge.gd shows it.

## "Floor 5 cleared: +4 ore, +1 regenerate ore, +1 buff ore", or
## "Floor 0 cleared: no ore this time" when it gave nothing.
var text: String = ""


func _init(ended: Dictionary) -> void:
	var new_floor: int = ended["floor"]
	var ore: int = ended["ore"]
	var regenerate_ore: int = ended["regenerate_ore"]
	var buff_ore: int = ended["buff_ore"]
	var gains: PackedStringArray = []
	if ore > 0:
		gains.append(tr("+%d ore") % ore)
	if regenerate_ore > 0:
		gains.append(tr("+%d regenerate ore") % regenerate_ore)
	if buff_ore > 0:
		gains.append(tr("+%d buff ore") % buff_ore)
	if gains.is_empty():
		gains.append(tr("no ore this time"))
	text = tr("Floor %d cleared: %s") % [new_floor - 1, ", ".join(gains)]
