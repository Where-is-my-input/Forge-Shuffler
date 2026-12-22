extends WimiTestCase
## N11: what a hit looks like. In the real battle scene: the numbers and words
## that pop when a card lands, the enemy hits you or you bleed, their sizes and
## that they never sit on each other; the enemy's flash and recoil; the view's
## shake, stronger with the damage and gone in under half a second; and the
## game's clock, right again after every hit stop.

const MAX_HP: int = 100

var _battle_scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	# A hit stop still running would put its clock back in the next test.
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
func _open_battle(kind: EnemyData.Kind = EnemyData.Kind.CHUPA_CU, variant: int = 1, attack: int = 10) -> BattleScene:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	Global.rng = rng
	var battle: BattleScene = add_node(_battle_scene.instantiate()) as BattleScene
	var model: BattleModel = battle.battle
	model.player.max_hp = MAX_HP
	model.player.hp = 60
	model.enemy.kind = kind
	model.enemy.variant = variant
	model.enemy.attack = attack
	model.enemy.max_hp = MAX_HP
	model.enemy.hp = 60
	battle.enemies.current().setup(model.enemy)
	battle.player.updateHUD()
	battle.player.cards.finishMotion()
	await tree.process_frame
	return battle


## Makes the hand's first card this one, and plays it.
func _play(battle: BattleScene, kind: CardData.Kind, power: int) -> Card:
	var card: Card = battle.player.cards.get_child(0) as Card
	card.data.kind = kind
	card.data.power = power
	card.data.buff_active = false
	battle.player.cards.cardAction(card)
	return card


func _land(card: Card) -> void:
	check(await wait_until(func() -> bool: return card.motion == Card.Motion.NONE), "the card lands")


## The enemy's turn now, with a hit that rolls `roll`.
func _enemy_hits(battle: BattleScene, roll: int) -> void:
	var enemy: EnemyData = battle.battle.enemy
	var twin: RandomNumberGenerator = RandomNumberGenerator.new()
	for seed_value: int in 2000:
		twin.seed = seed_value
		if BattleRules.roll_enemy_hit(twin, enemy) == roll:
			battle.battle.rng.seed = seed_value
			battle.enemies.playTurn()
			return
	fail("no seed rolls a hit of %d" % roll)


func _texts(battle: BattleScene) -> Array[String]:
	var texts: Array[String] = []
	for pop: WimiPopText in battle.pops.pops():
		texts.append(pop.text)
	return texts


func _font_size(pop: WimiPopText) -> int:
	return pop.get_theme_font_size(&"font_size")


func _color(pop: WimiPopText) -> Color:
	return pop.get_theme_color(&"font_color")


## Follows the pops frame by frame until they are gone: never one on another,
## never off the view.
func _check_apart_until_gone(battle: BattleScene, label: String) -> void:
	var view: Rect2 = battle.get_viewport_rect()
	var touched: int = 0
	var outside: int = 0
	while not battle.pops.pops().is_empty():
		var pops: Array[WimiPopText] = battle.pops.pops()
		for i: int in pops.size():
			var rect: Rect2 = pops[i].get_global_rect()
			if not view.encloses(rect):
				outside += 1
			for j: int in i:
				if rect.intersects(pops[j].get_global_rect()):
					touched += 1
		await tree.process_frame
	check_eq([touched, outside], [0, 0], "%s: the pops never touch, nor leave the view" % label)


## How white its figure is drawn. Null is a material nobody has set yet: the shader's 0.
func _flash(enemy: Enemy) -> float:
	var value: Variant = (enemy.figure.cutout.material_override as ShaderMaterial).get_shader_parameter(&"flash")
	return 0.0 if value == null else value


func _check_view_at_rest(battle: BattleScene, label: String) -> void:
	check_eq(battle.camera.shake.trauma, 0.0, "%s: nothing shakes" % label)
	check_near(battle.camera.offset, Vector2.ZERO, 0.0001, "%s: the camera is in its place" % label)
	check(tree.root.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "%s: the view is the game's own" % label)


# --- Your card hits the enemy ------------------------------------------------

