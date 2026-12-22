extends WimiTestCase
## Every rule in docs/how-it-plays.md, checked against the pure model
## (scripts/model): cards and buffs, enemies and their traits, block, bleeding,
## block break, rolls, ore, the forge, previews, and a seeded fight replayed.



func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _player(hp: int = 10, block: int = 0, max_hp: int = 10, max_block: int = 3) -> PlayerState:
	var player: PlayerState = PlayerState.new()
	player.max_hp = max_hp
	player.hp = hp
	player.max_block = max_block
	player.block = block
	return player


func _enemy(kind: EnemyData.Kind, variant: int = 0, attack: int = 5, hp: int = 20, max_hp: int = 20) -> EnemyData:
	var enemy: EnemyData = EnemyData.new()
	enemy.kind = kind
	enemy.variant = variant
	enemy.attack = attack
	enemy.hp = hp
	enemy.max_hp = max_hp
	return enemy


func _card(kind: CardData.Kind, power: int, buff: CardData.Buff = CardData.Buff.BLOCK, buff_level: int = 0) -> CardData:
	var card: CardData = CardData.new()
	card.kind = kind
	card.power = power
	card.buff = buff
	card.buff_level = buff_level
	card.buff_active = buff_level > 0
	return card


## The bool at `key`: check() wants a bool, a Dictionary holds Variants.
func _yes(result: Dictionary, key: String) -> bool:
	var value: bool = result[key]
	return value


func _bleeding(player: PlayerState, turns: int) -> PlayerState:
	player.bleeding = true
	player.bleeding_turns = turns
	return player


# --- Cards ---------------------------------------------------------------------

func test_attack_card_takes_its_power() -> void:
	for kind: int in EnemyData.Kind.size():
		var enemy: EnemyData = _enemy(kind as EnemyData.Kind, 2, 5, 20)
		var played: Dictionary = BattleRules.play_card(_card(CardData.Kind.ATTACK, 7), _player(), enemy)
		check_eq(played["enemy_damage"], 7, "an attack deals its power to kind %d (no weakness)" % kind)
		check_eq(enemy.hp, 13, "the enemy loses the attack's power")
		check(not _yes(played, "enemy_dies"), "13 HP left: alive")
	var weak: EnemyData = _enemy(EnemyData.Kind.ORC, 0, 5, 4)
	var killed: Dictionary = BattleRules.play_card(_card(CardData.Kind.ATTACK, 7), _player(), weak)
	check(_yes(killed, "enemy_dies"), "an attack at or above its HP kills it")
	check_eq(weak.hp, 0, "a dead enemy's HP stops at 0")
	check_eq(killed["enemy_damage"], 7, "the damage shown is the attack's power, not the HP left")


func test_magic_card_and_greato_doggo_weakness() -> void:
	var expected: Array[int] = [7, 10, 12]  # 5 × 1.5, × 2, × 2.5, rounded down
	for variant: int in 3:
		var doggo: EnemyData = _enemy(EnemyData.Kind.GREATO_DOGGO, variant, 3, 30, 30)
		var played: Dictionary = BattleRules.play_card(_card(CardData.Kind.MAGIC, 5), _player(), doggo)
		check_eq(played["magic_multiplier"], BattleRules.MAGIC_WEAKNESS[variant], "Greato Doggo %d's weakness" % variant)
		check_eq(played["enemy_damage"], expected[variant], "magic ×%s on Greato Doggo %d, rounded down" % [BattleRules.MAGIC_WEAKNESS[variant], variant])
		check_eq(doggo.hp, 30 - expected[variant], "Greato Doggo %d loses the multiplied damage" % variant)
		var attacked: Dictionary = BattleRules.preview_card(_card(CardData.Kind.ATTACK, 5), _player(), doggo)
		check_eq(attacked["enemy_damage"], 5, "Greato Doggo takes attacks unmultiplied")
	check_eq(BattleRules.MAGIC_WEAKNESS, [1.5, 2.0, 2.5], "the weakness multipliers are 1.5, 2 and 2.5")
	for kind: EnemyData.Kind in [EnemyData.Kind.CHUPA_CU, EnemyData.Kind.SAMARA, EnemyData.Kind.ORC]:
		var played: Dictionary = BattleRules.preview_card(_card(CardData.Kind.MAGIC, 5), _player(), _enemy(kind, 2))
		check_eq(played["enemy_damage"], 5, "magic on kind %d deals its power" % kind)


