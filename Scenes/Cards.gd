class_name HandCards
extends Node
## The hand's card nodes, in the order they were drawn: dealing them, playing
## one, sending them to the discard pile, and which one is lifted to show what
## playing it would do. The nodes go where the model's cards are at once; only
## the pictures take their time, so nothing waits for them.

## Where the hand is in its turn. A card can only be played while it's READY.
enum Phase {
	## Nothing in the hand: played, or not dealt yet.
	WAITING,
	## The cards are on their way from the deck.
	DEALING,
	## Every card has landed, and none has been played.
	READY,
}

## Dealing: each card leaves this long after the one before, and flies this
## long. Three cards take half a second.
const DEAL_STEP: float = 0.12
const DEAL_SECONDS: float = 0.26
## The played card's flight to its target, and the others' to the discard pile.
const PLAY_SECONDS: float = 0.24
const DISCARD_SECONDS: float = 0.24
const DISCARD_STEP: float = 0.05
## How big the played card is when it reaches its target.
const PLAYED_SCALE: float = 0.45

var phase: Phase = Phase.WAITING
## The lifted card, or null.
var previewed: Card = null
## The card the keys or the pad are on, up or not (paused, say). Null: none yet this turn.
var picked: Card = null
## Shows what the card in the air does, once it lands (null: none is).
var _arrival: Callable = Callable()

@onready var cemetery: Cemetery = $"../Cemetery"
@onready var player: Player = $".."
@onready var hand_focus: HandFocus = $"../HandFocus"


## Deals `dealt`, already in the hand, from the deck pile at `from`, the first
## one after `delay` seconds. The hand is READY when the last one lands.
func deal(dealt: Array[Card], from: Vector2, delay: float) -> void:
	phase = Phase.DEALING
	for slot: int in dealt.size():
		var at: Vector2 = player.handPosition(slot)
		dealt[slot].deal(from, at, player.handTilt(slot), delay + DEAL_STEP * slot, DEAL_SECONDS, cardLanded.bind(dealt[slot]))


## A dealt card reached its place: it can be pointed at from now on.
func cardLanded(card: Card) -> void:
	if card.pointed:
		cardPointed(card)
	for other: Card in get_children():
		if other.motion == Card.Motion.DEALT:
			return
	phase = Phase.READY
	pickAgain()


## `played` was played: it flies to `target`, then `arrived` is called; the others
## slide to the discard pile. All of them are in the discard pile already.
func endTurn(played: Card, target: Vector2, arrived: Callable) -> void:
	phase = Phase.WAITING
	_arrival = arrived
	picked = null
	clearPreview()
	player.turn_banner.clear()
	var pile: Vector2 = cemetery.middle()
	var delay: float = 0.0
	for card: Card in get_children():
		card.takeFromHand()
		card.removeParent()
		cemetery.addCard(card)
		if card == played:
			card.flyTo(target, PLAYED_SCALE, PLAY_SECONDS, playedLanded)
		else:
			card.slideTo(pile, delay, DISCARD_SECONDS, cemetery.bump)
			delay += DISCARD_STEP


## The played card reached its target, or was put there early (finishMotion).
func playedLanded() -> void:
	var arrived: Callable = _arrival
	_arrival = Callable()
	if !arrived.is_null():
		arrived.call()


## Every card in the hand goes to the discard pile at once, unseen: the floor
## or the game is over. What a card still in the air did isn't shown any more.
func killCards() -> void:
	phase = Phase.WAITING
	_arrival = Callable()
	picked = null
	clearPreview()
	player.turn_banner.clear()
	player.reshuffle_flight.clear()
	for card: Card in get_children():
		card.takeFromHand()
		card.hideCard()
		card.removeParent()
		cemetery.addCard(card)


## Every card on its way is where it was going, at once: the hand is dealt,
## the played cards are in the discard pile and have done what they do. Something
## opened over the battle, or a test won't wait.
func finishMotion() -> void:
	player.reshuffle_flight.clear()
	for card: Card in get_children():
		card.land()
		phase = Phase.READY
	for card: Card in cemetery.getCards():
		if card.motion != Card.Motion.NONE:
			card.hideCard()
	playedLanded()
	refreshPreview()


