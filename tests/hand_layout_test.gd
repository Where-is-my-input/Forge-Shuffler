extends WimiTestCase
## The window may grow while the battle still draws in a 1152x648 view.

const VIEW_SIZE: Vector2 = Vector2(1152, 648)
# Scenes/card.tscn uses a centred 108x150 RectangleShape2D.
const CARD_HALF_SIZE: Vector2 = Vector2(54, 75)
const DEFAULT_POSITIONS: Array[Vector2] = [
	Vector2(686.6428, 524.1884),
	Vector2(576.0, 518.4),
	Vector2(465.3572, 524.1884),
]

var _original_window_size: Vector2i
var _errors: WimiErrorLog = WimiErrorLog.new()


func before_each() -> void:
	_original_window_size = tree.root.size
	Engine.time_scale = 1.0
	_errors.include_engine_errors = true
	OS.add_logger(_errors)


func after_each() -> void:
	tree.root.size = _original_window_size
	Engine.time_scale = 1.0
	await settle()
	OS.remove_logger(_errors)
	var errors: PackedStringArray = _errors.take()
	check(errors.is_empty(), "battle opens without script or engine errors: %s" % "\n".join(errors))


func test_default_window_keeps_existing_hand_positions() -> void:
	var battle: Node2D = await _open_battle(Vector2i(1152, 648))
	_check_hand_inside_view(battle)
	var cards: Node = battle.get_node("GameScene/Player/Cards")
	if cards.get_child_count() == DEFAULT_POSITIONS.size():
		for index: int in DEFAULT_POSITIONS.size():
			var card: Node2D = cards.get_child(index) as Node2D
			check_near(card.global_position, DEFAULT_POSITIONS[index], 0.001,
				"default hand position %d is unchanged" % index)


func test_large_window_keeps_whole_hand_inside_view() -> void:
	var battle: Node2D = await _open_battle(Vector2i(1920, 1080))
	_check_hand_inside_view(battle)


func _open_battle(window_size: Vector2i) -> Node2D:
	# DisplayServer resizing alone may be ignored headless. Window.size works
	# headless too, and must be set before Player's @onready layout runs.
	tree.root.size = window_size
	await settle()
	check_eq(tree.root.size, window_size, "window resized before opening battle")
	var scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
	var battle: Node2D = add_node(scene.instantiate()) as Node2D
	await settle()
	check_eq(battle.get_viewport_rect().size, VIEW_SIZE, "game view stays 1152x648")
	var hand: HandCards = battle.get_node("GameScene/Player/Cards") as HandCards
	check(await wait_until(func() -> bool: return hand.phase == HandCards.Phase.READY), "the hand is dealt")
	return battle


func _check_hand_inside_view(battle: Node2D) -> void:
	var cards: Node = battle.get_node_or_null("GameScene/Player/Cards")
	if not check(cards != null, "player has a hand"):
		return
	check_eq(cards.get_child_count(), 3, "opening draw deals three cards")
	var view: Rect2 = Rect2(Vector2.ZERO, VIEW_SIZE)
	var centre_bounds: Rect2 = Rect2(CARD_HALF_SIZE, VIEW_SIZE - CARD_HALF_SIZE * 2.0)
	for card: Node2D in cards.get_children():
		var centre: Vector2 = card.global_position
		check(card.is_visible_in_tree(), "drawn card is visible")
		check(centre_bounds.has_point(centre), "card centre %s is well inside the view" % centre)
		var leaning: Rect2 = card.global_transform * Rect2(-CARD_HALF_SIZE, CARD_HALF_SIZE * 2.0)
		check(view.encloses(leaning), "the whole leaning card %s is inside the view" % leaning)