func test_heal_card_and_chupa_cu_theft() -> void:
	var player: PlayerState = _player(3, 0, 10)
	var healed: Dictionary = BattleRules.play_card(_card(CardData.Kind.HEAL, 5), player, _enemy(EnemyData.Kind.ORC))
	check_eq(healed["heal"], 5, "a heal gives its power")
	check_eq(player.hp, 8, "you heal 5")
	check_eq(healed["heal_stolen"], 0, "only Chupa-Cu steals")
	var capped: Dictionary = BattleRules.play_card(_card(CardData.Kind.HEAL, 5), player, _enemy(EnemyData.Kind.ORC))
	check_eq(player.hp, 10, "healing stops at max HP")
	check_eq(capped["heal"], 5, "the heal shown is the card's, before the cap")
	check_eq(capped["heal_gained"], 2, "only 2 HP fit under the max")
	check_eq(capped["heal_wasted"], 3, "the rest is wasted")
	# Chupa-Cu: you keep 70 / 50 / 20 %, it takes the rest; each part rounds down.
	var kept10: Array[int] = [7, 5, 2]
	var stolen10: Array[int] = [3, 5, 8]
	var kept5: Array[int] = [3, 2, 1]
	var stolen5: Array[int] = [1, 2, 4]
	var percents: Array[int] = [30, 50, 80]
	for variant: int in 3:
		var chupa: EnemyData = _enemy(EnemyData.Kind.CHUPA_CU, variant, 5, 5, 30)
		var you: PlayerState = _player(1, 0, 20)
		var played: Dictionary = BattleRules.play_card(_card(CardData.Kind.HEAL, 10), you, chupa)
		check_eq(played["heal"], kept10[variant], "Chupa-Cu %d: you keep %d of 10" % [variant, kept10[variant]])
		check_eq(played["heal_stolen"], stolen10[variant], "Chupa-Cu %d steals %d of 10" % [variant, stolen10[variant]])
		check_eq(you.hp, 1 + kept10[variant], "you heal your share")
		check_eq(chupa.hp, 5 + stolen10[variant], "Chupa-Cu heals its share")
		var odd: Dictionary = BattleRules.preview_card(_card(CardData.Kind.HEAL, 5), _player(1, 0, 20), _enemy(EnemyData.Kind.CHUPA_CU, variant, 5, 5, 30))
		check_eq(odd["heal"], kept5[variant], "Chupa-Cu %d, a heal of 5: your share rounds down" % variant)
		check_eq(odd["heal_stolen"], stolen5[variant], "Chupa-Cu %d, a heal of 5: its share rounds down" % variant)
		check_eq(BattleRules.enemy_trait(chupa)["heal_stolen_percent"], percents[variant], "Chupa-Cu %d steals %d%%" % [variant, percents[variant]])
	var exact: Dictionary = BattleRules.preview_card(_card(CardData.Kind.HEAL, 90), _player(1, 0, 200), _enemy(EnemyData.Kind.CHUPA_CU, 0, 5, 5, 200))
	check_eq([exact["heal"], exact["heal_stolen"]], [63, 27], "Chupa-Cu 0, a heal of 90: 70% and 30% to the point")
	var full: EnemyData = _enemy(EnemyData.Kind.CHUPA_CU, 2, 5, 29, 30)
	var stolen_capped: Dictionary = BattleRules.play_card(_card(CardData.Kind.HEAL, 10), _player(), full)
	check_eq(full.hp, 30, "a Chupa-Cu's stolen healing stops at its max HP")
	check_eq(stolen_capped["enemy_heal_gained"], 1, "it gains only what fits")


func test_block_card_caps_at_max_block() -> void:
	var player: PlayerState = _player(10, 1, 10, 3)
	var played: Dictionary = BattleRules.play_card(_card(CardData.Kind.BLOCK, 5), player, _enemy(EnemyData.Kind.ORC))
	check_eq(player.block, 3, "block stops at max block (3 at the start)")
	check_eq(played["block_gain"], 2, "only 2 of 5 fit")
	check_eq(played["block_wasted"], 3, "the rest is wasted")
	check_eq(PlayerState.START_MAX_BLOCK, 3, "max block starts at 3")
	var small: Dictionary = BattleRules.play_card(_card(CardData.Kind.BLOCK, 1), _player(10, 0), _enemy(EnemyData.Kind.ORC))
	check_eq(small["block_gain"], 1, "a block of 1 adds 1")
	check_eq(small["block_wasted"], 0, "nothing wasted under the max")


func test_buffs_act_before_the_card() -> void:
	var player: PlayerState = _player(10, 3, 10, 3)
	var played: Dictionary = BattleRules.play_card(_card(CardData.Kind.BLOCK, 5, CardData.Buff.BLOCK, 2), player, _enemy(EnemyData.Kind.ORC))
	check_eq(player.max_block, 5, "+Block raises max block by its level for the run")
	check_eq(played["max_block_gain"], 2, "+Block Lvl2 adds 2")
	check_eq(player.block, 5, "the block card then fills the new max")
	var hurt: PlayerState = _player(9, 0, 10)
	BattleRules.play_card(_card(CardData.Kind.HEAL, 5, CardData.Buff.MAX_HP, 3), hurt, _enemy(EnemyData.Kind.ORC))
	check_eq(hurt.max_hp, 13, "+MaxHP raises max HP by its level")
	check_eq(hurt.hp, 13, "the heal then fills the new max")
	var maxed: PlayerState = _player(4, 0, 10)
	BattleRules.play_card(_card(CardData.Kind.ATTACK, 1, CardData.Buff.MAX_HP, 1), maxed, _enemy(EnemyData.Kind.ORC))
	check_eq(maxed.hp, 4, "+MaxHP doesn't heal")
	var bleeding: PlayerState = _bleeding(_player(), 3)
	var bled: Dictionary = BattleRules.play_card(_card(CardData.Kind.ATTACK, 1, CardData.Buff.BLEED, 2), bleeding, _enemy(EnemyData.Kind.ORC))
	check_eq(bleeding.bleeding_turns, 1, "−Bleed Lvl2 takes 2 bleeding turns off")
	check(bleeding.bleeding, "1 turn left: still bleeding")
	check_eq(bled["bleed_after"], 1, "the tick after it still takes 10% of max HP")
	var stopped: Dictionary = BattleRules.play_card(_card(CardData.Kind.ATTACK, 1, CardData.Buff.BLEED, 1), bleeding, _enemy(EnemyData.Kind.ORC))
	check(not bleeding.bleeding, "−Bleed down to 0 turns stops the bleeding")
	check(_yes(stopped, "stops_bleeding"), "the preview says it stops")
	check_eq(stopped["bleed_after"], 0, "no tick after it")
	var dry: PlayerState = _player()
	BattleRules.play_card(_card(CardData.Kind.ATTACK, 1, CardData.Buff.BLEED, 5), dry, _enemy(EnemyData.Kind.ORC))
	check(not dry.bleeding, "−Bleed without bleeding does nothing you can see")
	check_eq(dry.bleeding_turns, 0, "and the turns stay at 0, never below")
	var off: CardData = _card(CardData.Kind.BLOCK, 2, CardData.Buff.BLOCK, 3)
	off.buff_active = false
	var plain: PlayerState = _player(10, 0, 10, 3)
	BattleRules.play_card(off, plain, _enemy(EnemyData.Kind.ORC))
	check_eq(plain.max_block, 3, "a buff that isn't on does nothing")


