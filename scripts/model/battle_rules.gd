class_name BattleRules
extends RefCounted
## Every rule of a Forge Shuffler battle, as static functions over plain data
## (CardData, EnemyData, PlayerState, OreStock). docs/how-it-plays.md says the
## same in words. No nodes, no scenes, no autoloads.
##
## Three kinds of function:
## - Reads: preview_*, *_range, enemy_trait, next_buff_level and the small
##   helpers. They change nothing and draw no random numbers, so the screen can
##   ask them every frame.
## - Rolls: roll_*. They draw from the RandomNumberGenerator they are given, in
##   the order and with the ranges the jam build used, so a seed replays a run.
## - Actions: play_card, resolve_enemy_hit, apply_bleed, upgrade_card,
##   buff_up_card and forge_*. They change the data they are given and return
##   what happened: the same Dictionary the matching preview returns, so what
##   the screen promised is what happens.
##
## Numbers follow the jam build exactly, rounding included: multiplied amounts
## are rounded down (floori), whole-number halves round down.

## What each enemy kind does besides hitting, in EnemyData.Kind order.
enum Trait { STEALS_HEALING, MAGIC_WEAKNESS, BLEED, BLOCK_BREAK }

## Cards in a new deck.
const DECK_SIZE: int = 15
## Cards drawn each turn.
const HAND_SIZE: int = 3
## A new card rolls 1..this first; its power then rolls between half that and it.
const CARD_ROLL_MAX: int = 10
## Variants per enemy kind.
const ENEMY_VARIANTS: int = 3

## An enemy's hit rolls attack + x .. attack + y, by EnemyData.Kind.
const HIT_OFFSETS: Array[Vector2i] = [Vector2i(-2, 7), Vector2i(-2, 1), Vector2i(-5, 5), Vector2i(-3, 3)]
## Chupa-Cu, by variant: the share of a heal you keep, in percent. It heals the rest.
const HEAL_KEPT: Array[int] = [70, 50, 20]
## Greato Doggo, by variant: magic damage is multiplied by this.
const MAGIC_WEAKNESS: Array[float] = [1.5, 2.0, 2.5]
## Samara, by variant: a hit above attack + this makes you bleed.
const BLEED_OFFSETS: Array[int] = [2, 0, -2]
## Orc, by variant: a hit above attack + this breaks your block.
const BLOCK_BREAK_OFFSETS: Array[int] = [2, 0, -5]

## Share of a hit you still take when your block covers it, and after a block break.
const BLOCKED_HIT_FACTOR: float = 0.1
## Share of a hit you take when you have some block, but less than the hit.
const HALF_BLOCK_FACTOR: float = 0.5
## Each bleed tick takes this share of max HP.
const BLEED_TICK_FACTOR: float = 0.1
## A bleeding hit makes you bleed for (damage taken) / this turns.
const BLEED_TURN_DIVISOR: int = 3

## Upgrade costs this much ore.
const UPGRADE_PRICE: int = 1
## Buff+ costs this much buff ore.
const BUFF_UP_PRICE: int = 1
## Regenerate costs this much regenerate ore.
const REGENERATE_PRICE: int = 1

## Every floor you reach whose number is a multiple of this also gives
## SPECIAL_ORE_REWARD regenerate ore and as much buff ore.
const SPECIAL_ORE_FLOORS: int = 3
const SPECIAL_ORE_REWARD: int = 1


## a / b on whole numbers, rounding toward zero like the jam build's int division.
static func int_div(a: int, b: int) -> int:
	@warning_ignore("integer_division")
	return a / b


# --- Cards -------------------------------------------------------------------

## Rolls a new card (the deck when a battle opens, and Regenerate): a roll of
## 1..CARD_ROLL_MAX, then roll_card_from(). Pass `card` to reroll it in place.
static func roll_card(rng: RandomNumberGenerator, card: CardData = null) -> CardData:
	return roll_card_from(rng, rng.randi() % CARD_ROLL_MAX + 1, card)


## Rolls kind, power (card_power_range: roll / 2 .. roll, 0 counts as 1), buff
## and level threshold (power + 1 .. 2 × power + 1), in that order. Level back
## to 1, buff off. Pass `card` to reroll it in place.
static func roll_card_from(rng: RandomNumberGenerator, roll: int, card: CardData = null) -> CardData:
	var rolled: CardData = card if card != null else CardData.new()
	var kind: int = rng.randi_range(0, CardData.Kind.size() - 1)
	var power_range: Vector2i = card_power_range(roll)
	var power: int = rng.randi_range(power_range.x, power_range.y)
	if power == 0:
		power = 1
	rolled.kind = kind as CardData.Kind
	rolled.power = power
	rolled.buff = rng.randi_range(0, CardData.Buff.size() - 1) as CardData.Buff
	rolled.level_threshold = rng.randi_range(power, power * 2) + 1
	rolled.buff_active = false
	rolled.buff_level = 0
	rolled.level = 1
	return rolled


