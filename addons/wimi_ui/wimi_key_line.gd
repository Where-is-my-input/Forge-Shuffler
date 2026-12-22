class_name WimiKeyLine
extends HFlowContainer
## A sentence that names buttons, each drawn as a key cap: Press [X] [Shift] to dash. It goes
## on in a new line when it is wider than `widest`.
##
##   line.say(tr("Press {keys} to dash"), {"keys": ["X", "Shift"]})
##   line.say(tr("{open} Open   {drop} Drop"), {"open": "E", "drop": "Q"})
##
## The names come from the game (WimiInputDevice.prompt() of wimi_input), translated already;
## say it again when the device in use changes. Say it once it is in the tree, where its theme is. The labels are of the theme's own kinds: a
## cap is a Label of the type variation `key_look`, which has a plain cap of its own here
## where the theme says nothing.

## As wide as it may get, px; 0 for as wide as it needs.
@export var widest: float = 760.0
## The theme type variations of a cap and of the words between.
@export var key_look: StringName = &"Key"
@export var word_look: StringName = &""
## A letter's cap is at least this wide.
@export var least_cap: float = 42.0


## `keys`: what stands for each {name} in the sentence: a button's name, or an Array of them.
## A {name} that isn't there stays as it is.
func say(sentence: String, keys: Dictionary = {}) -> void:
	for part in get_children():
		remove_child(part)
		part.queue_free()
	var from := 0
	while true:
		var open := sentence.find("{", from)
		var close := sentence.find("}", open) if open >= 0 else -1
		if close < 0:
			break
		var word := sentence.substr(open + 1, close - open - 1)
		if keys.has(word):
			_write(sentence.substr(from, open - from), false)
			var names: Variant = keys[word]
			if names is Array or names is PackedStringArray:
				for one: Variant in names:
					_write(str(one), true)
			else:
				_write(str(names), true)
			from = close + 1
		else:
			_write(sentence.substr(from, close + 1 - from), false)
			from = close + 1
	_write(sentence.substr(from), false)
	fit()


## Its width worked out anew: after the theme or its font size changed.
func fit() -> void:
	var gap := float(get_theme_constant(&"h_separation"))
	var wide := -gap
	for part: Control in get_children():
		wide += part.get_combined_minimum_size().x + gap
	custom_minimum_size.x = maxf(ceilf(wide) if widest <= 0.0 else minf(ceilf(wide), widest), 0.0)


## What it says, for a test or a reader: "Press / X / Shift / to dash".
func spoken() -> String:
	var parts := PackedStringArray()
	for part in get_children():
		parts.append((part as Label).text)
	return " / ".join(parts)


func _write(text: String, cap: bool) -> void:
	text = text.strip_edges()
	if text.is_empty():
		return
	var label := Label.new()
	label.text = text
	label.theme_type_variation = key_look if cap else word_look
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Translated before it came here.
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(label)
	if cap:
		label.custom_minimum_size.x = least_cap
		if label.get_theme_stylebox(&"normal") == get_theme_stylebox(&"normal", &"Label"): # none of its own
			label.add_theme_stylebox_override(&"normal", _plain_cap())
			label.add_theme_color_override(&"font_color", Color("20132f"))


static func _plain_cap() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f3eefa")
	style.border_color = Color("9a8db0")
	style.border_width_bottom = 3
	style.set_corner_radius_all(5)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_bottom = 2.0
	return style
