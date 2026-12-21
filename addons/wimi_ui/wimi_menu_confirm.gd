class_name WimiMenuConfirm
extends Control
## "Are you sure?" as an overlay over the whole screen: a dimmed backdrop that
## takes every click, and a card with the question, a line of detail and two
## buttons - the safe one (focused, and what Back picks) and the one that
## acts.
##
##   WimiMenuConfirm.ask(self, "Delete \"%s\"?" % slot_name,
##       "Its save and its backup are removed for good.", "Delete",
##       _delete_slot.bind(slot), "Keep it")
##
## Left / Right move between the two buttons; Up / Down stay put. Back (Esc, a
## pad's B) is the safe choice. While it is up, the menu under it gets neither
## Back nor the launch, page or clear buttons (unless block_launch is false).
## Either way it closes first -
## freed, the focus back where it was - and then calls the callback, so the
## callback may push, pop or ask again. The buttons are named SafeButton and
## ActButton, the labels Question and Detail.

## Emitted as it closes: true when the act button was chosen.
signal decided(acted: bool)

## The backdrop's colour.
const BACKDROP := Color(0.0, 0.0, 0.0, 0.6)
## The card's least width.
const CARD_WIDTH := 560.0

## Swallow the launch button while asking. Turn off when the host handles it
## itself, for example to close both a pause screen and its question.
var block_launch: bool = true

var safe_button: Button = null
var act_button: Button = null
var _on_act: Callable = Callable()
var _on_safe: Callable = Callable()
var _opener: Control = null
var _done: bool = false
var _column: VBoxContainer = null
var _hints: Label = null
var _hint_kind: WimiMenuKeys.Kind = WimiMenuKeys.Kind.KEYBOARD


## Puts the question up over the screen `host` is on (the overlay goes on the
## topmost Control above it, last, covering the viewport) and returns it.
## `on_act` is called when the act button is chosen, `on_safe` (optional)
## when the safe one is or Back is pressed. `danger` gives the act button the
## DangerButton look. Texts are translated.
static func ask(host: Control, question: String, detail: String, act_text: String, on_act: Callable,
		safe_text: String = "Cancel", danger: bool = true, on_safe: Callable = Callable()) -> WimiMenuConfirm:
	var overlay := WimiMenuConfirm.new()
	overlay._on_act = on_act
	overlay._on_safe = on_safe
	overlay._opener = host.get_viewport().gui_get_focus_owner() if host.is_inside_tree() else null
	overlay._build(question, detail, act_text, safe_text, danger)
	var top: Control = host
	while top.get_parent() is Control:
		top = top.get_parent() as Control
	top.add_child(overlay)
	overlay._fit()
	WimiMenuNav.focus(overlay.safe_button)
	return overlay


## Chooses for the player: `act` true is the act button.
func choose(act: bool) -> void:
	if _done:
		return
	_done = true
	var callback := _on_act if act else _on_safe
	visible = false
	queue_free()
	_refocus()
	decided.emit(act)
	if callback.is_valid():
		callback.call()


## Takes the question down unanswered - neither callback called: what it
## asked about has gone. The focus goes back where it was.
func dismiss() -> void:
	if _done:
		return
	_done = true
	visible = false
	queue_free()
	_refocus()


## A line under the buttons saying which buttons answer, for the device in
## hand, following the device as it changes: for a question that comes up by
## itself, met with whatever is in the player's hands.
func show_hints() -> void:
	if _hints == null:
		_hints = Label.new()
		_hints.name = "Hints"
		_hints.theme_type_variation = &"HelpLabel"
		_hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hints.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_column.add_child(_hints)
	_refresh_hints()


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)


func _input(event: InputEvent) -> void:
	if _done or not is_visible_in_tree():
		return
	if _hints != null:
		var now := WimiMenuKeys.device_kind(event)
		if now != WimiMenuKeys.Kind.NONE and now != _hint_kind:
			_hint_kind = now
			_refresh_hints()
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		choose(false)
	elif (block_launch and WimiMenuKeys.is_launch(event)) or WimiMenuKeys.page_step(event) != 0 or WimiMenuKeys.is_secondary(event) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_XBUTTON1):
		get_viewport().set_input_as_handled()


func _refocus() -> void:
	if _opener != null and is_instance_valid(_opener) and _opener.is_visible_in_tree():
		WimiMenuNav.focus(_opener)


func _refresh_hints() -> void:
	if _hints != null:
		_hints.text = WimiMenuKeys.hint_text(_hint_kind, PackedStringArray(["select", "back"]))


func _build(question: String, detail: String, act_text: String, safe_text: String, danger: bool) -> void:
	name = "WimiMenuConfirm"
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = BACKDROP
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := PanelContainer.new()
	card.name = "Card"
	card.theme_type_variation = &"CardPanel"
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 16)
	card.add_child(column)
	_column = column
	var title := Label.new()
	title.name = "Question"
	title.theme_type_variation = &"HeadingLabel"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.text = question
	column.add_child(title)
	var body := Label.new()
	body.name = "Detail"
	body.theme_type_variation = &"MutedLabel"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.text = detail
	body.visible = not detail.is_empty()
	column.add_child(body)
	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.add_theme_constant_override(&"separation", 20)
	column.add_child(buttons)
	safe_button = _button(buttons, "SafeButton", safe_text, &"")
	act_button = _button(buttons, "ActButton", act_text, &"DangerButton" if danger else &"")
	safe_button.pressed.connect(choose.bind(false))
	act_button.pressed.connect(choose.bind(true))
	# The two buttons lead to each other and nowhere else.
	for pair: Array in [[safe_button, act_button], [act_button, safe_button]]:
		var from: Button = pair[0]
		var to: Button = pair[1]
		var other := from.get_path_to(to)
		from.focus_neighbor_left = other
		from.focus_neighbor_right = other
		from.focus_next = other
		from.focus_previous = other
		from.focus_neighbor_top = NodePath(".")
		from.focus_neighbor_bottom = NodePath(".")


## Covers the whole viewport: top_level, so a Container host never lays it
## out, and above everything the host draws.
func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	z_index = 100


static func _button(parent: Control, button_name: String, text: String, type: StringName) -> Button:
	var button := WimiFitButton.new()
	button.name = button_name
	button.text = text
	button.theme_type_variation = type
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button