## The power a card with this roll gets: roll / 2 .. roll, where a 0 counts as 1.
static func card_power_range(roll: int) -> Vector2i:
	return Vector2i(int_div(roll, 2), roll)


## Which card of a draw pile of `pile_size` cards is drawn next (an index).
static func roll_draw_index(rng: RandomNumberGenerator, pile_size: int) -> int:
	return rng.randi() % pile_size


## What playing `card` now would do, without doing it. The card's buff acts
## first, then the card. Keys:
## - "kind", "power": the card's.
## - "buff_active", "buff", "buff_level": the card's buff, and whether it acts.
## - "max_block_gain", "max_hp_gain": what a +Block or +MaxHP buff adds.
## - "bleed_turns_removed": what a −Bleed buff takes off; "stops_bleeding" if
##   that ends your bleeding.
## - "enemy_damage": what an Attack or Magic card takes off the enemy (Magic
##   after "magic_multiplier"); "enemy_dies" if that kills it.
## - "heal": what a Heal card gives you before the max HP cap ("+N" on screen),
##   "heal_gained" after it, "heal_wasted" the rest.
## - "heal_stolen": the part of a Heal a Chupa-Cu takes for itself ("+N" over
##   it), "enemy_heal_gained" after its max HP cap.
## - "block_gain": the block a Block card adds, "block_wasted" what max block
##   cuts off.
## - "hp_after", "max_hp_after", "block_after", "max_block_after",
##   "bleeding_after", "bleeding_turns_after": you, after the card.
## - "enemy_hp_after": the enemy, after the card.
## - "bleed_after": the HP the bleed tick after this card will take (0 if you
##   won't be bleeding).
static func preview_card(card: CardData, player: PlayerState, enemy: EnemyData) -> Dictionary:
	var max_hp: int = player.max_hp
	var max_block: int = player.max_block
	var bleeding: bool = player.bleeding
	var bleeding_turns: int = player.bleeding_turns
	var bleed_turns_removed: int = 0
	if card.buff_active:
		match card.buff:
			CardData.Buff.BLOCK:
				max_block += card.buff_level
			CardData.Buff.MAX_HP:
				max_hp += card.buff_level
			CardData.Buff.BLEED:
				bleed_turns_removed = card.buff_level
				bleeding_turns = maxi(bleeding_turns - card.buff_level, 0)
				if bleeding_turns <= 0:
					bleeding = false
	var multiplier: float = 1.0
	var enemy_damage: int = 0
	var heal: int = 0
	var heal_stolen: int = 0
	var block: int = player.block
	var block_wasted: int = 0
	var hp: int = player.hp
	var enemy_hp: int = enemy.hp
	match card.kind:
		CardData.Kind.ATTACK:
			enemy_damage = card.power
		CardData.Kind.MAGIC:
			multiplier = magic_multiplier(enemy)
			enemy_damage = floori(card.power * multiplier)
		CardData.Kind.BLOCK:
			block += card.power
			if block > max_block:
				block_wasted = block - max_block
				block = max_block
		CardData.Kind.HEAL:
			var kept: int = heal_kept(enemy)
			heal_stolen = int_div(card.power * (100 - kept), 100)
			heal = int_div(card.power * kept, 100)
			enemy_hp = mini(enemy.hp + heal_stolen, enemy.max_hp)
			hp = mini(player.hp + heal, max_hp)
	var hits: bool = card.kind == CardData.Kind.ATTACK or card.kind == CardData.Kind.MAGIC
	if hits:
		enemy_hp = maxi(enemy.hp - enemy_damage, 0)
	return {
		"kind": card.kind,
		"power": card.power,
		"buff_active": card.buff_active,
		"buff": card.buff,
		"buff_level": card.buff_level,
		"max_block_gain": max_block - player.max_block,
		"max_hp_gain": max_hp - player.max_hp,
		"bleed_turns_removed": bleed_turns_removed,
		"stops_bleeding": player.bleeding and not bleeding,
		"magic_multiplier": multiplier,
		"enemy_damage": enemy_damage,
		"enemy_dies": hits and enemy.hp - enemy_damage <= 0,
		"heal": heal,
		"heal_gained": hp - player.hp,
		"heal_wasted": heal - (hp - player.hp),
		"heal_stolen": heal_stolen,
		"enemy_heal_gained": enemy_hp - enemy.hp if not hits else 0,
		"block_gain": block - player.block,
		"block_wasted": block_wasted,
		"hp_after": hp,
		"max_hp_after": max_hp,
		"block_after": block,
		"max_block_after": max_block,
		"bleeding_after": bleeding,
		"bleeding_turns_after": bleeding_turns,
		"enemy_hp_after": enemy_hp,
		"bleed_after": floori(max_hp * BLEED_TICK_FACTOR) if bleeding else 0,
	}


