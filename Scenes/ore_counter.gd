class_name OreCounter
extends PanelContainer
## One of the forge's three stocks: the ore's picture, its name and how many
## you have. Pointing at it (or the focus on it) says where the ore comes from and what it pays for.

@onready var icon: TextureRect = $row/icon
@onready var lbl_name: Label = $row/texts/lblName
@onready var lbl_count: Label = $row/texts/lblCount

var _ring: StyleBox = GameTheme.focus_ring()


func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	Controls.deviceChanged.connect(queue_redraw)


## The gold ring, while the keys or the pad are on it.
func _draw() -> void:
	if has_focus(true):
		draw_style_box(_ring, Rect2(Vector2.ZERO, size))


func setOre(ore: GameTheme.Ore, ore_name: String, tip: String = "") -> void:
	icon.texture = GameTheme.ore_icon(ore, Forge.STOCK_ICON)
	lbl_name.text = ore_name
	tooltip_text = tip


func showCount(count: int) -> void:
	lbl_count.text = tr("x%d") % count


## There isn't enough of it: it shakes from side to side, its number red. Only how the
## counter is drawn changes, never its place in the row.
func shake() -> void:
	WimiShake.play(self, lbl_count)


## At rest, at once.
func still() -> void:
	WimiShake.stop(self)


func isShaking() -> bool:
	return WimiShake.is_playing(self)


func _make_custom_tooltip(for_text: String) -> Object:
	return WimiHoverTip.panel(for_text, self)
