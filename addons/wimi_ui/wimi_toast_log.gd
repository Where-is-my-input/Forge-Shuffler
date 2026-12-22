class_name WimiToastLog
extends VBoxContainer
## A small stack of self-fading messages - a combat log, "Saved", "Achievement
## unlocked" - instead of an ever-growing list. Each toast fades in, holds,
## fades out and frees itself; at most `max_visible` are shown, the oldest
## going first when a new one comes.
##
##   $Toasts.push("Critical hit: 42")
##   $Toasts.push("Not enough coins", Color.ORANGE)
##   $Toasts.push("Your save was from another version and was deleted", Color.WHITE, 12.0)
##
## With `max_width` set, each toast is as wide as its text (a short one snug,
## a long one wrapped inside max_width), placed by `toast_align`: a column of
## notices of different weight. Restyling a toast after push (its panel's
## stylebox, its label's font or size) fits it again on its own; after
## changing its text, call fit(entry).
##
## Entries are counted by hand, not with get_child_count(): queue_free()
## only removes a node at the end of the frame, and one frame can push
## several toasts. Toasts never take the mouse or the focus.

## A toast was shown.
signal toast_shown(entry: PanelContainer)

## The most toasts shown at once.
@export var max_visible: int = 4
## Seconds to fade in, to stay, to fade out. A fade_in of 0 shows a toast at
## once; push() can give one toast its own hold.
@export var fade_in: float = 0.15
@export var hold: float = 2.5
@export var fade_out: float = 0.5
## The toast's text size. 0: the theme's Label font_size.
@export var font_size: int = 0
## An outline round the text, this many pixels, to read it over a game with no panel
## behind it. 0: the theme's Label outline.
@export var outline_size: int = 0
@export var outline_color: Color = Color(0.0, 0.0, 0.0, 0.85)
## The toast's panel. Null: the theme's ToastPanel (see WimiThemeBuilder),
## else its PanelContainer panel.
@export var panel_style: StyleBox = null
## New toasts go on top instead of at the bottom.
@export var newest_first: bool = false
## Long messages wrap instead of widening the log.
@export var wrap_text: bool = true
## The widest a toast gets, its panel's padding included. 0: every toast
## fills the log's width. Above 0: a toast is as wide as its text up to this,
## and a longer text wraps inside it (with wrap_text).
@export var max_width: float = 0.0
## Where a toast narrower than the log sits, and how its lines align (with
## max_width above 0): left, centre, right, or fill the log's width.
@export var toast_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER

var _entries: Array = []


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows `text` (translated) as a new toast, in `color` when given, for
## `hold_for` seconds before it fades (below 0: the log's `hold`), and
## returns its panel.
func push(text: String, color: Color = Color(0, 0, 0, 0), hold_for: float = -1.0) -> PanelContainer:
	_prune()
	while _entries.size() >= maxi(1, max_visible):
		var oldest: Variant = _entries.pop_front()
		if is_instance_valid(oldest):
			(oldest as Node).queue_free()
	var entry := PanelContainer.new()
	entry.name = "Toast"
	entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry.theme_type_variation = &"ToastPanel"
	if panel_style != null:
		entry.add_theme_stylebox_override(&"panel", panel_style)
	var label := Label.new()
	label.name = "Text"
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap_text:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if font_size > 0:
		label.add_theme_font_size_override(&"font_size", font_size)
	if outline_size > 0:
		label.add_theme_constant_override(&"outline_size", outline_size)
		label.add_theme_color_override(&"font_outline_color", outline_color)
	if color.a > 0.0:
		label.add_theme_color_override(&"font_color", color)
	if max_width > 0.0:
		entry.size_flags_horizontal = _size_flags(toast_align)
		if toast_align != HORIZONTAL_ALIGNMENT_FILL:
			label.horizontal_alignment = toast_align
	entry.add_child(label)
	add_child(entry)
	if newest_first:
		move_child(entry, 0)
	_entries.append(entry)
	fit(entry)
	# A restyle after push (the panel's padding, the label's font) fits it again.
	entry.theme_changed.connect(fit.bind(entry))
	label.theme_changed.connect(fit.bind(entry))
	if not entry.is_inside_tree():
		# Shown later, perhaps under a theme set in code: fitted once it has that theme.
		entry.ready.connect(func() -> void: fit.call_deferred(entry), CONNECT_ONE_SHOT)
	var tween := entry.create_tween()
	if fade_in > 0.0:
		entry.modulate.a = 0.0
		tween.tween_property(entry, "modulate:a", 1.0, fade_in)
	tween.tween_interval(maxf(hold if hold_for < 0.0 else hold_for, 0.0))
	tween.tween_property(entry, "modulate:a", 0.0, maxf(fade_out, 0.001))
	tween.tween_callback(entry.queue_free)
	toast_shown.emit(entry)
	return entry


## Sizes toast `entry` to its text, up to `max_width` with its panel's padding
## (nothing to do while max_width is 0). Call it after changing its text.
func fit(entry: PanelContainer) -> void:
	if max_width <= 0.0 or not is_instance_valid(entry) or not entry.is_inside_tree():
		return
	var label := entry.get_node_or_null(^"Text") as Label
	if label == null:
		return
	# Measured with the font the label draws with; with wrapping alone a label
	# loses its natural width. Explicit lines count by the longest.
	var natural := label.get_theme_font(&"font").get_multiline_string_size(label.atr(label.text),
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, label.get_theme_font_size(&"font_size")).x
	natural += label.get_theme_stylebox(&"normal").get_minimum_size().x
	var padding := entry.get_theme_stylebox(&"panel").get_minimum_size().x
	label.custom_minimum_size.x = minf(ceilf(natural), maxf(max_width - padding, 0.0))


## How many toasts are showing (not counting ones already on their way out).
func count() -> int:
	_prune()
	return _entries.size()


## The texts showing, oldest first.
func texts() -> PackedStringArray:
	_prune()
	var out := PackedStringArray()
	for entry: Node in _entries:
		out.append((entry.get_node("Text") as Label).text)
	return out


## Removes every toast at once.
func clear() -> void:
	for entry: Variant in _entries:
		if is_instance_valid(entry):
			(entry as Node).queue_free()
	_entries.clear()


func _prune() -> void:
	var live: Array = []
	for entry: Variant in _entries:
		if is_instance_valid(entry) and not (entry as Node).is_queued_for_deletion():
			live.append(entry)
	_entries = live


static func _size_flags(align: HorizontalAlignment) -> Control.SizeFlags:
	match align:
		HORIZONTAL_ALIGNMENT_LEFT:
			return Control.SIZE_SHRINK_BEGIN
		HORIZONTAL_ALIGNMENT_RIGHT:
			return Control.SIZE_SHRINK_END
		HORIZONTAL_ALIGNMENT_CENTER:
			return Control.SIZE_SHRINK_CENTER
	return Control.SIZE_FILL
