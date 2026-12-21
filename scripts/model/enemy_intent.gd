class_name EnemyIntent
extends RefCounted
## What the panel under the enemy's HP bar says: its name, the hits it can
## land and its trait, each in a short line, the last two with a sentence to
## show on hover. Worked out from BattleRules.enemy_trait() for one enemy,
## and kept with the numbers it used. Scenes/enemy.gd only shows the strings;
## tests/enemy_intent_test.gd checks them against the rules, roll by roll.
##
## The words follow the rules exactly:
## - A roll of 0 or less misses, so the hit line shows the hits that land
##   (1 and up) and says when it can miss: "Hits 1–6, can miss".
## - Samara's bleed and Orc's block break come with a roll above a threshold.
##   The line names it ("Hits above 6 make you bleed") unless every hit that
##   lands is above it ("Every hit makes you bleed": an Orc III always, a
##   Samara III at attack 1 or 2) or none can be ("Hits too weak to ...":
##   never, with today's numbers).

## How many of the hits that land set off a threshold trait.
enum Reach { NONE, SOME, ALL }

## The variants on screen: 0, 1, 2 → I, II, III.
const VARIANT_NUMERALS: Array[String] = ["I", "II", "III"]

## "Samara II".
var name_text: String = ""
## "Hits 3–10", "Hits 1–6, can miss" or "Always misses".
var hit_text: String = ""
## The hit line's hover text: one sentence.
var hit_tooltip: String = ""
## "Steals 50% of your healing", "Weak to magic ×2",
## "Hits above 6 make you bleed", "Every hit breaks your block"...
var trait_text: String = ""
## The trait line's hover text: one sentence.
var trait_tooltip: String = ""

## BattleRules.enemy_trait() for this enemy.
var info: Dictionary = {}
## The lowest and highest hit that lands (a roll of 1 or more). Above
## highest_hit when every roll misses.
var lowest_hit: int = 0
var highest_hit: int = 0
## Some rolls are 0 or less (misses); the share of them, in whole percent.
var can_miss: bool = false
var miss_percent: int = 0
## Every roll misses.
var always_misses: bool = false
## Samara and Orc: how many of the hits that land are above the threshold.
## NONE for the other kinds.
var reach: Reach = Reach.NONE
## Samara and Orc: a hit above this sets off the trait (BattleRules.trait_threshold).
var threshold: int = 0


func _init(enemy: EnemyData) -> void:
	info = BattleRules.enemy_trait(enemy)
	var hit_range: Vector2i = info["hit_range"]
	var rolls: int = hit_range.y - hit_range.x + 1
	var misses: int = clampi(1 - hit_range.x, 0, rolls)
	lowest_hit = maxi(hit_range.x, 1)
	highest_hit = hit_range.y
	can_miss = misses > 0
	always_misses = misses == rolls
	miss_percent = roundi(100.0 * misses / rolls)
	threshold = info["threshold"]
	var has_threshold: bool = info["has_threshold"]
	if has_threshold and not always_misses and threshold < highest_hit:
		reach = Reach.ALL if threshold < lowest_hit else Reach.SOME
	name_text = "%s %s" % [_kind_name(enemy.kind), VARIANT_NUMERALS[enemy.variant]]
	_word_hit()
	_word_trait(BattleRules.trait_of(enemy))


func _kind_name(kind: EnemyData.Kind) -> String:
	match kind:
		EnemyData.Kind.GREATO_DOGGO:
			return tr("Greato Doggo")
		EnemyData.Kind.SAMARA:
			return tr("Samara")
		EnemyData.Kind.ORC:
			return tr("Orc")
	return tr("Chupa-Cu")


func _word_hit() -> void:
	if always_misses:
		hit_text = tr("Always misses")
		hit_tooltip = tr("Every hit it can roll is 0 or less, and those miss.")
	elif can_miss:
		hit_text = tr("Hits %d–%d, can miss") % [lowest_hit, highest_hit]
		hit_tooltip = tr("Its next hit misses %d%% of the time; otherwise it is anywhere from %d to %d, each as likely, before your block.") % [miss_percent, lowest_hit, highest_hit]
	else:
		hit_text = tr("Hits %d–%d") % [lowest_hit, highest_hit]
		hit_tooltip = tr("Its next hit is anywhere from %d to %d, each as likely, before your block.") % [lowest_hit, highest_hit]


func _word_trait(enemy_trait: BattleRules.Trait) -> void:
	var tick_percent: int = roundi(BattleRules.BLEED_TICK_FACTOR * 100.0)
	match enemy_trait:
		BattleRules.Trait.STEALS_HEALING:
			var stolen: int = info["heal_stolen_percent"]
			trait_text = tr("Steals %d%% of your healing") % stolen
			trait_tooltip = tr("Your Heal cards heal you for %d%% of their power, and it heals itself by the other %d%% (each part rounded down).") % [100 - stolen, stolen]
		BattleRules.Trait.MAGIC_WEAKNESS:
			var multiplier: float = info["magic_multiplier"]
			trait_text = tr("Weak to magic ×%s") % numberText(multiplier)
			trait_tooltip = tr("Your Magic cards deal it %s times their power (rounded down).") % numberText(multiplier)
		BattleRules.Trait.BLEED:
			match reach:
				Reach.ALL:
					trait_text = tr("Every hit makes you bleed")
					trait_tooltip = tr("Any hit makes you bleed for a turn per %d damage it deals you: %d%% of your max HP after each card you play.") % [BattleRules.BLEED_TURN_DIVISOR, tick_percent]
				Reach.SOME:
					trait_text = tr("Hits above %d make you bleed") % threshold
					trait_tooltip = tr("A hit above %d (before your block) makes you bleed for a turn per %d damage it deals you: %d%% of your max HP after each card you play.") % [threshold, BattleRules.BLEED_TURN_DIVISOR, tick_percent]
				Reach.NONE:
					trait_text = tr("Hits too weak to make you bleed")
					trait_tooltip = tr("Only a hit above %d makes you bleed, and it can't hit that hard.") % threshold
		BattleRules.Trait.BLOCK_BREAK:
			match reach:
				Reach.ALL:
					trait_text = tr("Every hit breaks your block")
					trait_tooltip = tr("Any hit that gets through your block knocks all of it away.")
				Reach.SOME:
					trait_text = tr("Hits above %d break your block") % threshold
					trait_tooltip = tr("A hit above %d (before your block) that gets through your block knocks all of it away.") % threshold
				Reach.NONE:
					trait_text = tr("Hits too weak to break your block")
					trait_tooltip = tr("Only a hit above %d breaks your block, and it can't hit that hard.") % threshold


## A multiplier as the screen writes it: 2.0 → "2", 1.5 → "1.5".
static func numberText(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return String.num(value)
