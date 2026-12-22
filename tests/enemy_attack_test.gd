extends WimiTestCase
## N12: the enemy's attack. In the real battle scene: it draws back and lunges
## before its hit lands, on the old timing and before anything is rolled; each way
## the hit can go plays its own effects, all gone in a second; the HP bars show
## what was just lost, together with what a card would do; and whatever opens over
## the battle finds it clean.

const MAX_HP: int = 100
const E := HitEffects.Effect
## The waits run this much faster; what they measure is game time.
const FAST: float = 4.0

var _battle_scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant
## The effects played since the battle opened.
var _played: Array[HitEffects.Effect] = []


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	await wait_until(func() -> bool: return not WimiHitStop.is_active())
	Engine.time_scale = 1.0
	Global.rng = _original_rng
	Global.ores = _original_stock["ores"]
	Global.regenerateOres = _original_stock["regenerate_ores"]
	Global.buffLvlOres = _original_stock["buff_ores"]
	Global.deck = _original_deck if is_instance_valid(_original_deck) else null
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "no script or engine errors: %s" % "\n".join(errors))


# --- Helpers -----------------------------------------------------------------

## A battle with its hand dealt, both sides at 60 of 100 HP.
func _open_battle(kind: EnemyData.Kind = EnemyData.Kind.CHUPA_CU, variant: int = 1, attack: int = 10, block: int = 0) -> BattleScene:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	Global.rng = rng
	var battle: BattleScene = add_node(_battle_scene.instantiate()) as BattleScene
	var model: BattleModel = battle.battle
	model.player.max_hp = MAX_HP
	model.player.hp = 60
	model.player.max_block = 20
	model.player.block = block
	model.enemy.kind = kind
	model.enemy.variant = variant
	model.enemy.attack = attack
	model.enemy.max_hp = MAX_HP
	model.enemy.hp = 60
	battle.enemies.current().setup(model.enemy)
	battle.player.updateHUD()
	battle.player.cards.finishMotion()
	_played = []
	battle.effects.effectPlayed.connect(func(effect: HitEffects.Effect) -> void: _played.append(effect))
	await tree.process_frame
	return battle


func _close(battle: BattleScene) -> void:
	battle.queue_free()
	await tree.process_frame


## Makes the hand's first card this one, and plays it.
func _play(battle: BattleScene, kind: CardData.Kind, power: int) -> void:
	battle.player.cards.cardAction(_first_card(battle, kind, power))


func _first_card(battle: BattleScene, kind: CardData.Kind, power: int) -> Card:
	var card: Card = battle.player.cards.get_child(0) as Card
	card.data.kind = kind
	card.data.power = power
	card.data.buff_active = false
	return card


## Seeds the enemy's next hit to roll `roll`.
func _seed_hit(battle: BattleScene, roll: int) -> void:
	var twin: RandomNumberGenerator = RandomNumberGenerator.new()
	for seed_value: int in 2000:
		twin.seed = seed_value
		if BattleRules.roll_enemy_hit(twin, battle.battle.enemy) == roll:
			battle.battle.rng.seed = seed_value
			return
	fail("no seed rolls a hit of %d" % roll)


## The enemy's turn now, with a hit that rolls `roll`.
func _enemy_hits(battle: BattleScene, roll: int) -> void:
	_seed_hit(battle, roll)
	battle.enemies.playTurn()


func _bits(battle: BattleScene) -> int:
	return battle.effects.bits.get_children().filter(func(bit: Node) -> bool: return not bit.is_queued_for_deletion()).size()


## What the enemy's attack still has on screen (nothing, when all is at rest).
func _left(battle: BattleScene) -> Array[String]:
	var left: Array[String] = []
	var effects: HitEffects = battle.effects
	var player: Player = battle.player
	if battle.enemies.get_child_count() > 0:
		var enemy: Enemy = battle.enemies.current()
		if not enemy.atRest():
			left.append("the enemy at %s, %s" % [enemy.figure.position, enemy.figure.scaled])
		if enemy.hp_lag.visible:
			left.append("the enemy's lost HP")
	if effects.edge.visible or effects.edge.strength != 0.0:
		left.append("the red edge")
	if effects.slash.visible:
		left.append("the slash")
	if _bits(battle) > 0:
		left.append("%d bits" % _bits(battle))
	var tint: Color = effects.shieldMaterial().get_shader_parameter(&"tint")
	if player.shield.scale != Vector2.ONE or player.shield.rotation != 0.0 or player.shield.modulate.a != 1.0 or not tint.is_equal_approx(Color(0.55, 0.68, 0.85)):
		left.append("the shield %s, %s, %s" % [player.shield.scale, player.shield.modulate.a, tint])
	if player.drop.scale != Vector2.ONE:
		left.append("the drop")
	if player.hp_lag.visible:
		left.append("your lost HP")
	return left


