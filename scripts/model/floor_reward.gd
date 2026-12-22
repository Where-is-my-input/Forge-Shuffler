class_name FloorReward
extends RefCounted
## What a cleared floor gave, in words, from what BattleModel.end_floor()
## returned. Scenes/floor_banner.gd shows the title and the words as the floor is
## cleared, Scenes/Forge.gd the whole line.

## "Floor 5 cleared"
var title: String = ""
## What it gave of each ore, in OreStock's order (ore, regenerate, buff): "+4 ore",
## or "" for none.
var words: Array[String] = ["", "", ""]
## "Floor 5 cleared: +4 ore, +1 regenerate ore, +1 buff ore", or
## "Floor 0 cleared: no ore this time" when it gave nothing.
var text: String = ""


func _init(ended: Dictionary) -> void:
	var new_floor: int = ended["floor"]
	var ore: int = ended["ore"]
	var regenerate_ore: int = ended["regenerate_ore"]
	var buff_ore: int = ended["buff_ore"]
	if ore > 0:
		words[0] = tr("+%d ore") % ore
	if regenerate_ore > 0:
		words[1] = tr("+%d regenerate ore") % regenerate_ore
	if buff_ore > 0:
		words[2] = tr("+%d buff ore") % buff_ore
	var gains: PackedStringArray = []
	for gain: String in words:
		if gain != "":
			gains.append(gain)
	if gains.is_empty():
		gains.append(tr("no ore this time"))
	title = tr("Floor %d cleared") % (new_floor - 1)
	text = tr("Floor %d cleared: %s") % [new_floor - 1, ", ".join(gains)]
