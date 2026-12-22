extends WimiTestCase
## WimiKeyLine: a sentence with its buttons as caps, on as many lines as it takes.


func _line() -> WimiKeyLine:
	return add_node(WimiKeyLine.new()) as WimiKeyLine


func _caps(line: WimiKeyLine) -> Array:
	return line.get_children().filter(func(part: Label) -> bool: return part.theme_type_variation == &"Key").map(func(part: Label) -> String: return part.text)


func test_words_and_caps_in_their_order() -> void:
	var line := _line()
	line.say("Press {keys} to dash", {"keys": ["X", "Shift"]})
	check_eq(line.spoken(), "Press / X / Shift / to dash", "several for one name")
	check_eq(_caps(line), ["X", "Shift"], "the buttons are the caps")
	check((line.get_child(1) as Label).get_combined_minimum_size().x >= line.least_cap, "a letter's isn't a sliver")
	line.say("{open} Open  {drop} Drop", {"open": "E", "drop": "Q"})
	check_eq([line.spoken(), _caps(line)], ["E / Open / Q / Drop", ["E", "Q"]], "said anew, one for each")
	line.say("{who} says {word}", {"word": "Enter"})
	check_eq(line.spoken(), "{who} / says / Enter", "a name nobody gave stays")
	line.say("Nothing to press")
	check_eq([line.spoken(), _caps(line)], ["Nothing to press", []], "none at all")


func test_it_goes_on_in_a_new_line() -> void:
	var line := _line()
	line.widest = 200.0
	line.say("Hold {keys} together for a while to go up", {"keys": ["Left shoulder", "Right shoulder"]})
	await settle()
	check_le(line.custom_minimum_size.x, 200.0, "no wider than it may be")
	check_gt(line.get_line_count(), 1, "on more lines than one")
	line.widest = 0.0
	line.fit()
	await settle()
	check_eq(line.get_line_count(), 1, "as wide as it needs, on one")


func test_the_themes_own_cap() -> void:
	var plain := _line()
	plain.say("{k}", {"k": "E"})
	check((plain.get_child(0) as Label).has_theme_stylebox_override(&"normal"), "a cap even where the theme has none")
	var themed := WimiKeyLine.new()
	themed.theme = Theme.new()
	themed.theme.set_type_variation(&"Key", &"Label")
	themed.theme.set_stylebox(&"normal", &"Key", StyleBoxFlat.new())
	add_node(themed)
	themed.say("{k}", {"k": "E"})
	check(not (themed.get_child(0) as Label).has_theme_stylebox_override(&"normal"), "the theme's where it has")
