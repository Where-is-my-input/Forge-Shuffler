class_name WimiDailySeed
extends RefCounted
## Deterministic "daily challenge" picks: every player gets the same choices
## on a given UTC day, from a salt and the date alone (no server, no saved
## seed).
##
##   var rng := WimiDailySeed.rng("MyGame")             # today's RNG
##   var levels := WimiDailySeed.pick(catalog, 5, "MyGame")
##
## Picks draw 1..100 per slot and wrap onto the catalog size, so growing the
## catalog later does not need a new formula.

const DRAW_MAX := 100


## Today's date in UTC as YYYY-MM-DD (same for every timezone).
static func today_key() -> String:
	var d := Time.get_date_dict_from_system(true)
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]


## An RNG seeded from `salt` and `date_key` (default: today).
static func rng(salt: String, date_key: String = "") -> RandomNumberGenerator:
	var generator := RandomNumberGenerator.new()
	generator.seed = ("%s:%s" % [salt, date_key if date_key != "" else today_key()]).hash()
	return generator


## `count` items of `catalog` for the day (repeats possible when the
## catalog is small).
static func pick(catalog: Array, count: int, salt: String, date_key: String = "") -> Array:
	var out: Array = []
	if catalog.is_empty():
		return out
	var generator := rng(salt, date_key)
	for i in count:
		var draw := generator.randi_range(1, DRAW_MAX)
		out.append(catalog[(draw - 1) % catalog.size()])
	return out