func test_previews_change_nothing_and_match_the_play() -> void:
	var rng: RandomNumberGenerator = _rng(404)
	var cases: int = 0
	for kind: int in CardData.Kind.size():
		for foe: int in EnemyData.Kind.size():
			for variant: int in 3:
				for buff: int in 4:  # 3 = no buff
					var card: CardData = _card(kind as CardData.Kind, rng.randi_range(1, 12), mini(buff, 2) as CardData.Buff, 0 if buff == 3 else rng.randi_range(1, 3))
					var player: PlayerState = _player(rng.randi_range(1, 12), rng.randi_range(0, 4), 12, 4)
					if rng.randi_range(0, 1) == 1:
						_bleeding(player, rng.randi_range(1, 3))
					var enemy: EnemyData = _enemy(foe as EnemyData.Kind, variant, rng.randi_range(1, 8), rng.randi_range(1, 25), 25)
					var before: Array[Dictionary] = [card.to_dict(), player.to_dict(), enemy.to_dict()]
					var state: int = rng.state
					var preview: Dictionary = BattleRules.preview_card(card, player, enemy)
					check_eq([card.to_dict(), player.to_dict(), enemy.to_dict()], before, "previewing changes nothing")
					check_eq(rng.state, state, "previewing draws nothing")
					var played: Dictionary = BattleRules.play_card(card, player, enemy)
					check_eq(played, preview, "playing does what the preview said (card %d, enemy %d.%d, buff %d)" % [kind, foe, variant, buff])
					check_eq([player.hp, player.max_hp, player.block, player.max_block, player.bleeding, player.bleeding_turns, enemy.hp],
						[preview["hp_after"], preview["max_hp_after"], preview["block_after"], preview["max_block_after"], preview["bleeding_after"], preview["bleeding_turns_after"], preview["enemy_hp_after"]],
						"the state after is the preview's")
					cases += 1
	check_eq(cases, 4 * 4 * 3 * 4, "every card kind against every enemy kind and variant")
	# The enemy's hit: previews match too, at every roll in its range.
	for foe: int in EnemyData.Kind.size():
		for variant: int in 3:
			var enemy: EnemyData = _enemy(foe as EnemyData.Kind, variant, 6)
			var hit_range: Vector2i = BattleRules.enemy_hit_range(enemy)
			for roll: int in range(hit_range.x, hit_range.y + 1):
				for block: int in [0, 1, 3, 20]:
					var player: PlayerState = _player(15, block, 15, 20)
					var before: Dictionary = player.to_dict()
					var preview: Dictionary = BattleRules.preview_enemy_hit(player, enemy, roll)
					check_eq(player.to_dict(), before, "previewing a hit changes nothing")
					check_eq(BattleRules.resolve_enemy_hit(player, enemy, roll), preview, "the hit does what its preview said")
					check_eq(player.hp, preview["hp_after"], "HP after the hit is the preview's")


# --- Enemies -------------------------------------------------------------------

func test_enemy_hit_ranges() -> void:
	var offsets: Array[Vector2i] = [Vector2i(-2, 7), Vector2i(-2, 1), Vector2i(-5, 5), Vector2i(-3, 3)]
	var rng: RandomNumberGenerator = _rng(7)
	for kind: int in EnemyData.Kind.size():
		for variant: int in 3:
			var enemy: EnemyData = _enemy(kind as EnemyData.Kind, variant, 6)
			var expected: Vector2i = Vector2i(6, 6) + offsets[kind]
			check_eq(BattleRules.enemy_hit_range(enemy), expected, "kind %d hits attack %+d..%+d" % [kind, offsets[kind].x, offsets[kind].y])
			var seen: Dictionary = {}
			for i: int in 400:
				var roll: int = BattleRules.roll_enemy_hit(rng, enemy)
				seen[roll] = true
			check_eq(seen.size(), expected.y - expected.x + 1, "kind %d variant %d rolls every hit in its range" % [kind, variant])
			check(seen.has(expected.x) and seen.has(expected.y) and not seen.has(expected.x - 1) and not seen.has(expected.y + 1), "and nothing outside it")
			check_eq(BattleRules.enemy_trait(enemy)["hit_range"], expected, "enemy_trait carries the range")