func test_a_card_shows_its_hit_when_it_lands() -> void:
	var sizes: Array[int] = []
	for power: int in [2, 29]:
		var battle: BattleScene = await _open_battle(EnemyData.Kind.GREATO_DOGGO)
		_check_view_at_rest(battle, "before")
		var enemy: Enemy = battle.enemies.current()
		var expected: Dictionary = BattleRules.preview_card(_made(CardData.Kind.MAGIC, power), battle.battle.player, battle.battle.enemy)
		var damage: int = expected["enemy_damage"]
		var big: bool = damage >= MAX_HP * BattleScene.BIG_HIT_SHARE
		var label: String = "a hit of %d" % damage
		var card: Card = _play(battle, CardData.Kind.MAGIC, power)
		check_eq(battle.battle.enemy.hp, expected["enemy_hp_after"], "%s: the model is there at the click" % label)
		check_eq([_texts(battle), enemy.hp_label.text, _flash(enemy)], [[] as Array[String], "60/100", 0.0], "%s: nothing shows while the card flies" % label)

		await _land(card)
		check_eq(_texts(battle), ["×2!", "−%d" % damage] as Array[String], "%s: the weakness and the damage pop" % label)
		check_eq(enemy.hp_label.text, "%d/100" % battle.battle.enemy.hp, "%s: its HP follows" % label)
		check_gt(_flash(enemy), 0.9, "%s: it is white" % label)
		check_lt(battle.stage.screenOf(enemy.figure.position).y, Enemy.REST_FEET.y - 4.0, "%s: and knocked back" % label)
		check_eq(enemy.figure.gone, 0.0, "%s: not blinked out" % label)
		check_eq(WimiHitStop.is_active(), big, "%s: the game holds still for a big hit only" % label)
		check_eq(Engine.time_scale < 1.0, big, "%s: by its clock" % label)
		check_eq(battle.camera.shake.trauma > 0.0, big, "%s: which shakes a little too" % label)
		var pops: Array[WimiPopText] = battle.pops.pops()
		check_gt(_font_size(pops[0]), _font_size(pops[1]), "%s: ×2! is the bigger one" % label)
		sizes.append(_font_size(pops[1]))
		check(pops.all(func(pop: WimiPopText) -> bool: return pop.mouse_filter == Control.MOUSE_FILTER_IGNORE), "%s: they don't take the mouse" % label)

		await _check_apart_until_gone(battle, label)
		check_eq(Engine.time_scale, 1.0, "%s: the clock is back" % label)
		check_eq([_flash(enemy), enemy.atRest()], [0.0, true], "%s: and so is the enemy" % label)
		_check_view_at_rest(battle, label + ", after")
		battle.queue_free()
		await tree.process_frame
	check_gt(sizes[1], sizes[0], "a bigger hit pops a bigger number")


func _made(kind: CardData.Kind, power: int) -> CardData:
	var card: CardData = CardData.new()
	card.kind = kind
	card.power = power
	return card


func test_no_weakness_no_times() -> void:
	var battle: BattleScene = await _open_battle(EnemyData.Kind.GREATO_DOGGO, 0)
	# ×1.5 on a power of 1 is still 1.
	await _land(_play(battle, CardData.Kind.MAGIC, 1))
	check_eq(_texts(battle), ["−1"] as Array[String], "a weakness that changed nothing isn't shown")


func test_a_killing_hit_ends_the_floor_at_the_click_and_fades() -> void:
	var battle: BattleScene = await _open_battle()
	var enemy: Enemy = battle.enemies.current()
	watch_signals(Global)
	var card: Card = _play(battle, CardData.Kind.ATTACK, 60)
	check_signal_count(Global, &"enemyDead", 1, "the floor's 3 s start at the click")
	await _land(card)
	check_eq(enemy.hp_label.text, "0/100", "dead")
	var alphas: Array[float] = []
	for i: int in 45:
		await tree.process_frame
		alphas.append(1.0 - enemy.figure.gone)
	check(await wait_until(func() -> bool: return enemy.figure.gone > 0.2), "it fades out")
	var sorted: Array[float] = alphas.duplicate()
	sorted.sort()
	sorted.reverse()
	check_eq(alphas, sorted, "the flash never brings it back")


func test_opening_a_pile_mid_flight_lands_the_hit() -> void:
	var battle: BattleScene = await _open_battle()
	_play(battle, CardData.Kind.ATTACK, 5)
	battle.player.viewCards(battle.player.cemetery.getCards())
	check_eq([_texts(battle), battle.enemies.current().hp_label.text], [["−5"] as Array[String], "55/100"], "the hit shows at once")
	await tree.create_timer(HandCards.PLAY_SECONDS + 0.1).timeout
	check_eq(_texts(battle), ["−5"] as Array[String], "and only once")


# --- Heals and block ---------------------------------------------------------

