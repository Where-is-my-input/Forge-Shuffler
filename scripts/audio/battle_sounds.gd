class_name BattleSounds
extends RefCounted
## The battle's sounds, as the bank the autoload "Sfx" (GameSfx, a WimiSfx)
## plays: the team's own recordings in sfx/ (from the studio's Original-Assets
## library) and WimiSynth recipes baked into sfx/synth/ by
## tools/bake_sounds.gd. Plain data, no nodes. CREDITS.md lists where each
## file comes from.
##
## After changing a recipe here, bake again (Git Bash, from the project root):
##   godot --headless --path . --log-file build/bake.log --script res://tools/bake_sounds.gd
## tests/battle_sounds_test.gd fails while a baked file is older than its recipe.

## You take HP from the enemy's hit.
const HURT := &"hurt"
## Your card hits the enemy.
const ENEMY_HIT := &"enemy_hit"
## Block goes up, or a hit no bigger than your block glances off it.
const BLOCK := &"block"
## A hit breaks or empties your block.
const BLOCK_BREAK := &"block_break"
## A Heal card.
const HEAL := &"heal"
## The enemy's hit misses you.
const MISS := &"miss"
## Game over: the forge going cold...
const GAME_OVER := &"game_over"
## ...or, one time in two, the voice clip.
const GAME_OVER_VOICE := &"game_over_voice"

## Where each event sits in the mix: short-term loudness (RMS, dBFS) as it
## plays, its file's level plus the bank's "db". Taken from the jam build's
## sounds as they played (each file's level, about 3.5 dB down for the corner
## of the screen their players sat at), the heal a little tamer. The game over
## sounds are as quiet as the jam build's two, under the music that plays on.
const LEVEL_DB := {
	HURT: -17.5,
	ENEMY_HIT: -19.0,
	BLOCK: -17.0,
	BLOCK_BREAK: -19.5,
	HEAL: -14.0,
	MISS: -18.5,
	GAME_OVER: -31.0,
	GAME_OVER_VOICE: -32.0,
}

## The team's hit.wav is quieter than the rest: raised to its place in the mix.
const HURT_DB := 7.0
## cracking.wav and snap.wav are louder: lowered (to -20.3 and -18.9).
const BLOCK_BREAK_DB := -4.5
## The voice clip's volume in the jam build, kept.
const GAME_OVER_VOICE_DB := -18.821

## How many takes of a recipe are baked (each with its own noise), so a sound
## heard every turn never repeats exactly.
const TAKES := {
	ENEMY_HIT: 3,
	BLOCK: 2,
	MISS: 3,
}

## A blade biting: a bright swish falling through a band, a short steel
## "shing" on the edge, then the dull thump of the blow.
const ENEMY_HIT_RECIPE := {
	"loudness_db": -19.0,
	"seed": 21,
	"layers": [
		{"wave": "noise", "length": 0.16, "bandpass": [6500.0, 1600.0, 1.5], "attack": 0.004, "decay": 16.0,
			"volume": 0.8},
		{"wave": "sine", "freq": 1250.0, "at": 0.035, "length": 0.22, "decay": 22.0, "volume": 0.16,
			"harmonics": [0.0, 0.35], "attack": 0.001},
		{"wave": "sine", "freq": 2930.0, "at": 0.035, "length": 0.15, "decay": 30.0, "volume": 0.09,
			"attack": 0.001},
		{"wave": "sine", "freq": [160.0, 60.0], "at": 0.035, "length": 0.22, "decay": 15.0, "volume": 0.6,
			"attack": 0.001},
		{"wave": "noise", "at": 0.035, "length": 0.2, "lowpass": [1300.0, 200.0], "decay": 20.0, "volume": 0.8},
	],
}

## A shield taking it: a hard tick, then a short ring of struck steel (the
## partials of a plate, not of a string, so it clanks instead of chiming)
## over a dull knock.
const BLOCK_RECIPE := {
	"loudness_db": -17.0,
	"seed": 5,
	"layers": [
		{"wave": "noise", "length": 0.04, "bandpass": [3200.0, 1.2], "decay": 110.0, "volume": 0.9,
			"attack": 0.0005},
		{"wave": "sine", "freq": 587.0, "length": 0.45, "decay": 10.0, "volume": 0.32, "attack": 0.001},
		{"wave": "sine", "freq": 1362.0, "length": 0.35, "decay": 15.0, "volume": 0.22, "attack": 0.001},
		{"wave": "sine", "freq": 2495.0, "length": 0.25, "decay": 22.0, "volume": 0.13, "attack": 0.001},
		{"wave": "sine", "freq": 3891.0, "length": 0.18, "decay": 30.0, "volume": 0.07, "attack": 0.001},
		{"wave": "sine", "freq": [190.0, 95.0], "length": 0.14, "decay": 32.0, "volume": 0.45, "attack": 0.001},
		{"wave": "noise", "length": 0.12, "lowpass": [900.0, 200.0], "decay": 30.0, "volume": 0.5},
	],
}

## A warm rising arpeggio (C major) over a soft shimmering pad.
const HEAL_C_RECIPE := {
	"loudness_db": -14.0,
	"layers": [
		{"wave": "triangle", "notes": [523.25, 659.25, 783.99, 1046.5], "step": 0.07, "length": 0.5,
			"decay": 6.0, "volume": 0.4},
		{"wave": "sine", "notes": [1046.5, 1318.51, 1567.98, 2093.0], "step": 0.07, "at": 0.03,
			"length": 0.35, "decay": 9.0, "volume": 0.1},
		{"wave": "sine", "freq": 261.63, "length": 0.8, "adsr": [0.15, 0.0, 1.0, 0.5], "tremolo": [9.0, 0.3],
			"harmonics": [0.3, 0.1], "volume": 0.2},
	],
}

