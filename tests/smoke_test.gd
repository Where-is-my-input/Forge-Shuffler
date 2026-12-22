extends WimiTestCase
## Open each screen with its real scripts, autoload and opening draw.

var _errors: WimiErrorLog = WimiErrorLog.new()


func before_each() -> void:
	Engine.time_scale = 1.0
	# Missing $Node lookups are engine errors, not SCRIPT ERRORs.
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	Engine.time_scale = 1.0
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "screens open without script or engine errors: %s" % "\n".join(errors))


func test_main_menu() -> void:
	var scene: PackedScene = load("res://Scenes/main_menu.tscn") as PackedScene
	var menu: Control = add_node(scene.instantiate()) as Control
	await settle()
	check(menu.is_visible_in_tree(), "main menu is visible")
	var logo: Sprite2D = menu.get_node_or_null("sprLogo") as Sprite2D
	var background: Sprite2D = menu.get_node_or_null("sprBackground") as Sprite2D
	check(logo != null and logo.is_visible_in_tree() and logo.texture != null, "menu shows its logo")
	check(background != null and background.is_visible_in_tree() and background.texture != null, "menu shows the forge background")
	var play: Button = menu.get_node_or_null("VBoxContainer/btnPlay") as Button
	check(play != null and play.is_visible_in_tree(), "Play button is visible")


func test_battle() -> void:
	var scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
	var battle: Node2D = add_node(scene.instantiate()) as Node2D
	await settle()
	var game: Node2D = battle.get_node_or_null("GameScene") as Node2D
	check(game != null and game.is_visible_in_tree(), "battle is visible")
	var cards: Node = battle.get_node_or_null("GameScene/Player/Cards")
	if check(cards != null, "player has a hand"):
		check_eq(cards.get_child_count(), 3, "opening draw deals three cards")
		check(await wait_until(func() -> bool: return (cards as HandCards).phase == HandCards.Phase.READY), "the cards land in the hand")
		for card: Node in cards.get_children():
			check((card as CanvasItem).is_visible_in_tree(), "drawn card is visible")
	var enemies: Node = battle.get_node_or_null("GameScene/Enemies")
	if check(enemies != null, "battle has an enemy container"):
		check_eq(enemies.get_child_count(), 1, "opening enemy is instanced")
	check_eq(Engine.time_scale, 1.0, "battle runs at normal speed")


func test_forge() -> void:
	var scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
	var battle: Node2D = add_node(scene.instantiate()) as Node2D
	await settle()
	battle.call("endFloor", true)
	await settle()
	var forge: Node2D = battle.get_node_or_null("Forge") as Node2D
	check(forge != null and forge.is_visible_in_tree(), "finishing a floor opens the forge")
	var deck: Node = battle.get_node_or_null("GameScene/Player/Deck/DeckCards")
	if check(deck != null, "forge has the player's deck"):
		check_eq(deck.get_child_count(), 15, "forge shows the whole starting deck")
		# Forge.viewCards gives each card a slot with its buttons.
		for card: Node in deck.get_children():
			check((card as CanvasItem).is_visible_in_tree(), "deck card is shown for forging")
			var slot: Node = battle.get_node_or_null("Forge/ui/slots").get_child(card.get_index())
			check((slot.get_node("btnUpgrade") as Button).is_visible_in_tree(), "card has visible forge controls")
	var proceed: Button = battle.get_node_or_null("Forge/ui/continue") as Button
	check(proceed != null and proceed.is_visible_in_tree(), "forge Continue button is visible")


func test_credits() -> void:
	var scene: PackedScene = load("res://Scenes/credits.tscn") as PackedScene
	var credits: Node2D = add_node(scene.instantiate()) as Node2D
	await settle()
	check(credits.is_visible_in_tree(), "credits screen is visible")
	var back: Button = credits.get_node_or_null("Page/btnBack") as Button
	check(back != null and back.is_visible_in_tree(), "credits Back button is visible")
	var text: WimiTextScroll = credits.get_node_or_null("Page/Text") as WimiTextScroll
	check(text != null and text.is_visible_in_tree() and text.label.text.begins_with("Art:"), "art credits are displayed")
