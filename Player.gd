class_name Player
extends Node2D
## The player's side of the battle screen: HP, block, bleeding, ore, the hand
## and the deck and discard piles. The rules and the numbers live in the
## battle scene's BattleModel; this node moves the card nodes the way the model
## moves its cards, and shows and plays what each step returns.

const CardBase: PackedScene = preload("res://Scenes/card.tscn")
## The hand lies on an oval under the bottom centre of the screen: the first
## card drawn at this angle, each next one HAND_ANGLE_STEP further.
const HAND_ANGLE_STEP: float = 0.3
## How much more each card leans than the next, like cards held in a hand.
const HAND_TILT_STEP: float = deg_to_rad(5)
## The battle's first card waits this long: the first frames after loading are
## slow, and would skip its flight.
const OPENING_DELAY: float = 0.15
## After a reshuffle the first card is dealt as the first backs reach the deck.
const RESHUFFLE_DELAY: float = 0.28
## The card preview's distance from the lifted card and from the view's edges.
const PREVIEW_GAP: float = 6.0

var DeckSize: int = BattleRules.DECK_SIZE
## The battle scene's model, set in _ready (the scene makes it first).
var battle: BattleModel

@onready var main: BattleScene = $"../.."
@onready var cards: HandCards = $Cards
@onready var deck: Deck = $Deck
@onready var cemetery: Cemetery = $Cemetery
@onready var hp: ProgressBar = $HP
@onready var view_cards: Node2D = $ViewCards
@onready var hp_label: Label = $HP/hpLabel
@onready var ore_sprite: Sprite2D = $oreSprite
@onready var lbl_ore: Label = $oreSprite/lblOre
@onready var lbl_block: Label = $Block/lblBlock
@onready var shield: TextureRect = $Block/Shield
@onready var drop: TextureRect = $Bleeding/Drop
@onready var bleeding_line: HBoxContainer = $Bleeding
@onready var timer_draw_hand: Timer = $timerDrawHand
@onready var lbl_bleed: Label = $Bleeding/lblBleed
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var hp_chunk: BarChunk = $HP/Chunk
@onready var hp_lag: BarLag = $HP/Lag
@onready var preview_panel: PanelContainer = $Preview
@onready var lbl_preview_effect: Label = $Preview/Lines/lblEffect
@onready var lbl_preview_buff: Label = $Preview/Lines/lblBuff
@onready var turn_banner: TurnBanner = $TurnBanner
@onready var reshuffle_flight: ReshuffleFlight = $ReshuffleFlight
## Where what happens to you pops up: beside your HP bar.
@onready var pops_from: Marker2D = $PopsFrom
@onready var btn_close: Button = $ViewCards/Button
@onready var hand_focus: HandFocus = $HandFocus

@onready var CentreCardOval: Vector2 = get_viewport_rect().size * Vector2(0.5, 1)
@onready var Hor_rad: float = get_viewport_rect().size.x * 0.65
@onready var Ver_rad: float = get_viewport_rect().size.y * 0.4

var viewingCards: bool = false
var deckCemeteryView: int = 0
## Ore you already have (BattleModel) but that is still flying to the counter, which
## leaves it out (FloorClear).
var oreOnItsWay: int = 0:
	set(value):
		oreOnItsWay = value
		showOre()


func _ready() -> void:
	battle = main.battle
	pause_menu.visibility_changed.connect(cards.refreshPreview)
	# Paused, the banner would sit under the menu's buttons.
	pause_menu.visibility_changed.connect(turn_banner.clear)
	pause_menu.visibility_changed.connect(stillView)
	deck.generateDeck(battle.new_deck(DeckSize))
	Global.setDeck(deck)
	draw(BattleRules.HAND_SIZE, OPENING_DELAY)
	view_cards.visible = false
	updateHUD()
	btn_close.add_theme_stylebox_override(&"focus", GameTheme.focus_ring())
	WimiFocus.wire_controls([btn_close] as Array[Control])


