extends RefCounted
## tools/shot.gd's work: opens a scene (by default a seeded battle), sets it up
## as the options say and saves a PNG. Options are in shot.gd.

const KIND_NAMES: Array[String] = ["chupa", "doggo", "samara", "orc"]
## Each enemy's drawing in Art/, by kind, then variant.
const DRAWINGS: Array[Array] = [["chupa_cu", "chupa_cu2", "chupa_cu3"], ["GreatoDoggo", "GreatoDoggo2", "GreatoDoggo3"],
	["mina_maluca", "samara2", "samara3"], ["orc", "orc2", "orc3"]]
const CARD_KIND_NAMES: Array[String] = ["attack", "heal", "magic", "block"]
const BUFF_NAMES: Array[String] = ["block", "maxhp", "bleed"]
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
	# Set by hand: the real mouse, moving, would take over again.
	if _options.has("device"):
		_tree.root.window_input.disconnect(Controls.noteInput)
		Controls.use(WimiMenuKeys.Kind.PAD if _option("device", "") == "pad" else WimiMenuKeys.Kind.KEYBOARD)
	var scene: PackedScene = load(_option("scene", "res://Scenes/main.tscn")) as PackedScene
	var opened: Node = scene.instantiate()
	_tree.root.add_child(opened)
	_tree.current_scene = opened
	await _tree.process_frame
	await _tree.process_frame
	var battle: BattleScene = opened as BattleScene
	if battle != null and _options.has("pixel"):
		battle.stage.pixelSize = _option("pixel", "3").to_int()
	if battle != null and _options.has("attack"):
		battle.battle.enemy.attack = _option("attack", "1").to_int()
		battle.enemies.current().setup(battle.battle.enemy)
	if battle != null:
		_set_numbers(battle)
		if _options.has("shuffle"):
			_deal_after_reshuffle(battle)
		elif _options.has("play") or not _options.has("frames"):
			battle.player.cards.finishMotion()
	if battle != null and _options.has("take"):
		var take: PackedStringArray = _option("take", "idle:0").split(":")
		var posed: Enemy = battle.enemies.current()
		_hold(posed, StringName(take[0]), take[1].to_float())
		posed.figure.model.rotation_degrees.y = _option("turn", "0").to_float()
	if battle != null and _options.has("card"):
		_lift_card(battle, _option("card", "0").to_int())
	if battle != null and _options.has("play"):
		await _tree.create_timer(_option("play-at", "0").to_float()).timeout
		var hand: HandCards = battle.get_node("GameScene/Player/Cards") as HandCards
		hand.cardAction(hand.get_child(_option("play", "0").to_int()) as Card)
		if _options.has("hit"):
			_seed_hit(battle, _option("hit", "0").to_int())
	if battle != null and _options.has("then"):
		_play_next(battle, _option("then", "0").to_int())
	if battle != null and _options.has("forge"):
		_open_forge(battle)
		if _options.has("forge-do"):
			await _tree.process_frame
			_forge_do(battle, _option("forge-do", ""), _option("slot", "0").to_int())
	if battle != null and _options.has("game-over"):
		_end_run(battle, _option("game-over", "0").to_int())
	if battle != null and _options.has("pause"):
		Engine.time_scale = 0.0
		battle.player.pause_menu.visible = true
	if _options.has("press"):
		var button: BaseButton = opened.get_node(_option("press", "")) as BaseButton
		if button.has_method(&"_pressed"):
			button.call(&"_pressed")  # A pile: it has no signal connected.
		button.pressed.emit()
	for step: String in _option("steps", "").split(",", false):
		await _press(step)
	if battle != null and _options.has("look"):
		return await _save_look(battle)
	if battle != null and _options.has("roster"):
		return await _save_roster(battle)
	if _options.has("frames"):
		return await _save_sheet(seed_value)
	# In real seconds: a paused battle has a time scale of 0.
	await _tree.create_timer(_option("wait", "0.5").to_float(), true, false, true).timeout
	if _options.has("hover"):
		await _hover(opened, _option("hover", ""))
	var path: String = WimiShot.out_dir("build/shots").path_join(_option("name", "shot.png"))
	var saved: Error = await WimiShot.save(_tree.root, path)
	if saved != OK:
		printerr("shot: nothing saved for %s (%s)" % [path, error_string(saved)])
		return 1
	print("shot: %s (seed %d)" % [ProjectSettings.globalize_path(path), seed_value])
	return 0


## Presses what the action `step` names, as a key or a pad button would.
func _press(step: String) -> void:
	var names: Dictionary[String, StringName] = {"pause": Controls.PAUSE, "continue": Controls.TO_CONTINUE}
	var event: InputEventAction = InputEventAction.new()
	event.action = names.get(step, StringName("ui_" + step))
	for down: bool in [true, false]:
		event.pressed = down
		_tree.root.push_input(event.duplicate() as InputEvent)
		await _tree.create_timer(0.05, true, false, true).timeout


