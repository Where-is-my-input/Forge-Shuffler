class_name WimiToggleRow
extends CheckButton
## An on/off settings row: its caption on the left, the switch on the right.
##
##   Right (keys, d-pad, stick)  switches on      (nothing if already on)
##   Left                        switches off
##   Accept / a click            flips it, as any CheckButton
##
## The focus stays on the row. Being on is shown by the switch, never by the
## focus ring. A long (translated) caption shrinks to fit beside the switch.

var _font := WimiFontFit.new(self)
var _signature: String = ""

## The caption's size when it fits. 0: its font_size override, else the
## theme's.
@export var preferred_font_size: int = 0:
	set(value):
		preferred_font_size = value
		_font.preferred = value
		_signature = ""
## Never smaller than this.
@export var min_font_size: int = 11
## Room kept right of the caption for the switch. Negative: the switch
## icon's width plus h_separation.
@export var switch_room: float = -1.0


func _init() -> void:
	# Clipped from the start, so a long caption never widens the control
	# before it is fitted.
	clip_text = true


func _ready() -> void:
	_font.capture()
	if focus_mode == FOCUS_NONE:
		focus_mode = FOCUS_ALL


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


## Sets the largest caption size that fits beside the switch.
func fit() -> void:
	if size.x <= 0.0:
		return
	_font.apply(WimiFontFit.largest_size(get_theme_font(&"font"), atr(text), room(), _font.base_size(), min_font_size))


## The width the caption may take: the row's less its padding and the switch.
func room() -> float:
	var style := get_theme_stylebox(&"normal")
	var switch := get_theme_icon(&"checked")
	var width := size.x - style.get_margin(SIDE_LEFT) - style.get_margin(SIDE_RIGHT)
	if switch_room >= 0.0:
		width -= switch_room
	elif switch != null:
		width -= switch.get_width() + get_theme_constant(&"h_separation")
	return width - 2.0


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	var direction := WimiFocus.horizontal_step(event)
	if direction == 0:
		if event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_right", true):
			accept_event()  # a held stick: handled once already
		return
	accept_event()
	if button_pressed != (direction > 0):
		button_pressed = direction > 0
