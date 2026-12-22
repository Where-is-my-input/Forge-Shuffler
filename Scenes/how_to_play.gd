class_name HowToPlay
extends CanvasLayer
## The How to play page: one screen over the menu that opened it (the main menu
## or the pause menu), which stays as it was underneath. Its rules are the ones
## in docs/how-it-plays.md. Nothing on it needs the game's clock, so it works
## over a paused battle. Esc, a pad's B and Android's Back press its Back button
## (the WimiBackNavigation node), and Start closes it too.

## The power on the four example cards.
const EXAMPLE_POWER: int = 5

## The button that opened the page: it gets the focus back.
var _opener: Control = null

@onready var page: Control = $Page
@onready var lbl_turn: Label = $Page/Margin/Rows/Loop/Lines/lblTurn
@onready var btn_back: Button = $Page/Margin/Rows/BackButton
@onready var back_navigation: WimiBackNavigation = $BackNavigation


func _ready() -> void:
	visible = false
	page.theme = GameTheme.get_theme()
	back_navigation.screen = self
	lbl_turn.text = tr("1. Each turn you draw %d cards and play 1. Then the whole hand is discarded.") % BattleRules.HAND_SIZE
	_show_card($Page/Margin/Rows/Cards/Attack/Row/Place as Control, CardData.Kind.ATTACK)
	_show_card($Page/Margin/Rows/Cards/Magic/Row/Place as Control, CardData.Kind.MAGIC)
	_show_card($Page/Margin/Rows/Cards/Heal/Row/Place as Control, CardData.Kind.HEAL)
	_show_card($Page/Margin/Rows/Cards/Block/Row/Place as Control, CardData.Kind.BLOCK)
	# Back is the page's only button: the arrows and Tab stay on it instead of
	# reaching the menu underneath.
	WimiFocus.wire_controls([btn_back] as Array[Control])
	Controls.addFocus(page, false).controls = [btn_back]


## Opens the page over the menu `opener` is in.
func open(opener: Control) -> void:
	_opener = opener
	visible = true
	Controls.focus(btn_back)


func close() -> void:
	visible = false
	if WimiFocus.can_focus(_opener):
		Controls.focus(_opener)


## A real card of `kind`, as it looks in the hand, in the middle of `place`.
func _show_card(place: Control, kind: CardData.Kind) -> void:
	var card: Card = Deck.CardBase.instantiate() as Card
	card.data.kind = kind
	card.data.power = EXAMPLE_POWER
	card.position = place.custom_minimum_size / 2.0
	place.add_child(card)
	card.updateHUD()


## Start, a pad's pause button: the menu under the page doesn't get it.
func _unhandled_input(event: InputEvent) -> void:
	if visible && event.is_action_pressed(Controls.PAUSE):
		get_viewport().set_input_as_handled()
		close()


func _on_back_button_pressed() -> void:
	close()