## Plays on, without the enemy, to the turn that finds the deck empty, and deals it.
func _deal_after_reshuffle(battle: BattleScene) -> void:
	while true:
		battle.battle.discard_hand()
		battle.player.cards.killCards()
		var last: bool = battle.battle.draw_pile.is_empty()
		battle.player.draw(BattleRules.HAND_SIZE)
		if last:
			return
		battle.player.cards.finishMotion()


## Saves --frames frames, --every seconds of game time apart from --from on, in one picture,
## left to right, then down (WimiShot's contact sheet).
func _save_sheet(seed_value: int) -> int:
	var count: int = maxi(_option("frames", "6").to_int(), 1)
	var every: float = _option("every", "0.08").to_float()
	var crop: PackedStringArray = _option("crop", "").split("/")
	var part: Rect2i = Rect2i()
	if crop.size() == 4:
		part = Rect2i(crop[0].to_int(), crop[1].to_int(), crop[2].to_int(), crop[3].to_int())
	var path: String = WimiShot.out_dir("build/shots").path_join(_option("name", "shot.png"))
	# One frame alone is saved as big as it is.
	var columns: int = 1 if count == 1 else 3
	var cell_width: int = 0 if count == 1 else 640
	var saved: Error = await WimiShot.save_sheet(_tree.root, path, count, every, _option("from", "0").to_float(), part, columns, cell_width)
	if saved != OK:
		printerr("shot: nothing saved for %s (%s)" % [path, error_string(saved)])
		return 1
	print("shot: %s (seed %d, %d frames, %.2f s apart)" % [ProjectSettings.globalize_path(path), seed_value, count, every])
	return 0


## Saves every enemy at rest in one picture, a kind to a row and a variant to a column.
func _save_roster(battle: BattleScene) -> int:
	var images: Array[Image] = []
	await _tree.create_timer(_option("wait", "0.5").to_float()).timeout
	for kind: int in KIND_NAMES.size():
		for variant: int in 3:
			battle.battle.enemy.kind = kind as EnemyData.Kind
			battle.battle.enemy.variant = variant
			battle.enemies.current().setup(battle.battle.enemy)
			images.append_array(await WimiShot.capture(_tree.root, 1, 0.0, 0.1))
	var path: String = WimiShot.out_dir("build/shots").path_join(_option("name", "shot.png"))
	var saved: Error = WimiShot.save_image(WimiShot.grid(images, 3, 640), path)
	print("shot: %s (%d enemies, %s)" % [ProjectSettings.globalize_path(path), images.size(), error_string(saved)])
	return 0 if saved == OK else 1


## Plays the next hand's card `index`, a second and a half after it is dealt.
func _play_next(battle: BattleScene, index: int) -> void:
	while battle.battle.hand.is_empty():
		await _tree.process_frame
	await _tree.create_timer(1.5).timeout
	battle.player.cards.cardAction(battle.player.cards.get_child(index) as Card)


## Holds the enemy in this take, `seconds` in, where its moves have it at that moment.
func _hold(enemy: Enemy, take: StringName, seconds: float) -> void:
	enemy.rest()
	match take:
		EnemyFigure.DRAW_BACK:
			enemy.lungeSize = Enemy.DRAWN_BACK_SIZE
			enemy.lunge = Enemy.DRAWN_BACK
			enemy.lean = Enemy.DRAWN_BACK_LEAN
		EnemyFigure.STRIKE:
			enemy.reach()
			enemy.stopAttack()
		EnemyFigure.HIT:
			enemy.recoil = Enemy.RECOIL
		EnemyFigure.FALL:
			enemy.fall = pow(seconds / Enemy.FALL_SECONDS, 2.0)
	enemy.figure.play(take, seconds)
	enemy.figure.set_process(false)


## Nothing but the room and who stands in it.
func _clear_view(battle: BattleScene) -> void:
	for shown: Node in battle.game_scene.get_children():
		if shown is CanvasItem and shown != battle.stage and shown != battle.enemies:
			(shown as CanvasItem).visible = false
	var enemy: Enemy = battle.enemies.current()
	# Its bar and its panel come and go with it (Enemy.place()): out of the view, then.
	enemy.hp.position.y -= 5000.0
	enemy.intent_panel.position.y -= 5000.0
	for card: Node in battle.player.cards.get_children():
		(card as Card).visible = false
	battle.stage.driftStrength = 0.0


