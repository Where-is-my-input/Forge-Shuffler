class_name WimiSfxRecipes
extends RefCounted
## Example sounds as WimiSynth recipes: plain data, no engine code. They cover
## what most games need on day one; WimiSfx registers events() when its
## include_example_bank is on (a game's own entries of the same name win).
## Copy them into a game's bank and tune them there.
##
## Loudness (short-term RMS, dBFS) sets the mix: frequent sounds sit low, rare
## and important feedback sits higher.

## A soft, short tick for every button.
const UI_CLICK := {
	"loudness_db": -27.0,
	"layers": [
		{"wave": "sine", "freq": [2200.0, 1400.0], "length": 0.035, "decay": 110.0, "volume": 0.6, "harmonics": [0.12]},
		{"wave": "noise", "length": 0.012, "lowpass": [9000.0, 4000.0], "highpass": 2000.0, "decay": 260.0,
			"volume": 0.8, "attack": 0.001},
	],
}

## Two rising notes (a fifth): accepted.
const UI_CONFIRM := {
	"loudness_db": -24.0,
	"layers": [
		{"wave": "sine", "freq": 880.0, "length": 0.14, "decay": 22.0, "volume": 0.5, "harmonics": [0.15, 0.05]},
		{"wave": "sine", "freq": 1318.51, "at": 0.065, "length": 0.3, "decay": 12.0, "volume": 0.45,
			"harmonics": [0.15, 0.05]},
	],
}

## Two falling notes: back, cancel, close.
const UI_BACK := {
	"loudness_db": -26.0,
	"layers": [
		{"wave": "triangle", "notes": [783.99, 587.33], "step": 0.06, "length": 0.12, "decay": 26.0, "volume": 0.5},
	],
}

## A low, muffled double buzz: refused.
const UI_ERROR := {
	"loudness_db": -24.0,
	"layers": [
		{"wave": "square", "notes": [233.08, 185.0], "step": 0.12, "length": 0.11, "decay": 14.0, "duty": 0.4,
			"volume": 0.35, "lowpass": 1600.0},
	],
}

## The classic two-step pickup chime.
const COIN := {
	"loudness_db": -22.0,
	"layers": [
		{"wave": "square", "freq": 987.77, "length": 0.075, "adsr": [0.002, 0.0, 1.0, 0.012], "volume": 0.3,
			"lowpass": 5000.0},
		{"wave": "square", "freq": 1318.51, "at": 0.07, "length": 0.42, "decay": 8.0, "volume": 0.3,
			"lowpass": 5000.0},
	],
}

## A muffled low thump with a short crunch: damage, impact.
const HIT := {
	"loudness_db": -20.0,
	"seed": 7,
	"layers": [
		{"wave": "sine", "freq": [170.0, 55.0], "length": 0.32, "decay": 11.0, "volume": 0.7, "harmonics": [0.2]},
		{"wave": "noise", "length": 0.26, "lowpass": [1400.0, 250.0], "highpass": 60.0, "decay": 14.0, "volume": 1.0},
		{"wave": "sine", "freq": [233.0, 220.0], "length": 0.25, "decay": 14.0, "volume": 0.15},
	],
}

## Air swept past: a swing, a dash, a transition.
const WHOOSH := {
	"loudness_db": -25.0,
	"seed": 3,
	"layers": [
		{"wave": "noise", "length": 0.42, "adsr": [0.2, 0.0, 1.0, 0.22], "bandpass": [350.0, 2600.0, 1.4],
			"volume": 1.0},
		{"wave": "noise", "length": 0.42, "adsr": [0.22, 0.0, 1.0, 0.2], "bandpass": [900.0, 5200.0, 3.0],
			"volume": 0.35},
	],
}

## A springy rising blip.
const JUMP := {
	"loudness_db": -25.0,
	"layers": [
		{"wave": "square", "freq": [280.0, 760.0], "length": 0.17, "duty": 0.25, "decay": 9.0, "volume": 0.4,
			"lowpass": 3800.0},
		{"wave": "sine", "freq": [140.0, 380.0], "length": 0.12, "decay": 18.0, "volume": 0.3},
	],
}

## A soft gusting wind, two seconds round a seamless loop (every tremolo makes
## whole cycles in it).
const WIND_LOOP := {
	"rate": 22050,
	"loudness_db": -30.0,
	"loop": 2.0,
	"loop_equal_power": true,
	"seed": 11,
	"layers": [
		{"wave": "noise", "lowpass": 900.0, "highpass": 120.0, "tremolo": [1.5, 0.45], "volume": 1.0},
		{"wave": "noise", "bandpass": [600.0, 4.0], "tremolo": [2.5, 0.6], "volume": 0.6},
	],
}


## Every example recipe by name.
static func all() -> Dictionary:
	return {
		&"ui_click": UI_CLICK,
		&"ui_confirm": UI_CONFIRM,
		&"ui_back": UI_BACK,
		&"ui_error": UI_ERROR,
		&"coin": COIN,
		&"hit": HIT,
		&"whoosh": WHOOSH,
		&"jump": JUMP,
		&"wind_loop": WIND_LOOP,
	}


## The examples as WimiSfx event entries: interface sounds fixed (the same
## every press), world sounds with takes and pitch jitter.
static func events() -> Dictionary:
	return {
		&"ui_click": {"synth": UI_CLICK, "fixed": true, "voices": 2},
		&"ui_confirm": {"synth": UI_CONFIRM, "fixed": true, "voices": 2},
		&"ui_back": {"synth": UI_BACK, "fixed": true, "voices": 2},
		&"ui_error": {"synth": UI_ERROR, "fixed": true, "voices": 1, "cooldown": 0.1},
		&"coin": {"synth": COIN, "voices": 4, "jitter": 0.02},
		&"hit": {"synth": HIT, "takes": 3, "voices": 4, "jitter": 0.06},
		&"whoosh": {"synth": WHOOSH, "takes": 2, "voices": 3, "jitter": 0.08},
		&"jump": {"synth": JUMP, "voices": 2, "jitter": 0.04},
		&"wind_loop": {"synth": WIND_LOOP, "fixed": true, "voices": 1},
	}
