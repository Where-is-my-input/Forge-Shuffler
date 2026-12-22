class_name WimiFontFit
extends RefCounted
## The bookkeeping behind every "shrink the font until it fits" control here
## (WimiFitLabel, WimiFitButton, WimiCycler, WimiToggleRow): it remembers the
## size the control is meant to be drawn at, sets a smaller font_size override
## when asked, and tells a real theme change from the one its own override
## causes (which would otherwise refit every frame).
##
##   var _fit := WimiFontFit.new(self)
##   func _ready() -> void: _fit.capture()
##   func _notification(what: int) -> void:
##       if what == NOTIFICATION_THEME_CHANGED and _fit.theme_changed(): _dirty = true
##   ... _fit.apply(WimiFontFit.largest_size(font, text, room, _fit.base_size(), 11))

## The control whose font_size it sets.
var control: Control
## The size drawn at when the text fits; 0: the size the control had when
## captured (its own override, else its theme's).
var preferred: int = 0

var _item: StringName
var _base: int = 0
var _user: int = 0
var _own: bool = false
## The size apply() last set, to tell its override from one set by the game.
var _applied: int = 0


func _init(target: Control, item: StringName = &"font_size") -> void:
	control = target
	_item = item


## Remembers a font size override the control already had (set in the scene)
## as its preferred size. Call from _ready().
func capture() -> void:
	if control.has_theme_font_size_override(_item):
		_user = control.get_theme_font_size(_item)


## The size to start from: `preferred`, else the captured override, else the
## theme's.
func base_size() -> int:
	if preferred > 0:
		return preferred
	if _user > 0:
		return _user
	if _base <= 0:
		_own = true
		control.remove_theme_font_size_override(_item)
		_own = false
		_base = control.get_theme_font_size(_item)
	return _base


## Draws the control at `size`.
func apply(size: int) -> void:
	if control.has_theme_font_size_override(_item) and control.get_theme_font_size(_item) == size:
		_applied = size
		return
	_own = true
	control.add_theme_font_size_override(_item, size)
	_own = false
	_applied = size


## The size the control is drawn at now.
func current() -> int:
	return control.get_theme_font_size(_item)


## Call on NOTIFICATION_THEME_CHANGED. True when the theme really changed (not
## through apply()): the control should fit again. A font size override the
## game set after _ready() (one apply() did not set) becomes the preferred
## size, as one set before it would have; taking it away goes back to the
## theme's.
func theme_changed() -> bool:
	if _own:
		return false
	_base = 0
	var now := control.get_theme_font_size(_item) if control.has_theme_font_size_override(_item) else 0
	if now != _applied:
		_user = now
		_applied = 0
	return true


## The largest size from `start` down to `minimum` at which every line of `text`
## (as it is broken by its own line ends) is at most `width` wide in `font`.
static func largest_size(font: Font, text: String, width: float, start: int, minimum: int) -> int:
	var target := start
	for line in text.split("\n"):
		while target > minimum and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, target).x > width:
			target -= 1
	return target
