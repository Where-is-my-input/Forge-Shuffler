extends Node2D
## The credits: one text that scrolls, with Back under it the whole time and the focus
## on it. The names come first (the scene's own text: change them with CREDITS.md),
## then what the engine's licence asks every copy of the game to carry, read from the
## engine itself, so it is always the one this build runs on.

const MAIN_MENU_SCENE: String = "res://Scenes/main_menu.tscn"
const NAMES_FONT: int = 18
const NOTICES_FONT: int = 14
## About how many letters of the notices one label holds. A label draws all of itself
## while any of it shows: in one label, the whole text would be drawn every frame.
const PIECE_LENGTH: int = 2000
## Between two pieces: the blank line they were split at.
const PIECE_GAP: int = 20

## The names and the notices, one label under the other.
var _rows: VBoxContainer = VBoxContainer.new()
## The notices, in pieces, and how many of them the page has.
var _waiting: PackedStringArray = []
var _added: int = 0

@onready var page: Control = $Page
@onready var text: WimiTextScroll = $Page/Text
@onready var back_navigation: WimiBackNavigation = $BackNavigation


func _ready() -> void:
	page.theme = GameTheme.get_ring_theme()
	_prepare_notices()
	Controls.addFocus(page)
	back_navigation.screen = self


## Godot's licence, who made the parts it is built from, and those parts' licences.
func _notices() -> String:
	var parts: PackedStringArray = [Engine.get_license_text(), tr("Godot Engine is built with these parts. Their licences follow the list.")]
	for component: Dictionary in Engine.get_copyright_info():
		var lines: PackedStringArray = [str(component["name"])]
		for part: Dictionary in component["parts"]:
			for holder: String in part["copyright"]:
				lines.append("© " + holder)
			lines.append(tr("Licence: %s") % part["license"])
		parts.append("\n".join(lines))
	var licences: Dictionary = Engine.get_license_info()
	for title: String in licences:
		parts.append("%s\n\n%s" % [title, licences[title]])
	return "\n\n".join(parts)


## Puts the names at the top of a column, which _process fills with the notices.
func _prepare_notices() -> void:
	_rows.name = "Rows"
	_rows.mouse_filter = Control.MOUSE_FILTER_PASS
	_rows.add_theme_constant_override(&"separation", PIECE_GAP)
	text.label.get_parent().add_child(_rows)
	text.label.reparent(_rows, false)
	text.label.add_theme_font_size_override(&"font_size", NAMES_FONT)
	text.label.add_theme_constant_override(&"line_spacing", 0)
	var piece: PackedStringArray = []
	var length: int = 0
	for paragraph: String in _notices().split("\n\n"):
		if length > 0 && length + paragraph.length() > PIECE_LENGTH:
			_waiting.append("\n\n".join(piece))
			piece.clear()
			length = 0
		piece.append(paragraph)
		length += paragraph.length()
	_waiting.append("\n\n".join(piece))


## One piece a frame, about a second in all: at once, they would hold up the page's opening.
func _process(_delta: float) -> void:
	_add_piece(_waiting[_added])
	_added += 1
	set_process(_added < _waiting.size())


func _add_piece(words: String) -> void:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", NOTICES_FONT)
	label.text = words
	_rows.add_child(label)


func _on_btn_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
