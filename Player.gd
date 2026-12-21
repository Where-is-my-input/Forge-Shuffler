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
@onready var lbl_ore: Label = $oreSprite/lblOre
@onready var lbl_block: Label = $Block/lblBlock
@onready var lbl_damage_taken: Label = $lblDamageTaken
@onready var timer_damage_taken: Timer = $lblDamageTaken/timerDamageTaken
@onready var shield: TextureRect = $Block/Shield
@onready var bleeding_line: HBoxContainer = $Bleeding
@onready var timer_draw_hand: Timer = $timerDrawHand
@onready var lbl_heal: Label = $lblHeal
@onready var lbl_bleed: Label = $Bleeding/lblBleed
@onready var pause_menu: CanvasLayer = $PauseMenu
@onready var hp_chunk: BarChunk = $HP/Chunk
@onready var preview_panel: PanelContainer = $Preview
@onready var lbl_preview_effect: Label = $Preview/Lines/lblEffect
@onready var lbl_preview_buff: Label = $Preview/Lines/lblBuff
@onready var turn_banner: TurnBanner = $TurnBanner

@onready var CentreCardOval: Vector2 = get_viewport_rect().size * Vector2(0.5, 1)
@onready var Hor_rad: float = get_viewport_rect().size.x * 0.65
@onready var Ver_rad: float = get_viewport_rect().size.y * 0.4

var viewingCards: bool = false
var deckCemeteryView: int = 0


func _ready() -> void:
	battle = main.battle
	lbl_heal.visible = false
	pause_menu.visibility_changed.connect(cards.refreshPreview)
	# Paused, the banner would sit under the menu's buttons.
	pause_menu.visibility_changed.connect(turn_banner.clear)
	deck.generateDeck(battle.new_deck(DeckSize))
	Global.setDeck(deck)
	draw(BattleRules.HAND_SIZE)
	view_cards.visible = false
	lbl_damage_taken.visible = false
	updateHUD()


func _process(_delta: float) -> void:
	PauseGame()


## Where the `slot`-th card drawn this turn (0, 1, 2) sits in the hand.
func handPosition(slot: int) -> Vector2:
	var angle: float = deg_to_rad(90) - HAND_ANGLE_STEP + HAND_ANGLE_STEP * slot
	var OvalAngleVector: Vector2 = Vector2(Hor_rad * cos(angle), - Ver_rad * sin(angle))
	return CentreCardOval + OvalAngleVector / 2


## Shows what playing `card` now does (CardPreview): the panel over the lifted
## card, a heal to come on your HP bar, and the enemy's side on its bar. The
## hand decides when (HandCards.previewCard).
func showPreview(card: Card) -> void:
	var preview: CardPreview = CardPreview.new(card.data, battle.player, battle.enemy)
	lbl_preview_effect.text = preview.effect_text
	lbl_preview_buff.text = preview.buff_text
	lbl_preview_buff.visible = preview.buff_text != ""
	preview_panel.visible = true
	placePreview(card.drawnRect())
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


## Moves the discard pile's nodes under the draw pile, as BattleModel.reshuffle() does.
func reshuffle() -> void:
	for child: Card in cemetery.getCards():
		child.removeParent()
		deck.addCard(child)


## Draws `count` cards (BattleModel.draw) and deals their nodes into the hand.
## Your turn starts: the banner says so.
func draw(count: int) -> void:
	var drawn: Dictionary = battle.draw(count)
	if drawn["reshuffled"]:
		reshuffle()
	var drawn_cards: Array[CardData] = drawn["cards"]
	for slot: int in drawn_cards.size():
		var newCard: Card = deck.cardFor(drawn_cards[slot])
		newCard.addToHand(handPosition(slot))
		newCard.removeParent()
		cards.add_child(newCard)
	turn_banner.announce()


## Your HP, block, bleeding and ore, in words from the model.
func updateHUD() -> void:
	var state: PlayerState = battle.player
	hp.max_value = state.max_hp
	hp.value = state.hp
	# The killing hit or bleed can leave the model below 0.
	hp_label.text = str(maxi(state.hp, 0), "/", state.max_hp)
	lbl_ore.text = str("x", battle.stock.ores)
	lbl_block.text = tr("Block %d/%d") % [state.block, state.max_block]
	var block_hint: String = tr("Each hit uses one. A hit no bigger than your block does almost nothing; a bigger one is halved.")
	shield.tooltip_text = block_hint
	lbl_block.tooltip_text = block_hint
	var turns: int = BattleRules.bleed_turns_left(state)
	bleeding_line.visible = state.bleeding
	lbl_bleed.text = tr_n("Bleeding: −%d HP for %d turn", "Bleeding: −%d HP for %d turns", turns) % [BattleRules.bleed_loss(state), turns]


## A card was played: the hand goes to the discard pile, and a second later
## the bleed tick.
func endTurn() -> void:
	battle.discard_hand()
	cards.endTurn()
	await get_tree().create_timer(1).timeout
	bleed()


func bleed() -> void:
	var tick: Dictionary = battle.bleed_tick()
	if tick["bled"]:
		updateHUD()
	if tick["dead"]:
		gameOver()


## Shows and plays the enemy's hit (BattleRules.preview_hit's keys). Returns
## whether it took HP, which shakes the screen.
func showHit(hit: Dictionary) -> bool:
	var damage: int = hit["damage"]
	if hit["blocked"]:
		if !hit["breaks_block"]:
			Sfx.play(BattleSounds.BLOCK)
		if hit["block_emptied"]:
			Sfx.play(BattleSounds.BLOCK_BREAK)
	if hit["block_broken"]:
		Sfx.play(BattleSounds.BLOCK_BREAK)
	if damage > 0:
		Sfx.play(BattleSounds.HURT)
		lbl_damage_taken.visible = true
		lbl_damage_taken.text = str("-", damage)
		timer_damage_taken.start(3)
	elif !hit["blocked"]:
		lbl_damage_taken.visible = true
		if hit["miss"]:
			lbl_damage_taken.text = str("miss")
			Sfx.play(BattleSounds.MISS)
		timer_damage_taken.start(3)
	updateHUD()
	if hit["dead"]:
		gameOver()
	return damage > 0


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


## A Heal card: the "+N" it gives (before the max HP cap).
func showHeal(played: Dictionary) -> void:
	Sfx.play(BattleSounds.HEAL)
	var heal: int = played["heal"]
	if heal > 0:
		lbl_heal.text = str("+", heal)
		lbl_heal.visible = true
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
	timer_damage_taken.timeout.emit()
	for c: Card in cemetery.getCards():
		c.removeParent()
		deck.addCard(c)


func viewCards(pile: Array[Card]) -> void:
	if viewingCards:
		viewingCards = false
		view_cards.visible = false
		for c: Card in pile:
			c.hideCard()
		cards.refreshPreview()
		return
	viewingCards = true
	cards.clearPreview()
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


func _on_timer_timeout() -> void:
	lbl_heal.visible = false
	lbl_damage_taken.visible = false


func PauseGame() -> void:
	if Input.is_action_just_pressed("Pause_Exit") && !pause_menu.visible:
		Engine.time_scale = 0
		pause_menu.visible = true


func _on_timer_draw_hand_timeout() -> void:
	draw(BattleRules.HAND_SIZE)