## Plays `card`: does what preview_card() says and returns that Dictionary.
static func play_card(card: CardData, player: PlayerState, enemy: EnemyData) -> Dictionary:
	var played: Dictionary = preview_card(card, player, enemy)
	player.hp = played["hp_after"]
	player.max_hp = played["max_hp_after"]
	player.block = played["block_after"]
	player.max_block = played["max_block_after"]
	player.bleeding = played["bleeding_after"]
	player.bleeding_turns = played["bleeding_turns_after"]
	enemy.hp = played["enemy_hp_after"]
	return played


# --- Enemies -----------------------------------------------------------------

## The value a floor's enemy rolls: floor / 2 .. floor. Its attack is value + 1.
static func enemy_value_range(floor_number: int) -> Vector2i:
	return Vector2i(int_div(floor_number, 2), floor_number)


## The max HP an enemy of this value rolls on this floor, before the +10:
## value − 5 .. value + 5 × floor. The enemy gets that + 10, at least 1.
static func enemy_hp_roll_range(value: int, floor_number: int) -> Vector2i:
	return Vector2i(value - 5, value + 5 * floor_number)


## Rolls the enemy of floor `floor_number`: value, kind, variant, then max HP.
static func roll_enemy(rng: RandomNumberGenerator, floor_number: int) -> EnemyData:
	var value_range: Vector2i = enemy_value_range(floor_number)
	var value: int = rng.randi_range(value_range.x, value_range.y)
	var enemy: EnemyData = EnemyData.new()
	enemy.attack = value + 1
	enemy.kind = rng.randi_range(0, EnemyData.Kind.size() - 1) as EnemyData.Kind
	enemy.variant = rng.randi_range(0, ENEMY_VARIANTS - 1)
	var hp_range: Vector2i = enemy_hp_roll_range(value, floor_number)
	enemy.max_hp = rng.randi_range(hp_range.x, hp_range.y) + 10
	if enemy.max_hp <= 0:
		enemy.max_hp = 1
	enemy.hp = enemy.max_hp
	return enemy


## What the enemy's next hit can roll, lowest and highest (0 or less misses).
static func enemy_hit_range(enemy: EnemyData) -> Vector2i:
	var offsets: Vector2i = HIT_OFFSETS[enemy.kind]
	return Vector2i(enemy.attack + offsets.x, enemy.attack + offsets.y)


## Rolls the enemy's hit, anywhere in enemy_hit_range().
static func roll_enemy_hit(rng: RandomNumberGenerator, enemy: EnemyData) -> int:
	var hit_range: Vector2i = enemy_hit_range(enemy)
	return rng.randi_range(hit_range.x, hit_range.y)


## Greato Doggo's magic weakness (1.0 for the other kinds).
static func magic_multiplier(enemy: EnemyData) -> float:
	if enemy.kind == EnemyData.Kind.GREATO_DOGGO:
		return MAGIC_WEAKNESS[enemy.variant]
	return 1.0


## The share of a heal you keep against this enemy, in percent (100 but for Chupa-Cu).
static func heal_kept(enemy: EnemyData) -> int:
	if enemy.kind == EnemyData.Kind.CHUPA_CU:
		return HEAL_KEPT[enemy.variant]
	return 100


## What the enemy does besides hitting.
static func trait_of(enemy: EnemyData) -> Trait:
	match enemy.kind:
		EnemyData.Kind.GREATO_DOGGO:
			return Trait.MAGIC_WEAKNESS
		EnemyData.Kind.SAMARA:
			return Trait.BLEED
		EnemyData.Kind.ORC:
			return Trait.BLOCK_BREAK
	return Trait.STEALS_HEALING