## Saves what --look asks for, a 3D enemy in the room without the cards and the bars:
## "variants", its three drawings each beside its model, as tall; or "takes", each take at
## its strongest moment.
func _save_look(battle: BattleScene) -> int:
	_clear_view(battle)
	var enemy: Enemy = battle.enemies.current()
	var images: Array[Image] = []
	var labels: Array[String] = []
	var columns: int = 3
	if _option("look", "") == "variants":
		columns = 6
		# As wide as the widest of them needs: a beast on four legs is wider than it is tall.
		var cell: Vector2i = Vector2i(maxi(330, _shown(enemy.data).get_width() + 60), 430)
		for variant: int in 3:
			enemy.data.variant = variant
			enemy.setup(enemy.data)
			_hold(enemy, EnemyFigure.IDLE, 0.3)
			var number: String = ["I", "II", "III"][variant]
			images.append(_drawing(enemy.data, cell))
			labels.append("%s: the drawing" % number)
			images.append_array(await WimiShot.capture(_tree.root, 1, 0.0, 0.2, Rect2i(Vector2i(roundi(Enemy.REST_FEET.x - cell.x * 0.5), 0), cell)))
			labels.append("%s: in the game" % number)
	else:
		var moments: Array[Array] = [[EnemyFigure.IDLE, 0.4, "idle"], [EnemyFigure.DRAW_BACK, 0.3, "draw_back"],
			[EnemyFigure.STRIKE, Enemy.LUNGE_SECONDS, "strike, as it lands"], [EnemyFigure.STRIKE, 0.3, "strike, on past you (a miss)"],
			[EnemyFigure.HIT, 0.0, "hit"], [EnemyFigure.FALL, 0.45, "fall"]]
		for moment: Array in moments:
			var take: StringName = moment[0]
			var seconds: float = moment[1]
			_hold(enemy, take, seconds)
			if images.size() == 3:
				enemy.lunge = Enemy.PAST
				enemy.lungeSize = Enemy.PAST_SIZE
				enemy.lean = Enemy.PAST_LEAN
			images.append_array(await WimiShot.capture(_tree.root, 1, 0.0, 0.2, Rect2i(186, 0, 780, 648)))
			labels.append(str(moment[2]))
	var path: String = WimiShot.out_dir("build/shots").path_join(_option("name", "shot.png"))
	var saved: Error = await _save_labelled(images, labels, columns, path)
	print("shot: %s (%d pictures, %s)" % [ProjectSettings.globalize_path(path), images.size(), error_string(saved)])
	return 0 if saved == OK else 1


## The drawing of this enemy as the battle showed it when it was flat.
func _shown(data: EnemyData) -> Image:
	var drawing: Image = Image.load_from_file(ProjectSettings.globalize_path("res://Art/%s.png" % DRAWINGS[data.kind][data.variant]))
	drawing.convert(Image.FORMAT_RGBA8)
	drawing.fix_alpha_edges()
	var tall: int = roundi(EnemyFigure.TALL[data.kind])
	# It was shown a third taller than it was drawn.
	drawing.resize(roundi(tall * 0.7619 * drawing.get_width() / drawing.get_height()), tall, Image.INTERPOLATE_LANCZOS)
	return drawing


## The same on a plain ground.
func _drawing(data: EnemyData, cell: Vector2i) -> Image:
	var drawing: Image = _shown(data)
	var ground: Image = Image.create_empty(cell.x, cell.y, false, Image.FORMAT_RGBA8)
	ground.fill(Color8(58, 62, 74))
	ground.blend_rect(drawing, Rect2i(Vector2i.ZERO, drawing.get_size()), Vector2i(floori((cell.x - drawing.get_width()) / 2.0), 2))
	return ground


## The pictures in one, `columns` to a row, each with its label under it.
func _save_labelled(images: Array[Image], labels: Array[String], columns: int, path: String) -> Error:
	const LABEL: int = 40
	var cell: Vector2i = images[0].get_size()
	var page: SubViewport = SubViewport.new()
	page.size = Vector2i(cell.x * columns, (cell.y + LABEL) * ceili(images.size() / float(columns)))
	page.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_tree.root.add_child(page)
	for i: int in images.size():
		var at: Vector2 = Vector2((i % columns) * cell.x, floori(i / float(columns)) * (cell.y + LABEL))
		var shown: Sprite2D = Sprite2D.new()
		shown.texture = ImageTexture.create_from_image(images[i])
		shown.centered = false
		shown.position = at
		page.add_child(shown)
		var label: Label = Label.new()
		label.text = labels[i]
		label.add_theme_font_size_override(&"font_size", 24)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = at + Vector2(0, cell.y + 2)
		label.size = Vector2(cell.x, LABEL)
		page.add_child(label)
	return await WimiShot.save(page, path)


