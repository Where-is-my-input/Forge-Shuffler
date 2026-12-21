class_name WimiIconButton
extends Button
## A compact square cell: an icon, an optional title under it, a hotkey hint
## at its foot ("Q", "LB") and a caption or status line. Details go in the
## tooltip. It takes the focus like any button, so a pad can walk a grid of
## them (WimiFocus); `selected` and `unavailable` change its look, not its
## behaviour.
##
##   var cell := WimiIconButton.new()
##   cell.configure("play", "Start", "A", "Ready")
##   cell.set_state("No energy", true)

var icon_view: TextureRect
var title_label: Label
var key_label: Label
var caption_label: Label

## The icon's colour. Transparent: the theme's font colour.
@export var icon_color: Color = Color(0, 0, 0, 0)
## The icon's size in pixels.
@export var icon_size: int = 28

var _icon_key: String = ""
var _caption: String = ""
var _status: String = ""
var _unavailable: bool = false
var _selected: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(64, 64)
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	icon_view = TextureRect.new()
	icon_view.name = "Icon"
	icon_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon_view, false, INTERNAL_MODE_BACK)
	title_label = _label("Title", 13)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.max_lines_visible = 2
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	key_label = _label("Key", 11)
	caption_label = _label("Caption", 11)
	caption_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _ready() -> void:
	resized.connect(_layout)
	_layout()


## Shows icon `key` (see WimiIconFactory) or a Texture2D, with `title`,
## `hotkey` and `caption` (each may be "").
func configure(key: Variant, title: String = "", hotkey: String = "", caption: String = "") -> void:
	if key is Texture2D:
		icon_view.texture = key
		_icon_key = ""
	else:
		_icon_key = str(key)
		_refresh_icon()
	title_label.text = title
	title_label.visible = not title.is_empty()
	key_label.text = hotkey
	key_label.visible = not hotkey.is_empty()
	_caption = caption
	if tooltip_text.is_empty():
		tooltip_text = title
	_update_caption()
	_layout()


## `status` replaces the caption while set; `unavailable` dims the cell;
## `selected` marks it as the one chosen (theme's pressed look).
func set_state(status: String, unavailable: bool = false, selected: bool = false) -> void:
	_status = status
	_unavailable = unavailable
	_selected = selected
	modulate = Color(1, 1, 1, 0.55) if unavailable else Color.WHITE
	if selected:
		add_theme_stylebox_override(&"normal", get_theme_stylebox(&"pressed"))
	elif has_theme_stylebox_override(&"normal"):
		remove_theme_stylebox_override(&"normal")
	_update_caption()


func is_unavailable() -> bool:
	return _unavailable


func is_selected() -> bool:
	return _selected


func _get_tooltip(_at_position: Vector2) -> String:
	var lines := PackedStringArray()
	var heading := title_label.text + (" [" + key_label.text + "]" if not key_label.text.is_empty() else "")
	if not heading.strip_edges().is_empty():
		lines.append(heading)
	for line: String in [_caption, _status]:
		if not line.is_empty() and not lines.has(line):
			lines.append(line)
	for detail in tooltip_text.split("\n", false):
		if not lines.has(detail.strip_edges()):
			lines.append(detail.strip_edges())
	return "\n".join(lines)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _icon_key != "":
		_refresh_icon()


func _refresh_icon() -> void:
	if _icon_key == "":
		return
	var color := icon_color if icon_color.a > 0.0 else get_theme_color(&"font_color")
	icon_view.texture = WimiIconFactory.icon(_icon_key, color, icon_size)


func _update_caption() -> void:
	caption_label.text = _status if not _status.is_empty() else _caption
	caption_label.visible = not caption_label.text.is_empty()


## Icon in the upper part, title under it, caption and key along the foot.
func _layout() -> void:
	var foot := 0.0
	if caption_label.visible or key_label.visible:
		foot = 16.0
	var title_room := 0.0
	if title_label.visible:
		title_room = 30.0 if size.y >= 96.0 else 16.0
	var icon_box := Rect2(4, 4, size.x - 8, maxf(size.y - 8 - foot - title_room, 8))
	icon_view.position = icon_box.position
	icon_view.size = icon_box.size
	title_label.position = Vector2(3, icon_box.end.y)
	title_label.size = Vector2(size.x - 6, title_room)
	caption_label.position = Vector2(3, size.y - foot - 2)
	caption_label.size = Vector2(size.x - 6 - (18.0 if key_label.visible else 0.0), foot)
	key_label.position = Vector2(size.x - 20, size.y - foot - 2)
	key_label.size = Vector2(18, foot)


func _label(label_name: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = label_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.visible = false
	add_child(label, false, INTERNAL_MODE_BACK)
	return label