## Plays on until nothing is left; returns how long something was, in game seconds.
func _until_clean(battle: BattleScene, label: String) -> float:
	Engine.time_scale = FAST
	var seconds: float = 0.0
	var still_up: float = 0.0
	while not _left(battle).is_empty() and seconds < 2.0:
		still_up = seconds
		await tree.process_frame
		seconds += battle.get_process_delta_time()
	Engine.time_scale = 1.0
	check_eq(_left(battle), [] as Array[String], "%s: nothing is left" % label)
	return still_up


# --- The wind-up -------------------------------------------------------------

func test_it_winds_up_and_hits_on_the_old_timing() -> void:
	var battle: BattleScene = await _open_battle()
	# The opening's slow frame would count towards the second.
	await frames(5)
	var enemy: Enemy = battle.enemies.current()
	_play(battle, CardData.Kind.ATTACK, 5)
	_seed_hit(battle, 12)
	var state: int = battle.battle.rng.state
	Engine.time_scale = FAST
	var clock: float = 0.0
	var smallest: float = 1.0
	var moved_at: float = -1.0
	var rolled_early: bool = false
	var before_hit: float = 0.0
	var frame: float = 0.0
	while _played.is_empty() and clock < 3.0:
		before_hit = enemy.lungeSize
		smallest = minf(smallest, enemy.lungeSize)
		if moved_at < 0.0 and enemy.lungeSize != 1.0:
			moved_at = clock
		rolled_early = rolled_early or battle.battle.rng.state != state
		await tree.process_frame
		frame = maxf(frame, battle.get_process_delta_time())
		clock += battle.get_process_delta_time()
	check_near(clock, 1.0, 0.02 + frame * 2.0, "the hit lands 1 s after the click")
	check_gt(moved_at, HandCards.PLAY_SECONDS, "it draws back once your card has landed")
	check_near(smallest, Enemy.DRAWN_BACK_SIZE, 0.02, "away from you first")
	check_gt(before_hit, 1.1, "and then at you, before the hit")
	check(not rolled_early, "with nothing rolled yet: the wind-up can't tell")
	check_eq(battle.player.hp_label.text, "48/100", "and the hit lands with it")
	check_eq([enemy.lunge, enemy.lungeSize], [Enemy.REACH, Enemy.REACH_SIZE], "right in front of you")
	var hand: float = 0.0
	while battle.battle.hand.is_empty() and hand < 4.0:
		await tree.process_frame
		frame = maxf(frame, battle.get_process_delta_time())
		hand += battle.get_process_delta_time()
	check_near(hand, 2.0, 0.02 + frame * 2.0, "the next hand comes 2 s after the hit")
	check_eq(_left(battle), [] as Array[String], "to a battle at rest")


func test_a_dead_enemy_winds_nothing_up() -> void:
	var battle: BattleScene = await _open_battle()
	_play(battle, CardData.Kind.ATTACK, 60)
	Engine.time_scale = FAST
	var lunged: bool = false
	var clock: float = 0.0
	while clock < 1.2:
		await tree.process_frame
		clock += battle.get_process_delta_time()
		lunged = lunged or battle.enemies.current().lungeSize != 1.0
	check(not lunged, "it stays where it is")
	check_eq(_played, [] as Array[HitEffects.Effect], "and hits nobody")


func test_a_knock_back_and_a_lunge_share_the_picture() -> void:
	var battle: BattleScene = await _open_battle()
	var enemy: Enemy = battle.enemies.current()
	enemy.lungeHome(false)
	enemy.flash()
	var feet: Vector2 = Enemy.REST_FEET + Enemy.REACH + Enemy.RECOIL + Vector2(0.0, EnemyFigure.TALL[enemy.data.kind] * 0.5 * (Enemy.REACH_SIZE - 1.0))
	check_lt(battle.stage.screenOf(enemy.figure.position).distance_to(feet), 0.1, "both move it at once")
	await _until_clean(battle, "both over")


