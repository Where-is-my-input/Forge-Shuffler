class_name BattleModel
extends RefCounted
## One battle scene's run: the player, the current enemy, the deck's three
## piles, the floor and the record, stepped with BattleRules and one seeded
## RandomNumberGenerator. Scenes/main.gd owns one and its children play back
## what each step returns; tests drive one directly to replay a fight.
##
## The jam build's order of steps (and of random draws), with its timings:
## - The battle opens: new_deck(), draw(), new_enemy().
## - A turn: play_card() and discard_hand(); 1 s later bleed_tick() and, if
##   you both live (enemy_can_hit()), enemy_turn(); 2 s after that, draw().
## - The enemy dies: 1 s later bleed_tick() and, if you live, end_floor(); 2 s
##   after that the forge (upgrade(), buff_up(), regenerate()); Continue:
##   new_enemy(), then draw().
## - You die, even if the enemy did too: game_over(); 5 s later the Game Over panel. Restart:
##   prepare_restart(), end_floor(), new_enemy(), revive_player(); 2 s later
##   draw().

## Every roll of the run comes from here.
var rng: RandomNumberGenerator
## The forge's ores (shared across battle scenes: see Global.stock).
var stock: OreStock
var player: PlayerState = PlayerState.new()
## The current floor's enemy.
var enemy: EnemyData = EnemyData.new()
## The floor being fought, from 0.
var current_floor: int = 0
## The best floor reached in this battle scene: Restart keeps it, the main
## menu loses it.
var record: int = 0
## The record as this run began: what it has to beat. A run is from Play or Restart
## to Game Over.
var record_before: int = 0
## Cards to draw from. Drawing takes a random one; the order is kept otherwise.
var draw_pile: Array[CardData] = []
## This turn's cards, in the order they were drawn.
var hand: Array[CardData] = []
## Played turns' cards, in the order they were discarded.
var discard_pile: Array[CardData] = []


func _init(random: RandomNumberGenerator = null, ore_stock: OreStock = null) -> void:
	rng = random if random != null else RandomNumberGenerator.new()
	stock = ore_stock if ore_stock != null else OreStock.new()


## Rolls a new deck of `size` cards onto the draw pile, and returns them.
func new_deck(size: int = BattleRules.DECK_SIZE) -> Array[CardData]:
	var cards: Array[CardData] = []
	for index: int in size:
		cards.append(BattleRules.roll_card(rng))
	draw_pile.append_array(cards)
	return cards


## Draws `count` cards into the hand, each from a random place in the draw
## pile. If the draw pile is empty the discard pile goes back into it first
## (checked once per draw, as in the jam build). Returns "reshuffled" (bool)
## and "cards" (Array[CardData], in the order drawn).
func draw(count: int = BattleRules.HAND_SIZE) -> Dictionary:
	var reshuffled: bool = draw_pile.is_empty()
	if reshuffled:
		reshuffle()
	var drawn: Array[CardData] = []
	for index: int in count:
		var card: CardData = draw_pile.pop_at(BattleRules.roll_draw_index(rng, draw_pile.size()))
		hand.append(card)
		drawn.append(card)
	return {"reshuffled": reshuffled, "cards": drawn}


## The hand goes to the discard pile (after each card played).
func discard_hand() -> void:
	discard_pile.append_array(hand)
	hand.clear()


## The discard pile goes back under the draw pile, in order.
func reshuffle() -> void:
	draw_pile.append_array(discard_pile)
	discard_pile.clear()


## Every card back into the draw pile: the hand, then the discard pile.
func gather_cards() -> void:
	discard_hand()
	reshuffle()


## Rolls the enemy of the current floor.
func new_enemy() -> EnemyData:
	enemy = BattleRules.roll_enemy(rng, current_floor)
	return enemy


## What playing `card` would do now (BattleRules.preview_card).
func preview_card(card: CardData) -> Dictionary:
	return BattleRules.preview_card(card, player, enemy)


## Plays `card` (BattleRules.play_card). It stays in the hand until discard_hand().
func play_card(card: CardData) -> Dictionary:
	return BattleRules.play_card(card, player, enemy)


## What the enemy's next hit can roll, lowest and highest.
func enemy_hit_range() -> Vector2i:
	return BattleRules.enemy_hit_range(enemy)


## The enemy's kind and trait (BattleRules.enemy_trait).
func enemy_trait() -> Dictionary:
	return BattleRules.enemy_trait(enemy)


## Whether the enemy gets to hit back: not once either of you is dead.
func enemy_can_hit() -> bool:
	return enemy.hp > 0 and player.hp > 0


## The enemy rolls its hit and it lands (BattleRules.resolve_enemy_hit).
func enemy_turn() -> Dictionary:
	var roll: int = BattleRules.roll_enemy_hit(rng, enemy)
	return BattleRules.resolve_enemy_hit(player, enemy, roll)


## The bleed tick after a card (BattleRules.apply_bleed).
func bleed_tick() -> Dictionary:
	return BattleRules.apply_bleed(player)


## The floor is over: cards back to the draw pile, the next floor, its ores
## and the record. Returns "floor" (the new one), "ore", "regenerate_ore" and
## "buff_ore" (what it gave; FloorReward words them) and "record".
func end_floor() -> Dictionary:
	gather_cards()
	current_floor += 1
	var ore: int = BattleRules.roll_ore_reward(rng, current_floor)
	var special_ore: int = BattleRules.special_ore_reward(current_floor)
	stock.ores += ore
	stock.regenerate_ores += special_ore
	stock.buff_ores += special_ore
	if current_floor > record:
		record = current_floor
	return {
		"floor": current_floor,
		"ore": ore,
		"regenerate_ore": special_ore,
		"buff_ore": special_ore,
		"record": record,
	}


## You died: every card goes back into the draw pile.
func game_over() -> void:
	gather_cards()


## Whether this run went higher than every one before it since Play. Reaching the
## record again is not beating it, and the first run beats it from floor 1 on.
func beat_record() -> bool:
	return record > record_before


## Game Over, Restart: like the jam build, the floor goes back to −1 so the
## end_floor() that follows lands on floor 0 (rolling floor 0's ore: none).
## What the next run has to beat is the record as it is now.
func prepare_restart() -> void:
	record_before = record
	current_floor = -1


## Game Over, Restart: full HP, no block, no bleeding. Max HP, max block, the
## deck and the ore stay.
func revive_player() -> void:
	player.block = 0
	player.bleeding = false
	player.hp = player.max_hp


## Forge: Upgrade `card` (BattleRules.forge_upgrade).
func upgrade(card: CardData) -> Dictionary:
	return BattleRules.forge_upgrade(card, stock)


## Forge: Buff+ on `card` (BattleRules.forge_buff_up).
func buff_up(card: CardData) -> Dictionary:
	return BattleRules.forge_buff_up(card, stock)


## Forge: Regenerate `card` (BattleRules.forge_regenerate).
func regenerate(card: CardData) -> Dictionary:
	return BattleRules.forge_regenerate(card, stock, rng)
