class_name WimiLicences
extends RefCounted
## The licence notices a released game has to show, as plain data: Godot's own
## (from the engine, so always those of the version the game was built with),
## what Godot is made with, and any text a game hands in (a plugin's licence, a
## font's). No node and no look: a screen lays the sections out as it likes.
##
##   var sections: Array[Dictionary] = [WimiLicences.engine()]
##   sections.append(WimiLicences.section("Some plugin",
##       FileAccess.get_file_as_string("res://addons/some_plugin/LICENSE.txt")))
##   sections.append(WimiLicences.components())
##   sections.append_array(WimiLicences.licences())
##   for s in sections: print(s["title"], "\n", "\n\n".join(s["paragraphs"]))
##
## A section is {title: String, paragraphs: PackedStringArray}. The titles are
## English unless a game passes its own; the texts are never translated.
##
## The whole text is about 90,000 characters: one Label with all of it can take
## longer than a frame to lay out, so give a screen the paragraphs in pieces.

## Licence files break their lines at 65 to 80 letters. A line that breaks
## before this, though the next word would still have fitted, was broken on
## purpose (a heading, an address) and stays so.
const WRAPPED_FROM := 60


## A game's own section: `text` as its file has it, in paragraphs.
static func section(title: String, text: String) -> Dictionary:
	return {"title": title, "paragraphs": paragraphs_of(text)}


## Godot's own licence.
static func engine(title: String = "Godot Engine") -> Dictionary:
	return section(title, Engine.get_license_text())


## What Godot is made with, a paragraph for each component: its name, whose it
## is and the names of its licences (their texts are licences()).
static func components(title: String = "What Godot Engine is made with") -> Dictionary:
	var paragraphs := PackedStringArray()
	for component: Dictionary in Engine.get_copyright_info():
		paragraphs.append(notice_of(component))
	return {"title": title, "paragraphs": paragraphs}


## The text of every licence the engine's components are under, a section
## each, titled as the components name it.
static func licences() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var texts := Engine.get_license_info()
	for id: String in texts:
		out.append(section(id, String(texts[id])))
	return out


## The licences the engine's components name, each once ("Expat and Zlib" is
## two): every one is the title of a section of licences().
static func cited() -> PackedStringArray:
	var out := PackedStringArray()
	for component: Dictionary in Engine.get_copyright_info():
		for part: Dictionary in component["parts"]:
			for all_of in String(part["license"]).split(" and "):
				for id in all_of.split(" or "):
					if not out.has(id.strip_edges()):
						out.append(id.strip_edges())
	return out


## One of Engine.get_copyright_info()'s components, a line for its name, one
## for each holder and one for the licence (more where its parts differ).
static func notice_of(component: Dictionary) -> String:
	var lines := PackedStringArray([String(component["name"])])
	for part: Dictionary in component["parts"]:
		for holder: String in part["copyright"]:
			lines.append("Copyright (c) " + holder)
		lines.append("License: " + String(part["license"]))
	return "\n".join(lines)


## `text` in paragraphs, each in one line for a label to wrap: the breaks a
## file has at the end of its 80 columns are taken out; those before a list's
## item or after a short line stay, as "\n". Rules drawn in dashes or stars,
## and the stars framing a box, go. No word is lost.
static func paragraphs_of(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var item := RegEx.create_from_string("^(\\d+(\\.\\d+)*[.)]|\\([a-z0-9]{1,4}\\)|[-*•]) ")
	var paragraph := ""
	var last := ""
	for raw in text.replace("\r", "").split("\n"):
		var line := _bare(raw)
		if line.is_empty():
			if not paragraph.is_empty():
				out.append(paragraph)
			paragraph = ""
			last = ""
			continue
		if paragraph.is_empty():
			paragraph = line
		elif item.search(line) != null or line.begins_with("Copyright ") \
				or last.length() + 1 + line.get_slice(" ", 0).length() <= WRAPPED_FROM:
			paragraph += "\n" + line
		else:
			paragraph += " " + line
		last = line
	if not paragraph.is_empty():
		out.append(paragraph)
	return out


## A line without its margins, a box's frame and doubled spaces; "" for a rule.
static func _bare(raw: String) -> String:
	var line := raw.strip_edges()
	if line.length() > 40 and line.begins_with("*") and line.ends_with("*"):
		line = line.trim_prefix("*").trim_suffix("*").strip_edges()
	if line.length() >= 5 and (line.lstrip("-").is_empty() or line.lstrip("=").is_empty() or line.lstrip("*").is_empty()):
		return ""
	while line.contains("  "):
		line = line.replace("  ", " ")
	return line