# --- How the hit goes --------------------------------------------------------

func test_every_way_the_hit_goes_plays_its_own_effects() -> void:
	# The enemy, its attack, your block, the roll, and the effects.
	var cases: Array[Array] = [
		["a miss", EnemyData.Kind.ORC, 2, 0, 3, 0, [E.WHIFF]],
		["a hit", EnemyData.Kind.CHUPA_CU, 1, 10, 0, 12, [E.SLASH, E.RED_EDGE]],
		["blocked", EnemyData.Kind.CHUPA_CU, 1, 5, 9, 8, [E.SHIELD_JOLT, E.SLASH]],
		["blocked, but for a tenth", EnemyData.Kind.CHUPA_CU, 1, 10, 20, 15, [E.SHIELD_JOLT, E.SLASH, E.RED_EDGE]],
		["blocked with the last block", EnemyData.Kind.CHUPA_CU, 1, 1, 1, 1, [E.SHIELD_SHATTER, E.SLASH]],
		["halved", EnemyData.Kind.CHUPA_CU, 1, 10, 2, 12, [E.SHIELD_JOLT, E.SLASH, E.RED_EDGE]],
		["the block broken", EnemyData.Kind.ORC, 2, 40, 3, 41, [E.SHIELD_SHATTER, E.SLASH, E.RED_EDGE]],
		["the block broken for nothing", EnemyData.Kind.ORC, 2, 10, 3, 12, [E.SHIELD_SHATTER, E.SLASH]],
		["a wound", EnemyData.Kind.SAMARA, 2, 10, 0, 14, [E.SLASH, E.RED_EDGE, E.BLEED]],
		["a wound too small to bleed", EnemyData.Kind.SAMARA, 2, 1, 0, 2, [E.SLASH, E.RED_EDGE]],
	]
	for case: Array in cases:
		var label: String = case[0]
		var kind: EnemyData.Kind = case[1]
		var variant: int = case[2]
		var attack: int = case[3]
		var block: int = case[4]
		var roll: int = case[5]
		var expected: Array[HitEffects.Effect] = []
		var listed: Array = case[6]
		expected.assign(listed)
		var battle: BattleScene = await _open_battle(kind, variant, attack, block)
		var hit: Dictionary = BattleRules.preview_enemy_hit(battle.battle.player, battle.battle.enemy, roll)
		var damage: int = hit["damage"]
		_enemy_hits(battle, roll)
		check_eq(_played, expected, "%s: its effects" % label)

		var effects: HitEffects = battle.effects
		var player: Player = battle.player
		check(effects.slash.visible, "%s: a stroke is on its way" % label)
		check_eq(player.shield.scale.x > 1.1, expected.has(E.SHIELD_JOLT), "%s: the shield jolts if it holds" % label)
		var pieces: int = HitEffects.PIECES.size() if expected.has(E.SHIELD_SHATTER) else 0
		var drops: int = HitEffects.BLEED_DROPS if expected.has(E.BLEED) else 0
		check_eq(_bits(battle), pieces + drops, "%s: %d pieces of shield, %d drops" % [label, pieces, drops])
		check_eq(player.shield.modulate.a == 0.0, pieces > 0, "%s: no whole shield among its pieces" % label)
		check_eq(player.bleeding_line.visible, drops > 0, "%s: the bleeding line" % label)
		check_eq([player.hp_lag.visible, player.hp_lag.from_value - player.hp_lag.to_value], [damage > 0, float(damage)], "%s: the bar shows the HP lost" % label)

		if damage > 0:
			await wait_until(func() -> bool: return effects.edge.strength > 0.0)
		else:
			await frames(3)
		check_eq(effects.edge.strength > 0.0, damage > 0, "%s: the edge reddens if it hurt" % label)
		Engine.time_scale = FAST
		var enemy: Enemy = battle.enemies.current()
		var aside: float = 0.0
		var seconds: float = 0.0
		var still_up: float = 0.0
		while not _left(battle).is_empty() and seconds < 2.0:
			aside = maxf(aside, enemy.lunge.x)
			still_up = seconds
			await tree.process_frame
			seconds += battle.get_process_delta_time()
		check_lt(still_up, 1.0, "%s: over within a second" % label)
		check_eq(_left(battle), [] as Array[String], "%s: the enemy is back in its exact place, nothing is left" % label)
		check_eq(aside > 100.0, expected.has(E.WHIFF), "%s: it only goes past you when it misses" % label)
		await _close(battle)


