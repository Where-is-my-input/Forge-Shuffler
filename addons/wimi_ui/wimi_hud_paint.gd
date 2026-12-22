class_name WimiHudPaint
extends RefCounted
## For a HUD written every frame: a look set only when it changes. A theme
## override or a style box set again, even to what it already is, lays the
## control out and draws it again, each frame and for nothing. (A Label's `text`
## needs none of this: the same text again is ignored.)
##
##   WimiHudPaint.color(health, RED if low else WHITE)
##   WimiHudPaint.font_size(alert, 44 if big else 28)
##   WimiHudPaint.border(panel_style, RED if low else GREY, 4 if low else 2)
##
## A test can hold a HUD to it: `who_draws(hud)` in wimi_test names every control
## that draws again while nothing changes.


## The colour `name` of `control` (its font's, unless told otherwise).
static func color(control: Control, to: Color, name: StringName = &"font_color") -> void:
	if not control.has_theme_color_override(name) or control.get_theme_color(name) != to:
		control.add_theme_color_override(name, to)


static func font_size(control: Control, size: int, name: StringName = &"font_size") -> void:
	if not control.has_theme_font_size_override(name) or control.get_theme_font_size(name) != size:
		control.add_theme_font_size_override(name, size)


## The border of a style box a panel already wears: its colour, and its width
## on every side.
static func border(style: StyleBoxFlat, to: Color, width: int) -> void:
	if style.border_color != to:
		style.border_color = to
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		if style.get_border_width(side) != width:
			style.set_border_width_all(width)
			return


## `line` with `who` in place of its {who}, no wider than `room` pixels at
## `size`: a name too long for it ends in "…", and what the line has to say stays
## whole.
static func with_name(line: String, who: String, font: Font, size: int, room: float) -> String:
	var text := line.format({"who": who})
	var kept := who.length()
	while kept > 1 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
		kept -= 1
		text = line.format({"who": who.left(kept).strip_edges() + "…"})
	return text