## Plays `card`, if it can be played now.
func cardAction(card: Card) -> void:
	if !canPlay(card):
		return
	phase = Phase.WAITING
	clearPreview()
	Global.cardAction.emit(card)


## The one gate for playing a card: the whole hand has been dealt, nothing was
## played from it yet, and nothing is open over the battle.
func canPlay(card: Card) -> bool:
	return phase == Phase.READY && canPreview(card)


## A click landed on `card`. Fanned cards overlap at their corners, where both
## get it: it's for the lifted one, which is in front.
func cardClicked(card: Card) -> void:
	if previewed == null || !previewed.pointed || card == previewed:
		cardAction(card)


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


## Whether `card` is in its place in the hand with nothing open over the
## battle. The rest of the hand may still be on its way.
func canPreview(card: Card) -> bool:
	return card.state > 0 && card.motion == Card.Motion.NONE && card.get_parent() == self && !player.viewingCards && !player.pause_menu.visible


## Something opened or closed over the battle: puts the cards down at once (a
## paused battle would hold them half way) and, if the battle is in front,
## lifts the one the mouse points at, or the keys are on.
func refreshPreview() -> void:
	clearPreview()
	for card: Card in get_children():
		if card.motion == Card.Motion.NONE:
			card.dropLift()
	if Controls.keysLead():
		pickAgain()
	else:
		previewPointed()


## Lifts the card the mouse points at, if any.
func previewPointed() -> void:
	for card: Card in get_children():
		if card.pointed && canPreview(card):
			previewCard(card)
			return


## The mouse came onto `card` or left it. Where two cards overlap, the lifted
## one stays up until the mouse leaves it. While the keys or a pad lead, a mouse at
## rest lifts nothing.
func cardPointed(card: Card) -> void:
	if Controls.keysLead():
		return
	if card.pointed:
		if previewed == null || !previewed.pointed:
			previewCard(card)
	elif card == previewed:
		clearPreview()
		previewPointed()


## The keys or the pad are on the hand: its cards are theirs to lift.
func keysHere() -> bool:
	return Controls.keysLead() && hand_focus.has_focus()


## The hand as it lies on the table, from left to right.
func inOrder() -> Array[Card]:
	var cards: Array[Card] = []
	cards.assign(get_children())
	cards.sort_custom(func(a: Card, b: Card) -> bool: return a.handPlace.x < b.handPlace.x)
	return cards


## Lifts the card the keys were on, or the one in the middle of a new hand, if they are on
## the hand and it's ready. `from` the deck's side (-1) or the discard pile's (1), it's
## the card at that end.
func pickAgain(from: int = 0) -> void:
	if !keysHere() || phase != Phase.READY:
		return
	var cards: Array[Card] = inOrder()
	if from != 0:
		picked = cards[0] if from < 0 else cards[-1]
	elif !cards.has(picked):
		picked = cards[floori(cards.size() / 2.0)]
	previewCard(picked)


## Left (-1) or Right (1): lifts the next card that way. Returns whether the press was
## the hand's: past its last card it isn't, nor with no card in it.
func step(by: int) -> bool:
	if phase == Phase.DEALING:
		return true
	if phase != Phase.READY:
		return false
	var cards: Array[Card] = inOrder()
	var at: int = cards.find(previewed)
	if at < 0:
		pickAgain()
		return true
	if at + by < 0 || at + by >= cards.size():
		return false
	picked = cards[at + by]
	previewCard(picked)
	return true


## Confirm: plays the lifted card. With none up, one goes up.
func playPicked() -> void:
	if previewed == null:
		pickAgain()
	else:
		cardAction(previewed)


## The mouse took over: only a card it points at is up.
func leaveToMouse() -> void:
	picked = null
	clearPreview()
	previewPointed()