## Whether the kind has a threshold trait (Samara's bleed, Orc's block break).
static func has_threshold(enemy: EnemyData) -> bool:
	return enemy.kind == EnemyData.Kind.SAMARA or enemy.kind == EnemyData.Kind.ORC


## A hit above this makes you bleed (Samara) or breaks your block (Orc).
## Meaningless for the other kinds (has_threshold() is false): returns 0.
static func trait_threshold(enemy: EnemyData) -> int:
	match enemy.kind:
		EnemyData.Kind.SAMARA:
			return enemy.attack + BLEED_OFFSETS[enemy.variant]
		EnemyData.Kind.ORC:
			return enemy.attack + BLOCK_BREAK_OFFSETS[enemy.variant]
	return 0


## Whether a hit of `damage` (the roll) from this enemy makes you bleed. A miss never does.
static func hit_bleeds(enemy: EnemyData, damage: int) -> bool:
	return enemy.kind == EnemyData.Kind.SAMARA and damage > maxi(trait_threshold(enemy), 0)


## Whether a hit of `damage` (the roll) from this enemy breaks your block. A miss never does.
static func hit_breaks_block(enemy: EnemyData, damage: int) -> bool:
	return enemy.kind == EnemyData.Kind.ORC and damage > maxi(trait_threshold(enemy), 0)


## The enemy's kind and trait, for the screen. Keys:
## - "kind" (EnemyData.Kind), "variant", "attack".
## - "hit_range": enemy_hit_range() (Vector2i, lowest and highest roll).
## - "trait": a Trait.
## - "heal_stolen_percent": Chupa-Cu's share of your heals (30, 50, 80), else 0.
## - "magic_multiplier": Greato Doggo's (1.5, 2.0, 2.5), else 1.0.
## - "has_threshold", "threshold": for Samara and Orc, a hit above
##   "threshold" makes you bleed or breaks your block.
## - "trait_chance": the share of its possible hits that trigger the threshold
##   trait (0.0 for the other kinds); every roll in the range is as likely.
static func enemy_trait(enemy: EnemyData) -> Dictionary:
	var hit_range: Vector2i = enemy_hit_range(enemy)
	var threshold: int = trait_threshold(enemy)
	var chance: float = 0.0
	if has_threshold(enemy):
		var above: int = clampi(hit_range.y - maxi(threshold, 0), 0, hit_range.y - hit_range.x + 1)
		chance = float(above) / float(hit_range.y - hit_range.x + 1)
	return {
		"kind": enemy.kind,
		"variant": enemy.variant,
		"attack": enemy.attack,
		"hit_range": hit_range,
		"trait": trait_of(enemy),
		"heal_stolen_percent": 100 - heal_kept(enemy),
		"magic_multiplier": magic_multiplier(enemy),
		"has_threshold": has_threshold(enemy),
		"threshold": threshold,
		"trait_chance": chance,
	}


# --- The enemy's hit and bleeding --------------------------------------------

## What a hit of `damage` (the roll, before block) would do to you, without
## doing it. Keys:
## - "roll": `damage`; "miss": a roll of 0 or less.
## - "breaks_block", "bleeds": the hit's traits, as given.
## - "blocked": your block was at least the hit: you take 10% (rounded down)
##   and lose 1 block. Otherwise any block halves it and you lose 1 block.
## - "block_emptied": a blocked hit took your last block.
## - "block_broken": a block-breaking hit left block to break: block drops to
##   0 and you take 10% of what was left.
## - "halved": you had block, but less than the hit: it halved it.
## - "block_before", "block_after", "block_lost".
## - "damage": the HP you lose; "hp_after"; "dead": HP at 0 or less.
## - "bleeding_after", "bleeding_turns_after": a bleeding hit sets the turns
##   to damage / 3 (even to 0, which doesn't stop a bleeding already going),
##   and starts the bleeding if that's above 0. A miss leaves it as it was.
## - "wounds": the hit did set turns above 0: you bleed from it, whether or not you
##   were bleeding already.
static func preview_hit(player: PlayerState, damage: int, breaks_block: bool = false, bleeds: bool = false) -> Dictionary:
	var dealt: int = maxi(damage, 0)
	var block: int = player.block
	var blocked: bool = false
	var halved: bool = false
	var block_emptied: bool = false
	var block_broken: bool = false
	if block >= dealt and dealt > 0:
		blocked = true
		dealt = floori(dealt * BLOCKED_HIT_FACTOR)
		block -= 1
		if block <= 0:
			block_emptied = true
			block = 0
	elif block > 0 and dealt > 0:
		block -= 1
		halved = true
		dealt = floori(dealt * HALF_BLOCK_FACTOR)
	if breaks_block and block > 0 and dealt > 0:
		block_broken = true
		block = 0
		dealt = floori(dealt * BLOCKED_HIT_FACTOR)
	var bleeding: bool = player.bleeding
	var bleeding_turns: int = player.bleeding_turns
	var wounds: bool = false
	if bleeds and damage > 0:
		bleeding_turns = int_div(dealt, BLEED_TURN_DIVISOR)
		if bleeding_turns > 0:
			bleeding = true
			wounds = true
	return {
		"roll": damage,
		"miss": damage <= 0,
		"breaks_block": breaks_block,
		"bleeds": bleeds,
		"blocked": blocked,
		"halved": halved,
		"block_emptied": block_emptied,
		"block_broken": block_broken,
		"block_before": player.block,
		"block_after": block,
		"block_lost": player.block - block,
		"damage": dealt,
		"hp_after": player.hp - dealt,
		"dead": player.hp - dealt <= 0,
		"wounds": wounds,
		"bleeding_after": bleeding,
		"bleeding_turns_after": bleeding_turns,
	}