## Back (Esc, a pad's B) closes the pile being looked through; Esc with none open, and
## Start, pause. Whatever is open over the battle has had the press before this.
func _unhandled_input(event: InputEvent) -> void:
	if viewingCards && event.is_action_pressed(&"ui_cancel") && !main.game_over_menu.visible:
		closePile()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(Controls.PAUSE) && canPause():
		pauseGame()
		get_viewport().set_input_as_handled()


## The battle is there and nothing is open over it.
func inFront() -> bool:
	return main.game_scene.visible && !viewingCards && !pause_menu.visible && !main.game_over_menu.visible


## The keys and the pad start on the hand.
func takeFocus() -> void:
	Controls.focus(hand_focus)


## The pause menu opened or closed: the view behind it doesn't shake.
func stillView() -> void:
	main.camera.still()


## Where the `slot`-th card drawn this turn (0, 1, 2) sits in the hand.
func handPosition(slot: int) -> Vector2:
	var angle: float = deg_to_rad(90) - HAND_ANGLE_STEP + HAND_ANGLE_STEP * slot
	var OvalAngleVector: Vector2 = Vector2(Hor_rad * cos(angle), - Ver_rad * sin(angle))
	return CentreCardOval + OvalAngleVector / 2


## How that card leans, in radians: the outer ones outwards.
func handTilt(slot: int) -> float:
	return HAND_TILT_STEP * (1 - slot)


## Where playing `card` sends it: the enemy, or you (your HP for a heal, your
## shield for block).
func playTarget(card: Card) -> Vector2:
	match card.data.kind:
		CardData.Kind.HEAL:
			return hp.get_global_rect().get_center()
		CardData.Kind.BLOCK:
			return shield.get_global_rect().get_center()
	return main.enemies.middle()


## Shows what playing `card` now does (CardPreview): the panel over the lifted
## card, a heal to come on your HP bar, and the enemy's side on its bar. The
## hand decides when (HandCards.previewCard).
func showPreview(card: Card) -> void:
	var preview: CardPreview = CardPreview.new(card.data, battle.player, battle.enemy)
	lbl_preview_effect.text = preview.effect_text
	lbl_preview_buff.text = preview.buff_text
	lbl_preview_buff.visible = preview.buff_text != ""
	preview_panel.visible = true
	placePreview(card.liftedRect())
	var state: PlayerState = battle.player
	var hp_after: int = preview.info["hp_after"]
	if hp_after > state.hp:
		# A +MaxHP buff raises the max first: the bar takes that scale already.
		hp.max_value = preview.info["max_hp_after"]
		hp_chunk.showRange(state.hp, hp_after)
	main.enemies.showPreview(preview.info)


## Centres the panel over `card_rect`, inside the view.
func placePreview(card_rect: Rect2) -> void:
	preview_panel.reset_size()
	var panel_size: Vector2 = preview_panel.size
	var room: Vector2 = get_viewport_rect().size - panel_size - Vector2(PREVIEW_GAP, PREVIEW_GAP)
	var at: Vector2 = Vector2(card_rect.get_center().x - panel_size.x / 2.0, card_rect.position.y - PREVIEW_GAP - panel_size.y)
	preview_panel.global_position = at.clamp(Vector2(PREVIEW_GAP, PREVIEW_GAP), room).round()


func hidePreview() -> void:
	preview_panel.visible = false
	hp_chunk.clear()
	hp.max_value = battle.player.max_hp
	main.enemies.hidePreview()


func createCard() -> void:
	var newCard: Card = CardBase.instantiate() as Card
	cards.add_child(newCard)


## Moves the discard pile's nodes under the draw pile, as BattleModel.reshuffle()
## does. None stays drawn, on its way or in the open viewer.
func reshuffle() -> void:
	for child: Card in cemetery.getCards():
		child.hideCard()
		child.removeParent()
		deck.addCard(child)