func test_a_bleed_tick_drips() -> void:
	var battle: BattleScene = await _open_battle()
	battle.player.bleed()
	check_eq(_played, [] as Array[HitEffects.Effect], "not bleeding: nothing")
	battle.battle.player.bleeding = true
	battle.battle.player.bleeding_turns = 1
	battle.player.bleed()
	check_eq(_played, [E.DRIP] as Array[HitEffects.Effect], "a tick drips, the last one too")
	check_eq(_bits(battle), HitEffects.DRIP_DROPS, "lightly")
	check_lt(HitEffects.DRIP_DROPS, HitEffects.BLEED_DROPS, "less than a new wound")
	await _until_clean(battle, "after the tick")


func test_the_red_edge_is_soft_and_one_at_a_time() -> void:
	var before: float = 0.0
	for damage: int in [1, 30, 90]:
		var strength: float = HurtEdge.strengthFor(damage, MAX_HP)
		check_gt(strength, before, "%d damage reddens more" % damage)
		check_le(strength, HurtEdge.STRONGEST, "never past the strongest")
		before = strength
	var battle: BattleScene = await _open_battle()
	var edge: HurtEdge = battle.effects.edge
	check_eq(edge.mouse_filter, Control.MOUSE_FILTER_IGNORE, "it takes no mouse")
	edge.hurt(50, MAX_HP)
	check(await wait_until(func() -> bool: return edge.strength >= HurtEdge.strengthFor(50, MAX_HP) * 0.9, 0.5), "it comes up")
	# A second, weaker hit on top: no dip, no second flash.
	edge.hurt(1, MAX_HP)
	var values: Array[float] = []
	var seconds: float = 0.0
	while edge.strength > 0.0 and seconds < 2.0:
		await tree.process_frame
		seconds += battle.get_process_delta_time()
		values.append(edge.strength)
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	sorted.reverse()
	check_eq(values, sorted, "it only fades from there")
	check_lt(seconds, 0.5, "in under half a second")


# --- The HP bars -------------------------------------------------------------

func test_the_bars_show_what_was_lost_and_a_card_beside_it() -> void:
	var battle: BattleScene = await _open_battle(EnemyData.Kind.CHUPA_CU, 1, 20)
	var player: Player = battle.player
	var enemy: Enemy = battle.enemies.current()
	_enemy_hits(battle, 20)
	check_eq([player.hp.value, player.hp_lag.from_value, player.hp_lag.to_value], [40.0, 60.0, 40.0], "the fill is at 40 at once, 60 to 40 is lighter")
	var played: Dictionary = BattleRules.play_card(_first_card(battle, CardData.Kind.ATTACK, 25).data, battle.battle.player, battle.battle.enemy)
	enemy.showHit(played)
	check_eq([enemy.hp.value, enemy.hp_lag.from_value, enemy.hp_lag.to_value], [35.0, 60.0, 35.0], "the enemy's too")

	# A card pointed at now: what it would take starts where the lost piece ends.
	battle.player.cards.previewCard(_first_card(battle, CardData.Kind.ATTACK, 10))
	check_eq([enemy.hp_chunk.visible, enemy.hp_chunk.from_value, enemy.hp_chunk.to_value], [true, 35.0, 25.0], "what the card would take")
	check_eq([enemy.hp_lag.visible, enemy.hp_lag.from_value, enemy.hp_lag.to_value], [true, 60.0, 35.0], "beside what the last one took")
	check_near(enemy.hp_chunk.chunkRect().end.x, enemy.hp_lag.chunkRect().position.x, 0.01, "side by side")
	check_lt(enemy.hp_lag.get_index(), enemy.hp_chunk.get_index(), "the card's on top")
	battle.player.cards.clearPreview()
	check(enemy.hp_lag.visible and not enemy.hp_chunk.visible, "each goes on its own")

	await tree.create_timer(BarLag.HOLD_SECONDS * 0.5).timeout
	check_eq(player.hp_lag.from_value, 60.0, "it stays whole for a moment")
	check(await wait_until(func() -> bool: return player.hp_lag.from_value < 59.0, 1.0), "then it drains")
	check_ge(player.hp_lag.from_value, 40.0, "down to where the bar is")
	# Hit again before it's gone: one piece, from where the drain is.
	var top: float = player.hp_lag.from_value
	_enemy_hits(battle, 18)
	check_eq([player.hp.value, player.hp_lag.from_value, player.hp_lag.to_value], [22.0, top, 22.0], "a second hit adds to it")
	# A heal fills over it, with no lag of its own.
	battle.battle.player.hp = 30
	player.updateHUD()
	check_eq([player.hp.value, player.hp_lag.from_value, player.hp_lag.to_value], [30.0, top, 30.0], "a heal eats into it")
	battle.battle.player.hp = 90
	player.updateHUD()
	check_eq([player.hp.value, player.hp_lag.visible], [90.0, false], "a big one covers it")
	await _until_clean(battle, "the bars")