## What this enemy hitting you with `roll` would do: preview_hit() with the
## enemy's traits worked out for that roll.
static func preview_enemy_hit(player: PlayerState, enemy: EnemyData, roll: int) -> Dictionary:
	return preview_hit(player, roll, hit_breaks_block(enemy, roll), hit_bleeds(enemy, roll))


## Applies a hit preview_hit() worked out, and returns it.
static func apply_hit(player: PlayerState, hit: Dictionary) -> Dictionary:
	player.block = hit["block_after"]
	player.hp = hit["hp_after"]
	player.bleeding = hit["bleeding_after"]
	player.bleeding_turns = hit["bleeding_turns_after"]
	return hit


## This enemy hits you with `roll`: preview_enemy_hit(), applied.
static func resolve_enemy_hit(player: PlayerState, enemy: EnemyData, roll: int) -> Dictionary:
	return apply_hit(player, preview_enemy_hit(player, enemy, roll))


## The HP one bleed tick takes: 10% of max HP, rounded down.
static func bleed_loss(player: PlayerState) -> int:
	return floori(player.max_hp * BLEED_TICK_FACTOR)


## How many more ticks you bleed for, 0 when you don't. Bleeding with 0 turns left
## (a weak hit from a Samara can set that) still ticks once.
static func bleed_turns_left(player: PlayerState) -> int:
	return maxi(player.bleeding_turns, 1) if player.bleeding else 0


## What the bleed tick after a card would do, without doing it. Keys: "bled"
## (you were bleeding), "hp_loss", "hp_after", "bleeding_after",
## "bleeding_turns_after", "dead" (HP at 0 or less, bleeding or not).
static func preview_bleed(player: PlayerState) -> Dictionary:
	if not player.bleeding:
		return {
			"bled": false,
			"hp_loss": 0,
			"hp_after": player.hp,
			"bleeding_after": false,
			"bleeding_turns_after": player.bleeding_turns,
			"dead": player.hp <= 0,
		}
	var loss: int = bleed_loss(player)
	var turns: int = maxi(player.bleeding_turns - 1, 0)
	return {
		"bled": true,
		"hp_loss": loss,
		"hp_after": player.hp - loss,
		"bleeding_after": turns > 0,
		"bleeding_turns_after": turns,
		"dead": player.hp - loss <= 0,
	}


## The bleed tick after each card you play: preview_bleed(), applied.
static func apply_bleed(player: PlayerState) -> Dictionary:
	var tick: Dictionary = preview_bleed(player)
	player.hp = tick["hp_after"]
	player.bleeding = tick["bleeding_after"]
	player.bleeding_turns = tick["bleeding_turns_after"]
	return tick


# --- Floors and ore ----------------------------------------------------------

## The ore for reaching floor `new_floor` (the floor after the one cleared):
## new_floor / 2 .. 2 × new_floor.
static func ore_reward_range(new_floor: int) -> Vector2i:
	return Vector2i(int_div(new_floor, 2), new_floor * 2)


## Rolls the ore for reaching floor `new_floor`.
static func roll_ore_reward(rng: RandomNumberGenerator, new_floor: int) -> int:
	var reward_range: Vector2i = ore_reward_range(new_floor)
	return rng.randi_range(reward_range.x, reward_range.y)