## Draws `count` cards (BattleModel.draw) and deals their nodes into the hand,
## the first one after `delay` seconds. After a reshuffle, card backs fly to the
## deck first. Your turn starts: the banner says so.
func draw(count: int, delay: float = 0.0) -> void:
	var drawn: Dictionary = battle.draw(count)
	if drawn["reshuffled"]:
		reshuffle()
		reshuffle_flight.fly(cemetery.middle(), deck.middle(), deck.bump)
		Sfx.play(BattleSounds.SHUFFLE)
		delay += RESHUFFLE_DELAY
	var drawn_cards: Array[CardData] = drawn["cards"]
	var dealt: Array[Card] = []
	for drawn_card: CardData in drawn_cards:
		var newCard: Card = deck.cardFor(drawn_card)
		newCard.removeParent()
		cards.add_child(newCard)
		dealt.append(newCard)
	cards.deal(dealt, deck.middle(), delay)
	turn_banner.announce()


## Your HP, block, bleeding and ore, in words from the model.
func updateHUD() -> void:
	var state: PlayerState = battle.player
	hp.max_value = state.max_hp
	hp.value = state.hp
	# The killing hit or bleed can leave the model below 0.
	hp_label.text = str(maxi(state.hp, 0), "/", state.max_hp)
	showOre()
	lbl_block.text = tr("Block %d/%d") % [state.block, state.max_block]
	var block_hint: String = tr("Each hit uses one. A hit no bigger than your block does almost nothing; a bigger one is halved.")
	shield.tooltip_text = block_hint
	lbl_block.tooltip_text = block_hint
	var turns: int = BattleRules.bleed_turns_left(state)
	bleeding_line.visible = state.bleeding
	lbl_bleed.text = tr_n("Bleeding: −%d HP for %d turn", "Bleeding: −%d HP for %d turns", turns) % [BattleRules.bleed_loss(state), turns]


## The ore that has reached the counter.
func showOre() -> void:
	lbl_ore.text = str("x", battle.stock.ores - oreOnItsWay)


## `played` was played: it flies to its target, then `arrived` is called, and the
## hand goes to the discard pile; a second later the bleed tick.
func endTurn(played: Card, arrived: Callable) -> void:
	battle.discard_hand()
	Sfx.play(BattleSounds.CARD_PLAY)
	cards.endTurn(played, playTarget(played), arrived)
	await get_tree().create_timer(BattleScene.HIT_SECONDS).timeout
	bleed()


func bleed() -> void:
	var tick: Dictionary = battle.bleed_tick()
	if tick["bled"]:
		var loss: int = tick["hp_loss"]
		pop(tr("−%d") % loss, HitPops.BLEED_COLOR, sizeFor(loss))
		showLoss()
		main.effects.bleedTick()
	if tick["dead"]:
		gameOver()


## Shows and plays the enemy's hit (BattleRules.preview_hit's keys): what your
## block did, or the miss, and under it the HP you lost. Returns whether you
## lost any, which shakes the view.
func showHit(hit: Dictionary) -> bool:
	var damage: int = hit["damage"]
	if hit["miss"]:
		pop(tr("Miss"), HitPops.MISS_COLOR)
		Sfx.play(BattleSounds.MISS)
	elif hit["block_broken"]:
		pop(tr("Block broken"), HitPops.BLOCK_COLOR)
	elif hit["blocked"]:
		pop(tr("Blocked"), HitPops.BLOCK_COLOR)
	if hit["blocked"]:
		if !hit["breaks_block"]:
			Sfx.play(BattleSounds.BLOCK)
		if hit["block_emptied"]:
			Sfx.play(BattleSounds.BLOCK_BREAK)
	if hit["block_broken"]:
		Sfx.play(BattleSounds.BLOCK_BREAK)
	if damage > 0:
		pop(tr("−%d") % damage, HitPops.DAMAGE_COLOR, sizeFor(damage))
		Sfx.play(BattleSounds.HURT)
	showLoss()
	if hit["dead"]:
		gameOver()
	return damage > 0