func test_enemy_traits_by_variant() -> void:
	var bleed_at: Array[int] = [2, 0, -2]
	var break_at: Array[int] = [2, 0, -5]
	for variant: int in 3:
		var samara: EnemyData = _enemy(EnemyData.Kind.SAMARA, variant, 6)
		var threshold: int = 6 + bleed_at[variant]
		var info: Dictionary = BattleRules.enemy_trait(samara)
		check_eq(info["trait"], BattleRules.Trait.BLEED, "Samara makes you bleed")
		check(_yes(info, "has_threshold"), "Samara has a threshold")
		check_eq(info["threshold"], threshold, "Samara %d: a hit above attack %+d bleeds" % [variant, bleed_at[variant]])
		check(not BattleRules.hit_bleeds(samara, threshold), "a hit at the threshold doesn't bleed")
		check(BattleRules.hit_bleeds(samara, threshold + 1), "a hit above it does")
		check(not BattleRules.hit_breaks_block(samara, 99), "Samara never breaks block")
		var orc: EnemyData = _enemy(EnemyData.Kind.ORC, variant, 6)
		threshold = 6 + break_at[variant]
		info = BattleRules.enemy_trait(orc)
		check_eq(info["trait"], BattleRules.Trait.BLOCK_BREAK, "Orc breaks block")
		check_eq(info["threshold"], threshold, "Orc %d: a hit above attack %+d breaks block" % [variant, break_at[variant]])
		check(not BattleRules.hit_breaks_block(orc, threshold), "a hit at the threshold doesn't break")
		check(BattleRules.hit_breaks_block(orc, threshold + 1), "a hit above it does")
		check(not BattleRules.hit_bleeds(orc, 99), "Orc never bleeds you")
		for kind: EnemyData.Kind in [EnemyData.Kind.CHUPA_CU, EnemyData.Kind.GREATO_DOGGO]:
			var other: EnemyData = _enemy(kind, variant, 6)
			check(not BattleRules.hit_bleeds(other, 99) and not BattleRules.hit_breaks_block(other, 99), "kind %d has no hit trait" % kind)
			check(not _yes(BattleRules.enemy_trait(other), "has_threshold"), "kind %d has no threshold" % kind)
	check_eq(BattleRules.enemy_trait(_enemy(EnemyData.Kind.CHUPA_CU, 1))["trait"], BattleRules.Trait.STEALS_HEALING, "Chupa-Cu steals healing")
	check_eq(BattleRules.enemy_trait(_enemy(EnemyData.Kind.GREATO_DOGGO, 1))["trait"], BattleRules.Trait.MAGIC_WEAKNESS, "Greato Doggo is weak to magic")
	check_eq(BattleRules.enemy_trait(_enemy(EnemyData.Kind.GREATO_DOGGO, 2))["magic_multiplier"], 2.5, "Greato Doggo 2: ×2.5")
	# Samara 1, attack 5: hits 0..10, above 5 bleeds: 5 of 11 rolls.
	check_near(BattleRules.enemy_trait(_enemy(EnemyData.Kind.SAMARA, 1, 5))["trait_chance"], 5.0 / 11.0, 0.0001, "the trait's chance counts the rolls above the threshold")
	# Orc 2, attack 1: rolls -2..4 against a threshold of -4, but 0 or less misses: 4 of 7.
	check_near(BattleRules.enemy_trait(_enemy(EnemyData.Kind.ORC, 2, 1))["trait_chance"], 4.0 / 7.0, 0.0001, "Orc 2 at attack 1 breaks block on every roll that lands")
	for roll: int in [-2, 0]:
		check(not BattleRules.hit_bleeds(_enemy(EnemyData.Kind.SAMARA, 2, 1), roll), "Samara 2 at attack 1: a roll of %d misses, so it doesn't bleed" % roll)
		check(not BattleRules.hit_breaks_block(_enemy(EnemyData.Kind.ORC, 2, 1), roll), "Orc 2 at attack 1: a roll of %d breaks nothing" % roll)
	check(BattleRules.hit_bleeds(_enemy(EnemyData.Kind.SAMARA, 2, 1), 1), "a roll of 1 lands, and bleeds")


func test_enemy_generation_bounds() -> void:
	var rng: RandomNumberGenerator = _rng(11)
	for floor_number: int in [0, 1, 2, 5, 10, 25]:
		var kinds: Dictionary = {}
		var variants: Dictionary = {}
		var attacks: Dictionary = {}
		for i: int in 300:
			var enemy: EnemyData = BattleRules.roll_enemy(rng, floor_number)
			var value: int = enemy.attack - 1
			check(value >= BattleRules.int_div(floor_number, 2) and value <= floor_number, "floor %d: value %d in floor/2..floor" % [floor_number, value])
			var lowest: int = value - 5 + 10
			var highest: int = value + 5 * floor_number + 10
			check(enemy.max_hp >= lowest and enemy.max_hp <= highest, "floor %d: HP %d in %d..%d" % [floor_number, enemy.max_hp, lowest, highest])
			check_eq(enemy.hp, enemy.max_hp, "a new enemy is at full HP")
			kinds[enemy.kind] = true
			variants[enemy.variant] = true
			attacks[enemy.attack] = true
		check_eq(kinds.size(), 4, "floor %d rolls all four kinds" % floor_number)
		check_eq(variants.size(), 3, "floor %d rolls all three variants" % floor_number)
		check_eq(attacks.size(), floor_number - BattleRules.int_div(floor_number, 2) + 1, "floor %d rolls every attack in range" % floor_number)
	var first: EnemyData = BattleRules.roll_enemy(_rng(3), 0)
	check_eq(first.attack, 1, "floor 0's enemy has attack 1")
	check(first.max_hp >= 5 and first.max_hp <= 10, "floor 0's enemy has 5..10 HP")


# --- The enemy's hit: block, block break, bleeding ----------------------------

func test_block_covers_the_hit() -> void:
	var player: PlayerState = _player(10, 3)
	var hit: Dictionary = BattleRules.apply_hit(player, BattleRules.preview_hit(player, 3))
	check(_yes(hit, "blocked"), "block 3 covers a hit of 3")
	check_eq(hit["damage"], 0, "you take 10% of 3, rounded down: 0")
	check_eq(player.block, 2, "and lose 1 block")
	check_eq(player.hp, 10, "no HP lost")
	var big: PlayerState = _player(20, 12, 20, 12)
	var hit12: Dictionary = BattleRules.apply_hit(big, BattleRules.preview_hit(big, 12))
	check_eq(hit12["damage"], 1, "a covered hit of 12 still takes 1")
	check_eq(big.block, 11, "one block per hit, whatever its size")
	var last: PlayerState = _player(10, 1)
	var emptied: Dictionary = BattleRules.apply_hit(last, BattleRules.preview_hit(last, 1))
	check(_yes(emptied, "block_emptied"), "the last block taken (the break sound plays)")
	check_eq(last.block, 0, "block at 0")


