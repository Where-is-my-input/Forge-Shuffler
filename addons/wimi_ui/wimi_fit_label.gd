class_name WimiFitLabel
extends Label
## A Label that shrinks its font, down to `min_font_size`, until its
## (translated) text fits its box, so a long German or Russian line never
## overflows a layout made for English. It grows back when the text gets
## shorter, the box larger or the language changes.
##
## The box is `fit_size`; a zero part means "my own width" (x) or "any
## height" (y). A one-line label that does not fit even at the smallest size
## is trimmed with an ellipsis.

var _font := WimiFontFit.new(self)
var _signature: String = ""

## The size drawn at when the text fits. 0: its font_size override from the
## scene, else the theme's.
@export var preferred_font_size: int = 0:
	set(value):
		preferred_font_size = value
		_font.preferred = value
		_signature = ""
## Never smaller than this.
@export var min_font_size: int = 11
## The box the text must fit: x 0 = the label's own width, y 0 = any height
## (for a wrapped label, set y to the room it has).
@export var fit_size: Vector2 = Vector2.ZERO
## After fitting, set the label's size back to fit_size (its parts that are
## not 0), so a label that grew round a long text shrinks back for a short
## one and a centred line stays centred in its box.
@export var keep_box: bool = false


func _ready() -> void:
	_font.capture()
	if autowrap_mode == TextServer.AUTOWRAP_OFF and text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
		text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var signature := "%s|%s|%s|%s" % [text, size, fit_size, TranslationServer.get_locale()]
	if signature != _signature:
		_signature = signature
		fit()
	elif keep_box and size != _box() and _fits_box():
		# The label grew to its own minimum size while a larger font was on it (a HUD
		# text size, say) and stayed wide after fit() shrank the font back: the text fits
		# its box again, so the box comes back.
		size = _box()
		_signature = "%s|%s|%s|%s" % [text, size, fit_size, TranslationServer.get_locale()]


## The box keep_box holds the label to: fit_size, with its zero parts the label's own size.
func _box() -> Vector2:
	return Vector2(fit_size.x if fit_size.x > 0.0 else size.x, fit_size.y if fit_size.y > 0.0 else size.y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_signature = ""
	elif what == NOTIFICATION_THEME_CHANGED and _font.theme_changed():
		_signature = ""


## Sets the largest font size the text fits at now.
func fit() -> void:
	var width := fit_size.x if fit_size.x > 0.0 else size.x
	if width <= 0.0:
		return
	var font := get_theme_font(&"font")
	var content := atr(text)
	var target := _font.base_size()
	var wrap_width := width if autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
	while target > min_font_size:
		var measured := font.get_multiline_string_size(content, horizontal_alignment, wrap_width, target)
		if measured.x <= width + 1.0 and (fit_size.y <= 0.0 or measured.y <= fit_size.y + 3.0):
			break
		target -= 1
	_font.apply(target)
	if keep_box:
		size = Vector2(fit_size.x if fit_size.x > 0.0 else size.x, fit_size.y if fit_size.y > 0.0 else size.y)


## The font size it is drawn at now.
func fitted_size() -> int:
	return _font.current()


## True when the label's minimum size (its text at the font it has now) fits that box.
func _fits_box() -> bool:
	var least := get_combined_minimum_size()
	var box := _box()
	return least.x <= box.x + 0.5 and least.y <= box.y + 0.5