## Your numbers after a hit or a bleed tick, and on your HP bar what it took.
func showLoss() -> void:
	var shown: float = hp.value
	updateHUD()
	hp_lag.fallFrom(shown)


## Pops `words` beside your HP bar.
func pop(words: String, color: Color, font_size: int = HitPops.WORD_SIZE) -> void:
	main.pops.pop(words, pops_from.global_position, color, font_size, true)


func sizeFor(amount: int) -> int:
	return HitPops.sizeFor(amount, battle.player.max_hp)


## Shows a played card's buff (BattleRules.preview_card's keys), before the
## card's own effect.
func showCardBuff(played: Dictionary) -> void:
	if !played["buff_active"]:
		return
	match played["buff"]:
		CardData.Buff.BLOCK:
			showBlock()
		CardData.Buff.MAX_HP:
			updateHUD()
		CardData.Buff.BLEED:
			updateHUD()


## Block or max block went up.
func showBlock() -> void:
	Sfx.play(BattleSounds.BLOCK)
	updateHUD()


## A Block card gave this much ("+0": you were at the max).
func popBlock(played: Dictionary) -> void:
	var gained: int = played["block_gain"]
	pop(tr("Block +%d") % gained, HitPops.BLOCK_COLOR)


## A Heal card (BattleRules.preview_card's keys): the HP you gained ("+0": you
## were at the max).
func showHeal(played: Dictionary) -> void:
	Sfx.play(BattleSounds.HEAL)
	var gained: int = played["heal_gained"]
	pop(tr("+%d") % gained, HitPops.HEAL_COLOR, sizeFor(gained))
	updateHUD()


## Game Over, Restart: full HP, no block, no bleeding; the hand in 2 s.
func restart() -> void:
	startTurn()
	battle.revive_player()
	updateHUD()


func startTurn() -> void:
	timer_draw_hand.start(2)


## The floor is over: every card node back into the draw pile (the model
## gathered its cards in BattleModel.end_floor).
func endFloor() -> void:
	cards.killCards()
	reshuffle()


func viewCards(pile: Array[Card]) -> void:
	if viewingCards:
		closePile()
		return
	viewingCards = true
	# No card is left half way under the viewer, or taken from it in flight.
	cards.finishMotion()
	view_cards.visible = true
	var initialX: int = 100
	var at: Vector2 = Vector2(initialX, 150)
	var offset: Vector2 = Vector2(120, 180)
	var viewportSize: Vector2i = (get_viewport() as Window).content_scale_size
	#var viewportSize = get_viewport_rect().size also works
	for c: Card in pile:
		c.view(at)
		at.x += offset.x
		if at.x >= viewportSize.x:
			at.x = initialX
			at.y += offset.y
	Controls.focus(btn_close)


## The pile being looked through is put away, if there is one.
func closePile() -> void:
	if !viewingCards:
		return
	var was_on_it: bool = btn_close.has_focus()
	viewingCards = false
	view_cards.visible = false
	for c: Card in deck.getCards() + cemetery.getCards():
		c.hideCard()
	cards.refreshPreview()
	if was_on_it:
		Controls.focus(cemetery.picture if deckCemeteryView == 1 else deck.picture)


func _on_button_pressed() -> void:
	if deckCemeteryView == 1:
		viewCards(cemetery.getCards())
	else:
		viewCards(deck.getCards())


## You died: every card back into the draw pile, and the 5 s Game Over timer.
func gameOver() -> void:
	battle.game_over()
	cards.killCards()
	reshuffle()
	Global.gameOver.emit()


func getDeckCards() -> Array[Card]:
	return deck.getCards()


func hideCards() -> void:
	deck.hideCards()


## Not once the Game Over panel is up: there is nothing left to pause.
func canPause() -> bool:
	return !pause_menu.visible && !main.game_over_menu.visible


func pauseGame() -> void:
	Engine.time_scale = 0
	pause_menu.visible = true


func _on_timer_draw_hand_timeout() -> void:
	draw(BattleRules.HAND_SIZE)