func test_heals_and_block_pop_what_was_gained() -> void:
	var battle: BattleScene = await _open_battle(EnemyData.Kind.CHUPA_CU, 1)
	var expected: Dictionary = BattleRules.preview_card(_made(CardData.Kind.HEAL, 20), battle.battle.player, battle.battle.enemy)
	await _land(_play(battle, CardData.Kind.HEAL, 20))
	var pops: Array[WimiPopText] = battle.pops.pops()
	check_eq(_texts(battle), ["+%d" % expected["enemy_heal_gained"], "+%d" % expected["heal_gained"]] as Array[String], "what it stole, and what you got")
	check_eq([_color(pops[0]), _color(pops[1])], [HitPops.HEAL_COLOR, HitPops.HEAL_COLOR], "both as heals")
	check(pops[0].position.x > battle.enemies.current().middle().x - 100.0, "its own on it")
	check_lt(pops[1].position.x, 400.0, "yours by your HP bar")
	battle.queue_free()

	battle = await _open_battle(EnemyData.Kind.ORC)
	battle.battle.player.hp = MAX_HP
	await _land(_play(battle, CardData.Kind.HEAL, 4))
	check_eq(_texts(battle), ["+0"] as Array[String], "at full HP a heal gives nothing, and says so")
	battle.queue_free()

	battle = await _open_battle(EnemyData.Kind.ORC)
	battle.battle.player.block = 1
	await _land(_play(battle, CardData.Kind.BLOCK, 5))
	check_eq(_texts(battle), ["Block +2"] as Array[String], "the block that fitted")
	check_eq(battle.player.lbl_block.text, "Block 3/3", "as the shield says")


# --- The enemy hits you ------------------------------------------------------

func test_every_way_a_hit_on_you_can_go() -> void:
	# The enemy, your block, the roll, and what pops, the first on top.
	var cases: Array[Array] = [
		["a miss", EnemyData.Kind.ORC, 2, 0, 3, 0, ["Miss"]],
		["a hit", EnemyData.Kind.CHUPA_CU, 1, 10, 0, 12, ["−12"]],
		["covered", EnemyData.Kind.CHUPA_CU, 1, 5, 9, 8, ["Blocked"]],
		["covered, but for a tenth", EnemyData.Kind.CHUPA_CU, 1, 10, 20, 15, ["Blocked", "−1"]],
		["halved", EnemyData.Kind.CHUPA_CU, 1, 10, 2, 12, ["−6"]],
		["the block broken", EnemyData.Kind.ORC, 2, 40, 3, 41, ["Block broken", "−2"]],
		["the block broken for nothing", EnemyData.Kind.ORC, 2, 10, 3, 12, ["Block broken"]],
	]
	for case: Array in cases:
		var label: String = case[0]
		var kind: EnemyData.Kind = case[1]
		var variant: int = case[2]
		var attack: int = case[3]
		var battle: BattleScene = await _open_battle(kind, variant, attack)
		var you: PlayerState = battle.battle.player
		you.max_block = 20
		you.block = case[4]
		var roll: int = case[5]
		var hit: Dictionary = BattleRules.preview_enemy_hit(you, battle.battle.enemy, roll)
		_enemy_hits(battle, roll)
		var expected: Array[String] = []
		var words: Array = case[6]
		expected.assign(words)
		check_eq(_texts(battle), expected, "%s: %s" % [label, expected])
		var damage: int = hit["damage"]
		check_eq(expected.has("−%d" % damage), damage > 0, "%s: the number is the HP it took" % label)
		check_eq(battle.player.hp_label.text, "%d/100" % (60 - damage), "%s: so says your bar" % label)
		check_near(battle.camera.shake.trauma, BattleCamera.strengthFor(damage, MAX_HP) if damage > 0 else 0.0, 0.0001, "%s: it shakes as hard as it hurt" % label)
		battle.queue_free()
		await tree.process_frame


func test_the_shake_grows_with_the_damage_and_ends_at_rest() -> void:
	var before: float = 0.0
	for roll: int in [4, 20, 45]:
		var battle: BattleScene = await _open_battle(EnemyData.Kind.CHUPA_CU, 1, roll)
		_enemy_hits(battle, roll)
		var strength: float = battle.camera.shake.trauma
		check_gt(strength, before, "a hit of %d shakes harder" % roll)
		check_le(strength, 1.0, "but never past the hardest")
		before = strength
		var seconds: float = 0.0
		var moved: float = 0.0
		var hand: Array[Vector2] = [battle.player.handPosition(0), (battle.player.hp).get_global_rect().position]
		while battle.camera.shake.trauma > 0.0:
			await tree.process_frame
			seconds += battle.get_process_delta_time()
			moved = maxf(moved, tree.root.canvas_transform.origin.length())
			check_le(battle.camera.offset.length(), 17.0, "a few pixels")
		check_gt(moved, 0.5, "the whole view moves (%.1f px)" % moved)
		check_lt(seconds, 0.5, "for less than half a second")
		check_eq([battle.player.handPosition(0), battle.player.hp.get_global_rect().position], hand, "the hand's places and the bars stay where they are in it")
		_check_view_at_rest(battle, "after a hit of %d" % roll)
		battle.queue_free()
		await tree.process_frame


