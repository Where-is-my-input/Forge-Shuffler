class_name OreCounter
extends PanelContainer
## One of the forge's three stocks: the ore's picture, its name and how many
## you have. Pointing at it says where the ore comes from and what it pays for.

@onready var icon: TextureRect = $row/icon
@onready var lbl_name: Label = $row/texts/lblName
@onready var lbl_count: Label = $row/texts/lblCount


func setOre(ore: GameTheme.Ore, ore_name: String, tip: String = "") -> void:
	icon.texture = GameTheme.ore_icon(ore, Forge.STOCK_ICON)
	lbl_name.text = ore_name
	tooltip_text = tip


func showCount(count: int) -> void:
	lbl_count.text = tr("x%d") % count


func _make_custom_tooltip(for_text: String) -> Object:
	return HoverHint.panel(for_text)