func test_some_block_halves_the_hit() -> void:
	var player: PlayerState = _player(10, 2)
	var hit: Dictionary = BattleRules.apply_hit(player, BattleRules.preview_hit(player, 7))
	check(not _yes(hit, "blocked"), "block 2 doesn't cover 7")
	check_eq(hit["damage"], 3, "you take half of 7, rounded down")
	check_eq(player.block, 1, "and lose 1 block")
	check_eq(player.hp, 7, "HP 10 - 3")
	var bare: PlayerState = _player(10, 0)
	check_eq(BattleRules.apply_hit(bare, BattleRules.preview_hit(bare, 7))["damage"], 7, "no block: the whole hit")


## What the hit did, for the scene to show: halved by your block, and bleeding from it.
func test_a_hit_says_if_it_was_halved_and_if_it_wounds() -> void:
	# Block, the roll, whether it bleeds; then halved, wounds.
	var cases: Array[Array] = [
		[0, 7, true, false, true],
		[0, 2, true, false, false],
		[0, 7, false, false, false],
		[2, 7, true, true, true],
		[2, 5, true, true, false],
		[9, 7, true, false, false],
		[2, 0, true, false, false],
	]
	for case: Array in cases:
		var block: int = case[0]
		var roll: int = case[1]
		var bleeds: bool = case[2]
		for bleeding: bool in [false, true]:
			var player: PlayerState = _player(30, block, 30, 10)
			player.bleeding = bleeding
			var hit: Dictionary = BattleRules.preview_hit(player, roll, false, bleeds)
			check_eq([hit["halved"], hit["wounds"]], [case[3], case[4]], "a hit of %d on %d block (bleeding before: %s)" % [roll, block, bleeding])


func test_miss() -> void:
	for roll: int in [0, -1, -5]:
		var player: PlayerState = _player(10, 2)
		var hit: Dictionary = BattleRules.apply_hit(player, BattleRules.preview_hit(player, roll, true, true))
		check(_yes(hit, "miss"), "a roll of %d misses" % roll)
		check(not _yes(hit, "blocked"), "a miss isn't blocked")
		check_eq(hit["damage"], 0, "a miss takes nothing")
		check_eq(player.block, 2, "a miss keeps your block, even from an Orc")
		check(not player.bleeding, "a miss doesn't bleed you")
		var bleeding: PlayerState = _bleeding(_player(10, 2), 3)
		BattleRules.resolve_enemy_hit(bleeding, _enemy(EnemyData.Kind.SAMARA, 2, 1), roll)
		check_eq([bleeding.bleeding, bleeding.bleeding_turns], [true, 3], "nor does Samara 2's miss of %d cut a bleeding short" % roll)
		BattleRules.apply_hit(bleeding, BattleRules.preview_hit(bleeding, roll, false, true))
		check_eq(bleeding.bleeding_turns, 3, "whatever its traits are said to be")


func test_block_break() -> void:
	var player: PlayerState = _player(10, 3)
	var hit: Dictionary = BattleRules.apply_hit(player, BattleRules.preview_hit(player, 7, true))
	check(_yes(hit, "block_broken"), "a block-breaking hit with block left breaks it")
	check_eq(player.block, 0, "block drops to 0")
	check_eq(hit["damage"], 0, "half of 7 is 3, then 10% of 3: 0")
	var big: PlayerState = _player(30, 2, 30)
	var hit20: Dictionary = BattleRules.apply_hit(big, BattleRules.preview_hit(big, 20, true))
	check_eq(hit20["damage"], 1, "half of 20 is 10, then 10% of 10: 1")
	var covered: PlayerState = _player(10, 3)
	var small: Dictionary = BattleRules.apply_hit(covered, BattleRules.preview_hit(covered, 2, true))
	check(_yes(small, "blocked") and not _yes(small, "block_broken"), "a covered hit leaves 0 damage: nothing to break")
	check_eq(covered.block, 2, "it just takes 1 block")
	var walled: PlayerState = _player(10, 12, 10, 12)
	var wall: Dictionary = BattleRules.apply_hit(walled, BattleRules.preview_hit(walled, 10, true))
	check(_yes(wall, "blocked") and _yes(wall, "block_broken"), "a covered hit of 10 still takes 1, so it breaks the rest")
	check_eq(walled.block, 0, "all block gone")
	check_eq(wall["damage"], 0, "10% of 1: 0")
	var bare: PlayerState = _player(10, 0)
	check_eq(BattleRules.apply_hit(bare, BattleRules.preview_hit(bare, 7, true))["damage"], 7, "no block: a breaking hit is a plain hit")


