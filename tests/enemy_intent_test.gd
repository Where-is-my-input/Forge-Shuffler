extends WimiTestCase
## N5: under the enemy's HP bar, its name, the hits it can land and its trait,
## the last two with a sentence on hover. For every kind and variant, at the
## attacks the floors give (the edge cases included), the lines on screen say
## what the rules do, worked out here roll by roll from BattleRules.

const NAMES: Array[String] = ["Chupa-Cu", "Greato Doggo", "Samara", "Orc"]
const NUMERALS: Array[String] = ["I", "II", "III"]
## Floor 0's attack (1), Samara III's edges (2, 3) and on up.
const ATTACKS: Array[int] = [1, 2, 3, 4, 5, 7, 10, 16, 25]
const VIEW: Rect2 = Rect2(0, 0, 1152, 648)
const NAME_PATH: String = "Intent/Lines/lblName"
const HIT_PATH: String = "Intent/Lines/Hit/lblHit"
const SWORD_PATH: String = "Intent/Lines/Hit/Sword"
const TRAIT_PATH: String = "Intent/Lines/lblTrait"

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


func _enemy(kind: int, variant: int, attack: int) -> EnemyData:
	var enemy: EnemyData = EnemyData.new()
	enemy.kind = kind as EnemyData.Kind
	enemy.variant = variant
	enemy.attack = attack
	return enemy


func _card(kind: CardData.Kind, power: int) -> CardData:
	var card: CardData = CardData.new()
	card.kind = kind
	card.power = power
	return card


func _yes(result: Dictionary, key: String) -> bool:
	var value: bool = result[key]
	return value


func _int(result: Dictionary, key: String) -> int:
	var value: int = result[key]
	return value


func _label(enemy_node: Node, path: String) -> String:
	return (enemy_node.get_node(path) as Label).text


func _tooltip(enemy_node: Node, path: String) -> String:
	return (enemy_node.get_node(path) as Control).tooltip_text


func _describe(enemy: EnemyData) -> String:
	return "%s %s at attack %d" % [NAMES[enemy.kind], NUMERALS[enemy.variant], enemy.attack]


## What the three lines must say about `enemy`, and the numbers the hover
## texts must give, worked out from the rules: every roll in its range is
## played against a fresh player (BattleRules.preview_enemy_hit) to see which
## land and which bleed or break block; a Heal and a Magic card of 100 show
## the healing it steals and its magic weakness. Also checks that a named
## threshold is true for every hit that lands.
func _expected(enemy: EnemyData) -> Dictionary:
	var label: String = _describe(enemy)
	var hit_range: Vector2i = BattleRules.enemy_hit_range(enemy)
	var rolls: int = hit_range.y - hit_range.x + 1
	var landing: Array[int] = []
	var triggering: Array[int] = []
	for roll: int in range(hit_range.x, hit_range.y + 1):
		var hit: Dictionary = BattleRules.preview_enemy_hit(PlayerState.new(), enemy, roll)
		if _yes(hit, "miss"):
			continue
		landing.append(roll)
		if _yes(hit, "bleeds") or _yes(hit, "breaks_block"):
			triggering.append(roll)
	var expected: Dictionary = {
		"name": "%s %s" % [NAMES[enemy.kind], NUMERALS[enemy.variant]],
		"hit": "Always misses",
		"hit_numbers": [] as Array[String],
		"trait_numbers": [] as Array[String],
	}
	var hit_numbers: Array[String] = expected["hit_numbers"]
	var trait_numbers: Array[String] = expected["trait_numbers"]
	if not landing.is_empty():
		var lowest: int = landing[0]
		var highest: int = landing[landing.size() - 1]
		expected["hit"] = "Hits %d–%d" % [lowest, highest]
		hit_numbers.append("from %d to %d" % [lowest, highest])
		if landing.size() < rolls:
			expected["hit"] = "Hits %d–%d, can miss" % [lowest, highest]
			hit_numbers.append("misses %d%%" % roundi(100.0 * (rolls - landing.size()) / rolls))
	match enemy.kind:
		EnemyData.Kind.CHUPA_CU:
			var healed: Dictionary = BattleRules.preview_card(_card(CardData.Kind.HEAL, 100), PlayerState.new(), enemy)
			expected["trait"] = "Steals %d%% of your healing" % _int(healed, "heal_stolen")
			trait_numbers.append("you for %d%%" % _int(healed, "heal"))
			trait_numbers.append("other %d%%" % _int(healed, "heal_stolen"))
		EnemyData.Kind.GREATO_DOGGO:
			var magic: Dictionary = BattleRules.preview_card(_card(CardData.Kind.MAGIC, 100), PlayerState.new(), enemy)
			# A Magic card of 100 deals 150, 200 or 250: written "1.5", "2", "2.5".
			var damage: int = _int(magic, "enemy_damage")
			var multiplier: String = str(roundi(damage / 100.0)) if damage % 100 == 0 else String.num(damage / 100.0)
			expected["trait"] = "Weak to magic ×%s" % multiplier
			trait_numbers.append("deal it %s times" % multiplier)
		_:
			var bleed: bool = enemy.kind == EnemyData.Kind.SAMARA
			if landing.is_empty() or triggering.is_empty():
				expected["trait"] = "Hits too weak to make you bleed" if bleed else "Hits too weak to break your block"
			elif triggering.size() == landing.size():
				expected["trait"] = "Every hit makes you bleed" if bleed else "Every hit breaks your block"
			else:
				var above: int = triggering[0] - 1
				for roll: int in landing:
					check_eq(triggering.has(roll), roll > above, "%s: a hit of %d sets the trait off only if above %d" % [label, roll, above])
				expected["trait"] = ("Hits above %d make you bleed" if bleed else "Hits above %d break your block") % above
				trait_numbers.append("above %d" % above)
			if bleed and not triggering.is_empty():
				trait_numbers.append("per %d damage" % BattleRules.BLEED_TURN_DIVISOR)
				trait_numbers.append("%d%% of your max HP" % roundi(BattleRules.BLEED_TICK_FACTOR * 100.0))
	return expected