## The same in G major, so two heals in a row don't sound alike.
const HEAL_G_RECIPE := {
	"loudness_db": -14.0,
	"layers": [
		{"wave": "triangle", "notes": [392.0, 493.88, 587.33, 783.99], "step": 0.07, "length": 0.5,
			"decay": 6.0, "volume": 0.4},
		{"wave": "sine", "notes": [783.99, 987.77, 1174.66, 1567.98], "step": 0.07, "at": 0.03,
			"length": 0.35, "decay": 9.0, "volume": 0.1},
		{"wave": "sine", "freq": 196.0, "length": 0.8, "adsr": [0.15, 0.0, 1.0, 0.5], "tremolo": [9.0, 0.3],
			"harmonics": [0.3, 0.1], "volume": 0.2},
	],
}

## A blade swept past you: air rising and falling through a band.
const MISS_RECIPE := {
	"loudness_db": -18.5,
	"seed": 3,
	"layers": [
		{"wave": "noise", "length": 0.3, "adsr": [0.12, 0.0, 1.0, 0.16], "bandpass": [400.0, 2400.0, 1.4],
			"volume": 1.0},
		{"wave": "noise", "length": 0.3, "adsr": [0.14, 0.0, 1.0, 0.14], "bandpass": [1000.0, 5000.0, 3.0],
			"volume": 0.3},
	],
}

## Three falling notes in D minor on a dark, muffled reed, then a long low D
## that sinks and wavers out over a deep boom: the forge going cold.
const GAME_OVER_RECIPE := {
	"loudness_db": -31.0,
	"seed": 13,
	"layers": [
		{"wave": "saw", "notes": [293.66, 233.08, 196.0], "step": 0.32, "length": 0.3,
			"adsr": [0.01, 0.1, 0.6, 0.12], "lowpass": 1400.0, "volume": 0.3},
		{"wave": "saw", "freq": [146.83, 138.59], "at": 0.96, "length": 1.6, "adsr": [0.02, 0.3, 0.6, 1.0],
			"lowpass": [1600.0, 350.0], "tremolo": [5.0, 0.15], "volume": 0.35},
		{"wave": "sine", "freq": 73.42, "at": 0.96, "length": 1.5, "decay": 2.0, "volume": 0.4},
		{"wave": "noise", "at": 0.96, "length": 0.6, "lowpass": [400.0, 80.0], "decay": 6.0, "volume": 0.6},
	],
}

## Where the baked recipes go.
const SYNTH_DIR := "res://sfx/synth"
## The baked recipes' fingerprints, written with them.
const MANIFEST := "res://sfx/synth/baked.cfg"


## The bank GameSfx plays: event -> WimiSfx entry.
static func bank() -> Dictionary:
	return {
		HURT: {"files": ["res://sfx/hit.wav"], "db": HURT_DB, "jitter": 0.08, "voices": 2},
		ENEMY_HIT: {"set": [SYNTH_DIR + "/enemy_hit_%d.wav", TAKES[ENEMY_HIT]], "jitter": 0.05, "voices": 2},
		BLOCK: {"set": [SYNTH_DIR + "/block_%d.wav", TAKES[BLOCK]], "jitter": 0.04, "voices": 2},
		BLOCK_BREAK: {"files": ["res://sfx/cracking.wav", "res://sfx/snap.wav"], "db": BLOCK_BREAK_DB,
			"jitter": 0.05, "voices": 2},
		HEAL: {"files": [SYNTH_DIR + "/heal_c.wav", SYNTH_DIR + "/heal_g.wav"], "jitter": 0.0, "voices": 1},
		MISS: {"set": [SYNTH_DIR + "/miss_%d.wav", TAKES[MISS]], "jitter": 0.06, "voices": 2},
		GAME_OVER: {"files": [SYNTH_DIR + "/game_over.wav"], "fixed": true, "important": true, "voices": 1},
		GAME_OVER_VOICE: {"files": ["res://sfx/GameOverMarine.wav"], "db": GAME_OVER_VOICE_DB, "fixed": true,
			"important": true, "voices": 1},
	}


## Every recipe by name, one per take ("block_1", "block_2", ...): what
## tools/bake_sounds.gd writes to SYNTH_DIR. A later take reseeds the noise
## the way WimiSfx's "takes" does.
static func all() -> Dictionary:
	var out: Dictionary = {}
	var by_event: Dictionary = {
		ENEMY_HIT: ENEMY_HIT_RECIPE,
		BLOCK: BLOCK_RECIPE,
		MISS: MISS_RECIPE,
	}
	for event: StringName in by_event:
		var recipe: Dictionary = by_event[event]
		var takes: int = TAKES[event]
		for take: int in takes:
			var made: Dictionary = recipe.duplicate(true)
			var first_seed: int = recipe.get("seed", 1)
			made["seed"] = first_seed + take * 101
			out[StringName("%s_%d" % [event, take + 1])] = made
	out[&"heal_c"] = HEAL_C_RECIPE
	out[&"heal_g"] = HEAL_G_RECIPE
	out[&"game_over"] = GAME_OVER_RECIPE
	return out