# --- Whatever opens ----------------------------------------------------------

## A battle a few frames into a hit that breaks your block and hurts.
func _in_a_hit() -> BattleScene:
	var battle: BattleScene = await _open_battle(EnemyData.Kind.ORC, 2, 40, 3)
	_enemy_hits(battle, 41)
	battle.effects.bleeding()
	await wait_until(func() -> bool: return battle.effects.edge.strength > 0.0)
	check_eq(_left(battle).size(), 7, "in the middle of it: %s" % [_left(battle)])
	return battle


func test_the_forge_game_over_and_restart_find_it_clean() -> void:
	for opened: String in ["the forge", "game over", "restart"]:
		var battle: BattleScene = await _in_a_hit()
		match opened:
			"the forge":
				battle.endFloor(true)
			"game over":
				battle.gameOver()
			"restart":
				battle._on_btn_restart_pressed()
		check_eq(_left(battle), [] as Array[String], "%s: clean at once" % opened)
		await tree.create_timer(0.1).timeout
		check_eq(_left(battle), [] as Array[String], "%s: and nothing comes back" % opened)
		await _close(battle)


func test_restart_in_the_wind_up() -> void:
	var battle: BattleScene = await _open_battle()
	battle.enemies.windUp(0.5)
	await tree.create_timer(0.3).timeout
	check_ne(battle.enemies.current().lungeSize, 1.0, "winding up")
	battle._on_btn_restart_pressed()
	await frames(2)
	check_eq(_left(battle), [] as Array[String], "the new enemy is at rest")


func test_a_killing_hit_plays_out_and_then_rests() -> void:
	var battle: BattleScene = await _open_battle(EnemyData.Kind.CHUPA_CU, 1, 70)
	_enemy_hits(battle, 70)
	check(battle.flGameOver, "dead")
	check_eq(_played, [E.SLASH, E.RED_EDGE] as Array[HitEffects.Effect], "you see what killed you")
	check_eq([battle.player.hp.value, battle.player.hp_lag.from_value], [0.0, 60.0], "and all it took")
	check_lt(await _until_clean(battle, "the killing hit"), 1.0, "well before Game Over")


func test_a_pause_holds_it_and_the_menu_covers_it() -> void:
	var battle: BattleScene = await _in_a_hit()
	# Pressed as a frame starts, as a real key is.
	await tree.process_frame
	var esc: InputEventAction = InputEventAction.new()
	esc.action = &"Pause_Exit"
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(2)
	Input.action_release("Pause_Exit")
	check(battle.player.pause_menu.visible, "paused")
	var held: Array = [battle.effects.edge.strength, battle.enemies.current().lunge, battle.player.hp_lag.from_value]
	await frames(5)
	check_eq([battle.effects.edge.strength, battle.enemies.current().lunge, battle.player.hp_lag.from_value], held, "it waits")
	check_gt(battle.player.pause_menu.layer, 0, "under the menu")
	# The pile viewer's cards are at 10 (Card.view).
	for shown: CanvasItem in [battle.effects.edge, battle.effects.slash, battle.effects.bits] as Array[CanvasItem]:
		check_lt(shown.z_index, 10, "and under a pile being looked through")
	battle.player.pause_menu.call("_on_resume_button_pressed")
	await _until_clean(battle, "resumed")


func test_the_main_menu_in_the_middle_of_it() -> void:
	var battle: BattleScene = await _in_a_hit()
	tree.current_scene = battle
	battle._on_btn_main_menu_pressed()
	await settle()
	check(not is_instance_valid(battle), "the battle is gone, with all of it")
	var menu: Node = tree.current_scene
	tree.current_scene = null
	menu.queue_free()
	await tree.process_frame
