extends RefCounted
## tools/shot.gd's work: opens a scene (by default a seeded battle), sets it up
## as the options say and saves a PNG. Options are in shot.gd.

const KIND_NAMES: Array[String] = ["chupa", "doggo", "samara", "orc"]
## How many seeds --kind/--variant look through.
const SEED_SEARCH: int = 5000

var _tree: SceneTree
var _options: Dictionary = {}


## Returns the exit code: 0 when the PNG was saved.
func run(tree: SceneTree, options: Dictionary) -> int:
	_tree = tree
	_options = options
	var seed_value: int = _option("seed", "1").to_int()
	var kind: int = _kind(_option("kind", ""))
	var variant: int = _option("variant", "-1").to_int()
	if kind >= 0 or variant >= 0:
		seed_value = _seed_for(seed_value, kind, variant)
		if seed_value < 0:
			printerr("shot: no seed in %d opens with kind %d, variant %d" % [SEED_SEARCH, kind, variant])
			return 1
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	Global.rng = rng
	var scene: PackedScene = load(_option("scene", "res://Scenes/main.tscn")) as PackedScene
	var opened: Node = scene.instantiate()
	_tree.root.add_child(opened)
	_tree.current_scene = opened
	await _tree.process_frame
	await _tree.process_frame
	var battle: BattleScene = opened as BattleScene
	if battle != null and _options.has("attack"):
		battle.battle.enemy.attack = _option("attack", "1").to_int()
		battle.enemies.current().setup(battle.battle.enemy)
	if battle != null and _options.has("play"):
		var hand: HandCards = battle.get_node("GameScene/Player/Cards") as HandCards
		hand.cardAction(hand.get_child(_option("play", "0").to_int()) as Card)
	await _tree.create_timer(_option("wait", "0.5").to_float()).timeout
	if _options.has("hover"):
		await _hover(opened, _option("hover", ""))
	var path: String = WimiShot.out_dir("build/shots").path_join(_option("name", "shot.png"))
	var saved: Error = await WimiShot.save(_tree.root, path)
	if saved != OK:
		printerr("shot: nothing saved for %s (%s)" % [path, error_string(saved)])
		return 1
	print("shot: %s (seed %d)" % [ProjectSettings.globalize_path(path), seed_value])
	return 0


func _option(key: String, default: String) -> String:
	var value: String = _options.get(key, default)
	return value


## "samara" or "2" → 2; "" → -1 (any kind).
func _kind(text: String) -> int:
	if text == "":
		return -1
	if text.is_valid_int():
		return text.to_int()
	return KIND_NAMES.find(text.to_lower())


## The first seed from `start` whose opening enemy has this kind and variant
## (-1: any), opening a model the way the battle scene opens: deck, hand, enemy.
func _seed_for(start: int, kind: int, variant: int) -> int:
	for seed_value: int in range(start, start + SEED_SEARCH):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_value
		var model: BattleModel = BattleModel.new(rng, OreStock.new())
		model.new_deck()
		model.draw()
		var enemy: EnemyData = model.new_enemy()
		if (kind < 0 or enemy.kind == kind) and (variant < 0 or enemy.variant == variant):
			return seed_value
	return -1


## Points the mouse at the middle of the Control at `path` and waits for its
## tooltip. The real mouse stays where it is: the motion is pushed to the game.
func _hover(opened: Node, path: String) -> void:
	var target: Node = null
	var battle: BattleScene = opened as BattleScene
	if battle != null and path.begins_with("enemy/"):
		target = battle.enemies.current().get_node_or_null(path.trim_prefix("enemy/"))
	else:
		target = opened.get_node_or_null(path)
	var control: Control = target as Control
	if control == null:
		printerr("shot: no Control at %s to hover" % path)
		return
	var delay: float = ProjectSettings.get_setting("gui/timers/tooltip_delay_sec", 0.5)
	# The real mouse leaving or crossing the window can cancel the tooltip: try again.
	for attempt: int in 3:
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = control.get_global_rect().get_center() + Vector2(attempt, 0)
		motion.global_position = motion.position
		_tree.root.push_input(motion)
		await _tree.create_timer(delay + 0.5).timeout
		if _tooltip_shown(_tree.root):
			return
	printerr("shot: no tooltip showed for %s" % path)


## Whether a tooltip popup is up anywhere under `node`, internal children
## included (where Godot hangs it depends on its version).
func _tooltip_shown(node: Node) -> bool:
	for child: Node in node.get_children(true):
		var popup: PopupPanel = child as PopupPanel
		if popup != null and popup.visible:
			return true
		if _tooltip_shown(child):
			return true
	return false
