class_name WimiFitButton
extends Button
## A Button that keeps its whole (translated) caption visible: its font
## shrinks, down to `min_font_size`, until the caption fits the button's
## width less its padding and icon, and grows back when it can.

var _font := WimiFontFit.new(self)
var _signature: String = ""

## The size drawn at when the caption fits. 0: its font_size override from
## the scene, else the theme's.
@export var preferred_font_size: int = 0:
	set(value):
		preferred_font_size = value
		_font.preferred = value
		_signature = ""
## Never smaller than this.
@export var min_font_size: int = 11
## Kept free inside the padding (and beside the icon), so a fitted caption
## never touches the edge.
@export var room_margin: float = 2.0


func _init() -> void:
	# Clipped from the start, so a long caption never widens the control
	# before it is fitted.
	clip_text = true


func _ready() -> void:
	_font.capture()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var signature := "%s|%s|%s" % [text, size, TranslationServer.get_locale()]
	if signature != _signature:
		_signature = signature
		fit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_signature = ""
	elif what == NOTIFICATION_THEME_CHANGED and _font.theme_changed():
		_signature = ""


## Sets the largest font size the caption fits at now.
func fit() -> void:
	if size.x <= 0.0:
		return
	_font.apply(WimiFontFit.largest_size(get_theme_font(&"font"), atr(text), room(), _font.base_size(), min_font_size))


## The width the caption may take: the button's less its style's padding and
## its icon.
func room() -> float:
	var style := get_theme_stylebox(&"normal")
	var width := size.x - style.get_margin(SIDE_LEFT) - style.get_margin(SIDE_RIGHT)
	if icon != null and not expand_icon:
		width -= icon.get_width() + get_theme_constant(&"h_separation")
	return width - room_margin


## The font size it is drawn at now.
func fitted_size() -> int:
	return _font.current()
