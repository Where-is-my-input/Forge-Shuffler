extends WimiTestCase
## N7: your HP, block and bleeding in words, read from the real battle scene:
## "Block 1/3" with its rule on hover, "Bleeding: −1 HP for 3 turns" while you
## bleed, and HP numbers that stop at 0, yours and the enemy's.

const PLAYER: String = "GameScene/Player/"

var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_rng: RandomNumberGenerator
var _original_stock: Dictionary
var _original_deck: Variant


func before_each() -> void:
	_original_rng = Global.rng
	_original_stock = Global.stock.to_dict()
	_original_deck = Global.deck
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	Global.rng = _original_rng
	Global.ores = _original_stock["ores"]
	Global.regenerateOres = _original_stock["regenerate_ores"]
	Global.buffLvlOres = _original_stock["buff_ores"]
	Global.deck = _original_deck if is_instance_valid(_original_deck) else null
	Engine.time_scale = 1.0
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "no script or engine errors: %s" % "\n".join(errors))


func _open_battle() -> BattleScene:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	Global.rng = rng
	var scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
	var battle: BattleScene = add_node(scene.instantiate()) as BattleScene
	await settle()
	battle.player.cards.finishMotion()
	return battle


func _control(battle: BattleScene, path: String) -> Control:
	return battle.get_node(PLAYER + path) as Control


func _text(battle: BattleScene, path: String) -> String:
	return (battle.get_node(PLAYER + path) as Label).text


func _bleed(battle: BattleScene, turns: int) -> void:
	battle.battle.player.bleeding = true
	battle.battle.player.bleeding_turns = turns
	battle.player.updateHUD()


func test_block_reads_as_charges_with_its_rule_on_hover() -> void:
	var battle: BattleScene = await _open_battle()
	var you: PlayerState = battle.battle.player
	check_eq(_text(battle, "Block/lblBlock"), "Block 0/3", "no block at the start")
	you.block = 1
	battle.player.updateHUD()
	check_eq(_text(battle, "Block/lblBlock"), "Block 1/3", "one charge")
	you.block = 12
	you.max_block = 15
	battle.player.updateHUD()
	check_eq(_text(battle, "Block/lblBlock"), "Block 12/15", "a raised max")
	for path: String in ["Block/Shield", "Block/lblBlock"]:
		var control: Control = _control(battle, path)
		check(control.is_visible_in_tree(), "%s shows" % path)
		check_eq(control.tooltip_text, "Each hit uses one. A hit no bigger than your block does almost nothing; a bigger one is halved.", "%s: its hover text" % path)
		check_ne(control.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s takes the mouse" % path)
		check(control.has_method("_make_custom_tooltip"), "%s: on the wrapping hover panel" % path)
	# The hint is true: the rules it words.
	var at_block: Dictionary = BattleRules.preview_hit(you, 12)
	var over_block: Dictionary = BattleRules.preview_hit(you, 20)
	check_eq([at_block["damage"], at_block["block_after"]], [1, 11], "a hit as big as the block does 10% and uses one")
	check_eq([over_block["damage"], over_block["block_after"]], [10, 11], "a bigger one is halved and uses one")


func test_bleeding_says_how_much_and_how_long() -> void:
	var battle: BattleScene = await _open_battle()
	var you: PlayerState = battle.battle.player
	var line: Control = _control(battle, "Bleeding")
	check(not line.is_visible_in_tree(), "hidden when you don't bleed")
	_bleed(battle, 3)
	check(line.is_visible_in_tree(), "shows when you bleed")
	for turns: int in [3, 2, 1]:
		check_eq(_text(battle, "Bleeding/lblBleed"), "Bleeding: −1 HP for %d %s" % [turns, "turn" if turns == 1 else "turns"], "%d to go" % turns)
		battle.player.bleed()
		check_eq(_text(battle, "HP/hpLabel"), "%d/10" % (6 + turns), "the tick shows on the HP")
	check(not you.bleeding, "the third tick was the last")
	check(not line.is_visible_in_tree(), "and it hides the line at once")

	you.max_hp = 35
	_bleed(battle, 2)
	var hp_after: int = BattleRules.preview_bleed(you)["hp_after"]
	check_eq(_text(battle, "Bleeding/lblBleed"), "Bleeding: −%d HP for 2 turns" % (you.hp - hp_after), "what the next tick takes")
	# A weak bleeding hit can leave 0 turns: you still bleed once more.
	_bleed(battle, 0)
	check_eq(_text(battle, "Bleeding/lblBleed"), "Bleeding: −3 HP for 1 turn", "0 turns left is one more tick")
	battle.player.bleed()
	check(not line.is_visible_in_tree(), "and only one")


func test_a_buff_that_stops_the_bleeding_hides_the_line() -> void:
	var battle: BattleScene = await _open_battle()
	_bleed(battle, 1)
	var card: Card = battle.player.cards.get_child(0) as Card
	card.data.kind = CardData.Kind.ATTACK
	card.data.power = 1
	card.data.buff = CardData.Buff.BLEED
	card.data.buff_level = 1
	card.data.buff_active = true
	battle.player.cards.cardAction(card)
	check(_control(battle, "Bleeding").is_visible_in_tree(), "still there while the card flies")
	battle.player.cards.finishMotion()
	check(not _control(battle, "Bleeding").is_visible_in_tree(), "gone as the card lands")


func test_hp_never_reads_below_zero() -> void:
	var battle: BattleScene = await _open_battle()
	var you: PlayerState = battle.battle.player
	var enemy_node: Enemy = battle.enemies.current()
	var enemy_label: Label = enemy_node.get_node("HP/hpLabel") as Label
	battle.battle.enemy.hp = -7
	enemy_node.updateHud()
	check_eq(enemy_label.text, "0/%d" % battle.battle.enemy.max_hp, "the enemy's")
	you.max_hp = 30
	you.hp = 1
	_bleed(battle, 1)
	battle.player.bleed()
	check(you.hp < 0, "the killing tick leaves the model below 0")
	check_eq(_text(battle, "HP/hpLabel"), "0/30", "yours")


func test_the_hud_lines_do_not_overlap() -> void:
	var battle: BattleScene = await _open_battle()
	var you: PlayerState = battle.battle.player
	you.max_hp = 120
	you.max_block = 15
	you.block = 12
	_bleed(battle, 10)
	await frames(2)
	var hp: Rect2 = _control(battle, "HP").get_global_rect()
	var block: Rect2 = _control(battle, "Block").get_global_rect()
	var bleeding: Rect2 = _control(battle, "Bleeding").get_global_rect()
	var floor_label: Rect2 = (battle.get_node("GameScene/lblFloor") as Control).get_global_rect()
	check(hp.end.y <= block.position.y, "HP, then block: %s, %s" % [hp, block])
	check(block.end.y <= bleeding.position.y, "then bleeding: %s" % bleeding)
	check(bleeding.end.y <= floor_label.position.y, "then the floor: %s" % floor_label)
