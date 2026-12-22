class_name OreCounter
extends PanelContainer
## One of the forge's three stocks: the ore's picture, its name and how many
## you have. Pointing at it (or the focus on it) says where the ore comes from and what it pays for.

## Shaken when there isn't enough: how far to each side, how often and how long.
const SHAKE_REACH: float = 9.0
const SHAKE_SWINGS: float = 3.5
const SHAKE_SECONDS: float = 0.36
const SHORT_COLOR: Color = Color("ff6a5a")

@onready var icon: TextureRect = $row/icon
@onready var lbl_name: Label = $row/texts/lblName
@onready var lbl_count: Label = $row/texts/lblCount

## How much of a shake is left, from 1 to 0: at rest. It only changes how the
## counter is drawn, never its place in the row.
var shaken: float = 0.0:
	set = setShaken

var _shaking: Tween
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


## There isn't enough of it: it shakes from side to side, its number red.
func shake() -> void:
	still()
	shaken = 1.0
	_shaking = create_tween()
	_shaking.tween_property(self, "shaken", 0.0, SHAKE_SECONDS)


## At rest, at once.
func still() -> void:
	if _shaking != null:
		_shaking.kill()
	_shaking = null
	shaken = 0.0


func setShaken(left: float) -> void:
	shaken = left
	offset_transform_enabled = left > 0.0
	offset_transform_position = Vector2.RIGHT * sin((1.0 - left) * SHAKE_SWINGS * TAU) * SHAKE_REACH * left
	lbl_count.self_modulate = Color.WHITE.lerp(SHORT_COLOR, minf(left * 2.0, 1.0))


func _make_custom_tooltip(for_text: String) -> Object:
	return WimiHoverTip.panel(for_text, self)