func test_a_bleed_tick_and_the_hit_after_it_pop_apart() -> void:
	var battle: BattleScene = await _open_battle(EnemyData.Kind.CHUPA_CU, 1, 30)
	battle.battle.player.bleeding = true
	battle.battle.player.bleeding_turns = 2
	battle.player.popBlock({"block_gain": 2})
	await tree.create_timer(0.3).timeout
	battle.player.bleed()
	_enemy_hits(battle, 31)
	check_eq(_texts(battle), ["Block +2", "−10", "−31"] as Array[String], "the block, the tick, the hit")
	var pops: Array[WimiPopText] = battle.pops.pops()
	check_eq([_color(pops[1]), _color(pops[2])], [HitPops.BLEED_COLOR, HitPops.DAMAGE_COLOR], "the tick in the bleed's colour")
	check_gt(_font_size(pops[2]), _font_size(pops[1]), "the harder one is bigger")
	await _check_apart_until_gone(battle, "three at once")


# --- The clock and the view, whatever opens ----------------------------------

## A battle caught in the hit stop of a big hit.
func _in_a_hit_stop() -> BattleScene:
	var battle: BattleScene = await _open_battle()
	await _land(_play(battle, CardData.Kind.ATTACK, 45))
	check(WimiHitStop.is_active() and Engine.time_scale < 0.5, "in a hit stop")
	return battle


func _hit_stop_ends() -> void:
	check(await wait_until(func() -> bool: return not WimiHitStop.is_active(), 1.0), "the hit stop ends")


func test_two_hit_stops_in_a_row_leave_the_clock_right() -> void:
	var battle: BattleScene = await _in_a_hit_stop()
	battle.hitStop()
	await _hit_stop_ends()
	check_eq(Engine.time_scale, 1.0, "the clock is back")


func test_pausing_in_a_hit_stop_stays_paused() -> void:
	var battle: BattleScene = await _in_a_hit_stop()
	var esc: InputEventAction = InputEventAction.new()
	esc.action = &"Pause_Exit"
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(2)
	Input.action_release("Pause_Exit")
	check(battle.player.pause_menu.visible, "Esc pauses")
	_check_view_at_rest(battle, "paused")
	await _hit_stop_ends()
	await tree.process_frame
	check_eq(Engine.time_scale, 0.0, "still paused after the hit stop")
	battle.player.pause_menu.call("_on_resume_button_pressed")
	check_eq(Engine.time_scale, 1.0, "Resume starts the clock")


func test_resuming_inside_the_same_hit_stop() -> void:
	var battle: BattleScene = await _in_a_hit_stop()
	Engine.time_scale = 0.0
	battle.player.pause_menu.visible = true
	battle.player.pause_menu.call("_on_resume_button_pressed")
	await _hit_stop_ends()
	check_eq(Engine.time_scale, 1.0, "the clock runs")


func test_the_main_menu_in_a_hit_stop() -> void:
	var battle: BattleScene = await _in_a_hit_stop()
	tree.current_scene = battle
	battle.camera.shakeBy(1.0)
	await tree.process_frame
	check(not tree.root.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "and shaking")
	battle._on_btn_main_menu_pressed()
	await settle()
	check(not is_instance_valid(battle), "the battle is gone")
	await _hit_stop_ends()
	await tree.process_frame
	check_eq(Engine.time_scale, 1.0, "the menu's clock runs")
	check_eq(tree.root.canvas_transform, Transform2D.IDENTITY, "the menu is where it belongs")
	var menu: Node = tree.current_scene
	tree.current_scene = null
	menu.queue_free()
	await tree.process_frame


func test_the_forge_and_game_over_open_on_a_still_view() -> void:
	for forge: bool in [true, false]:
		var battle: BattleScene = await _open_battle()
		battle.camera.shakeBy(1.0)
		await frames(2)
		check_ne(battle.camera.offset, Vector2.ZERO, "shaking")
		if forge:
			battle.endFloor(true)
		else:
			battle.gameOver()
		_check_view_at_rest(battle, "the forge" if forge else "game over")
		await frames(2)
		_check_view_at_rest(battle, "and stays")
		battle.queue_free()
		await tree.process_frame