## The three lines and both hover texts on `enemy_node` against _expected().
func _check_lines(enemy_node: Enemy, enemy: EnemyData) -> void:
	var label: String = _describe(enemy)
	var expected: Dictionary = _expected(enemy)
	check_eq(_label(enemy_node, NAME_PATH), expected["name"], "%s: its name" % label)
	check_eq(_label(enemy_node, HIT_PATH), expected["hit"], "%s: the hits it can land" % label)
	check_eq(_label(enemy_node, TRAIT_PATH), expected["trait"], "%s: its trait" % label)
	var intent: EnemyIntent = EnemyIntent.new(enemy)
	var hit_tooltip: String = _tooltip(enemy_node, HIT_PATH)
	var trait_tooltip: String = _tooltip(enemy_node, TRAIT_PATH)
	check_eq(hit_tooltip, intent.hit_tooltip, "%s: hovering the hit line explains it" % label)
	check_eq(_tooltip(enemy_node, SWORD_PATH), intent.hit_tooltip, "%s: so does hovering the sword" % label)
	check_eq(trait_tooltip, intent.trait_tooltip, "%s: hovering the trait line explains it" % label)
	var numbers: Array[String] = expected["hit_numbers"]
	for number: String in numbers:
		check_has(hit_tooltip, number, "%s: the hit's hover text says \"%s\"" % [label, number])
	numbers = expected["trait_numbers"]
	for number: String in numbers:
		check_has(trait_tooltip, number, "%s: the trait's hover text says \"%s\"" % [label, number])
	for tooltip: String in [hit_tooltip, trait_tooltip]:
		check(tooltip.ends_with(".") and not tooltip.contains(". "), "%s: one sentence: %s" % [label, tooltip])


func _open_battle(seed_value: int) -> BattleScene:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	Global.rng = rng
	var scene: PackedScene = load("res://Scenes/main.tscn") as PackedScene
	var battle: BattleScene = add_node(scene.instantiate()) as BattleScene
	await settle()
	return battle


