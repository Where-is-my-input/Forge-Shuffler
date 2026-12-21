class_name HandCards
extends Node
## The hand's card nodes, in the order they were drawn, and which one is
## lifted to show what playing it would do.

## The lifted card, or null.
var previewed: Card = null

@onready var cemetery: Cemetery = $"../Cemetery"
@onready var player: Player = $".."


func endTurn() -> void:
	killCards()


## Every card in the hand goes to the discard pile.
func killCards() -> void:
	clearPreview()
	player.turn_banner.clear()
	for n: Card in get_children():
		n.removeFromPlay()
		n.removeParent()
		cemetery.addCard(n)


func cardAction(card: Card) -> void:
	if !player.viewingCards:
		clearPreview()
		Global.cardAction.emit(card)


## Lifts `card` and shows what playing it now does; the card lifted before
## goes back down. Nothing is lifted when `card` can't be played now. The
## mouse calls it by pointing; it needs no mouse.
func previewCard(card: Card) -> void:
	if card == previewed:
		return
	clearPreview()
	if !canPreview(card):
		return
	previewed = card
	card.setLifted(true)
	player.showPreview(card)


func clearPreview() -> void:
	if previewed == null:
		return
	previewed.setLifted(false)
	previewed = null
	player.hidePreview()


## Whether `card` is in the hand with nothing open over the battle.
func canPreview(card: Card) -> bool:
	return card.state > 0 && card.get_parent() == self && !player.viewingCards && !player.pause_menu.visible


## Something opened or closed over the battle: puts the card down and, if the
## battle is in front, lifts the one the mouse points at.
func refreshPreview() -> void:
	clearPreview()
	for card: Card in get_children():
		if card.pointed:
			previewCard(card)
			return


## The mouse came onto `card` or left it.
func cardPointed(card: Card) -> void:
	if card.pointed:
		previewCard(card)
	elif card == previewed:
		clearPreview()