func test_bleeding_hits_and_ticks() -> void:
	var player: PlayerState = _player(20, 0, 20)
	var hit: Dictionary = BattleRules.apply_hit(player, BattleRules.preview_hit(player, 7, false, true))
	check(player.bleeding, "a bleeding hit of 7 bleeds you")
	check_eq(player.bleeding_turns, 2, "for 7 / 3 = 2 turns")
	check_eq(hit["bleeding_turns_after"], 2, "the hit says so")
	var tick: Dictionary = BattleRules.apply_bleed(player)
	check_eq(tick["hp_loss"], 2, "a tick takes 10% of max HP 20")
	check_eq(player.hp, 11, "HP 20 - 7 - 2")
	check_eq(player.bleeding_turns, 1, "a turn comes off")
	check(player.bleeding, "1 turn left")
	BattleRules.apply_bleed(player)
	check(not player.bleeding, "the last tick ends the bleeding")
	var none: Dictionary = BattleRules.apply_bleed(player)
	check(not _yes(none, "bled"), "no bleeding, no tick")
	check_eq(player.hp, 9, "only two ticks")
	var small: PlayerState = _player(10, 0)
	BattleRules.apply_hit(small, BattleRules.preview_hit(small, 2, false, true))
	check(not small.bleeding, "a bleeding hit under 3 damage doesn't bleed")
	var shielded: PlayerState = _player(10, 2)
	BattleRules.apply_hit(shielded, BattleRules.preview_hit(shielded, 9, false, true))
	check_eq(shielded.bleeding_turns, 1, "bleeding counts the damage after block: half of 9 is 4, 4 / 3 = 1")
	var still: PlayerState = _bleeding(_player(10, 0), 3)
	BattleRules.apply_hit(still, BattleRules.preview_hit(still, 1, false, true))
	check_eq([still.bleeding, still.bleeding_turns], [true, 3], "a weak bleeding hit takes no turn off the 3 you have")
	# The turns you have, the damage, then the turns after it and whether it wounds.
	for case: Array in [[3, 7, 3, true], [2, 7, 2, true], [1, 7, 2, true], [1, 2, 1, false], [4, 15, 5, true]]:
		var had: int = case[0]
		var damage: int = case[1]
		var again: PlayerState = _bleeding(_player(50, 0, 50), had)
		var second: Dictionary = BattleRules.apply_hit(again, BattleRules.preview_hit(again, damage, false, true))
		check_eq([again.bleeding, again.bleeding_turns, second["wounds"]], [true, case[2], case[3]], "%d turns left, then a bleeding hit of %d: the longer of the two" % [had, damage])
		check_eq(BattleRules.bleed_turns_left(again), again.bleeding_turns, "and that many ticks to go")
	# The turns a run starts with, or an old bleeding left, are not turns you have.
	var fresh: PlayerState = _player(10, 0)
	check_eq([fresh.bleeding, fresh.bleeding_turns], [false, PlayerState.START_BLEEDING_TURNS], "not bleeding, 3 turns written down")
	BattleRules.apply_hit(fresh, BattleRules.preview_hit(fresh, 3, false, true))
	check_eq([fresh.bleeding, fresh.bleeding_turns], [true, 1], "a first bleeding hit of 3 is one turn, not 3")
	BattleRules.apply_bleed(fresh)
	check_eq([fresh.bleeding, fresh.bleeding_turns], [false, 0], "one tick, then it stops")
	check_eq(BattleRules.bleed_loss(_player(10, 0, 9)), 0, "10% of max HP 9 rounds down to 0")


func test_death() -> void:
	var player: PlayerState = _player(3, 0)
	var hit: Dictionary = BattleRules.apply_hit(player, BattleRules.preview_hit(player, 5))
	check(_yes(hit, "dead"), "a hit to 0 or less kills")
	check_eq(player.hp, -2, "HP shows below 0 after the killing hit, as the jam build did")
	var bleeder: PlayerState = _bleeding(_player(1, 0, 20), 2)
	check(_yes(BattleRules.apply_bleed(bleeder), "dead"), "bleeding can kill")


# --- Cards and the deck ---------------------------------------------------------

func test_card_generation() -> void:
	var rng: RandomNumberGenerator = _rng(5)
	var kinds: Dictionary = {}
	var buffs: Dictionary = {}
	var powers: Dictionary = {}
	for i: int in 600:
		var card: CardData = BattleRules.roll_card(rng)
		kinds[card.kind] = true
		buffs[card.buff] = true
		powers[card.power] = true
		check(card.power >= 1 and card.power <= 10, "power %d in 1..10" % card.power)
		check(card.level_threshold >= card.power + 1 and card.level_threshold <= card.power * 2 + 1, "threshold %d in power+1..2*power+1" % card.level_threshold)
		check(card.level == 1 and not card.buff_active and card.buff_level == 0, "a new card is level 1 with its buff off")
	check_eq([kinds.size(), buffs.size(), powers.size()], [4, 3, 10], "every kind, buff and power 1..10 comes up")
	for roll: int in range(1, 11):
		var range_powers: Dictionary = {}
		for i: int in 200:
			range_powers[BattleRules.roll_card_from(rng, roll).power] = true
		var lowest: int = maxi(BattleRules.int_div(roll, 2), 1)
		var keys: Array = range_powers.keys()
		keys.sort()
		check_eq(keys[0], lowest, "roll %d: lowest power %d (0 counts as 1)" % [roll, lowest])
		check_eq(keys[keys.size() - 1], roll, "roll %d: highest power %d" % [roll, roll])


func test_rolls_follow_the_jam_order() -> void:
	# The jam build: deck cards roll (randi() % 10) + 1, kind, power, buff,
	# threshold; enemies value, kind, variant, HP; hits and ore one range each.
	var model: BattleModel = BattleModel.new(_rng(77), OreStock.new())
	var jam: RandomNumberGenerator = _rng(77)
	var deck: Array[CardData] = model.new_deck()
	check_eq(deck.size(), 15, "a new deck has 15 cards")
	for card: CardData in deck:
		var roll: int = (jam.randi() % 10) + 1
		var kind: int = jam.randi_range(0, 3)
		var power: int = jam.randi_range(BattleRules.int_div(roll, 2), roll)
		if power == 0:
			power = 1
		var buff: int = jam.randi_range(0, 2)
		var threshold: int = jam.randi_range(power, power * 2) + 1
		check_eq([card.kind, card.power, card.buff, card.level_threshold], [kind, power, buff, threshold], "the deck rolls like the jam build")
	var draws: Array[int] = []
	for i: int in 3:
		draws.append(jam.randi() % (15 - i))
	var expected_hand: Array[CardData] = []
	var pile: Array[CardData] = deck.duplicate()
	for index: int in draws:
		expected_hand.append(pile.pop_at(index))
	model.draw()
	check_eq(model.hand, expected_hand, "draws take randi() %% pile size, one card at a time")
	model.current_floor = 6
	var enemy: EnemyData = model.new_enemy()
	var value: int = jam.randi_range(3, 6)
	check_eq([enemy.attack, enemy.kind, enemy.variant], [value + 1, jam.randi_range(0, 3), jam.randi_range(0, 2)], "enemies roll value, kind, variant")
	check_eq(enemy.max_hp, jam.randi_range(value - 5, value + 30) + 10, "then HP")
	var hit_range: Vector2i = BattleRules.enemy_hit_range(enemy)
	model.enemy_turn()
	jam.randi_range(hit_range.x, hit_range.y)
	model.end_floor()
	jam.randi_range(3, 14)
	check_eq(model.rng.state, jam.state, "one draw per hit, one per ore reward")