## The regenerate ore, and the same again in buff ore, for reaching floor
## `new_floor`. No roll: floors 3, 6, 9... Floor 0 (Restart) gives none.
static func special_ore_reward(new_floor: int) -> int:
	return SPECIAL_ORE_REWARD if new_floor > 0 and new_floor % SPECIAL_ORE_FLOORS == 0 else 0


## The next floor above `floor_number` that gives regenerate and buff ore.
static func next_special_ore_floor(floor_number: int) -> int:
	return (int_div(floor_number, SPECIAL_ORE_FLOORS) + 1) * SPECIAL_ORE_FLOORS


# --- The forge ---------------------------------------------------------------

## The level at which Upgrade next raises the card's buff: the next multiple
## of its level threshold above its level.
static func next_buff_level(card: CardData) -> int:
	return (int_div(card.level, card.level_threshold) + 1) * card.level_threshold


## What one Upgrade would do, without doing it. Keys: "price" (ore),
## "level_after", "power_after", "buff_level_up" (the new level is a multiple
## of the threshold), "buff_level_after", "next_buff_level" (after it).
static func preview_upgrade(card: CardData) -> Dictionary:
	var level: int = card.level + 1
	var buff_up: bool = level % card.level_threshold == 0
	return {
		"price": UPGRADE_PRICE,
		"level_after": level,
		"power_after": card.power + 1,
		"buff_level_up": buff_up,
		"buff_level_after": card.buff_level + 1 if buff_up else card.buff_level,
		"next_buff_level": (int_div(level, card.level_threshold) + 1) * card.level_threshold,
	}


## Upgrade without paying: level + 1, power + 1, and a buff level when the
## new level is a multiple of the threshold. Returns preview_upgrade().
static func upgrade_card(card: CardData) -> Dictionary:
	var upgrade: Dictionary = preview_upgrade(card)
	card.level += 1
	if upgrade["buff_level_up"]:
		buff_up_card(card)
	card.power += 1
	return upgrade


## Buff level + 1, switching the buff on.
static func buff_up_card(card: CardData) -> void:
	card.buff_level += 1
	card.buff_active = true


## Whether the stock pays for an Upgrade, a Buff+ or a Regenerate.
static func can_upgrade(stock: OreStock) -> bool:
	return stock.ores >= UPGRADE_PRICE


static func can_buff_up(stock: OreStock) -> bool:
	return stock.buff_ores >= BUFF_UP_PRICE


static func can_regenerate(stock: OreStock) -> bool:
	return stock.regenerate_ores >= REGENERATE_PRICE


## Upgrade, paid with UPGRADE_PRICE ore. Returns preview_upgrade() plus "done"
## (false, and nothing changed, without the ore).
static func forge_upgrade(card: CardData, stock: OreStock) -> Dictionary:
	if not can_upgrade(stock):
		return {"done": false, "price": UPGRADE_PRICE}
	stock.ores -= UPGRADE_PRICE
	var upgrade: Dictionary = upgrade_card(card)
	upgrade["done"] = true
	return upgrade


## What one Buff+ would do, without doing it. Keys: "price" (buff ore),
## "buff_level_after", "switches_on" (the buff was off).
static func preview_buff_up(card: CardData) -> Dictionary:
	return {
		"price": BUFF_UP_PRICE,
		"buff_level_after": card.buff_level + 1,
		"switches_on": not card.buff_active,
	}


## Buff+, paid with BUFF_UP_PRICE buff ore: buff level + 1, switching it on.
## Returns "done", "price" and "buff_level_after".
static func forge_buff_up(card: CardData, stock: OreStock) -> Dictionary:
	if not can_buff_up(stock):
		return {"done": false, "price": BUFF_UP_PRICE, "buff_level_after": card.buff_level}
	stock.buff_ores -= BUFF_UP_PRICE
	buff_up_card(card)
	return {"done": true, "price": BUFF_UP_PRICE, "buff_level_after": card.buff_level}


## Regenerate, paid with REGENERATE_PRICE regenerate ore: the card is rerolled
## like a new one (roll_card), back to level 1 with its buff off. Returns
## "done" and "price".
static func forge_regenerate(card: CardData, stock: OreStock, rng: RandomNumberGenerator) -> Dictionary:
	if not can_regenerate(stock):
		return {"done": false, "price": REGENERATE_PRICE}
	stock.regenerate_ores -= REGENERATE_PRICE
	card.buff_level = 0
	card.buff_active = false
	roll_card(rng, card)
	return {"done": true, "price": REGENERATE_PRICE}
