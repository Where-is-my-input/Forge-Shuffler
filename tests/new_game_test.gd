extends WimiTestCase
## Exercise the real menu transitions without replacing the test runner.

var _errors: WimiErrorLog = WimiErrorLog.new()
var _original_ores: int
var _original_regenerate: int
var _original_buff: int
var _original_deck: Variant
var _original_time_scale: float
var _original_scene: Node


func before_each() -> void:
	_original_ores = Global.ores
	_original_regenerate = Global.regenerateOres
	_original_buff = Global.buffLvlOres
	_original_deck = Global.deck
	_original_time_scale = Engine.time_scale
	_original_scene = tree.current_scene
	# Only the test's screens may be freed by change_scene_to_file/packed.
	tree.current_scene = null
	Engine.time_scale = 1.0
	Global.ores = 0
	Global.regenerateOres = 3
	Global.buffLvlOres = 5
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	if tree.current_scene != null:
		var scene: Node = tree.current_scene
		tree.current_scene = null
		scene.queue_free()
	await settle()
	tree.current_scene = _original_scene
	Global.ores = _original_ores
	Global.regenerateOres = _original_regenerate
	Global.buffLvlOres = _original_buff
	# A typed Global.deck refuses the freed deck of an earlier test.
	Global.deck = _original_deck if is_instance_valid(_original_deck) else null
	Engine.time_scale = _original_time_scale
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "menu transitions have no script or engine errors: %s" % "\n".join(errors))


func test_game_over_main_menu_play_resets_run_stocks() -> void:
	var battle: Node2D = await _open_battle()
	# Three cleared floors guarantee some ore even with random rewards.
	for index: int in 3:
		battle.call("endFloor", true)
		await settle()
		if index < 2:
			battle.call("continueGameScene")
			await settle()
	check(Global.ores > 0, "cleared floors earned ore")
	Global.regenerateOres -= 1
	Global.buffLvlOres -= 1
	battle.call("gameOver")
	battle.call("_on_btn_main_menu_pressed")
	await settle()
	if not check(tree.current_scene is Control, "Game Over opens the main menu"):
		return
	tree.current_scene.call("_on_btn_play_pressed")
	await settle()
	check_eq(tree.current_scene.scene_file_path, "res://Scenes/main.tscn", "Play opens a new battle")
	check_eq(Global.ores, 0, "new game starts with no ore")
	check_eq(Global.regenerateOres, 3, "new game replenishes regenerate ore")
	check_eq(Global.buffLvlOres, 5, "new game replenishes buff ore")
	var model: BattleModel = (tree.current_scene as BattleScene).battle
	check_eq([model.current_floor, model.record, model.beat_record()], [0, 0, false], "from floor 0, with no record yet")


func test_restart_after_game_over_keeps_stocks_and_deck() -> void:
	var battle: Node2D = await _open_battle()
	Global.ores = 17
	Global.regenerateOres = 2
	Global.buffLvlOres = 4
	var player: Node = battle.get_node("GameScene/Player")
	player.call("gameOver")
	battle.call("gameOver")
	var deck: Node = player.get_node("Deck")
	var cards: Array[Node] = player.get_node("Deck/DeckCards").get_children()
	check_eq(cards.size(), 15, "game over gathers the existing deck")
	# An upgrade must survive too, not just the number of cards.
	(cards[0] as Card).data.power = 42
	battle.call("_on_btn_restart_pressed")
	await settle()
	check_eq(Global.ores, 17, "Restart keeps ore")
	check_eq(Global.regenerateOres, 2, "Restart keeps regenerate ore")
	check_eq(Global.buffLvlOres, 4, "Restart keeps buff ore")
	check_eq(Global.deck, deck, "Restart keeps the same deck")
	check_eq(deck.get_node("DeckCards").get_children(), cards, "Restart keeps every card")
	check_eq((cards[0] as Card).data.power, 42, "Restart keeps card upgrades")
	check((battle.get_node("GameScene") as CanvasItem).visible, "Restart returns to battle")


func test_pause_main_menu_restores_normal_speed_then_play_resets_stocks() -> void:
	var battle: Node2D = await _open_battle()
	Global.ores = 23
	Global.regenerateOres = 1
	Global.buffLvlOres = 2
	var pause: CanvasLayer = battle.get_node("GameScene/Player/PauseMenu") as CanvasLayer
	# Same pause state as Player.PauseGame, without synthesizing keyboard input.
	Engine.time_scale = 0.0
	pause.visible = true
	pause.call("_on_main_menu_button_pressed")
	await settle()
	if not check(tree.current_scene is Control, "pause opens the main menu"):
		return
	check_eq(Engine.time_scale, 1.0, "main menu runs at normal speed after pausing")
	tree.current_scene.call("_on_btn_play_pressed")
	await settle()
	check_eq(Global.ores, 0, "Play after pausing resets ore")
	check_eq(Global.regenerateOres, 3, "Play after pausing replenishes regenerate ore")
	check_eq(Global.buffLvlOres, 5, "Play after pausing replenishes buff ore")


func _open_battle() -> Node2D:
	var scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
	var battle: Node2D = add_node(scene.instantiate()) as Node2D
	tree.current_scene = battle
	await settle()
	return battle