func test_draw_discard_and_reshuffle() -> void:
	var model: BattleModel = BattleModel.new(_rng(1), OreStock.new())
	var deck: Array[CardData] = model.new_deck()
	for turn: int in 5:
		var drawn: Dictionary = model.draw()
		check(not _yes(drawn, "reshuffled"), "turn %d draws from the pile" % turn)
		check_eq(model.hand.size(), 3, "3 cards a turn")
		model.discard_hand()
	check_eq([model.draw_pile.size(), model.discard_pile.size()], [0, 15], "five turns empty the 15-card pile")
	var again: Dictionary = model.draw()
	check(_yes(again, "reshuffled"), "an empty pile takes the discard pile back first")
	check_eq([model.draw_pile.size(), model.hand.size(), model.discard_pile.size()], [12, 3, 0], "then draws")
	var all: Array[CardData] = model.draw_pile + model.hand
	check_eq(all.size(), 15, "no card lost")
	for card: CardData in deck:
		check(all.has(card), "every card is still in play")
	model.gather_cards()
	check_eq([model.draw_pile.size(), model.hand.size(), model.discard_pile.size()], [15, 0, 0], "a floor end gathers every card")


# --- Floors, ore and the forge ------------------------------------------------

func test_ore_rewards() -> void:
	var rng: RandomNumberGenerator = _rng(9)
	for new_floor: int in range(0, 12):
		var reward_range: Vector2i = BattleRules.ore_reward_range(new_floor)
		check_eq(reward_range, Vector2i(BattleRules.int_div(new_floor, 2), new_floor * 2), "reaching floor %d: ore %d..%d" % [new_floor, reward_range.x, reward_range.y])
		var seen: Dictionary = {}
		for i: int in 300:
			seen[BattleRules.roll_ore_reward(rng, new_floor)] = true
		check_eq(seen.size(), reward_range.y - reward_range.x + 1, "floor %d's reward rolls every amount in range" % new_floor)
		check(not seen.has(reward_range.x - 1) and not seen.has(reward_range.y + 1), "and nothing outside it")
	var model: BattleModel = BattleModel.new(_rng(2), OreStock.new())
	model.new_deck()
	var ended: Dictionary = model.end_floor()
	check_eq(ended["floor"], 1, "clearing floor 0 reaches floor 1")
	var ore: int = ended["ore"]
	check(ore >= 0 and ore <= 2, "and gives 0..2 ore")
	check_eq(model.stock.ores, ended["ore"], "the ore goes into the stock")
	check_eq(model.record, 1, "the record follows the best floor")
	model.prepare_restart()
	var restarted: Dictionary = model.end_floor()
	check_eq([restarted["floor"], restarted["ore"], model.record], [0, 0, 1], "Restart lands on floor 0 with no ore and keeps the record")


func test_regenerate_and_buff_ore_earned_every_third_floor() -> void:
	var model: BattleModel = BattleModel.new(_rng(18), OreStock.new())
	var twin: RandomNumberGenerator = _rng(18)
	check_eq([model.stock.regenerate_ores, model.stock.buff_ores], [3, 5], "a new game starts from 3 and 5")
	var expected: Array[int] = [3, 5]
	for climb: int in 2:
		for new_floor: int in range(1, 13):
			var given: int = 1 if new_floor in [3, 6, 9, 12] else 0
			var ended: Dictionary = model.end_floor()
			expected[0] += given
			expected[1] += given
			check_eq([ended["floor"], ended["regenerate_ore"], ended["buff_ore"]], [new_floor, given, given], "climb %d, reaching floor %d gives %d of each" % [climb, new_floor, given])
			check_eq([model.stock.regenerate_ores, model.stock.buff_ores], expected, "and the stock has them")
			twin.randi_range(BattleRules.int_div(new_floor, 2), new_floor * 2)
			check_eq(model.rng.state, twin.state, "with no roll besides the ore's")
		model.prepare_restart()
		var restarted: Dictionary = model.end_floor()
		twin.randi_range(0, 0)
		check_eq([restarted["floor"], restarted["regenerate_ore"], restarted["buff_ore"]], [0, 0, 0], "Restart earns none")
		check_eq([model.stock.regenerate_ores, model.stock.buff_ores], expected, "and keeps what you had")
	check_eq([0, 2, 3, 5, 6].map(BattleRules.next_special_ore_floor), [3, 3, 6, 6, 9], "the next floor that gives them")


