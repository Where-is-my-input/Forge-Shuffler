class_name HandFocus
extends Control
## The battle by the keys or a pad: this control's focus is the hand's (the lifted card is
## its ring), and from it the focus goes to the piles, to your block and to the enemy's
## lines. Left and Right go over the cards, then on to the deck pile at the left end and
## the discard pile at the right one; Confirm plays the lifted card. Up goes to the lines
## whose hover text then shows, Down comes back.

@onready var player: Player = $".."
@onready var hand: HandCards = $"../Cards"
@onready var deck: PileButton = $"../Deck/DeckDraw"
@onready var discard: PileButton = $"../Cemetery/CemeteryDraw"
@onready var block: Label = $"../Block/lblBlock"
@onready var prompt: PromptLine = $"../Prompt"

## Which end of the hand the focus comes in at: -1 from the deck, 1 from the discard pile,
## 0 from elsewhere, on the card it left.
var _from: int = 0
var _keysLed: bool = false
## The frame in which the keys or the pad took over from the mouse with no card up: that
## press only shows one.
var _tookOver: int = -1


func _ready() -> void:
	focus_entered.connect(comeIn)
	focus_exited.connect(leave)
	Controls.deviceChanged.connect(deviceChanged)
	get_viewport().gui_focus_changed.connect(focusMoved)
	_keysLed = Controls.keysLead()
	block.focus_mode = Control.FOCUS_ALL
	block.add_theme_stylebox_override(&"focus", GameTheme.text_ring())


## What the focus can be on in the battle, from the hand on.
func places() -> Array[Control]:
	var all: Array[Control] = [self, discard]
	var enemy: Enemy = player.main.enemies.newest()
	if enemy != null:
		all.append_array([enemy.lbl_trait, enemy.lbl_hit] as Array[Control])
	all.append_array([block, deck] as Array[Control])
	return all


## Links them. Each enemy has its own lines: call it for every new one.
func wire() -> void:
	var enemy: Enemy = player.main.enemies.newest()
	var all: Array[Control] = places()
	for i: int in all.size():
		var place: Control = all[i]
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			WimiFocus.link(place, side, place)
		place.focus_next = place.get_path_to(all[(i + 1) % all.size()])
		place.focus_previous = place.get_path_to(all[i - 1])
	for line: Label in [enemy.lbl_hit, enemy.lbl_trait] as Array[Label]:
		line.focus_mode = Control.FOCUS_ALL
		line.add_theme_stylebox_override(&"focus", GameTheme.text_ring())
		WimiFocus.link(line, SIDE_LEFT, block)
	WimiFocus.link(self, SIDE_LEFT, deck)
	WimiFocus.link(self, SIDE_RIGHT, discard)
	WimiFocus.link(self, SIDE_TOP, enemy.lbl_trait)
	WimiFocus.link(deck, SIDE_RIGHT, self)
	WimiFocus.link(deck, SIDE_TOP, block)
	WimiFocus.link(discard, SIDE_LEFT, self)
	WimiFocus.link(discard, SIDE_TOP, enemy.lbl_trait)
	WimiFocus.link(enemy.lbl_trait, SIDE_TOP, enemy.lbl_hit)
	WimiFocus.link(enemy.lbl_trait, SIDE_BOTTOM, self)
	WimiFocus.link(enemy.lbl_hit, SIDE_BOTTOM, enemy.lbl_trait)
	WimiFocus.link(block, SIDE_RIGHT, enemy.lbl_hit)
	WimiFocus.link(block, SIDE_BOTTOM, self)


## It left the hand: no card is up. (A click moves the focus too, unseen: the card the
## mouse is on stays up.)
func leave() -> void:
	if Controls.keysLead():
		hand.clearPreview()


## The hand got the focus: a card goes up.
func comeIn() -> void:
	hand.pickAgain(_from)
	_from = 0


func focusMoved(to: Control) -> void:
	if to != self:
		_from = -1 if to == deck else 1 if to == discard else 0
	prompt.jobs = PackedStringArray(jobsFor(to))


func jobsFor(focused: Control) -> Array[String]:
	if focused == self:
		return ["select:play", "pause"]
	if focused == deck || focused == discard:
		return ["select:look through", "pause"]
	if focused == player.btn_close:
		return ["back:close"]
	if player.inFront():
		return ["pause"]
	return []


## The mouse took over from the keys, or they from it. The card that was up stays up for
## the one that comes: the keys go on from it, and the mouse lifts what it points at.
func deviceChanged() -> void:
	if _keysLed == Controls.keysLead():
		return
	_keysLed = Controls.keysLead()
	if !_keysLed:
		hand.leaveToMouse()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == player.btn_close:
		focused.grab_focus()
	if !player.inFront():
		return
	if focused != null && !places().has(focused):
		return
	_from = 0
	hand.picked = hand.previewed
	_tookOver = Engine.get_process_frames() if hand.previewed == null else -1
	grab_focus()
	hand.pickAgain()


func _gui_input(event: InputEvent) -> void:
	if _tookOver == Engine.get_process_frames() && Controls.isMove(event):
		_tookOver = -1
		accept_event()
		return
	if event.is_action_pressed(&"ui_accept"):
		accept_event()
		hand.playPicked()
		return
	var step: int = WimiFocus.horizontal_step(event)
	if step != 0 && hand.step(step):
		accept_event()