## Sets the HP, block and bleeding the options give, and shows them.
func _set_numbers(battle: BattleScene) -> void:
	var player: PlayerState = battle.battle.player
	var enemy: EnemyData = battle.battle.enemy
	var own_hp: Vector2i = _pair("hp", Vector2i(player.hp, player.max_hp))
	player.hp = own_hp.x
	player.max_hp = own_hp.y
	var block: Vector2i = _pair("block", Vector2i(player.block, player.max_block))
	player.block = block.x
	player.max_block = block.y
	if _options.has("bleeding"):
		player.bleeding = true
		player.bleeding_turns = _option("bleeding", "1").to_int()
	var enemy_hp: Vector2i = _pair("enemy-hp", Vector2i(enemy.hp, enemy.max_hp))
	enemy.hp = enemy_hp.x
	enemy.max_hp = enemy_hp.y
	if _options.has("floor"):
		battle.battle.current_floor = _option("floor", "0").to_int()
		battle.updateHUD()
	battle.player.updateHUD()
	battle.enemies.current().updateHud()


## Makes the enemy's next hit roll `roll`: nothing else rolls before it.
func _seed_hit(battle: BattleScene, roll: int) -> void:
	var twin: RandomNumberGenerator = RandomNumberGenerator.new()
	for seed_value: int in SEED_SEARCH:
		twin.seed = seed_value
		if BattleRules.roll_enemy_hit(twin, battle.battle.enemy) == roll:
			battle.battle.rng.seed = seed_value
			return
	printerr("shot: this enemy can't roll a hit of %d" % roll)


## Opens the forge on the floor, with the stock and the forged cards the options give.
func _open_forge(battle: BattleScene) -> void:
	battle.battle.current_floor = _option("floor", "1").to_int() - 1
	battle.endFloor(true)
	var counts: PackedStringArray = _option("forge", "").split("/")
	if counts.size() == 3:
		Global.stock.ores = counts[0].to_int()
		Global.stock.regenerate_ores = counts[1].to_int()
		Global.stock.buff_ores = counts[2].to_int()
	var cards: Array[Card] = battle.player.getDeckCards()
	for i: int in mini(_option("forged", "0").to_int(), cards.size()):
		var card: CardData = cards[i].data
		while card.buff_level <= i % 3:
			BattleRules.upgrade_card(card)
		cards[i].showData()
	battle.forge.refresh()


## You die on the floor the battle is on, the best floor of the runs before being `before`.
func _end_run(battle: BattleScene, before: int) -> void:
	battle.battle.record_before = before
	battle.battle.record = maxi(before, battle.battle.current_floor)
	battle.battle.player.hp = 0
	battle.updateHUD()
	battle.player.updateHUD()
	battle.player.gameOver()
	battle.gameOver()


## Presses one of the buttons under the forge's card `index`; "hold-..." keeps it down.
func _forge_do(battle: BattleScene, what: String, index: int) -> void:
	var slot: ForgeSlot = battle.forge.getSlots()[index]
	var card: CardData = slot.card.data
	match what.trim_prefix("hold-"):
		"unlock":
			while BattleRules.next_buff_level(card) > card.level + 1:
				BattleRules.upgrade_card(card)
			slot.card.showData()
			slot.hold(slot.upgrade)
		"upgrade":
			slot.hold(slot.upgrade)
		"buff":
			slot.hold(slot.buffLevelUp)
		"regenerate":
			slot.regenerate()
	if not what.begins_with("hold-"):
		slot.stopHolding()


## The option "6/10" as (6, 10), or `default`.
func _pair(key: String, default: Vector2i) -> Vector2i:
	var parts: PackedStringArray = _option(key, "").split("/")
	return Vector2i(parts[0].to_int(), parts[1].to_int()) if parts.size() == 2 else default


## Lifts the hand's card `index`, made the card the options say, the way pointing
## at it does. Not with a pushed mouse motion, as _hover(): in a window Godot
## asks the desktop where the mouse is, and drops a card it isn't on.
func _lift_card(battle: BattleScene, index: int) -> void:
	var card: Card = battle.player.cards.get_child(index) as Card
	if _options.has("card-kind"):
		card.data.kind = CARD_KIND_NAMES.find(_option("card-kind", "")) as CardData.Kind
	card.data.power = _option("power", str(card.data.power)).to_int()
	var buff: PackedStringArray = _option("buff", "").split(":")
	if buff.size() == 2:
		card.data.buff = BUFF_NAMES.find(buff[0]) as CardData.Buff
		card.data.buff_level = buff[1].to_int()
		card.data.buff_active = true
	card.setSprite()
	card.updateHUD()
	card.updateBuff()
	battle.player.cards.previewCard(card)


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
