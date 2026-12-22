extends "res://addons/wimi_ui/tests/_ui_case.gd"
## WimiLicences: the engine's notices whole, and any text in paragraphs.


## `text` as its words alone, without the rules and frames drawn in it.
func _words(text: String) -> String:
	var out := PackedStringArray()
	for word in text.replace("\r", "").replace("\t", " ").replace("\n", " ").split(" ", false):
		if word.length() == 1 and word == "*":
			continue
		if word.length() >= 5 and (word.lstrip("-").is_empty() or word.lstrip("=").is_empty() or word.lstrip("*").is_empty()):
			continue
		out.append(word)
	return " ".join(out)


func _text(section: Dictionary) -> String:
	return "\n\n".join(section["paragraphs"] as PackedStringArray)


func test_lines_wrapped_at_80_columns_are_joined() -> void:
	var paragraphs := WimiLicences.paragraphs_of("Permission is hereby granted, free of charge, to any person obtaining a copy\r\n"
		+ "of this software.\r\n\r\n\r\nSecond  paragraph,\tkept apart.\n")
	check_eq(paragraphs.size(), 2, "two paragraphs")
	check_eq(paragraphs[0], "Permission is hereby granted, free of charge, to any person obtaining a copy of this software.", "in one line")
	check(paragraphs[1].begins_with("Second paragraph,"), "without the doubled space: %s" % paragraphs[1])


func test_breaks_made_on_purpose_stay() -> void:
	check_eq(WimiLicences.paragraphs_of("Apache License\nVersion 2.0, January 2004\nhttp://www.apache.org/licenses/")[0],
		"Apache License\nVersion 2.0, January 2004\nhttp://www.apache.org/licenses/", "a heading's short lines")
	check_eq(WimiLicences.paragraphs_of("1. The origin of this software must not be misrepresented; you must not claim it.\n2. Altered versions")[0].count("\n"),
		1, "a list's items")
	check_eq(WimiLicences.paragraphs_of("Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).\nCopyright (c) 2007-2014 Somebody")[0].count("\n"),
		1, "a holder a line")


func test_rules_and_boxes_are_not_text() -> void:
	var box := "*".repeat(70) + "\n*  " + "Covered Software is provided under this License on an as is".rpad(66) + "*\n*  " \
		+ "basis.".rpad(66) + "*\n" + "*".repeat(70) + "\n\nTitle\n=====\n\n------------\nAfter"
	check_eq(WimiLicences.paragraphs_of(box), PackedStringArray([
		"Covered Software is provided under this License on an as is basis.", "Title", "After"]), "only the words")
	check_eq(WimiLicences.paragraphs_of("- a point"), PackedStringArray(["- a point"]), "a dash before words is a point")
	check_eq(WimiLicences.paragraphs_of("").size(), 0, "nothing of nothing")


func test_every_component_and_every_licence_it_cites_is_there() -> void:
	var all := _text(WimiLicences.components())
	var count := 0
	for component: Dictionary in Engine.get_copyright_info():
		count += 1
		check(all.contains(String(component["name"]) + "\n"), String(component["name"]))
		for part: Dictionary in component["parts"]:
			for holder: String in part["copyright"]:
				check(all.contains(holder), "%s: %s" % [component["name"], holder])
	check_eq((WimiLicences.components()["paragraphs"] as PackedStringArray).size(), count, "a paragraph each")
	var titles := PackedStringArray()
	for section in WimiLicences.licences():
		titles.append(String(section["title"]))
	check(WimiLicences.cited().size() > 5, "licences are cited")
	for id in WimiLicences.cited():
		check(titles.has(id), "%s's text is there" % id)


func test_no_word_of_the_texts_is_lost() -> void:
	check_eq(_text(WimiLicences.engine()).replace("\n", " ").split(" ", false), _words(Engine.get_license_text()).split(" ", false), "Godot's own")
	var texts := Engine.get_license_info()
	for section in WimiLicences.licences():
		check(_words(_text(section)) == _words(String(texts[section["title"]])), "%s, word for word" % section["title"])


func test_a_game_gives_its_own_titles_and_texts() -> void:
	check_eq(WimiLicences.engine("Licença")["title"], "Licença", "a title of its own")
	var own := WimiLicences.section("Plugin", "MIT License\n\nCopyright (c) Someone")
	check_eq(own["title"], "Plugin", "a section's title")
	check_eq(own["paragraphs"], PackedStringArray(["MIT License", "Copyright (c) Someone"]), "and its paragraphs")