func test_forge_prices_and_upgrade() -> void:
	check_eq([BattleRules.UPGRADE_PRICE, BattleRules.BUFF_UP_PRICE, BattleRules.REGENERATE_PRICE], [1, 1, 1], "each forge action costs one of its ore")
	var stock: OreStock = OreStock.new()
	check_eq([stock.ores, stock.buff_ores, stock.regenerate_ores], [0, 5, 3], "a game starts with 0 ore, 5 buff ore, 3 regenerate ore")
	var card: CardData = _card(CardData.Kind.ATTACK, 4)
	card.level_threshold = 3
	check(not _yes(BattleRules.forge_upgrade(card, stock), "done"), "no ore, no upgrade")
	check_eq([card.level, card.power], [1, 4], "nothing changed")
	stock.ores = 10
	check_eq(BattleRules.next_buff_level(card), 3, "a threshold of 3: the buff comes at level 3")
	var first: Dictionary = BattleRules.forge_upgrade(card, stock)
	check(_yes(first, "done") and not _yes(first, "buff_level_up"), "level 2: no buff yet")
	check_eq([card.level, card.power, stock.ores], [2, 5, 9], "Upgrade: level +1, power +1, 1 ore")
	var preview: Dictionary = BattleRules.preview_upgrade(card)
	var second: Dictionary = BattleRules.forge_upgrade(card, stock)
	check(_yes(second, "buff_level_up"), "level 3: the buff gains a level")
	check(card.buff_active and card.buff_level == 1, "and switches on")
	check_eq(second["level_after"], preview["level_after"], "the upgrade preview said so")
	check_eq(BattleRules.next_buff_level(card), 6, "next at level 6")
	for i: int in 3:
		BattleRules.forge_upgrade(card, stock)
	check_eq([card.level, card.buff_level, card.power], [6, 2, 9], "level 6: buff level 2")


func test_forge_buff_up_and_regenerate() -> void:
	var stock: OreStock = OreStock.new()
	stock.buff_ores = 2
	var card: CardData = _card(CardData.Kind.BLOCK, 3, CardData.Buff.MAX_HP)
	check(_yes(BattleRules.forge_buff_up(card, stock), "done"), "Buff+ with buff ore")
	check(card.buff_active and card.buff_level == 1, "switches the buff on at level 1")
	BattleRules.forge_buff_up(card, stock)
	check_eq([card.buff_level, stock.buff_ores], [2, 0], "each Buff+ adds a level for a buff ore")
	check(not _yes(BattleRules.forge_buff_up(card, stock), "done"), "none left, nothing happens")
	check_eq(card.buff_level, 2, "still level 2")
	stock.regenerate_ores = 1
	card.level = 7
	card.power = 9
	var rng: RandomNumberGenerator = _rng(31)
	var twin: RandomNumberGenerator = _rng(31)
	var expected: CardData = BattleRules.roll_card(twin)
	check(_yes(BattleRules.forge_regenerate(card, stock, rng), "done"), "Regenerate with regenerate ore")
	check_eq(card.to_dict(), expected.to_dict(), "the card is rolled like a new one: level 1, buff off")
	check_eq(stock.regenerate_ores, 0, "for one regenerate ore")
	var kept: Dictionary = card.to_dict()
	check(not _yes(BattleRules.forge_regenerate(card, stock, rng), "done"), "none left, nothing happens")
	check_eq(card.to_dict(), kept, "the card is unchanged")
	stock.reset()
	check_eq([stock.ores, stock.buff_ores, stock.regenerate_ores], [0, 5, 3], "a new game refills the stock")


# --- A seeded fight -----------------------------------------------------------

## A whole run through the model alone, in the scene's order of steps, with
## fixed choices: several floors, the forge's three actions, a death and a
## Restart. Returns every step's result as text.
func _fight(seed_value: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	var model: BattleModel = BattleModel.new(_rng(seed_value), OreStock.new())
	model.new_deck()
	model.draw()
	model.new_enemy()
	lines.append("open %s %s" % [_cards(model.hand), model.enemy.to_dict()])
	var restarts: int = 0
	for turn: int in 300:
		var card: CardData = model.hand[turn % model.hand.size()]
		lines.append("play %s: %s" % [card.to_dict(), model.play_card(card)])
		model.discard_hand()
		lines.append("bleed %s" % model.bleed_tick())
		if model.enemy_can_hit():
			lines.append("hit %s" % model.enemy_turn())
		if model.player.hp <= 0:
			model.game_over()
			if restarts == 2:
				break
			restarts += 1
			model.prepare_restart()
			lines.append("restart %s" % model.end_floor())
			model.new_enemy()
			model.revive_player()
		elif model.enemy.hp <= 0:
			lines.append("floor %s" % model.end_floor())
			var pile: Array[CardData] = model.draw_pile
			lines.append("regenerate %s %s" % [model.regenerate(pile[turn % pile.size()]), pile[turn % pile.size()].to_dict()])
			lines.append("buff+ %s" % model.buff_up(pile[(turn + 1) % pile.size()]))
			while model.stock.ores > 0:
				lines.append("upgrade %s" % model.upgrade(pile[(turn + 2) % pile.size()]))
			model.new_enemy()
			lines.append("enemy %s" % model.enemy.to_dict())
		model.draw()
		lines.append("draw %s" % _cards(model.hand))
	lines.append("end floor %d record %d %s %s" % [model.current_floor, model.record, model.player.to_dict(), model.stock.to_dict()])
	return lines


func _cards(cards: Array[CardData]) -> String:
	var parts: PackedStringArray = []
	for card: CardData in cards:
		parts.append(str(card.to_dict()))
	return ", ".join(parts)


func test_a_seeded_fight_replays() -> void:
	var first: PackedStringArray = _fight(2024)
	var second: PackedStringArray = _fight(2024)
	check_eq(second, first, "the same seed plays the same fight, step by step")
	check_ne(_fight(2025), first, "another seed plays another fight")
	var text: String = "\n".join(first)
	check(text.count("floor {") >= 3, "the fight clears several floors (%d)" % text.count("floor {"))
	check(text.count("restart {") >= 1, "and dies and restarts")
	check(text.contains("upgrade { \"price\""), "it upgrades in the forge")
	check(text.contains("regenerate { \"done\": true"), "it regenerates a card")
	check(text.contains("buff+ { \"done\": true"), "it raises a buff")
	check(text.contains("\"bled\": true"), "someone bleeds")
	check(text.contains("\"block_broken\": true") or text.contains("\"blocked\": true"), "block comes into play")