func test_every_enemy_shows_what_the_rules_say() -> void:
	var battle: BattleScene = await _open_battle(7)
	var enemy_node: Enemy = battle.enemies.current()
	_check_lines(enemy_node, battle.battle.enemy)
	for path: String in [HIT_PATH, SWORD_PATH, TRAIT_PATH]:
		var control: Control = enemy_node.get_node(path) as Control
		check(control.is_visible_in_tree(), "%s shows" % path)
		check_ne(control.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s takes the mouse, so its hover text shows" % path)
	var hp_bar: Rect2 = (enemy_node.get_node("HP") as Control).get_global_rect()
	var panel: Control = enemy_node.get_node("Intent") as Control
	for kind: int in EnemyData.Kind.size():
		for variant: int in BattleRules.ENEMY_VARIANTS:
			for attack: int in ATTACKS:
				var enemy: EnemyData = _enemy(kind, variant, attack)
				enemy_node.setup(enemy)
				_check_lines(enemy_node, enemy)
				await frames(1)
				var rect: Rect2 = panel.get_global_rect()
				check(VIEW.encloses(rect), "%s: the panel %s fits in the view" % [_describe(enemy), rect])
				check(rect.position.y >= hp_bar.end.y and absf(rect.end.x - hp_bar.end.x) < 1.0, "%s: right under the HP bar, %s" % [_describe(enemy), rect])
				check_near(rect.size.x, maxf(hp_bar.size.x, panel.get_combined_minimum_size().x), 1.0, "%s: as wide as the HP bar or its longest line" % _describe(enemy))


func test_hover_text_wraps_on_a_solid_panel() -> void:
	var battle: BattleScene = await _open_battle(7)
	var enemy_node: Enemy = battle.enemies.current()
	for path: String in [HIT_PATH, SWORD_PATH, TRAIT_PATH]:
		var control: Control = enemy_node.get_node(path) as Control
		var hint: Control = control.call("_make_custom_tooltip", control.tooltip_text)
		if not check(hint != null, "%s makes its own hover panel" % path):
			continue
		var text: Label = hint.get_child(0) as Label
		check_eq(text.text, control.tooltip_text, "%s: it shows the hover text" % path)
		check_ne(text.autowrap_mode, TextServer.AUTOWRAP_OFF, "%s: wrapped" % path)
		hint.free()


func test_the_words_hold_for_every_attack() -> void:
	for kind: int in EnemyData.Kind.size():
		for variant: int in BattleRules.ENEMY_VARIANTS:
			for attack: int in range(1, 41):
				var enemy: EnemyData = _enemy(kind, variant, attack)
				var intent: EnemyIntent = EnemyIntent.new(enemy)
				var expected: Dictionary = _expected(enemy)
				check_eq([intent.name_text, intent.hit_text, intent.trait_text], [expected["name"], expected["hit"], expected["trait"]], _describe(enemy))
				if kind == EnemyData.Kind.SAMARA or kind == EnemyData.Kind.ORC:
					check_ne(intent.reach, EnemyIntent.Reach.NONE, "%s: some hit can set its trait off" % _describe(enemy))


func test_edge_cases() -> void:
	for attack: int in range(1, 41):
		check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.ORC, 2, attack)).trait_text, "Every hit breaks your block", "an Orc III breaks block with every hit, at attack %d" % attack)
	check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.SAMARA, 2, 1)).trait_text, "Every hit makes you bleed", "a Samara III at attack 1: every hit bleeds")
	check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.SAMARA, 2, 2)).trait_text, "Every hit makes you bleed", "and at attack 2")
	check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.SAMARA, 2, 3)).trait_text, "Hits above 1 make you bleed", "at attack 3, hits above 1")
	check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.SAMARA, 0, 6)).trait_text, "Hits above 8 make you bleed", "a Samara I at attack 6: above 8")
	check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.ORC, 1, 6)).trait_text, "Hits above 6 break your block", "an Orc II at attack 6: above 6")
	var floor_zero: EnemyIntent = EnemyIntent.new(_enemy(EnemyData.Kind.SAMARA, 1, 1))
	check_eq(floor_zero.hit_text, "Hits 1–6, can miss", "a Samara at attack 1 rolls −4 to 6: the misses aren't shown as hits")
	check_eq(floor_zero.miss_percent, 45, "5 rolls in 11 miss")
	check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.CHUPA_CU, 0, 5)).hit_text, "Hits 3–12", "no miss: the plain range")
	check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.CHUPA_CU, 1, 5)).trait_text, "Steals 50% of your healing", "Chupa-Cu II steals 50%")
	check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.GREATO_DOGGO, 1, 5)).trait_text, "Weak to magic ×2", "Greato Doggo II: ×2")
	check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.GREATO_DOGGO, 0, 5)).trait_text, "Weak to magic ×1.5", "Greato Doggo I: ×1.5")
	# No floor rolls these (attack is at least 1), but the words still hold.
	var never_lands: EnemyIntent = EnemyIntent.new(_enemy(EnemyData.Kind.SAMARA, 0, -10))
	check_eq([never_lands.hit_text, never_lands.trait_text], ["Always misses", "Hits too weak to make you bleed"], "an enemy whose every roll misses")
	check_eq(EnemyIntent.new(_enemy(EnemyData.Kind.GREATO_DOGGO, 0, -5)).hit_text, "Always misses", "a Greato Doggo rolling −7 to −4")
