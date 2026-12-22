class_name WimiSynthRecipe
extends Resource
## A WimiSynth recipe as a Resource, for sounds tuned in the inspector or kept
## in .tres files. WimiSynth and WimiSfx take it wherever they take a recipe
## Dictionary; to_dict() and from_dict() convert between the two.
##
##   var recipe := WimiSynthRecipe.from_dict({"layers": [{"wave": "sine", "freq": 660.0}]})
##   var wav := WimiSynth.stream(recipe, "beep")

## The sound's layers, mixed: each a Dictionary of layer keys (see the README).
@export var layers: Array[Dictionary] = []
## Short-term loudness the sound is normalised to, dBFS.
@export var loudness_db: float = -24.0
## The highest sample it may reach (0.89 = -1 dBFS).
@export var peak: float = 0.89
## Loop length in seconds; 0 for a one-shot.
@export var loop_seconds: float = 0.0
## Sample rate, Hz.
@export var rate: int = 32000
## Seed of every noise layer (each layer offsets it).
@export var rng_seed: int = 1
## Any other whole-sound keys: echo, tremolo, lowpass, highpass, bandpass,
## length, end_fade, loop_mode, loop_fade, loop_equal_power, normalize.
@export var extra: Dictionary = {}

const _OWN_KEYS: Array[String] = ["layers", "loudness_db", "peak", "loop", "rate", "seed"]


## The recipe as a WimiSynth recipe Dictionary.
func to_dict() -> Dictionary:
	var out: Dictionary = extra.duplicate(true)
	var copied: Array = []
	for layer in layers:
		copied.append(layer.duplicate(true))
	out["layers"] = copied
	out["loudness_db"] = loudness_db
	out["peak"] = peak
	out["rate"] = rate
	out["seed"] = rng_seed
	if loop_seconds > 0.0:
		out["loop"] = loop_seconds
	return out


## A recipe Resource holding `recipe` (a WimiSynth recipe Dictionary).
static func from_dict(recipe: Dictionary) -> WimiSynthRecipe:
	var made := WimiSynthRecipe.new()
	var source: Variant = recipe.get("layers", [])
	if source is Array:
		for layer: Variant in source:
			if layer is Dictionary:
				made.layers.append((layer as Dictionary).duplicate(true))
	made.loudness_db = float(recipe.get("loudness_db", WimiSynth.DEFAULT_LOUDNESS_DB))
	made.peak = float(recipe.get("peak", WimiSynth.PEAK_LIMIT))
	made.loop_seconds = float(recipe.get("loop", 0.0))
	made.rate = int(recipe.get("rate", WimiSynth.DEFAULT_RATE))
	made.rng_seed = int(recipe.get("seed", 1))
	for key: Variant in recipe:
		if not _OWN_KEYS.has(str(key)):
			made.extra[str(key)] = recipe[key]
	return made
